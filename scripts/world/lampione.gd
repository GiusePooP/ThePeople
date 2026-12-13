class_name Lampione
extends RefCounted
## Il lampione stradale d'epoca: zoccolo con la base a gradini, palo scanalato con
## gli anelli, braccio curvo con il ricciolo, lanterna a quattro vetri con il
## cappello e la punta. Usato in strada e sull'isola del quartiere.

const IRON := Color("#2b3038")
const IRON_LIGHT := Color("#3e4550")


static func build(n: Node3D, bulb_mat: Material) -> void:
	var iron := Ps1.mat(IRON)
	var iron2 := Ps1.mat(IRON_LIGHT)
	_add(n, HorrorEntity.cyl(0.2, 0.24, 0.12, 12), Vector3(0, 0.06, 0), iron)
	_add(n, HorrorEntity.cyl(0.15, 0.19, 0.16, 12), Vector3(0, 0.2, 0), iron2)
	_add(n, HorrorEntity.cyl(0.09, 0.13, 0.5, 12), Vector3(0, 0.53, 0), iron)
	_add(n, HorrorEntity.cyl(0.11, 0.11, 0.05, 12), Vector3(0, 0.8, 0), iron2)
	_add(n, HorrorEntity.cyl(0.05, 0.07, 2.1, 10), Vector3(0, 1.85, 0), iron)
	# scanalature del palo
	for k in 6:
		var a := k * TAU / 6.0
		_add(n, MeshUtil.box(Vector3(0.015, 1.9, 0.015)), Vector3(cos(a) * 0.058, 1.85, sin(a) * 0.058), iron2)
	_add(n, HorrorEntity.cyl(0.075, 0.075, 0.05, 10), Vector3(0, 2.6, 0), iron2)
	_add(n, HorrorEntity.cyl(0.045, 0.05, 0.3, 10), Vector3(0, 3.05, 0), iron)
	_add(n, HorrorEntity.cyl(0.07, 0.04, 0.08, 10), Vector3(0, 3.24, 0), iron2)
	# braccio curvo (a segmenti) col ricciolo sotto
	var prev := Vector3(0, 3.15, 0.0)
	for k in range(1, 7):
		var t := k / 6.0
		var p := Vector3(0, 3.15 + sin(t * PI * 0.5) * 0.12 - t * t * 0.05, t * 0.72)
		var seg := MeshInstance3D.new()
		seg.mesh = HorrorEntity.cyl(0.025, 0.025, prev.distance_to(p) + 0.01, 6)
		seg.material_override = iron
		seg.position = (prev + p) * 0.5
		n.add_child(seg)
		seg.look_at_from_position(seg.position, p, Vector3.UP)
		seg.rotate_object_local(Vector3.RIGHT, PI * 0.5)
		prev = p
	for k in 7:
		var a := k * PI / 6.0
		_add(n, MeshUtil.box(Vector3(0.02, 0.02, 0.05)), Vector3(0, 3.02 + sin(a) * 0.07, 0.25 + cos(a) * 0.07), iron)
	# lanterna: base, quattro montanti, vetri accesi, cappello a piramide con la punta
	var l := Vector3(0, 2.98, 0.78)
	_add(n, HorrorEntity.cyl(0.03, 0.03, 0.12, 6), l + Vector3(0, 0.2, 0), iron)
	_add(n, MeshUtil.box(Vector3(0.24, 0.04, 0.24)), l + Vector3(0, -0.14, 0), iron)
	_add(n, HorrorEntity.cyl(0.05, 0.02, 0.08, 8), l + Vector3(0, -0.2, 0), iron)
	for sx in [-1.0, 1.0]:
		for sz in [-1.0, 1.0]:
			_add(n, MeshUtil.box(Vector3(0.025, 0.26, 0.025)), l + Vector3(sx * 0.1, 0.0, sz * 0.1), iron)
	_add(n, MeshUtil.box(Vector3(0.19, 0.24, 0.19)), l, bulb_mat)
	var cap := MeshInstance3D.new()
	cap.mesh = HorrorEntity.cyl(0.02, 0.2, 0.14, 4)
	cap.material_override = iron
	cap.position = l + Vector3(0, 0.2, 0)
	cap.rotation.y = PI * 0.25
	n.add_child(cap)
	_add(n, MeshUtil.box(Vector3(0.03, 0.08, 0.03)), l + Vector3(0, 0.3, 0), iron2)


static func _add(n: Node3D, mesh: Mesh, pos: Vector3, mat: Material) -> MeshInstance3D:
	var m := MeshInstance3D.new()
	m.mesh = mesh
	m.material_override = mat
	m.position = pos
	n.add_child(m)
	return m
