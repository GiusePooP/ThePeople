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
			hud.show_pie(pos, "Giornale", ["Leggi il giornale", "Cerca lavoro", "Buttalo via"], func(i):
				if sim:
					sim.enqueue(SimAction.paper(paper, ["newspaper", "job", "trash"][i])))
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
		sim.enqueue(SimAction.goto(c))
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
		cbs.append(func(): sim.enqueue(_special_action("let_in", "Apri la porta a %s" % other.sim_name, other)))
	if sim and (other.abduct > 0.0 or other.is_stunned()):
		labels.append("Tira giù!")
		cbs.append(func(): sim.enqueue(_special_action("rescue", "Tira giù %s" % other.sim_name, other)))
	if sim and ev == "doppelganger" and other.is_fake and Game.director.active.phase == "inside":
		labels.append("Uccidi lo skinwalker")
		cbs.append(func(): sim.enqueue(_special_action("kill", "Uccidi lo skinwalker", other)))
	if sim:
		for ad in Catalog.SOCIAL_ACTIONS:
			labels.append(ad.label)
			cbs.append(func(): sim.enqueue(SimAction.social(other, ad)))
	if labels.is_empty():
		return
	hud.show_pie(pos, other.sim_name, labels, func(i): cbs[i].call())


func _special_action(kind: String, label: String, target: Sim) -> SimAction:
	var a := SimAction.new()
	a.kind = kind
	a.label = label
	a.target_sim = target
	return a


func _click_furniture(f: Furniture, pos: Vector2) -> void:
	var sim: Sim = Game.selected_sim
	var acts: Array = []
	for ad in f.def.actions:
		if ad.get("special", "") == "job" and sim and not sim.job.is_empty():
			continue
		if ad.has("requires_event") and (Game.director == null or Game.director.active_id() != ad.requires_event):
			continue
		acts.append(ad)
	if f.def.has("garden"):
		acts = Giardino.menu(f)
	if f.def_id == "frigorifero" and not Cucina.has_spoiled():
		acts = acts.filter(func(a): return a.id != "butta_cibo")
	if f.def_id == "cestino":
		var fill := int(f.get_meta("fill", 0))
		acts = acts.map(func(a): return a.merged({"label": "Svuota il cestino (%d/%d)" % [fill, Cucina.BIN_SIZE]}, true))
	var labels: Array = acts.map(func(a): return Cucina.shop_label() if a.get("expand", "") == "shop" else a.label)
	var makers: Array = acts.map(func(ad): return func(): return SimAction.use(f, ad))
	# la TV si può guardare anche seduti, se nella stessa stanza c'è un divano o una sedia
	if f.has_screen() and f.def_id == "tv" and sim:
		var seated := Interazioni.tv_seat_action(lot, f, sim)
		if seated:
			labels.append(seated.label)
			makers.append(func(): return Interazioni.tv_seat_action(lot, f, sim))
	if f.def_id == "telefono" and Game.inquietudini and Game.inquietudini.is_ringing():
		labels.push_front("Rispondi al telefono")
		var ans := {"id": "rispondi", "label": "Rispondi al telefono", "dur": 4.0, "fx": {}, "use": "near", "pose": "use", "special": "answer_ghost"}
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
		var friends := Game.neighbors.filter(func(e): return float(e.friend) >= 20.0)
		if friends.is_empty():
			labels.push_front("Nessun amico da chiamare")
			makers.push_front(func():
				Game.notify("Non avete ancora amici da chiamare: chiacchierate con i vicini quando passano.")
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
	if f.def_id == "cavalletto":
		# il quadro si fa in più sessioni: continua, ricomincia o vendi
		labels.clear()
		makers.clear()
		var paint: Dictionary = f.def.actions[0]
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
