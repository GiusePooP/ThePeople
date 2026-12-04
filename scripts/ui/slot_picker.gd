class_name SlotPicker
extends CanvasLayer
## Scelta dello slot di salvataggio (4 slot), per salvare o per caricare.

signal chosen(slot: int)
signal cancelled

var mode: String = "save"     # "save" o "load"
var _root: Control
var _col: VBoxContainer
var _confirm_slot := 0
var _delete_slot := 0


func _ready() -> void:
	layer = 26
	_root = Control.new()
	_root.set_anchors_preset(Control.PRESET_FULL_RECT)
	_root.theme = RetroUi.theme()
	add_child(_root)
	var dim := ColorRect.new()
	dim.color = Color(0, 0, 0, 0.9)
	dim.set_anchors_preset(Control.PRESET_FULL_RECT)
	_root.add_child(dim)
	_col = VBoxContainer.new()
	_col.set_anchors_preset(Control.PRESET_CENTER)
	_col.grow_horizontal = Control.GROW_DIRECTION_BOTH
	_col.grow_vertical = Control.GROW_DIRECTION_BOTH
	_col.custom_minimum_size.x = 760
	_col.add_theme_constant_override("separation", 10)
	_root.add_child(_col)
	_build()


func _build() -> void:
	for c in _col.get_children():
		c.queue_free()
	_col.add_child(RetroUi.label("SALVA" if mode == "save" else "CARICA", 64))
	var ask := "scegli uno slot"
	if _confirm_slot > 0:
		ask = "lo slot %d è già usato: sovrascriverlo?" % _confirm_slot
	elif _delete_slot > 0:
		ask = "eliminare per sempre il salvataggio nello slot %d?" % _delete_slot
	_col.add_child(RetroUi.label(ask, 30, RetroUi.RED))
	_col.add_child(HSeparator.new())
	if _delete_slot > 0:
		_col.add_child(RetroUi.button("sì, elimina", func():
			Game.delete_save(_delete_slot)
			Audio.ui("ui_click")
			_delete_slot = 0
			_build()))
		_col.add_child(RetroUi.button("no", func():
			_delete_slot = 0
			_build()))
		return
	if _confirm_slot > 0:
		_col.add_child(RetroUi.button("sì, sovrascrivi", func(): _pick(_confirm_slot, true)))
		_col.add_child(RetroUi.button("no", func():
			_confirm_slot = 0
			_build()))
		return
	for i in range(1, Game.SLOTS + 1):
		var info := Game.slot_info(i)
		var text := "slot %d  —  vuoto" % i
		if not info.is_empty():
			var fam: Array = info.get("famiglia", [])
			text = "slot %d  —  %s  ·  giorno %d  ·  %s" % [i, ", ".join(PackedStringArray(fam.map(func(x): return str(x)))), int(info.get("giorno", 1)), Game.format_money(int(info.get("soldi", 0)))]
			var when := str(info.get("data", ""))
			if when != "":
				text += "\n         salvato il %s" % when.replace("T", " alle ").substr(0, 26)
			if i == Game.current_slot:
				text += "   (in uso)"
		var row := HBoxContainer.new()
		row.add_theme_constant_override("separation", 8)
		var b := RetroUi.button(text, func(): _pick(i), 26)
		b.alignment = HORIZONTAL_ALIGNMENT_LEFT
		b.custom_minimum_size.y = 64
		b.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		if mode == "load" and info.is_empty():
			b.disabled = true
		row.add_child(b)
		# cestino: elimina il salvataggio (con conferma)
		var del := RetroUi.button("elimina", func():
			_delete_slot = i
			_build(), 22)
		del.custom_minimum_size = Vector2(130, 64)
		del.tooltip_text = Lang.t("Elimina questo salvataggio")
		del.disabled = info.is_empty()
		del.add_theme_color_override("font_color", RetroUi.RED)
		row.add_child(del)
		_col.add_child(row)
	_col.add_child(RetroUi.button("< annulla", func(): cancelled.emit()))


func _pick(slot: int, confirmed: bool = false) -> void:
	if mode == "save" and not confirmed and not Game.slot_info(slot).is_empty() and slot != Game.current_slot:
		_confirm_slot = slot
		_build()
		return
	chosen.emit(slot)


func _unhandled_input(event: InputEvent) -> void:
	if event.is_action_pressed("menu"):
		if _delete_slot > 0 or _confirm_slot > 0:
			_delete_slot = 0
			_confirm_slot = 0
			_build()
			get_viewport().set_input_as_handled()
			return
		cancelled.emit()
		get_viewport().set_input_as_handled()
