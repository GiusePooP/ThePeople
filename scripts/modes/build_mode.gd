class_name BuildMode
extends Node
## Modalità Costruisci: muri, porte, finestre, pavimenti, pittura e demolizione.
##
## Strumenti:
##  wall     trascina tra due vertici della griglia per tirare su un muro
##  door     clic su uno spigolo per una porta (crea anche il muro se manca)
##  window   clic su uno spigolo per una finestra
##  floor    trascina un rettangolo di celle (param = tipo di pavimento, -1 = rimuovi)
##  paint    clic su un muro per dipingerlo (param = colore)
##  demolish trascina tra due vertici per abbattere i muri

var camera: CameraRig
var lot: Lot
var hud: Hud

var tool: String = "wall"
var param: int = 0
var _dragging := false
var _start_v := Vector2i.ZERO
var _start_c := Vector2i.ZERO
var _preview: Node3D
var _mat_ok: StandardMaterial3D
var _mat_bad: StandardMaterial3D


func setup(c: CameraRig, l: Lot, h: Hud) -> void:
	camera = c
	lot = l
	hud = h
	_preview = Node3D.new()
	lot.add_child(_preview)
	_mat_ok = StandardMaterial3D.new()
	_mat_ok.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	_mat_ok.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	_mat_ok.albedo_color = Color(0.45, 0.85, 1.0, 0.5)
	_mat_bad = _mat_ok.duplicate()
	_mat_bad.albedo_color = Color(1.0, 0.4, 0.3, 0.5)


func enter() -> void:
	lot.set_grid(true)
	set_tool(tool, param)


func exit() -> void:
	_dragging = false
	_clear_preview()
	lot.set_grid(false)
	hud.set_hint("")


func set_tool(t: String, p: int = 0) -> void:
	tool = t
	param = p
	_dragging = false
	_clear_preview()
	var hints := {
		"wall": "Trascina lungo la griglia per costruire un muro (%s al metro)" % Game.format_money(Catalog.WALL_PRICE),
		"door": "Clic su uno spigolo per mettere una porta (%s)" % Game.format_money(Catalog.DOOR_PRICE),
		"window": "Clic su uno spigolo per mettere una finestra (%s)" % Game.format_money(Catalog.WINDOW_PRICE),
		"floor": "Trascina per stendere il pavimento" if p >= 0 else "Trascina per togliere il pavimento",
		"paint": "Clic su un muro per dipingerlo",
		"demolish": "Trascina lungo i muri da abbattere",
	}
	hud.set_hint(hints.get(t, ""))


func handle_input(event: InputEvent) -> bool:
	if event.is_action_pressed("cancel"):
		_dragging = false
		_clear_preview()
		return true
	if event is InputEventMouseButton and event.button_index == MOUSE_BUTTON_LEFT:
		var gp = camera.ground_point(event.position)
		if event.pressed:
			if tool == "paint":
				_paint(event.position)
				return true
			if gp == null:
				return true
			if tool in ["door", "window"]:
				_place_opening(Lot.edge_at(gp))
				return true
			_dragging = true
			_start_v = Lot.vertex_at(gp)
			_start_c = Lot.cell_at(gp)
			_update_preview(gp)
		elif _dragging:
			_dragging = false
			_clear_preview()
			if gp != null:
				_commit(gp)
		return true
	if event is InputEventMouseMotion:
		var gp = camera.ground_point(event.position)
		if gp == null:
			return false
		if _dragging:
			_update_preview(gp)
		elif tool in ["door", "window"]:
			_preview_edge(Lot.edge_at(gp))
		return false
	return false


# --- azioni ------------------------------------------------------------------

func _commit(gp: Vector3) -> void:
	match tool:
		"wall":
			var edges := Lot.edges_on_line(_start_v, Lot.vertex_at(gp))
			var new_edges: Array = []
			for e in edges:
				if not lot.walls.has(e) and lot.wall_error(e) == "":
					new_edges.append(e)
			if new_edges.is_empty():
				return
			if Game.spend(new_edges.size() * Catalog.WALL_PRICE):
				lot.set_walls_batch(new_edges, "wall", param)
		"demolish":
			var n := lot.remove_walls(Lot.edges_on_line(_start_v, Lot.vertex_at(gp)))
			if n > 0:
				Game.earn(int(n * Catalog.WALL_PRICE * 0.5))
		"floor":
			var cells := _rect_cells(_start_c, Lot.cell_at(gp))
			if param < 0:
				lot.set_floors(cells, -1)
				return
			var todo: Array = cells.filter(func(c): return lot.floors.get(c, -1) != param)
			if todo.is_empty():
				return
			if Game.spend(todo.size() * int(Catalog.FLOORS[param].price)):
				lot.set_floors(todo, param)


func _place_opening(e: Vector3i) -> void:
	var err := lot.wall_error(e)
	if err != "":
		Game.notify(err + ".")
		return
	var cur: Dictionary = lot.walls.get(e, {})
	if cur.get("type", "") == tool:
		return
	var price: int = Catalog.DOOR_PRICE if tool == "door" else Catalog.WINDOW_PRICE
	if cur.is_empty():
		price += Catalog.WALL_PRICE
	if Game.spend(price):
		lot.set_wall(e, tool)


func _paint(pos: Vector2) -> void:
	var hit := camera.pick(pos, Lot.LAYER_WALLS)
	if hit.is_empty() or not hit.collider.has_meta("edge"):
		return
	lot.paint_wall(hit.collider.get_meta("edge"), param)


# --- anteprima ---------------------------------------------------------------

func _update_preview(gp: Vector3) -> void:
	_clear_preview()
	match tool:
		"wall", "demolish":
			var edges := Lot.edges_on_line(_start_v, Lot.vertex_at(gp))
			var count := 0
			for e in edges:
				var ok := true
				if tool == "wall":
					ok = not lot.walls.has(e) and lot.wall_error(e) == ""
					if ok:
						count += 1
				else:
					ok = lot.walls.has(e)
					if ok:
						count += 1
				_edge_box(e, ok if tool == "wall" else not ok)
			if tool == "wall":
				hud.set_hint("%d m di muro · %s" % [count, Game.format_money(count * Catalog.WALL_PRICE)])
			else:
				hud.set_hint("%d muri da abbattere" % count)
		"floor":
			var cells := _rect_cells(_start_c, Lot.cell_at(gp))
			for c in cells:
				var mi := MeshInstance3D.new()
				var b := BoxMesh.new()
				b.size = Vector3(0.96, 0.02, 0.96)
				mi.mesh = b
				mi.material_override = _mat_ok if param >= 0 else _mat_bad
				mi.position = Lot.cell_center(c) + Vector3(0, 0.05, 0)
				_preview.add_child(mi)
			if param >= 0:
				hud.set_hint("%d celle · %s" % [cells.size(), Game.format_money(cells.size() * int(Catalog.FLOORS[param].price))])


func _preview_edge(e: Vector3i) -> void:
	_clear_preview()
	if Lot.edge_valid(e):
		_edge_box(e, lot.wall_error(e) == "")


func _edge_box(e: Vector3i, ok: bool) -> void:
	var mi := MeshInstance3D.new()
	var b := BoxMesh.new()
	var h := lot.wall_height(e)
	b.size = Vector3(1.0, h + 0.05, Lot.WALL_T + 0.06)
	mi.mesh = b
	mi.material_override = _mat_ok if ok else _mat_bad
	mi.position = (Vector3(e.x + 0.5, h * 0.5, e.y) if e.z == 0 else Vector3(e.x, h * 0.5, e.y + 0.5))
	mi.rotation.y = 0.0 if e.z == 0 else PI * 0.5
	_preview.add_child(mi)


func _clear_preview() -> void:
	for c in _preview.get_children():
		c.queue_free()


static func _rect_cells(a: Vector2i, b: Vector2i) -> Array:
	var out: Array = []
	for x in range(mini(a.x, b.x), maxi(a.x, b.x) + 1):
		for y in range(mini(a.y, b.y), maxi(a.y, b.y) + 1):
			var c := Vector2i(x, y)
			if Lot.in_bounds(c):
				out.append(c)
	return out
