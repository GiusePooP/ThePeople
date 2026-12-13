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
	if sim and other.npc and other.has_meta("sneak") and not sim.npc:
		# il ladro: lo si può solo affrontare (vince chi ha più Fisico)
		var fis := int(float(sim.skills.get("fisico", 0.0)))
		labels.append("Affronta il ladro (Fisico %d)" % fis)
		cbs.append(func(): sim.enqueue(_special_action("fight_thief", "Affronta il ladro", other)))
		hud.show_pie(pos, "Ladro", labels, func(i): cbs[i].call())
		return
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
	# la TV si guarda sempre seduti, se nella stanza c'è un posto libero; altrimenti in piedi, davanti
	if f.has_screen() and f.kind() == "tv" and sim and over.is_empty():
		for i in acts.size():
			if acts[i].get("id", "") == "guarda":
				var ad: Dictionary = acts[i]
				makers[i] = func():
					var seated := Interazioni.tv_seat_action(lot, f, sim)
					return seated if seated else SimAction.use(f, ad)
	if f.def_id == "telefono" and Game.quartiere and Game.quartiere.debt_ringing:
		labels.push_front("Rispondi al telefono")
		var ansd := {"id": "rispondi", "label": "Rispondi al telefono", "dur": 4.0, "fx": {}, "use": "near", "pose": "phone", "prop": "cornetta", "special": "answer_debt"}
		makers.push_front(func(): return SimAction.use(f, ansd))
	if f.def_id == "telefono" and Game.inquietudini and Game.inquietudini.is_ringing():
		labels.push_front("Rispondi al telefono")
		var ans := {"id": "rispondi", "label": "Rispondi al telefono", "dur": 4.0, "fx": {}, "use": "near", "pose": "phone", "prop": "cornetta", "special": "answer_ghost"}
		makers.push_front(func(): return SimAction.use(f, ans))
	if f.def_id == "telefono":
		# il telefono è a sottomenù: amici, emergenze, servizi, lavoro, scherzo
		var by_id := {}
		var top_l: Array = []
		var top_m: Array = []
		for i in labels.size():
			if i < makers.size() and str(labels[i]).begins_with("Rispondi"):
				top_l.append(labels[i])
				top_m.append(makers[i])
		for ad in acts:
			by_id[str(ad.get("id", ""))] = [Game.director.action_label(f, ad) if Game.director else ad.label, ad]
		_phone_menu(f, sim, pos, top_l, top_m, by_id)
		return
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


# --- telefono a sottomenù ---------------------------------------------------------

## Menù principale del telefono; ogni voce "…" apre un sottomenù con "Indietro".
func _phone_menu(f: Furniture, sim: Sim, pos: Vector2, top_l: Array, top_m: Array, by_id: Dictionary) -> void:
	var labels: Array = top_l.duplicate()
	var makers: Array = top_m.duplicate()
	var use := func(id: String) -> Callable:
		return func(): return SimAction.use(f, by_id[id][1])
	var reopen := func(): _phone_menu(f, sim, pos, top_l, top_m, by_id)
	labels.append("Chiama un amico…")
	makers.append(func(): _phone_friends(f, sim, pos, reopen); return null)
	labels.append("Chiama emergenza…")
	makers.append(func():
		_phone_sub(f, sim, pos, "Emergenza", ["pompieri", "polizia", "medico"], by_id, reopen)
		return null)
	labels.append("Chiama servizio…")
	makers.append(func():
		_phone_sub(f, sim, pos, "Servizi", ["idraulico", "elettricista", "informatico", "disinfestazione", "domestica", "giornale", "ordina", "pizza"], by_id, reopen)
		return null)
	if sim and not sim.job.is_empty():
		labels.append("Chiama il lavoro…")
		makers.append(func():
			_phone_sub(f, sim, pos, "Lavoro", ["giorno_libero", "malato", "licenziati"], by_id, reopen)
			return null)
	if by_id.has("scherzo"):
		labels.append(by_id.scherzo[0])
		makers.append(use.call("scherzo"))
	hud.show_pie(pos, f.def.name, labels, func(i):
		var a = makers[i].call()
		if a is SimAction and sim:
			sim.enqueue(a))


func _phone_sub(f: Furniture, sim: Sim, pos: Vector2, title: String, ids: Array, by_id: Dictionary, back: Callable) -> void:
	var labels: Array = []
	var makers: Array = []
	for id in ids:
		if by_id.has(id):
			var ad: Dictionary = by_id[id][1]
			if id == "giornale":
				labels.append("Riattiva il giornale" if Visite.paper_off() else "Annulla il giornale")
			else:
				labels.append(by_id[id][0])
			if id == "licenziati":
				makers.append(func():
					ChoiceUi.ask("Licenziarsi", "Vuoi davvero licenziarti? %s perderà il lavoro." % (sim.sim_name if sim else ""), [
						{"label": "Sì, mi licenzio", "fn": func():
							if sim:
								sim.enqueue(SimAction.use(f, ad))
							return ""},
						{"label": "No, ci ripenso", "fn": func(): return ""}], 1)
					return null)
			else:
				makers.append(func(): return SimAction.use(f, ad))
	labels.append("Indietro")
	makers.append(func(): back.call(); return null)
	hud.show_pie(pos, title, labels, func(i):
		var a = makers[i].call()
		if a is SimAction and sim:
			sim.enqueue(a))


## Chiama un amico… → elenco dei Sim con il numero → per ciascuno: parla o invita.
func _phone_friends(f: Furniture, sim: Sim, pos: Vector2, back: Callable) -> void:
	var base: Dictionary = f.def.actions[0]
	var friends := Game.neighbors.filter(func(e): return e.get("phone", false))
	var labels: Array = []
	var makers: Array = []
	if friends.is_empty():
		Game.notify("La rubrica è vuota: basta parlare una volta con un vicino per avere il suo numero.")
		back.call()
		return
	var me := func(): _phone_friends(f, sim, pos, back)
	for e in friends:
		var fr: Dictionary = e
		labels.append("%s (%+d)" % [fr.name, int(fr.friend)])
		makers.append(func():
			var call := base.duplicate()
			call.friend = fr.name
			call.label = "Chiama %s" % fr.name
			var inv := base.duplicate()
			inv.friend = fr.name
			inv.special = "invite_friend"
			inv.label = "Invita %s" % fr.name
			inv.dur = 10.0
			hud.show_pie(pos, str(fr.name), ["Parla con %s" % fr.name, "Invita %s a casa" % fr.name, "Indietro"], func(j):
				if j == 0 and sim:
					sim.enqueue(SimAction.use(f, call))
				elif j == 1 and sim:
					sim.enqueue(SimAction.use(f, inv))
				else:
					me.call())
			return null)
	labels.append("Indietro")
	makers.append(func(): back.call(); return null)
	hud.show_pie(pos, "Chiama un amico", labels, func(i):
		var a = makers[i].call()
		if a is SimAction and sim:
			sim.enqueue(a))
