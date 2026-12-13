class_name CreateFamily
extends CanvasLayer
## Schermata "Crea la tua famiglia": da 1 a 4 Sim, ognuno con nome, aspetto,
## vestiti e carattere, con anteprima 3D in stile PS1. Grafica da VHS anni '90.

signal finished(family: Array)     # [{"name": String, "look": Dictionary}]
signal cancelled

const MAX_MEMBERS := 4
const BG := Color("#07070a")
const INK := Color("#e8e2d0")
const RED := Color("#b8322e")
const DIM := Color("#7d786c")

var cancellable: bool = false
var members: Array = []
var current: int = 0

var _font: Font
var _list: VBoxContainer
var _opts: VBoxContainer
var _preview_area: Control          # zona dello schermo dove sta il Sim (e dove lo si trascina)
var _preview_body: SimBody
var _preview_pivot: Node3D
var _stage: Node3D                  # pedana e luci del Sim, dentro la scena dello sfondo
var _name_edit: LineEdit
var _caption: Label
var _drag := false
var _spin := 0.0
var _t := 0.0
var _voice: AudioStreamPlayer
var _phrase: Label
var _intro_until := 0.0
var _intro_trait := ""
var _bg: ApparitionBg


func _ready() -> void:
	layer = 20
	_font = load("res://assets/fonts/VT323-Regular.ttf")
	if members.is_empty():
		var a := SimLook.random("uomo")
		var b := SimLook.random("donna")
		members = [{"name": SimLook.random_name("uomo"), "look": a}, {"name": SimLook.random_name("donna"), "look": b}]
	_voice = AudioStreamPlayer.new()
	_voice.bus = "Voci"
	add_child(_voice)
	_build()
	_select(0)
	Audio.play_music("res://assets/audio/musica/menu.ogg", 3.0)


# --- costruzione -------------------------------------------------------------

func _build() -> void:
	var root := Control.new()
	root.set_anchors_preset(Control.PRESET_FULL_RECT)
	root.theme = _theme()
	add_child(root)
	var bg := ColorRect.new()
	bg.color = BG
	bg.set_anchors_preset(Control.PRESET_FULL_RECT)
	root.add_child(bg)
	_bg = ApparitionBg.new()
	_bg.look_provider = func(): return _look()
	root.add_child(_bg)

	var margin := MarginContainer.new()
	margin.set_anchors_preset(Control.PRESET_FULL_RECT)
	for side in ["left", "right", "top", "bottom"]:
		margin.add_theme_constant_override("margin_" + side, 32)
	root.add_child(margin)
	var col := VBoxContainer.new()
	col.add_theme_constant_override("separation", 14)
	margin.add_child(col)

	var head := HBoxContainer.new()
	head.add_theme_constant_override("separation", 24)
	var title := _label("THE PEOPLE", 64, INK)
	head.add_child(title)
	var sub := _label("crea la tua famiglia", 34, RED)
	sub.size_flags_vertical = Control.SIZE_SHRINK_END
	head.add_child(sub)
	col.add_child(head)

	var body := HBoxContainer.new()
	body.size_flags_vertical = Control.SIZE_EXPAND_FILL
	body.add_theme_constant_override("separation", 26)
	col.add_child(body)

	# famiglia
	var left := VBoxContainer.new()
	left.custom_minimum_size.x = 250
	left.add_theme_constant_override("separation", 8)
	left.add_child(_label("FAMIGLIA", 30, DIM))
	_list = VBoxContainer.new()
	_list.add_theme_constant_override("separation", 6)
	left.add_child(_list)
	left.add_child(_btn("+ aggiungi membro", _add_member))
	left.add_child(_btn("- togli questo membro", _remove_member))
	var hint := _label("Fino a %d persone.\nTrascina il Sim per girarlo." % MAX_MEMBERS, 22, DIM)
	left.add_child(hint)
	body.add_child(left)

	# anteprima
	var pv := VBoxContainer.new()
	pv.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	# il Sim sta nella stessa scena 3D dello sfondo (nebbia, lampi, apparizioni):
	# qui c'è solo la zona dello schermo dove compare e dove lo si trascina
	_preview_area = Control.new()
	_preview_area.size_flags_vertical = Control.SIZE_EXPAND_FILL
	_preview_area.custom_minimum_size = Vector2(420, 440)
	_preview_area.mouse_filter = Control.MOUSE_FILTER_STOP
	_preview_area.gui_input.connect(_on_preview_input)
	pv.add_child(_preview_area)
	_build_stage()
	_caption = _label("", 30, INK)
	_caption.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	pv.add_child(_caption)
	_phrase = _label("", 24, DIM)
	_phrase.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	pv.add_child(_phrase)
	body.add_child(pv)

	# opzioni
	var scroll := ScrollContainer.new()
	scroll.custom_minimum_size.x = 600
	scroll.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	_opts = VBoxContainer.new()
	_opts.add_theme_constant_override("separation", 6)
	_opts.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	scroll.add_child(_opts)
	body.add_child(scroll)

	var foot := HBoxContainer.new()
	foot.add_theme_constant_override("separation", 14)
	foot.alignment = BoxContainer.ALIGNMENT_END
	var ver := _label("v%s" % Boot.current_version(), 22, DIM)
	ver.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	foot.add_child(ver)
	if cancellable:
		foot.add_child(_btn("annulla", func():
			Audio.stop_music(1.0)
			cancelled.emit()))
	foot.add_child(_btn("tutto a caso", _randomize_current))
	# casa arredata o lotto vuoto (più soldi per costruire da zero)
	var start := _btn("", func(): pass)
	var upd := func():
		start.text = "casa: arredata (6.000)" if Game.start_kind == "casa" else "casa: lotto vuoto (20.000)"
	start.pressed.connect(func():
		Game.start_kind = "vuoto" if Game.start_kind == "casa" else "casa"
		upd.call())
	start.tooltip_text = "Arredata: si parte con la casetta e 6.000 simoleon.\nLotto vuoto: niente casa, 20.000 simoleon per costruirla da zero."
	upd.call()
	foot.add_child(start)
	var go := _btn(">> INIZIA A VIVERE", _finish)
	go.add_theme_font_size_override("font_size", 40)
	go.add_theme_color_override("font_color", RED)
	go.add_theme_color_override("font_hover_color", Color("#ff5a4e"))
	foot.add_child(go)
	col.add_child(foot)

	var scan := ColorRect.new()
	scan.set_anchors_preset(Control.PRESET_FULL_RECT)
	scan.mouse_filter = Control.MOUSE_FILTER_IGNORE
	var sm := ShaderMaterial.new()
	sm.shader = _scanline_shader()
	scan.material = sm
	root.add_child(scan)


func _build_stage() -> void:
	var w: SubViewport = _bg.world()
	_bg.set_view(Vector3(0, 0.9, 0), Vector3(0, 0.85, -20))
	_stage = Node3D.new()
	w.add_child(_stage)
	var key := SpotLight3D.new()
	key.light_color = Color("#ffd9a8")
	key.light_energy = 6.0
	key.spot_range = 8.0
	key.spot_angle = 32.0
	key.shadow_enabled = true
	_stage.add_child(key)
	key.position = Vector3(1.4, 2.6, 2.2)
	key.look_at_from_position(key.position, Vector3(0, 0.9, 0))
	var rim := OmniLight3D.new()
	rim.position = Vector3(-1.2, 1.8, -1.4)
	rim.light_color = Color("#6a8cff")
	rim.light_energy = 2.0
	rim.omni_range = 4.0
	_stage.add_child(rim)
	var fill := OmniLight3D.new()
	fill.position = Vector3(0, 1.4, 1.6)
	fill.light_color = Color("#a8a0b8")
	fill.light_energy = 0.6
	fill.omni_range = 3.5
	_stage.add_child(fill)
	var floor_mi := MeshInstance3D.new()
	var fm := CylinderMesh.new()
	fm.top_radius = 0.75
	fm.bottom_radius = 0.8
	fm.height = 0.06
	fm.radial_segments = 12
	floor_mi.mesh = fm
	floor_mi.material_override = Ps1.mat(Color("#2a2622"))
	floor_mi.position.y = 0.0
	_stage.add_child(floor_mi)
	_preview_pivot = Node3D.new()
	_preview_pivot.position.y = 0.03
	_stage.add_child(_preview_pivot)
	_preview_body = SimBody.new()
	_preview_pivot.add_child(_preview_body)


## Mette la pedana nel punto della scena che cade sotto la zona del Sim.
func _place_stage() -> void:
	if _preview_area == null or not _preview_area.is_inside_tree():
		return
	var r := _preview_area.get_global_rect()
	if r.size.x < 2.0:
		return
	var feet := Vector2(r.position.x + r.size.x * 0.5, r.position.y + r.size.y * 0.9)
	var p := _bg.ground_at(feet)
	_stage.position = Vector3(p.x, 0.0, p.z)
	# la pedana guarda sempre la telecamera
	_stage.rotation.y = atan2(-p.x, -p.z)


# --- elenco membri -----------------------------------------------------------

func _refresh_list() -> void:
	for c in _list.get_children():
		c.queue_free()
	for i in members.size():
		var m: Dictionary = members[i]
		var b := _btn("%s %s" % [">" if i == current else " ", m.name], func(): _select(i))
		b.alignment = HORIZONTAL_ALIGNMENT_LEFT
		if i == current:
			b.add_theme_color_override("font_color", RED)
		_list.add_child(b)


func _select(i: int) -> void:
	current = clampi(i, 0, members.size() - 1)
	_refresh_list()
	_build_options()
	_rebuild_preview()
	_intro()


func _add_member() -> void:
	if members.size() >= MAX_MEMBERS:
		return
	var sex: String = ["uomo", "donna"].pick_random()
	members.append({"name": SimLook.random_name(sex), "look": SimLook.random(sex)})
	_select(members.size() - 1)


func _remove_member() -> void:
	if members.size() <= 1:
		return
	members.remove_at(current)
	_select(mini(current, members.size() - 1))


func _randomize_current() -> void:
	var sex: String = ["uomo", "donna"].pick_random()
	members[current] = {"name": SimLook.random_name(sex), "look": SimLook.random(sex)}
	_select(current)


func _finish() -> void:
	Audio.sfx("ui_start", -2.0)
	Audio.stop_music(2.5)
	for m in members:
		if str(m.name).strip_edges() == "":
			m.name = SimLook.random_name(m.look.sex)
	finished.emit(members.duplicate(true))


# --- opzioni -----------------------------------------------------------------

func _look() -> Dictionary:
	return members[current].look


func _apply(key: String, value) -> void:
	_look()[key] = value
	if key == "trait":
		_rebuild_preview()
		_intro()
		return
	if key == "sex":
		var f: bool = value == "donna"
		if f:
			_look().beard = "nessuna"
		members[current].name = SimLook.random_name(value)
		_build_options()
		_refresh_list()
		_rebuild_preview()
		_intro()
		return
	_rebuild_preview()


func _build_options() -> void:
	for c in _opts.get_children():
		c.queue_free()
	var lk := _look()
	_section("NOME")
	var row := HBoxContainer.new()
	_name_edit = LineEdit.new()
	_name_edit.text = members[current].name
	_name_edit.max_length = 14
	_name_edit.custom_minimum_size.x = 300
	_name_edit.text_changed.connect(func(t):
		members[current].name = t
		_caption.text = t
		_refresh_list_names())
	row.add_child(_name_edit)
	_opts.add_child(row)
	_choice("SESSO", "sex", SimLook.SEXES)
	_choice("CORPORATURA", "build", SimLook.BUILDS)
	_swatches("CARNAGIONE", "skin", SimLook.SKINS)
	_choice("CAPELLI", "hair_style", SimLook.HAIR_STYLES)
	_swatches("", "hair", SimLook.HAIRS)
	_swatches("OCCHI", "eyes", SimLook.EYES)
	if lk.sex == "uomo":
		_choice("BARBA", "beard", SimLook.BEARDS)
	_choice("SOPRA", "top", SimLook.TOPS)
	_swatches("", "top_color", SimLook.CLOTHES)
	_choice("SOTTO", "bottom", SimLook.BOTTOMS)
	_swatches("", "bottom_color", SimLook.CLOTHES)
	_swatches("SCARPE", "shoes", SimLook.SHOES)
	_personality()
	_choice("CARATTERE", "trait", SimLook.TRAITS)
	var th := _label(SimLook.TRAIT_HINT.get(lk.trait, ""), 22, DIM)
	th.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	_opts.add_child(th)
	_caption.text = members[current].name


## Personalità come nel primo The Sims: cinque tratti, 25 punti da distribuire.
func _personality() -> void:
	var lk := _look()
	if not lk.get("pers") is Dictionary:
		lk.pers = SimLook.random_pers()
	var p: Dictionary = lk.pers
	var used := 0
	for k in SimLook.PERSONALITY:
		used += int(p.get(k, 5))
	var left := SimLook.PERS_POINTS - used
	_section("PERSONALITÀ  ·  punti da dare: %d" % left)
	for k in SimLook.PERSONALITY:
		var row := HBoxContainer.new()
		row.add_theme_constant_override("separation", 3)
		var v := int(p.get(k, 5))
		var name_l := _label(SimLook.PERSONALITY[k] if v >= 5 else SimLook.PERS_LOW[k], 20, INK)
		name_l.custom_minimum_size.x = 150
		name_l.tooltip_text = "Più alto: %s." % SimLook.PERS_EFFECT[k]
		name_l.mouse_filter = Control.MOUSE_FILTER_PASS
		row.add_child(name_l)
		for i in 10:
			var b := Button.new()
			b.custom_minimum_size = Vector2(22, 22)
			b.focus_mode = Control.FOCUS_NONE
			var on := i < v
			b.add_theme_stylebox_override("normal", _box(RED if on else Color("#3a3630"), INK, 1))
			b.add_theme_stylebox_override("hover", _box(RED.lightened(0.2) if on else Color("#5a544a"), INK, 1))
			b.add_theme_stylebox_override("pressed", _box(RED, INK, 1))
			var want := i + 1 if not (on and i == v - 1) else i     # clic sull'ultimo pallino pieno: lo toglie
			b.pressed.connect(func():
				var cur := int(p.get(k, 5))
				var room := cur + (SimLook.PERS_POINTS - _pers_used(p))
				p[k] = clampi(want, 0, mini(10, room))
				_build_options())
			row.add_child(b)
		_opts.add_child(row)


func _pers_used(p: Dictionary) -> int:
	var used := 0
	for k in SimLook.PERSONALITY:
		used += int(p.get(k, 5))
	return used


func _refresh_list_names() -> void:
	var i := 0
	for b in _list.get_children():
		if i < members.size():
			(b as Button).text = "%s %s" % [">" if i == current else " ", members[i].name]
		i += 1


func _section(text: String) -> void:
	if text != "":
		_opts.add_child(_label(text, 26, DIM))


func _choice(title: String, key: String, options: Dictionary) -> void:
	_section(title)
	var flow := HFlowContainer.new()
	flow.add_theme_constant_override("h_separation", 6)
	flow.add_theme_constant_override("v_separation", 6)
	for k in options:
		var b := _btn(options[k], func():
			_apply(key, k)
			_build_options())
		b.toggle_mode = true
		b.button_pressed = _look().get(key) == k
		if b.button_pressed:
			b.add_theme_color_override("font_color", RED)
			b.add_theme_color_override("font_pressed_color", RED)
		flow.add_child(b)
	_opts.add_child(flow)


func _swatches(title: String, key: String, colors: Array) -> void:
	_section(title)
	var flow := HFlowContainer.new()
	flow.add_theme_constant_override("h_separation", 5)
	flow.add_theme_constant_override("v_separation", 5)
	var cur: Color = _look().get(key, Color.WHITE)
	for hex in colors:
		var c := Color(hex)
		var b := Button.new()
		b.custom_minimum_size = Vector2(34, 30)
		b.focus_mode = Control.FOCUS_NONE
		var picked := c.is_equal_approx(cur)
		var sb := _box(c, INK if picked else Color("#24221e"), 3 if picked else 1)
		b.add_theme_stylebox_override("normal", sb)
		b.add_theme_stylebox_override("hover", _box(c.lightened(0.15), RED, 2))
		b.add_theme_stylebox_override("pressed", sb)
		Audio.hook(b, "ui_swatch")
		b.pressed.connect(func():
			_apply(key, c)
			_build_options())
		flow.add_child(b)
	_opts.add_child(flow)


# --- anteprima ---------------------------------------------------------------

func _rebuild_preview() -> void:
	var keep := _preview_body.pose
	var t := _preview_body._t
	_preview_body.build(_look())
	_preview_body.set_pose(keep, 0.45, 0.0, true)
	_preview_body._t = t
	_caption.text = members[current].name


## Animazione e frase del carattere: il coraggioso si mette in posa, il normale
## saluta, il fifone si rannicchia tremando.
func _intro() -> void:
	var tr: String = _look().get("trait", "normale")
	var pose: String = {"coraggioso": "proud", "normale": "wave", "fifone": "cower"}.get(tr, "wave")
	_preview_body.set_pose(pose)
	_spin = 0.0
	_intro_until = _now() + 3.0
	var ph := Lingua.phrase("intro_" + tr)
	if ph.is_empty():
		return
	_phrase.text = "%s\n(%s)" % [ph.pop, Lang.t(ph.ita)]
	_voice.stream = Lingua.stream_for(ph, false, Lingua.is_female(_look()))
	_voice.pitch_scale = Lingua.voice_pitch(_look(), members[current].name)
	_voice.play()


func _now() -> float:
	return Time.get_ticks_msec() / 1000.0


func _process(delta: float) -> void:
	_t += delta
	if _intro_until > 0.0 and _now() > _intro_until:
		_intro_until = 0.0
		_preview_body.set_pose("stand")
	if not _drag and _intro_until == 0.0:
		_spin += delta * 0.35
	_preview_pivot.rotation.y = _spin
	_preview_body.animate(delta)
	_place_stage()


func _on_preview_input(ev: InputEvent) -> void:
	if ev is InputEventMouseButton and ev.button_index == MOUSE_BUTTON_LEFT:
		_drag = ev.pressed
	elif ev is InputEventMouseMotion and _drag:
		_spin += ev.relative.x * 0.012


# --- stile -------------------------------------------------------------------

func _theme() -> Theme:
	var t := Theme.new()
	t.default_font = _font
	t.default_font_size = 28
	t.set_stylebox("normal", "Button", _box(Color("#121116"), Color("#2c2a26"), 1))
	t.set_stylebox("hover", "Button", _box(Color("#1c1a20"), RED, 1))
	t.set_stylebox("pressed", "Button", _box(Color("#1c1a20"), RED, 2))
	t.set_stylebox("hover_pressed", "Button", _box(Color("#1c1a20"), RED, 2))
	t.set_stylebox("focus", "Button", StyleBoxEmpty.new())
	for c in ["font_color", "font_hover_color", "font_pressed_color", "font_hover_pressed_color", "font_focus_color"]:
		t.set_color(c, "Button", INK)
	t.set_color("font_color", "Label", INK)
	t.set_stylebox("normal", "LineEdit", _box(Color("#121116"), Color("#3a3630"), 1))
	t.set_stylebox("focus", "LineEdit", _box(Color("#121116"), RED, 1))
	t.set_color("font_color", "LineEdit", INK)
	t.set_color("caret_color", "LineEdit", RED)
	t.set_font_size("font_size", "LineEdit", 34)
	return t


func _box(bg: Color, border: Color, w: int) -> StyleBoxFlat:
	var s := StyleBoxFlat.new()
	s.bg_color = bg
	s.border_color = border
	s.set_border_width_all(w)
	s.content_margin_left = 10
	s.content_margin_right = 10
	s.content_margin_top = 2
	s.content_margin_bottom = 2
	return s


func _label(text: String, size: int, color: Color) -> Label:
	var l := Label.new()
	l.text = text
	l.add_theme_font_size_override("font_size", size)
	l.add_theme_color_override("font_color", color)
	return l


func _btn(text: String, cb: Callable) -> Button:
	var b := Button.new()
	b.text = text
	b.focus_mode = Control.FOCUS_NONE
	Audio.hook(b)
	b.pressed.connect(cb)
	return b


func _scanline_shader() -> Shader:
	var sh := Shader.new()
	sh.code = """
shader_type canvas_item;
void fragment() {
	float line = step(0.5, fract(FRAGCOORD.y * 0.5));
	float n = fract(sin(dot(floor(FRAGCOORD.xy / 3.0) + floor(TIME * 12.0), vec2(12.9898, 78.233))) * 43758.5453);
	vec2 d = SCREEN_UV - 0.5;
	float vig = dot(d, d) * 1.3;
	COLOR = vec4(0.0, 0.0, 0.0, line * 0.18 + vig * 0.5 + (n - 0.5) * 0.05);
}
"""
	return sh
