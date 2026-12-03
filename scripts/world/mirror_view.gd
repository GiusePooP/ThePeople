class_name MirrorView
extends Node3D
## Lo specchio riflette davvero: una seconda telecamera, specchiata rispetto al
## vetro a partire dalla telecamera di gioco, riprende la stanza. Il vetro mostra
## l'immagine nel punto dello schermo in cui si trova, quindi il riflesso cambia
## mentre giri la visuale.
## I Sim veri stanno su un livello che lo specchio non vede: lì ci sono i loro
## "riflessi" (copie che imitano la posa). I muri tagliati non si vedono nello
## specchio: al loro posto ci sono copie intere, visibili solo allo specchio.
## Con la mente a pezzi, a volte il riflesso smette di imitare: resta fermo e gira
## solo la testa, per seguire il Sim con lo sguardo.

const SIM_LAYER := 1 << 10
const REFLECTION_LAYER := 1 << 11      # visto solo dagli specchi
const CUT_LAYER := 1 << 12             # muri tagliati: visti solo dalla telecamera di gioco
const GLASS_LAYER := 1 << 13
const RANGE := 14.0

var furniture: Furniture
var _vp: SubViewport
var _cam: Camera3D
var _glass: MeshInstance3D
var _glass_size := Vector2.ONE
var _doubles: Dictionary = {}        # Sim -> {"body": SimBody, "frozen": int, "prop": String, "said": bool}


static var _slots: Array = [null, null, null, null]
var _slot := -1


func _claim_slot() -> void:
	for i in _slots.size():
		if _slots[i] == null or not is_instance_valid(_slots[i]):
			_slots[i] = self
			_slot = i
			return


func _set_clip(pos: Vector3, n: Vector3, p0: Vector3, on: bool) -> void:
	if _slot < 0:
		return
	RenderingServer.global_shader_parameter_set("mirror_cam%d" % _slot, Vector4(pos.x, pos.y, pos.z, 1.0 if on else 0.0))
	RenderingServer.global_shader_parameter_set("mirror_plane%d" % _slot, Vector4(n.x, n.y, n.z, n.dot(p0)))


func setup(f: Furniture, glass: MeshInstance3D, size: Vector2) -> void:
	furniture = f
	_claim_slot()
	_glass = glass
	_glass_size = size
	_vp = SubViewport.new()
	_vp.render_target_update_mode = SubViewport.UPDATE_DISABLED
	_vp.msaa_3d = Viewport.MSAA_DISABLED
	add_child(_vp)
	_cam = Camera3D.new()
	_cam.cull_mask = 0xFFFFF & ~SIM_LAYER & ~CUT_LAYER & ~GLASS_LAYER
	_cam.far = 60.0
	_vp.add_child(_cam)
	var q := QuadMesh.new()
	q.size = size
	glass.mesh = q
	glass.position.z += 0.012
	var m := ShaderMaterial.new()
	m.shader = preload("res://shaders/specchio.gdshader")
	m.set_shader_parameter("reflection", _vp.get_texture())
	glass.material_override = m
	glass.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	glass.layers = GLASS_LAYER   # gli specchi non riflettono il proprio vetro


func _ready() -> void:
	var main_cam := get_viewport().get_camera_3d()
	if main_cam:
		main_cam.cull_mask &= ~REFLECTION_LAYER


func _exit_tree() -> void:
	_set_clip(Vector3.ZERO, Vector3.UP, Vector3.ZERO, false)
	if _slot >= 0 and _slots[_slot] == self:
		_slots[_slot] = null
	for s in _doubles.keys():
		_drop(s)


func _process(_delta: float) -> void:
	if furniture == null or not is_instance_valid(furniture) or furniture.ghost:
		return
	var main_cam := get_viewport().get_camera_3d()
	if main_cam == null:
		return
	# risoluzione: metà di quella dello schermo (stile PS1, e costa meno)
	var want := Vector2i(get_viewport().get_visible_rect().size * 0.5)
	if _vp.size != want:
		_vp.size = want
	var gt := _glass.global_transform
	var p0 := gt.origin
	var n := gt.basis.z.normalized()
	var cam_t := main_cam.global_transform
	# fuori dall'inquadratura o visto da dietro: niente da riflettere
	if n.dot(cam_t.origin - p0) <= 0.0 or not main_cam.is_position_in_frustum(p0):
		_vp.render_target_update_mode = SubViewport.UPDATE_DISABLED
		return
	# telecamera specchiata rispetto al piano del vetro
	var refl := Basis(Vector3(1, 0, 0) - 2.0 * n.x * n, Vector3(0, 1, 0) - 2.0 * n.y * n, Vector3(0, 0, 1) - 2.0 * n.z * n)
	var pos := cam_t.origin - 2.0 * n.dot(cam_t.origin - p0) * n
	var b := refl * cam_t.basis
	b.x = -b.x     # torna destrorsa: l'immagine si rigira nel vetro
	_cam.global_transform = Transform3D(b, pos)
	_cam.fov = main_cam.fov
	# piano vicino appena prima del vetro: quello che sta dietro lo specchio non si vede
	var nearest := INF
	for cx in [-0.5, 0.5]:
		for cy in [-0.5, 0.5]:
			var corner: Vector3 = gt * Vector3(cx * _glass_size.x, cy * _glass_size.y, 0)
			nearest = minf(nearest, -(_cam.global_transform.affine_inverse() * corner).z)
	_cam.near = maxf(0.05, nearest * 0.97)
	# tutto ciò che sta dietro il vetro (muri, porte) sparisce per questa telecamera
	_set_clip(pos, n, p0 - n * 0.001, true)
	_update_doubles(p0, n)
	_vp.render_target_update_mode = SubViewport.UPDATE_ONCE


func _update_doubles(p0: Vector3, n: Vector3) -> void:
	var near: Array = []
	for s in Game.sims:
		if not is_instance_valid(s) or not s.visible or s.dead or s.is_fake:
			continue   # il sosia non ha riflesso
		var to: Vector3 = s.global_position - p0
		if to.length() < RANGE and to.dot(n) > 0.05:
			near.append(s)
	for s in _doubles.keys():
		if not near.has(s) or not is_instance_valid(s):
			_drop(s)
	for s in near:
		if not _doubles.has(s):
			_make(s)
		_follow(s, _doubles[s])


func _make(s: Sim) -> void:
	var b := SimBody.new()
	get_tree().current_scene.add_child(b)
	b.build(s.body.look)
	b.set_layers(REFLECTION_LAYER)
	_doubles[s] = {"body": b, "frozen": 0, "prop": "", "said": false, "look": s.body.look}


func _drop(s) -> void:
	var d: Dictionary = _doubles.get(s, {})
	if d.has("body") and is_instance_valid(d.body):
		d.body.queue_free()
	_doubles.erase(s)


static func _collect(n: Node, out: Array, skip: Node) -> void:
	for c in n.get_children():
		if c == skip or not (c is Node3D) or c is Label3D:
			continue
		out.append(c)
		_collect(c, out, skip)


func _follow(s: Sim, d: Dictionary) -> void:
	var b: SimBody = d.body
	if d.look != s.body.look:
		# vestiti cambiati (doccia, mutande...): ricostruisce il riflesso
		d.look = s.body.look
		b.build(s.body.look)
		b.set_layers(REFLECTION_LAYER)
		d.prop = ""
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
			var to: Vector3 = s.global_position - b.global_position
			var yaw := atan2(to.x, to.z) - b.global_rotation.y
			var head: Node3D = b._head
			if head:
				head.rotation.y = lerp_angle(head.rotation.y, clampf(wrapf(yaw, -PI, PI), -1.4, 1.4), 0.08)
			return
		d.frozen = -1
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
