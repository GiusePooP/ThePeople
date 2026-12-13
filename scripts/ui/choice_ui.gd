class_name ChoiceUi
extends CanvasLayer
## Una finestra di scelta: racconto, alcune opzioni, poi l'esito. Il gioco resta
## in pausa finché non si chiude. Ogni opzione è {"label", "fn", "off"}: fn
## restituisce il testo dell'esito ("" chiude subito).
## Nei test (meta "no_popups") sceglie da sola l'opzione predefinita.

var title_text := ""
var body := ""
var options: Array = []
var _col: VBoxContainer
var _prev_speed := 1


static func ask(title: String, text: String, opts: Array, default_idx: int = 0) -> void:
	if Game.has_meta("no_popups") or Engine.get_main_loop() == null:
		if not opts.is_empty():
			var o: Dictionary = opts[clampi(default_idx, 0, opts.size() - 1)]
			var out = o.fn.call()
			if out is String and out != "":
				Game.notify(out)
		return
	var ui := ChoiceUi.new()
	ui.title_text = title
	ui.body = text
	ui.options = opts
	(Engine.get_main_loop() as SceneTree).root.add_child(ui)


func _ready() -> void:
	layer = 27   # sopra il quartiere, il titolo e la pausa: è una domanda e va vista
	process_mode = Node.PROCESS_MODE_ALWAYS
	_prev_speed = Game.speed if Game.speed > 0 else 1
	Game.set_speed(0)
	Game.ui_hold += 1
	var root := Control.new()
	root.set_anchors_preset(Control.PRESET_FULL_RECT)
	root.theme = RetroUi.theme()
	add_child(root)
	var dim := ColorRect.new()
	dim.color = Color(0, 0, 0, 0.6)
	dim.set_anchors_preset(Control.PRESET_FULL_RECT)
	root.add_child(dim)
	var panel := PanelContainer.new()
	panel.set_anchors_preset(Control.PRESET_CENTER)
	panel.grow_horizontal = Control.GROW_DIRECTION_BOTH
	panel.grow_vertical = Control.GROW_DIRECTION_BOTH
	panel.custom_minimum_size = Vector2(760, 0)
	panel.add_theme_stylebox_override("panel", RetroUi.box(Color(0.03, 0.03, 0.04, 0.97), RetroUi.RED, 2))
	root.add_child(panel)
	_col = VBoxContainer.new()
	_col.add_theme_constant_override("separation", 12)
	panel.add_child(_col)
	_ask()
	Audio.ui("ui_click")


func _head() -> void:
	for c in _col.get_children():
		c.queue_free()
	_col.add_child(RetroUi.label(Lang.t(title_text), 34, RetroUi.RED))
	_col.add_child(HSeparator.new())


func _para(t: String, size: int = 28, col: Color = RetroUi.INK) -> void:
	var l := RetroUi.label(Lang.t(t), size, col)
	l.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	l.horizontal_alignment = HORIZONTAL_ALIGNMENT_LEFT
	l.custom_minimum_size.x = 720
	_col.add_child(l)


func _ask() -> void:
	_head()
	_para(body)
	for o in options:
		var opt: Dictionary = o
		var b := RetroUi.button(Lang.t(opt.label), func(): _pick(opt), 28)
		b.disabled = bool(opt.get("off", false))
		_col.add_child(b)


func _pick(opt: Dictionary) -> void:
	var out = opt.fn.call()
	if not (out is String) or out == "":
		_close()
		return
	_head()
	_para(out)
	_col.add_child(RetroUi.button("OK", func(): _close(), 30))


func _close() -> void:
	Game.ui_hold = maxi(0, Game.ui_hold - 1)
	Game.set_speed(_prev_speed)
	queue_free()
