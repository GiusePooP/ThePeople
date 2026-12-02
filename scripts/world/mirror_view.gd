class_name MirrorView
extends Node3D
## Lo specchio riflette davvero: una piccola telecamera dietro il vetro guarda
## la stanza, e i Sim compaiono come "riflessi" (copie che imitano la posa).
## I Sim veri stanno su un livello che lo specchio non vede; i riflessi su un
## livello che la telecamera di gioco non vede.
## Con la mente a pezzi, a volte il riflesso smette di imitare: resta fermo e
## gira solo la testa, per seguire il Sim con lo sguardo.

const SIM_LAYER := 1 << 10
const REFLECTION_LAYER := 1 << 11
const RANGE := 4.5

var furniture: Furniture
var _vp: SubViewport
var _cam: Camera3D
var _mat: StandardMaterial3D
var _doubles: Dictionary = {}        # Sim -> {"body": SimBody, "frozen": float (ms fino a), "parts": Array}
var _frame := 0


func setup(f: Furniture, glass: MeshInstance3D, size: Vector2) -> void:
	furniture = f
	_vp = SubViewport.new()
	_vp.size = Vector2i(64, int(64.0 * size.y / size.x))
	_vp.render_target_update_mode = SubViewport.UPDATE_DISABLED
	_vp.msaa_3d = Viewport.MSAA_DISABLED
	add_child(_vp)
	_cam = Camera3D.new()
	_cam.cull_mask = 0xFFFFF & ~SIM_LAYER
	_cam.fov = 62.0
	_cam.near = 0.05
	_cam.far = 30.0
	_vp.add_child(_cam)
	var q := QuadMesh.new()
	q.size = size
	glass.mesh = q
	glass.position.z += 0.012
	_mat = StandardMaterial3D.new()
	_mat.albedo_texture = _vp.get_texture()
	_mat.texture_filter = BaseMaterial3D.TEXTURE_FILTER_NEAREST
	_mat.uv1_scale = Vector3(-1, 1, 1)       # immagine specchiata
	_mat.uv1_offset = Vector3(1, 0, 0)
	_mat.albedo_color = Color("#d8e6f2")
	_mat.roughness = 0.1
	_mat.emission_enabled = true
	_mat.emission_texture = _vp.get_texture()
	_mat.emission_energy_multiplier = 0.25
	glass.material_override = _mat
	glass.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	glass.layers = 1    # lo specchio stesso non si vede nel proprio riflesso? sì: la telecamera è davanti al vetro


func _ready() -> void:
	var main_cam := get_viewport().get_camera_3d()
	if main_cam:
		main_cam.cull_mask &= ~REFLECTION_LAYER


func _exit_tree() -> void:
	for s in _doubles.keys():
		_drop(s)


func _process(_delta: float) -> void:
	if furniture == null or not is_instance_valid(furniture) or furniture.ghost:
		return
	var glass_pos := furniture.world_point(Vector3(0, 0.95, -0.28))
	var fwd := furniture.global_transform.basis.z.normalized()
	_cam.global_position = glass_pos + fwd * 0.05
	_cam.look_at(glass_pos + fwd * 3.0 + Vector3(0, -0.75, 0), Vector3.UP)
	# chi è davanti allo specchio?
	var near: Array = []
	for s in Game.sims:
		if not is_instance_valid(s) or not s.visible or s.dead or s.is_fake:
			continue   # il sosia non ha riflesso
		var to: Vector3 = s.global_position - glass_pos
		to.y = 0.0
		if to.length() < RANGE and to.dot(fwd) > 0.1:
			near.append(s)
	for s in _doubles.keys():
		if not near.has(s) or not is_instance_valid(s):
			_drop(s)
	if near.is_empty():
		_vp.render_target_update_mode = SubViewport.UPDATE_DISABLED
		return
	for s in near:
		if not _doubles.has(s):
			_make(s)
		_follow(s, _doubles[s])
	_frame += 1
	if _frame % 2 == 0:
		_vp.render_target_update_mode = SubViewport.UPDATE_ONCE


func _make(s: Sim) -> void:
	var b := SimBody.new()
	get_tree().current_scene.add_child(b)
	b.build(s.look)
	b.set_layers(REFLECTION_LAYER)
	_doubles[s] = {"body": b, "frozen": 0, "prop": "", "said": false}


func _drop(s) -> void:
	var d: Dictionary = _doubles.get(s, {})
	if d.has("body") and is_instance_valid(d.body):
		d.body.queue_free()
	_doubles.erase(s)


static func _collect(n: Node, out: Array, skip: Node) -> void:
	for c in n.get_children():
		if c == skip or not (c is Node3D):
			continue
		out.append(c)
		_collect(c, out, skip)


func _follow(s: Sim, d: Dictionary) -> void:
	var b: SimBody = d.body
	var now := Time.get_ticks_msec()
	# mente a pezzi: il riflesso si ferma e guarda
	if int(d.frozen) == 0 and s.sanity < 35.0 and randf() < 0.002 * (1.0 + (35.0 - s.sanity) / 10.0):
		d.frozen = now + randi_range(6000, 14000)
		if not d.said:
			d.said = true
			Game.notify("Il riflesso di %s non si muove più insieme a lui." % s.sim_name)
			s.lose_sanity(4.0, "")
	if int(d.frozen) > 0:
		if now < int(d.frozen):
			# fermo dov'era: solo la testa ruota verso il Sim
			var to: Vector3 = s.global_position - b.global_position
			var yaw := atan2(to.x, to.z) - b.global_rotation.y
			var head: Node3D = b._head
			if head:
				head.rotation.y = lerp_angle(head.rotation.y, clampf(wrapf(yaw, -PI, PI), -1.4, 1.4), 0.08)
			return
		d.frozen = -1     # torna a imitare (una volta sola per visita allo specchio)
	b.global_transform = s.body.global_transform
	if d.prop != s.body.prop_name:
		d.prop = s.body.prop_name
		b.set_prop(s.body.prop_name)
	var src: Array = []
	var dst: Array = []
	_collect(s.body, src, s.body.prop_node())
	_collect(b, dst, b.prop_node())
	for i in mini(src.size(), dst.size()):
		dst[i].transform = src[i].transform
