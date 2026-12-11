class_name BuyMode
extends Node
## Modalità Compra.
##  - Catalogo: scegli un oggetto, clic per piazzarlo. Tenendo premuto e
##    trascinando prima di rilasciare lo orienti verso il cursore.
##  - Oggetti in casa: clic per selezionarli; tieni premuto sopra e trascina per
##    spostarli; con un oggetto selezionato tieni premuto fuori da esso per
##    ruotarlo di 90° (o trascina attorno per orientarlo).
##  - R ruota, Canc vende, Ctrl+Z annulla, Esc o tasto destro deseleziona.

const SELL_RATE := 0.8
const DRAG_PX := 12.0
const HOLD_ROTATE := 0.4      # secondi di pressione fuori dall'oggetto per ruotarlo

var camera: CameraRig
var lot: Lot
var hud: Hud
var history: EditHistory

var holding_id: String = ""
var moving: Dictionary = {}       # oggetto in spostamento: {"id", "anchor", "rot"}
var rot: int = 0
var selected: Furniture = null
var _ghost: Furniture = null
var _anchor: Vector2i = Vector2i(-99, -99)

# pressione del mouse in corso
var _press: String = ""            # "", "place", "furniture", "rotate"
var _press_pos: Vector2
var _press_time: float = 0.0
var _press_furn: Furniture = null
var _press_snap: Dictionary = {}
var _dragging := false
var _rotated_by_hold := 0


func setup(c: CameraRig, l: Lot, h: Hud, hist: EditHistory) -> void:
	camera = c
	lot = l
	hud = h
	history = hist


func enter() -> void:
	lot.set_grid(true)
	_refresh_hud()


func exit() -> void:
	cancel()
	_select(null)
	_press = ""
	lot.set_grid(false)


func hold(id: String) -> void:
	if Catalog.DEFS[id].get("unbuyable", false):
		Game.notify("È già stata pagata. Arriverà da sola, quando servirà.")
		return
	if not Giardino.IDS.has(id) and stores_closed():
		Game.notify("Non consegna più nessuno. I negozi sono vuoti, i telefoni squillano a vuoto.")
		return
	_cancel_move()
	_select(null)
	holding_id = id
	rot = 0
	_make_ghost()
	_refresh_hud()


func cancel() -> void:
	_cancel_move()
	holding_id = ""
	_clear_ghost()
	_refresh_hud()


func sell_selected() -> void:
	if selected == null:
		return
	if selected.def_id in ["cassonetto", "cassetta_posta"]:
		Game.notify("%s è del comune: non si può vendere." % selected.def.name)
		return
	if _has_tops(selected):
		return
	var snap := history.snapshot()
	var refund := int(selected.price() * SELL_RATE)
	Game.earn(refund)
	Game.notify("%s venduto per %s." % [selected.def.name, Game.format_money(refund)])
	var f := selected
	_select(null)
	lot.remove_furniture(f)
	history.push(snap)


func move_selected() -> void:
	if selected == null:
		return
	_pick_up(selected, history.snapshot())


func undo() -> void:
	_cancel_move()
	holding_id = ""
	_clear_ghost()
	_select(null)
	history.undo()
	_refresh_hud()


## Un mobile con sopra lampade o computer non si sposta né si vende: prima si tolgono quelli.
func _has_tops(f: Furniture) -> bool:
	if f.is_top_item() or lot.tops_on(f).is_empty():
		return false
	Game.notify("Sopra %s c'è qualcosa: toglilo prima." % str(f.def.name).to_lower())
	return true


func _pick_up(f: Furniture, snap: Dictionary) -> void:
	if _has_tops(f):
		return
	_select(null)
	moving = {"id": f.def_id, "anchor": f.anchor, "rot": f.rot, "snap": snap, "state": f.state_data()}
	holding_id = f.def_id
	rot = f.rot
	lot.remove_furniture(f)
	_make_ghost()
	_refresh_hud()


func handle_input(event: InputEvent) -> bool:
	if event is InputEventKey and event.keycode == KEY_SHIFT and _ghost and _ghost.def.has("garden"):
		_update_ghost(_anchor, true)
	if event.is_action_pressed("undo"):
		undo()
		return true
	if event.is_action_pressed("rotate_object"):
		if _ghost:
			rot = (rot + 1) % 4
			_update_ghost(_anchor, true)
			return true
		if selected:
			_rotate_selected((selected.rot + 1) % 4, true)
			return true
	if event.is_action_pressed("cancel"):
		if holding_id != "":
			cancel()
			return true
		if selected:
			_select(null)
			return true
		return false
	if event.is_action_pressed("delete") and selected:
		sell_selected()
		return true
	if event is InputEventMouseMotion:
		_on_motion(event)
		return false
	if event is InputEventMouseButton:
		if event.button_index == MOUSE_BUTTON_RIGHT and event.pressed:
			if holding_id != "":
				cancel()
			else:
				_select(null)
			return true
		if event.button_index == MOUSE_BUTTON_LEFT:
			if event.pressed:
				_on_press(event)
			else:
				_on_release(event)
			return true
	return false


## Da chiamare a ogni fotogramma: la pressione prolungata ruota l'oggetto.
func process_hold(_delta: float) -> void:
	if _press == "rotate" and not _dragging and selected:
		var held := Time.get_ticks_msec() / 1000.0 - _press_time
		var steps := int(held / HOLD_ROTATE)
		if steps > _rotated_by_hold:
			_rotated_by_hold = steps
			_rotate_selected((selected.rot + 1) % 4)


func _on_press(ev: InputEventMouseButton) -> void:
	_press_pos = ev.position
	_press_time = Time.get_ticks_msec() / 1000.0
	_dragging = false
	_rotated_by_hold = 0
	if holding_id != "":
		_press = "place"
		_track(ev.position)
		return
	var hit := camera.pick(ev.position, Furniture.LAYER_FURNITURE)
	var f: Furniture = hit.collider.get_meta("furniture") if not hit.is_empty() and hit.collider.has_meta("furniture") else null
	if f:
		_press = "furniture"
		_press_furn = f
		_press_snap = history.snapshot()
	elif selected:
		_press = "rotate"
		_press_snap = history.snapshot()
	else:
		_press = ""


func _on_motion(ev: InputEventMouseMotion) -> void:
	var moved := ev.position.distance_to(_press_pos) > DRAG_PX
	match _press:
		"place":
			if moved:
				_dragging = true
				_orient_ghost_towards(ev.position)
			return
		"furniture":
			if moved and is_instance_valid(_press_furn):
				# trascinamento: l'oggetto si stacca e segue il cursore
				if _has_tops(_press_furn):
					_press = ""
					return
				_pick_up(_press_furn, _press_snap)
				_press = "drag"
				_dragging = true
		"rotate":
			if moved and selected:
				_dragging = true
				var gp = camera.ground_point(ev.position)
				if gp != null:
					var c := selected.center()
					_rotate_selected(_rot_towards(Vector2(gp.x, gp.z) - c))
			return
	if _ghost and _press != "place":
		_track(ev.position)


func _on_release(ev: InputEventMouseButton) -> void:
	var kind := _press
	_press = ""
	match kind:
		"place":
			if not _dragging:
				_track(ev.position)
			# in Costruisci > Giardino si continua a piantare; Shift serve per il vaso
			_try_place(ev.shift_pressed or Game.mode == "build")
		"drag":
			_track(ev.position)
			if lot.placement_error(holding_id, _anchor, rot) == "":
				_try_place(false)
			else:
				Game.notify("Lì non ci sta: l'oggetto torna al suo posto.")
				cancel()
		"furniture":
			_select(_press_furn)
		"rotate":
			if not _dragging and _rotated_by_hold == 0:
				_select(null)
			elif not _press_snap.is_empty():
				history.push(_press_snap)
	_press_furn = null
	_press_snap = {}
	_dragging = false


func _rot_towards(dir: Vector2) -> int:
	if dir.length() < 0.3:
		return selected.rot if selected else rot
	return posmod(roundi(atan2(dir.x, dir.y) / (PI * 0.5)), 4)


func _orient_ghost_towards(pos: Vector2) -> void:
	var gp = camera.ground_point(pos)
	if gp == null or _ghost == null:
		return
	var r := _rot_towards(Vector2(gp.x, gp.z) - _ghost.center())
	if r != rot:
		rot = r
		_update_ghost(_anchor, true)


func _rotate_selected(r: int, record: bool = false) -> void:
	if selected == null or r == selected.rot:
		return
	if not selected.is_top_item() and not lot.tops_on(selected).is_empty():
		hud.set_hint("Sopra c'è qualcosa: toglilo prima di girarlo")
		return
	var s: Vector2i = selected.def.size
	var rs := s if r % 2 == 0 else Vector2i(s.y, s.x)
	var c := selected.center()
	var a := Vector2i(floori(c.x - rs.x * 0.5 + 0.01), floori(c.y - rs.y * 0.5 + 0.01))
	if lot.placement_error(selected.def_id, a, r, selected) != "":
		hud.set_hint("Non c'è spazio per girarlo così")
		return
	var snap := history.snapshot() if record else {}
	lot.move_furniture(selected, a, r)
	if record:
		history.push(snap)


func _track(pos: Vector2) -> void:
	var gp = camera.ground_point(pos)
	if gp == null or holding_id == "":
		return
	var s: Vector2i = Catalog.DEFS[holding_id].size
	var rs := s if rot % 2 == 0 else Vector2i(s.y, s.x)
	var c := Lot.cell_at(gp)
	var a := c - Vector2i(int((rs.x - 1) / 2.0), int((rs.y - 1) / 2.0))
	_update_ghost(a, _ghost != null and _ghost.is_wall_item())


func _update_ghost(a: Vector2i, force: bool = false) -> void:
	if _ghost == null or (a == _anchor and not force):
		return
	_anchor = a
	if _ghost.is_wall_item():
		# si aggancia da solo al muro più vicino al mouse
		var gp = camera.ground_point(get_viewport().get_mouse_position())
		var wr := lot.wall_item_rotation(a, gp if gp != null else Lot.cell_center(a))
		if wr >= 0:
			rot = wr
	if _ghost.is_top_item():
		var h: Furniture = lot.occupied.get(a)
		_ghost.base_y = float(h.def.surface) if h != null and is_instance_valid(h) else 0.0
	_ghost.set_placement(a, rot)
	_ghost.visible = true
	if _ghost.def.has("garden"):
		_ghost.potted = pot_for(holding_id, a)
		_ghost.update_plant()
	var err := lot.placement_error(holding_id, a, rot)
	var price := 0 if not moving.is_empty() else int(Catalog.DEFS[holding_id].price)
	_ghost.set_ghost_valid(err == "" and Game.money >= price)
	hud.set_hint(err if err != "" else "Clic per piazzare · tieni premuto e trascina per orientarlo · R ruota · tasto destro annulla")


func _try_place(keep_holding: bool) -> void:
	var err := lot.placement_error(holding_id, _anchor, rot)
	if err != "":
		Game.notify(err + ".")
		return
	var snap: Dictionary = moving.get("snap", {}) if not moving.is_empty() else history.snapshot()
	if moving.is_empty():
		if not Game.spend(int(Catalog.DEFS[holding_id].price)):
			return
	var f := lot.place_furniture(holding_id, _anchor, rot)
	var was_move := not moving.is_empty()
	if was_move:
		f.apply_state(moving.get("state", {}))
	if f.def.has("garden"):
		Giardino.ensure(f)
		f.potted = pot_for(f.def_id, _anchor)
		f.update_plant()
	moving = {}
	history.push(snap)
	if not keep_holding:
		holding_id = ""
		_clear_ghost()
		if was_move:
			_select(f)
	else:
		_update_ghost(_anchor, true)
	_refresh_hud()


## Ultime fasi del declino: non si compra più niente.
static func stores_closed() -> bool:
	return Game.society() < 0.15


## Piante e fiori: sul pavimento vanno in vaso, sul prato in terra
## (con Shift premuto restano in vaso anche fuori). Gli alberi mai.
func pot_for(id: String, a: Vector2i) -> bool:
	if Giardino.is_tree(id):
		return false
	return lot.floors.has(a) or Input.is_key_pressed(KEY_SHIFT)


func _cancel_move() -> void:
	if moving.is_empty():
		return
	var id: String = moving.id
	var a: Vector2i = moving.anchor
	var r: int = moving.rot
	var st: Dictionary = moving.get("state", {})
	moving = {}
	if lot.placement_error(id, a, r) == "":
		lot.place_furniture(id, a, r).apply_state(st)
	else:
		# il posto originale non è più libero: rimborso pieno
		Game.earn(int(Catalog.DEFS[id].price))


func _make_ghost() -> void:
	_clear_ghost()
	_ghost = Furniture.new()
	lot.add_child(_ghost)
	_ghost.setup(holding_id, Vector2i(-50, -50), rot, true)
	_ghost.visible = false
	_anchor = Vector2i(-99, -99)


func _clear_ghost() -> void:
	if _ghost:
		_ghost.queue_free()
		_ghost = null
	hud.set_hint("")


func _select(f: Furniture) -> void:
	if selected and is_instance_valid(selected):
		selected.set_highlight(false)
	selected = f
	if selected:
		selected.set_highlight(true)
		hud.set_hint("Trascina per spostare · tieni premuto fuori dall'oggetto per ruotarlo · Canc vende · Ctrl+Z annulla")
	_refresh_hud()


func _refresh_hud() -> void:
	var info := ""
	if holding_id != "":
		var d: Dictionary = Catalog.DEFS[holding_id]
		info = ("Sposta: %s" % d.name) if not moving.is_empty() else ("%s · %s" % [d.name, Game.format_money(d.price)])
	hud.update_buy_selection(selected if is_instance_valid(selected) else null, info, holding_id)
