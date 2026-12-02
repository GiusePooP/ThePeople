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


## Fantasma: una donna pallida in una veste bianca strappata, i capelli neri
## lunghi davanti al volto, le braccia magre lungo i fianchi. Semitrasparente.
static func ghost(lot: Lot) -> HorrorEntity:
	var e := HorrorEntity.new()
	e.lot = lot
	e.speed = 0.8
	var dress := HorrorEntity.mat(Color(0.86, 0.9, 0.96), true, 0.35, 0.55)
	dress.cull_mode = BaseMaterial3D.CULL_DISABLED
	var skin := HorrorEntity.mat(Color(0.78, 0.82, 0.86), true, 0.25, 0.7)
	skin.cull_mode = BaseMaterial3D.CULL_DISABLED
	var hair := HorrorEntity.mat(Color(0.02, 0.02, 0.03), true, 0.0, 0.92)
	hair.cull_mode = BaseMaterial3D.CULL_DISABLED
	var black := HorrorEntity.mat(Color(0, 0, 0), true)
	# veste: dal petto all'orlo strappato che non tocca terra
	var vest := [Vector2(0.0, 0.0), Vector2(0.34, 0.02), Vector2(0.3, 0.25), Vector2(0.24, 0.55),
		Vector2(0.18, 0.85), Vector2(0.15, 1.05), Vector2(0.17, 1.22), Vector2(0.15, 1.36), Vector2(0.06, 1.42), Vector2(0.0, 1.43)]
	e.add_mesh(MeshUtil.lathe(vest, 14, 1.0, 0.75, -PI, PI, 0.18), Vector3(0, 0.1, 0), dress)
	# lembi strappati che pendono dall'orlo
	for i in 7:
		var ang := TAU * i / 7.0 + 0.3
		var strip := e.add_mesh(MeshUtil.box(Vector3(0.07, randf_range(0.15, 0.32), 0.01)), Vector3(sin(ang) * 0.3, 0.02, cos(ang) * 0.24), dress)
		strip.rotation = Vector3(randf_range(-0.3, 0.3), ang, randf_range(-0.2, 0.2))
	# collo e testa, leggermente piegata di lato
	var neck := Node3D.new()
	neck.name = "Collo"
	neck.position.y = 1.5
	neck.rotation = Vector3(0.25, 0, 0.3)
	e.add_child(neck)
	e.add_mesh(HorrorEntity.capsule(0.045, 0.16), Vector3(0, 0.02, 0), skin, neck)
	var hp := [Vector2(0.03, 0.0), Vector2(0.07, 0.02), Vector2(0.09, 0.07), Vector2(0.1, 0.14), Vector2(0.095, 0.2), Vector2(0.06, 0.24), Vector2(0.0, 0.25)]
	e.add_mesh(MeshUtil.lathe(hp, 10, 0.92, 1.1), Vector3(0, 0.07, 0), skin, neck)
	for side in [-1.0, 1.0]:
		var eye := e.add_mesh(HorrorEntity.sphere(0.02, 0.03), Vector3(side * 0.035, 0.2, 0.098), black, neck)
		eye.scale = Vector3(1.4, 0.7, 0.4)
	e.add_mesh(MeshUtil.box(Vector3(0.03, 0.05, 0.01)), Vector3(0, 0.11, 0.104), black, neck)
	# capelli lunghi neri: calotta + cascata davanti al volto e dietro fino alla vita
	var cap := [Vector2(0.105, 0.14), Vector2(0.104, 0.2), Vector2(0.08, 0.26), Vector2(0.0, 0.275)]
	e.add_mesh(MeshUtil.lathe(cap, 12, 0.96, 1.12), Vector3(0, 0.07, 0), hair, neck)
	var fall := [Vector2(0.17, -0.6), Vector2(0.15, -0.35), Vector2(0.12, -0.1), Vector2(0.11, 0.1), Vector2(0.105, 0.2)]
	e.add_mesh(MeshUtil.lathe(fall, 12, 1.0, 1.15, PI * 0.42, PI * 1.58, 0.12), Vector3(0, 0.07, 0), hair, neck)
	for side in [-1.0, 1.0]:
		var lock := e.add_mesh(MeshUtil.box(Vector3(0.05, 0.42, 0.015)), Vector3(side * 0.04, 0.0, 0.11), hair, neck)
		lock.rotation.z = side * 0.05
	# braccia magre e troppo lunghe
	for side in [-1.0, 1.0]:
		var arm := Node3D.new()
		arm.position = Vector3(side * 0.19, 1.38, 0)
		arm.rotation = Vector3(-0.15, 0, side * 0.08)
		e.add_child(arm)
		var ap := [Vector2(0.0, -0.78), Vector2(0.022, -0.76), Vector2(0.03, -0.4), Vector2(0.038, -0.05), Vector2(0.0, 0.02)]
		e.add_mesh(MeshUtil.lathe(ap, 6, 1.0, 1.0), Vector3.ZERO, skin, arm)
		var hand := e.add_mesh(MeshUtil.box(Vector3(0.05, 0.14, 0.02)), Vector3(0, -0.84, 0), skin, arm)
		hand.rotation.x = 0.1
	var light := OmniLight3D.new()
	light.light_color = Color(0.6, 0.75, 1.0)
	light.light_energy = 0.9
	light.omni_range = 3.5
	light.position.y = 1.3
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
	hull.metallic = 0.6
	hull.roughness = 0.35
	hull.emission_enabled = true          # leggermente luminoso: si vede anche di notte
	hull.emission = Color("#3a4a46")
	e.add_mesh(HorrorEntity.cyl(2.2, 3.3, 0.55, 40), Vector3.ZERO, hull)
	e.add_mesh(HorrorEntity.cyl(3.3, 2.0, 0.35, 40), Vector3(0, -0.45, 0), hull)
	e.add_mesh(HorrorEntity.sphere(1.25, 1.4), Vector3(0, 0.5, 0), HorrorEntity.mat(Color(0.45, 1.0, 0.6), false, 0.8, 0.6))
	for i in 10:
		var a := TAU * i / 10.0
		var lamp := e.add_mesh(HorrorEntity.sphere(0.14), Vector3(cos(a) * 2.95, -0.2, sin(a) * 2.95), HorrorEntity.mat(Color(1, 0.3, 0.2), true, 3.0))
		lamp.name = "Luce%d" % i
	# anello luminoso sotto lo scafo e luce che illumina il prato
	e.add_mesh(HorrorEntity.cyl(1.5, 1.5, 0.06, 40), Vector3(0, -0.64, 0), HorrorEntity.mat(Color(0.5, 1.0, 0.6), true, 2.5))
	var glow := OmniLight3D.new()
	glow.light_color = Color(0.55, 1.0, 0.65)
	glow.light_energy = 2.5
	glow.omni_range = 9.0
	glow.position.y = -1.2
	e.add_child(glow)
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
