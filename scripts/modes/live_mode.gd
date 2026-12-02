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
	if sim and ev == "doppelganger" and other.npc:
		labels.append("Caccia via di casa")
		cbs.append(func(): sim.enqueue(_special_action("banish", "Caccia via %s" % other.sim_name, other)))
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
	var labels: Array = acts.map(func(a): return a.label)
	var makers: Array = acts.map(func(ad): return func(): return SimAction.use(f, ad))
	# la TV si può guardare anche seduti, se nella stessa stanza c'è un divano o una sedia
	if f.has_screen() and f.def_id == "tv" and sim:
		var seated := Interazioni.tv_seat_action(lot, f, sim)
		if seated:
			labels.append(seated.label)
			makers.append(func(): return Interazioni.tv_seat_action(lot, f, sim))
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
