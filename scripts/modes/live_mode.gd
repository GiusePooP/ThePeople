class_name LiveMode
extends Node
## Modalità Vivi: clic sugli oggetti per il menu delle azioni, sugli altri Sim
## per interagire, sul pavimento per camminare.

var camera: CameraRig
var lot: Lot
var hud: Hud


func setup(c: CameraRig, l: Lot, h: Hud) -> void:
	camera = c
	lot = l
	hud = h


func enter() -> void:
	lot.set_grid(false)


func exit() -> void:
	hud.close_pie()


func handle_input(event: InputEvent) -> bool:
	if not (event is InputEventMouseButton and event.pressed and event.button_index == MOUSE_BUTTON_LEFT):
		return false
	var pos: Vector2 = event.position
	var sim: Sim = Game.selected_sim
	# i piatti prima di tutto: stanno sopra tavoli e scrivanie, che altrimenti li "coprono"
	var ph := camera.pick(pos, Lot.LAYER_PLATES)
	if not ph.is_empty() and ph.collider.has_meta("plate") and CucinaStato.is_half(ph.collider.get_meta("plate")):
		var hp: Node3D = ph.collider.get_meta("plate")
		hud.show_pie(pos, "Piatto lasciato a metà", ["Continua a mangiare", "Butta e lava il piatto"], func(i):
			if sim:
				var w := SimAction.wash(hp)
				if i == 0:
					w.label = "Continua a mangiare"
					w.adef = w.adef.merged({"resume_eat": true}, true)
				sim.enqueue(w))
		return true
	if not ph.is_empty() and ph.collider.has_meta("plate"):
		var pl: Node3D = ph.collider.get_meta("plate")
		var n := lot.plate_stack(pl).size()
		hud.show_pie(pos, "Piatti sporchi" if n > 1 else "Piatto sporco", ["Lava i piatti (%d)" % n if n > 1 else "Lava il piatto"], func(_i):
			if sim:
				sim.enqueue(SimAction.wash(pl)))
		return true
	var hit := camera.pick(pos, Furniture.LAYER_FURNITURE | Sim.LAYER_SIMS)
	if not hit.is_empty():
		var col: Object = hit.collider
		if col.has_meta("sim"):
			_click_sim(col.get_meta("sim"), pos)
			return true
		if col.has_meta("plate"):
			var plate: Node3D = col.get_meta("plate")
			hud.show_pie(pos, "Piatto sporco", ["Lava il piatto"], func(_i):
				if sim:
					sim.enqueue(SimAction.wash(plate)))
			return true
		if col.has_meta("newspaper"):
			var paper: Node3D = col.get_meta("newspaper")
			if bool(paper.get_meta("rot", false)):
				hud.show_pie(pos, "Giornale fradicio", ["Buttalo via"], func(_i):
					if sim:
						sim.enqueue(SimAction.paper(paper, "trash")))
				return true
			hud.show_pie(pos, "Giornale", ["Leggi il giornale", "Cerca lavoro", "Buttalo via"], func(i):
				if sim:
					sim.enqueue(SimAction.paper(paper, ["newspaper", "job", "trash"][i])))
			return true
		if col.has_meta("book"):
			var book: Node3D = col.get_meta("book")
			hud.show_pie(pos, "Libro per terra", ["Rimetti a posto il libro"], func(_i):
				if sim:
					var a := SimAction.new()
					a.kind = "book"
					a.label = "Rimetti a posto il libro"
					a.plate = book
					a.adef = {"id": "libro_terra", "carry": "libro"}
					sim.enqueue(a))
			return true
		if col.has_meta("furniture"):
			_click_furniture(col.get_meta("furniture"), pos)
			return true
	var gp = camera.ground_point(pos)
	if gp == null or sim == null:
		return true
	var c := Lot.cell_at(gp)
	if lot.puddles.has(c):
		hud.show_pie(pos, "Pozzanghera", ["Pulisci"], func(_i): sim.enqueue(SimAction.clean(c)))
	elif lot.is_walkable(c):
		var g := SimAction.goto(c)
		g.dest_lot = lot
		sim.enqueue(g)
	return true


func _click_sim(other: Sim, pos: Vector2) -> void:
	var sim: Sim = Game.selected_sim
	if other == sim:
		return
	var labels: Array = []
	var cbs: Array = []
	if not other.npc:
		labels.append("Controlla %s" % other.sim_name)
		cbs.append(func(): Game.select_sim(other))
	var ev: String = Game.director.active_id() if Game.director else ""
	if sim and other.is_fake and ev == "doppelganger" and Game.director.active.phase == "outside":
		labels.append("Apri la porta")
		cbs.append(func(): sim.enqueue(_special_action("let_in", "Apri la porta a %s" % other.display_name(), other)))
	if sim and (other.abduct > 0.0 or other.is_stunned()):
		labels.append("Tira giù!")
		cbs.append(func(): sim.enqueue(_special_action("rescue", "Tira giù %s" % other.sim_name, other)))
	if sim and ev == "doppelganger" and other.is_fake and (Game.director.active.phase == "inside" or main_lot().is_indoor(other.cell)):
		var miss: Array = []
		for k in EventDoppelganger.KILL_NEED:
			if sim.skills.get(k, 0.0) < EventDoppelganger.KILL_NEED[k]:
				miss.append("%s %d" % [SimLife.skill_label(k), EventDoppelganger.KILL_NEED[k]])
		var lab := "Uccidi %s" % other.display_name()
		labels.append(lab if miss.is_empty() else "%s (servono %s)" % [lab, ", ".join(miss)])
		cbs.append(func(): sim.enqueue(_special_action("kill", lab, other)))
	if sim and other.npc and not other.is_fake and Game.quartiere and not Game.quartiere.visitor_of(other).is_empty():
		if not other.invited:
			labels.append("Invita a entrare")
			cbs.append(func(): Game.quartiere.invite_in(other))
			labels.append("Manda via")
			cbs.append(func(): Game.quartiere.dismiss(other, true))
		else:
			labels.append("Congeda")
			cbs.append(func(): Game.quartiere.dismiss(other, false))
			labels.append("Offri da mangiare")
			cbs.append(func(): Game.quartiere.offer_food(sim, other))
			labels.append("Mostra la casa")
			cbs.append(func(): Game.quartiere.show_house(sim, other))
	if sim and not other.is_fake:
		for cat in Socialita.CATS:
			labels.append(cat)
			cbs.append(func(): _social_menu(sim, other, cat, pos))
	elif sim:
		labels.append("Parla di…")
		cbs.append(func(): _social_menu(sim, other, "Parla di…", pos))
	if labels.is_empty():
		return
	hud.show_pie(pos, other.display_name(), labels, func(i): cbs[i].call())


func main_lot() -> Lot:
	return lot


func _social_menu(sim: Sim, other: Sim, cat: String, pos: Vector2) -> void:
	var items := Socialita.menu(sim, other, cat)
	if items.is_empty():
		Game.notify("Niente da fare qui, per ora.")
		return
	hud.show_pie(pos, cat, items.map(func(x): return x.get("short", x.label)), func(i):
		var ad: Dictionary = items[i]
		if ad.has("blocked"):
			Game.notify("%s: %s." % [Lang.t(Socialita.action(ad.id).get("label", ad.label)), Lang.t(ad.blocked)])
			return
		sim.enqueue(SimAction.social(other, ad)))


func _special_action(kind: String, label: String, target: Sim) -> SimAction:
	var a := SimAction.new()
	a.kind = kind
	a.label = label
	a.target_sim = target
	return a


## Azioni che richiedono un'abilità minima (smanettare col fornello: Manualità 5).
static func _skill_ok(sim: Sim, ad: Dictionary) -> bool:
	if sim == null or not ad.has("min_skill"):
		return true
	for k in ad.min_skill:
		if float(sim.skills.get(k, 0.0)) < float(ad.min_skill[k]):
			return false
	return true


func _click_furniture(f: Furniture, pos: Vector2) -> void:
	var sim: Sim = Game.selected_sim
	var acts: Array = []
	var over: Array = Game.director.menu_override(f) if Game.director else []
	for ad in (over if not over.is_empty() else f.def.actions):
		if ad.get("special", "") == "job" and sim and not sim.job.is_empty():
			continue
		if Game.director == null and (ad.has("requires_event") or ad.has("requires_curse")):
			continue
		if Game.director and not Game.director.action_ok(f, ad):
			continue
		if not _skill_ok(sim, ad):
			continue
		if ad.get("special", "") == "make_bed" and (f.blanket_fold() < 0.3 or not f.occupants().is_empty()):
			continue      # il letto è già fatto (o c'è qualcuno dentro)
		acts.append(ad)
	if over.is_empty():
		acts = CucinaStato.extra_actions(f) + acts
	if f.def.has("garden"):
		acts = Giardino.menu(f)
	if f.def_id == "frigorifero" and not Cucina.has_spoiled():
		acts = acts.filter(func(a): return a.id != "butta_cibo")
	if f.def_id == "cestino":
		var fill := int(f.get_meta("fill", 0))
		acts = acts.map(func(a): return a.merged({"label": "Svuota il cestino (%d/%d)" % [fill, Cucina.BIN_SIZE]}, true))
	var labels: Array = acts.map(func(a): return Cucina.shop_label() if a.get("expand", "") == "shop" else (Game.director.action_label(f, a) if Game.director else a.label))
	var makers: Array = acts.map(func(ad): return func(): return SimAction.use(f, ad))
	# la TV si può guardare anche seduti, se nella stessa stanza c'è un divano o una sedia
	if f.has_screen() and f.def_id == "tv" and sim and over.is_empty():
		var seated := Interazioni.tv_seat_action(lot, f, sim)
		if seated:
			labels.append(seated.label)
			makers.append(func(): return Interazioni.tv_seat_action(lot, f, sim))
	if f.def_id == "telefono" and Game.quartiere and Game.quartiere.debt_ringing:
		labels.push_front("Rispondi al telefono")
		var ansd := {"id": "rispondi", "label": "Rispondi al telefono", "dur": 4.0, "fx": {}, "use": "near", "pose": "phone", "prop": "cornetta", "special": "answer_debt"}
		makers.push_front(func(): return SimAction.use(f, ansd))
	if f.def_id == "telefono" and Game.inquietudini and Game.inquietudini.is_ringing():
		labels.push_front("Rispondi al telefono")
		var ans := {"id": "rispondi", "label": "Rispondi al telefono", "dur": 4.0, "fx": {}, "use": "near", "pose": "phone", "prop": "cornetta", "special": "answer_ghost"}
		makers.push_front(func(): return SimAction.use(f, ans))
	if f.def_id == "telefono":
		# si chiamano solo gli amici (vicini conosciuti), e solo se rispondono
		var base: Dictionary = f.def.actions[0]
		var keep_l: Array = []
		var keep_m: Array = []
		for i in labels.size():
			if not labels[i].begins_with("Chiama un amico"):
				keep_l.append(labels[i])
				keep_m.append(makers[i])
		labels = keep_l
		makers = keep_m
		var friends := Game.neighbors.filter(func(e): return e.get("phone", false))
		if friends.is_empty():
			labels.push_front("Rubrica vuota")
			makers.push_front(func():
				Game.notify("La rubrica è vuota: basta parlare una volta con un vicino per avere il suo numero.")
				return null)
		for e in friends:
			var call := base.duplicate()
			call.friend = e.name
			call.label = "Chiama %s" % e.name
			labels.append("Chiama %s (amicizia %d)" % [e.name, int(e.friend)])
			makers.append(func(): return SimAction.use(f, call))
			var inv := base.duplicate()
			inv.friend = e.name
			inv.special = "invite_friend"
			inv.label = "Invita %s" % e.name
			inv.dur = 10.0
			labels.append("Invita %s a casa" % e.name)
			makers.append(func(): return SimAction.use(f, inv))
	var qm = Game.director.module("quadro") if Game.director else null
	if f.def_id == "cavalletto" and over.is_empty() and qm and QuadroSenzaNome.is_nameless(f):
		# il quadro senza nome non si vende e non si toglie
		labels.clear()
		makers.clear()
		for e in qm.easel_menu(f):
			var ead: Dictionary = e[1]
			labels.append(e[0])
			makers.append(func(): return SimAction.use(f, ead))
	elif f.def_id == "cavalletto" and over.is_empty():
		# il quadro si fa in più sessioni: continua, ricomincia o vendi
		labels.clear()
		makers.clear()
		var paint: Dictionary = f.def.actions[0]
		if f.painting.is_empty() and qm:
			var nl: Dictionary = QuadroSenzaNome.PAINT_AD
			labels.append("Dipingi il quadro senza nome")
			makers.append(func(): return SimAction.use(f, nl))
		if f.painting.is_empty():
			labels.append("Dipingi un nuovo quadro")
			makers.append(func(): return SimAction.use(f, paint))
		elif not f.painting_done():
			labels.append("Continua il quadro (%d%%)" % int(f.painting_progress() * 100.0))
			makers.append(func(): return SimAction.use(f, paint))
			labels.append("Ricomincia da capo")
			makers.append(func():
				f.clear_painting()
				return SimAction.use(f, paint))
		else:
			var sell := {"id": "vendi_quadro", "label": "Vendi il quadro", "dur": 5.0, "fx": {}, "use": "near", "pose": "use", "special": "sell_painting"}
			labels.append("Vendi «%s» (%s)" % [f.painting_title(), Game.format_money(int(f.painting.get("value", 0)))])
			makers.append(func(): return SimAction.use(f, sell))
			labels.append("Toglilo e inizia un nuovo quadro")
			makers.append(func():
				f.clear_painting()
				return SimAction.use(f, paint))
	if f.def_id == "cassetta_posta" and not Game.bills.is_empty():
		var pay := {"id": "paga", "label": "Paga le bollette (%s)" % Game.format_money(Interazioni.bills_total()), "dur": 4.0, "fx": {}, "use": "near", "pose": "use", "special": "pay_bills"}
		labels.append(pay.label)
		makers.append(func(): return SimAction.use(f, pay))
	if labels.is_empty():
		hud.show_pie(pos, f.def.name, [], func(_i): pass)
		return
	hud.show_pie(pos, f.def.name, labels, func(i):
		if sim:
			var a: SimAction = makers[i].call()
			if a:
				sim.enqueue(a))
