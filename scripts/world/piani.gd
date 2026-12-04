class_name Piani
extends Node3D
## Piani della casa: scantinato (-1), piano terra (0, il lotto principale) e due
## piani di sopra (1, 2). Ogni piano è un Lot a sé, alzato di LEVEL_H: muri,
## pavimenti, oggetti e percorsi suoi. Le scale (un oggetto del piano di sotto)
## collegano un piano a quello sopra: il Sim ci arriva davanti, sale e sbuca nella
## cella dietro l'ultimo gradino.
##
## Vista: si guarda un piano alla volta (quelli sopra spariscono, quelli sotto
## restano coi muri alti); sopra l'ultimo piano c'è la vista "tetto", con i tetti
## automatici che seguono i muri esterni (a due falde, a padiglione o piano).

const MIN_LEVEL := -1
const MAX_LEVEL := 2
const ROOF_VIEW := 3
const TILE_COLORS := [Color("#a8473a"), Color("#4a4f5a"), Color("#4f6a46"), Color("#6a4a32"), Color("#8a2a24"), Color("#b8a27a")]
const ROOF_TYPES := ["due", "padiglione", "piano"]

signal view_changed(level: int)

var levels: Dictionary = {}       # int -> Lot
var view: int = 0
var wall_mode := "cut"            # muri del piano guardato (quelli sotto restano alti)
var roof := {"tipo": "due", "pendenza": 32.0, "colore": 0, "colmo": 0}
var _roof_root: Node3D
var _roof_dirty := true
var _roof_mat: ShaderMaterial
var _syncing := false


func setup(ground: Lot) -> void:
	levels[0] = ground
	for l in [MIN_LEVEL, 1, 2]:
		var lt := Lot.new()
		lt.name = "Piano%d" % l
		lt.level = l
		get_parent().add_child(lt)
		levels[l] = lt
	for l in levels:
		levels[l].changed.connect(_on_changed)
	_roof_root = Node3D.new()
	_roof_root.name = "Tetti"
	add_child(_roof_root)
	_roof_mat = Ps1.vertex_colored()
	_roof_mat.set_shader_parameter("depth_pull", 0.002)
	set_view.call_deferred(0)


func lot(l: int) -> Lot:
	return levels.get(clampi(l, MIN_LEVEL, MAX_LEVEL), levels[0])


func active_lot() -> Lot:
	return lot(mini(view, MAX_LEVEL))


func all_furniture() -> Array:
	var out: Array = []
	for l in levels:
		out.append_array(levels[l].furniture)
	return out


## Il piano a cui appartiene un nodo (mobile, piatto, libro...).
static func lot_of(n: Node) -> Lot:
	var p := n
	while p != null and not p is Lot:
		p = p.get_parent()
	return p as Lot


## Celle da cui usare un oggetto, sul suo piano.
static func access(f: Furniture) -> Array:
	var l := lot_of(f)
	return l.access_cells_for(f) if l else []


# --- scale -----------------------------------------------------------------------

## Cella davanti al primo gradino (sul piano delle scale).
static func stairs_bottom(f: Furniture) -> Vector2i:
	var p := f.world_point(Vector3(0, 0, 2.0))
	return Vector2i(floori(p.x), floori(p.z))


## Cella dove si arriva, al piano di sopra (dietro l'ultimo gradino).
static func stairs_top(f: Furniture) -> Vector2i:
	var p := f.world_point(Vector3(0, 0, -2.0))
	return Vector2i(floori(p.x), floori(p.z))


## Sequenza di scale per andare da un piano all'altro: [[scale, +1/-1], ...]
## (vuota se non c'è un modo di arrivarci).
func route(from: Lot, to: Lot) -> Array:
	if from == null or to == null or from == to:
		return []
	var out: Array = []
	var l := from.level
	var cur_cell := Vector2i(-99, -99)
	while l != to.level:
		var up := to.level > l
		var lower: Lot = lot(l if up else l - 1)
		var upper: Lot = lot(lower.level + 1)
		var best: Furniture = null
		var bd := INF
		for f in lower.furniture:
			if not f.def.get("stairs", false):
				continue
			if not upper.is_walkable(stairs_top(f)) or lower.access_cells_for(f).is_empty():
				continue
			var d := 0.0 if cur_cell.x < -50 else Vector2(cur_cell).distance_to(Vector2(stairs_bottom(f) if up else stairs_top(f)))
			if d < bd:
				bd = d
				best = f
		if best == null:
			return []
		out.append([best, 1 if up else -1])
		cur_cell = stairs_top(best) if up else stairs_bottom(best)
		l += 1 if up else -1
	return out


# --- vista -------------------------------------------------------------------------

func view_label() -> String:
	match view:
		-1:
			return "Scantinato"
		0:
			return "Piano terra"
		ROOF_VIEW:
			return "Tetto"
	return "%d° piano" % view


func step_view(d: int) -> void:
	set_view(clampi(view + d, MIN_LEVEL, ROOF_VIEW))


func set_view(v: int) -> void:
	view = clampi(v, MIN_LEVEL, ROOF_VIEW)
	var act := mini(view, MAX_LEVEL)
	for l in levels:
		var lt: Lot = levels[l]
		if not is_instance_valid(lt) or not lt.is_inside_tree():
			continue
		var shown: bool = (l == -1) if view < 0 else (l >= 0 and l <= act)
		lt.set_shown(shown, l == act)
		var wm := wall_mode if (l == act and view != ROOF_VIEW) else "up"
		if lt.wall_mode != wm:
			lt.set_wall_mode(wm)
	# i Sim del piano terra stanno nel lotto principale: in cantina si nascondono con lui
	if _roof_dirty:
		_build_roofs()
	_roof_root.visible = view == ROOF_VIEW
	view_changed.emit(view)


# --- aggiornamenti ------------------------------------------------------------------

func _on_changed() -> void:
	if _syncing:
		return
	_syncing = true
	_sync_holes()
	_roof_dirty = true
	if view == ROOF_VIEW:
		_build_roofs.call_deferred()
	var act := mini(view, MAX_LEVEL)
	for l in levels:
		var lt: Lot = levels[l]
		if is_instance_valid(lt) and lt.is_inside_tree() and lt.visible:
			Lot.set_pickable(lt, l == act)
	_syncing = false


## La tromba delle scale: sopra le scale il pavimento del piano di sopra si apre.
func _sync_holes() -> void:
	for l in range(MIN_LEVEL + 1, MAX_LEVEL + 1):
		var upper: Lot = levels[l]
		var lower: Lot = levels[l - 1]
		var h := {}
		for f in lower.furniture:
			if f.def.get("stairs", false):
				for c in f.cells():
					h[c] = true
		if h.hash() != upper.holes.hash() or h.size() != upper.holes.size():
			upper.holes = h
			if upper.is_inside_tree():
				upper._rebuild_floors()
			upper.version += 1
			upper._nav_dirty = true


# --- tetti ---------------------------------------------------------------------------

func set_roof(key: String, value) -> void:
	roof[key] = value
	_roof_dirty = true
	_build_roofs()


func _build_roofs() -> void:
	_roof_dirty = false
	if _roof_root == null:
		return
	for c in _roof_root.get_children():
		c.queue_free()
	for l in range(0, MAX_LEVEL + 1):
		var lt: Lot = levels[l]
		if not is_instance_valid(lt):
			continue
		var above: Lot = levels.get(l + 1, null)
		var outside := lt.room_of(Lot.STOP_CELL)
		var region := {}
		for c in lt.floors:
			if lt.holes.has(c):
				continue
			if lt.room_of(c) == outside:
				continue
			if above and above.floors.has(c):
				continue
			region[c] = true
		if region.is_empty():
			continue
		var mi := MeshInstance3D.new()
		mi.mesh = _roof_mesh(region, lt)
		mi.material_override = _roof_mat
		mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF   # (a doppia faccia si farebbe ombra da solo, a strisce)
		mi.position.y = l * Lot.LEVEL_H + Lot.WALL_H
		_roof_root.add_child(mi)


func _run(region: Dictionary, c: Vector2i, d: Vector2i) -> int:
	var n := 0
	var p := c
	while region.has(p):
		n += 1
		p += d
	return n


## Distanza dalla gronda di un vertice (x, z) lungo z e lungo x.
func _dz(region: Dictionary, x: int, z: int) -> int:
	var best := 0
	for cx in [x - 1, x]:
		best = maxi(best, mini(_run(region, Vector2i(cx, z), Vector2i(0, 1)), _run(region, Vector2i(cx, z - 1), Vector2i(0, -1))))
	return best


func _dx(region: Dictionary, x: int, z: int) -> int:
	var best := 0
	for cz in [z - 1, z]:
		best = maxi(best, mini(_run(region, Vector2i(x, cz), Vector2i(1, 0)), _run(region, Vector2i(x - 1, cz), Vector2i(-1, 0))))
	return best


func _corner_h(region: Dictionary, x: int, z: int) -> float:
	var k := tan(deg_to_rad(float(roof.pendenza)))
	match str(roof.tipo):
		"piano":
			return 0.0
		"padiglione":
			return mini(_dx(region, x, z), _dz(region, x, z)) * k
	return (_dz(region, x, z) if int(roof.colmo) == 0 else _dx(region, x, z)) * k


func _roof_mesh(region: Dictionary, lt: Lot) -> ArrayMesh:
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	var col: Color = TILE_COLORS[clampi(int(roof.colore), 0, TILE_COLORS.size() - 1)]
	var flat := str(roof.tipo) == "piano"
	var hc := {}
	for c in region:
		for d in [Vector2i(0, 0), Vector2i(1, 0), Vector2i(0, 1), Vector2i(1, 1)]:
			var v: Vector2i = c + d
			if not hc.has(v):
				hc[v] = 0.12 if flat else _corner_h(region, v.x, v.y)
	var lift := 0.05
	for c in region:
		var p00 := Vector3(c.x, hc[c] + lift, c.y)
		var p10 := Vector3(c.x + 1, hc[c + Vector2i(1, 0)] + lift, c.y)
		var p01 := Vector3(c.x, hc[c + Vector2i(0, 1)] + lift, c.y + 1)
		var p11 := Vector3(c.x + 1, hc[c + Vector2i(1, 1)] + lift, c.y + 1)
		# tegole a file: righe un po' più scure
		var row := int(floor((p00.y + p11.y) * 2.0))
		var cc := col.darkened(0.08 if row % 2 == 0 else 0.0) if not flat else Color("#8a8a86")
		var tris: Array
		if absf(p00.y - p11.y) >= absf(p10.y - p01.y):
			tris = [[p00, p10, p11], [p00, p11, p01]]
		else:
			tris = [[p00, p10, p01], [p10, p11, p01]]
		for t in tris:
			_tri(st, t[0], t[1], t[2], cc)   # il materiale è a doppia faccia
	# gronde, timpani e parapetti sui bordi
	var wall_col: Color = Catalog.WALL_COLORS[0]
	if not lt.walls.is_empty():
		wall_col = Catalog.WALL_COLORS[clampi(int(lt.walls.values()[0].color), 0, Catalog.WALL_COLORS.size() - 1)]
	for c in region:
		for d in [Vector2i(1, 0), Vector2i(-1, 0), Vector2i(0, 1), Vector2i(0, -1)]:
			if region.has(c + d):
				continue
			var a: Vector2i
			var b: Vector2i
			match d:
				Vector2i(1, 0):
					a = c + Vector2i(1, 1)
					b = c + Vector2i(1, 0)
				Vector2i(-1, 0):
					a = c
					b = c + Vector2i(0, 1)
				Vector2i(0, 1):
					a = c + Vector2i(0, 1)
					b = c + Vector2i(1, 1)
				_:
					a = c + Vector2i(1, 0)
					b = c
			var ha: float = hc[a] + lift
			var hb: float = hc[b] + lift
			var pa := Vector3(a.x, ha, a.y)
			var pb := Vector3(b.x, hb, b.y)
			var out := Vector3(d.x, 0, d.y)
			if flat:
				# parapetto basso
				_quad(st, Vector3(a.x, 0.0, a.y), Vector3(b.x, 0.0, b.y), pb + Vector3(0, 0.3, 0), pa + Vector3(0, 0.3, 0), Color("#9a9690"))
				_quad(st, pa + Vector3(0, 0.3, 0), pb + Vector3(0, 0.3, 0), pb + Vector3(0, 0.3, 0) - out * 0.12, pa + Vector3(0, 0.3, 0) - out * 0.12, Color("#b0aca4"))
				continue
			if ha > lift + 0.01 or hb > lift + 0.01:
				# timpano: il muro chiude il triangolo sotto la falda
				_quad(st, Vector3(a.x, 0.0, a.y), Vector3(b.x, 0.0, b.y), pb, pa, wall_col)
			# sporgenza della gronda
			var drop := Vector3(0, -0.16, 0)
			_quad(st, pa, pb, pb + out * 0.35 + drop, pa + out * 0.35 + drop, col.darkened(0.2))
	return st.commit()


func _tri(st: SurfaceTool, a: Vector3, b: Vector3, c: Vector3, col: Color) -> void:
	var n := (b - a).cross(c - a).normalized()
	if n.y < -0.01:
		n = -n   # doppia faccia: la normale guarda sempre verso il cielo
	for v in [a, b, c]:
		st.set_color(col)
		st.set_normal(n)
		st.set_uv(Vector2(v.x + v.y, v.z) * 0.5)
		st.add_vertex(v)


func _quad(st: SurfaceTool, a: Vector3, b: Vector3, c: Vector3, d: Vector3, col: Color) -> void:
	_tri(st, a, b, c, col)
	_tri(st, a, c, d, col)


# --- salvataggio ---------------------------------------------------------------------

func serialize() -> Dictionary:
	var out := {"tetto": roof.duplicate()}
	for l in levels:
		if l != 0:
			out[str(l)] = levels[l].serialize()
	return out


func deserialize(d: Dictionary) -> void:
	for l in levels:
		if l != 0:
			levels[l].clear_all()
			if d.has(str(l)):
				levels[l].deserialize(d[str(l)])
	var r: Dictionary = d.get("tetto", {})
	for k in r:
		roof[k] = r[k]
	_syncing = false
	_on_changed()
	set_view(0)


func clear() -> void:
	for l in levels:
		if l != 0:
			levels[l].clear_all()
	_on_changed()
