class_name Jumpscare
extends CanvasLayer
## Spavento improvviso a tutto schermo: un istante di nero, poi il volto del
## fantasma a un palmo dallo schermo che urla, trema e sfarfalla, con un lampo
## rosso. Tutto in tempo reale (non dipende dalla velocità del gioco).
## Se il giocatore ha disattivato i jumpscare resta solo un colpo di scena sonoro.

signal finished

const BLACK_BEFORE := 0.09
const FACE_TIME := 0.95
const FADE := 0.3

var camera: CameraRig            # per far tremare l'inquadratura dopo lo spavento
var _black: ColorRect
var _red: ColorRect
var _box: SubViewportContainer
var _vp: SubViewport
var _face: Node3D
var _jaw: Node3D
var _pupils: Array[Node3D] = []
var _head: Node3D
var _t := -1.0


func _ready() -> void:
	layer = 23
	process_mode = Node.PROCESS_MODE_ALWAYS
	_black = ColorRect.new()
	_black.color = Color.BLACK
	_black.set_anchors_preset(Control.PRESET_FULL_RECT)
	_black.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(_black)
	_box = SubViewportContainer.new()
	_box.stretch = true
	_box.set_anchors_preset(Control.PRESET_FULL_RECT)
	_box.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(_box)
	_vp = SubViewport.new()
	_vp.own_world_3d = true
	_box.add_child(_vp)
	_red = ColorRect.new()
	_red.color = Color(0.7, 0.0, 0.0, 0.0)
	_red.set_anchors_preset(Control.PRESET_FULL_RECT)
	_red.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(_red)
	_build_scene()
	visible = false


func _build_scene() -> void:
	var env := Environment.new()
	env.background_mode = Environment.BG_COLOR
	env.background_color = Color(0, 0, 0)
	env.ambient_light_source = Environment.AMBIENT_SOURCE_COLOR
	env.ambient_light_color = Color(0.25, 0.3, 0.4)
	env.ambient_light_energy = 0.25
	env.fog_enabled = true
	env.fog_light_color = Color(0, 0, 0)
	env.fog_density = 0.35
	var we := WorldEnvironment.new()
	we.environment = env
	_vp.add_child(we)
	var cam := Camera3D.new()
	cam.fov = 38.0
	cam.position = Vector3(0, 0.03, 0.78)
	_vp.add_child(cam)
	# luce dal basso, fredda, e un controluce rosso
	var under := SpotLight3D.new()
	under.light_color = Color(0.8, 0.88, 1.0)
	under.light_energy = 4.5
	under.spot_range = 3.0
	under.spot_angle = 40.0
	_vp.add_child(under)
	under.look_at_from_position(Vector3(0.05, -0.45, 0.45), Vector3(0, 0.05, 0))
	var rim := OmniLight3D.new()
	rim.light_color = Color(1.0, 0.15, 0.1)
	rim.light_energy = 2.5
	rim.omni_range = 1.2
	rim.position = Vector3(-0.3, 0.25, -0.25)
	_vp.add_child(rim)
	_vp.add_child(CameraRig.make_post())
	_face = Node3D.new()
	_vp.add_child(_face)
	_build_face()


func _build_face() -> void:
	var skin := StandardMaterial3D.new()
	skin.albedo_color = Color(0.6, 0.64, 0.66)
	skin.roughness = 1.0
	skin.metallic_specular = 0.0
	var dark := StandardMaterial3D.new()
	dark.albedo_color = Color(0.0, 0.0, 0.0)
	dark.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	var socket := StandardMaterial3D.new()
	socket.albedo_color = Color(0.12, 0.1, 0.13)
	socket.roughness = 1.0
	var vein := StandardMaterial3D.new()
	vein.albedo_color = Color(0.22, 0.24, 0.34)
	var white := StandardMaterial3D.new()
	white.albedo_color = Color(1, 1, 1)
	white.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	white.emission_enabled = true
	white.emission = Color(1, 1, 1)
	var hair := StandardMaterial3D.new()
	hair.albedo_color = Color(0.0, 0.0, 0.0)
	hair.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	hair.cull_mode = BaseMaterial3D.CULL_DISABLED
	_head = Node3D.new()
	_head.rotation = Vector3(0.12, 0, 0.18)
	_face.add_child(_head)
	# cranio allungato e scavato
	var hp := [Vector2(0.0, -0.2), Vector2(0.07, -0.19), Vector2(0.12, -0.12), Vector2(0.15, -0.02),
		Vector2(0.155, 0.08), Vector2(0.15, 0.17), Vector2(0.12, 0.24), Vector2(0.06, 0.28), Vector2(0.0, 0.29)]
	_add(MeshUtil.lathe(hp, 18, 1.0, 0.95), Vector3.ZERO, skin)
	# orbite enormi, nere, con un puntino bianco al centro
	for side in [-1.0, 1.0]:
		var sock := _add(_sphere(0.042), Vector3(side * 0.055, 0.065, 0.122), socket)
		sock.scale = Vector3(1.0, 1.15, 0.45)
		var eye := _add(_sphere(0.036), Vector3(side * 0.055, 0.06, 0.128), dark)
		eye.scale = Vector3(1.0, 1.25, 0.5)
		var pupil := _add(_sphere(0.0045), Vector3(side * 0.053, 0.057, 0.146), white)
		_pupils.append(pupil)
		# venature che scendono dagli occhi
		for k in 3:
			var v := _add(_cube(Vector3(0.003, randf_range(0.05, 0.1), 0.003)), Vector3(side * (0.04 + k * 0.013), -0.0 - k * 0.01, 0.134 - k * 0.008), vein)
			v.rotation.z = side * randf_range(-0.25, 0.25)
	# naso appena accennato
	_add(_cube(Vector3(0.018, 0.05, 0.02)), Vector3(0, 0.0, 0.145), skin)
	# bocca: una voragine che si spalanca
	_jaw = Node3D.new()
	_jaw.position = Vector3(0, -0.06, 0.13)
	_head.add_child(_jaw)
	var mouth := _add(_sphere(0.045), Vector3.ZERO, dark, _jaw)
	mouth.scale = Vector3(0.9, 1.0, 0.35)
	# denti piccoli e storti sul bordo superiore
	for i in 7:
		var tooth := _add(_cube(Vector3(0.007, 0.014, 0.004)), Vector3(-0.027 + i * 0.009, 0.034, 0.012), skin, _jaw)
		tooth.rotation.z = randf_range(-0.3, 0.3)
	# capelli neri ai lati e sulla fronte, a ciocche
	var cap := [Vector2(0.158, 0.1), Vector2(0.16, 0.2), Vector2(0.12, 0.28), Vector2(0.0, 0.31)]
	_add(MeshUtil.lathe(cap, 16, 1.02, 1.0), Vector3(0, 0, -0.005), hair)
	for i in 9:
		var side := -1.0 if i % 2 == 0 else 1.0
		var x := side * randf_range(0.1, 0.17)
		var lock := _add(_cube(Vector3(0.035, randf_range(0.35, 0.6), 0.01)), Vector3(x, -0.1, randf_range(0.02, 0.11)), hair)
		lock.rotation = Vector3(randf_range(-0.1, 0.1), side * 0.4, side * randf_range(0.0, 0.12))
	for i in 2:
		var fl := _add(_cube(Vector3(0.022, 0.16, 0.008)), Vector3((-1.0 if i == 0 else 1.0) * randf_range(0.06, 0.1), 0.2, 0.135), hair)
		fl.rotation.z = randf_range(-0.3, 0.3)


func _add(mesh: Mesh, pos: Vector3, m: Material, parent: Node3D = null) -> MeshInstance3D:
	var mi := MeshInstance3D.new()
	mi.mesh = mesh
	mi.material_override = m
	mi.position = pos
	(parent if parent else _head).add_child(mi)
	return mi


func _sphere(r: float) -> SphereMesh:
	var s := SphereMesh.new()
	s.radius = r
	s.height = r * 2.0
	s.radial_segments = 14
	s.rings = 8
	return s


func _cube(size: Vector3) -> BoxMesh:
	var b := BoxMesh.new()
	b.size = size
	return b


func is_playing() -> bool:
	return _t >= 0.0


func play() -> void:
	if is_playing():
		return
	if not Game.jumpscares:
		Audio.sfx("sting_1", -2.0, 0.8)
		if camera:
			camera.shake(0.25, 0.5)
		finished.emit()
		return
	_t = 0.0
	visible = true
	_box.visible = false
	_black.color.a = 1.0
	_red.color.a = 0.0
	_box.modulate.a = 1.0
	Audio.sfx("jumpscare", 4.0, randf_range(0.95, 1.05))


func _process(delta: float) -> void:
	if _t < 0.0:
		return
	_t += delta
	var vs := get_viewport().get_visible_rect().size
	if _t < BLACK_BEFORE:
		return
	var ft := _t - BLACK_BEFORE
	if ft < FACE_TIME:
		# sfarfallio nei primi istanti, poi fisso
		_box.visible = not (ft < 0.22 and int(ft * 40.0) % 3 == 1)
		var k := ft / FACE_TIME
		var sc := 1.0 + 0.35 * sqrt(k)
		var j := 26.0 * (1.0 - k * 0.5)
		_box.scale = Vector2(sc, sc)
		_box.position = -vs * (sc - 1.0) * 0.5 + Vector2(randf_range(-j, j), randf_range(-j, j))
		_jaw.scale = Vector3(1.0 + k * 0.4, 0.6 + minf(1.0, ft * 6.0) * 1.3, 1.0)
		_head.rotation.z = 0.18 + randf_range(-0.05, 0.05)
		_head.rotation.y = randf_range(-0.04, 0.04)
		for p in _pupils:
			p.position.x += randf_range(-0.002, 0.002)
		_red.color.a = 0.28 + 0.2 * sin(ft * 55.0)
	elif ft < FACE_TIME + FADE:
		var f := 1.0 - (ft - FACE_TIME) / FADE
		_box.modulate.a = f
		_black.color.a = f
		_red.color.a = 0.2 * f
	else:
		_t = -1.0
		visible = false
		_box.scale = Vector2.ONE
		_box.position = Vector2.ZERO
		for i in _pupils.size():
			_pupils[i].position.x = (-1.0 if i == 0 else 1.0) * 0.053
		if camera:
			camera.shake(0.3, 0.6)
		finished.emit()
