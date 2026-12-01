class_name SlotPicker
extends CanvasLayer
## Scelta dello slot di salvataggio (4 slot), per salvare o per caricare.

signal chosen(slot: int)
signal cancelled

var mode: String = "save"     # "save" o "load"
var _root: Control
var _col: VBoxContainer
var _confirm_slot := 0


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
	_col.add_child(RetroUi.label("scegli uno slot" if _confirm_slot == 0 else "lo slot %d è già usato: sovrascriverlo?" % _confirm_slot, 30, RetroUi.RED))
	_col.add_child(HSeparator.new())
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
		var b := RetroUi.button(text, func(): _pick(i), 26)
		b.alignment = HORIZONTAL_ALIGNMENT_LEFT
		b.custom_minimum_size.y = 64
		if mode == "load" and info.is_empty():
			b.disabled = true
		_col.add_child(b)
	_col.add_child(RetroUi.button("< annulla", func(): cancelled.emit()))


func _pick(slot: int, confirmed: bool = false) -> void:
	if mode == "save" and not confirmed and not Game.slot_info(slot).is_empty() and slot != Game.current_slot:
		_confirm_slot = slot
		_build()
		return
	chosen.emit(slot)


func _unhandled_input(event: InputEvent) -> void:
	if event.is_action_pressed("menu"):
		cancelled.emit()
		get_viewport().set_input_as_handled()
