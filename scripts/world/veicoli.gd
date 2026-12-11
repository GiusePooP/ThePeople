class_name Veicoli
extends RefCounted
## Modelli dei mezzi che passano in strada (utilitarie, berline, furgoni, il
## pulmino del lavoro, i camion militari): carrozzeria a più pezzi, vetri, fari
## e fanali, paraurti, specchietti, ruote con cerchione. Di notte due fari veri.
## Il motore suona in 3D con l'effetto doppler.

## kind: "utilitaria", "berlina", "furgone", "pulmino", "jeep", "camion"
static func build(kind: String, color: Color, night: bool) -> Node3D:
	if kind == "camion":
		return military_truck(color, night)
	var v := Node3D.new()
	var dark := color.darkened(0.25)
	var glass := Color("#22303f")
	var chrome := Color("#b8bcc2")
	var L := 3.6
	var W := 1.7
	var body_h := 0.62
	var cab_l := 2.0
	var cab_x := -0.25
	var cab_h := 0.55
	var wheel_r := 0.32
	match kind:
		"utilitaria":
			L = 3.1
			W = 1.6
			cab_l = 1.9
			cab_x = -0.15
			cab_h = 0.6
		"furgone", "pulmino":
			L = 4.3 if kind == "furgone" else 4.4
			W = 1.85
			body_h = 0.9
			cab_l = 3.3
			cab_x = -0.35
			cab_h = 0.75
			wheel_r = 0.36
		"jeep":
			L = 3.2
			W = 1.75
			body_h = 0.8
			cab_l = 1.3
			cab_x = -0.4
			cab_h = 0.6
			wheel_r = 0.4
	var floor_y := wheel_r * 0.95
	# scocca
	_box(v, Vector3(L, body_h, W), Vector3(0, floor_y + body_h * 0.5, 0), color)
	# cofano più basso e smussato davanti
	_box(v, Vector3(0.5, body_h * 0.75, W * 0.96), Vector3(L * 0.5 - 0.05, floor_y + body_h * 0.38, 0), color)
	# abitacolo con vetri
	var cy := floor_y + body_h + cab_h * 0.5
	_box(v, Vector3(cab_l, cab_h, W * 0.92), Vector3(cab_x, cy, 0), color)
	_box(v, Vector3(cab_l - 0.2, cab_h * 0.72, W * 0.94), Vector3(cab_x, cy + 0.02, 0), glass)
	# parabrezza inclinato e lunotto
	var ws := _box(v, Vector3(0.08, cab_h * 1.05, W * 0.86), Vector3(cab_x + cab_l * 0.5 + 0.1, cy - 0.02, 0), glass)
	ws.rotation.z = 0.5
	var rw := _box(v, Vector3(0.08, cab_h * 0.95, W * 0.86), Vector3(cab_x - cab_l * 0.5 - 0.06, cy - 0.03, 0), glass)
	rw.rotation.z = -0.35
	# montanti tra i finestrini
	_box(v, Vector3(0.08, cab_h * 0.75, W * 0.95), Vector3(cab_x, cy + 0.02, 0), dark)
	# tetto
	_box(v, Vector3(cab_l - 0.1, 0.06, W * 0.9), Vector3(cab_x, cy + cab_h * 0.5 + 0.02, 0), dark)
	# linea delle portiere e maniglie
	for side in [-1.0, 1.0]:
		_box(v, Vector3(0.02, body_h * 0.7, 0.01), Vector3(cab_x + 0.05, floor_y + body_h * 0.55, side * W * 0.505), dark)
		_box(v, Vector3(0.14, 0.03, 0.02), Vector3(cab_x + 0.3, floor_y + body_h * 0.75, side * W * 0.51), chrome)
		# specchietti
		_box(v, Vector3(0.12, 0.1, 0.16), Vector3(cab_x + cab_l * 0.5 - 0.05, cy - cab_h * 0.25, side * (W * 0.5 + 0.08)), dark)
	# paraurti
	_box(v, Vector3(0.12, 0.16, W * 1.02), Vector3(L * 0.5 + 0.2, floor_y + 0.12, 0), Color("#2b2b2b"))
	_box(v, Vector3(0.12, 0.16, W * 1.02), Vector3(-L * 0.5 - 0.04, floor_y + 0.12, 0), Color("#2b2b2b"))
	# griglia e targa
	_box(v, Vector3(0.03, 0.14, W * 0.45), Vector3(L * 0.5 + 0.21, floor_y + body_h * 0.4, 0), Color("#1a1a1a"))
	_box(v, Vector3(0.02, 0.1, 0.36), Vector3(-L * 0.5 - 0.11, floor_y + 0.28, 0), Color("#f2f2ea"))
	# fari (accesi di notte) e fanali posteriori
	for side in [-1.0, 1.0]:
		var hl := _box(v, Vector3(0.04, 0.12, 0.26), Vector3(L * 0.5 + 0.21, floor_y + body_h * 0.45, side * W * 0.34), Color("#fff6d6"))
		if night:
			var m := StandardMaterial3D.new()
			m.albedo_color = Color("#fff6d6")
			m.emission_enabled = true
			m.emission = Color("#fff1c9")
			m.emission_energy_multiplier = 3.0
			hl.material_override = m
			var lamp := SpotLight3D.new()
			lamp.light_color = Color("#fff1c9")
			lamp.light_energy = 3.0
			lamp.spot_range = 14.0
			lamp.spot_angle = 22.0
			lamp.position = Vector3(L * 0.5 + 0.3, floor_y + body_h * 0.45, side * W * 0.34)
			lamp.rotation = Vector3(-0.08, -PI * 0.5, 0)
			v.add_child(lamp)
		var tl := _box(v, Vector3(0.04, 0.14, 0.22), Vector3(-L * 0.5 - 0.02, floor_y + body_h * 0.6, side * W * 0.38), Color("#c0201a"))
		if night:
			var tm := StandardMaterial3D.new()
			tm.albedo_color = Color("#c0201a")
			tm.emission_enabled = true
			tm.emission = Color("#ff2a1a")
			tm.emission_energy_multiplier = 1.5
			tl.material_override = tm
	# ruote con cerchione
	var axle := L * 0.33
	for x in [-axle, axle]:
		for side in [-1.0, 1.0]:
			var w := MeshInstance3D.new()
			w.mesh = HorrorEntity.cyl(wheel_r, wheel_r, 0.24, 10)
			w.material_override = Ps1.mat(Color("#151515"))
			w.position = Vector3(x, wheel_r, side * (W * 0.5 - 0.06))
			w.rotation.x = PI * 0.5
			w.set_meta("wheel", true)
			v.add_child(w)
			var hub := MeshInstance3D.new()
			hub.mesh = HorrorEntity.cyl(wheel_r * 0.5, wheel_r * 0.5, 0.02, 8)
			hub.material_override = Ps1.mat(chrome)
			hub.position = Vector3(0, 0.13 * side, 0)
			w.add_child(hub)
	if kind == "pulmino":
		# fascia e scritta del pulmino aziendale
		_box(v, Vector3(L * 0.8, 0.08, W * 1.005), Vector3(-0.1, floor_y + body_h * 0.75, 0), Color("#2a4a8a"))
		# portellone scorrevole sul fianco (+z in locale): si apre in fuori e scorre indietro
		var door := Node3D.new()
		door.name = "Portellone"
		door.position = Vector3(cab_x + 0.55, 0.0, W * 0.5)
		v.add_child(door)
		_box(door, Vector3(0.93, body_h + cab_h * 0.93, 0.04), Vector3(0, floor_y + (body_h + cab_h * 0.93) * 0.5, 0.03), color.darkened(0.06))
		_box(door, Vector3(0.72, cab_h * 0.6, 0.05), Vector3(0, floor_y + body_h + cab_h * 0.45, 0.032), glass)
		_box(door, Vector3(0.93, 0.08, 0.05), Vector3(0, floor_y + body_h * 0.75, 0.034), Color("#2a4a8a"))
		_box(door, Vector3(0.05, 0.16, 0.03), Vector3(-0.38, floor_y + body_h * 0.6, 0.06), chrome)
		# il vano buio dietro al portellone, con il gradino
		_box(v, Vector3(0.9, body_h + cab_h * 0.9, 0.02), Vector3(cab_x + 0.55, floor_y + (body_h + cab_h * 0.9) * 0.5, W * 0.5 - 0.01), Color("#151a20"))
		_box(v, Vector3(0.85, 0.05, 0.25), Vector3(cab_x + 0.55, floor_y - 0.02, W * 0.5 - 0.1), Color("#3a3a3a"))
		# fessure attorno al portellone, così si vede anche da chiuso
		var dh := body_h + cab_h * 0.95
		for dx in [-0.48, 0.48]:
			_box(v, Vector3(0.025, dh, 0.02), Vector3(cab_x + 0.55 + dx, floor_y + dh * 0.5, W * 0.5 + 0.03), dark.darkened(0.5))
		_box(v, Vector3(0.98, 0.025, 0.02), Vector3(cab_x + 0.55, floor_y + dh, W * 0.5 + 0.03), dark.darkened(0.5))
		v.set_meta("door", door)
	if kind == "furgone":
		_box(v, Vector3(L * 0.45, 0.4, W * 1.005), Vector3(-0.8, cy - 0.05, 0), color)   # vano merci senza vetri
	if kind == "jeep":
		_jeep_kit(v, L, W, floor_y, body_h, cab_x, cab_l, cy, cab_h, color)
	return v


## La jeep militare: ruota di scorta, tanica, antenna, griglia a feritoie,
## stella bianca sulla portiera, mimetica a chiazze, paraurti con il verricello.
static func _jeep_kit(v: Node3D, L: float, W: float, floor_y: float, body_h: float, cab_x: float, cab_l: float, cy: float, cab_h: float, color: Color) -> void:
	var dark := color.darkened(0.35)
	var camo := [color.darkened(0.45), Color("#6a6a3a"), Color("#3a2e1e")]
	var rng := RandomNumberGenerator.new()
	rng.seed = 77
	for i in 10:
		var side := 1.0 if i % 2 == 0 else -1.0
		_box(v, Vector3(rng.randf_range(0.3, 0.7), rng.randf_range(0.15, 0.3), 0.01), Vector3(rng.randf_range(-L * 0.4, L * 0.4), floor_y + rng.randf_range(0.2, body_h - 0.1), side * (W * 0.5 + 0.006)), camo[i % 3])
	for k in 7:
		_box(v, Vector3(0.03, body_h * 0.5, 0.05), Vector3(L * 0.5 + 0.22, floor_y + body_h * 0.45, -W * 0.3 + k * W * 0.1), Color("#1a1a1a"))
	var spare := MeshInstance3D.new()
	spare.mesh = HorrorEntity.cyl(0.38, 0.38, 0.22, 10)
	spare.material_override = Ps1.mat(Color("#151515"))
	spare.position = Vector3(-L * 0.5 - 0.18, floor_y + body_h * 0.7, 0.35)
	spare.rotation.z = PI * 0.5
	v.add_child(spare)
	_box(v, Vector3(0.18, 0.4, 0.3), Vector3(-L * 0.5 - 0.12, floor_y + body_h * 0.7, -0.45), Color("#3a4a26"))
	var ant := _box(v, Vector3(0.02, 1.4, 0.02), Vector3(-L * 0.35, cy + cab_h * 0.5 + 0.7, -W * 0.4), Color("#2a2a2a"))
	ant.rotation.z = -0.15
	_box(v, Vector3(0.2, 0.16, W * 0.5), Vector3(L * 0.5 + 0.32, floor_y + 0.16, 0), Color("#2b2b2b"))
	for side in [-1.0, 1.0]:
		_box(v, Vector3(0.3, 0.3, 0.012), Vector3(cab_x + 0.25, floor_y + body_h * 0.55, side * (W * 0.5 + 0.012)), Color("#e8e4dc"))
		_box(v, Vector3(L * 0.95, 0.05, 0.12), Vector3(0, floor_y + 0.02, side * (W * 0.5 + 0.05)), dark)   # pedana


## Camion militare telonato: cabina squadrata, cassone con il telone sulle centine,
## ruote doppie dietro, serbatoio, cassette, fari protetti dalle grate.
static func military_truck(color: Color, night: bool) -> Node3D:
	var v := Node3D.new()
	var dark := color.darkened(0.3)
	var canvas := Color("#5d6340")
	var glass := Color("#22303f")
	var r := 0.48
	var fy := r * 1.1
	# telaio
	_box(v, Vector3(6.2, 0.25, 1.2), Vector3(-0.3, fy, 0), Color("#2a2a26"))
	# cabina
	_box(v, Vector3(1.7, 1.3, 2.3), Vector3(2.0, fy + 0.8, 0), color)
	_box(v, Vector3(0.9, 0.6, 2.2), Vector3(2.9, fy + 0.45, 0), color)                 # muso
	_box(v, Vector3(0.05, 0.5, 1.9), Vector3(2.86, fy + 1.15, 0), glass)               # parabrezza
	_box(v, Vector3(0.06, 0.08, 2.3), Vector3(2.86, fy + 1.42, 0), dark)
	for k in 9:
		_box(v, Vector3(0.03, 0.4, 0.07), Vector3(3.36, fy + 0.45, -0.8 + k * 0.2), Color("#1a1a1a"))   # griglia
	for side in [-1.0, 1.0]:
		_box(v, Vector3(0.9, 0.45, 0.04), Vector3(2.05, fy + 1.15, side * 1.16), glass)  # finestrini
		_box(v, Vector3(0.02, 0.8, 0.01), Vector3(1.6, fy + 0.8, side * 1.16), dark)      # portiera
		_box(v, Vector3(0.12, 0.2, 0.2), Vector3(2.75, fy + 1.3, side * 1.3), dark)        # specchietto
		_box(v, Vector3(0.6, 0.35, 0.3), Vector3(0.8, fy + 0.0, side * 1.0), Color("#3a3a36"))   # serbatoio / cassetta
		_box(v, Vector3(0.25, 0.25, 0.12), Vector3(3.38, fy + 0.65, side * 0.85), Color("#fff6d6"))
		_box(v, Vector3(0.02, 0.27, 0.14), Vector3(3.5, fy + 0.65, side * 0.85), Color("#1a1a1a"))   # grata sul faro
		_box(v, Vector3(0.4, 0.15, 0.4), Vector3(2.9, fy + 0.8, side * 1.0), dark)         # parafango
	_box(v, Vector3(0.25, 0.2, 2.4), Vector3(3.45, fy + 0.15, 0), Color("#2b2b2b"))        # paraurti
	# cassone e telone sulle centine
	_box(v, Vector3(4.2, 0.5, 2.4), Vector3(-1.0, fy + 0.4, 0), dark)
	_box(v, Vector3(4.2, 1.5, 2.38), Vector3(-1.0, fy + 1.4, 0), canvas)
	for k in 5:
		_box(v, Vector3(0.06, 1.55, 2.42), Vector3(-2.9 + k * 0.95, fy + 1.42, 0), canvas.darkened(0.2))
	var top := MeshInstance3D.new()
	top.mesh = HorrorEntity.cyl(1.2, 1.2, 4.2, 10)
	top.material_override = Ps1.mat(canvas)
	top.position = Vector3(-1.0, fy + 2.1, 0)
	top.rotation.z = PI * 0.5
	top.scale = Vector3(1, 1, 0.45)
	v.add_child(top)
	_box(v, Vector3(0.05, 1.3, 2.2), Vector3(-3.12, fy + 1.35, 0), canvas.darkened(0.1))    # telo chiuso dietro
	for side in [-1.0, 1.0]:
		_box(v, Vector3(0.6, 0.4, 0.012), Vector3(-1.0, fy + 1.5, side * 1.2), Color("#e8e4dc"))   # stella/numero
		var tl := _box(v, Vector3(0.04, 0.14, 0.2), Vector3(-3.12, fy + 0.4, side * 0.95), Color("#c0201a"))
		if night:
			var tm := StandardMaterial3D.new()
			tm.albedo_color = Color("#c0201a")
			tm.emission_enabled = true
			tm.emission = Color("#ff2a1a")
			tl.material_override = tm
	if night:
		for side in [-1.0, 1.0]:
			var lamp := SpotLight3D.new()
			lamp.light_color = Color("#fff1c9")
			lamp.light_energy = 3.0
			lamp.spot_range = 14.0
			lamp.spot_angle = 24.0
			lamp.position = Vector3(3.5, fy + 0.65, side * 0.85)
			lamp.rotation = Vector3(-0.08, -PI * 0.5, 0)
			v.add_child(lamp)
	# ruote: una davanti, doppie dietro, con il mozzo
	for x in [2.4, -0.9, -2.2]:
		for side in [-1.0, 1.0]:
			for dbl in ([0.0] if x > 0.0 else [0.0, 0.28]):
				var w := MeshInstance3D.new()
				w.mesh = HorrorEntity.cyl(r, r, 0.26, 10)
				w.material_override = Ps1.mat(Color("#151515"))
				w.position = Vector3(x, r, side * (1.05 - dbl))
				w.rotation.x = PI * 0.5
				w.set_meta("wheel", true)
				v.add_child(w)
				var hub := MeshInstance3D.new()
				hub.mesh = HorrorEntity.cyl(r * 0.45, r * 0.45, 0.03, 8)
				hub.material_override = Ps1.mat(color.darkened(0.1))
				hub.position = Vector3(0, 0.14 * side, 0)
				w.add_child(hub)
	return v


static func _box(parent: Node3D, size: Vector3, pos: Vector3, color: Color) -> MeshInstance3D:
	var mi := MeshInstance3D.new()
	mi.mesh = MeshUtil.box(size)
	mi.material_override = Ps1.mat(color)
	mi.position = pos
	parent.add_child(mi)
	return mi


## Motore: suono in 3D con doppler. pitch: grave per furgoni e camion.
static func engine(v: Node3D, pitch: float, volume_db: float = 2.0) -> AudioStreamPlayer3D:
	var p := Audio.player_3d("motore", volume_db, 16.0)
	p.doppler_tracking = AudioStreamPlayer3D.DOPPLER_TRACKING_IDLE_STEP
	p.pitch_scale = pitch
	p.position.y = 0.6
	p.max_distance = 70.0
	v.add_child(p)
	p.finished.connect(func():
		if is_instance_valid(p):
			p.play())
	p.play()
	return p


static func spin(v: Node3D, dist: float) -> void:
	for c in v.get_children():
		if c.has_meta("wheel"):
			c.rotate_object_local(Vector3.UP, -dist / 0.33)
