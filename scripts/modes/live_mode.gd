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
	var labels: Array = ["Controlla %s" % other.sim_name]
	for ad in Catalog.SOCIAL_ACTIONS:
		labels.append(ad.label)
	hud.show_pie(pos, other.sim_name, labels, func(i):
		if i == 0:
			Game.select_sim(other)
		elif sim:
			sim.enqueue(SimAction.social(other, Catalog.SOCIAL_ACTIONS[i - 1])))


func _click_furniture(f: Furniture, pos: Vector2) -> void:
	var sim: Sim = Game.selected_sim
	var acts: Array = []
	for ad in f.def.actions:
		if ad.get("special", "") == "job" and sim and not sim.job.is_empty():
			continue
		acts.append(ad)
	var labels: Array = acts.map(func(a): return a.label)
	if labels.is_empty():
		hud.show_pie(pos, f.def.name, [], func(_i): pass)
		return
	hud.show_pie(pos, f.def.name, labels, func(i):
		if sim:
			sim.enqueue(SimAction.use(f, acts[i])))
