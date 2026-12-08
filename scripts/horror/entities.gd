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
## Il Signor Mezzanotte. Altissimo, scheletrico, ingobbito in avanti su un
## collo troppo lungo. Il cilindro è ammaccato e storto. La faccia è coperta da
## un quadrante d'orologio crepato: da una crepa guarda fuori un occhio vero.
## Sotto, un sorriso cucito da orecchio a orecchio. Il frac è a brandelli, sul
## panciotto penzolano decine di orologi da taschino. Le braccia arrivano alle
## ginocchia, le dita sono lancette nere e sottili. Le ginocchia piegano al
## contrario. Si muove a scatti, a tempo con il ticchettio.
static func mezzanotte(lot: Lot) -> HorrorEntity:
	var e := HorrorEntity.new()
	e.lot = lot
	e.speed = 1.6
	var coat := HorrorEntity.mat(Color("#0f0d11"))
	var hairm := HorrorEntity.mat(Color("#0a0809"))
	var rag := HorrorEntity.mat(Color("#1a1519"))
	rag.cull_mode = BaseMaterial3D.CULL_DISABLED
	var vest := HorrorEntity.mat(Color("#3a1418"))
	var skin := HorrorEntity.mat(Color("#bdb6a8"))
	var dial := HorrorEntity.mat(Color("#a99d7e"), false, 0.0)   # vetro ingiallito e sporco
	var ink := HorrorEntity.mat(Color("#120808"), true)
	var brass := HorrorEntity.mat(Color("#a07a32"))
	brass.metallic = 0.7
	brass.roughness = 0.35
	var crack := HorrorEntity.mat(Color("#050303"), true)
	var eye_w := HorrorEntity.mat(Color("#f2eee0"), true, 0.4)
	var blood := HorrorEntity.mat(Color("#4a0a0c"))
	var hat_band := HorrorEntity.mat(Color("#5a1420"))

	# --- gambe con le ginocchia al contrario ---
	for side in [-1.0, 1.0]:
		var thigh := e.add_mesh(HorrorEntity.capsule(0.05, 0.62), Vector3(side * 0.11, 0.98, 0.1), coat)
		thigh.rotation.x = 0.45
		var shin := e.add_mesh(HorrorEntity.capsule(0.04, 0.72), Vector3(side * 0.11, 0.42, 0.02), coat)
		shin.rotation.x = -0.35
		var boot := e.add_mesh(MeshUtil.box(Vector3(0.09, 0.07, 0.34)), Vector3(side * 0.11, 0.04, 0.14), coat)
		boot.rotation.x = 0.08
		e.add_mesh(MeshUtil.box(Vector3(0.07, 0.05, 0.06)), Vector3(side * 0.11, 0.06, 0.32), brass)   # punta ferrata

	# --- busto ingobbito ---
	var torso := Node3D.new()
	torso.name = "Busto"
	torso.position = Vector3(0, 1.3, 0.05)
	torso.rotation.x = 0.42
	e.add_child(torso)
	var chest := [Vector2(0.0, 0.0), Vector2(0.17, 0.02), Vector2(0.2, 0.25), Vector2(0.22, 0.55), Vector2(0.17, 0.78), Vector2(0.07, 0.86), Vector2(0.0, 0.87)]
	e.add_mesh(MeshUtil.lathe(chest, 12, 1.0, 0.62), Vector3.ZERO, coat, torso)
	e.add_mesh(MeshUtil.box(Vector3(0.2, 0.5, 0.04)), Vector3(0, 0.42, 0.13), vest, torso)
	# costole che si vedono attraverso il panciotto strappato
	for k in 4:
		var rib := e.add_mesh(MeshUtil.box(Vector3(0.16 - k * 0.015, 0.014, 0.02)), Vector3(0, 0.62 - k * 0.055, 0.15), skin, torso)
		rib.rotation.z = 0.05 * (1 if k % 2 == 0 else -1)
	# decine di orologi da taschino appesi a catenelle
	for k in 9:
		var wx := randf_range(-0.16, 0.16)
		var wy := randf_range(0.1, 0.55)
		var chain := e.add_mesh(MeshUtil.box(Vector3(0.006, 0.12, 0.006)), Vector3(wx, wy + 0.06, 0.16), brass, torso)
		chain.rotation.z = randf_range(-0.3, 0.3)
		var w := e.add_mesh(HorrorEntity.cyl(0.035, 0.035, 0.012, 12), Vector3(wx, wy, 0.165), brass, torso)
		w.rotation.x = PI * 0.5
		e.add_mesh(HorrorEntity.cyl(0.028, 0.028, 0.004, 12), Vector3(wx, wy, 0.173), dial, torso).rotation.x = PI * 0.5
	# code del frac a brandelli
	for k in 9:
		var strip := e.add_mesh(MeshUtil.box(Vector3(0.06, randf_range(0.5, 0.95), 0.012)), Vector3(-0.2 + k * 0.05, -0.25, -0.1 - absf(k - 4) * 0.01), rag, torso)
		strip.rotation = Vector3(-0.5 + randf_range(-0.15, 0.15), 0, randf_range(-0.12, 0.12))
	# spalle ossute
	for side in [-1.0, 1.0]:
		e.add_mesh(HorrorEntity.sphere(0.05), Vector3(side * 0.22, 0.8, 0), coat, torso)

	# --- braccia lunghissime, dita come lancette ---
	for side in [-1.0, 1.0]:
		var sh := Node3D.new()
		sh.name = "Spalla" + ("S" if side < 0 else "D")
		sh.position = Vector3(side * 0.24, 0.78, 0)
		sh.rotation = Vector3(-0.35, 0, side * 0.12)
		torso.add_child(sh)
		e.add_mesh(HorrorEntity.capsule(0.035, 0.7), Vector3(0, -0.33, 0), coat, sh)
		var el := Node3D.new()
		el.position = Vector3(0, -0.66, 0)
		el.rotation.x = -0.6
		sh.add_child(el)
		e.add_mesh(HorrorEntity.capsule(0.028, 0.72), Vector3(0, -0.34, 0), coat, el)
		e.add_mesh(HorrorEntity.sphere(0.04), Vector3(0, -0.7, 0), skin, el)
		for k in 5:
			var f := e.add_mesh(MeshUtil.box(Vector3(0.008, 0.34 + (0.08 if k == 2 else 0.0), 0.008)), Vector3((k - 2) * 0.016, -0.88, 0.01), ink, el)
			f.rotation.z = (k - 2) * 0.09
			f.rotation.x = 0.15
			# punta a freccia, come una lancetta
			var tip := e.add_mesh(HorrorEntity.cyl(0.0, 0.014, 0.04, 4), Vector3((k - 2) * 0.03, -1.06, 0.03), ink, el)
			tip.rotation.x = PI

	# --- collo lungo che spinge la testa in avanti ---
	var neck := Node3D.new()
	neck.name = "Collo"
	neck.position = Vector3(0, 0.86, 0)
	neck.rotation.x = 0.5
	torso.add_child(neck)
	e.add_mesh(HorrorEntity.capsule(0.032, 0.42), Vector3(0, 0.2, 0), skin, neck)
	for k in 4:
		e.add_mesh(HorrorEntity.cyl(0.04, 0.04, 0.02, 8), Vector3(0, 0.08 + k * 0.08, 0), skin, neck)   # vertebre

	# --- testa ---
	var head := Node3D.new()
	head.name = "Testa"
	head.position = Vector3(0, 0.44, 0)
	head.rotation = Vector3(-0.9, 0, 0.18)
	neck.add_child(head)
	var skull := [Vector2(0.0, -0.17), Vector2(0.07, -0.16), Vector2(0.095, -0.08), Vector2(0.11, 0.02), Vector2(0.12, 0.12), Vector2(0.1, 0.2), Vector2(0.05, 0.24), Vector2(0.0, 0.245)]
	e.add_mesh(MeshUtil.lathe(skull, 14, 1.0, 0.9), Vector3.ZERO, skin, head)
	# quadrante crepato sopra la parte alta del viso
	var face := Node3D.new()
	face.position = Vector3(0, 0.08, 0.085)
	head.add_child(face)
	e.add_mesh(HorrorEntity.cyl(0.125, 0.125, 0.03, 24), Vector3.ZERO, brass, face).rotation.x = PI * 0.5
	e.add_mesh(HorrorEntity.cyl(0.11, 0.11, 0.01, 24), Vector3(0, 0, 0.018), dial, face).rotation.x = PI * 0.5
	for k in 12:
		var ang := k / 12.0 * TAU
		var tick := e.add_mesh(MeshUtil.box(Vector3(0.008, 0.022 if k % 3 == 0 else 0.012, 0.004)), Vector3(sin(ang) * 0.092, cos(ang) * 0.092, 0.025), ink, face)
		tick.rotation.z = -ang
	for c in [[0.02, 0.03, 0.5], [-0.03, -0.01, -0.9], [0.045, -0.04, 1.4], [-0.06, 0.05, 2.3]]:
		var cr := e.add_mesh(MeshUtil.box(Vector3(0.006, 0.09, 0.004)), Vector3(c[0], c[1], 0.026), crack, face)
		cr.rotation.z = c[2]
	# dal buco nel vetro guarda un occhio vero, iniettato di sangue
	e.add_mesh(HorrorEntity.cyl(0.036, 0.036, 0.004, 10), Vector3(0.035, 0.025, 0.026), crack, face).rotation.x = PI * 0.5
	var eye := e.add_mesh(HorrorEntity.sphere(0.024), Vector3(0.035, 0.025, 0.03), eye_w, face)
	eye.name = "Occhio"
	e.add_mesh(HorrorEntity.sphere(0.011), Vector3(0.033, 0.02, 0.05), HorrorEntity.mat(Color("#6a0a0a"), true), face)
	e.add_mesh(HorrorEntity.sphere(0.006), Vector3(0.033, 0.02, 0.058), ink, face)
	for k in 3:
		var vein := e.add_mesh(MeshUtil.box(Vector3(0.003, 0.018, 0.002)), Vector3(0.02 + k * 0.014, 0.03 - k * 0.008, 0.052), blood, face)
		vein.rotation.z = randf_range(-1.0, 1.0)
	var hands := Node3D.new()
	hands.name = "Lancette"
	hands.position = Vector3(0, 0, 0.03)
	face.add_child(hands)
	e.add_mesh(MeshUtil.box(Vector3(0.008, 0.085, 0.004)), Vector3(0, 0.04, 0), ink, hands)
	var hr := e.add_mesh(MeshUtil.box(Vector3(0.012, 0.055, 0.004)), Vector3(0.024, 0.0, 0), ink, hands)
	hr.rotation.z = -PI * 0.5
	# sorriso cucito da orecchio a orecchio
	var mouth := e.add_mesh(MeshUtil.box(Vector3(0.17, 0.012, 0.01)), Vector3(0, -0.085, 0.1), crack, head)
	mouth.rotation.z = 0.06
	for k in 9:
		var st := e.add_mesh(MeshUtil.box(Vector3(0.004, 0.04, 0.004)), Vector3(-0.072 + k * 0.018, -0.085, 0.104), skin, head)
		st.rotation.z = 0.5 if k % 2 == 0 else -0.5
	for side in [-1.0, 1.0]:
		var corner := e.add_mesh(MeshUtil.box(Vector3(0.04, 0.01, 0.01)), Vector3(side * 0.1, -0.072, 0.08), crack, head)
		corner.rotation.z = side * 0.5
	# cilindro ammaccato e storto, con catena rotta
	var hat := Node3D.new()
	hat.position = Vector3(0.02, 0.24, -0.01)
	hat.rotation = Vector3(-0.2, 0, -0.3)
	head.add_child(hat)
	e.add_mesh(HorrorEntity.cyl(0.21, 0.21, 0.02, 18), Vector3.ZERO, coat, hat)
	var crown := e.add_mesh(MeshUtil.lathe([Vector2(0.12, 0.0), Vector2(0.115, 0.15), Vector2(0.13, 0.3), Vector2(0.125, 0.42), Vector2(0.0, 0.43)], 14, 1.0, 1.0, -PI, PI, 0.12), Vector3(0, 0.0, 0), coat, hat)
	crown.rotation.z = 0.08
	e.add_mesh(HorrorEntity.cyl(0.122, 0.122, 0.05, 14), Vector3(0, 0.05, 0), hat_band, hat)
	for k in 5:
		var link := e.add_mesh(MeshUtil.box(Vector3(0.015, 0.03, 0.006)), Vector3(0.12, 0.02 - k * 0.032, 0.03), brass, hat)
		link.rotation.z = 0.2 * k
	# ciocche di capelli radi e lunghi che pendono da sotto il cilindro
	for k in 7:
		var ang := -1.2 + k * 0.4
		var lock := e.add_mesh(MeshUtil.box(Vector3(0.012, randf_range(0.25, 0.45), 0.006)), Vector3(sin(ang) * 0.12, 0.02, cos(ang) * 0.06 - 0.03), hairm, head)
		lock.rotation = Vector3(randf_range(-0.2, 0.2), 0, randf_range(-0.15, 0.15))
		lock.position.y -= lock.mesh.size.y * 0.4
	# luce fioca e giallastra dall'interno del quadrante
	var lamp := OmniLight3D.new()
	lamp.light_color = Color("#e8cf8a")
	lamp.light_energy = 1.1
	lamp.omni_range = 2.8
	lamp.position = Vector3(0, 0.08, 0.35)
	head.add_child(lamp)
	return e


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


## La Morte: tonaca nera col cappuccio, teschio bianco, mani ossute, la falce appoggiata.
static func death(lot: Lot) -> HorrorEntity:
	var robe := HorrorEntity.mat(Color(0.03, 0.03, 0.035))
	var bone := HorrorEntity.mat(Color(0.9, 0.88, 0.8))
	var eye := HorrorEntity.mat(Color(0.0, 0.0, 0.0), true)
	var metal := HorrorEntity.mat(Color(0.62, 0.64, 0.68))
	var wood := HorrorEntity.mat(Color(0.32, 0.22, 0.14))
	var e := HorrorEntity.new()
	e.lot = lot
	e.speed = 0.6
	var cloak := CylinderMesh.new()
	cloak.top_radius = 0.16
	cloak.bottom_radius = 0.42
	cloak.height = 1.55
	cloak.radial_segments = 8
	e.add_mesh(cloak, Vector3(0, 0.78, 0), robe)
	var hood := e.add_mesh(HorrorEntity.sphere(0.2, 0.42), Vector3(0, 1.72, -0.02), robe)
	hood.name = "Cappuccio"
	var skull := e.add_mesh(HorrorEntity.sphere(0.13, 0.28), Vector3(0, 1.7, 0.07), bone)
	skull.name = "Testa"
	for side in [-1.0, 1.0]:
		e.add_mesh(HorrorEntity.sphere(0.03), Vector3(side * 0.05, 1.73, 0.18), eye)
		var arm := e.add_mesh(HorrorEntity.capsule(0.06, 0.8), Vector3(side * 0.22, 1.15, 0.12), robe)
		arm.rotation.x = -0.9
		e.add_mesh(HorrorEntity.sphere(0.05), Vector3(side * 0.22, 0.92, 0.42), bone)
	var pole := e.add_mesh(HorrorEntity.capsule(0.025, 2.2), Vector3(0.45, 1.1, 0.1), wood)
	pole.rotation.z = -0.08
	var blade := BoxMesh.new()
	blade.size = Vector3(0.75, 0.08, 0.02)
	var b := e.add_mesh(blade, Vector3(0.18, 2.12, 0.1), metal)
	b.rotation.z = 0.35
	return e


## La figura della paralisi del sonno: altissima, magrissima, braccia fino a terra.
static func sleep_figure(lot: Lot) -> HorrorEntity:
	var skin := HorrorEntity.mat(Color(0.12, 0.11, 0.12))
	var eyes := HorrorEntity.mat(Color(1.0, 1.0, 0.95), true, 2.5)
	var e := HorrorEntity.new()
	e.lot = lot
	e.add_mesh(HorrorEntity.capsule(0.12, 1.9), Vector3(0, 1.25, 0), skin).scale = Vector3(1.0, 1.0, 0.6)
	e.add_mesh(HorrorEntity.sphere(0.12, 0.3), Vector3(0, 2.3, 0), skin)
	for side in [-1.0, 1.0]:
		var arm := e.add_mesh(HorrorEntity.capsule(0.03, 1.9), Vector3(side * 0.17, 1.2, 0.02), skin)
		arm.rotation.z = side * 0.04
		e.add_mesh(HorrorEntity.capsule(0.045, 1.1), Vector3(side * 0.07, 0.5, 0), skin)
		e.add_mesh(HorrorEntity.sphere(0.022), Vector3(side * 0.045, 2.33, 0.1), eyes)
	for mi in e.find_children("*", "MeshInstance3D", true, false):
		(mi as MeshInstance3D).cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	return e


## Il bambolotto quando cammina: abito da marinaretto, testa di porcellana crepata,
## un coltellino da cucina in mano. Alto poco più di mezzo metro.
static func killer_doll(lot: Lot) -> HorrorEntity:
	var navy := HorrorEntity.mat(Color(0.12, 0.16, 0.28))
	var white := HorrorEntity.mat(Color(0.93, 0.92, 0.88))
	var face := HorrorEntity.mat(Color(0.9, 0.86, 0.79))
	var hair := HorrorEntity.mat(Color(0.23, 0.16, 0.1))
	var eye := HorrorEntity.mat(Color(0.05, 0.05, 0.05), true)
	var steel := HorrorEntity.mat(Color(0.75, 0.77, 0.8))
	var e := HorrorEntity.new()
	e.lot = lot
	e.speed = 0.35
	for side in [-1.0, 1.0]:
		e.add_mesh(HorrorEntity.capsule(0.035, 0.16), Vector3(side * 0.05, 0.08, 0), white)
		e.add_mesh(HorrorEntity.capsule(0.025, 0.16), Vector3(side * 0.13, 0.24, 0.02), navy).rotation.z = side * 0.3
		e.add_mesh(HorrorEntity.sphere(0.022), Vector3(side * 0.035, 0.44, 0.08), eye)
	var body := BoxMesh.new()
	body.size = Vector3(0.2, 0.18, 0.12)
	e.add_mesh(body, Vector3(0, 0.25, 0), navy)
	var collar := BoxMesh.new()
	collar.size = Vector3(0.22, 0.05, 0.13)
	e.add_mesh(collar, Vector3(0, 0.33, -0.005), white)
	var head := e.add_mesh(HorrorEntity.sphere(0.09, 0.19), Vector3(0, 0.43, 0), face)
	head.name = "Testa"
	e.add_mesh(HorrorEntity.sphere(0.092, 0.09), Vector3(0, 0.48, -0.01), hair)
	var knife := BoxMesh.new()
	knife.size = Vector3(0.015, 0.14, 0.03)
	e.add_mesh(knife, Vector3(0.17, 0.2, 0.08), steel).rotation.x = -0.6
	for mi in e.find_children("*", "MeshInstance3D", true, false):
		(mi as MeshInstance3D).cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	return e
