class_name BuildMode
extends Node
## Modalità Costruisci: muri, porte, finestre, pavimenti, pittura e demolizione.
##
## Strumenti:
##  wall     trascina tra due vertici della griglia per tirare su un muro
##  door     clic su un muro per metterci una porta (param = modello)
##  window   clic su un muro per metterci una finestra (param = modello)
##  floor    trascina un rettangolo di celle (param = tipo di pavimento)
##  paint    clic su un muro per dipingerlo (param = colore)
##  terrain  trascina un rettangolo di celle per dipingere il terreno (param = tipo, 0 = prato)
##  Ctrl + strumento = demolisci: Muro toglie i muri (con porte e finestre),
##  Porta solo le porte, Finestra solo le finestre, Pavimento i pavimenti.
##  Ctrl+Z annulla l'ultima modifica.

var camera: CameraRig
var buy: BuyMode                     # per piantare: si piazza come un oggetto
var lot: Lot
var hud: Hud
var history: EditHistory

var tool: String = "wall"
var param: int = 0
var _dragging := false
var _del := false                  # trascinamento iniziato con Ctrl: si demolisce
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
	if _wall_cursor and is_instance_valid(_wall_cursor):
		_wall_cursor.visible = false
	if buy and buy.holding_id != "":
		buy.cancel()
	_dragging = false
	_clear_preview()
	lot.set_grid(false)
	hud.set_hint("")


## Cambio di piano: anteprime e strumenti lavorano sul piano guardato.
func set_lot(l: Lot) -> void:
	if l == lot:
		return
	_dragging = false
	_clear_preview()
	lot.set_grid(false)
	lot = l
	if _preview and is_instance_valid(_preview):
		_preview.reparent(lot, false)
	if _wall_cursor and is_instance_valid(_wall_cursor):
		_wall_cursor.reparent(lot, false)
	if Game.mode == "build":
		lot.set_grid(true)
		if tool == "stairs" and buy:
			buy.hold("scale")


func set_tool(t: String, p: int = 0) -> void:
	if buy and (t not in ["plant", "stairs"] or p < 0) and buy.holding_id != "":
		buy.cancel()
	tool = t
	param = p
	if t == "stairs":
		_dragging = false
		_clear_preview()
		if buy:
			buy.hold("scale")
		hud.set_hint("Clic per mettere le scale (%s): salgono verso il retro, si arriva nella cella dietro l'ultimo gradino · R ruota · servono il pavimento sopra" % Game.format_money(int(Catalog.DEFS["scale"].price)))
		return
	if t == "roof":
		_dragging = false
		_clear_preview()
		if Game.piani and Game.piani.view != Piani.ROOF_VIEW:
			Game.piani.set_view(Piani.ROOF_VIEW)
		hud.set_hint("I tetti seguono da soli i muri esterni: scegli il tipo, la pendenza, il colmo e il colore delle tegole")
		return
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
		"wall": "Trascina lungo la griglia per costruire un muro (%s al metro) · Ctrl: demolisci" % Game.format_money(Catalog.WALL_PRICE),
		"door": "Clic su un muro per metterci una porta (%s) · Ctrl: togli la porta" % Game.format_money(Catalog.DOOR_PRICE),
		"window": "Clic su un muro per metterci una finestra (%s) · Ctrl: togli la finestra" % Game.format_money(Catalog.WINDOW_PRICE),
		"floor": "Trascina per stendere il pavimento · Shift: tutta la stanza · Ctrl: togli il pavimento",
		"paint": "Clic su un muro per dipingerne il lato · Shift: tutta la stanza",
		"terrain": "Trascina per dipingere il terreno (terra, ghiaia, sabbia...) · Ctrl: torna prato",
	}
	hud.set_hint(hints.get(t, ""))


## Il puntatore dei muri, come nel primo The Sims: un paletto alto quanto un muro
## sull'incrocio della griglia sotto il mouse (verde: costruisci; rosso con Ctrl:
## demolisci), così si vede sempre da dove parte e dove arriva il muro.
var _wall_cursor: Node3D
var _cursor_mat: StandardMaterial3D

func _update_wall_cursor(screen: Vector2, ctrl: bool) -> void:
	if tool != "wall":
		if _wall_cursor:
			_wall_cursor.visible = false
		return
	var gp = camera.ground_point(screen)
	if gp == null:
		if _wall_cursor:
			_wall_cursor.visible = false
		return
	if _wall_cursor == null or not is_instance_valid(_wall_cursor):
		_wall_cursor = Node3D.new()
		_cursor_mat = StandardMaterial3D.new()
		_cursor_mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
		_cursor_mat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
		_cursor_mat.no_depth_test = true
		_cursor_mat.render_priority = 3
		var post := MeshInstance3D.new()
		post.mesh = MeshUtil.box(Vector3(0.08, Lot.WALL_H, 0.08))
		post.position.y = Lot.WALL_H * 0.5
		post.material_override = _cursor_mat
		_wall_cursor.add_child(post)
		var tip := MeshInstance3D.new()
		tip.mesh = HorrorEntity.cyl(0.0, 0.16, 0.3, 4)
		tip.rotation.x = PI
		tip.position.y = Lot.WALL_H + 0.2
		tip.material_override = _cursor_mat
		_wall_cursor.add_child(tip)
		var ring := MeshInstance3D.new()
		var tm := TorusMesh.new()
		tm.inner_radius = 0.18
		tm.outer_radius = 0.26
		ring.mesh = tm
		ring.position.y = 0.04
		ring.material_override = _cursor_mat
		_wall_cursor.add_child(ring)
		lot.add_child(_wall_cursor)
	var v: Vector2i = Lot.vertex_at(gp)
	_wall_cursor.position = Vector3(v.x, 0.0, v.y)
	_wall_cursor.visible = true
	_cursor_mat.albedo_color = Color(1.0, 0.3, 0.25, 0.75) if ctrl or _del and _dragging else Color(0.35, 1.0, 0.45, 0.7)


func handle_input(event: InputEvent) -> bool:
	if event is InputEventMouseMotion or event is InputEventKey:
		_update_wall_cursor(get_viewport().get_mouse_position(), Input.is_key_pressed(KEY_CTRL))
	if tool in ["plant", "stairs"] and buy:
		return buy.handle_input(event)
	if tool == "roof":
		return false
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
			_del = event.ctrl_pressed
			if tool == "floor" and event.shift_pressed and gp != null:
				var keep := param
				if _del:
					param = -1
				_fill_floor(Lot.cell_at(gp))
				param = keep
				_preview_fill(Lot.cell_at(gp))
				return true
			if tool in ["door", "window"]:
				var hit := camera.pick(event.position, Lot.LAYER_WALLS)
				var e = hit.collider.get_meta("edge") if not hit.is_empty() and hit.collider.has_meta("edge") else (Lot.edge_at(gp) if gp != null else null)
				if e != null:
					if _del:
						_remove_opening(e)
					else:
						_place_opening(e)
				return true
			if tool == "wall" and _del:
				# Ctrl + clic su un muro: via quel muro (il trascinamento toglie una fila)
				var hit2 := camera.pick(event.position, Lot.LAYER_WALLS)
				if not hit2.is_empty() and hit2.collider.has_meta("edge") and gp == null:
					_demolish([hit2.collider.get_meta("edge")], [])
					return true
			if gp == null:
				return true
			_dragging = true
			_start_v = Lot.vertex_at(gp)
			_start_c = Lot.cell_at(gp)
			_update_preview(gp)
		elif _dragging:
			_dragging = false
			_clear_preview()
			if gp != null:
				if tool == "wall" and _del and Lot.vertex_at(gp) == _start_v:
					var hit3 := camera.pick(event.position, Lot.LAYER_WALLS)
					if not hit3.is_empty() and hit3.collider.has_meta("edge"):
						_demolish([hit3.collider.get_meta("edge")], [])
				else:
					_commit(gp)
		return true
	if event is InputEventMouseMotion and tool == "paint":
		_preview_paint(event.position)
		return false
	if event is InputEventKey and event.keycode == KEY_CTRL and not _dragging and tool in ["door", "window"]:
		var g3 = camera.ground_point(get_viewport().get_mouse_position())
		if g3 != null:
			_preview_edge(Lot.edge_at(g3))
		return false
	if event is InputEventKey and event.keycode == KEY_SHIFT and tool in ["paint", "floor"] and not _dragging:
		var mp := get_viewport().get_mouse_position()
		if tool == "paint":
			_preview_paint(mp)
		else:
			var g2 = camera.ground_point(mp)
			if g2 != null and event.pressed:
				_preview_fill(Lot.cell_at(g2))
			else:
				_clear_preview()
		return false
	if event is InputEventMouseMotion:
		var gp = camera.ground_point(event.position)
		if gp == null:
			return false
		if tool == "floor" and not _dragging and event.shift_pressed:
			_preview_fill(Lot.cell_at(gp))
			return false
		elif tool == "floor" and not _dragging:
			_clear_preview()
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
	if _del:
		match tool:
			"wall":
				_demolish_raw(Lot.edges_on_line(_start_v, Lot.vertex_at(gp)), [])
			"floor":
				_demolish_raw([], _rect_cells(_start_c, Lot.cell_at(gp)))
			"terrain":
				lot.set_terrain(_rect_cells(_start_c, Lot.cell_at(gp)), 0)
		return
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
		"terrain":
			var tcells := _rect_cells(_start_c, Lot.cell_at(gp))
			var ttodo: Array = tcells.filter(func(c): return int(lot.terrain.get(c, 0)) != param)
			if ttodo.is_empty():
				return
			if Game.spend(ttodo.size() * int(Catalog.TERRAINS[param].price)):
				lot.set_terrain(ttodo, param)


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


## Porta o finestra su un muro che c'è già: il muro si adatta e tiene i suoi colori.
func _place_opening(e: Vector3i) -> void:
	var cur: Dictionary = lot.walls.get(e, {})
	if cur.is_empty():
		Game.notify("Porte e finestre vanno messe su un muro.")
		return
	var err := lot.wall_error(e)
	if err != "":
		Game.notify(err + ".")
		return
	if cur.get("type", "") == tool and int(cur.get("variant", 0)) == param:
		return
	var price: int = Catalog.DOOR_PRICE if tool == "door" else Catalog.WINDOW_PRICE
	var snap := history.snapshot()
	if Game.spend(price):
		lot.set_opening(e, tool, param)
		history.push(snap)


## Ctrl + Porta/Finestra: torna muro pieno (metà del prezzo indietro).
func _remove_opening(e: Vector3i) -> void:
	var cur: Dictionary = lot.walls.get(e, {})
	if cur.get("type", "") != tool:
		return
	var snap := history.snapshot()
	lot.set_opening(e, "wall", 0)
	Game.earn(int((Catalog.DOOR_PRICE if tool == "door" else Catalog.WINDOW_PRICE) * 0.5))
	Audio.sfx("sting_3", -18.0, 1.8)
	history.push(snap)


## Lato del muro sotto il mouse: [spigolo, lato] oppure [].
func _wall_side_at(pos: Vector2) -> Array:
	var hit := camera.pick(pos, Lot.LAYER_WALLS)
	if hit.is_empty() or not hit.collider.has_meta("edge"):
		return []
	var e: Vector3i = hit.collider.get_meta("edge")
	if not lot.walls.has(e):
		return []
	var c := Lot.cell_at(hit.position + hit.normal * 0.2)
	return [e, 0 if Lot.edge_cells(e)[0] == c else 1, c]


## Muri da dipingere: il lato cliccato, oppure (con Shift) tutti i lati della stanza.
func _paint_targets(pos: Vector2) -> Array:
	var ws := _wall_side_at(pos)
	if ws.is_empty():
		return []
	if Input.is_key_pressed(KEY_SHIFT):
		return lot.room_wall_sides(ws[2])
	return [[ws[0], ws[1]]]


func _paint(pos: Vector2) -> void:
	var targets := _paint_targets(pos).filter(func(t): return lot.wall_side_color(t[0], t[1]) != param)
	if targets.is_empty():
		return
	history.push(history.snapshot())
	lot.paint_walls(targets, param)
	_preview_paint(pos)


func _preview_paint(pos: Vector2) -> void:
	_clear_preview()
	var targets := _paint_targets(pos)
	var col: Color = Catalog.WALL_COLORS[clampi(param, 0, Catalog.WALL_COLORS.size() - 1)]
	var m := StandardMaterial3D.new()
	m.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	m.albedo_color = Color(col, 0.85)
	m.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	for t in targets:
		var e: Vector3i = t[0]
		var h := lot.wall_height(e)
		var mi := MeshInstance3D.new()
		var b := BoxMesh.new()
		b.size = Vector3(1.0, h, 0.02)
		mi.mesh = b
		mi.material_override = m
		var off := (Lot.WALL_T * 0.5 + 0.02) * (1.0 if t[1] == 1 else -1.0)
		mi.position = (Vector3(e.x + 0.5, h * 0.5, e.y + off) if e.z == 0 else Vector3(e.x + off, h * 0.5, e.y + 0.5))
		mi.rotation.y = 0.0 if e.z == 0 else PI * 0.5
		_preview.add_child(mi)
	if targets.size() > 1:
		hud.set_hint("Shift: tutti i muri della stanza da questo lato (%d)" % targets.size())
	else:
		hud.set_hint("Clic su un muro per dipingerne il lato · Shift: tutta la stanza")


## Pavimento con Shift: tutta la stanza sotto il mouse (all'aperto, al massimo 120 celle).
func _fill_cells(c: Vector2i) -> Array:
	if not Lot.in_bounds(c):
		return []
	var cells := lot.room_cells(lot.room_of(c))
	if cells.size() > 120:
		return []
	return cells


func _fill_floor(c: Vector2i) -> void:
	var cells := _fill_cells(c)
	if cells.is_empty():
		Game.notify("Questa zona è troppo grande da riempire: chiudila con dei muri o trascina un rettangolo.")
		return
	var snap := history.snapshot()
	if param < 0:
		lot.set_floors(cells, -1)
		history.push(snap)
		return
	var todo: Array = cells.filter(func(x): return lot.floors.get(x, -1) != param)
	if todo.is_empty():
		return
	if Game.spend(todo.size() * int(Catalog.FLOORS[param].price)):
		lot.set_floors(todo, param)
		history.push(snap)


func _preview_fill(c: Vector2i) -> void:
	_clear_preview()
	var cells := _fill_cells(c)
	var col: Color = Catalog.FLOORS[param].a if param >= 0 else Color(1, 0.4, 0.3)
	var m := StandardMaterial3D.new()
	m.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	m.albedo_color = Color(col, 0.75)
	m.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	for x in cells:
		var mi := MeshInstance3D.new()
		var b := BoxMesh.new()
		b.size = Vector3(0.96, 0.02, 0.96)
		mi.mesh = b
		mi.material_override = m
		mi.position = Lot.cell_center(x) + Vector3(0, 0.05, 0)
		_preview.add_child(mi)
	if cells.is_empty():
		hud.set_hint("Zona troppo grande da riempire")
	elif param >= 0:
		var todo := cells.filter(func(x): return lot.floors.get(x, -1) != param)
		hud.set_hint("Shift: riempi la stanza · %d celle · %s" % [cells.size(), Game.format_money(todo.size() * int(Catalog.FLOORS[param].price))])
	else:
		hud.set_hint("Shift: togli il pavimento della stanza (%d celle)" % cells.size())


# --- anteprima ---------------------------------------------------------------

func _update_preview(gp: Vector3) -> void:
	_clear_preview()
	if _del and tool == "floor":
		var nf := 0
		for c in _rect_cells(_start_c, Lot.cell_at(gp)):
			if lot.floors.has(c):
				nf += 1
				var mi := MeshInstance3D.new()
				var b := BoxMesh.new()
				b.size = Vector3(0.96, 0.02, 0.96)
				mi.mesh = b
				mi.material_override = _mat_bad
				mi.position = Lot.cell_center(c) + Vector3(0, 0.05, 0)
				_preview.add_child(mi)
		hud.set_hint("Da togliere: %d celle di pavimento" % nf)
		return
	match tool:
		"wall":
			var edges := Lot.edges_on_line(_start_v, Lot.vertex_at(gp))
			var count := 0
			for e in edges:
				var ok := true
				if not _del:
					ok = not lot.walls.has(e) and lot.wall_error(e) == ""
					if ok:
						count += 1
				else:
					ok = lot.walls.has(e)
					if ok:
						count += 1
				if _del and not ok:
					continue
				_edge_box(e, ok if not _del else false)
			if not _del:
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
		"terrain":
			var tc := _rect_cells(_start_c, Lot.cell_at(gp))
			for c in tc:
				var mi := MeshInstance3D.new()
				var b := BoxMesh.new()
				b.size = Vector3(0.96, 0.02, 0.96)
				mi.mesh = b
				mi.material_override = _mat_bad if _del else _mat_ok
				mi.position = Lot.cell_center(c) + Vector3(0, 0.03, 0)
				_preview.add_child(mi)
			if _del:
				hud.set_hint("%d celle tornano prato" % tc.size())
			else:
				hud.set_hint("%d celle di %s · %s" % [tc.size(), str(Catalog.TERRAINS[param].name).to_lower(), Game.format_money(tc.size() * int(Catalog.TERRAINS[param].price))])


func _preview_edge(e: Vector3i) -> void:
	_clear_preview()
	if not Lot.edge_valid(e):
		return
	if Input.is_key_pressed(KEY_CTRL):
		if lot.walls.get(e, {}).get("type", "") == tool:
			_edge_box(e, false)
		return
	_edge_box(e, lot.walls.has(e) and lot.wall_error(e) == "")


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
