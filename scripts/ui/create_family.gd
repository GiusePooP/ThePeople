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
var _preview_vp: SubViewport
var _preview_body: SimBody
var _preview_pivot: Node3D
var _preview_post: CanvasLayer
var _name_edit: LineEdit
var _caption: Label
var _drag := false
var _spin := 0.0
var _t := 0.0
var _voice: AudioStreamPlayer
var _phrase: Label
var _intro_until := 0.0
var _intro_trait := ""
# sfondo con le apparizioni
var _bg_vp: SubViewport
var _bg_env: Environment
var _bg_light: SpotLight3D
var _bg_cam: Camera3D
var _apparition: Node3D
var _last_input := 0.0
var _next_flash := 0.0
var _flash_until := 0.0
var _flash_count := 0
var _flash_phase := "on"

const IDLE_BEFORE_FLASH := 4.0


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
	_last_input = _now()
	_next_flash = _now() + IDLE_BEFORE_FLASH + randf_range(2.0, 5.0)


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
	_build_background(root)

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
	var svc := SubViewportContainer.new()
	svc.stretch = true
	svc.size_flags_vertical = Control.SIZE_EXPAND_FILL
	svc.custom_minimum_size = Vector2(420, 440)
	svc.gui_input.connect(_on_preview_input)
	pv.add_child(svc)
	_preview_vp = SubViewport.new()
	_preview_vp.own_world_3d = true
	_preview_vp.msaa_3d = Viewport.MSAA_DISABLED
	svc.add_child(_preview_vp)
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
	var env := Environment.new()
	env.background_mode = Environment.BG_COLOR
	env.background_color = Color("#0b0b10")
	env.ambient_light_source = Environment.AMBIENT_SOURCE_COLOR
	env.ambient_light_color = Color(0.45, 0.45, 0.55)
	env.ambient_light_energy = 0.55
	env.fog_enabled = true
	env.fog_light_color = Color("#0b0b10")
	env.fog_density = 0.05
	var we := WorldEnvironment.new()
	we.environment = env
	_preview_vp.add_child(we)
	var key := SpotLight3D.new()
	key.light_color = Color("#ffd9a8")
	key.light_energy = 6.0
	key.spot_range = 8.0
	key.spot_angle = 32.0
	key.shadow_enabled = true
	_preview_vp.add_child(key)
	key.look_at_from_position(Vector3(1.4, 2.6, 2.2), Vector3(0, 0.9, 0))
	var rim := OmniLight3D.new()
	rim.position = Vector3(-1.2, 1.8, -1.4)
	rim.light_color = Color("#6a8cff")
	rim.light_energy = 2.0
	rim.omni_range = 4.0
	_preview_vp.add_child(rim)
	var floor_mi := MeshInstance3D.new()
	var fm := CylinderMesh.new()
	fm.top_radius = 0.75
	fm.bottom_radius = 0.8
	fm.height = 0.06
	fm.radial_segments = 12
	floor_mi.mesh = fm
	floor_mi.material_override = Ps1.mat(Color("#2a2622"))
	floor_mi.position.y = -0.03
	_preview_vp.add_child(floor_mi)
	_preview_pivot = Node3D.new()
	_preview_vp.add_child(_preview_pivot)
	_preview_body = SimBody.new()
	_preview_pivot.add_child(_preview_body)
	var cam := Camera3D.new()
	cam.fov = 30.0
	_preview_vp.add_child(cam)
	cam.look_at_from_position(Vector3(0, 1.05, 3.6), Vector3(0, 0.88, 0))
	cam.current = true
	_preview_post = CameraRig.make_post()
	_preview_vp.add_child(_preview_post)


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
	_choice("CARATTERE", "trait", SimLook.TRAITS)
	var th := _label(SimLook.TRAIT_HINT.get(lk.trait, ""), 22, DIM)
	th.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	_opts.add_child(th)
	_caption.text = members[current].name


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
	_preview_body.set_pose(keep)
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
	_phrase.text = "%s\n(%s)" % [ph.pop, ph.ita]
	_voice.stream = Lingua.stream_for(ph)
	_voice.pitch_scale = Lingua.voice_pitch(_look(), members[current].name)
	_voice.play()


func _now() -> float:
	return Time.get_ticks_msec() / 1000.0


func _input(ev: InputEvent) -> void:
	if ev is InputEventMouseMotion or ev is InputEventMouseButton or ev is InputEventKey:
		_last_input = _now()
		if _next_flash < _last_input + IDLE_BEFORE_FLASH:
			_next_flash = _last_input + IDLE_BEFORE_FLASH + randf_range(1.0, 4.0)


func _process(delta: float) -> void:
	_t += delta
	_update_background()
	if _intro_until > 0.0 and _now() > _intro_until:
		_intro_until = 0.0
		_preview_body.set_pose("stand")
	if not _drag and _intro_until == 0.0:
		_spin += delta * 0.35
	_preview_pivot.rotation.y = _spin
	_preview_body.animate(delta)
	CameraRig.update_post(_preview_post, Vector2(_preview_vp.size))


func _on_preview_input(ev: InputEvent) -> void:
	if ev is InputEventMouseButton and ev.button_index == MOUSE_BUTTON_LEFT:
		_drag = ev.pressed
	elif ev is InputEventMouseMotion and _drag:
		_spin += ev.relative.x * 0.012


# --- sfondo: apparizioni ------------------------------------------------------
# Sfondo nero. Se il giocatore non tocca nulla per qualche secondo, ogni tanto
# in lontananza qualcosa compare per una frazione di secondo.

func _build_background(root: Control) -> void:
	var svc := SubViewportContainer.new()
	svc.set_anchors_preset(Control.PRESET_FULL_RECT)
	svc.stretch = true
	svc.mouse_filter = Control.MOUSE_FILTER_IGNORE
	root.add_child(svc)
	_bg_vp = SubViewport.new()
	_bg_vp.own_world_3d = true
	_bg_vp.transparent_bg = false
	svc.add_child(_bg_vp)
	_bg_env = Environment.new()
	_bg_env.background_mode = Environment.BG_COLOR
	_bg_env.background_color = BG
	_bg_env.ambient_light_source = Environment.AMBIENT_SOURCE_COLOR
	_bg_env.ambient_light_color = Color(0.3, 0.3, 0.38)
	_bg_env.ambient_light_energy = 0.0
	_bg_env.fog_enabled = true
	_bg_env.fog_light_color = Color("#14161d")
	_bg_env.fog_density = 0.03
	var we := WorldEnvironment.new()
	we.environment = _bg_env
	_bg_vp.add_child(we)
	var ground := MeshInstance3D.new()
	var pm := PlaneMesh.new()
	pm.size = Vector2(120, 120)
	ground.mesh = pm
	ground.material_override = Ps1.mat(Color("#1a1916"))
	ground.position = Vector3(0, 0, -30)
	_bg_vp.add_child(ground)
	_bg_cam = Camera3D.new()
	_bg_cam.fov = 50.0
	_bg_vp.add_child(_bg_cam)
	_bg_cam.look_at_from_position(Vector3(0, 1.6, 0), Vector3(0, 1.2, -20))
	_bg_light = SpotLight3D.new()
	_bg_light.light_color = Color("#c9d4ff")
	_bg_light.light_energy = 0.0
	_bg_light.spot_range = 60.0
	_bg_light.spot_angle = 50.0
	_bg_vp.add_child(_bg_light)
	_bg_light.look_at_from_position(Vector3(0, 3.0, 2.0), Vector3(0, 1.0, -20))
	_bg_vp.add_child(CameraRig.make_post())


func _update_background() -> void:
	var now := _now()
	var idle := now - _last_input
	if _apparition and now > _flash_until:
		if _flash_phase == "on" and _flash_count > 0:
			# a volte un secondo lampo, ancora più breve
			_flash_count -= 1
			_flash_phase = "gap"
			_apparition.visible = false
			_set_flash(false)
			_flash_until = now + 0.07
		elif _flash_phase == "gap":
			_flash_phase = "on"
			_apparition.visible = true
			_set_flash(true)
			_flash_until = now + randf_range(0.04, 0.08)
		else:
			_apparition.queue_free()
			_apparition = null
			_set_flash(false)
	if _apparition == null and idle > IDLE_BEFORE_FLASH and now >= _next_flash:
		_show_apparition()
		_next_flash = now + randf_range(3.5, 9.0)


func _set_flash(on: bool) -> void:
	# il lampo schiarisce la nebbia: le sagome restano nere contro il grigio
	_bg_light.light_energy = 10.0 if on else 0.0
	_bg_env.ambient_light_energy = 0.5 if on else 0.0
	_bg_env.background_color = Color("#3b404c") if on else BG
	_bg_env.fog_light_color = Color("#4a4f5c") if on else Color("#14161d")


func _show_apparition() -> void:
	var kind: String = ["figura", "figura", "folla", "fantasma", "alieno", "sosia"].pick_random()
	var root3 := Node3D.new()
	# zone libere dello schermo: soprattutto a sinistra, sotto l'elenco della famiglia
	var dist := randf_range(9.0, 17.0)
	var ndc := randf_range(-0.95, -0.66) if randf() < 0.7 else randf_range(0.66, 0.95)
	var base := Vector3(ndc * 0.829 * dist, 0, -dist)
	match kind:
		"figura":
			var f := HorrorFactory.shadow_figure(null)
			f.scale *= 1.25
			root3.add_child(f)
		"folla":
			for i in randi_range(4, 7):
				var f := HorrorFactory.shadow_figure(null)
				f.position = Vector3(randf_range(-3.0, 3.0), 0, randf_range(-2.0, 2.0))
				root3.add_child(f)
		"fantasma":
			var g := HorrorFactory.ghost(null)
			g.position.y = 0.3
			root3.add_child(g)
		"alieno":
			var a := HorrorFactory.alien(null)
			a.scale = Vector3.ONE * 1.3
			root3.add_child(a)
		"sosia":
			# uno dei tuoi Sim, immobile, che ti fissa
			var b := SimBody.new()
			root3.add_child(b)
			b.build(_look())
			b.set_pose("stand")
	root3.position = base
	_bg_vp.add_child(root3)
	root3.look_at(Vector3(0, 0, 0) + Vector3(0, root3.position.y, 0), Vector3.UP, true)
	_apparition = root3
	_set_flash(true)
	_flash_until = _now() + randf_range(0.06, 0.16)
	_flash_count = 1 if randf() < 0.35 else 0
	_flash_phase = "on"
	if randf() < 0.6:
		Audio.sfx(["sting_1", "sting_2", "sting_3"].pick_random(), -14.0, randf_range(0.85, 1.1))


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
