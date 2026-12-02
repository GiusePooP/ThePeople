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
##  demolish clic su un muro, una porta o una finestra per toglierla; trascina
##           un rettangolo per demolire muri e pavimenti al suo interno
##  Ctrl+Z annulla l'ultima modifica.

var camera: CameraRig
var buy: BuyMode                     # per piantare: si piazza come un oggetto
var lot: Lot
var hud: Hud
var history: EditHistory

var tool: String = "wall"
var param: int = 0
var _dragging := false
var _start_v := Vector2i.ZERO
var _start_c := Vector2i.ZERO
var _preview: Node3D
var _mat_ok: StandardMaterial3D
var _mat_bad: StandardMaterial3D


func setup(c: CameraRig, l: Lot, h: Hud, hist: EditHistory) -> void:
	camera = c
	lot = l
	hud = h
	history = hist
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
	if buy and buy.holding_id != "":
		buy.cancel()
	_dragging = false
	_clear_preview()
	lot.set_grid(false)
	hud.set_hint("")


func set_tool(t: String, p: int = 0) -> void:
	if buy and (t != "plant" or p < 0) and buy.holding_id != "":
		buy.cancel()
	tool = t
	param = p
	if t == "plant":
		_dragging = false
		_clear_preview()
		if buy and p >= 0 and p < Giardino.IDS.size():
			buy.hold(Giardino.IDS[p])
		hud.set_hint("Clic per piantare · sul pavimento diventa una pianta in vaso (Shift: in vaso anche fuori) · gli alberi solo all'aperto")
		return
	_dragging = false
	_clear_preview()
	var hints := {
		"wall": "Trascina lungo la griglia per costruire un muro (%s al metro)" % Game.format_money(Catalog.WALL_PRICE),
		"door": "Clic su uno spigolo per mettere una porta (%s)" % Game.format_money(Catalog.DOOR_PRICE),
		"window": "Clic su uno spigolo per mettere una finestra (%s)" % Game.format_money(Catalog.WINDOW_PRICE),
		"floor": "Trascina per stendere il pavimento" if p >= 0 else "Trascina per togliere il pavimento",
		"paint": "Clic su un muro per dipingerlo",
		"demolish": "Clic su un muro per abbatterlo · trascina un rettangolo per demolire muri e pavimenti",
	}
	hud.set_hint(hints.get(t, ""))


func handle_input(event: InputEvent) -> bool:
	if tool == "plant" and buy:
		return buy.handle_input(event)
	if event.is_action_pressed("undo"):
		_dragging = false
		_clear_preview()
		history.undo()
		return true
	if event.is_action_pressed("cancel"):
		if not _dragging:
			return false
		_dragging = false
		_clear_preview()
		return true
	if event is InputEventMouseButton and event.button_index == MOUSE_BUTTON_LEFT:
		var gp = camera.ground_point(event.position)
		if event.pressed:
			if tool == "paint":
				_paint(event.position)
				return true
			if tool == "demolish":
				var hit := camera.pick(event.position, Lot.LAYER_WALLS)
				if not hit.is_empty() and hit.collider.has_meta("edge"):
					_demolish([hit.collider.get_meta("edge")], [])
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
	var snap := history.snapshot()
	var before := str(snap.lot.hash()) + str(snap.money)
	_apply_commit(gp)
	var after := history.snapshot()
	if str(after.lot.hash()) + str(after.money) != before:
		history.push(snap)


func _apply_commit(gp: Vector3) -> void:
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
			var cells := _rect_cells(_start_c, Lot.cell_at(gp))
			_demolish_raw(_rect_edges(_start_c, Lot.cell_at(gp)), cells)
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


## Demolisce muri (con porte e finestre) e pavimenti, rimborsando metà del prezzo.
func _demolish(edges: Array, cells: Array) -> void:
	var snap := history.snapshot()
	if _demolish_raw(edges, cells):
		history.push(snap)


func _demolish_raw(edges: Array, cells: Array) -> bool:
	var refund := 0
	var walls_gone: Array = []
	for e in edges:
		if lot.walls.has(e):
			var w: Dictionary = lot.walls[e]
			refund += Catalog.WALL_PRICE + (Catalog.DOOR_PRICE if w.type == "door" else Catalog.WINDOW_PRICE if w.type == "window" else 0)
			walls_gone.append(e)
	var floors_gone: Array = []
	for c in cells:
		if lot.floors.has(c):
			refund += int(Catalog.FLOORS[lot.floors[c]].price)
			floors_gone.append(c)
	if walls_gone.is_empty() and floors_gone.is_empty():
		return false
	lot.remove_walls(walls_gone)
	if not floors_gone.is_empty():
		lot.set_floors(floors_gone, -1)
	Game.earn(int(refund * 0.5))
	Audio.sfx("sting_3", -18.0, 1.8)
	return true


static func _rect_edges(a: Vector2i, b: Vector2i) -> Array:
	var x0 := mini(a.x, b.x)
	var x1 := maxi(a.x, b.x)
	var y0 := mini(a.y, b.y)
	var y1 := maxi(a.y, b.y)
	var out: Array = []
	for x in range(x0, x1 + 1):
		for z in range(y0, y1 + 2):
			out.append(Vector3i(x, z, 0))
	for x in range(x0, x1 + 2):
		for z in range(y0, y1 + 1):
			out.append(Vector3i(x, z, 1))
	return out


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
	var snap := history.snapshot()
	if Game.spend(price):
		lot.set_wall(e, tool)
		history.push(snap)


func _paint(pos: Vector2) -> void:
	var hit := camera.pick(pos, Lot.LAYER_WALLS)
	if hit.is_empty() or not hit.collider.has_meta("edge"):
		return
	var e: Vector3i = hit.collider.get_meta("edge")
	if lot.walls.has(e) and lot.walls[e].color != param:
		history.push(history.snapshot())
		lot.paint_wall(e, param)


# --- anteprima ---------------------------------------------------------------

func _update_preview(gp: Vector3) -> void:
	_clear_preview()
	match tool:
		"demolish":
			var cells := _rect_cells(_start_c, Lot.cell_at(gp))
			var nw := 0
			for e in _rect_edges(_start_c, Lot.cell_at(gp)):
				if lot.walls.has(e):
					_edge_box(e, false)
					nw += 1
			var nf := 0
			for c in cells:
				if lot.floors.has(c):
					nf += 1
					var mi := MeshInstance3D.new()
					var b := BoxMesh.new()
					b.size = Vector3(0.96, 0.02, 0.96)
					mi.mesh = b
					mi.material_override = _mat_bad
					mi.position = Lot.cell_center(c) + Vector3(0, 0.05, 0)
					_preview.add_child(mi)
			hud.set_hint("Da demolire: %d muri, %d celle di pavimento" % [nw, nf])
		"wall":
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
