class_name RetroUi
extends RefCounted
## Stile "VHS anni '90" condiviso da menù di pausa, console e finestre:
## fondo nero, testo color carta, rosso sangue per le scelte, font VT323.

const BG := Color("#07070a")
const INK := Color("#e8e2d0")
const RED := Color("#b8322e")
const DIM := Color("#7d786c")

static var _font: Font


static func font() -> Font:
	if _font == null:
		_font = load("res://assets/fonts/VT323-Regular.ttf")
	return _font


static func theme() -> Theme:
	var t := Theme.new()
	t.default_font = font()
	t.default_font_size = 30
	t.set_stylebox("normal", "Button", box(Color("#121116"), Color("#2c2a26"), 1))
	t.set_stylebox("hover", "Button", box(Color("#1c1a20"), RED, 1))
	t.set_stylebox("pressed", "Button", box(Color("#1c1a20"), RED, 2))
	t.set_stylebox("hover_pressed", "Button", box(Color("#1c1a20"), RED, 2))
	t.set_stylebox("focus", "Button", StyleBoxEmpty.new())
	t.set_stylebox("disabled", "Button", box(Color("#0e0d11"), Color("#1c1a18"), 1))
	for c in ["font_color", "font_hover_color", "font_pressed_color", "font_hover_pressed_color", "font_focus_color"]:
		t.set_color(c, "Button", INK)
	t.set_color("font_hover_color", "Button", RED)
	t.set_color("font_disabled_color", "Button", Color("#4a4740"))
	t.set_color("font_color", "Label", INK)
	t.set_color("font_color", "CheckButton", INK)
	t.set_color("font_hover_color", "CheckButton", RED)
	t.set_color("font_pressed_color", "CheckButton", INK)
	t.set_color("font_hover_pressed_color", "CheckButton", RED)
	t.set_stylebox("normal", "LineEdit", box(Color("#0c0c10"), Color("#3a3630"), 1))
	t.set_stylebox("focus", "LineEdit", box(Color("#0c0c10"), RED, 1))
	t.set_color("font_color", "LineEdit", INK)
	t.set_color("caret_color", "LineEdit", RED)
	t.set_color("default_color", "RichTextLabel", INK)
	t.set_stylebox("panel", "PanelContainer", box(Color(0.03, 0.03, 0.04, 0.96), Color("#2c2a26"), 1))
	t.set_stylebox("slider", "HSlider", box(Color("#24221e"), Color("#24221e"), 0))
	t.set_stylebox("grabber_area", "HSlider", box(RED.darkened(0.3), RED.darkened(0.3), 0))
	t.set_stylebox("grabber_area_highlight", "HSlider", box(RED, RED, 0))
	return t


static func box(bg: Color, border: Color, w: int) -> StyleBoxFlat:
	var s := StyleBoxFlat.new()
	s.bg_color = bg
	s.border_color = border
	s.set_border_width_all(w)
	s.content_margin_left = 14
	s.content_margin_right = 14
	s.content_margin_top = 4
	s.content_margin_bottom = 4
	return s


static func label(text: String, size: int = 30, color: Color = INK) -> Label:
	var l := Label.new()
	l.text = text
	l.add_theme_font_size_override("font_size", size)
	l.add_theme_color_override("font_color", color)
	return l


static func button(text: String, cb: Callable, size: int = 34) -> Button:
	var b := Button.new()
	b.text = text
	b.focus_mode = Control.FOCUS_NONE
	b.add_theme_font_size_override("font_size", size)
	Audio.hook(b)
	b.pressed.connect(cb)
	return b
