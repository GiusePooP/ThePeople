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
		var n: Vector3 = (b * ((c[f[0]] + c[f[2]]) * 0.5)).normalized()   # verso l'esterno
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


const CLOTH := [Color("#2a3a5a"), Color("#c8282a"), Color("#e8e4dc"), Color("#1a1a1c"), Color("#7a8a4a"), Color("#d8a03a"), Color("#8a5a9a"), Color("#4a8ab8"), Color("#c87a8a"), Color("#6a4a36"), Color("#b8b8b0")]


## Un'appenderia dritta: barra su due piedi e vestiti appesi (larghi in x, sottili in z).
static func _rack(st: SurfaceTool, body: StaticBody3D, c: Vector3, length: float, rot: float, rnd: RandomNumberGenerator, long_items: bool) -> void:
	var b := Basis(Vector3.UP, rot)
	var metal := Color("#9aa0a6")
	for e in [-0.5, 0.5]:
		_box(st, c + b * Vector3(e * length, 0.75, 0), Vector3(0.04, 1.5, 0.04), metal, rot)
		_box(st, c + b * Vector3(e * length, 0.02, 0), Vector3(0.06, 0.04, 0.5), metal, rot)
	_box(st, c + b * Vector3(0, 1.5, 0), Vector3(length, 0.03, 0.03), metal, rot)
	var palette := [CLOTH.pick_random(), CLOTH.pick_random(), CLOTH.pick_random()]
	var k := -length * 0.5 + 0.06
	while k < length * 0.5 - 0.05:
		var col: Color = palette[rnd.randi() % 3] * rnd.randf_range(0.85, 1.1)
		var hgt := rnd.randf_range(0.9, 1.15) if long_items else rnd.randf_range(0.6, 0.75)
		_box(st, c + b * Vector3(k, 1.47 - hgt * 0.5, 0), Vector3(0.035, hgt, 0.46), col, rot)
		k += rnd.randf_range(0.045, 0.07)
	_solid(body, c + Vector3(0, 0.8, 0), Vector3(length if absf(sin(rot)) < 0.5 else 0.5, 1.6, 0.5 if absf(sin(rot)) < 0.5 else length))


## Appenderia tonda: i vestiti girano intorno a un palo.
static func _round_rack(st: SurfaceTool, body: StaticBody3D, c: Vector3, rnd: RandomNumberGenerator) -> void:
	_box(st, c + Vector3(0, 0.7, 0), Vector3(0.05, 1.4, 0.05), Color("#9aa0a6"))
	_box(st, c + Vector3(0, 0.02, 0), Vector3(0.7, 0.04, 0.7), Color("#9aa0a6"))
	var col: Color = CLOTH.pick_random()
	for i in 30:
		var a := TAU * i / 30.0
		var p := c + Vector3(cos(a) * 0.55, 0.95, sin(a) * 0.55)
		_box(st, p, Vector3(0.42, 0.75, 0.035), col * rnd.randf_range(0.8, 1.1), -a)
	_solid(body, c + Vector3(0, 0.8, 0), Vector3(1.3, 1.6, 1.3))


## Tavolo con le maglie piegate a pile.
static func _table(st: SurfaceTool, body: StaticBody3D, c: Vector3, rnd: RandomNumberGenerator) -> void:
	_box(st, c + Vector3(0, 0.72, 0), Vector3(2.0, 0.06, 1.0), Color("#c8b48a"))
	for ex in [-0.92, 0.92]:
		for ez in [-0.42, 0.42]:
			_box(st, c + Vector3(ex, 0.36, ez), Vector3(0.06, 0.72, 0.06), Color("#8a7a5a"))
	for px in 4:
		for pz in 2:
			var col: Color = CLOTH.pick_random()
			var n := rnd.randi_range(2, 6)
			for k in n:
				_box(st, c + Vector3(-0.72 + px * 0.48, 0.78 + k * 0.05, -0.22 + pz * 0.44), Vector3(0.4, 0.045, 0.36), col * (0.9 + 0.1 * (k % 2)))
	_solid(body, c + Vector3(0, 0.5, 0), Vector3(2.0, 1.0, 1.0))


## Manichino: busto, testa liscia, piedistallo, vestito.
static func _mannequin(st: SurfaceTool, body: StaticBody3D, c: Vector3, rot: float) -> void:
	var skin := Color("#e8e0d4")
	var col: Color = CLOTH.pick_random()
	_box(st, c + Vector3(0, 0.03, 0), Vector3(0.4, 0.06, 0.4), Color("#444"))
	_box(st, c + Vector3(0, 0.45, 0), Vector3(0.04, 0.8, 0.04), Color("#777"))
	_box(st, c + Vector3(0, 1.2, 0), Vector3(0.38, 0.6, 0.22), col, rot)
	_box(st, c + Vector3(0, 0.75, 0), Vector3(0.34, 0.4, 0.2), col.darkened(0.3), rot)
	_box(st, c + Vector3(0, 1.62, 0), Vector3(0.1, 0.12, 0.1), skin, rot)
	_box(st, c + Vector3(0, 1.8, 0), Vector3(0.2, 0.24, 0.22), skin, rot)
	_solid(body, c + Vector3(0, 0.9, 0), Vector3(0.45, 1.8, 0.45))


static func _clothes(st: SurfaceTool, glow: SurfaceTool, body: StaticBody3D, parent: Node3D, rnd: RandomNumberGenerator, dark: bool, labels: bool) -> void:
	var y := FLOOR_Y
	var west := HALL_X.x
	# appendiere lungo il muro ovest (cappotti e vestiti lunghi)
	var z := -74.0
	while z < 1.0:
		_rack(st, body, Vector3(west + 0.6, y, z), 2.6, PI * 0.5, rnd, true)
		z += 2.9
	# scaffali bassi per le scarpe, all'inizio della zona
	for i in 4:
		var c := Vector3(west + 3.0 + i * 2.2, y, 1.6)
		for lv in 3:
			_box(st, c + Vector3(0, 0.15 + lv * 0.3, 0), Vector3(2.0, 0.04, 0.5), Color("#d8d4cc"))
			var kx := -0.85
			while kx < 0.85:
				var col: Color = CLOTH.pick_random()
				_box(st, c + Vector3(kx, 0.22 + lv * 0.3, -0.05), Vector3(0.1, 0.1, 0.26), col)
				_box(st, c + Vector3(kx + 0.12, 0.22 + lv * 0.3, -0.05), Vector3(0.1, 0.1, 0.26), col)
				kx += 0.32
		_box(st, c + Vector3(0, 0.5, 0.22), Vector3(2.0, 1.0, 0.04), Color("#bfb8aa"))
		_solid(body, c + Vector3(0, 0.5, 0), Vector3(2.0, 1.0, 0.5))
	# file di appendiere dritte, tonde, tavoli e manichini in mezzo
	var rowx := [west + 4.6, west + 9.2, west + 13.8, west + 18.4]
	var zz := -70.0
	var r := 0
	while zz < -4.0:
		for xi in rowx.size():
			var c := Vector3(rowx[xi] + rnd.randf_range(-0.3, 0.3), y, zz + rnd.randf_range(-0.4, 0.4))
			match (r + xi) % 4:
				0:
					_rack(st, body, c, 2.4, 0.0, rnd, false)
				1:
					_round_rack(st, body, c, rnd)
				2:
					_table(st, body, c, rnd)
				3:
					_rack(st, body, c + Vector3(0, 0, -0.6), 2.0, 0.0, rnd, rnd.randf() < 0.5)
					_mannequin(st, body, c + Vector3(-1.4, 0, 0.8), rnd.randf_range(-0.6, 0.6))
		zz += 4.6
		r += 1
	# camerini nell'angolo in fondo: pareti, tenda, specchio, panchetta
	for i in 6:
		var c := Vector3(west + 1.4 + i * 1.8, y, HALL_Z.x + 1.2)
		_box(st, c + Vector3(-0.85, 1.1, 0), Vector3(0.06, 2.2, 1.8), Color("#e0d8c8"))
		_box(st, c + Vector3(0, 1.1, -0.88), Vector3(1.7, 2.2, 0.06), Color("#e0d8c8"))
		_box(glow, c + Vector3(0, 1.2, -0.84), Vector3(0.5, 1.4, 0.02), Color("#d8e4ec") if not dark else Color("#2a3038"))
		_box(st, c + Vector3(0.55, 0.25, -0.5), Vector3(0.5, 0.06, 0.4), Color("#6a4a36"))
		# tenda tirata a metà (alcune chiuse)
		var closed := rnd.randf() < 0.4
		_box(st, c + Vector3(-0.4 if not closed else 0.0, 1.15, 0.88), Vector3(0.8 if not closed else 1.7, 2.0, 0.04), Color("#8a2a3a"))
		_box(st, c + Vector3(0, 2.2, 0.88), Vector3(1.8, 0.04, 0.04), Color("#888"))
		_solid(body, c + Vector3(-0.85, 1.1, 0), Vector3(0.06, 2.2, 1.8))
		_solid(body, c + Vector3(0, 1.1, -0.88), Vector3(1.7, 2.2, 0.06))
		if closed:
			_solid(body, c + Vector3(0, 1.1, 0.88), Vector3(1.7, 2.2, 0.06))
	_box(st, Vector3(west + 1.4 + 6 * 1.8 - 0.85, y + 1.1, HALL_Z.x + 1.2), Vector3(0.06, 2.2, 1.8), Color("#e0d8c8"))
	if labels:
		_label(parent, "CAMERINI", Vector3(west + 6.0, y + 2.9, HALL_Z.x + 2.2), 64, Color("#f4e8d0"))
		_label(parent, "ABBIGLIAMENTO", Vector3(west + 11.0, y + 5.0, -36.0), 110, Color("#f4e8d0"), 0.0, true)
		_label(parent, "DONNA", Vector3(west + 1.6, y + 3.0, -55.0), 80, Color("#f4c0d0"), PI * 0.5)
		_label(parent, "UOMO", Vector3(west + 1.6, y + 3.0, -30.0), 80, Color("#b8d4f4"), PI * 0.5)
		_label(parent, "BAMBINI", Vector3(west + 1.6, y + 3.0, -10.0), 80, Color("#f4e0a0"), PI * 0.5)
		_label(parent, "SALDI -70%", Vector3(west + 11.0, y + 4.2, -66.0), 90, Color("#ff4a3a"), 0.0, true)
		_label(parent, "SCARPE", Vector3(west + 8.5, y + 2.2, 2.0), 60, Color("#f4e8d0"), PI)


## Costruisce l'arredo sotto `parent`. shelves: Array di [Transform3D, AABB] degli scaffali
## (per trovare le corsie). dark: varianti cupe (merce a terra, frigo spenti).
static var checkouts: Array = []


static func build(parent: Node3D, shelves: Array, dark: bool, labels: bool = true) -> StaticBody3D:
	checkouts = []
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
	# --- casse: tre, nell'atrio davanti agli scaffali, vicino all'ingresso principale ---
	for i in 3:
		var x := -37.5 + i * 4.6
		var cz := 12.5
		_box(st, Vector3(x, y + 0.45, cz), Vector3(0.9, 0.9, 3.4), Color("#d8d4cc"))
		_box(st, Vector3(x, y + 0.91, cz - 0.3), Vector3(0.6, 0.02, 2.4), Color("#26262a"))
		_box(st, Vector3(x + 0.25, y + 1.05, cz + 1.3), Vector3(0.35, 0.3, 0.35), Color("#3a3c42"))
		_box(st, Vector3(x + 0.25, y + 1.35, cz + 1.35), Vector3(0.3, 0.22, 0.04), Color("#1a2030"))
		_box(st, Vector3(x + 1.0, y + 0.5, cz + 1.0), Vector3(0.45, 0.06, 0.45), Color("#7a1f1f"))
		_box(st, Vector3(x + 1.0, y + 0.25, cz + 1.0), Vector3(0.06, 0.5, 0.06), Color("#555"))
		_box(st, Vector3(x - 0.3, y + 1.6, cz - 1.5), Vector3(0.05, 3.2, 0.05), Color("#888"))
		_box(glow, Vector3(x - 0.3, y + 3.3, cz - 1.5), Vector3(0.5, 0.5, 0.08), Color("#ffe9a0") if not dark else Color("#553320"))
		_solid(body, Vector3(x, y + 0.5, cz), Vector3(0.9, 1.0, 3.4))
		if labels:
			_label(parent, str(i + 1), Vector3(x - 0.3, y + 3.3, cz - 1.44), 48, Color("#202020"))
			_label(parent, str(i + 1), Vector3(x - 0.3, y + 3.3, cz - 1.56), 48, Color("#202020"), PI)
		checkouts.append(Vector3(x, y + 1.0, cz))
	if labels:
		_label(parent, "CASSE", Vector3(-33.0, y + 4.4, 9.0), 90, Color("#e8f0ff"), PI)
	# --- alimentari, in fondo: frigo lungo la paratia, frutta, congelatori, bancali ---
	var x2 := -53.0
	while x2 < -27.0:
		var c := Vector3(x2, y + 1.05, HALL_Z.x + 0.6)
		_box(st, c, Vector3(2.3, 2.1, 1.1), Color("#e6e6e2"))
		_box(glow, c + Vector3(0, 0.05, 0.56), Vector3(2.1, 1.7, 0.02), Color("#bfe6f0") if not dark or rnd.randf() < 0.4 else Color("#203035"))
		for lv in 4:
			for k in 6:
				var col := Color.from_hsv(rnd.randf(), rnd.randf_range(0.3, 0.7), rnd.randf_range(0.5, 0.9))
				_box(st, c + Vector3(-0.95 + k * 0.38, -0.75 + lv * 0.45, 0.25), Vector3(0.3, 0.28, 0.3), col)
		_box(glow, c + Vector3(0, 1.1, 0.2), Vector3(2.3, 0.1, 0.8), Color("#f4f8ff") if not dark else Color("#30343a"))
		_solid(body, c, Vector3(2.3, 2.1, 1.1))
		x2 += 2.4
	if labels:
		_label(parent, "LATTE · FORMAGGI · SALUMI", Vector3(-40.0, y + 3.4, HALL_Z.x + 1.3), 80, Color("#e8f0ff"))
		_label(parent, "FRUTTA E VERDURA", Vector3(-40.0, y + 3.4, -62.0), 72, Color("#bfe88a"), 0.0, true)
	var zrow := -66.0
	for xx in [-51.0, -46.5, -42.0, -37.5, -33.0]:
		var c := Vector3(xx, y + 0.45, zrow)
		_box(st, c, Vector3(2.6, 0.9, 1.6), Color("#7a5a36"))
		var fruit: Color = [Color("#d23a2a"), Color("#f2a623"), Color("#6aa83a"), Color("#e8d44a"), Color("#8a3a6a"), Color("#c8742a")].pick_random()
		for i in 18:
			_box(st, c + Vector3(rnd.randf_range(-1.1, 1.1), 0.5 + rnd.randf() * 0.12, rnd.randf_range(-0.6, 0.6)), Vector3(0.16, 0.14, 0.16), fruit * rnd.randf_range(0.8, 1.1))
		_solid(body, c, Vector3(2.6, 0.9, 1.6))
	for xx in [-50.0, -44.0, -38.0, -32.0]:
		var c := Vector3(xx, y + 0.45, -73.5)
		_box(st, c, Vector3(2.4, 0.9, 1.0), Color("#e8e8e4"))
		_box(glow, c + Vector3(0, 0.46, 0), Vector3(2.3, 0.02, 0.9), Color("#cfeaf2") if not dark else Color("#2a3438"))
		_solid(body, c, Vector3(2.4, 0.9, 1.0))
	for xx in [-47.0, -41.0, -35.0, -29.0]:
		var c := Vector3(xx, y + 0.07, -59.0)
		_box(st, c, Vector3(1.2, 0.14, 1.0), Color("#9a7a4a"))
		var layers := rnd.randi_range(3, 5)
		for ly in layers:
			for px in 2:
				for pz in 2:
					_box(st, c + Vector3(-0.28 + px * 0.56, 0.3 + ly * 0.34, -0.24 + pz * 0.48), Vector3(0.52, 0.32, 0.44), Color("#7fb0d8"))
		_solid(body, c + Vector3(0, layers * 0.17 + 0.1, 0), Vector3(1.2, layers * 0.34 + 0.2, 1.0))
	if labels:
		_label(parent, "SOTTOCOSTO", Vector3(-30.0, y + 4.2, HALL_Z.x + 1.3), 100, Color("#ff4a3a"))
	# --- zona ovest: abbigliamento ---
	_clothes(st, glow, body, parent, rnd, dark, labels)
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
	m.cull_mode = BaseMaterial3D.CULL_DISABLED
	mi.material_override = m
	parent.add_child(mi)
	var gm := MeshInstance3D.new()
	gm.name = "ArredoLuci"
	gm.mesh = glow.commit()
	var g := StandardMaterial3D.new()
	g.vertex_color_use_as_albedo = true
	g.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	g.cull_mode = BaseMaterial3D.CULL_DISABLED
	gm.material_override = g
	gm.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	parent.add_child(gm)
	return body
