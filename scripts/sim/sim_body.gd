class_name SimBody
extends Node3D
## Corpo articolato del Sim costruito con primitive, con animazioni procedurali
## (camminata, seduto, sdraiato, ballo, doccia...). Il davanti del corpo è +Z.

var pose: String = "stand"
var seat_h: float = 0.45
var lie_h: float = 0.0

var _t: float = 0.0
var _hips: Node3D
var _head: Node3D
var _thighs: Array[Node3D] = []
var _shins: Array[Node3D] = []
var _arms: Array[Node3D] = []
var _mats: Dictionary = {}


func build(look: Dictionary) -> void:
	var skin: Color = look.get("skin", Color("#f0c39b"))
	var hair: Color = look.get("hair", Color("#4a2e1c"))
	var shirt: Color = look.get("shirt", Color("#2f9bd0"))
	var pants: Color = look.get("pants", Color("#34477a"))
	var shoes := Color("#2a2522")

	_hips = Node3D.new()
	_hips.position.y = 0.86
	add_child(_hips)

	_mesh(_hips, _capsule(0.19, 0.74), Vector3(0, 0.33, 0), shirt)
	_mesh(_hips, _box(Vector3(0.36, 0.16, 0.26)), Vector3(0, 0.02, 0), pants)

	_head = Node3D.new()
	_head.position.y = 0.74
	_hips.add_child(_head)
	_mesh(_head, _sphere(0.16, 0.34), Vector3(0, 0.14, 0), skin)
	_mesh(_head, _sphere(0.17, 0.2), Vector3(0, 0.23, -0.01), hair)
	if look.get("long_hair", false):
		_mesh(_head, _box(Vector3(0.32, 0.34, 0.1)), Vector3(0, 0.07, -0.12), hair)
	for side in [-1.0, 1.0]:
		_mesh(_head, _sphere(0.024, 0.048), Vector3(side * 0.06, 0.16, 0.145), Color("#1b1b1b"))
	_mesh(_head, _sphere(0.03, 0.06), Vector3(0, 0.11, 0.16), skin.darkened(0.08))

	for side in [-1.0, 1.0]:
		var thigh := Node3D.new()
		thigh.position = Vector3(side * 0.1, 0.0, 0.0)
		_hips.add_child(thigh)
		_mesh(thigh, _capsule(0.08, 0.48), Vector3(0, -0.22, 0), pants)
		var shin := Node3D.new()
		shin.position.y = -0.43
		thigh.add_child(shin)
		_mesh(shin, _capsule(0.07, 0.46), Vector3(0, -0.2, 0), pants)
		_mesh(shin, _box(Vector3(0.12, 0.07, 0.24)), Vector3(0, -0.39, 0.04), shoes)
		_thighs.append(thigh)
		_shins.append(shin)

		var arm := Node3D.new()
		arm.position = Vector3(side * 0.26, 0.62, 0.0)
		_hips.add_child(arm)
		_mesh(arm, _capsule(0.06, 0.6), Vector3(0, -0.28, 0), shirt.darkened(0.12))
		_mesh(arm, _sphere(0.065, 0.13), Vector3(0, -0.6, 0), skin)
		_arms.append(arm)


func set_pose(p: String, seat: float = 0.45, lie: float = 0.0) -> void:
	pose = p
	seat_h = seat
	lie_h = lie
	_t = 0.0


func animate(dt: float) -> void:
	_t += dt
	rotation = Vector3.ZERO
	position = Vector3.ZERO
	_hips.position = Vector3(0, 0.86, 0)
	_hips.rotation = Vector3.ZERO
	_head.rotation = Vector3.ZERO
	var legs := [0.0, 0.0]
	var knees := [0.0, 0.0]
	var arms := [0.0, 0.0]
	var arms_z := [0.0, 0.0]
	match pose:
		"walk":
			var s := sin(_t * 9.0)
			legs = [s * 0.6, -s * 0.6]
			knees = [maxf(0.0, -s) * 0.7, maxf(0.0, s) * 0.7]
			arms = [-s * 0.5, s * 0.5]
			_hips.position.y = 0.86 + absf(cos(_t * 9.0)) * 0.03
		"sit", "doze":
			_hips.position.y = seat_h + 0.02
			legs = [-PI * 0.5, -PI * 0.5]
			knees = [PI * 0.5, PI * 0.5]
			arms = [-0.35, -0.35]
			if pose == "doze":
				_head.rotation.x = 0.35 + sin(_t * 1.5) * 0.05
		"lie":
			rotation.x = -PI * 0.5
			position = Vector3(0, lie_h + 0.2, 0.86)
			arms_z = [-0.15, 0.15]
		"dance":
			_hips.position.y = 0.86 + absf(sin(_t * 6.0)) * 0.08
			_hips.rotation.y = sin(_t * 3.0) * 0.4
			arms = [-2.6 + sin(_t * 6.0) * 0.5, -2.6 - sin(_t * 6.0) * 0.5]
			arms_z = [-0.3, 0.3]
			legs = [sin(_t * 6.0) * 0.25, -sin(_t * 6.0) * 0.25]
		"use":
			arms = [-1.1 + sin(_t * 8.0) * 0.12, -1.1 - sin(_t * 8.0) * 0.12]
		"talk":
			arms = [-0.4 + sin(_t * 4.0) * 0.35, -0.2]
			_head.rotation.y = sin(_t * 2.0) * 0.15
		"panic":
			arms = [-2.8 + sin(_t * 20.0) * 0.3, -2.8 - sin(_t * 20.0) * 0.3]
			arms_z = [-0.5, 0.5]
		"stunned":
			_hips.position.x = sin(_t * 40.0) * 0.015
			_head.rotation.x = -0.3
			arms = [0.05, -0.05]
		"float":
			arms = [-0.2, -0.2]
			arms_z = [-1.2, 1.2]
			legs = [0.3, -0.1]
			knees = [0.5, 0.6]
			_head.rotation.x = -0.6
			_hips.rotation.y = _t * 1.5
		"shower":
			arms = [-2.4 + sin(_t * 7.0) * 0.4, -2.4 - sin(_t * 7.0) * 0.4]
			arms_z = [-0.4, 0.4]
		_:
			arms = [sin(_t * 1.6) * 0.04, -sin(_t * 1.6) * 0.04]
	for i in 2:
		_thighs[i].rotation = Vector3(legs[i], 0, 0)
		_shins[i].rotation = Vector3(knees[i], 0, 0)
		_arms[i].rotation = Vector3(arms[i], 0, arms_z[i])


func set_shadows(on: bool) -> void:
	for mi in find_children("*", "MeshInstance3D", true, false):
		(mi as MeshInstance3D).cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_ON if on else GeometryInstance3D.SHADOW_CASTING_SETTING_OFF


# --- helper mesh -------------------------------------------------------------

func _mesh(parent: Node3D, mesh: Mesh, pos: Vector3, color: Color) -> MeshInstance3D:
	var mi := MeshInstance3D.new()
	mi.mesh = mesh
	mi.position = pos
	var key := color.to_html()
	if not _mats.has(key):
		var m := StandardMaterial3D.new()
		m.albedo_color = color
		m.roughness = 0.7
		_mats[key] = m
	mi.material_override = _mats[key]
	parent.add_child(mi)
	return mi


func _capsule(r: float, h: float) -> CapsuleMesh:
	var c := CapsuleMesh.new()
	c.radius = r
	c.height = h
	c.radial_segments = 16
	c.rings = 6
	return c


func _sphere(r: float, h: float) -> SphereMesh:
	var s := SphereMesh.new()
	s.radius = r
	s.height = h
	s.radial_segments = 18
	s.rings = 9
	return s


func _box(size: Vector3) -> BoxMesh:
	var b := BoxMesh.new()
	b.size = size
	return b
