class_name Sogno
extends CanvasLayer
## Il sogno del magazzino: molto raramente, dormendo, il Sim si ritrova in un
## magazzino in prima persona e deve resistere fino all'alba a sei ondate di mostri.
## Si gioca in un mondo 3D a parte (SubViewport), il mondo del Sim resta fermo.

signal finished(survived: bool)

const MAP := "res://assets/sogno/magazzino.scn"
const NAV := "res://assets/sogno/magazzino_nav.res"
const MATS := "res://assets/sogno/materiali.json"
const SND := "res://assets/audio/sogno/%s.wav"
const START := Vector3(-52.0, 1.0, -38.0)       # in mezzo al capannone
const VARIANTS := ["normale", "blackout", "allagato", "nebbia", "scaffali", "fine"]
const MAX_ALIVE := 40
const CIVILIANS := 40
const PAUSE_BETWEEN := 10.0

## Ondate: durata in secondi e quanti nemici far arrivare.
const WAVES := [
	{"dur": 42.0, "n": 15},
	{"dur": 45.0, "n": 24},
	{"dur": 48.0, "n": 33},
	{"dur": 50.0, "n": 45},
	{"dur": 52.0, "n": 57},
	{"dur": 60.0, "n": 58},
]
## Da quale ondata compare ogni nemico, e quanto spesso.
const UNLOCK := {"figura": 0, "cliente": 0, "alieno": 1, "dipendente": 1, "fantasma": 2, "poliziotto": 2, "skinwalker": 3}
const WEIGHT := {"figura": 1.0, "cliente": 1.0, "alieno": 0.7, "dipendente": 1.0, "fantasma": 0.6, "poliziotto": 0.55, "skinwalker": 0.12}
## Nel sogno tornano solo i mostri incontrati; chi non ne ha mai visti sogna il negozio.
const MONSTERS := ["figura", "alieno", "fantasma", "skinwalker"]
const STAFF := ["cliente", "dipendente", "poliziotto"]
const UNIFORM := {"top": "maglietta", "top_color": Color("#b8322a"), "bottom": "pantaloni", "bottom_color": Color("#26262c"), "shoes": Color("#1a1a1a")}
const POLICE := {"top": "camicia", "top_color": Color("#2c4a7a"), "bottom": "pantaloni", "bottom_color": Color("#18202e"), "shoes": Color("#111111")}

var main: Node
var sim: Sim
var variant := "normale"
var pool: Array = []             # nemici possibili in questo sogno
var boss := false                # il dirigente nell'ultima ondata
var paused := false
var player: GiocatoreFps
var world: Node3D
var vp: SubViewport
var kills := 0
var over := false

var _container: SubViewportContainer
var _map: Node3D
var _nav: NavigationRegion3D
var _env: Environment
var _lights: Array = []
var _neon: AudioStreamPlayer3D
var _enemies: Array = []
var _shelves: Array = []
var _civils: Array = []
var _civ_t := 0.0
var _beep_t := 2.0
var _nav_dirty := -1.0
var _nav_baking := false
var _nav_base: NavigationMeshSourceGeometryData3D
var _roof: Array = []                 # [pivot, angolo di apertura]
var striking := false
var _streak_l: Label
var _streak_bar: ColorRect
var _queue: Array = []                # mostri dell'ondata ancora da far arrivare
var _wave := -1
var _wave_t := 0.0
var _between := 3.0
var _spawn_t := 0.0
var _decals: Array = []
var _faces: Array = []                # aspetti dei vicini morti (variante "fine")
var _ready_done := false
var _flicker_t := 0.0
var _fade := 0.0

# interfaccia
var _ui: Control
var _hp_l: Label
var _hp_bar: ColorRect
var _ammo_l: Label
var _wave_l: Label
var _msg_l: Label
var _hint_l: Label
var _red: ColorRect
var _cross: Control
var _hit_t := 0.0
var _msg_t := 0.0
var _black: ColorRect


## Variante del sogno: più cupa man mano che il mondo crolla.
## La variante segue le maledizioni in corso: la fogna allaga, le ombre spengono
## le luci, il quadro porta la nebbia, la fine del mondo svuota il magazzino.
static func pick_variant() -> String:
	var mal = Game.director.mal if Game.director else null
	if Game.society() < 0.2 or (mal and mal.phase("alien_invasion") >= 4):
		return "fine"
	var opts: Array = []
	if mal:
		if mal.phase("fogna") >= 1:
			opts.append("allagato")
		if mal.phase("eternal_night") >= 1:
			opts.append("blackout")
		if mal.phase("quadro") >= 1:
			opts.append("nebbia")
	if opts.is_empty():
		opts = ["normale", "normale", "scaffali"]
	return opts.pick_random()


## Chi c'è nel sogno: i mostri che il Sim ha incontrato, oppure il negozio.
static func pick_pool(s: Sim) -> Array:
	var inc = Game.director.module("incubo") if Game.director else null
	var out: Array = []
	if inc and s:
		for k in inc.monsters_met(s):
			if k in MONSTERS:
				out.append(k)
	return out


func setup(m: Node, s: Sim, v: String) -> void:
	main = m
	sim = s
	variant = v if v in VARIANTS else pick_variant()
	pool = pick_pool(s)
	boss = pool.is_empty()
	if boss:
		pool = STAFF.duplicate()


func _ready() -> void:
	layer = 20
	_container = SubViewportContainer.new()
	_container.set_anchors_preset(Control.PRESET_FULL_RECT)
	_container.stretch = true
	_container.stretch_shrink = 2           # mezza risoluzione: grana PS1 (e costa meno)
	_container.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(_container)
	vp = SubViewport.new()
	vp.own_world_3d = true
	vp.audio_listener_enable_3d = true
	vp.msaa_3d = Viewport.MSAA_DISABLED
	vp.positional_shadow_atlas_size = 1024
	_container.add_child(vp)
	world = Node3D.new()
	world.name = "MondoSogno"
	vp.add_child(world)
	if Ps1.enabled:
		var post := ColorRect.new()
		post.set_anchors_preset(Control.PRESET_FULL_RECT)
		post.mouse_filter = Control.MOUSE_FILTER_IGNORE
		var pm := ShaderMaterial.new()
		pm.shader = load("res://shaders/ps1_post.gdshader")
		post.material = pm
		pm.set_shader_parameter("res", (get_viewport().get_visible_rect().size / 3.0).floor())
		add_child(post)
	_build_world()
	_build_ui()
	_build_player()
	Input.mouse_mode = Input.MOUSE_MODE_CAPTURED
	_message("Stai sognando.", 3.0)
	_hint_l.text = Lang.t("WASD muoviti · Maiusc corri · Spazio salta · clic spara · R ricarica · 1-3 o rotella cambia arma · F torcia · Q bombardamento · spingi gli scaffali camminandoci contro · Esc pausa")
	# la mappa di navigazione è pronta solo dopo una sincronizzazione del server
	var map := world.get_world_3d().navigation_map
	for i in 120:
		await get_tree().physics_frame
		if NavigationServer3D.map_get_iteration_id(map) > 0 and nav_point_near(START).distance_to(START) < 10.0:
			break
	var p := nav_point_near(START)
	player.global_position = p + Vector3(0, 0.1, 0)
	_spawn_civilians()
	_spawn_pickups(true)
	_ready_done = true


# --- mondo -----------------------------------------------------------------

func _build_world() -> void:
	_env = Environment.new()
	_env.background_mode = Environment.BG_COLOR
	_env.ambient_light_source = Environment.AMBIENT_SOURCE_COLOR
	_env.fog_enabled = true
	_env.fog_light_color = Color(0.32, 0.34, 0.38)
	_env.fog_density = 0.012
	_env.tonemap_mode = Environment.TONE_MAPPER_FILMIC
	match variant:
		"blackout":
			_env.background_color = Color(0.02, 0.02, 0.03)
			_env.ambient_light_color = Color(0.08, 0.08, 0.1)
			_env.fog_light_color = Color(0.02, 0.02, 0.03)
			_env.fog_density = 0.03
		"nebbia":
			_env.background_color = Color(0.55, 0.57, 0.58)
			_env.ambient_light_color = Color(0.42, 0.43, 0.45)
			_env.fog_light_color = Color(0.56, 0.58, 0.6)
			_env.fog_density = 0.07
		"fine":
			_env.background_color = Color(0.12, 0.02, 0.02)
			_env.ambient_light_color = Color(0.3, 0.1, 0.1)
			_env.fog_light_color = Color(0.25, 0.04, 0.04)
			_env.fog_density = 0.025
		_:
			_env.background_color = Color(0.1, 0.11, 0.16)
			_env.ambient_light_color = Color(0.32, 0.33, 0.38)
	var we := WorldEnvironment.new()
	we.environment = _env
	world.add_child(we)
	var moon := DirectionalLight3D.new()
	moon.rotation_degrees = Vector3(-50, 35, 0)
	moon.light_energy = 0.25 if variant != "blackout" else 0.05
	moon.light_color = Color(0.6, 0.66, 0.85) if variant != "fine" else Color(0.9, 0.3, 0.25)
	moon.shadow_enabled = false
	world.add_child(moon)
	_map = load(MAP).instantiate()
	world.add_child(_map)
	_apply_materials()
	_setup_roof()
	_build_props()
	_build_bounds()
	_nav = NavigationRegion3D.new()
	_nav.navigation_mesh = load(NAV)
	world.add_child(_nav)
	# i neon del capannone, su una griglia
	for ix in 3:
		for iz in 6:
			var l := OmniLight3D.new()
			l.position = Vector3(-72.0 + ix * 20.0, 9.0, -92.0 + iz * 20.0)
			l.omni_range = 19.0
			l.omni_attenuation = 0.8
			l.light_color = Color(0.85, 0.95, 1.0) if variant != "fine" else Color(1.0, 0.35, 0.3)
			l.light_energy = 1.6
			if variant == "blackout":
				l.light_energy = 0.0 if randf() < 0.8 else 0.9
			l.set_meta("base", l.light_energy)
			world.add_child(l)
			_lights.append(l)
	_neon = AudioStreamPlayer3D.new()
	_neon.stream = _stream("neon")
	if _neon.stream is AudioStreamWAV:
		(_neon.stream as AudioStreamWAV).loop_mode = AudioStreamWAV.LOOP_FORWARD
		(_neon.stream as AudioStreamWAV).loop_end = int((_neon.stream as AudioStreamWAV).get_length() * (_neon.stream as AudioStreamWAV).mix_rate)
	_neon.position = START + Vector3(0, 6, 0)
	_neon.unit_size = 30.0
	_neon.volume_db = -8.0
	world.add_child(_neon)
	_neon.play()
	# brusio della folla e musichetta dagli altoparlanti; i bip delle casse
	if variant != "fine":
		for p in [Vector3(-66, 3, -35), Vector3(-40, 3, -25), Vector3(-40, 3, -68)]:
			_ambient("folla", p, -6.0, 1.0, 30.0)
	var dark := variant in ["blackout", "fine", "allagato"]
	for p in [Vector3(-60, 8, -20), Vector3(-40, 8, -50), Vector3(-34, 6, 12)]:
		_ambient("muzak", p, -10.0, 0.78 if dark else 1.0, 25.0)
	if variant == "allagato":
		var water := MeshInstance3D.new()
		var pm := PlaneMesh.new()
		pm.size = Vector2(56, 124)
		water.mesh = pm
		water.position = Vector3(-52, 1.05, -39)
		var wm := StandardMaterial3D.new()
		wm.albedo_color = Color(0.12, 0.2, 0.22, 0.7)
		wm.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
		wm.metallic = 0.6
		wm.roughness = 0.1
		water.material_override = wm
		world.add_child(water)
	if variant == "fine":
		for e in Game.neighbors:
			if e.get("dead", false):
				_faces.append(Game.neighbor_look(e))
		for n in Game.departed:
			for m in Game.family:
				if m.name == n and m.has("look"):
					_faces.append(SimLook.from_save(m.look))


func _ambient(n: String, p: Vector3, vol: float, pitch: float, size: float) -> void:
	var a := AudioStreamPlayer3D.new()
	var st: AudioStream = _stream(n)
	if st is AudioStreamWAV:
		st = st.duplicate()
		(st as AudioStreamWAV).loop_mode = AudioStreamWAV.LOOP_FORWARD
		(st as AudioStreamWAV).loop_end = int((st as AudioStreamWAV).get_length() * (st as AudioStreamWAV).mix_rate)
	a.stream = st
	a.bus = "Effetti"
	a.volume_db = vol
	a.pitch_scale = pitch
	a.unit_size = size
	a.max_distance = 120.0
	a.position = p
	world.add_child(a)
	a.play(randf() * 3.0)


func _apply_materials() -> void:
	var data: Dictionary = JSON.parse_string(FileAccess.get_file_as_string(MATS))
	var cache := {}
	var all: Array = _map.get_children()
	if _map.has_node("Tetto"):
		all.append_array(_map.get_node("Tetto").get_children())
	for c in all:
		if not c is MeshInstance3D:
			continue
		var mi: MeshInstance3D = c
		if mi.mesh.get_surface_count() > 1:
			for si in mi.mesh.get_surface_count():
				mi.set_surface_override_material(si, _ps1_mat(data, cache, String(mi.mesh.surface_get_name(si)).to_lower()))
			continue
		var mname := String(mi.mesh.surface_get_name(0)).to_lower()
		var tipo: String = data.predefinito
		var emit := 0.0
		for r in data.regole:
			if mname.contains(str(r[0])):
				tipo = r[1]
				emit = float(r[2])
				break
		var key := "%s_%s" % [tipo, emit]
		if not cache.has(key):
			var m := ShaderMaterial.new()
			m.shader = load("res://shaders/ps1.gdshader")
			m.set_shader_parameter("tex", load("res://assets/sogno/tex/%s.png" % tipo))
			m.set_shader_parameter("use_tex", true)
			m.set_shader_parameter("world_uv", true)
			m.set_shader_parameter("world_uv_scale", 1.0 / float(data.tipi[tipo].scala))
			m.set_shader_parameter("emission", emit)
			cache[key] = m
		mi.material_override = cache[key]
		if tipo in ["vetro", "plastica_trasp"]:
			mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF


func _ps1_mat(data: Dictionary, cache: Dictionary, mname: String) -> ShaderMaterial:
	var tipo: String = data.predefinito
	var emit := 0.0
	for r in data.regole:
		if mname.contains(str(r[0])):
			tipo = r[1]
			emit = float(r[2])
			break
	var key := "%s_%s" % [tipo, emit]
	if not cache.has(key):
		var m := ShaderMaterial.new()
		m.shader = load("res://shaders/ps1.gdshader")
		m.set_shader_parameter("tex", load("res://assets/sogno/tex/%s.png" % tipo))
		m.set_shader_parameter("use_tex", true)
		m.set_shader_parameter("world_uv", true)
		m.set_shader_parameter("world_uv_scale", 1.0 / float(data.tipi[tipo].scala))
		m.set_shader_parameter("emission", emit)
		cache[key] = m
	return cache[key]


## Le due falde del tetto: ognuna su un cardine al bordo esterno, per aprirsi a portellone.
func _setup_roof() -> void:
	if not _map.has_node("Tetto"):
		return
	for mi in _map.get_node("Tetto").get_children():
		var a: AABB = (mi as MeshInstance3D).mesh.get_aabb()
		var left := a.get_center().x < -52.0
		var hinge := Vector3(a.position.x if left else a.end.x, a.position.y, a.get_center().z)
		var pivot := Node3D.new()
		pivot.position = hinge
		world.add_child(pivot)
		mi.reparent(pivot, false)
		mi.position = -hinge
		_roof.append([pivot, deg_to_rad(100.0) if left else deg_to_rad(-100.0)])


## Scaffali e carrelli: nella mappa originale pesavano milioni di triangoli,
## qui sono blocchi semplici costruiti al volo.
func _build_props() -> void:
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	var rnd := RandomNumberGenerator.new()
	rnd.seed = 616
	var shelf_list: Array = []
	var mat := StandardMaterial3D.new()
	mat.vertex_color_use_as_albedo = true
	mat.roughness = 0.9
	mat.cull_mode = BaseMaterial3D.CULL_DISABLED
	# ogni scaffale è un corpo a sé: il giocatore lo può spingere
	for mk in _map.get_node("Scaffali").get_children():
		var a: AABB = mk.get_meta("aabb")
		var xf: Transform3D = mk.transform
		if variant == "scaffali" and rnd.randf() < 0.35:
			# gli scaffali non sono dove dovrebbero
			xf = Transform3D(xf.basis.rotated(Vector3.UP, rnd.randf_range(-0.8, 0.8)), xf.origin + Vector3(rnd.randf_range(-2, 2), 0, rnd.randf_range(-2, 2)))
		shelf_list.append([xf, a])
		var body := ScaffaleSogno.new()
		body.sogno = self
		body.aabb = a
		var center := xf * a.get_center()
		body.position = center
		var local := Transform3D(xf.basis, xf.origin - center)
		var sst := SurfaceTool.new()
		sst.begin(Mesh.PRIMITIVE_TRIANGLES)
		_shelf(sst, local, a, rnd)
		var mi := MeshInstance3D.new()
		mi.mesh = sst.commit()
		mi.material_override = mat
		body.add_child(mi)
		var cs := CollisionShape3D.new()
		var bs := BoxShape3D.new()
		bs.size = a.size * ScaffaleSogno.GAP
		cs.shape = bs
		cs.transform = Transform3D(xf.basis, Vector3.ZERO)
		body.add_child(cs)
		world.add_child(body)
		_shelves.append(body)
	for mk in _map.get_node("Carrelli").get_children():
		var a: AABB = mk.get_meta("aabb", AABB(Vector3(-0.4, -0.25, -0.4), Vector3(0.8, 0.5, 0.8)))
		_cart(st, mk.transform, a)
	var mi2 := MeshInstance3D.new()
	mi2.mesh = st.commit()
	mi2.material_override = mat
	world.add_child(mi2)
	Supermercato.build(world, shelf_list, variant in ["blackout", "fine", "allagato"])


## Box nello spazio locale dell'oggetto (Z in alto, come in Unreal).
func _lbox(st: SurfaceTool, xf: Transform3D, mn: Vector3, mx: Vector3, col: Color) -> void:
	var c := [Vector3(mn.x, mn.y, mn.z), Vector3(mx.x, mn.y, mn.z), Vector3(mx.x, mx.y, mn.z), Vector3(mn.x, mx.y, mn.z),
		Vector3(mn.x, mn.y, mx.z), Vector3(mx.x, mn.y, mx.z), Vector3(mx.x, mx.y, mx.z), Vector3(mn.x, mx.y, mx.z)]
	var faces := [[0, 3, 2, 1], [4, 5, 6, 7], [0, 1, 5, 4], [2, 3, 7, 6], [1, 2, 6, 5], [0, 4, 7, 3]]
	for f in faces:
		var p := [xf * c[f[0]], xf * c[f[1]], xf * c[f[2]], xf * c[f[3]]]
		# verso l'esterno anche se la trasformazione è specchiata (gli scaffali della mappa lo sono)
		var mid := (mn + mx) * 0.5
		var n: Vector3 = (xf.basis * ((c[f[0]] + c[f[2]]) * 0.5 - mid)).normalized()
		var shade := 0.6 + 0.4 * maxf(0.0, n.y) + 0.15 * absf(n.x)
		var cc := Color(col.r * shade, col.g * shade, col.b * shade)
		for k in [0, 1, 2, 0, 2, 3]:
			st.set_color(cc)
			st.set_normal(n)
			st.add_vertex(p[k])


func _shelf(st: SurfaceTool, xf: Transform3D, a: AABB, rnd: RandomNumberGenerator) -> void:
	var mn := a.position
	var mx := a.end
	var blue := Color("#2e4f8f")
	var orange := Color("#c8742a")
	var deck := Color("#5e5a54")
	var t := 0.05
	for px in [mn.x, mx.x - t]:
		for py in [mn.y, mx.y - t]:
			_lbox(st, xf, Vector3(px, py, mn.z), Vector3(px + t, py + t, mx.z), blue)
	var levels := 4
	for i in levels:
		var z := mn.z + 0.08 + (mx.z - mn.z - 0.1) * float(i) / float(levels - 1)
		# ripiano grigio, traversi arancioni davanti e dietro
		_lbox(st, xf, Vector3(mn.x + t, mn.y, z - 0.02), Vector3(mx.x - t, mx.y, z), deck)
		for ex in [mn.x, mx.x - t]:
			_lbox(st, xf, Vector3(ex, mn.y, z - 0.08), Vector3(ex + t, mx.y, z), orange)
		# scatole e merce sugli scaffali
		if i < levels - 1:
			var y := mn.y + 0.05
			while y < mx.y - 0.25:
				var w := rnd.randf_range(0.2, 0.5)
				if rnd.randf() < 0.75:
					var hgt := rnd.randf_range(0.07, 0.16)
					_goods(st, xf, Vector3(mn.x + 0.06, y, z), Vector3(mx.x - 0.06, y + w - 0.03, z + hgt), rnd)
				y += w


## Merce su un tratto di ripiano: bottiglie, lattine, scatole o sacchi.
func _goods(st: SurfaceTool, xf: Transform3D, mn: Vector3, mx: Vector3, rnd: RandomNumberGenerator) -> void:
	var kind := rnd.randi() % 5
	var base := Color.from_hsv(rnd.randf(), rnd.randf_range(0.35, 0.75), rnd.randf_range(0.5, 0.9))
	match kind:
		0:   # bottiglie: alte e strette, in fila
			var yy := mn.y
			while yy < mx.y - 0.06:
				for dx in [0.1, 0.22, 0.34]:
					_lbox(st, xf, Vector3(mn.x + dx, yy, mn.z), Vector3(mn.x + dx + 0.06, yy + 0.06, mn.z + 0.11), base)
					_lbox(st, xf, Vector3(mn.x + dx + 0.02, yy + 0.02, mn.z + 0.11), Vector3(mn.x + dx + 0.04, yy + 0.04, mn.z + 0.14), Color.WHITE)
				yy += 0.08
		1:   # lattine: basse, due file
			var yy := mn.y
			while yy < mx.y - 0.05:
				for dx in [0.08, 0.18, 0.28, 0.38]:
					_lbox(st, xf, Vector3(mn.x + dx, yy, mn.z), Vector3(mn.x + dx + 0.07, yy + 0.07, mn.z + 0.05), base)
					_lbox(st, xf, Vector3(mn.x + dx, yy, mn.z + 0.05), Vector3(mn.x + dx + 0.07, yy + 0.07, mn.z + 0.1), base.darkened(0.1))
				yy += 0.085
		2:   # sacchi (pasta, farina, crocchette)
			_lbox(st, xf, Vector3(mn.x + 0.05, mn.y, mn.z), Vector3(mx.x - 0.2, mx.y, mn.z + minf(0.1, mx.z - mn.z)), base.lightened(0.2))
		_:   # scatole colorate, con il cartone dietro
			_lbox(st, xf, Vector3(mn.x + 0.05, mn.y, mn.z), Vector3(mx.x - 0.05, mx.y, mx.z), Color.from_hsv(0.08, 0.45, 0.6))
			_lbox(st, xf, Vector3(mn.x + 0.02, mn.y + 0.02, mn.z + 0.02), Vector3(mn.x + 0.06, mx.y - 0.02, mx.z - 0.02), base)


func _cart(st: SurfaceTool, xf: Transform3D, a: AABB) -> void:
	var mn := a.position
	var mx := a.end
	var metal := Color("#9aa0a6")
	var red := Color("#a02a24")
	var t := 0.02
	var bz := mn.z + (mx.z - mn.z) * 0.35
	# cesto (solo i bordi), maniglia, ruote
	_lbox(st, xf, Vector3(mn.x, mn.y, bz), Vector3(mx.x, mn.y + t, mx.z), metal)
	_lbox(st, xf, Vector3(mn.x, mx.y - t, bz), Vector3(mx.x, mx.y, mx.z), metal)
	_lbox(st, xf, Vector3(mn.x, mn.y, bz), Vector3(mn.x + t, mx.y, mx.z), metal)
	_lbox(st, xf, Vector3(mx.x - t, mn.y, bz), Vector3(mx.x, mx.y, mx.z), metal)
	_lbox(st, xf, Vector3(mn.x, mn.y, bz), Vector3(mx.x, mx.y, bz + t), metal)
	_lbox(st, xf, Vector3(mx.x, mn.y, mx.z - 0.04), Vector3(mx.x + 0.05, mx.y, mx.z), red)
	for wx in [mn.x + 0.05, mx.x - 0.1]:
		for wy in [mn.y + 0.05, mx.y - 0.1]:
			_lbox(st, xf, Vector3(wx, wy, mn.z), Vector3(wx + 0.05, wy + 0.05, mn.z + 0.08), Color("#222222"))
		_lbox(st, xf, Vector3(wx + 0.02, mn.y + 0.07, mn.z + 0.06), Vector3(wx + 0.03, mx.y - 0.07, bz), metal)


## Muro invisibile lungo la recinzione: si gioca solo dentro.
func _build_bounds() -> void:
	var f: AABB = _map.get_meta("recinto")
	var body := StaticBody3D.new()
	body.collision_layer = GiocatoreFps.L_WORLD
	world.add_child(body)
	var c := f.get_center()
	var walls := [
		[Vector3(f.size.x + 2, 30, 1), Vector3(c.x, 10, f.position.z)],
		[Vector3(f.size.x + 2, 30, 1), Vector3(c.x, 10, f.end.z)],
		[Vector3(1, 30, f.size.z + 2), Vector3(f.position.x, 10, c.z)],
		[Vector3(1, 30, f.size.z + 2), Vector3(f.end.x, 10, c.z)],
	]
	for w in walls:
		var cs := CollisionShape3D.new()
		var bs := BoxShape3D.new()
		bs.size = w[0]
		cs.shape = bs
		cs.position = w[1]
		body.add_child(cs)


func _build_player() -> void:
	player = GiocatoreFps.new()
	player.sogno = self
	world.add_child(player)
	player.global_position = START + Vector3(0, 1, 0)
	player.died.connect(func(): _end(false))
	player.hurt.connect(func(_n): _red.color.a = minf(0.6, _red.color.a + 0.35))
	player.shot.connect(func(hit): if hit: _hit_t = 0.12)
	if variant in ["blackout", "fine"]:
		player.flashlight.visible = true


# --- interfaccia ---------------------------------------------------------------

func _label(size: int, col: Color = Color.WHITE) -> Label:
	var l := Label.new()
	l.add_theme_font_size_override("font_size", size)
	l.add_theme_color_override("font_color", col)
	l.add_theme_color_override("font_shadow_color", Color(0, 0, 0, 0.9))
	l.add_theme_constant_override("shadow_offset_x", 2)
	l.add_theme_constant_override("shadow_offset_y", 2)
	l.mouse_filter = Control.MOUSE_FILTER_IGNORE
	return l


func _build_ui() -> void:
	_ui = Control.new()
	_ui.set_anchors_preset(Control.PRESET_FULL_RECT)
	_ui.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(_ui)
	_red = ColorRect.new()
	_red.set_anchors_preset(Control.PRESET_FULL_RECT)
	_red.color = Color(0.6, 0.0, 0.0, 0.0)
	_red.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_ui.add_child(_red)
	_cross = Control.new()
	_cross.set_anchors_preset(Control.PRESET_CENTER)
	_cross.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_ui.add_child(_cross)
	for r in [Rect2(-1, -10, 2, 6), Rect2(-1, 4, 2, 6), Rect2(-10, -1, 6, 2), Rect2(4, -1, 6, 2)]:
		var cr := ColorRect.new()
		cr.position = r.position
		cr.size = r.size
		cr.color = Color(1, 1, 1, 0.85)
		cr.mouse_filter = Control.MOUSE_FILTER_IGNORE
		_cross.add_child(cr)
	_hp_l = _label(30, Color("#f2e6d8"))
	_hp_l.set_anchors_preset(Control.PRESET_BOTTOM_LEFT)
	_hp_l.position = Vector2(34, -84)
	_ui.add_child(_hp_l)
	var bar_bg := ColorRect.new()
	bar_bg.color = Color(0, 0, 0, 0.6)
	bar_bg.set_anchors_preset(Control.PRESET_BOTTOM_LEFT)
	bar_bg.position = Vector2(34, -40)
	bar_bg.size = Vector2(240, 14)
	bar_bg.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_ui.add_child(bar_bg)
	_hp_bar = ColorRect.new()
	_hp_bar.color = Color("#c2362c")
	_hp_bar.size = Vector2(240, 14)
	_hp_bar.mouse_filter = Control.MOUSE_FILTER_IGNORE
	bar_bg.add_child(_hp_bar)
	_streak_l = _label(18, Color("#ffd27a"))
	_streak_l.set_anchors_preset(Control.PRESET_BOTTOM_LEFT)
	_streak_l.position = Vector2(34, -122)
	_ui.add_child(_streak_l)
	_ammo_l = _label(28, Color("#f2e6d8"))
	_ammo_l.set_anchors_preset(Control.PRESET_BOTTOM_RIGHT)
	_ammo_l.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
	_ammo_l.position = Vector2(-420, -84)
	_ammo_l.size = Vector2(390, 40)
	_ui.add_child(_ammo_l)
	_wave_l = _label(26, Color("#e8d9b0"))
	_wave_l.set_anchors_preset(Control.PRESET_CENTER_TOP)
	_wave_l.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_wave_l.position = Vector2(-300, 22)
	_wave_l.size = Vector2(600, 40)
	_ui.add_child(_wave_l)
	_msg_l = _label(44, Color("#f2ece0"))
	_msg_l.set_anchors_preset(Control.PRESET_CENTER)
	_msg_l.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_msg_l.position = Vector2(-500, -160)
	_msg_l.size = Vector2(1000, 60)
	_ui.add_child(_msg_l)
	_hint_l = _label(15, Color(0.85, 0.85, 0.8, 0.75))
	_hint_l.set_anchors_preset(Control.PRESET_CENTER_BOTTOM)
	_hint_l.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_hint_l.position = Vector2(-600, -30)
	_hint_l.size = Vector2(1200, 24)
	_ui.add_child(_hint_l)
	_black = ColorRect.new()
	_black.set_anchors_preset(Control.PRESET_FULL_RECT)
	_black.color = Color(0, 0, 0, 1)
	_black.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_ui.add_child(_black)
	var tw := create_tween()
	tw.tween_property(_black, "color:a", 0.0, 1.6)


func _message(t: String, secs: float = 2.5) -> void:
	_msg_l.text = Lang.t(t)
	_msg_t = secs


func _refresh_ui(delta: float) -> void:
	_hp_l.text = "♥ %d" % ceili(player.health)
	_hp_bar.size.x = 240.0 * player.health / 100.0
	if striking:
		_streak_l.text = Lang.t("Bombardamento a tappeto!")
	elif player.strike_ready:
		_streak_l.text = Lang.t("Bombardamento pronto: premi Q")
		_streak_l.modulate.a = 0.6 + 0.4 * sin(Time.get_ticks_msec() * 0.008)
	else:
		_streak_l.modulate.a = 1.0
		_streak_l.text = Lang.t("Serie %d/%d") % [player.streak, GiocatoreFps.STREAK_GOAL] if player.streak > 0 else ""
	var def: Dictionary = ArmiSogno.DEFS[player.weapon]
	var res: int = int(player.reserve[player.weapon])
	_ammo_l.text = "%s   %d / %s" % [Lang.t(def.name), int(player.mag[player.weapon]), "∞" if res < 0 else str(res)]
	if _wave < 0 or _between > 0.0:
		var n := _wave + 2
		_wave_l.text = Lang.t("Ondata %d tra %d") % [n, ceili(_between)] if n <= WAVES.size() else ""
	else:
		var left := maxf(0.0, float(WAVES[_wave].dur) - _wave_t)
		_wave_l.text = Lang.t("Ondata %d/%d · %d:%02d · abbattuti %d") % [_wave + 1, WAVES.size(), int(left / 60.0), int(left) % 60, kills]
	_red.color.a = move_toward(_red.color.a, 0.0, delta * 0.8)
	_hit_t -= delta
	for c in _cross.get_children():
		(c as ColorRect).color = Color(1, 0.3, 0.25, 1) if _hit_t > 0.0 else Color(1, 1, 1, 0.85)
	_msg_t -= delta
	_msg_l.modulate.a = clampf(_msg_t, 0.0, 1.0)
	if _hint_l.modulate.a > 0.0 and _wave >= 1:
		_hint_l.modulate.a = move_toward(_hint_l.modulate.a, 0.0, delta * 0.3)


# --- ciclo ---------------------------------------------------------------------

func _input(event: InputEvent) -> void:
	if over:
		get_viewport().set_input_as_handled()
		return
	if event.is_action_pressed("console"):
		Input.mouse_mode = Input.MOUSE_MODE_VISIBLE
		return   # la console resta del gioco
	if main.console.is_open() or main.pause_menu.visible:
		return
	if event.is_action_pressed("menu"):
		Input.mouse_mode = Input.MOUSE_MODE_VISIBLE
		main.pause_menu.open()
		get_viewport().set_input_as_handled()
		return
	vp.push_input(event)
	get_viewport().set_input_as_handled()


func _process(delta: float) -> void:
	var p: bool = main.pause_menu.visible or main.console.is_open()
	if p != paused:
		paused = p
		world.process_mode = Node.PROCESS_MODE_DISABLED if paused else Node.PROCESS_MODE_INHERIT
		Input.mouse_mode = Input.MOUSE_MODE_VISIBLE if paused else Input.MOUSE_MODE_CAPTURED
	if paused or not _ready_done:
		return
	_refresh_ui(delta)
	_flicker(delta)
	if over:
		return
	_waves(delta)
	_beep_t -= delta
	if _beep_t <= 0.0 and not Supermercato.checkouts.is_empty():
		_beep_t = randf_range(1.5, 5.0)
		sfx_at(Supermercato.checkouts.pick_random(), "bip", -10.0)
	_civ_t -= delta
	if _civ_t <= 0.0 and variant != "fine":
		_civ_t = 2.5
		_civils = _civils.filter(func(c): return is_instance_valid(c) and not c.dead)
		if _civils.size() < CIVILIANS:
			_spawn_civilian(true)
	if _nav_dirty > 0.0:
		_nav_dirty -= delta
		if _nav_dirty <= 0.0:
			_rebake_nav()


func _flicker(delta: float) -> void:
	_flicker_t -= delta
	if _flicker_t > 0.0:
		return
	_flicker_t = randf_range(0.05, 0.4)
	var chance := 0.03 if variant == "normale" else 0.12
	if _wave >= 0:
		chance += 0.02 * _wave
	for l in _lights:
		var base: float = l.get_meta("base")
		l.light_energy = base * (0.0 if randf() < chance else 1.0)


func _waves(delta: float) -> void:
	if _between > 0.0:
		_between -= delta
		if _between <= 0.0:
			_start_wave(_wave + 1)
		return
	_wave_t += delta
	var w: Dictionary = WAVES[_wave]
	# i mostri arrivano nel primo 70% dell'ondata
	_spawn_t -= delta
	if not _queue.is_empty() and _spawn_t <= 0.0 and _alive() < MAX_ALIVE:
		_spawn_t = float(w.dur) * 0.7 / maxf(1.0, float(_wave_total(w)))
		_spawn_enemy(_queue.pop_front())
	if _wave_t >= float(w.dur):
		if _wave >= WAVES.size() - 1:
			_end(true)
		else:
			_between = PAUSE_BETWEEN
			_message("Resisti.", 2.0)
			_spawn_pickups(false)


func _wave_total(w: Dictionary) -> int:
	return int(w.n)


func _start_wave(i: int) -> void:
	_wave = i
	_wave_t = 0.0
	_spawn_t = 0.5
	_queue.clear()
	var w: Dictionary = WAVES[i]
	var kinds: Array = pool.filter(func(k): return int(UNLOCK.get(k, 0)) <= i)
	if kinds.is_empty():
		kinds = [pool[0]]
		for k in pool:
			if int(UNLOCK.get(k, 0)) < int(UNLOCK.get(kinds[0], 0)):
				kinds = [k]
	var tot := 0.0
	for k in kinds:
		tot += float(WEIGHT.get(k, 1.0))
	for n in int(w.n):
		var r := randf() * tot
		var kind: String = kinds[-1]
		for k in kinds:
			r -= float(WEIGHT.get(k, 1.0))
			if r <= 0.0:
				kind = k
				break
		if variant == "fine" and kind == "figura":
			kind = "volto"
		_queue.append(kind)
	_queue.shuffle()
	if boss and i == WAVES.size() - 1:
		_queue.insert(mini(4, _queue.size()), "dirigente")   # arriva insieme agli altri
	sfx_at(player.global_position + Vector3(0, 6, 0), "ondata", -4.0)
	_message("Ondata %d" % (i + 1) if i < WAVES.size() - 1 else "Ultima ondata", 2.5)


func _alive() -> int:
	_enemies = _enemies.filter(func(e): return is_instance_valid(e) and not e.dying)
	return _enemies.size()


func _spawn_enemy(kind: String) -> void:
	var e := NemicoSogno.new()
	var lk := {}
	match kind:
		"skinwalker":
			lk = sim.look
		"volto":
			lk = _faces.pick_random() if not _faces.is_empty() else SimLook.random()
		"dipendente":
			lk = SimLook.random()
			lk.merge(UNIFORM, true)
		"poliziotto":
			lk = SimLook.random()
			lk.merge(POLICE, true)
		"dirigente":
			lk = SimLook.random("uomo")
			lk.merge(UNIFORM, true)
			lk.top = "camicia"
			lk.hair_style = "corti"
			lk.beard = "nessuna"
			lk.build = "media"
	e.setup(kind, self, player, lk)
	world.add_child(e)
	e.global_position = _spawn_point()
	_enemies.append(e)


## Un punto raggiungibile lontano dal giocatore (e possibilmente fuori dalla sua vista).
func _spawn_point() -> Vector3:
	var map := world.get_world_3d().navigation_map
	var best := Vector3.ZERO
	var best_score := -INF
	for i in 14:
		var p := NavigationServer3D.map_get_random_point(map, 1, false)
		var d := p.distance_to(player.global_position)
		var score := -absf(d - 30.0)
		if d < 14.0:
			score -= 100.0
		if can_see_point(p + Vector3(0, 1.5, 0)):
			score -= 20.0
		if score > best_score:
			best_score = score
			best = p
	return best + Vector3(0, 0.1, 0)


func _spawn_civilians() -> void:
	if variant == "fine":
		return
	for i in CIVILIANS:
		_spawn_civilian(false)


## Un civile dentro il supermercato; quando ricompare lo fa lontano dalla vista.
func _spawn_civilian(hidden: bool) -> void:
	var p := Vector3.ZERO
	for i in 12:
		p = nav_point_near(Vector3(randf_range(Supermercato.HALL_X.x + 3, Supermercato.HALL_X.y - 3), 1.0, randf_range(Supermercato.HALL_Z.x + 3, Supermercato.HALL_Z.y - 3)))
		if not hidden or (p.distance_to(player.global_position) > 15.0 and not can_see_point(p + Vector3(0, 1.5, 0))):
			break
	var c := CivileSogno.new()
	c.sogno = self
	world.add_child(c)
	c.global_position = p + Vector3(0, 0.1, 0)
	_civils.append(c)


## Rumore forte (sparo, colpo, esplosione): i civili vicini scappano.
func noise(at: Vector3, radius: float) -> void:
	for c in _civils:
		if is_instance_valid(c) and not c.dead and c.global_position.distance_to(at) < radius:
			c.scare(at)


func _spawn_pickups(first: bool) -> void:
	if first:
		# le armi sono nel capannone, non troppo vicine
		_pickup("fucile", nav_point_near(START + Vector3(randf_range(-18, 18), 0, randf_range(12, 30))))
		_pickup("mitra", nav_point_near(START + Vector3(randf_range(-18, 18), 0, randf_range(-45, -25))))
	for i in 3:
		_pickup("munizioni", nav_point_near(player.global_position + Vector3(randf_range(-25, 25), 0, randf_range(-25, 25))))
	_pickup("medkit", nav_point_near(player.global_position + Vector3(randf_range(-20, 20), 0, randf_range(-20, 20))))


func _pickup(kind: String, at: Vector3) -> void:
	var a := Area3D.new()
	a.collision_layer = 0
	a.collision_mask = GiocatoreFps.L_PLAYER
	var cs := CollisionShape3D.new()
	var sp := SphereShape3D.new()
	sp.radius = 1.0
	cs.shape = sp
	cs.position.y = 0.5
	a.add_child(cs)
	var mesh := ArmiSogno.crate_mesh(kind)
	a.add_child(mesh)
	var l := OmniLight3D.new()
	l.omni_range = 3.0
	l.light_energy = 0.8
	l.light_color = Color(1.0, 0.85, 0.5) if kind != "medkit" else Color(1.0, 0.5, 0.5)
	l.position.y = 0.8
	a.add_child(l)
	world.add_child(a)
	a.global_position = at
	a.body_entered.connect(func(b):
		if b != player or a.is_queued_for_deletion():
			return
		match kind:
			"medkit":
				if player.health >= 100.0:
					return
				player.heal(45.0)
				_message("Kit medico", 1.2)
			"munizioni":
				player.give_ammo()
				_message("Munizioni", 1.2)
			_:
				player.give_weapon(kind)
				_message(ArmiSogno.DEFS[kind].name, 1.5)
		sfx_at(a.global_position, "raccolta", -2.0)
		a.queue_free())


func on_enemy_died(e: NemicoSogno) -> void:
	kills += 1
	if e.by_player and not striking and not player.strike_ready:
		player.streak += 1
		if player.streak >= GiocatoreFps.STREAK_GOAL:
			player.strike_ready = true
			_message("Bombardamento pronto: premi Q", 3.0)
			sfx_at(player.global_position + Vector3(0, 2, 0), "raccolta", 0.0, 0.7)
	if randf() < 0.16:
		_pickup("munizioni" if randf() < 0.75 else "medkit", e.global_position)


# --- utilità per nemici e civili -------------------------------------------------

## Uno scaffale è stato spostato: tra poco si ricalcolano i percorsi.
func nav_dirty() -> void:
	_nav_dirty = 1.2


func _rebake_nav() -> void:
	if _nav_baking:
		_nav_dirty = 0.5
		return
	var nm := NavigationMesh.new()
	var old: NavigationMesh = _nav.navigation_mesh
	nm.agent_radius = old.agent_radius
	nm.agent_height = old.agent_height
	nm.agent_max_climb = old.agent_max_climb
	nm.agent_max_slope = old.agent_max_slope
	nm.cell_size = old.cell_size
	nm.cell_height = old.cell_height
	nm.region_min_size = old.region_min_size
	nm.filter_baking_aabb = old.filter_baking_aabb
	nm.geometry_parsed_geometry_type = NavigationMesh.PARSED_GEOMETRY_STATIC_COLLIDERS
	nm.geometry_collision_mask = GiocatoreFps.L_WORLD
	if _nav_base == null:
		# la parte fissa (mappa e arredo) si legge una volta sola
		_nav_base = NavigationMeshSourceGeometryData3D.new()
		NavigationServer3D.parse_source_geometry_data(nm, _nav_base, world)
	var src := NavigationMeshSourceGeometryData3D.new()
	src.merge(_nav_base)
	var bm := BoxMesh.new()
	for sh in _shelves:
		if not is_instance_valid(sh):
			continue
		var b: ScaffaleSogno = sh
		bm.size = b.aabb.size
		var cs: CollisionShape3D = b._shape()
		src.add_mesh(bm, b.global_transform * cs.transform)
	_nav_baking = true
	NavigationServer3D.bake_from_source_geometry_data_async(nm, src, func():
		_nav_baking = false
		if is_instance_valid(_nav):
			_nav.navigation_mesh = nm)


func nav_point_near(p: Vector3) -> Vector3:
	return NavigationServer3D.map_get_closest_point(world.get_world_3d().navigation_map, p)


func nearest_enemy(p: Vector3, r: float) -> Node3D:
	var best: Node3D = null
	var bd := r
	for e in _enemies:
		if is_instance_valid(e) and not e.dying:
			var d: float = e.global_position.distance_to(p)
			if d < bd:
				bd = d
				best = e
	return best


func can_see(a: Node3D, b: Node3D) -> bool:
	var q := PhysicsRayQueryParameters3D.create(a.global_position + Vector3(0, 1.4, 0), b.global_position + Vector3(0, 1.4, 0), GiocatoreFps.L_WORLD)
	return world.get_world_3d().direct_space_state.intersect_ray(q).is_empty()


func can_see_point(p: Vector3) -> bool:
	var q := PhysicsRayQueryParameters3D.create(player.cam.global_position, p, GiocatoreFps.L_WORLD)
	return world.get_world_3d().direct_space_state.intersect_ray(q).is_empty()


func _stream(n: String) -> AudioStream:
	var path := SND % n
	if ResourceLoader.exists(path):
		return load(path)
	return load(Audio.SFX_DIR % n) if ResourceLoader.exists(Audio.SFX_DIR % n) else null


func sfx_at(pos: Vector3, n: String, vol: float = 0.0, pitch: float = 1.0) -> void:
	var p := AudioStreamPlayer3D.new()
	p.stream = _stream(n)
	p.bus = "Effetti"
	p.volume_db = vol
	p.pitch_scale = pitch
	p.unit_size = 10.0
	p.max_distance = 90.0
	world.add_child(p)
	p.global_position = pos
	p.finished.connect(p.queue_free)
	p.play()


## Segno del proiettile su un muro.
func impact(pos: Vector3, normal: Vector3) -> void:
	var mi := MeshInstance3D.new()
	var q := QuadMesh.new()
	q.size = Vector2(0.09, 0.09)
	mi.mesh = q
	var m := StandardMaterial3D.new()
	m.albedo_color = Color(0.05, 0.05, 0.05)
	m.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	mi.material_override = m
	world.add_child(mi)
	mi.global_position = pos + normal * 0.01
	if absf(normal.dot(Vector3.UP)) < 0.99:
		mi.look_at(pos + normal, Vector3.UP, true)
	else:
		mi.rotation.x = -PI * 0.5 * signf(normal.y)
	_decals.append(mi)
	if _decals.size() > 60:
		var old: Node = _decals.pop_front()
		if is_instance_valid(old):
			old.queue_free()
	_puff(pos, Color(0.6, 0.58, 0.52), 6)
	if randf() < 0.6:
		sfx_at(pos, "rimbalzo" if randf() < 0.25 else "impatto", -10.0, randf_range(0.85, 1.2))


func blood(pos: Vector3) -> void:
	_puff(pos, Color(0.35, 0.0, 0.02), 10)


func _puff(pos: Vector3, col: Color, n: int) -> void:
	var p := CPUParticles3D.new()
	p.one_shot = true
	p.amount = n
	p.lifetime = 0.5
	p.explosiveness = 1.0
	p.direction = Vector3.UP
	p.spread = 70.0
	p.initial_velocity_min = 1.0
	p.initial_velocity_max = 3.0
	p.gravity = Vector3(0, -9, 0)
	var bm := BoxMesh.new()
	bm.size = Vector3(0.04, 0.04, 0.04)
	p.mesh = bm
	var m := StandardMaterial3D.new()
	m.albedo_color = col
	m.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	bm.material = m
	world.add_child(p)
	p.global_position = pos
	p.emitting = true
	get_tree().create_timer(1.0).timeout.connect(p.queue_free)


## Gli alieni sparano una sfera di luce lenta (si può schivare).
func alien_shot(from: NemicoSogno, to: GiocatoreFps) -> void:
	var b := MeshInstance3D.new()
	var sm := SphereMesh.new()
	sm.radius = 0.12
	sm.height = 0.24
	b.mesh = sm
	var cop := from.kind == "poliziotto"
	var col := Color(1.0, 0.85, 0.4) if cop else Color(0.4, 1.0, 0.5)
	if cop:
		sm.radius = 0.05
		sm.height = 0.1
	var m := StandardMaterial3D.new()
	m.albedo_color = col
	m.emission_enabled = true
	m.emission = col
	m.emission_energy_multiplier = 3.0
	m.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	b.material_override = m
	var l := OmniLight3D.new()
	l.light_color = col
	l.omni_range = 3.0
	b.add_child(l)
	world.add_child(b)
	var start := from.global_position + Vector3(0, 1.3, 0)
	b.global_position = start
	var dir := (to.global_position + Vector3(0, 1.2, 0) - start).normalized()
	b.set_meta("dir", dir)
	b.set_meta("life", 3.0)
	sfx_at(start, "pistola" if cop else "raggio_alieno", -6.0 if cop else -4.0, 1.15 if cop else 1.0)
	b.set_process(true)
	var cb := func(dt: float) -> bool:
		if not is_instance_valid(b):
			return true
		if paused:
			return false
		var step: Vector3 = b.get_meta("dir") * (24.0 if cop else 13.0) * dt
		var q := PhysicsRayQueryParameters3D.create(b.global_position, b.global_position + step, GiocatoreFps.L_WORLD | GiocatoreFps.L_PLAYER)
		var r := world.get_world_3d().direct_space_state.intersect_ray(q)
		b.set_meta("life", float(b.get_meta("life")) - dt)
		if not r.is_empty() or float(b.get_meta("life")) <= 0.0:
			if not r.is_empty() and r.collider == player:
				player.take_damage(9.0, b.global_position)
			b.queue_free()
			return true
		b.global_position += step
		return false
	_projectiles.append(cb)


var _projectiles: Array = []


func _physics_process(delta: float) -> void:
	if paused:
		return
	_projectiles = _projectiles.filter(func(cb): return not cb.call(delta))


# --- serie di uccisioni: bombardamento, tetto a portellone, Canadair --------------

## Attesa che si ferma con la pausa.
func _wait(secs: float) -> void:
	var t := 0.0
	while t < secs:
		await get_tree().process_frame
		if not paused:
			t += get_process_delta_time()
		if not is_instance_valid(self) or over:
			return


## Il giocatore chiama il bombardamento (tasto Q, quando la serie è pronta).
func call_strike() -> void:
	if striking or not player.strike_ready or over:
		return
	player.strike_ready = false
	player.streak = 0
	_strike()


func _strike() -> void:
	striking = true
	_message("Bombardamento in arrivo!", 3.0)
	var front := Supermercato.HALL_Z.y + 18.0
	var back := Supermercato.HALL_Z.x - 22.0
	# i bombardieri passano alti, dal davanti al retro
	for i in 3:
		var b := _plane(Color("#3a3e44"), 1.6)
		b.position = Vector3(-60.0 + i * 9.0, 70.0 + i * 3.0, front + 60.0 + i * 12.0)
		var tw := create_tween()
		tw.tween_property(b, "position:z", back - 120.0, 11.0)
		tw.tween_callback(b.queue_free)
	sfx_at(Vector3(-52, 60, front), "aereo", 4.0)
	await _wait(3.0)
	# le bombe: una linea che avanza dal davanti al retro, colpendo da fuori
	var z := front
	while z > back and not over:
		for k in 2:
			_explode(Vector3(randf_range(Supermercato.HALL_X.x - 4, Supermercato.HALL_X.y + 4), 14.0, z + randf_range(-3, 3)))
		z -= 7.0
		await _wait(0.32)
	await _wait(1.0)
	# il tetto si apre a portellone: il Canadair parte solo a tetto spalancato
	sfx_at(Vector3(-52, 13, -40), "portellone", 6.0)
	await _move_roof(true)
	_message("Canadair!", 2.0)
	await _canadair(Supermercato.HALL_Z.y + 30.0, back - 40.0)
	# il tetto si richiude quando il fuoco si è spento
	await _wait(8.5)
	sfx_at(Vector3(-52, 13, -40), "portellone", 6.0, 0.9)
	await _move_roof(false)
	striking = false


func _move_roof(open: bool) -> void:
	if _roof.is_empty():
		return
	var tw := create_tween().set_parallel()
	for r in _roof:
		tw.tween_property(r[0], "rotation:z", float(r[1]) if open else 0.0, 3.6).set_trans(Tween.TRANS_SINE).set_ease(Tween.EASE_IN_OUT)
	await tw.finished
	# a tetto aperto entra la luce della notte
	_env.ambient_light_energy = 1.35 if open else 1.0


## Un aereo a blocchi: fusoliera, ali, coda (verso -Z).
func _plane(col: Color, s: float) -> Node3D:
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	var id := Transform3D()
	_lbox(st, id, Vector3(-0.6, -0.6, -4.0) * s, Vector3(0.6, 0.6, 4.0) * s, col)
	_lbox(st, id, Vector3(-6.0, 0.4, -1.0) * s, Vector3(6.0, 0.6, 0.6) * s, col.darkened(0.1))
	_lbox(st, id, Vector3(-2.2, 0.0, 3.2) * s, Vector3(2.2, 0.15, 4.2) * s, col.darkened(0.1))
	_lbox(st, id, Vector3(-0.1, 0.0, 3.2) * s, Vector3(0.1, 1.8, 4.2) * s, col.darkened(0.15))
	var mi := MeshInstance3D.new()
	mi.mesh = st.commit()
	var m := StandardMaterial3D.new()
	m.vertex_color_use_as_albedo = true
	m.cull_mode = BaseMaterial3D.CULL_DISABLED
	mi.material_override = m
	var n := Node3D.new()
	n.add_child(mi)
	world.add_child(n)
	return n


func _explode(at: Vector3) -> void:
	sfx_at(at, "esplosione", 6.0, randf_range(0.85, 1.1))
	var fb := MeshInstance3D.new()
	var sm := SphereMesh.new()
	sm.radius = 1.0
	sm.height = 2.0
	sm.radial_segments = 8
	sm.rings = 4
	fb.mesh = sm
	var m := StandardMaterial3D.new()
	m.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	m.albedo_color = Color(1.0, 0.6, 0.15, 1.0)
	m.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	fb.material_override = m
	world.add_child(fb)
	fb.global_position = at
	var l := OmniLight3D.new()
	l.light_color = Color(1.0, 0.6, 0.25)
	l.omni_range = 30.0
	l.light_energy = 6.0
	fb.add_child(l)
	var tw := create_tween().set_parallel()
	tw.tween_property(fb, "scale", Vector3.ONE * 7.0, 0.6)
	tw.tween_property(m, "albedo_color:a", 0.0, 0.9)
	tw.tween_property(l, "light_energy", 0.0, 0.9)
	tw.chain().tween_callback(fb.queue_free)
	# polvere che cade dal soffitto, dentro
	_puff(Vector3(at.x, 11.0, at.z), Color(0.55, 0.52, 0.48), 24)
	var d := Vector2(at.x - player.global_position.x, at.z - player.global_position.z).length()
	player.shake(clampf(1.2 - d / 50.0, 0.1, 1.0))
	for l2 in _lights:
		if randf() < 0.3:
			l2.light_energy = 0.0
	# chi sta sotto non si salva (il giocatore sì)
	for e in _enemies:
		if is_instance_valid(e) and not e.dying and Vector2(e.global_position.x - at.x, e.global_position.z - at.z).length() < 9.0:
			e.on_shot(9999.0, e.global_position + Vector3(0, 1, 0), Vector3.DOWN, false)
	for c in _civils:
		if is_instance_valid(c) and not c.dead and Vector2(c.global_position.x - at.x, c.global_position.z - at.z).length() < 6.0:
			c.on_shot(999.0, c.global_position + Vector3(0, 1, 0), Vector3.DOWN, false)
	noise(Vector3(at.x, 1.0, at.z), 25.0)


## Il Canadair giallo passa basso sopra il tetto aperto e scarica fiamme a terra.
func _canadair(from_z: float, to_z: float) -> void:
	var p := _plane(Color("#f2c21b"), 1.9)
	var stripe := MeshInstance3D.new()
	var bm := BoxMesh.new()
	bm.size = Vector3(2.4, 0.4, 15.4)
	stripe.mesh = bm
	var sm := StandardMaterial3D.new()
	sm.albedo_color = Color("#c8282a")
	stripe.material_override = sm
	stripe.position.y = -0.4
	p.add_child(stripe)
	var stream := CPUParticles3D.new()
	stream.amount = 90
	stream.lifetime = 1.1
	stream.direction = Vector3.DOWN
	stream.spread = 18.0
	stream.initial_velocity_min = 14.0
	stream.initial_velocity_max = 20.0
	stream.gravity = Vector3(0, -12, 0)
	stream.scale_amount_min = 0.6
	stream.scale_amount_max = 1.4
	var qm := QuadMesh.new()
	qm.size = Vector2(1.2, 1.2)
	var fm := StandardMaterial3D.new()
	fm.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	fm.billboard_mode = BaseMaterial3D.BILLBOARD_PARTICLES
	fm.albedo_color = Color(1.0, 0.55, 0.12)
	fm.vertex_color_use_as_albedo = true
	qm.material = fm
	stream.mesh = qm
	stream.color = Color(1.0, 0.7, 0.2)
	stream.emitting = false
	stream.position.y = -1.0
	p.add_child(stream)
	p.position = Vector3(-52.0, 24.0, from_z)
	sfx_at(p.position, "canadair", 8.0)
	var speed := 20.0
	var drop_t := 0.0
	while p.position.z > to_z and not over:
		await get_tree().process_frame
		if paused:
			continue
		var dt := get_process_delta_time()
		p.position.z -= speed * dt
		var inside := p.position.z < Supermercato.HALL_Z.y + 2.0 and p.position.z > Supermercato.HALL_Z.x - 2.0
		stream.emitting = inside
		if inside:
			drop_t -= dt
			if drop_t <= 0.0:
				drop_t = 0.18
				for k in 2:
					_fire_patch(nav_point_near(Vector3(randf_range(Supermercato.HALL_X.x + 2, Supermercato.HALL_X.y - 2), 1.0, p.position.z + randf_range(-2, 2))))
	p.queue_free()


## Fuoco a terra: brucia mostri e civili per qualche secondo (il giocatore no).
func _fire_patch(at: Vector3) -> void:
	var n := Node3D.new()
	world.add_child(n)
	n.global_position = at
	var f := CPUParticles3D.new()
	f.amount = 16
	f.lifetime = 0.8
	f.direction = Vector3.UP
	f.spread = 20.0
	f.initial_velocity_min = 1.5
	f.initial_velocity_max = 3.5
	f.gravity = Vector3(0, 1.5, 0)
	f.emission_shape = CPUParticles3D.EMISSION_SHAPE_SPHERE
	f.emission_sphere_radius = 1.2
	var qm := QuadMesh.new()
	qm.size = Vector2(0.8, 0.8)
	var fm := StandardMaterial3D.new()
	fm.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	fm.billboard_mode = BaseMaterial3D.BILLBOARD_PARTICLES
	fm.vertex_color_use_as_albedo = true
	qm.material = fm
	f.mesh = qm
	var g := Gradient.new()
	g.set_color(0, Color(1.0, 0.85, 0.3))
	g.set_color(1, Color(0.8, 0.15, 0.05, 0.0))
	f.color_ramp = g
	n.add_child(f)
	if randf() < 0.35:
		var l := OmniLight3D.new()
		l.light_color = Color(1.0, 0.5, 0.15)
		l.omni_range = 6.0
		l.light_energy = 2.0
		l.position.y = 1.0
		n.add_child(l)
	if randf() < 0.2:
		var a := AudioStreamPlayer3D.new()
		var stw: AudioStream = _stream("fiamme")
		if stw is AudioStreamWAV:
			stw = stw.duplicate()
			(stw as AudioStreamWAV).loop_mode = AudioStreamWAV.LOOP_FORWARD
			(stw as AudioStreamWAV).loop_end = int((stw as AudioStreamWAV).get_length() * (stw as AudioStreamWAV).mix_rate)
		a.stream = stw
		a.bus = "Effetti"
		a.volume_db = -4.0
		a.unit_size = 6.0
		n.add_child(a)
		a.play()
	var life := 8.0
	var tick := 0.0
	while life > 0.0 and is_instance_valid(n) and not over:
		await get_tree().process_frame
		if paused:
			continue
		var dt := get_process_delta_time()
		life -= dt
		tick -= dt
		if tick <= 0.0:
			tick = 0.25
			for e in _enemies:
				if is_instance_valid(e) and not e.dying and e.global_position.distance_to(at) < 2.8:
					e.on_shot(70.0, e.global_position + Vector3(0, 1, 0), Vector3.UP, false)
			for c in _civils:
				if is_instance_valid(c) and not c.dead and c.global_position.distance_to(at) < 2.4:
					c.on_shot(999.0, c.global_position + Vector3(0, 1, 0), Vector3.UP, false)
		if life < 1.0:
			f.emitting = false
	if is_instance_valid(n):
		n.queue_free()


# --- fine del sogno -------------------------------------------------------------

func _end(survived: bool) -> void:
	if over:
		return
	over = true
	player.frozen = true
	for e in _enemies:
		if is_instance_valid(e):
			e.set_physics_process(false)
	_message("Sorge l'alba." if survived else "", 3.0)
	_black.color = Color(1, 1, 1, 0) if survived else Color(0, 0, 0, 0)
	var tw := create_tween()
	tw.tween_interval(1.2 if survived else 1.8)
	tw.tween_property(_black, "color:a", 1.0, 1.4)
	tw.tween_callback(func():
		var a := AudioStreamPlayer.new()
		a.stream = _stream("risveglio")
		a.bus = "Effetti"
		a.volume_db = -4.0
		add_child(a)
		a.play())
	tw.tween_interval(0.6)
	tw.tween_callback(func():
		Input.mouse_mode = Input.MOUSE_MODE_VISIBLE
		finished.emit(survived))


## Interrotto da fuori (nuova partita, caricamento): sparisce senza conseguenze.
func abort() -> void:
	over = true
	Input.mouse_mode = Input.MOUSE_MODE_VISIBLE
	queue_free()
