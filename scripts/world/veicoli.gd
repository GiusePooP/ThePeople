class_name Veicoli
extends RefCounted
## Modelli dei mezzi che passano in strada (utilitarie, berline, furgoni, il
## pulmino del lavoro, i camion militari): carrozzeria a più pezzi, vetri, fari
## e fanali, paraurti, specchietti, ruote con cerchione. Di notte due fari veri.
## Il motore suona in 3D con l'effetto doppler.

## kind: "utilitaria", "berlina", "furgone", "pulmino", "jeep", "camion"
static func build(kind: String, color: Color, night: bool) -> Node3D:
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
	if kind == "furgone":
		_box(v, Vector3(L * 0.45, 0.4, W * 1.005), Vector3(-0.8, cy - 0.05, 0), color)   # vano merci senza vetri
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
