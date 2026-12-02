class_name ApparitionBg
extends SubViewportContainer
## Sfondo nero dei menù. Se il giocatore non tocca nulla per qualche secondo,
## ogni tanto lo sfondo lampeggia e in lontananza compare qualcosa per una
## frazione di secondo: figure nere, una folla, un fantasma, un alieno, un Sim.

const IDLE_BEFORE_FLASH := 4.0
const BG := Color("#07070a")

var look_provider: Callable      # restituisce l'aspetto del Sim da mostrare come sosia

var _vp: SubViewport
var cam: Camera3D
var _env: Environment
var _light: SpotLight3D
var _apparition: Node3D
var _last_input := 0.0
var _next_flash := 0.0
var _flash_until := 0.0
var _flash_count := 0
var _flash_phase := "on"


func _ready() -> void:
	set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	stretch = true
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	_vp = SubViewport.new()
	_vp.own_world_3d = true
	add_child(_vp)
	_env = Environment.new()
	_env.background_mode = Environment.BG_COLOR
	_env.background_color = BG
	_env.ambient_light_source = Environment.AMBIENT_SOURCE_COLOR
	_env.ambient_light_color = Color(0.3, 0.3, 0.38)
	_env.ambient_light_energy = 0.0
	_env.fog_enabled = true
	_env.fog_light_color = Color("#14161d")
	_env.fog_density = 0.03
	var we := WorldEnvironment.new()
	we.environment = _env
	_vp.add_child(we)
	var ground := MeshInstance3D.new()
	var pm := PlaneMesh.new()
	pm.size = Vector2(120, 120)
	ground.mesh = pm
	ground.material_override = Ps1.mat(Color("#1a1916"))
	ground.position = Vector3(0, 0, -30)
	_vp.add_child(ground)
	cam = Camera3D.new()
	cam.fov = 50.0
	_vp.add_child(cam)
	cam.look_at_from_position(Vector3(0, 1.6, 0), Vector3(0, 1.2, -20))
	_light = SpotLight3D.new()
	_light.light_color = Color("#c9d4ff")
	_light.light_energy = 0.0
	_light.spot_range = 60.0
	_light.spot_angle = 50.0
	_vp.add_child(_light)
	_light.look_at_from_position(Vector3(0, 3.0, 2.0), Vector3(0, 1.0, -20))
	_vp.add_child(CameraRig.make_post())
	_last_input = _now()
	_next_flash = _now() + IDLE_BEFORE_FLASH + randf_range(2.0, 5.0)


## Mondo 3D dello sfondo: chi lo usa (la creazione della famiglia) ci mette
## dentro la propria scena, così c'è un'unica scena e un'unica telecamera.
func world() -> SubViewport:
	return _vp


func set_view(from: Vector3, to: Vector3) -> void:
	cam.look_at_from_position(from, to)


## Punto del pavimento (y = 0) che si vede in un certo punto dello schermo.
func ground_at(screen_pos: Vector2) -> Vector3:
	var o := cam.project_ray_origin(screen_pos)
	var d := cam.project_ray_normal(screen_pos)
	if absf(d.y) < 0.0001:
		return o + d * 5.0
	return o + d * (-o.y / d.y)


func _now() -> float:
	return Time.get_ticks_msec() / 1000.0


func _input(ev: InputEvent) -> void:
	if not is_visible_in_tree():
		return
	if ev is InputEventMouseMotion or ev is InputEventMouseButton or ev is InputEventKey:
		_last_input = _now()
		if _next_flash < _last_input + IDLE_BEFORE_FLASH:
			_next_flash = _last_input + IDLE_BEFORE_FLASH + randf_range(1.0, 4.0)


func _process(_delta: float) -> void:
	var now := _now()
	if _apparition and now > _flash_until:
		if _flash_phase == "on" and _flash_count > 0:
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
	if _apparition == null and now - _last_input > IDLE_BEFORE_FLASH and now >= _next_flash:
		show_apparition()
		_next_flash = now + randf_range(3.5, 9.0)


func _set_flash(on: bool) -> void:
	# il lampo schiarisce la nebbia: le sagome restano nere contro il grigio
	_light.light_energy = 10.0 if on else 0.0
	_env.ambient_light_energy = 0.5 if on else 0.0
	_env.background_color = Color("#3b404c") if on else BG
	_env.fog_light_color = Color("#4a4f5c") if on else Color("#14161d")


func show_apparition(force_kind: String = "") -> void:
	if _apparition:
		_apparition.queue_free()
	var kind: String = force_kind if force_kind != "" else ["figura", "figura", "folla", "fantasma", "alieno", "sosia"].pick_random()
	var root3 := Node3D.new()
	# zone laterali dello schermo, dove di solito non c'è testo
	var dist := randf_range(9.0, 17.0)
	var ndc := randf_range(-0.95, -0.66) if randf() < 0.7 else randf_range(0.66, 0.95)
	root3.position = Vector3(ndc * 0.829 * dist, 0, -dist)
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
			var b := SimBody.new()
			root3.add_child(b)
			b.build(look_provider.call() if look_provider.is_valid() else SimLook.random())
			b.set_pose("stand")
	_vp.add_child(root3)
	root3.look_at(Vector3(0, root3.position.y, 0), Vector3.UP, true)
	_apparition = root3
	_set_flash(true)
	_flash_until = _now() + randf_range(0.06, 0.16)
	_flash_count = 1 if randf() < 0.35 else 0
	_flash_phase = "on"
	if randf() < 0.6:
		Audio.sfx(["sting_1", "sting_2", "sting_3"].pick_random(), -14.0, randf_range(0.85, 1.1))
