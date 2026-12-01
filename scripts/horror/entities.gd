class_name HorrorFactory
extends RefCounted
## Costruisce i modelli delle presenze: figura nera, alieno, fantasma, astronave.

static var _black: StandardMaterial3D
static var _eyes: StandardMaterial3D


static func shadow_figure(lot: Lot) -> HorrorEntity:
	if _black == null:
		_black = HorrorEntity.mat(Color(0.01, 0.01, 0.015), true)
		_eyes = HorrorEntity.mat(Color(0.95, 0.93, 0.85), true, 2.0)
	var e := HorrorEntity.new()
	e.lot = lot
	e.speed = 0.9
	var h := randf_range(0.92, 1.15)
	e.add_mesh(HorrorEntity.capsule(0.2, 1.5), Vector3(0, 0.95, 0), _black).scale = Vector3(0.9, 1, 0.75)
	e.add_mesh(HorrorEntity.sphere(0.15, 0.34), Vector3(0, 1.86, 0), _black)
	for side in [-1.0, 1.0]:
		var arm := e.add_mesh(HorrorEntity.capsule(0.045, 1.05), Vector3(side * 0.24, 1.08, 0), _black)
		arm.rotation.z = side * 0.07
		e.add_mesh(HorrorEntity.capsule(0.07, 0.95), Vector3(side * 0.09, 0.42, 0), _black)
		e.add_mesh(HorrorEntity.sphere(0.026), Vector3(side * 0.05, 1.9, 0.135), _eyes)
	e.scale = Vector3(1, h, 1)
	for mi in e.find_children("*", "MeshInstance3D", true, false):
		(mi as MeshInstance3D).cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	return e


static func alien(lot: Lot) -> HorrorEntity:
	var e := HorrorEntity.new()
	e.lot = lot
	e.speed = 1.15
	var skin := HorrorEntity.mat(Color("#9fb89a"))
	var black := HorrorEntity.mat(Color(0.02, 0.02, 0.03))
	black.roughness = 0.05
	black.metallic_specular = 1.0
	e.add_mesh(HorrorEntity.capsule(0.13, 0.55), Vector3(0, 0.62, 0), skin)
	e.add_mesh(HorrorEntity.capsule(0.022, 0.45), Vector3(0, 0.95, 0), skin)
	var head := e.add_mesh(HorrorEntity.sphere(0.24, 0.42), Vector3(0, 1.22, 0.02), skin)
	head.scale = Vector3(1.0, 1.15, 0.95)
	for side in [-1.0, 1.0]:
		var eye := e.add_mesh(HorrorEntity.sphere(0.075, 0.12), Vector3(side * 0.1, 1.2, 0.19), black)
		eye.rotation.z = side * 0.5
		eye.scale = Vector3(1.4, 1.0, 0.6)
		var arm := e.add_mesh(HorrorEntity.capsule(0.03, 0.62), Vector3(side * 0.17, 0.62, 0), skin)
		arm.rotation.z = side * 0.12
		e.add_mesh(HorrorEntity.capsule(0.04, 0.42), Vector3(side * 0.07, 0.2, 0), skin)
	return e


static func ghost(lot: Lot) -> HorrorEntity:
	var e := HorrorEntity.new()
	e.lot = lot
	e.speed = 0.8
	var veil := HorrorEntity.mat(Color(0.85, 0.92, 1.0), true, 0.6, 0.42)
	veil.cull_mode = BaseMaterial3D.CULL_DISABLED
	var holes := HorrorEntity.mat(Color(0.0, 0.0, 0.02), true, 0.0, 0.85)
	e.add_mesh(HorrorEntity.cyl(0.2, 0.42, 1.25), Vector3(0, 0.85, 0), veil)
	e.add_mesh(HorrorEntity.sphere(0.21, 0.44), Vector3(0, 1.58, 0), veil)
	for side in [-1.0, 1.0]:
		e.add_mesh(HorrorEntity.sphere(0.04, 0.09), Vector3(side * 0.075, 1.6, 0.18), holes)
		var arm := e.add_mesh(HorrorEntity.capsule(0.05, 0.75), Vector3(side * 0.3, 1.05, 0.12), veil)
		arm.rotation = Vector3(-0.9, 0, side * 0.3)
	e.add_mesh(HorrorEntity.sphere(0.05, 0.12), Vector3(0, 1.48, 0.19), holes)
	var light := OmniLight3D.new()
	light.light_color = Color(0.6, 0.75, 1.0)
	light.light_energy = 0.8
	light.omni_range = 3.5
	light.position.y = 1.2
	e.add_child(light)
	for mi in e.find_children("*", "MeshInstance3D", true, false):
		(mi as MeshInstance3D).cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	return e


## Astronave: restituisce l'entità; il raggio traente è il figlio "Raggio".
static func ufo(lot: Lot) -> HorrorEntity:
	var e := HorrorEntity.new()
	e.lot = lot
	e.speed = 6.0
	var hull := HorrorEntity.mat(Color("#8e959e"))
	hull.metallic = 0.85
	hull.roughness = 0.25
	e.add_mesh(HorrorEntity.cyl(2.2, 3.3, 0.55, 40), Vector3.ZERO, hull)
	e.add_mesh(HorrorEntity.cyl(3.3, 2.0, 0.35, 40), Vector3(0, -0.45, 0), hull)
	e.add_mesh(HorrorEntity.sphere(1.25, 1.4), Vector3(0, 0.5, 0), HorrorEntity.mat(Color(0.45, 1.0, 0.6), false, 0.8, 0.6))
	for i in 10:
		var a := TAU * i / 10.0
		var lamp := e.add_mesh(HorrorEntity.sphere(0.14), Vector3(cos(a) * 2.95, -0.2, sin(a) * 2.95), HorrorEntity.mat(Color(1, 0.3, 0.2), true, 3.0))
		lamp.name = "Luce%d" % i
	var beam := e.add_mesh(HorrorEntity.cyl(0.45, 1.6, 1.0), Vector3(0, -0.5, 0), HorrorEntity.mat(Color(0.5, 1.0, 0.55), true, 1.5, 0.28))
	beam.name = "Raggio"
	beam.visible = false
	var light := SpotLight3D.new()
	light.name = "Faro"
	light.light_color = Color(0.5, 1.0, 0.55)
	light.light_energy = 6.0
	light.spot_range = 25.0
	light.spot_angle = 18.0
	light.rotation.x = -PI * 0.5
	light.visible = false
	e.add_child(light)
	for mi in e.find_children("*", "MeshInstance3D", true, false):
		(mi as MeshInstance3D).cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	return e
