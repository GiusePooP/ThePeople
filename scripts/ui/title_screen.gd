class_name TitleScreen
extends CanvasLayer
## Menù principale: continua, nuova partita, carica, opzioni, crediti, esci.

signal continue_requested
signal new_requested
signal load_requested
signal options_requested
signal credits_requested
signal quit_requested

var _bg: ApparitionBg
var _cont: Button


func _ready() -> void:
	layer = 22
	var root := Control.new()
	root.set_anchors_preset(Control.PRESET_FULL_RECT)
	root.theme = RetroUi.theme()
	add_child(root)
	var bg := ColorRect.new()
	bg.color = RetroUi.BG
	bg.set_anchors_preset(Control.PRESET_FULL_RECT)
	root.add_child(bg)
	_bg = ApparitionBg.new()
	root.add_child(_bg)

	var col := VBoxContainer.new()
	col.set_anchors_preset(Control.PRESET_CENTER_LEFT)
	col.grow_vertical = Control.GROW_DIRECTION_BOTH
	col.offset_left = 120
	col.custom_minimum_size.x = 460
	col.add_theme_constant_override("separation", 10)
	root.add_child(col)
	col.add_child(RetroUi.label("THE PEOPLE", 110))
	col.add_child(RetroUi.label("un simulatore di vita. per ora.", 30, RetroUi.RED))
	var sp := Control.new()
	sp.custom_minimum_size.y = 30
	col.add_child(sp)
	_cont = RetroUi.button("continua", func(): continue_requested.emit(), 40)
	col.add_child(_cont)
	col.add_child(RetroUi.button("nuova partita", func(): new_requested.emit(), 40))
	col.add_child(RetroUi.button("carica", func(): load_requested.emit(), 40))
	col.add_child(RetroUi.button("opzioni", func(): options_requested.emit(), 40))
	col.add_child(RetroUi.button("crediti", func(): credits_requested.emit(), 40))
	col.add_child(RetroUi.button("esci", func(): quit_requested.emit(), 40))
	for b in col.get_children():
		if b is Button:
			b.alignment = HORIZONTAL_ALIGNMENT_LEFT

	var ver := RetroUi.label("v%s" % Boot.current_version(), 24, RetroUi.DIM)
	ver.set_anchors_preset(Control.PRESET_BOTTOM_RIGHT)
	ver.grow_horizontal = Control.GROW_DIRECTION_BEGIN
	ver.grow_vertical = Control.GROW_DIRECTION_BEGIN
	ver.offset_right = -24
	ver.offset_bottom = -16
	root.add_child(ver)

	var scan := ColorRect.new()
	scan.set_anchors_preset(Control.PRESET_FULL_RECT)
	scan.mouse_filter = Control.MOUSE_FILTER_IGNORE
	var sm := ShaderMaterial.new()
	sm.shader = load("res://shaders/scanlines.gdshader")
	scan.material = sm
	root.add_child(scan)
	refresh()
	Audio.play_music("res://assets/audio/musica/menu.ogg", 2.5)


func refresh() -> void:
	var has := Game.has_save()
	_cont.disabled = not has
	_cont.visible = has
