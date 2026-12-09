class_name UiTheme
extends RefCounted
## Tema dell'interfaccia: pannelli blu con bordi azzurri, come le plance dei
## simulatori di vita dei primi anni 2000.

const PANEL := Color("#1b3a85")
const PANEL_DARK := Color("#0c2358")
const EDGE := Color("#79aefc")
const BUTTON := Color("#2a55b8")
const BUTTON_HOVER := Color("#3a6ad6")
const BUTTON_ON := Color("#4f8cf5")
const TEXT := Color("#eaf2ff")
const DIM := Color("#a9c2ee")
const GOLD := Color("#ffe066")
const OK := Color("#45d35f")


## La veste dell'interfaccia di gioco (vedi HudSkins): arco, salotto o diario.
static var style := "arco"


static func build(_st: String = "") -> Theme:
	var t := Theme.new()
	var font := SystemFont.new()
	font.font_names = PackedStringArray(["Nunito", "Segoe UI", "Ubuntu", "Noto Sans", "Helvetica", "Arial"])
	font.font_weight = 700
	t.default_font = font
	t.default_font_size = 16

	t.set_stylebox("panel", "PanelContainer", box(PANEL, EDGE, 14, 2, 12))
	t.set_stylebox("panel", "Panel", box(PANEL, EDGE, 14, 2, 12))

	t.set_stylebox("normal", "Button", box(BUTTON, Color("#5d8ee8"), 10, 1, 8))
	t.set_stylebox("hover", "Button", box(BUTTON_HOVER, Color("#8fb6ff"), 10, 1, 8))
	t.set_stylebox("pressed", "Button", box(BUTTON_ON, GOLD, 10, 2, 8))
	t.set_stylebox("hover_pressed", "Button", box(BUTTON_ON, GOLD, 10, 2, 8))
	t.set_stylebox("disabled", "Button", box(Color("#22407e"), Color("#33549a"), 10, 1, 8))
	t.set_stylebox("focus", "Button", box(Color(0, 0, 0, 0), GOLD, 10, 2, 8))
	for c in ["font_color", "font_hover_color", "font_pressed_color", "font_hover_pressed_color", "font_focus_color"]:
		t.set_color(c, "Button", Color.WHITE)
	t.set_color("font_disabled_color", "Button", Color("#7f95c4"))

	t.set_color("font_color", "Label", TEXT)
	t.set_color("font_color", "CheckBox", TEXT)
	t.set_color("font_hover_color", "CheckBox", Color.WHITE)
	t.set_color("font_pressed_color", "CheckBox", Color.WHITE)
	t.set_stylebox("normal", "CheckBox", StyleBoxEmpty.new())
	t.set_stylebox("hover", "CheckBox", StyleBoxEmpty.new())
	t.set_stylebox("pressed", "CheckBox", StyleBoxEmpty.new())

	t.set_stylebox("background", "ProgressBar", box(PANEL_DARK, Color(0, 0, 0, 0), 7, 0, 0))
	t.set_stylebox("fill", "ProgressBar", box(OK, Color(0, 0, 0, 0), 7, 0, 0))

	t.set_stylebox("separator", "VSeparator", line(Color("#3d67c2"), true))
	t.set_stylebox("separator", "HSeparator", line(Color("#3d67c2"), false))
	t.set_constant("separation", "VSeparator", 18)
	return t


static func box(bg: Color, border: Color, radius: int, border_w: int, pad: int) -> StyleBoxFlat:
	var s := StyleBoxFlat.new()
	s.bg_color = bg
	s.border_color = border
	s.set_border_width_all(border_w)
	s.set_corner_radius_all(radius)
	s.content_margin_left = pad + 2
	s.content_margin_right = pad + 2
	s.content_margin_top = pad
	s.content_margin_bottom = pad
	s.anti_aliasing = true
	return s


static func line(c: Color, vertical: bool) -> StyleBoxLine:
	var s := StyleBoxLine.new()
	s.color = c
	s.thickness = 2
	s.vertical = vertical
	return s
