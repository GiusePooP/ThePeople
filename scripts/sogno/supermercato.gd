class_name Supermercato
extends RefCounted
## L'arredo del supermercato del sogno: casse, frigo, frutta, bancali, congelatori,
## espositori, cartelli delle corsie. Tutto a blocchi colorati (stile PS1).
## Usato sia dal sogno sia dallo strumento che calcola la navigazione, quindi è
## deterministico (stesso seme, stessi oggetti negli stessi posti).

## Il capannone: muri a x -79.5..-24.3; davanti (ingresso) z ~ 5, il retro col
## magazzino chiuso da una paratia a z ~ -82.
const HALL_X := Vector2(-78.6, -25.4)
const HALL_Z := Vector2(-81.6, 4.0)
const FLOOR_Y := 0.75
const CATEGORIES := ["Pasta e riso", "Bevande", "Biscotti", "Conserve", "Detersivi", "Igiene", "Snack", "Caffè", "Colazione", "Surgelati", "Animali", "Casa"]


static func _box(st: SurfaceTool, center: Vector3, size: Vector3, col: Color, rot_y: float = 0.0) -> void:
	var h := size * 0.5
	var b := Basis(Vector3.UP, rot_y)
	var c := [Vector3(-h.x, -h.y, -h.z), Vector3(h.x, -h.y, -h.z), Vector3(h.x, h.y, -h.z), Vector3(-h.x, h.y, -h.z),
		Vector3(-h.x, -h.y, h.z), Vector3(h.x, -h.y, h.z), Vector3(h.x, h.y, h.z), Vector3(-h.x, h.y, h.z)]
	var faces := [[0, 3, 2, 1], [4, 5, 6, 7], [0, 1, 5, 4], [2, 3, 7, 6], [1, 2, 6, 5], [0, 4, 7, 3]]
	for f in faces:
		var p := [center + b * c[f[0]], center + b * c[f[1]], center + b * c[f[2]], center + b * c[f[3]]]
		var n: Vector3 = (p[1] - p[0]).cross(p[2] - p[0]).normalized()
		var shade := 0.62 + 0.38 * maxf(0.0, n.y) + 0.12 * absf(n.x)
		var cc := Color(col.r * shade, col.g * shade, col.b * shade)
		for k in [0, 1, 2, 0, 2, 3]:
			st.set_color(cc)
			st.set_normal(n)
			st.add_vertex(p[k])


static func _solid(body: StaticBody3D, center: Vector3, size: Vector3, rot_y: float = 0.0) -> void:
	var cs := CollisionShape3D.new()
	var bs := BoxShape3D.new()
	bs.size = size
	cs.shape = bs
	cs.transform = Transform3D(Basis(Vector3.UP, rot_y), center)
	body.add_child(cs)


static func _label(parent: Node3D, text: String, pos: Vector3, size: int, col: Color, rot_y: float = 0.0, billboard: bool = false) -> void:
	var l := Label3D.new()
	l.text = text
	l.font_size = size
	l.pixel_size = 0.01
	l.modulate = col
	l.outline_size = 6
	l.outline_modulate = Color(0, 0, 0, 0.8)
	l.position = pos
	l.rotation.y = rot_y
	l.double_sided = false     # le scritte a due facce hanno due etichette, una per lato
	if billboard:
		l.billboard = BaseMaterial3D.BILLBOARD_FIXED_Y
	l.texture_filter = BaseMaterial3D.TEXTURE_FILTER_NEAREST
	parent.add_child(l)


## Costruisce l'arredo sotto `parent`. shelves: Array di [Transform3D, AABB] degli scaffali
## (per trovare le corsie). dark: varianti cupe (merce a terra, frigo spenti).
static func build(parent: Node3D, shelves: Array, dark: bool, labels: bool = true) -> StaticBody3D:
	var rnd := RandomNumberGenerator.new()
	rnd.seed = 2026
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	var glow := SurfaceTool.new()      # vetri dei frigo, insegne luminose, neon
	glow.begin(Mesh.PRIMITIVE_TRIANGLES)
	var body := StaticBody3D.new()
	body.name = "Arredo"
	body.collision_layer = 1
	parent.add_child(body)
	var y := FLOOR_Y
	# --- casse, in fila vicino all'ingresso ---
	var cz := -4.0
	var n := 0
	var x := -75.5
	while x < -57.0:
		n += 1
		_box(st, Vector3(x, y + 0.45, cz), Vector3(0.9, 0.9, 3.2), Color("#d8d4cc"))
		_box(st, Vector3(x, y + 0.91, cz + 0.3), Vector3(0.6, 0.02, 2.2), Color("#26262a"))
		_box(st, Vector3(x + 0.25, y + 1.05, cz - 1.2), Vector3(0.35, 0.3, 0.35), Color("#3a3c42"))
		_box(st, Vector3(x + 0.25, y + 1.35, cz - 1.25), Vector3(0.3, 0.22, 0.04), Color("#1a2030"))
		_box(st, Vector3(x + 1.0, y + 0.5, cz - 1.0), Vector3(0.45, 0.06, 0.45), Color("#7a1f1f"))
		_box(st, Vector3(x + 1.0, y + 0.25, cz - 1.0), Vector3(0.06, 0.5, 0.06), Color("#555"))
		_box(st, Vector3(x - 0.3, y + 1.6, cz + 1.4), Vector3(0.05, 3.2, 0.05), Color("#888"))
		_box(glow, Vector3(x - 0.3, y + 3.3, cz + 1.4), Vector3(0.5, 0.5, 0.08), Color("#ffe9a0") if not dark else Color("#553320"))
		_solid(body, Vector3(x, y + 0.5, cz), Vector3(0.9, 1.0, 3.2))
		if labels:
			_label(parent, str(n), Vector3(x - 0.3, y + 3.3, cz + 1.46), 48, Color("#202020"))
			_label(parent, str(n), Vector3(x - 0.3, y + 3.3, cz + 1.34), 48, Color("#202020"), PI)
		x += 4.4
	# --- banchi frigo lungo il muro ovest ---
	var z := -79.0
	while z < -10.0:
		var c := Vector3(HALL_X.x + 0.6, y + 1.05, z)
		_box(st, c, Vector3(1.1, 2.1, 2.3), Color("#e6e6e2"))
		_box(glow, c + Vector3(0.56, 0.05, 0), Vector3(0.02, 1.7, 2.1), Color("#bfe6f0") if not dark or rnd.randf() < 0.4 else Color("#203035"))
		for lv in 4:
			for k in 6:
				var col := Color.from_hsv(rnd.randf(), rnd.randf_range(0.3, 0.7), rnd.randf_range(0.5, 0.9))
				_box(st, c + Vector3(0.25, -0.75 + lv * 0.45, -0.95 + k * 0.38), Vector3(0.3, 0.28, 0.3), col)
		_box(glow, c + Vector3(0.2, 1.1, 0), Vector3(0.8, 0.1, 2.3), Color("#f4f8ff") if not dark else Color("#30343a"))
		_solid(body, c, Vector3(1.1, 2.1, 2.3))
		z += 2.4
	if labels:
		_label(parent, "LATTE · FORMAGGI · SALUMI", Vector3(HALL_X.x + 1.6, y + 3.2, -52.0), 72, Color("#e8f0ff"), PI * 0.5)
	# --- frutta e verdura: cassette inclinate ---
	z = -76.0
	while z < -14.0:
		var c := Vector3(HALL_X.x + 4.6, y + 0.45, z)
		_box(st, c, Vector3(1.6, 0.9, 2.6), Color("#7a5a36"))
		var fruit: Color = [Color("#d23a2a"), Color("#f2a623"), Color("#6aa83a"), Color("#e8d44a"), Color("#8a3a6a"), Color("#c8742a")].pick_random()
		for i in 14:
			_box(st, c + Vector3(rnd.randf_range(-0.6, 0.6), 0.5 + rnd.randf() * 0.12, rnd.randf_range(-1.1, 1.1)), Vector3(0.16, 0.14, 0.16), fruit * rnd.randf_range(0.8, 1.1))
		_solid(body, c, Vector3(1.6, 0.9, 2.6))
		z += 4.0
	if labels:
		_label(parent, "FRUTTA E VERDURA", Vector3(HALL_X.x + 4.6, y + 3.6, -52.0), 72, Color("#bfe88a"), PI * 0.5)
	# --- isole al centro della zona libera (ovest) e in fondo: bancali, congelatori, promozioni ---
	var spots: Array = []
	z = -74.0
	while z < -12.0:
		spots.append(Vector3(-66.0, 0, z))
		spots.append(Vector3(-60.0, 0, z + 3.0))
		z += 7.0
	for xx in [-50.0, -44.0, -38.0, -32.0]:
		spots.append(Vector3(xx, 0, -64.0))
		spots.append(Vector3(xx + 2.5, 0, -73.0))
	var i2 := 0
	for sp in spots:
		i2 += 1
		match i2 % 3:
			0:
				var c := Vector3(sp.x, y + 0.45, sp.z)
				_box(st, c, Vector3(2.4, 0.9, 1.0), Color("#e8e8e4"))
				_box(glow, c + Vector3(0, 0.46, 0), Vector3(2.3, 0.02, 0.9), Color("#cfeaf2") if not dark else Color("#2a3438"))
				_solid(body, c, Vector3(2.4, 0.9, 1.0))
			1:
				var c := Vector3(sp.x, y + 0.07, sp.z)
				_box(st, c, Vector3(1.2, 0.14, 1.0), Color("#9a7a4a"))
				var layers := rnd.randi_range(3, 5)
				for ly in layers:
					for px in 2:
						for pz in 2:
							_box(st, c + Vector3(-0.28 + px * 0.56, 0.3 + ly * 0.34, -0.24 + pz * 0.48), Vector3(0.52, 0.32, 0.44), Color("#7fb0d8"))
				_solid(body, c + Vector3(0, layers * 0.17 + 0.1, 0), Vector3(1.2, layers * 0.34 + 0.2, 1.0))
			_:
				var c := Vector3(sp.x, y + 0.5, sp.z)
				_box(st, c, Vector3(1.4, 1.0, 1.4), Color("#c8282a"))
				for ii in 9:
					_box(st, c + Vector3(-0.45 + (ii % 3) * 0.45, 0.62, -0.45 + (ii / 3) * 0.45), Vector3(0.36, 0.24, 0.36), Color.from_hsv(rnd.randf(), 0.5, 0.85))
				_solid(body, c + Vector3(0, 0.2, 0), Vector3(1.4, 1.4, 1.4))
				if labels:
					_label(parent, "OFFERTA", c + Vector3(0, 1.5, 0), 40, Color("#fff2a0"), 0.0, true)
	if labels:
		_label(parent, "SOTTOCOSTO", Vector3(-62.0, y + 4.2, HALL_Z.x + 0.3), 110, Color("#ff4a3a"))
		_label(parent, "OFFERTE -50%", Vector3(-40.0, y + 4.2, HALL_Z.x + 0.3), 110, Color("#ffd23a"))
		_label(parent, "CASSE", Vector3(-66.0, y + 4.0, -4.0), 90, Color("#e8f0ff"))
		_label(parent, "CASSE", Vector3(-66.0, y + 4.0, -4.0), 90, Color("#e8f0ff"), PI)
	# --- corsie: cartelli appesi ed espositori in testa alle corsie ---
	var cols := {}
	for sh in shelves:
		var xf: Transform3D = sh[0]
		var key := int(round(xf.origin.x))
		if not cols.has(key):
			cols[key] = [INF, -INF]
		cols[key][0] = minf(cols[key][0], xf.origin.z)
		cols[key][1] = maxf(cols[key][1], xf.origin.z)
	var xs := cols.keys()
	xs.sort()
	var aisle := 0
	for k in range(xs.size() - 1):
		var gap: float = float(xs[k + 1]) - float(xs[k])
		if gap < 2.5 or gap > 9.0:
			continue
		aisle += 1
		var ax: float = (float(xs[k]) + float(xs[k + 1])) * 0.5
		var front: float = maxf(cols[xs[k]][1], cols[xs[k + 1]][1]) + 3.2
		var mid: float = (minf(cols[xs[k]][0], cols[xs[k + 1]][0]) + front) * 0.5
		# cartello appeso a metà corsia
		_box(st, Vector3(ax, y + 5.6, mid), Vector3(0.03, 1.6, 0.03), Color("#777"))
		_box(glow, Vector3(ax, y + 4.6, mid), Vector3(2.4, 0.7, 0.06), Color("#2a62b8") if not dark else Color("#1a2238"))
		if labels:
			var cat: String = CATEGORIES[(aisle - 1) % CATEGORIES.size()]
			_label(parent, "%d  %s" % [aisle, cat], Vector3(ax, y + 4.6, mid + 0.05), 40, Color.WHITE)
			_label(parent, "%d  %s" % [aisle, cat], Vector3(ax, y + 4.6, mid - 0.05), 40, Color.WHITE, PI)
		# espositore in testa alla corsia, con l'offerta
		if front < HALL_Z.y - 6.0:
			var ec := Vector3(ax, y + 0.5, front)
			_box(st, ec, Vector3(1.2, 1.0, 0.8), Color("#c8282a"))
			for ii in 6:
				_box(st, ec + Vector3(-0.4 + (ii % 3) * 0.4, 0.62 + (ii / 3) * 0.26, 0), Vector3(0.34, 0.24, 0.5), Color.from_hsv(rnd.randf(), 0.5, 0.85))
			_solid(body, ec + Vector3(0, 0.2, 0), Vector3(1.2, 1.4, 0.8))
			if labels:
				_label(parent, "OFFERTA", ec + Vector3(0, 1.45, 0.42), 36, Color("#fff2a0"), 0.0, true)
	# --- neon a soffitto, file lungo il capannone ---
	for nx in [-68.0, -59.0, -50.0, -41.0, -32.0]:
		var zz := -78.0
		while zz < 2.0:
			var on := not dark or rnd.randf() < 0.3
			_box(glow, Vector3(nx, 9.2, zz), Vector3(0.18, 0.08, 2.6), Color("#f4f8ff") if on else Color("#3a3c40"))
			zz += 6.0
	# --- varianti cupe: merce a terra, un cartello caduto ---
	if dark:
		for k in 160:
			var p := Vector3(rnd.randf_range(HALL_X.x + 6, HALL_X.y - 4), y + 0.08, rnd.randf_range(HALL_Z.x + 2, HALL_Z.y - 6))
			_box(st, p, Vector3(0.3, 0.16, 0.22), Color.from_hsv(rnd.randf(), 0.4, rnd.randf_range(0.4, 0.8)), rnd.randf() * TAU)
	var mi := MeshInstance3D.new()
	mi.name = "ArredoMesh"
	mi.mesh = st.commit()
	var m := StandardMaterial3D.new()
	m.vertex_color_use_as_albedo = true
	m.roughness = 0.85
	mi.material_override = m
	parent.add_child(mi)
	var gm := MeshInstance3D.new()
	gm.name = "ArredoLuci"
	gm.mesh = glow.commit()
	var g := StandardMaterial3D.new()
	g.vertex_color_use_as_albedo = true
	g.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	gm.material_override = g
	gm.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	parent.add_child(gm)
	return body
