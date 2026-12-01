class_name BuyMode
extends Node
## Modalità Compra: scegli un oggetto dal catalogo, ruotalo e piazzalo;
## clicca un oggetto esistente per venderlo o spostarlo.

const SELL_RATE := 0.8

var camera: CameraRig
var lot: Lot
var hud: Hud

var holding_id: String = ""
var moving: Dictionary = {}       # oggetto in spostamento: {"id", "anchor", "rot"}
var rot: int = 0
var selected: Furniture = null
var _ghost: Furniture = null
var _anchor: Vector2i = Vector2i(-99, -99)


func setup(c: CameraRig, l: Lot, h: Hud) -> void:
	camera = c
	lot = l
	hud = h


func enter() -> void:
	lot.set_grid(true)
	_refresh_hud()


func exit() -> void:
	cancel()
	_select(null)
	lot.set_grid(false)


func hold(id: String) -> void:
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
	var refund := int(selected.price() * SELL_RATE)
	Game.earn(refund)
	Game.notify("%s venduto per %s." % [selected.def.name, Game.format_money(refund)])
	var f := selected
	_select(null)
	lot.remove_furniture(f)


func move_selected() -> void:
	if selected == null:
		return
	var f := selected
	_select(null)
	moving = {"id": f.def_id, "anchor": f.anchor, "rot": f.rot}
	holding_id = f.def_id
	rot = f.rot
	lot.remove_furniture(f)
	_make_ghost()
	_refresh_hud()


func handle_input(event: InputEvent) -> bool:
	if event.is_action_pressed("rotate_object") and _ghost:
		rot = (rot + 1) % 4
		_update_ghost(_anchor, true)
		return true
	if event.is_action_pressed("cancel"):
		if holding_id != "":
			cancel()
		else:
			_select(null)
		return true
	if event.is_action_pressed("delete") and selected:
		sell_selected()
		return true
	if event is InputEventMouseMotion and _ghost:
		_track(event.position)
		return false
	if event is InputEventMouseButton and event.pressed:
		if event.button_index == MOUSE_BUTTON_RIGHT:
			if holding_id != "":
				cancel()
			return true
		if event.button_index == MOUSE_BUTTON_LEFT:
			if holding_id != "":
				_track(event.position)
				_try_place(event.shift_pressed)
			else:
				var hit := camera.pick(event.position, Furniture.LAYER_FURNITURE)
				_select(hit.collider.get_meta("furniture") if not hit.is_empty() and hit.collider.has_meta("furniture") else null)
			return true
	return false


func _track(pos: Vector2) -> void:
	var gp = camera.ground_point(pos)
	if gp == null:
		return
	var s: Vector2i = Catalog.DEFS[holding_id].size
	var rs := s if rot % 2 == 0 else Vector2i(s.y, s.x)
	var c := Lot.cell_at(gp)
	var a := c - Vector2i(int((rs.x - 1) / 2.0), int((rs.y - 1) / 2.0))
	_update_ghost(a)


func _update_ghost(a: Vector2i, force: bool = false) -> void:
	if _ghost == null or (a == _anchor and not force):
		return
	_anchor = a
	_ghost.set_placement(a, rot)
	_ghost.visible = true
	var err := lot.placement_error(holding_id, a, rot)
	var price := 0 if not moving.is_empty() else int(Catalog.DEFS[holding_id].price)
	_ghost.set_ghost_valid(err == "" and Game.money >= price)
	hud.set_hint(err if err != "" else "Clic per piazzare · R ruota · tasto destro annulla")


func _try_place(keep_holding: bool) -> void:
	var err := lot.placement_error(holding_id, _anchor, rot)
	if err != "":
		Game.notify(err + ".")
		return
	if moving.is_empty():
		if not Game.spend(int(Catalog.DEFS[holding_id].price)):
			return
	lot.place_furniture(holding_id, _anchor, rot)
	moving = {}
	if not keep_holding:
		holding_id = ""
		_clear_ghost()
	else:
		_update_ghost(_anchor, true)
	_refresh_hud()


func _cancel_move() -> void:
	if moving.is_empty():
		return
	var id: String = moving.id
	var a: Vector2i = moving.anchor
	var r: int = moving.rot
	moving = {}
	if lot.placement_error(id, a, r) == "":
		lot.place_furniture(id, a, r)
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
	_refresh_hud()


func _refresh_hud() -> void:
	var info := ""
	if holding_id != "":
		var d: Dictionary = Catalog.DEFS[holding_id]
		info = ("Sposta: %s" % d.name) if not moving.is_empty() else ("%s · %s" % [d.name, Game.format_money(d.price)])
	hud.update_buy_selection(selected, info, holding_id)
