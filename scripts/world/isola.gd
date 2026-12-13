class_name Isola
extends Node3D
## L'isola del quartiere, vista dall'alto come nel primo The Sims: mare animato,
## spiaggia e scogli, strada ad anello coi marciapiedi e i lampioni, il parco con
## la fontana al centro, il faro sul promontorio, il pontile con le barche, il ponte
## verso la terraferma e i dieci lotti tutto intorno (case, cartelli "in vendita",
## case disabitate con le lapidi, lotti con un evento in corso).

const ROAD_R := 30.0
const ROAD_W := 7.0
const WALK_W := 2.2
const LOT_R := 46.0
const LOT_W := 16.0           # lungo la strada
const LOT_D := 13.0           # verso il mare
const MINI_SCALE := 0.65      # il lotto vero (24 × 20) in miniatura sull'isola
const GROUND := 0.6
const LIGHTHOUSE_A := deg_to_rad(-125.0)
const PIER_A := deg_to_rad(140.0)

var lots: Array = []          # per lotto: {"node", "frame", "area", "house", "angle"}
var camera: Camera3D
var _yaw := 0.0
var _pitch := deg_to_rad(52.0)
var _dist := 168.0
var _yaw_t := 0.0
var _dist_t := 168.0
var _drift := 0.0
var _beam: Node3D
var _gulls: Array = []
var _fog: Array = []          # globi di nebbia dei lotti con un evento
var _flicker: Array = []      # finestre delle case disabitate che ogni tanto si accendono
var _noise := FastNoiseLite.new()
var _boats: Array = []
var _event_lights: Array = []
var _t := 0.0
var focus_point: Variant = null      # punto da inquadrare da vicino (prove)


func _ready() -> void:
	_noise.seed = 7
	_noise.frequency = 0.035
	_build_environment()
	_build_sea()
	_build_island()
	_build_road()
	_build_park()
	_build_lamps()
	_build_bridge()
	_build_lighthouse()
	_build_pier()
	_build_shore_details()
	for i in Vicinato.LOTS:
		_build_lot(i)
	_build_gulls()
	_build_cars()
	camera = Camera3D.new()
	camera.fov = 36.0
	camera.far = 600.0
	add_child(camera)
	camera.current = true
	_update_camera()


# --- ambiente ------------------------------------------------------------------

func _build_environment() -> void:
	var env := Environment.new()
	var sky := Sky.new()
	var sm := ProceduralSkyMaterial.new()
	sm.sky_top_color = Color("#27407e")
	sm.sky_horizon_color = Color("#f2a46a")
	sm.ground_horizon_color = Color("#c98a62")
	sm.ground_bottom_color = Color("#1a2a48")
	sm.sun_angle_max = 6.0
	sm.sun_curve = 0.3
	sky.sky_material = sm
	env.background_mode = Environment.BG_SKY
	env.sky = sky
	env.ambient_light_source = Environment.AMBIENT_SOURCE_SKY
	env.ambient_light_energy = 0.55
	env.tonemap_mode = Environment.TONE_MAPPER_FILMIC
	env.fog_enabled = true
	env.fog_light_color = Color("#d99a78")
	env.fog_density = 0.0007
	env.glow_enabled = true
	env.glow_intensity = 0.35
	env.tonemap_exposure = 0.95
	env.adjustment_enabled = true
	env.adjustment_saturation = 1.15
	env.adjustment_contrast = 1.08
	var we := WorldEnvironment.new()
	we.environment = env
	add_child(we)
	var sun := DirectionalLight3D.new()
	sun.light_color = Color("#ffb27a")
	sun.light_energy = 1.05
	sun.shadow_enabled = true
	sun.directional_shadow_max_distance = 260.0
	sun.rotation = Vector3(deg_to_rad(-22.0), deg_to_rad(-150.0), 0.0)
	add_child(sun)


func _build_sea() -> void:
	var sh := Shader.new()
	sh.code = """
shader_type spatial;
render_mode cull_disabled, specular_schlick_ggx;
uniform vec4 deep : source_color = vec4(0.04, 0.2, 0.45, 1.0);
uniform vec4 shallow : source_color = vec4(0.12, 0.6, 0.7, 1.0);
uniform vec4 foam : source_color = vec4(0.92, 0.95, 0.96, 1.0);
varying vec3 wp;
void vertex() {
	wp = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz;
	float t = TIME;
	VERTEX.y += sin(wp.x * 0.11 + t * 0.9) * 0.18 + cos(wp.z * 0.09 + t * 0.7) * 0.18 + sin((wp.x + wp.z) * 0.31 + t * 1.7) * 0.05;
}
void fragment() {
	float r = length(wp.xz);
	float near = smoothstep(88.0, 60.0, r);
	vec3 c = mix(deep.rgb, shallow.rgb, near);
	float ring = smoothstep(0.75, 1.0, sin(r * 1.6 - TIME * 1.3) * 0.5 + 0.5) * smoothstep(70.0, 62.0, r);
	float wave = smoothstep(0.92, 1.0, sin(wp.x * 0.7 + TIME * 0.8) * sin(wp.z * 0.6 - TIME * 0.6)) * 0.35;
	ALBEDO = mix(c, foam.rgb, clamp(ring * 0.55 + wave * 0.3, 0.0, 1.0));
	ROUGHNESS = 0.12;
	METALLIC = 0.0;
	SPECULAR = 0.35;
}
"""
	var mat := ShaderMaterial.new()
	mat.shader = sh
	var pm := PlaneMesh.new()
	pm.size = Vector2(700, 700)
	pm.subdivide_width = 140
	pm.subdivide_depth = 140
	var m := MeshInstance3D.new()
	m.mesh = pm
	m.material_override = mat
	m.position.y = 0.0
	add_child(m)


# --- l'isola --------------------------------------------------------------------

## Raggio della costa alla direzione a (irregolare, col promontorio del faro).
func _coast(a: float) -> float:
	var r := 62.0 + _noise.get_noise_2d(cos(a) * 40.0, sin(a) * 40.0) * 9.0
	var dl := angle_difference(a, LIGHTHOUSE_A)
	r += 13.0 * exp(-dl * dl / 0.05)        # il promontorio del faro
	var dp := angle_difference(a, PIER_A)
	r += 4.0 * exp(-dp * dp / 0.02)
	return r


func _height(x: float, z: float) -> float:
	var r := Vector2(x, z).length()
	var a := atan2(z, x)
	var c := _coast(a)
	var h: float
	if r < c - 7.0:
		h = GROUND + _noise.get_noise_2d(x * 3.0, z * 3.0) * 0.06
	elif r < c:
		h = lerpf(GROUND, 0.12, smoothstep(c - 7.0, c, r))
	else:
		h = lerpf(0.12, -3.0, smoothstep(c, c + 9.0, r))
	# scogliera rocciosa sotto il faro
	var dl := angle_difference(a, LIGHTHOUSE_A)
	if absf(dl) < 0.35 and r > 48.0:
		var k := (1.0 - absf(dl) / 0.35) * smoothstep(48.0, 60.0, r) * smoothstep(c + 4.0, c - 4.0, r)
		h += k * (3.5 + _noise.get_noise_2d(x * 6.0, z * 6.0) * 1.2)
	return h


func _ground_color(x: float, z: float, h: float) -> Color:
	var r := Vector2(x, z).length()
	var a := atan2(z, x)
	var c := _coast(a)
	var n := _noise.get_noise_2d(x * 4.0, z * 4.0)
	var dl := angle_difference(a, LIGHTHOUSE_A)
	if absf(dl) < 0.35 and r > 52.0 and h > 1.0:
		return Color("#7d7a72").lerp(Color("#5d5a54"), n * 0.5 + 0.5)          # roccia
	if h < 0.0:
		return Color("#c8b27a").darkened(clampf(-h * 0.25, 0.0, 0.6))         # sabbia sott'acqua
	if r > c - 6.0:
		return Color("#e6d29a").lerp(Color("#d4bd84"), n * 0.5 + 0.5)          # spiaggia
	var g := Color("#4e9a3a").lerp(Color("#3c8130"), n * 0.5 + 0.5)
	var dry := _noise.get_noise_2d(x * 1.2 + 50.0, z * 1.2)
	return g.lerp(Color("#7aa548"), clampf(dry, 0.0, 1.0) * 0.6)


func _build_island() -> void:
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	var half := 92.0
	var step := 1.25
	var n := int(half * 2.0 / step)
	var hs: Array = []
	for j in n + 1:
		var row: Array = []
		for i in n + 1:
			var x := -half + i * step
			var z := -half + j * step
			row.append(_height(x, z))
		hs.append(row)
	for j in n:
		for i in n:
			var x0 := -half + i * step
			var z0 := -half + j * step
			var q := [Vector3(x0, hs[j][i], z0), Vector3(x0 + step, hs[j][i + 1], z0), Vector3(x0 + step, hs[j + 1][i + 1], z0 + step), Vector3(x0, hs[j + 1][i], z0 + step)]
			if q[0].y < -2.5 and q[1].y < -2.5 and q[2].y < -2.5 and q[3].y < -2.5:
				continue
			for k in [0, 1, 2, 0, 2, 3]:
				var v: Vector3 = q[k]
				st.set_color(_ground_color(v.x, v.z, v.y))
				st.add_vertex(v)
	st.generate_normals()
	var m := MeshInstance3D.new()
	m.mesh = st.commit()
	var mat := StandardMaterial3D.new()
	mat.vertex_color_use_as_albedo = true
	mat.roughness = 0.95
	m.material_override = mat
	add_child(m)


# --- strada -----------------------------------------------------------------------

func _ring(r0: float, r1: float, y: float, col: Color, seg: int = 160, skip: Callable = Callable()) -> void:
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	for i in seg:
		var a0 := TAU * i / seg
		var a1 := TAU * (i + 1) / seg
		if skip.is_valid() and skip.call((a0 + a1) * 0.5):
			continue
		var p := [Vector3(cos(a0) * r0, y, sin(a0) * r0), Vector3(cos(a1) * r0, y, sin(a1) * r0), Vector3(cos(a1) * r1, y, sin(a1) * r1), Vector3(cos(a0) * r1, y, sin(a0) * r1)]
		for k in [0, 2, 1, 0, 3, 2]:
			st.set_normal(Vector3.UP)
			st.add_vertex(p[k])
	var m := MeshInstance3D.new()
	m.mesh = st.commit()
	var mat := StandardMaterial3D.new()
	mat.albedo_color = col
	mat.roughness = 0.9
	m.material_override = mat
	add_child(m)


func _build_road() -> void:
	var ri := ROAD_R - ROAD_W * 0.5
	var ro := ROAD_R + ROAD_W * 0.5
	_ring(ri - WALK_W, ri, GROUND + 0.16, Color("#c9c3b4"))                  # marciapiede interno
	_ring(ri - 0.15, ri, GROUND + 0.2, Color("#9a958a"))                      # cordolo
	_ring(ri, ro, GROUND + 0.08, Color("#45474d"))                            # asfalto
	_ring(ro, ro + 0.15, GROUND + 0.2, Color("#9a958a"))
	_ring(ro, ro + WALK_W, GROUND + 0.16, Color("#c9c3b4"), 160, func(a): return absf(angle_difference(a, 0.0)) < 0.11)
	# linea tratteggiata
	_ring(ROAD_R - 0.12, ROAD_R + 0.12, GROUND + 0.1, Color("#efe6bf"), 120, func(a): return int(a / TAU * 120.0) % 2 == 1)
	# vialetti dei lotti verso la strada
	for i in Vicinato.LOTS:
		var a := _lot_angle(i)
		var dir := Vector3(cos(a), 0, sin(a))
		var side := Vector3(-dir.z, 0, dir.x)
		var c := dir * (ro + WALK_W + (LOT_R - LOT_D * 0.5 - ro - WALK_W) * 0.5) - side * 3.2    # davanti al cancello
		var len := LOT_R - LOT_D * 0.5 - ro - WALK_W + 0.6
		_box(Vector3(len, 0.06, 3.0), c + Vector3(0, GROUND + 0.12, 0), Color("#8e8a82"), -a)


func _lot_angle(i: int) -> float:
	return deg_to_rad(18.0 + 36.0 * i)


# --- parco al centro ------------------------------------------------------------------

func _build_park() -> void:
	var inner := ROAD_R - ROAD_W * 0.5 - WALK_W
	# vialetti di ghiaia a croce e anello attorno alla fontana
	for k in 4:
		var a := k * PI * 0.5 + PI * 0.25
		var dir := Vector3(cos(a), 0, sin(a))
		_box(Vector3(inner - 6.0, 0.05, 2.4), dir * (6.0 + (inner - 6.0) * 0.5) + Vector3(0, GROUND + 0.05, 0), Color("#cdbb92"), -a)
	_ring(5.0, 7.5, GROUND + 0.06, Color("#cdbb92"), 48)
	# fontana
	_cyl(4.6, 4.8, 0.7, Vector3(0, GROUND + 0.35, 0), Color("#d8d2c0"), 24)
	var water := _cyl(4.2, 4.2, 0.1, Vector3(0, GROUND + 0.62, 0), Color("#5fb0d8"), 24)
	(water.material_override as StandardMaterial3D).metallic = 0.3
	(water.material_override as StandardMaterial3D).roughness = 0.1
	_cyl(0.6, 0.9, 2.2, Vector3(0, GROUND + 1.6, 0), Color("#d8d2c0"), 10)
	_cyl(1.6, 1.4, 0.3, Vector3(0, GROUND + 2.6, 0), Color("#d8d2c0"), 16)
	_sphere(0.5, Vector3(0, GROUND + 3.1, 0), Color("#8fd0f0"), 0.4)
	# panchine, aiuole, alberi
	for k in 8:
		var a := k * TAU / 8.0
		var p := Vector3(cos(a), 0, sin(a)) * 9.5
		if k % 2 == 0:
			_bench(p, a)
		else:
			_flowerbed(p, a)
	var rng := RandomNumberGenerator.new()
	rng.seed = 11
	for k in 26:
		var a := rng.randf() * TAU
		var r := rng.randf_range(11.0, inner - 2.0)
		var p := Vector3(cos(a) * r, GROUND, sin(a) * r)
		var nearest_path := INF
		for q in 4:
			nearest_path = minf(nearest_path, absf(angle_difference(a, q * PI * 0.5 + PI * 0.25)) * r)
		if nearest_path < 2.4:
			continue
		if rng.randf() < 0.65:
			_tree(p, rng.randf_range(0.8, 1.25), rng)
		else:
			_pine(p, rng.randf_range(0.8, 1.2))
	# chiosco della musica
	var g := Vector3(cos(deg_to_rad(200.0)), 0, sin(deg_to_rad(200.0))) * 16.0
	_cyl(3.2, 3.2, 0.5, g + Vector3(0, GROUND + 0.25, 0), Color("#e8e2d4"), 8)
	for k in 8:
		var a := k * TAU / 8.0
		_cyl(0.12, 0.12, 2.6, g + Vector3(cos(a) * 2.8, GROUND + 1.8, sin(a) * 2.8), Color("#f4f0e6"), 6)
	var roof := _cyl(0.2, 3.6, 1.4, g + Vector3(0, GROUND + 3.8, 0), Color("#b8322e"), 8)
	roof.rotation.y = PI / 8.0


func _bench(p: Vector3, a: float) -> void:
	var n := Node3D.new()
	n.position = p + Vector3(0, GROUND, 0)
	n.rotation.y = -a + PI * 0.5
	add_child(n)
	_box_in(n, Vector3(2.0, 0.1, 0.6), Vector3(0, 0.5, 0), Color("#8a5a32"))
	_box_in(n, Vector3(2.0, 0.5, 0.08), Vector3(0, 0.85, -0.28), Color("#8a5a32"))
	for sx in [-0.85, 0.85]:
		_box_in(n, Vector3(0.08, 0.5, 0.5), Vector3(sx, 0.25, 0), Color("#2b2b30"))


func _flowerbed(p: Vector3, a: float) -> void:
	var n := Node3D.new()
	n.position = p + Vector3(0, GROUND, 0)
	n.rotation.y = -a
	add_child(n)
	_box_in(n, Vector3(2.4, 0.3, 1.4), Vector3(0, 0.15, 0), Color("#6b4a2a"))
	var cols := [Color("#e84a5f"), Color("#ffd166"), Color("#f7f7f7"), Color("#b56bd6"), Color("#ff8c42")]
	for i in 14:
		var c: Color = cols[(i * 7 + int(a * 10.0)) % cols.size()]
		_sphere_in(n, 0.16, Vector3(-1.0 + (i % 7) * 0.33, 0.42, -0.35 + (i / 7) * 0.7), c)


# --- lampioni ---------------------------------------------------------------------------

func _build_lamps() -> void:
	var r := ROAD_R - ROAD_W * 0.5 - 1.0
	for k in 14:
		var a := k * TAU / 14.0 + 0.1
		var p := Vector3(cos(a) * r, GROUND + 0.16, sin(a) * r)
		var n := Node3D.new()
		n.position = p
		n.rotation.y = PI * 0.5 - a                # il braccio verso la strada
		n.scale = Vector3.ONE * 1.3
		add_child(n)
		var bm := StandardMaterial3D.new()
		bm.albedo_color = Color("#ffe2a0")
		bm.emission_enabled = true
		bm.emission = Color("#ffcf73")
		bm.emission_energy_multiplier = 3.0
		Lampione.build(n, bm)
		if k % 2 == 0:
			var l := OmniLight3D.new()
			l.light_color = Color("#ffd08a")
			l.light_energy = 1.6
			l.omni_range = 10.0
			l.position = Vector3(0, 3.0, 0.78)
			n.add_child(l)


# --- ponte, faro, pontile ------------------------------------------------------------------

func _build_bridge() -> void:
	var x0 := ROAD_R + ROAD_W * 0.5
	var x1 := 175.0
	var y := GROUND + 0.2
	var cx := (x0 + x1) * 0.5
	_box(Vector3(x1 - x0, 0.5, 7.0), Vector3(cx, y - 0.1, 0), Color("#7a7468"))
	_box(Vector3(x1 - x0, 0.06, 6.2), Vector3(cx, y + 0.18, 0), Color("#45474d"))
	for side in [-3.4, 3.4]:
		_box(Vector3(x1 - x0, 0.9, 0.25), Vector3(cx, y + 0.6, side), Color("#b9b3a4"))
	var x := 62.0
	while x < x1:
		_cyl(0.8, 1.0, 8.0, Vector3(x, y - 4.2, 0), Color("#6a645a"), 10)
		x += 14.0
	# cartello d'uscita
	_cyl(0.08, 0.08, 2.6, Vector3(x0 + 5.0, y + 1.3, -4.2), Color("#2b2f38"), 6)
	var lb := Label3D.new()
	lb.text = "Terraferma →"
	lb.no_depth_test = true
	lb.font_size = 64
	lb.pixel_size = 0.02
	lb.outline_size = 12
	lb.position = Vector3(x0 + 5.0, y + 2.8, -4.2)
	lb.billboard = BaseMaterial3D.BILLBOARD_ENABLED
	add_child(lb)


func _build_lighthouse() -> void:
	var r := _coast(LIGHTHOUSE_A) - 4.0
	var p := Vector3(cos(LIGHTHOUSE_A) * r, 0, sin(LIGHTHOUSE_A) * r)
	p.y = _height(p.x, p.z)
	var base := Node3D.new()
	base.position = p
	add_child(base)
	_cyl_in(base, 2.6, 3.0, 1.2, Vector3(0, 0.6, 0), Color("#d8d2c0"), 12)
	for k in 5:
		var col := Color("#f4f0e6") if k % 2 == 0 else Color("#c0302a")
		_cyl_in(base, 1.9 - k * 0.14, 2.05 - k * 0.14, 2.4, Vector3(0, 2.4 + k * 2.4, 0), col, 14)
	_cyl_in(base, 1.6, 1.6, 0.25, Vector3(0, 13.3, 0), Color("#2b2f38"), 14)
	var lamp := _sphere_in(base, 0.9, Vector3(0, 14.2, 0), Color("#fff2b0"))
	(lamp.material_override as StandardMaterial3D).emission_enabled = true
	(lamp.material_override as StandardMaterial3D).emission = Color("#fff2b0")
	(lamp.material_override as StandardMaterial3D).emission_energy_multiplier = 4.0
	var cap := _cyl_in(base, 0.1, 1.5, 1.2, Vector3(0, 15.4, 0), Color("#2b2f38"), 14)
	cap.name = "Cupola"
	# il fascio di luce che gira
	_beam = Node3D.new()
	_beam.position = Vector3(0, 14.2, 0)
	base.add_child(_beam)
	var beam := MeshInstance3D.new()
	var cm := CylinderMesh.new()
	cm.top_radius = 0.6
	cm.bottom_radius = 4.0
	cm.height = 46.0
	cm.radial_segments = 12
	beam.mesh = cm
	var bm := StandardMaterial3D.new()
	bm.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	bm.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	bm.albedo_color = Color(1.0, 0.95, 0.7, 0.13)
	bm.cull_mode = BaseMaterial3D.CULL_DISABLED
	beam.material_override = bm
	beam.rotation.z = PI * 0.5
	beam.position.x = 23.0
	_beam.add_child(beam)
	# casetta del guardiano
	_box_in(base, Vector3(3.2, 2.2, 2.6), Vector3(4.0, 1.1, 1.0), Color("#efe6d2"))
	var pr := _prism_in(base, Vector3(3.6, 1.2, 2.9), Vector3(4.0, 2.8, 1.0), Color("#7a3a2a"))
	pr.rotation.y = PI * 0.5


func _build_pier() -> void:
	var r0 := _coast(PIER_A) - 4.0
	var dir := Vector3(cos(PIER_A), 0, sin(PIER_A))
	var side := Vector3(-dir.z, 0, dir.x)
	var len := 20.0
	var c := dir * (r0 + len * 0.5)
	_box(Vector3(len, 0.3, 3.2), c + Vector3(0, 0.75, 0), Color("#8a6a48"), -PIER_A)
	var k := 0.0
	while k <= len:
		for s in [-1.4, 1.4]:
			_cyl(0.18, 0.18, 3.0, dir * (r0 + k) + side * s + Vector3(0, -0.6, 0), Color("#5a4632"), 6)
		k += 4.0
	for b in 3:
		var boat := Node3D.new()
		boat.position = dir * (r0 + 6.0 + b * 6.0) + side * (3.6 if b % 2 == 0 else -3.6)
		boat.rotation.y = -PIER_A
		add_child(boat)
		var hull_col: Color = [Color("#f4f0e6"), Color("#2f6db0"), Color("#c0302a")][b]
		_box_in(boat, Vector3(4.2, 0.7, 1.6), Vector3(0, 0.1, 0), hull_col)
		_prism_in(boat, Vector3(1.6, 0.7, 1.0), Vector3(2.4, 0.1, 0), hull_col).rotation = Vector3(0, PI * 0.5, PI * 0.5)
		_box_in(boat, Vector3(1.4, 0.8, 1.2), Vector3(-0.6, 0.8, 0), Color("#e8e2d4"))
		if b != 1:
			_cyl_in(boat, 0.06, 0.06, 4.0, Vector3(0.4, 2.4, 0), Color("#d8d2c0"), 6)
		_boats.append(boat)


func _build_shore_details() -> void:
	var rng := RandomNumberGenerator.new()
	rng.seed = 23
	for k in 70:
		var a := rng.randf() * TAU
		if absf(angle_difference(a, 0.0)) < 0.08:
			continue       # niente scogli sotto il ponte
		var r := _coast(a) + rng.randf_range(-2.0, 3.5)
		var p := Vector3(cos(a) * r, 0, sin(a) * r)
		p.y = _height(p.x, p.z) - 0.1
		var s := rng.randf_range(0.5, 1.6)
		var rock := _sphere(s, p, Color("#8a857a").lerp(Color("#6a665e"), rng.randf()))
		rock.scale = Vector3(1.3, rng.randf_range(0.5, 0.9), 1.0)
		rock.rotation.y = rng.randf() * TAU
	# palme e ombrelloni sulla spiaggia davanti
	for k in 7:
		var a := deg_to_rad(60.0 + k * 9.0)
		var r := _coast(a) - 4.0
		var p := Vector3(cos(a) * r, 0, sin(a) * r)
		p.y = _height(p.x, p.z)
		if k % 2 == 0:
			_palm(p, rng)
		else:
			_umbrella(p, [Color("#e84a5f"), Color("#ffd166"), Color("#3fa7d6")][k % 3])
	# alberi sparsi tra i lotti e la costa
	for k in 46:
		var a := rng.randf() * TAU
		var r := rng.randf_range(LOT_R + LOT_D * 0.5 + 1.5, _coast(a) - 7.0)
		if r <= LOT_R + LOT_D * 0.5 + 1.0 or absf(angle_difference(a, 0.0)) < 0.12:
			continue
		var p := Vector3(cos(a) * r, GROUND, sin(a) * r)
		if absf(angle_difference(a, LIGHTHOUSE_A)) < 0.3 and r > 50.0:
			continue
		if rng.randf() < 0.5:
			_pine(p, rng.randf_range(0.9, 1.4))
		else:
			_tree(p, rng.randf_range(0.9, 1.3), rng)


func _palm(p: Vector3, rng: RandomNumberGenerator) -> void:
	var n := Node3D.new()
	n.position = p
	n.rotation.y = rng.randf() * TAU
	add_child(n)
	for k in 6:
		var seg := _cyl_in(n, 0.22, 0.28, 1.0, Vector3(k * 0.12, 0.5 + k * 0.95, 0), Color("#8a6a48"), 6)
		seg.rotation.z = -0.12
	for k in 6:
		var a := k * TAU / 6.0
		var leaf := _box_in(n, Vector3(2.6, 0.06, 0.6), Vector3(0.7 + cos(a) * 1.2, 6.0, sin(a) * 1.2), Color("#3e8a34"))
		leaf.rotation = Vector3(0, -a, -0.35)


func _umbrella(p: Vector3, col: Color) -> void:
	_cyl(0.05, 0.05, 2.4, p + Vector3(0, 1.2, 0), Color("#f4f0e6"), 6)
	_cyl(0.05, 1.5, 0.5, p + Vector3(0, 2.4, 0), col, 10)
	_box(Vector3(1.8, 0.08, 0.8), p + Vector3(1.2, 0.1, 0.4), Color("#f4f0e6"))


func _build_gulls() -> void:
	for k in 5:
		var g := Node3D.new()
		add_child(g)
		var m := Color("#f4f4f4")
		for s in [-1.0, 1.0]:
			var w := _box_in(g, Vector3(0.9, 0.05, 0.25), Vector3(s * 0.4, 0, 0), m)
			w.rotation.z = s * 0.35
		g.set_meta("r", 50.0 + k * 9.0)
		g.set_meta("h", 18.0 + k * 3.0)
		g.set_meta("ph", k * 1.3)
		g.set_meta("sp", 0.12 + k * 0.02)
		_gulls.append(g)


var _cars: Array = []

func _build_cars() -> void:
	var cols := [Color("#c0302a"), Color("#2f6db0"), Color("#e8c26a"), Color("#f4f0e6"), Color("#3a7a4a")]
	for k in 5:
		var car := Node3D.new()
		add_child(car)
		var col: Color = cols[k]
		_box_in(car, Vector3(1.8, 0.7, 4.0), Vector3(0, 0.55, 0), col)
		_box_in(car, Vector3(1.6, 0.6, 2.0), Vector3(0, 1.15, 0.2), col.lightened(0.1))
		_box_in(car, Vector3(1.5, 0.45, 0.06), Vector3(0, 1.15, -0.82), Color("#9fd0f0"))
		for w in [Vector3(-0.9, 0.3, 1.3), Vector3(0.9, 0.3, 1.3), Vector3(-0.9, 0.3, -1.3), Vector3(0.9, 0.3, -1.3)]:
			var wh := _cyl_in(car, 0.32, 0.32, 0.25, w, Color("#1a1a1e"), 10)
			wh.rotation.z = PI * 0.5
		for hx in [-0.55, 0.55]:
			var hl := _sphere_in(car, 0.13, Vector3(hx, 0.6, -2.0), Color("#fff2c0"))
			(hl.material_override as StandardMaterial3D).emission_enabled = true
			(hl.material_override as StandardMaterial3D).emission = Color("#fff2c0")
			(hl.material_override as StandardMaterial3D).emission_energy_multiplier = 3.0
		car.set_meta("a", k * TAU / 5.0)
		car.set_meta("lane", 1.0 if k % 2 == 0 else -1.0)
		car.set_meta("sp", 0.07 if k % 2 == 0 else 0.062)      # stessa corsia, stessa velocità: niente tamponamenti
		_cars.append(car)


# --- lotti -------------------------------------------------------------------------

func _build_lot(i: int) -> void:
	var a := _lot_angle(i)
	var root := Node3D.new()
	root.position = Vector3(cos(a) * LOT_R, GROUND, sin(a) * LOT_R)
	root.rotation.y = PI * 0.5 - a         # -Z (il davanti della casa) verso la strada
	add_child(root)
	var area := Area3D.new()
	area.input_ray_pickable = true
	area.set_meta("lot", i)
	var cs := CollisionShape3D.new()
	var bs := BoxShape3D.new()
	bs.size = Vector3(LOT_W, 6.0, LOT_D)
	cs.shape = bs
	cs.position.y = 3.0
	area.add_child(cs)
	root.add_child(area)
	# il prato del lotto e la cornice per evidenziarlo
	_box_in(root, Vector3(LOT_W, 0.08, LOT_D), Vector3(0, 0.04, 0), Color("#57a443"))
	var frame := Node3D.new()
	root.add_child(frame)
	var fm := StandardMaterial3D.new()
	fm.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	fm.albedo_color = Color("#ffe066")
	for e in [[Vector3(LOT_W + 0.6, 0.25, 0.3), Vector3(0, 0.2, -LOT_D * 0.5)], [Vector3(LOT_W + 0.6, 0.25, 0.3), Vector3(0, 0.2, LOT_D * 0.5)],
			[Vector3(0.3, 0.25, LOT_D), Vector3(-LOT_W * 0.5, 0.2, 0)], [Vector3(0.3, 0.25, LOT_D), Vector3(LOT_W * 0.5, 0.2, 0)]]:
		var b := MeshInstance3D.new()
		b.mesh = MeshUtil.box(e[0])
		b.position = e[1]
		b.material_override = fm
		frame.add_child(b)
	frame.visible = false
	var content := Node3D.new()
	content.name = "Contenuto"
	root.add_child(content)
	lots.append({"node": root, "frame": frame, "frame_mat": fm, "area": area, "content": content, "angle": a})


## Ridisegna un lotto secondo la sua scheda nel quartiere.
func set_lot(i: int, l: Dictionary) -> void:
	var e: Dictionary = lots[i]
	var c: Node3D = e.content
	for ch in c.get_children():
		ch.queue_free()
	_flicker = _flicker.filter(func(f): return is_instance_valid(f.mat) and f.lot != i)
	_fog = _fog.filter(func(f): return is_instance_valid(f) and f.get_meta("lot", -1) != i)
	_event_lights = _event_lights.filter(func(f): return is_instance_valid(f) and f.get_meta("lot", -1) != i)
	var rng := RandomNumberGenerator.new()
	rng.seed = int(l.get("seed", i))
	var family := str(l.get("family", ""))
	var dead := bool(l.get("dead", false))
	var kind := str(l.get("kind", "vuoto"))
	var has_house := kind != "vuoto"
	# se c'è una casa vera (salvata, o la casetta iniziale), sull'isola si vede quella:
	# lo stesso lotto costruito, in miniatura
	var data: Dictionary = {}
	if kind == "casa" or family != "":
		data = Vicinato.read_lot(i)
	elif kind == "iniziale":
		data = Vicinato.starter_data
	if not data.is_empty():
		var holder := Node3D.new()
		holder.rotation.y = PI                 # la strada del lotto (lato sud) verso la strada dell'isola
		holder.scale = Vector3.ONE * MINI_SCALE
		c.add_child(holder)
		var mini := Miniatura.build(data, family != "" and not dead)
		mini.position = Vector3(-Lot.SIZE.x * 0.5, 0.06, -Lot.SIZE.y * 0.5)
		holder.add_child(mini)
		if family == "":
			_sale_sign(c, int(l.get("price", 0)), kind)
		if dead:
			_sign(c, "DISABITATA", Vector3(4.5, 0, -LOT_D * 0.5 + 1.0), Color("#1a1a1e"), Color("#cfcfd4"))
		_event_fx(c, l, i, rng, dead)
		return
	# staccionata, siepe, cassetta della posta
	_fence(c, rng, dead)
	_mailbox(c, Vector3(-2.2, 0, -LOT_D * 0.5 + 0.8), dead)
	if has_house:
		var value := int(l.get("summary", {}).get("house", 0)) if family != "" else int(l.get("price", 0))
		_house(c, rng, dead, value, i, family != "" and not dead)
	for k in rng.randi_range(2, 4):
		var p := Vector3(rng.randf_range(-6.5, 6.5), 0, rng.randf_range(1.5, 5.5))
		if has_house and absf(p.x) < 5.5 and p.z < 4.0:
			p.z = 5.0
		if dead:
			_dead_tree(c, p, rng)
		elif rng.randf() < 0.5:
			_tree_in(c, p, rng.randf_range(0.6, 0.9), rng)
		else:
			_sphere_in(c, rng.randf_range(0.6, 1.0), p + Vector3(0, 0.5, 0), Color("#3d8a33"))
	if has_house and not dead:
		_garden_extras(c, rng, int(l.get("summary", {}).get("house", l.get("price", 0))), family != "")
	if family == "":
		_sale_sign(c, int(l.get("price", 0)), kind)
	if dead:
		for k in 3:
			_gravestone(c, Vector3(3.0 + k * 1.3, 0, 4.6 - (k % 2) * 0.8))
		_sign(c, "DISABITATA", Vector3(4.5, 0, -LOT_D * 0.5 + 1.0), Color("#1a1a1e"), Color("#cfcfd4"))
	_event_fx(c, l, i, rng, dead)


func _event_fx(c: Node3D, l: Dictionary, i: int, rng: RandomNumberGenerator, dead: bool) -> void:
	if bool(l.get("event", false)) and not dead:
		for k in 7:
			var fog := _sphere_in(c, rng.randf_range(1.6, 2.6), Vector3(rng.randf_range(-6, 6), 1.0, rng.randf_range(-5, 5)), Color(0.72, 1.0, 0.8, 0.22))
			var fmat := fog.material_override as StandardMaterial3D
			fmat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
			fmat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
			fog.set_meta("lot", i)
			fog.set_meta("base", fog.position)
			fog.set_meta("ph", rng.randf() * TAU)
			_fog.append(fog)
		var gl := OmniLight3D.new()
		gl.light_color = Color("#7dffa8")
		gl.light_energy = 2.5
		gl.omni_range = 14.0
		gl.position = Vector3(0, 5, 0)
		gl.set_meta("lot", i)
		c.add_child(gl)
		_event_lights.append(gl)


## Il giardino di chi ci abita: vialetto di pietre, fioriere, e dietro casa
## piscina, altalena, stendino o orto (secondo la casa).
func _garden_extras(c: Node3D, rng: RandomNumberGenerator, value: int, lived: bool) -> void:
	for k in 4:
		_box_in(c, Vector3(1.0, 0.06, 0.7), Vector3(-0.6 + rng.randf_range(-0.1, 0.1), 0.06, -LOT_D * 0.5 + 0.9 + k * 0.85), Color("#b9b3a4"))
	var cols := [Color("#e84a5f"), Color("#ffd166"), Color("#f7f7f7"), Color("#b56bd6"), Color("#ff8c42")]
	for sx in [-5.5, 4.2]:
		_box_in(c, Vector3(2.6, 0.3, 0.6), Vector3(sx, 0.15, -1.8), Color("#7a5a3a"))
		for f in 6:
			_sphere_in(c, 0.18, Vector3(sx - 1.0 + f * 0.4, 0.42, -1.8), cols[rng.randi() % cols.size()])
	var back := Vector3(rng.randf_range(-4.0, 4.0), 0, 5.1)
	var pick := rng.randi() % 4
	if value > 20000:
		pick = 0
	match pick:
		0:      # piscina
			_box_in(c, Vector3(5.0, 0.2, 2.6), back + Vector3(0, 0.1, 0), Color("#f4f0e6"))
			var w := _box_in(c, Vector3(4.4, 0.06, 2.0), back + Vector3(0, 0.22, 0), Color("#3fb0e0"))
			(w.material_override as StandardMaterial3D).roughness = 0.1
			(w.material_override as StandardMaterial3D).metallic = 0.2
			_box_in(c, Vector3(1.8, 0.12, 0.6), back + Vector3(3.4, 0.25, 0), Color("#e84a5f"))
		1:      # altalena
			for sx in [-1.2, 1.2]:
				var leg := _box_in(c, Vector3(0.1, 2.4, 0.1), back + Vector3(sx, 1.15, 0), Color("#c0302a"))
				leg.rotation.x = 0.2
			_box_in(c, Vector3(2.6, 0.1, 0.1), back + Vector3(0, 2.3, 0), Color("#c0302a"))
			_box_in(c, Vector3(0.6, 0.06, 0.3), back + Vector3(0, 0.6, 0), Color("#f4c542"))
		2:      # stendino coi panni
			for sx in [-1.6, 1.6]:
				_box_in(c, Vector3(0.08, 1.8, 0.08), back + Vector3(sx, 0.9, 0), Color("#d8d2c0"))
			_box_in(c, Vector3(3.2, 0.03, 0.03), back + Vector3(0, 1.7, 0), Color("#f4f0e6"))
			for k in 4:
				_box_in(c, Vector3(0.5, 0.6, 0.03), back + Vector3(-1.1 + k * 0.7, 1.35, 0), cols[(k + rng.randi()) % cols.size()])
		3:      # orto
			for k in 3:
				_box_in(c, Vector3(3.0, 0.2, 0.7), back + Vector3(0, 0.1, -0.6 + k * 0.6), Color("#5a3e26"))
				for q in 5:
					_sphere_in(c, 0.2, back + Vector3(-1.2 + q * 0.6, 0.35, -0.6 + k * 0.6), Color("#4aa040"))
	if lived and rng.randf() < 0.6:
		# la macchina di famiglia sul vialetto
		var car := Node3D.new()
		car.position = Vector3(3.2, 0, -LOT_D * 0.5 + 2.0)
		c.add_child(car)
		var col: Color = [Color("#2f6db0"), Color("#c0302a"), Color("#3a3a40"), Color("#e8e2d4")][rng.randi() % 4]
		_box_in(car, Vector3(1.8, 0.7, 4.0), Vector3(0, 0.55, 0), col)
		_box_in(car, Vector3(1.6, 0.6, 2.0), Vector3(0, 1.15, 0.2), col.lightened(0.1))
		for w in [Vector3(-0.9, 0.3, 1.3), Vector3(0.9, 0.3, 1.3), Vector3(-0.9, 0.3, -1.3), Vector3(0.9, 0.3, -1.3)]:
			var wh := _cyl_in(car, 0.32, 0.32, 0.25, w, Color("#1a1a1e"), 10)
			wh.rotation.z = PI * 0.5


func _fence(c: Node3D, rng: RandomNumberGenerator, dead: bool) -> void:
	var col := Color("#5a554c") if dead else Color("#f4f0e6")
	var hw := LOT_W * 0.5 - 0.3
	var hd := LOT_D * 0.5 - 0.3
	var x := -hw
	while x <= hw:
		if absf(x - 3.2) > 1.8 and absf(x + 0.6) > 0.7 and not (dead and rng.randf() < 0.25):   # cancello del vialetto e del sentiero
			_box_in(c, Vector3(0.12, 0.8, 0.12), Vector3(x, 0.4, -hd), col)
		_box_in(c, Vector3(0.12, 0.8, 0.12), Vector3(x, 0.4, hd), col)
		x += 0.8
	var z := -hd
	while z <= hd:
		for sx in [-hw, hw]:
			if not (dead and rng.randf() < 0.25):
				_box_in(c, Vector3(0.12, 0.8, 0.12), Vector3(sx, 0.4, z), col)
		z += 0.8
	for zz in [-hd, hd]:
		_box_in(c, Vector3(LOT_W - 0.6, 0.08, 0.06), Vector3(0, 0.6, zz), col)
	for xx in [-hw, hw]:
		_box_in(c, Vector3(0.06, 0.08, LOT_D - 0.6), Vector3(xx, 0.6, 0), col)


func _mailbox(c: Node3D, p: Vector3, dead: bool) -> void:
	var col := Color("#555555") if dead else Color("#2c5fb8")
	_box_in(c, Vector3(0.2, 0.06, 0.2), p + Vector3(0, 0.03, 0), Color("#4a4a4e"))
	_box_in(c, Vector3(0.09, 0.98, 0.09), p + Vector3(0, 0.52, 0), Color("#6b4a2a"))
	_box_in(c, Vector3(0.3, 0.2, 0.5), p + Vector3(0, 1.13, 0), col)
	var top := _cyl_in(c, 0.15, 0.15, 0.5, p + Vector3(0, 1.23, 0), col, 12)
	top.rotation.x = PI * 0.5
	if not dead:
		_box_in(c, Vector3(0.02, 0.09, 0.14), p + Vector3(0.17, 1.36, -0.05), Color("#d63b3b"))


const WALLS := [Color("#efe6d2"), Color("#f2d9b5"), Color("#d6e4ec"), Color("#e8c9b8"), Color("#dfe8cf"), Color("#f4efe4"), Color("#e6d0e0")]
const ROOFS := [Color("#b8322e"), Color("#7a3a2a"), Color("#2f4a6b"), Color("#4d5a3a"), Color("#5a3a5a"), Color("#8a5a32"), Color("#3a3a40")]

func _house(c: Node3D, rng: RandomNumberGenerator, dead: bool, value: int, lot_i: int, lived: bool) -> void:
	var big := value > 22000
	var w := rng.randf_range(7.5, 9.5) + (1.5 if big else 0.0)
	var d := rng.randf_range(5.5, 6.5)
	var h := 2.8
	var floors := 2 if big or rng.randf() < 0.3 else 1
	var z0 := 0.8
	var wall: Color = Color("#4a4a50") if dead else WALLS[rng.randi() % WALLS.size()]
	var roof: Color = Color("#232327") if dead else ROOFS[rng.randi() % ROOFS.size()]
	_box_in(c, Vector3(w + 0.4, 0.3, d + 0.4), Vector3(0, 0.15, z0), Color("#a8a296"))
	_box_in(c, Vector3(w, h * floors, d), Vector3(0, 0.3 + h * floors * 0.5, z0), wall)
	var pr := _prism_in(c, Vector3(w + 0.6, 2.2, d + 0.8), Vector3(0, 0.3 + h * floors + 1.1, z0), roof)
	pr.rotation.y = PI * 0.5 if rng.randf() < 0.5 else 0.0
	if pr.rotation.y != 0.0:
		pr.scale = Vector3((d + 0.8) / (w + 0.6), 1.0, (w + 0.6) / (d + 0.8))
	_box_in(c, Vector3(0.7, 1.6, 0.7), Vector3(w * 0.28, 0.3 + h * floors + 1.2, z0 + 1.0), roof.darkened(0.2))   # comignolo
	# porta e portico
	var front := z0 - d * 0.5
	_box_in(c, Vector3(1.0, 2.0, 0.1), Vector3(-0.6 if floors == 1 else 0.0, 1.3, front - 0.05), Color("#1e1e22") if dead else Color("#6b4a2a"))
	if not dead:
		_box_in(c, Vector3(2.6, 0.12, 1.4), Vector3(-0.6 if floors == 1 else 0.0, 2.6, front - 0.7), roof)
		for sx in [-1.7, 0.5]:
			_box_in(c, Vector3(0.12, 2.3, 0.12), Vector3(sx + (0.0 if floors == 1 else 0.6), 1.45, front - 1.3), Color("#f4f0e6"))
	# finestre (accese al tramonto nelle case abitate)
	for fl in floors:
		for wx in [-w * 0.3, w * 0.3]:
			if fl == 0 and floors == 1 and wx < 0.0 and absf(wx + 0.6) < 1.2:
				continue
			var lit := lived and rng.randf() < 0.75
			var win := _box_in(c, Vector3(1.1, 1.0, 0.08), Vector3(wx, 1.5 + fl * h, front - 0.05), Color("#22262e") if dead or not lit else Color("#ffd27a"))
			if lit:
				var wm := win.material_override as StandardMaterial3D
				wm.emission_enabled = true
				wm.emission = Color("#ffc65a")
				wm.emission_energy_multiplier = 2.2
			elif dead:
				_flicker.append({"mat": win.material_override, "lot": lot_i, "next": rng.randf_range(6.0, 30.0), "on": false})
			_box_in(c, Vector3(1.3, 0.12, 0.16), Vector3(wx, 0.95 + fl * h, front - 0.1), wall.darkened(0.25))
	# garage per le case grandi
	if big:
		_box_in(c, Vector3(3.6, 2.6, 4.6), Vector3(w * 0.5 + 1.8, 1.6, z0 + 0.4), wall.darkened(0.08))
		_box_in(c, Vector3(2.8, 2.0, 0.08), Vector3(w * 0.5 + 1.8, 1.3, z0 - 1.9), Color("#d8d2c0"))


func _sale_sign(c: Node3D, price: int, kind: String) -> void:
	var p := Vector3(-4.5, 0, -LOT_D * 0.5 + 1.6)
	_box_in(c, Vector3(0.18, 3.2, 0.18), p + Vector3(-1.3, 1.6, 0), Color("#6b4a2a"))
	_box_in(c, Vector3(0.18, 3.2, 0.18), p + Vector3(1.3, 1.6, 0), Color("#6b4a2a"))
	_box_in(c, Vector3(3.4, 1.8, 0.12), p + Vector3(0, 2.4, 0), Color("#fbfaf2"))
	_box_in(c, Vector3(3.4, 0.3, 0.14), p + Vector3(0, 3.15, 0), Color("#b8322e"))
	# la scritta guarda sempre la telecamera, così si legge da ogni lato
	var lb := Label3D.new()
	lb.text = "IN VENDITA\n%s" % Game.format_money(price)
	lb.font_size = 72
	lb.pixel_size = 0.021
	lb.modulate = Color("#b8322e")
	lb.outline_modulate = Color("#fbfaf2")
	lb.outline_size = 18
	lb.billboard = BaseMaterial3D.BILLBOARD_ENABLED
	lb.no_depth_test = true
	lb.render_priority = 2
	lb.position = p + Vector3(0, 4.6, 0)
	c.add_child(lb)
	if kind == "vuoto":
		# picchetti col nastro bianco e rosso: lotto da costruire
		var pts := [Vector3(-3.5, 0, -0.5), Vector3(3.5, 0, -0.5), Vector3(3.5, 0, 4.5), Vector3(-3.5, 0, 4.5)]
		for q in pts:
			_box_in(c, Vector3(0.12, 0.9, 0.12), q + Vector3(0, 0.45, 0), Color("#d98c2b"))
		for k in 4:
			var a: Vector3 = pts[k]
			var b: Vector3 = pts[(k + 1) % 4]
			var tape := _box_in(c, Vector3(a.distance_to(b), 0.08, 0.03), (a + b) * 0.5 + Vector3(0, 0.75, 0), Color("#e8e2d4") if k % 2 == 0 else Color("#c0302a"))
			tape.rotation.y = -atan2(b.z - a.z, b.x - a.x)
		# un mucchietto di terra e una cassetta degli attrezzi
		var mound := _sphere_in(c, 1.0, Vector3(5.0, 0.0, 3.5), Color("#7a5a3a"))
		mound.scale = Vector3(1.4, 0.5, 1.0)


func _sign(c: Node3D, text: String, p: Vector3, bg: Color, fg: Color) -> void:
	_box_in(c, Vector3(0.14, 1.8, 0.14), p + Vector3(0, 0.9, 0), Color("#3a3028"))
	_box_in(c, Vector3(2.4, 0.7, 0.1), p + Vector3(0, 1.7, 0), bg)
	var lb := Label3D.new()
	lb.text = text
	lb.font_size = 48
	lb.pixel_size = 0.012
	lb.modulate = fg
	lb.outline_size = 0
	lb.position = p + Vector3(0, 1.7, -0.07)
	lb.rotation.y = PI
	c.add_child(lb)


func _gravestone(c: Node3D, p: Vector3) -> void:
	_box_in(c, Vector3(0.7, 0.8, 0.2), p + Vector3(0, 0.4, 0), Color("#9a9aa0"))
	var top := _cyl_in(c, 0.35, 0.35, 0.2, p + Vector3(0, 0.8, 0), Color("#9a9aa0"), 10)
	top.rotation.x = PI * 0.5
	_box_in(c, Vector3(0.9, 0.08, 1.4), p + Vector3(0, 0.04, 0.8), Color("#4a3a2a"))


func _dead_tree(c: Node3D, p: Vector3, rng: RandomNumberGenerator) -> void:
	_cyl_in(c, 0.12, 0.25, 3.2, p + Vector3(0, 1.6, 0), Color("#3a3028"), 6)
	for k in 4:
		var b := _cyl_in(c, 0.04, 0.09, 1.4, p + Vector3(0, 2.2 + k * 0.4, 0), Color("#3a3028"), 5)
		b.rotation = Vector3(rng.randf_range(-0.9, 0.9), rng.randf() * TAU, rng.randf_range(0.6, 1.1))


# --- alberi ------------------------------------------------------------------------

func _tree(p: Vector3, s: float, rng: RandomNumberGenerator) -> void:
	var n := Node3D.new()
	n.position = p
	add_child(n)
	_tree_in(n, Vector3.ZERO, s, rng)


func _tree_in(c: Node3D, p: Vector3, s: float, rng: RandomNumberGenerator) -> void:
	_cyl_in(c, 0.18 * s, 0.28 * s, 2.4 * s, p + Vector3(0, 1.2 * s, 0), Color("#6b4a2a"), 6)
	var g := Color("#3d8a33").lerp(Color("#5aa84a"), rng.randf())
	_sphere_in(c, 1.5 * s, p + Vector3(0, 3.0 * s, 0), g)
	_sphere_in(c, 1.1 * s, p + Vector3(0.8 * s, 3.6 * s, 0.3 * s), g.lightened(0.08))
	_sphere_in(c, 1.0 * s, p + Vector3(-0.7 * s, 3.4 * s, -0.4 * s), g.darkened(0.08))


func _pine(p: Vector3, s: float) -> void:
	_cyl(0.15 * s, 0.22 * s, 1.4 * s, p + Vector3(0, 0.7 * s, 0), Color("#5a4632"), 6)
	for k in 3:
		_cyl(0.05, (1.6 - k * 0.4) * s, 1.8 * s, p + Vector3(0, (1.8 + k * 1.1) * s, 0), Color("#2f6b34").lightened(k * 0.05), 8)


# --- mattoncini -----------------------------------------------------------------------

func _mat(col: Color, emission: float = 0.0) -> StandardMaterial3D:
	var m := StandardMaterial3D.new()
	m.albedo_color = col
	m.roughness = 0.85
	if emission > 0.0:
		m.emission_enabled = true
		m.emission = col
		m.emission_energy_multiplier = emission
	return m


func _mesh_in(parent: Node3D, mesh: Mesh, p: Vector3, col: Color, emission: float = 0.0) -> MeshInstance3D:
	var m := MeshInstance3D.new()
	m.mesh = mesh
	m.position = p
	m.material_override = _mat(col, emission)
	parent.add_child(m)
	return m


func _box(size: Vector3, p: Vector3, col: Color, yaw: float = 0.0) -> MeshInstance3D:
	var m := _mesh_in(self, MeshUtil.box(size), p, col)
	m.rotation.y = yaw
	return m


func _box_in(parent: Node3D, size: Vector3, p: Vector3, col: Color) -> MeshInstance3D:
	return _mesh_in(parent, MeshUtil.box(size), p, col)


func _cyl(top: float, bottom: float, h: float, p: Vector3, col: Color, seg: int = 12) -> MeshInstance3D:
	return _cyl_in(self, top, bottom, h, p, col, seg)


func _cyl_in(parent: Node3D, top: float, bottom: float, h: float, p: Vector3, col: Color, seg: int = 12) -> MeshInstance3D:
	var cm := CylinderMesh.new()
	cm.top_radius = top
	cm.bottom_radius = bottom
	cm.height = h
	cm.radial_segments = seg
	cm.rings = 1
	return _mesh_in(parent, cm, p, col)


func _sphere(r: float, p: Vector3, col: Color, emission: float = 0.0) -> MeshInstance3D:
	var sm := SphereMesh.new()
	sm.radius = r
	sm.height = r * 2.0
	sm.radial_segments = 10
	sm.rings = 6
	return _mesh_in(self, sm, p, col, emission)


func _sphere_in(parent: Node3D, r: float, p: Vector3, col: Color) -> MeshInstance3D:
	var sm := SphereMesh.new()
	sm.radius = r
	sm.height = r * 2.0
	sm.radial_segments = 10
	sm.rings = 6
	return _mesh_in(parent, sm, p, col)


func _prism_in(parent: Node3D, size: Vector3, p: Vector3, col: Color) -> MeshInstance3D:
	var pm := PrismMesh.new()
	pm.size = size
	return _mesh_in(parent, pm, p, col)


# --- telecamera, evidenziazione, animazioni ---------------------------------------------

func _update_camera() -> void:
	var y := _yaw + sin(_drift) * 0.08
	var dir := Vector3(sin(y) * cos(_pitch), sin(_pitch), cos(y) * cos(_pitch))
	var target: Vector3 = focus_point if focus_point != null else Vector3(sin(y), 0, cos(y)) * 16.0
	camera.position = dir * _dist + target
	camera.look_at(target, Vector3.UP)


func rotate_view(d: float) -> void:
	_yaw_t += d


func zoom(d: float) -> void:
	_dist_t = clampf(_dist_t + d, 70.0, 200.0)


## Colore della cornice di un lotto ("" = nascosta).
func highlight(i: int, col: Variant) -> void:
	if i < 0 or i >= lots.size():
		return
	var e: Dictionary = lots[i]
	e.frame.visible = col != null
	if col != null:
		(e.frame_mat as StandardMaterial3D).albedo_color = col


## Il lotto sotto il punto dello schermo (in coordinate della vista), o -1.
func pick(screen: Vector2) -> int:
	if camera == null or not is_inside_tree():
		return -1
	var from := camera.project_ray_origin(screen)
	var to := from + camera.project_ray_normal(screen) * 500.0
	var q := PhysicsRayQueryParameters3D.create(from, to)
	q.collide_with_areas = true
	q.collide_with_bodies = false
	var hit := get_world_3d().direct_space_state.intersect_ray(q)
	if hit.is_empty() or not hit.collider.has_meta("lot"):
		return -1
	return int(hit.collider.get_meta("lot"))


## Punto dello schermo sopra il centro di un lotto (per le schede).
func lot_screen_pos(i: int) -> Vector2:
	if i < 0 or i >= lots.size():
		return Vector2.ZERO
	return camera.unproject_position((lots[i].node as Node3D).global_position + Vector3(0, 6, 0))


func _process(dt: float) -> void:
	_t += dt
	_drift += dt * 0.08
	_yaw = lerp_angle(_yaw, _yaw_t, minf(1.0, dt * 4.0))
	_dist = lerpf(_dist, _dist_t, minf(1.0, dt * 4.0))
	_update_camera()
	if _beam:
		_beam.rotation.y += dt * 0.7
	for g in _gulls:
		var r: float = g.get_meta("r")
		var a: float = _t * float(g.get_meta("sp")) + float(g.get_meta("ph"))
		g.position = Vector3(cos(a) * r, float(g.get_meta("h")) + sin(_t * 1.3 + a) * 1.2, sin(a) * r)
		g.rotation.y = -a
		for w in g.get_children():
			w.rotation.z = signf(w.position.x) * (0.35 + sin(_t * 6.0 + a) * 0.3)
	for car in _cars:
		var lane: float = car.get_meta("lane")
		var a: float = float(car.get_meta("a")) + _t * float(car.get_meta("sp")) * lane
		var r := ROAD_R + lane * 1.7
		car.position = Vector3(cos(a) * r, GROUND + 0.08, sin(a) * r)
		car.rotation.y = -a + (PI if lane > 0.0 else 0.0)
	for b in _boats:
		b.position.y = sin(_t * 1.1 + b.position.x) * 0.15
		b.rotation.z = sin(_t * 0.9 + b.position.z) * 0.04
	for f in _fog:
		if is_instance_valid(f):
			var ph: float = f.get_meta("ph")
			f.position = (f.get_meta("base") as Vector3) + Vector3(sin(_t * 0.4 + ph) * 1.2, sin(_t * 0.7 + ph) * 0.3, cos(_t * 0.3 + ph) * 1.0)
	for l in _event_lights:
		if is_instance_valid(l):
			l.light_energy = 2.0 + sin(_t * 3.0) * 0.8 + (randf() * 1.5 if randf() < 0.03 else 0.0)
	# di notte, in una casa disabitata, una finestra ogni tanto si accende da sola
	for f in _flicker:
		f.next -= dt
		if f.next <= 0.0:
			f.on = not f.on
			var m: StandardMaterial3D = f.mat
			m.emission_enabled = f.on
			m.albedo_color = Color("#ffd27a") if f.on else Color("#22262e")
			m.emission = Color("#ffb84a")
			m.emission_energy_multiplier = 2.5
			f.next = randf_range(2.0, 5.0) if f.on else randf_range(15.0, 40.0)
