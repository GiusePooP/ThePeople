class_name Lot
extends Node3D
## Il lotto: griglia di celle 1x1 m con muri sugli spigoli, pavimenti, oggetti,
## pozzanghere e grafo di navigazione per i Sim.
##
## Convenzioni:
##  - una cella Vector2i(x, y) occupa nel mondo [x, x+1] x [y, y+1] sul piano XZ;
##  - uno spigolo è Vector3i(x, z, dir): dir 0 = orizzontale da (x,z) a (x+1,z),
##    separa le celle (x, z-1) e (x, z); dir 1 = verticale da (x,z) a (x,z+1),
##    separa le celle (x-1, z) e (x, z).

signal changed

const SIZE := Vector2i(24, 20)
const WALL_H := 2.7
const WALL_LOW := 0.35
const WALL_T := 0.14
const STOP_CELL := Vector2i(11, 19)     # fermata del pulmino sul marciapiede
const LAYER_WALLS := 4
const LAYER_PLATES := 16          # piatti: si cliccano sempre, anche sopra un mobile
const LEVEL_H := 3.0               # altezza di un piano (muro 2,7 + solaio)

var level: int = 0               # piano: -1 scantinato, 0 terra, 1 e 2 piani di sopra
var holes: Dictionary = {}       # Vector2i -> true: tromba delle scale che salgono dal piano di sotto
var walls: Dictionary = {}       # Vector3i -> {"type": "wall"/"door"/"window", "color": int}
var terrain: Dictionary = {}     # Vector2i -> indice in Catalog.TERRAINS (solo al piano terra; 0 = prato, non salvato)
var _doors: Array = []            # porte costruite: {seg, hinges, signs, open} — si aprono quando passa qualcuno
var floors: Dictionary = {}      # Vector2i -> indice in Catalog.FLOORS
var furniture: Array[Furniture] = []
var occupied: Dictionary = {}    # Vector2i -> Furniture
var puddles: Dictionary = {}     # Vector2i -> MeshInstance3D
var plates: Array[Node3D] = []   # piatti sporchi lasciati in giro
var papers: Array[Node3D] = []   # giornali sul prato
var books: Array[Node3D] = []    # libri lasciati per terra (lettura interrotta)
const MAILBOX_CELL := Vector2i(10, 19)
const DUMPSTER_CELL := Vector2i(17, 19)
var _room_cache: Dictionary = {}
var _room_version := -1
var wall_mode: String = "cut"   # "up" alti, "cut" tagliati verso la telecamera, "down" bassi
var _cut_sig := Vector2i(9, 9)
var version: int = 0             # cresce a ogni modifica: i Sim ricalcolano i percorsi

var astar := AStar2D.new()
var _nav_dirty := true
var _ground_mat: ShaderMaterial
var _cell_img: Image
var _cell_tex: ImageTexture
var _floor_mi: MeshInstance3D
var _floor_mat: ShaderMaterial
var _walls_root: Node3D
var _furn_root: Node3D
var _puddle_root: Node3D
var _wall_mats: Dictionary = {}
var _door_mat: Material
var _glass_mat: ShaderMaterial
var _door_mats: Array = []          # legno chiaro, legno scuro, rustico
var _trim_mat: Material             # cornici di porte e finestre
var _metal_mat: Material            # maniglie, cerniere, ferri
var _shutter_mat: Material


func _ready() -> void:
	if level == 0:
		_build_ground()
	else:
		position.y = level * LEVEL_H
		_build_storey_grid()
	_floor_mi = MeshInstance3D.new()
	_floor_mat = Ps1.vertex_colored()
	_floor_mat.set_shader_parameter("depth_pull", 0.004)
	add_child(_floor_mi)
	_walls_root = Node3D.new()
	_walls_root.name = "Muri"
	add_child(_walls_root)
	_furn_root = Node3D.new()
	_furn_root.name = "Oggetti"
	add_child(_furn_root)
	_puddle_root = Node3D.new()
	add_child(_puddle_root)
	_door_mat = Ps1.mat(Color("#8b5a2b"))
	_door_mats = [Ps1.mat(Color("#9a6434")), Ps1.mat(Color("#6e4222")), Ps1.mat(Color("#7a5a3a")), Ps1.mat(Color("#5a3a20"))]
	_trim_mat = Ps1.mat(Color("#ece6da"))
	_metal_mat = Ps1.mat(Color("#c8a440"))
	_shutter_mat = Ps1.mat(Color("#4f7a56"))
	_glass_mat = ShaderMaterial.new()
	_glass_mat.shader = preload("res://shaders/vetro.gdshader")


# --- geometria di base -------------------------------------------------------

static func in_bounds(c: Vector2i) -> bool:
	return c.x >= 0 and c.y >= 0 and c.x < SIZE.x and c.y < SIZE.y


static func cell_center(c: Vector2i) -> Vector3:
	return Vector3(c.x + 0.5, 0.0, c.y + 0.5)


static func cell_at(p: Vector3) -> Vector2i:
	return Vector2i(floori(p.x), floori(p.z))


static func vertex_at(p: Vector3) -> Vector2i:
	return Vector2i(roundi(p.x), roundi(p.z))


static func edge_at(p: Vector3) -> Vector3i:
	var fx := p.x - floorf(p.x)
	var fz := p.z - floorf(p.z)
	var dx := minf(fx, 1.0 - fx)
	var dz := minf(fz, 1.0 - fz)
	if dz < dx:
		return Vector3i(floori(p.x), roundi(p.z), 0)
	return Vector3i(roundi(p.x), floori(p.z), 1)


static func edge_between(a: Vector2i, b: Vector2i) -> Vector3i:
	if b.x == a.x + 1:
		return Vector3i(b.x, a.y, 1)
	if b.x == a.x - 1:
		return Vector3i(a.x, a.y, 1)
	if b.y == a.y + 1:
		return Vector3i(a.x, b.y, 0)
	return Vector3i(a.x, a.y, 0)


static func edge_valid(e: Vector3i) -> bool:
	if e.z == 0:
		return e.x >= 0 and e.x < SIZE.x and e.y >= 0 and e.y <= SIZE.y
	return e.x >= 0 and e.x <= SIZE.x and e.y >= 0 and e.y < SIZE.y


## Le due celle separate da uno spigolo.
static func edge_cells(e: Vector3i) -> Array[Vector2i]:
	if e.z == 0:
		return [Vector2i(e.x, e.y - 1), Vector2i(e.x, e.y)]
	return [Vector2i(e.x - 1, e.y), Vector2i(e.x, e.y)]


## Spigoli lungo una linea retta tra due vertici (asse dominante).
static func edges_on_line(a: Vector2i, b: Vector2i) -> Array[Vector3i]:
	var out: Array[Vector3i] = []
	var all: Array[Vector3i] = []
	if absi(b.x - a.x) >= absi(b.y - a.y):
		for x in range(mini(a.x, b.x), maxi(a.x, b.x)):
			all.append(Vector3i(x, a.y, 0))
	else:
		for z in range(mini(a.y, b.y), maxi(a.y, b.y)):
			all.append(Vector3i(a.x, z, 1))
	for e in all:
		if edge_valid(e):
			out.append(e)
	return out


func wall_blocks(a: Vector2i, b: Vector2i) -> bool:
	var e := edge_between(a, b)
	if not walls.has(e):
		return false
	return walls[e].type != "door"


func _mark_changed() -> void:
	version += 1
	_nav_dirty = true
	changed.emit()


# --- navigazione -------------------------------------------------------------

func _cid(c: Vector2i) -> int:
	return c.x + c.y * SIZE.x


func is_walkable(c: Vector2i) -> bool:
	if level != 0 and (not floors.has(c) or holes.has(c)):
		return false   # ai piani e in cantina si cammina solo sul pavimento (non nel vuoto delle scale)
	return in_bounds(c) and not occupied.has(c)


func is_storey() -> bool:
	return level != 0


func rebuild_nav() -> void:
	astar.clear()
	astar.reserve_space(SIZE.x * SIZE.y)
	for y in SIZE.y:
		for x in SIZE.x:
			var c := Vector2i(x, y)
			if is_walkable(c):
				astar.add_point(_cid(c), Vector2(x + 0.5, y + 0.5))
	for y in SIZE.y:
		for x in SIZE.x:
			var c := Vector2i(x, y)
			if not astar.has_point(_cid(c)):
				continue
			for d in [Vector2i(1, 0), Vector2i(0, 1)]:
				var n: Vector2i = c + d
				if astar.has_point(_cid(n)) and not wall_blocks(c, n):
					astar.connect_points(_cid(c), _cid(n))
			for d in [Vector2i(1, 1), Vector2i(-1, 1)]:
				if _diag_ok(c, d):
					astar.connect_points(_cid(c), _cid(c + d))
	_nav_dirty = false


func _diag_ok(c: Vector2i, d: Vector2i) -> bool:
	var n := c + d
	var a := c + Vector2i(d.x, 0)
	var b := c + Vector2i(0, d.y)
	for p in [n, a, b]:
		if not astar.has_point(_cid(p)):
			return false
	return not (wall_blocks(c, a) or wall_blocks(a, n) or wall_blocks(c, b) or wall_blocks(b, n))


## Percorso più breve verso una delle celle obiettivo. Restituisce un Array di
## Vector3 (centri delle celle) oppure null se nessun obiettivo è raggiungibile.
func find_path(from: Vector2i, goals: Array) -> Variant:
	if _nav_dirty:
		rebuild_nav()
	if goals.has(from):
		return [cell_center(from)]
	var start := _cid(from)
	if not astar.has_point(start):
		return null
	var best := PackedVector2Array()
	var best_len := INF
	for g in goals:
		var gid := _cid(g)
		if not in_bounds(g) or not astar.has_point(gid):
			continue
		var p := astar.get_point_path(start, gid)
		if p.is_empty():
			continue
		var length := 0.0
		for i in range(1, p.size()):
			length += p[i].distance_to(p[i - 1])
		if length < best_len:
			best_len = length
			best = p
	if best.is_empty():
		return null
	var out: Array = []
	for i in range(1, best.size()):
		out.append(Vector3(best[i].x, 0.0, best[i].y))
	return out


func free_neighbors(c: Vector2i) -> Array:
	var out: Array = []
	for d in [Vector2i(1, 0), Vector2i(-1, 0), Vector2i(0, 1), Vector2i(0, -1)]:
		var n: Vector2i = c + d
		if is_walkable(n) and not wall_blocks(c, n):
			out.append(n)
	return out


## Celle valide da cui usare un oggetto: libere, nel lotto e non separate da un muro.
func access_cells_for(f: Furniture) -> Array:
	var foot := f.cells()
	var out: Array = []
	for c in f.raw_access_cells():
		if not is_walkable(c):
			continue
		var ok := true
		for fc in foot:
			if (fc - c).length_squared() == 1 and wall_blocks(fc, c):
				ok = false
		if ok:
			out.append(c)
	return out


# --- oggetti -----------------------------------------------------------------

## Restituisce "" se l'oggetto si può piazzare, altrimenti il motivo.
func placement_error(id: String, a: Vector2i, r: int, ignore: Furniture = null) -> String:
	if Catalog.DEFS[id].get("wall", false):
		return wall_item_error(id, a, r, ignore)
	if Catalog.DEFS[id].get("top", false):
		return top_item_error(id, a, ignore)
	if Catalog.DEFS[id].get("ceiling", false):
		return ceiling_item_error(id, a, ignore)
	if Catalog.DEFS[id].get("stairs", false) and level >= 2:
		return "Sopra non c'è un altro piano"
	if level != 0 and (Catalog.DEFS[id].get("garden", false) or Giardino.is_tree(id)):
		return "Le piante vanno in giardino"
	var cells := Furniture.footprint(id, a, r)
	for c in cells:
		if not in_bounds(c):
			return "Fuori dal lotto"
		if occupied.has(c) and occupied[c] != ignore:
			return "Spazio occupato"
		if puddles.has(c):
			return "C'è una pozzanghera"
		if level == 0 and c == STOP_CELL:
			return "Serve libera per il pulmino"
		if level != 0 and not floors.has(c):
			return "Qui non c'è pavimento"
		if holes.has(c):
			return "Lì c'è la tromba delle scale"
		for s in Game.sims:
			if s.visible and s.cell == c and s.lot == self:
				return "C'è un Sim in mezzo"
	for c in cells:
		for d in [Vector2i(1, 0), Vector2i(0, 1)]:
			var n: Vector2i = c + d
			if cells.has(n) and walls.has(edge_between(c, n)):
				return "Attraversa un muro"
	if Giardino.is_tree(id):
		for c in cells:
			if floors.has(c) or room_of(c) != room_of(STOP_CELL):
				return "Gli alberi si piantano solo all'aperto"
	return ""


## Il mobile su cui si può appoggiare un oggetto nella cella (null se non c'è).
## kind "table": solo tavoli e scrivanie (dove ci si siede davanti), non il piano della cucina.
func host_at(c: Vector2i, kind: String = "") -> Furniture:
	var h: Furniture = occupied.get(c)
	if h == null or not is_instance_valid(h):
		return null
	var hk: String = h.def.get("host", "")
	if hk == "" or (kind == "table" and hk != "table"):
		return null
	return h


## L'oggetto appoggiato sopra il mobile in quella cella.
func top_at(c: Vector2i, ignore: Furniture = null) -> Furniture:
	for f in furniture:
		if f != ignore and is_instance_valid(f) and f.is_top_item() and f.anchor == c:
			return f
	return null


## Gli oggetti appoggiati sopra un mobile (lampade, computer).
func tops_on(h: Furniture) -> Array:
	var cs := h.cells()
	return furniture.filter(func(f): return is_instance_valid(f) and f != h and f.is_top_item() and cs.has(f.anchor))


func top_item_error(id: String, a: Vector2i, ignore: Furniture = null) -> String:
	if not in_bounds(a):
		return "Fuori dal lotto"
	var kind: String = Catalog.DEFS[id].get("top_kind", "")
	if host_at(a, kind) == null:
		if kind == "table":
			return "Va su un tavolo o una scrivania, con una sedia davanti"
		return "Va appoggiato su un tavolo, una scrivania o un mobile"
	if top_at(a, ignore) != null:
		return "Lì sopra c'è già qualcosa"
	return ""


func ceiling_item_error(_id: String, a: Vector2i, ignore: Furniture = null) -> String:
	if not in_bounds(a):
		return "Fuori dal lotto"
	if not floors.has(a) or room_of(a) == room_of(STOP_CELL):
		return "Va appeso al soffitto di una stanza"
	for f in furniture:
		if f != ignore and is_instance_valid(f) and f.is_ceiling_item() and f.anchor == a:
			return "Lì c'è già un lampadario"
	return ""


## La sedia davanti al computer: guarda verso la sua cella, e il computer guarda lei.
func pc_chair(pc: Furniture) -> Furniture:
	var fw := pc.rotate_local(Vector2(0, 1)).round()
	var cc := pc.anchor + Vector2i(int(fw.x), int(fw.y))
	var ch: Furniture = occupied.get(cc)
	if ch == null or not ch.has_part("sedia"):
		return null
	var w := ch.center() + ch.rotate_local(Vector2(0, 1))
	if Vector2i(floori(w.x), floori(w.y)) != pc.anchor:
		return null
	return ch


## Oggetti da appendere (foto, armadietto): serve un muro dietro, non occupano il pavimento.
static func wall_back_edge(a: Vector2i, r: int) -> Vector3i:
	var back := Vector2(0, -1).rotated(-PI * 0.5 * r).round()
	return edge_between(a, a + Vector2i(int(back.x), int(back.y)))


func wall_item_error(id: String, a: Vector2i, r: int, ignore: Furniture = null) -> String:
	if not in_bounds(a):
		return "Fuori dal lotto"
	var e := wall_back_edge(a, r)
	if not walls.has(e) or walls[e].type != "wall":
		return "Va appeso a un muro pieno"
	for f in furniture:
		if f != ignore and f.is_wall_item() and f.anchor == a and f.rot == r:
			return "C'è già qualcosa appeso qui"
	return ""


## Rotazione con il muro dietro più vicino al punto p (in coordinate del mondo), o -1.
func wall_item_rotation(a: Vector2i, p: Vector3) -> int:
	var best := -1
	var bd := INF
	for r in 4:
		var e := wall_back_edge(a, r)
		if not walls.has(e) or walls[e].type != "wall":
			continue
		var mid := Vector3(e.x + 0.5, 0, e.y) if e.z == 0 else Vector3(e.x, 0, e.y + 0.5)
		var d := Vector2(mid.x, mid.z).distance_to(Vector2(p.x, p.z))
		if d < bd:
			bd = d
			best = r
	return best


func place_furniture(id: String, a: Vector2i, r: int) -> Furniture:
	var f := Furniture.new()
	f.name = id
	if Catalog.DEFS[id].get("top", false):
		var h: Furniture = occupied.get(a)
		f.base_y = float(h.def.surface) if h != null else 0.0
	_furn_root.add_child(f)
	f.setup(id, a, r)
	furniture.append(f)
	if _blocks(f):
		for c in f.cells():
			occupied[c] = f
	elif f.is_wall_item() or f.is_ceiling_item():
		_update_wall_items()
	_mark_changed()
	return f


## Con i muri tagliati, ciò che è appeso a un muro basso sparisce con lui.
func _update_wall_items() -> void:
	for f in furniture:
		if is_instance_valid(f) and f.is_wall_item():
			var e := f.wall_edge()
			f.visible = walls.has(e) and wall_height(e) > WALL_LOW + 0.01
		elif is_instance_valid(f) and f.is_ceiling_item():
			# lampadari: con i muri abbassati spariscono (ma la luce resta)
			f.set_meshes_visible(wall_mode == "up")


## Sposta o ruota un oggetto senza ricrearlo.
func move_furniture(f: Furniture, a: Vector2i, r: int) -> void:
	for c in f.cells():
		if occupied.get(c) == f:
			occupied.erase(c)
	if f.is_top_item():
		var h: Furniture = occupied.get(a)
		f.base_y = float(h.def.surface) if h != null else 0.0
	f.set_placement(a, r)
	if _blocks(f):
		for c in f.cells():
			occupied[c] = f
	_mark_changed()


## Occupa il pavimento? (No: appesi al muro o al soffitto, appoggiati sopra un mobile.)
func _blocks(f: Furniture) -> bool:
	return not f.is_wall_item() and not f.is_top_item() and not f.is_ceiling_item() and not f.def.get("no_block", false)


func remove_furniture(f: Furniture) -> void:
	# quello che c'era appoggiato sopra (piatti) se ne va col mobile: niente oggetti a mezz'aria
	for n in items_on(f):
		remove_plate(n)
	if not f.is_top_item():
		for t in tops_on(f):
			remove_furniture(t)
	for c in f.cells():
		if occupied.get(c) == f:
			occupied.erase(c)
	furniture.erase(f)
	for u in f.occupants():
		if is_instance_valid(u):
			u.interrupt()
	f.queue_free()
	_mark_changed()


## Oggetti appoggiati sopra un mobile (i piatti sul tavolo, sulla scrivania...).
func items_on(f: Furniture) -> Array:
	var out := []
	var cs := f.cells()
	for n in plates:
		if not is_instance_valid(n) or n.position.y < 0.12:
			continue
		var c := Vector2i(floori(n.position.x), floori(n.position.z))
		if cs.has(c):
			out.append(n)
	return out


func furniture_at(c: Vector2i) -> Furniture:
	return occupied.get(c)


func furniture_value() -> int:
	var v := 0
	for f in furniture:
		v += f.price()
	return v


func set_lamps(on: bool) -> void:
	for f in furniture:
		f.set_lamp(on)


## Punteggio di "ambiente" verso cui tende il bisogno Ambiente dei Sim.
func ambience_score() -> float:
	var s := 18.0
	for f in furniture:
		s += float(f.def.get("decor", 0.0)) * 7.0 + 1.2
	s += minf(floors.size(), 60) * 0.25
	for e in walls:
		if walls[e].type == "window":
			s += 2.0
	s -= puddles.size() * 25.0
	s -= plates.size() * 6.0
	s -= maxf(0.0, papers.size() - 1.0) * 4.0
	for n in plates:
		if is_instance_valid(n) and bool(n.get_meta("rot", false)):
			s -= 14.0
	for n in papers:
		if is_instance_valid(n) and bool(n.get_meta("rot", false)):
			s -= 6.0
	for f in furniture:
		if f.has_stink():
			s -= 22.0
		if f.has_blanket() and f.blanket_fold() > 0.5 and f.occupants().is_empty():
			s -= 3.0     # letto disfatto
	return clampf(s, 0.0, 100.0)


## Una cella è "illuminata" se è vicina a una lampada accesa o a uno schermo acceso.
func is_lit(c: Vector2i) -> bool:
	var p := cell_center(c)
	for f in furniture:
		if f.lamp_on and f.position.distance_to(p) < 3.6:
			return true
		if f.has_screen() and f.is_active() and f.position.distance_to(p) < 2.3:
			return true
	return false


## Porta d'ingresso: [cella fuori, cella dentro] della porta più vicina alla
## strada. Senza porte: una cella del prato vicino alla casa (o alla fermata).
func front_door() -> Array:
	var best: Array = []
	var bd := INF
	for e in walls:
		if walls[e].type != "door":
			continue
		var cs := Lot.edge_cells(e)
		if cs.size() < 2 or not in_bounds(cs[0]) or not in_bounds(cs[1]):
			continue
		var out: Vector2i = cs[0] if not is_indoor(cs[0]) else cs[1]
		var inn: Vector2i = cs[1] if out == cs[0] else cs[0]
		if is_indoor(out) or not is_indoor(inn):
			continue
		var d := Vector2(out).distance_to(Vector2(STOP_CELL))
		if d < bd:
			bd = d
			best = [out, inn]
	if best.is_empty():
		var c := STOP_CELL + Vector2i(0, -2)
		best = [c, c]
	return best


func is_indoor(c: Vector2i) -> bool:
	return floors.has(c)


func indoor_cells() -> Array:
	return floors.keys()


## Piazza una lapide nella cella libera più vicina, preferendo il giardino.
func place_gravestone(near: Vector2i, sim_name: String) -> void:
	var best := Vector2i(-1, -1)
	var best_score := INF
	for y in SIZE.y:
		for x in SIZE.x:
			var c := Vector2i(x, y)
			if placement_error("lapide", c, 0) != "":
				continue
			var score := Vector2(c).distance_to(Vector2(near)) + (6.0 if floors.has(c) else 0.0)
			if score < best_score:
				best_score = score
				best = c
	if best.x >= 0:
		var f := place_furniture("lapide", best, 0)
		f.set_label("R.I.P.\n" + sim_name)


# --- stanze --------------------------------------------------------------------

## Identificativo della stanza di una cella: celle collegate senza attraversare
## muri, porte o finestre. Tutto il giardino è una stanza sola.
func room_of(c: Vector2i) -> int:
	if _room_version != version:
		_room_version = version
		_room_cache.clear()
		var next := 0
		for y in SIZE.y:
			for x in SIZE.x:
				var start := Vector2i(x, y)
				if _room_cache.has(start):
					continue
				var stack: Array[Vector2i] = [start]
				_room_cache[start] = next
				while not stack.is_empty():
					var cur: Vector2i = stack.pop_back()
					for d in [Vector2i(1, 0), Vector2i(-1, 0), Vector2i(0, 1), Vector2i(0, -1)]:
						var n: Vector2i = cur + d
						if in_bounds(n) and not _room_cache.has(n) and not walls.has(edge_between(cur, n)):
							_room_cache[n] = next
							stack.append(n)
				next += 1
	return _room_cache.get(c, -1)


# --- piatti sporchi ---------------------------------------------------------

func add_plate(pos: Vector3, full: bool = false, style: String = "piatto") -> Node3D:
	var n := Node3D.new()
	n.position = pos
	n.set_meta("style", style)
	var bowl := style == "ciotola"
	var plate := MeshInstance3D.new()
	plate.mesh = HorrorEntity.cyl(0.085, 0.05, 0.065, 12) if bowl else HorrorEntity.cyl(0.13, 0.11, 0.025, 12)
	plate.material_override = pulled_mat(Color("#e9eef2") if bowl else Color("#e8e4dc"))
	if bowl:
		plate.position.y = 0.02
	n.add_child(plate)
	if not bowl:
		# il bordo rialzato del piatto
		var rim := MeshInstance3D.new()
		rim.mesh = HorrorEntity.cyl(0.135, 0.125, 0.008, 16)
		rim.material_override = pulled_mat(Color("#d8d2c6"))
		rim.position.y = 0.012
		n.add_child(rim)
	var crumbs := Node3D.new()
	crumbs.name = "Briciole"
	n.add_child(crumbs)
	for i in 3:
		var crumb := MeshInstance3D.new()
		crumb.mesh = HorrorEntity.sphere(0.02)
		crumb.material_override = pulled_mat(Color("#e8dfc4") if bowl else Color("#6b5a3a"))
		crumb.position = Vector3(randf_range(-0.04, 0.04), 0.045 if bowl else 0.02, randf_range(-0.04, 0.04)) if bowl else Vector3(randf_range(-0.06, 0.06), 0.02, randf_range(-0.06, 0.06))
		crumb.scale = Vector3(1, 0.5, 1)
		crumbs.add_child(crumb)
	var food := Node3D.new()
	food.name = "Cibo"
	n.add_child(food)
	if bowl:
		# latte e cereali: il latte cala e i cereali spariscono man mano
		var milk := MeshInstance3D.new()
		milk.name = "Latte"
		milk.mesh = HorrorEntity.cyl(0.078, 0.06, 0.03, 12)
		milk.material_override = pulled_mat(Color("#fbfaf4"))
		milk.position.y = 0.035
		food.add_child(milk)
		for i in 9:
			var c := MeshInstance3D.new()
			c.mesh = MeshUtil.box(Vector3(0.024, 0.01, 0.024))
			c.material_override = pulled_mat([Color("#d9a23f"), Color("#c98a2c"), Color("#e6b85a")][i % 3])
			var a := i * 2.4
			var r := 0.015 + 0.05 * float(i % 3) / 2.0
			c.position = Vector3(cos(a) * r, 0.052, sin(a) * r)
			c.rotation.y = a
			c.set_meta("k", i)
			food.add_child(c)
	else:
		var cols := [Color("#c9472d"), Color("#e8c84a"), Color("#5aa84a"), Color("#b07a45"), Color("#d8b06a"), Color("#9c3a26"), Color("#e8c84a"), Color("#5aa84a")]
		for i in 8:
			var bit := MeshInstance3D.new()
			bit.mesh = HorrorEntity.sphere(0.04 if i < 4 else 0.032)
			bit.material_override = pulled_mat(cols[i])
			var a := i * 0.785 + 0.3
			var r := 0.03 if i < 4 else 0.075
			bit.position = Vector3(cos(a) * r, 0.03 + (0.012 if i < 4 else 0.0), sin(a) * r)
			bit.scale = Vector3(1, 0.55, 1)
			bit.set_meta("k", 7 - i)    # si mangia dal bordo verso il centro
			food.add_child(bit)
	crumbs.visible = not full
	food.visible = full
	var body := StaticBody3D.new()
	body.collision_layer = Furniture.LAYER_FURNITURE
	body.collision_mask = 0
	body.set_meta("plate", n)
	var cs := CollisionShape3D.new()
	var shape := BoxShape3D.new()
	shape.size = Vector3(0.36, 0.14, 0.36)
	cs.shape = shape
	body.add_child(cs)
	n.add_child(body)
	_puddle_root.add_child(n)
	body.collision_layer = LAYER_PLATES
	n.set_meta("t", Game.minutes)
	if not full:
		plates.append(n)
	else:
		body.collision_layer = 0   # mentre si mangia non si può "lavare"
		n.set_meta("eating", true)
	return n


## Piatti pieni lasciati a metà (si possono finire).
func full_plates() -> Array:
	var out: Array = []
	for n in _puddle_root.get_children():
		if n.has_meta("left") and not plates.has(n):
			out.append(n)
	return out


## Il piatto marcio: il cibo rimasto diventa verdastro, girano le mosche.
func set_plate_rot(n: Node3D, on: bool) -> void:
	if not is_instance_valid(n):
		return
	n.set_meta("rot", on)
	var cr: Node3D = n.get_node_or_null("Briciole")
	if cr:
		for c in cr.get_children():
			if c is MeshInstance3D:
				(c as MeshInstance3D).material_override = pulled_mat(Color("#4f5a2a") if on else Color("#6b5a3a"))
				c.scale = Vector3(1.6, 0.7, 1.6) if on else Vector3(1, 0.5, 1)
	var flies: Node3D = n.get_node_or_null("Mosche")
	if on and flies == null:
		flies = Mosche.new()
		flies.name = "Mosche"
		n.add_child(flies)
	elif not on and flies:
		flies.queue_free()
	_mark_changed()


## Il giornale lasciato sul prato più di un giorno: ingiallito, fradicio, da buttare.
func set_paper_rot(n: Node3D) -> void:
	if not is_instance_valid(n):
		return
	n.set_meta("rot", true)
	for c in n.get_children():
		if c is MeshInstance3D:
			(c as MeshInstance3D).material_override = Ps1.mat(Color("#9c8d5e") if c.get_index() == 0 else Color("#6e3b2c"))
	_mark_changed()


## I piatti impilati con questo (stessa colonna, stessa superficie).
func plate_stack(n: Node3D) -> Array:
	var out: Array = []
	for p in plates:
		if is_instance_valid(p) and Vector2(p.position.x, p.position.z).distance_to(Vector2(n.position.x, n.position.z)) < 0.12 and absf(p.position.y - n.position.y) < 0.2:
			out.append(p)
	return out


## Il piatto pieno diventa sporco: briciole, e va lavato.
func set_plate_food(n: Node3D, full: bool) -> void:
	if not is_instance_valid(n):
		return
	n.get_node("Cibo").visible = full
	n.get_node("Briciole").visible = not full
	n.remove_meta("eating")
	for c in n.get_children():
		if c is StaticBody3D:
			c.collision_layer = 0 if (full and not n.has_meta("left")) else LAYER_PLATES
	if full:
		plates.erase(n)
		_mark_changed()
	elif not plates.has(n):
		n.set_meta("t", Game.minutes)
		plates.append(n)
		_mark_changed()


## Quanto cibo resta nel piatto (1 pieno, 0 vuoto): spariscono i bocconi, il latte cala.
func set_plate_amount(n: Node3D, frac: float) -> void:
	if not is_instance_valid(n):
		return
	var food: Node3D = n.get_node_or_null("Cibo")
	if food == null:
		return
	frac = clampf(frac, 0.0, 1.0)
	var bits := food.get_children().filter(func(c): return c.has_meta("k"))
	var keep := ceili(frac * bits.size())
	for c in bits:
		c.visible = int(c.get_meta("k")) < keep
	var milk: Node3D = food.get_node_or_null("Latte")
	if milk:
		milk.scale = Vector3(1, maxf(0.15, frac), 1)
		milk.position.y = 0.022 + 0.013 * frac
		for c in bits:
			c.position.y = 0.03 + 0.022 * frac
	n.set_meta("amount", frac)


## Materiale PS1 "tirato" verso la telecamera: piatti e pozzanghere non
## sfarfallano più col pavimento.
var _pulled: Dictionary = {}


func pulled_mat(c: Color) -> ShaderMaterial:
	var k := c.to_html()
	if not _pulled.has(k):
		var m: ShaderMaterial = Ps1.mat(c).duplicate()
		m.set_shader_parameter("depth_pull", 0.008)
		_pulled[k] = m
	return _pulled[k]


## Giornale arrotolato lanciato dal ragazzo dei giornali.
func add_paper(pos: Vector3) -> Node3D:
	var n := Node3D.new()
	n.position = pos
	var roll := MeshInstance3D.new()
	roll.mesh = HorrorEntity.cyl(0.05, 0.05, 0.32, 8)
	roll.material_override = Ps1.mat(Color("#e9e2cf"))
	roll.rotation = Vector3(0, randf() * TAU, PI * 0.5)
	roll.position.y = 0.05
	n.add_child(roll)
	var band := MeshInstance3D.new()
	band.mesh = HorrorEntity.cyl(0.053, 0.053, 0.05, 8)
	band.material_override = Ps1.mat(Color("#b8312a"))
	band.rotation = roll.rotation
	band.position.y = 0.05
	n.add_child(band)
	var body := StaticBody3D.new()
	body.collision_layer = Furniture.LAYER_FURNITURE
	body.collision_mask = 0
	body.set_meta("newspaper", n)
	var cs := CollisionShape3D.new()
	var shape := BoxShape3D.new()
	shape.size = Vector3(0.45, 0.25, 0.45)
	cs.shape = shape
	body.add_child(cs)
	n.add_child(body)
	_puddle_root.add_child(n)
	papers.append(n)
	n.set_meta("t", Game.minutes)
	return n


## Un libro lasciato a terra quando la lettura viene interrotta. owner = chi lo leggeva.
func add_book(pos: Vector3, owner: String, color: Color = Color("#7a2a2a")) -> Node3D:
	var n := Node3D.new()
	n.position = Vector3(pos.x, 0.02, pos.z)
	n.rotation.y = randf() * TAU
	n.set_meta("owner", owner)
	var cover := MeshInstance3D.new()
	var bm := BoxMesh.new()
	bm.size = Vector3(0.24, 0.05, 0.17)
	cover.mesh = bm
	cover.material_override = Ps1.mat(color)
	cover.position.y = 0.0
	n.add_child(cover)
	var pages := MeshInstance3D.new()
	var pm := BoxMesh.new()
	pm.size = Vector3(0.22, 0.04, 0.16)
	pages.mesh = pm
	pages.material_override = Ps1.mat(Color("#efe8d4"))
	pages.position = Vector3(0.012, 0.002, 0)
	n.add_child(pages)
	var body := StaticBody3D.new()
	body.collision_layer = Furniture.LAYER_FURNITURE
	body.collision_mask = 0
	body.set_meta("book", n)
	var cs := CollisionShape3D.new()
	var shape := BoxShape3D.new()
	shape.size = Vector3(0.45, 0.25, 0.45)
	cs.shape = shape
	body.add_child(cs)
	n.add_child(body)
	_puddle_root.add_child(n)
	books.append(n)
	_mark_changed()
	return n


func remove_book(n: Node3D) -> void:
	books.erase(n)
	if is_instance_valid(n):
		n.queue_free()
	_mark_changed()


func book_of(owner: String) -> Node3D:
	for n in books:
		if is_instance_valid(n) and str(n.get_meta("owner", "")) == owner:
			return n
	return null


## La libreria più vicina a un punto (dove si rimette a posto un libro).
func nearest_shelf(p: Vector3) -> Furniture:
	var best: Furniture = null
	var bd := INF
	for f in furniture:
		if f.def_id == "libreria":
			var d := p.distance_to(f.global_position)
			if d < bd:
				bd = d
				best = f
	return best


func remove_paper(n: Node3D) -> void:
	papers.erase(n)
	if is_instance_valid(n):
		n.queue_free()


func remove_plate(n: Node3D) -> void:
	plates.erase(n)
	if is_instance_valid(n):
		n.queue_free()


## Dove si appoggia un piatto: sul tavolo o piano più vicino, altrimenti per terra.
const STACK_MAX := 5


func plate_spot(near: Vector3) -> Vector3:
	var best := Vector3(near.x, 0.015, near.z)
	var bd := 1.8
	var here := room_of(cell_at(near))
	for f in furniture:
		if f.def.get("host", "") in ["table", "counter"]:
			for c in f.cells():
				if top_at(c) != null:
					continue    # lì sopra c'è il computer o una lampada
				if room_of(c) != here:
					continue    # mai su un tavolo al di là del muro
				var p := cell_center(c)
				var d := Vector2(p.x, p.z).distance_to(Vector2(near.x, near.z))
				if d < bd:
					bd = d
					# verso il bordo più vicino a chi lo posa, appoggiato sul piano
					var to := Vector2(near.x - p.x, near.z - p.z)
					var off := to.limit_length(0.3) if to.length() > 0.01 else Vector2.ZERO
					best = Vector3(p.x + off.x + randf_range(-0.06, 0.06), float(f.def.surface) + 0.013, p.z + off.y + randf_range(-0.06, 0.06))
	return stack_spot(best)


## Se lì c'è già un piatto sporco ci si impila sopra (fino a 5); altrimenti il punto libero più vicino.
func stack_spot(p: Vector3) -> Vector3:
	for k in 8:
		var q := p + Vector3(cos(k * 1.3), 0, sin(k * 1.3)) * (0.0 if k == 0 else 0.3)
		var under: Array = plates.filter(func(x): return is_instance_valid(x) and Vector2(x.position.x, x.position.z).distance_to(Vector2(q.x, q.z)) < 0.25 and absf(x.position.y - p.y) < 0.2)
		if under.is_empty():
			return q
		if under.size() < STACK_MAX:
			var base: Node3D = under[0]
			return Vector3(base.position.x, base.position.y + 0.03 * under.size(), base.position.z)
	return p


## Celle da cui raggiungere un piatto: tutti i lati liberi del mobile su cui sta,
## prima quelli più vicini al piatto.
func plate_goals(n: Node3D) -> Array:
	var c := cell_at(n.position)
	var g: Array = []
	var f: Furniture = occupied.get(c, null)
	var src: Array = f.cells() if f else [c]
	for cc in src:
		for x in free_neighbors(cc):
			if not g.has(x):
				g.append(x)
	# di sbieco (a 45°): gli angoli liberi attorno al mobile
	for cc in src:
		for d in [Vector2i(1, 1), Vector2i(1, -1), Vector2i(-1, 1), Vector2i(-1, -1)]:
			var x: Vector2i = cc + d
			# di sbieco solo se tra il mobile e quella cella non c'è un muro (per nessuna delle due strade)
			var via_a := Vector2i(cc.x + d.x, cc.y)
			var via_b := Vector2i(cc.x, cc.y + d.y)
			var open := (not wall_blocks(cc, via_a) and not wall_blocks(via_a, x)) and (not wall_blocks(cc, via_b) and not wall_blocks(via_b, x))
			if open and not g.has(x) and not src.has(x) and is_walkable(x) and Vector2(x).distance_to(Vector2(n.position.x - 0.5, n.position.z - 0.5)) < 1.9:
				g.append(x)
	# dietro una sedia accostata: si scosta la sedia e si allunga la mano
	if f:
		for cc in src:
			for d in [Vector2i(1, 0), Vector2i(-1, 0), Vector2i(0, 1), Vector2i(0, -1)]:
				var ch: Furniture = occupied.get(cc + d, null)
				if ch and ch != f and ch.def_id == "sedia" and ch.occupants().is_empty() and not wall_blocks(cc, cc + d):
					for x in free_neighbors(cc + d):
						if not g.has(x) and not src.has(x):
							g.append(x)
	if is_walkable(c):
		g.append(c)
	g.sort_custom(func(a, b): return cell_center(a).distance_to(n.position) < cell_center(b).distance_to(n.position))
	return g


## La cassetta della posta c'è sempre, anche nei salvataggi vecchi.
func ensure_mailbox() -> void:
	if level != 0:
		return
	for f in furniture:
		if f.def_id == "cassetta_posta":
			return
	if occupied.has(MAILBOX_CELL):
		return
	place_furniture("cassetta_posta", MAILBOX_CELL, 2)


## Il cassonetto in strada c'è sempre, come in The Sims.
## Buste della spesa posate a terra (consegna o spesa interrotta): non si perdono.
func drop_groceries(c: Vector2i, units: int, kind: String = "spesa") -> void:
	if units <= 0:
		return
	var f := place_furniture("pacco_spesa", c, 0)
	f.set_meta("units", units)
	f.set_meta("kind", kind)


func ensure_dumpster() -> void:
	if level != 0:
		return
	for f in furniture:
		if f.def_id == "cassonetto":
			return
	for c in [DUMPSTER_CELL, DUMPSTER_CELL + Vector2i(1, 0), DUMPSTER_CELL + Vector2i(2, 0)]:
		if not occupied.has(c):
			place_furniture("cassonetto", c, 2)
			return


# --- pozzanghere -------------------------------------------------------------

## Pozzanghera (di pipì, o di acqua nera della fogna se dark).
func add_puddle(c: Vector2i, dark: bool = false) -> void:
	if puddles.has(c) or not in_bounds(c):
		return
	var mi := MeshInstance3D.new()
	var m := CylinderMesh.new()
	m.top_radius = 0.42
	m.bottom_radius = 0.42
	m.height = 0.01
	mi.mesh = m
	var mat := ShaderMaterial.new()
	mat.shader = preload("res://shaders/puddle.gdshader")
	mat.set_shader_parameter("albedo", Color(0.12, 0.11, 0.08, 0.92) if dark else Color(0.93, 0.82, 0.25, 0.8))
	mi.material_override = mat
	if dark:
		mi.set_meta("dark", true)
		mi.scale = Vector3(1.15, 1.0, 1.15)
	mi.position = cell_center(c) + Vector3(0, 0.012, 0)
	if not dark:
		mi.scale = Vector3(1.0, 1.0, 0.7)
	_puddle_root.add_child(mi)
	puddles[c] = mi
	_mark_changed()


func remove_puddle(c: Vector2i) -> void:
	if puddles.has(c):
		puddles[c].queue_free()
		puddles.erase(c)
		_mark_changed()


# --- muri e pavimenti --------------------------------------------------------

func wall_error(e: Vector3i) -> String:
	if not edge_valid(e):
		return "Fuori dal lotto"
	var cs := edge_cells(e)
	if level != 0 and not (floors.has(cs[0]) or (cs.size() > 1 and floors.has(cs[1]))):
		return "Ai piani i muri vanno sul bordo di un pavimento"
	var a: Furniture = occupied.get(cs[0])
	var b: Furniture = occupied.get(cs[1])
	if a != null and a == b:
		return "Taglierebbe un oggetto"
	return ""


func set_wall(e: Vector3i, type: String = "wall", color: int = -1) -> void:
	var col := color
	var col2 := color
	if col < 0:
		col = walls[e].color if walls.has(e) else 0
		col2 = walls[e].get("color2", col) if walls.has(e) else 0
	walls[e] = {"type": type, "color": col, "color2": col2}
	_rebuild_walls()
	_mark_changed()


## Porta o finestra (o di nuovo muro pieno) su un muro esistente: i colori restano.
func set_opening(e: Vector3i, type: String, variant: int = 0) -> void:
	if not walls.has(e):
		return
	walls[e].type = type
	walls[e].variant = variant
	_rebuild_walls()
	_mark_changed()


func set_walls_batch(edges: Array, type: String = "wall", color: int = 0) -> void:
	for e in edges:
		walls[e] = {"type": type, "color": color, "color2": color}
	_rebuild_walls()
	_mark_changed()


func remove_walls(edges: Array) -> int:
	var n := 0
	for e in edges:
		if walls.erase(e):
			n += 1
	if n > 0:
		# ciò che era appeso a quei muri torna indietro (rimborsato)
		for f in furniture.duplicate():
			if f.is_wall_item() and not walls.has(f.wall_edge()):
				Game.earn(int(f.def.price * 0.8))
				Game.notify("%s è caduto insieme al muro: rimborsato." % f.def.name)
				remove_furniture(f)
		_rebuild_walls()
		_mark_changed()
	return n


## Salvataggi vecchi: oggetti da appendere rimasti a terra vanno sul muro più vicino.
func fix_wall_items() -> void:
	for f in furniture.duplicate():
		if not f.is_wall_item() or wall_item_error(f.def_id, f.anchor, f.rot, f) == "":
			continue
		var r := wall_item_rotation(f.anchor, Vector3(f.anchor.x + 0.5, 0, f.anchor.y + 0.5))
		if r >= 0 and wall_item_error(f.def_id, f.anchor, r, f) == "":
			move_furniture(f, f.anchor, r)
		else:
			Game.earn(int(f.def.price))
			Game.notify("%s non era appeso a un muro: rimborsato." % f.def.name)
			remove_furniture(f)
	_update_wall_items()


## Dipinge un muro: side 0 = lato verso celle[0], 1 = lato verso celle[1], -1 = entrambi.
func paint_wall(e: Vector3i, color: int, side: int = -1) -> void:
	paint_walls([[e, side]], color)


func paint_walls(list: Array, color: int) -> void:
	var changed := false
	for it in list:
		var e: Vector3i = it[0]
		var side: int = it[1]
		if not walls.has(e):
			continue
		var w: Dictionary = walls[e]
		if not w.has("color2"):
			w.color2 = w.color
		if side != 1 and w.color != color:
			w.color = color
			changed = true
		if side != 0 and w.color2 != color:
			w.color2 = color
			changed = true
	if changed:
		_rebuild_walls()


## Colore del lato di un muro.
func wall_side_color(e: Vector3i, side: int) -> int:
	var w: Dictionary = walls.get(e, {})
	return int(w.get("color2", w.get("color", 0))) if side == 1 else int(w.get("color", 0))


## Tutti i lati di muro rivolti verso la stanza della cella c: [[spigolo, lato]].
func room_wall_sides(c: Vector2i) -> Array:
	var out: Array = []
	for cc in room_cells(room_of(c)):
		for n in [Vector2i(1, 0), Vector2i(-1, 0), Vector2i(0, 1), Vector2i(0, -1)]:
			var e := edge_between(cc, cc + n)
			if walls.has(e):
				out.append([e, 0 if edge_cells(e)[0] == cc else 1])
	return out


func room_cells(rid: int) -> Array:
	room_of(Vector2i.ZERO)   # aggiorna la cache
	var out: Array = []
	for c in _room_cache:
		if _room_cache[c] == rid:
			out.append(c)
	return out


func set_floors(cells: Array, type: int) -> void:
	for c in cells:
		if not in_bounds(c):
			continue
		if type < 0:
			floors.erase(c)
		else:
			floors[c] = type
	_rebuild_floors()
	_mark_changed()


func set_wall_mode(m: String) -> void:
	wall_mode = m
	_rebuild_walls()


## Da chiamare quando la telecamera si muove: in modalità "tagliati" abbassa i
## muri che coprono una stanza dal punto di vista della telecamera.
func update_cutaway(cam_dir: Vector2) -> void:
	var sig := Vector2i(1 if cam_dir.x >= 0.0 else -1, 1 if cam_dir.y >= 0.0 else -1)
	if sig == _cut_sig:
		return
	_cut_sig = sig
	if wall_mode == "cut":
		_rebuild_walls()


func wall_height(e: Vector3i) -> float:
	match wall_mode:
		"up":
			return WALL_H
		"down":
			return WALL_LOW
	var cs := edge_cells(e)
	var positive := _cut_sig.y > 0 if e.z == 0 else _cut_sig.x > 0
	var far: Vector2i = cs[0] if positive else cs[1]
	return WALL_LOW if floors.has(far) else WALL_H


func set_grid(on: bool) -> void:
	if _ground_mat:
		_ground_mat.set_shader_parameter("show_grid", on)
	if _grid_mi:
		_grid_mi.visible = on


var _grid_mi: MeshInstance3D


## Ai piani e in cantina: la griglia del lotto (in Costruisci) e, sotto terra, la terra.
func _build_storey_grid() -> void:
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_LINES)
	var col := Color(1, 1, 1, 0.35)
	for x in SIZE.x + 1:
		st.set_color(col)
		st.add_vertex(Vector3(x, 0.02, 0))
		st.set_color(col)
		st.add_vertex(Vector3(x, 0.02, SIZE.y))
	for z in SIZE.y + 1:
		st.set_color(col)
		st.add_vertex(Vector3(0, 0.02, z))
		st.set_color(col)
		st.add_vertex(Vector3(SIZE.x, 0.02, z))
	_grid_mi = MeshInstance3D.new()
	_grid_mi.mesh = st.commit()
	var m := StandardMaterial3D.new()
	m.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	m.vertex_color_use_as_albedo = true
	m.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	_grid_mi.material_override = m
	_grid_mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	_grid_mi.visible = false
	add_child(_grid_mi)
	if level < 0:
		# la terra intorno allo scantinato
		var earth := MeshInstance3D.new()
		var pm := PlaneMesh.new()
		pm.size = Vector2(SIZE.x + 4, SIZE.y + 4)
		earth.mesh = pm
		earth.position = Vector3(SIZE.x * 0.5, -0.02, SIZE.y * 0.5)
		earth.material_override = Ps1.mat(Color("#3a2c20"))
		add_child(earth)


# --- costruzione della grafica -----------------------------------------------

func _build_ground() -> void:
	var ground := MeshInstance3D.new()
	var pm := PlaneMesh.new()
	pm.size = Vector2(SIZE.x + 100, SIZE.y + 100)
	# suddiviso: con pochi vertici enormi la profondità "trema" (stile PS1) e il prato
	# passava sopra i pavimenti appena posati
	pm.subdivide_width = int(SIZE.x + 100) / 2
	pm.subdivide_depth = int(SIZE.y + 100) / 2
	ground.mesh = pm
	ground.position = Vector3(SIZE.x * 0.5, -0.01, SIZE.y * 0.5)
	_ground_mat = ShaderMaterial.new()
	_ground_mat.shader = load("res://shaders/ground.gdshader")
	_ground_mat.set_shader_parameter("lot_size", Vector2(SIZE))
	var fa := PackedVector3Array()
	var fb := PackedVector3Array()
	var fs := PackedInt32Array()
	for i in 12:
		var f: Dictionary = Catalog.FLOORS[mini(i, Catalog.FLOORS.size() - 1)]
		var ca: Color = Color(f.a).srgb_to_linear()
		var cb: Color = Color(f.b).srgb_to_linear()
		fa.append(Vector3(ca.r, ca.g, ca.b))
		fb.append(Vector3(cb.r, cb.g, cb.b))
		fs.append(int(f.get("style", 0)))
	_ground_mat.set_shader_parameter("floor_a", fa)
	_ground_mat.set_shader_parameter("floor_b", fb)
	_ground_mat.set_shader_parameter("floor_style", fs)
	_cell_img = Image.create(SIZE.x, SIZE.y, false, Image.FORMAT_R8)
	_cell_tex = ImageTexture.create_from_image(_cell_img)
	_ground_mat.set_shader_parameter("cell_map", _cell_tex)
	ground.material_override = _ground_mat
	add_child(ground)

	# marciapiedi (su entrambi i lati) e strada a sud del lotto
	var road_w := SIZE.x + 100.0
	_add_box(Vector3(road_w, 0.06, 1.5), Vector3(SIZE.x * 0.5, 0.03, SIZE.y + 0.75), Color("#c9c6bd"))
	_add_box(Vector3(road_w, 0.06, 1.5), Vector3(SIZE.x * 0.5, 0.03, SIZE.y + 6.25), Color("#c9c6bd"))
	_add_box(Vector3(road_w, 0.04, 4.0), Vector3(SIZE.x * 0.5, 0.02, SIZE.y + 3.5), Color("#3d3f45"))
	# linea di mezzeria: al centro della carreggiata, solo dentro la strada
	var line_mat: ShaderMaterial = Ps1.mat(Color("#f2f0e6")).duplicate()
	line_mat.set_shader_parameter("depth_pull", 0.006)
	var x := SIZE.x * 0.5 - road_w * 0.5 + 1.2
	while x + 0.7 < SIZE.x * 0.5 + road_w * 0.5:
		var dash := _add_box(Vector3(1.4, 0.01, 0.12), Vector3(x, 0.045, SIZE.y + 3.5), Color("#f2f0e6"))
		dash.material_override = line_mat
		x += 2.4


func _add_box(size: Vector3, pos: Vector3, color: Color) -> MeshInstance3D:
	var mi := MeshInstance3D.new()
	var b := BoxMesh.new()
	b.size = size
	mi.mesh = b
	mi.material_override = Ps1.mat(color)
	mi.position = pos
	add_child(mi)
	return mi


## Al piano terra pavimenti e terreni sono colori dei quadranti del terreno stesso.
func _update_ground_map() -> void:
	if _cell_img == null:
		return
	_cell_img.fill(Color(0, 0, 0))
	for c in terrain:
		if in_bounds(c) and int(terrain[c]) > 0:
			_cell_img.set_pixel(c.x, c.y, Color((32 + int(terrain[c])) / 255.0, 0, 0))
	for c in floors:
		if in_bounds(c):
			_cell_img.set_pixel(c.x, c.y, Color((int(floors[c]) + 1) / 255.0, 0, 0))
	_cell_tex.update(_cell_img)


func set_terrain(cells: Array, t: int) -> void:
	for c in cells:
		if not in_bounds(c):
			continue
		if t <= 0:
			terrain.erase(c)
		else:
			terrain[c] = t
	_update_ground_map()
	_mark_changed()


func _rebuild_floors() -> void:
	_update_ground_map()
	if level == 0 and holes.is_empty():
		_floor_mi.mesh = null     # il pavimento è dipinto sul terreno
		return
	if floors.is_empty() and holes.is_empty():
		_floor_mi.mesh = null
		return
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	for c in holes:
		# tromba delle scale: un buco scuro nel pavimento
		var hy := 0.03
		for v in [Vector3(c.x, hy, c.y), Vector3(c.x + 1, hy, c.y), Vector3(c.x + 1, hy, c.y + 1), Vector3(c.x, hy, c.y), Vector3(c.x + 1, hy, c.y + 1), Vector3(c.x, hy, c.y + 1)]:
			st.set_color(Color("#16130f"))
			st.set_normal(Vector3.UP)
			st.set_uv(Vector2(v.x, v.z) * 0.5)
			st.add_vertex(v)
	for c in floors:
		if holes.has(c) or level == 0:
			continue
		_slab(st, c)
		var f: Dictionary = Catalog.FLOORS[floors[c]]
		var col: Color = f.a if (c.x + c.y) % 2 == 0 else f.b
		var y := 0.004       # appena sopra il solaio: i mobili poggiano a 0, niente compenetrazioni
		var inset := 0.0
		var p0 := Vector3(c.x + inset, y, c.y + inset)
		var p1 := Vector3(c.x + 1 - inset, y, c.y + inset)
		var p2 := Vector3(c.x + 1 - inset, y, c.y + 1 - inset)
		var p3 := Vector3(c.x + inset, y, c.y + 1 - inset)
		for v in [p0, p1, p2, p0, p2, p3]:
			st.set_color(col)
			st.set_normal(Vector3.UP)
			st.set_uv(Vector2(v.x, v.z) * 0.5)
			st.add_vertex(v)
	_floor_mi.mesh = st.commit()
	_floor_mi.material_override = _floor_mat


## Solaio sotto un pavimento dei piani di sopra: il soffitto del piano di sotto.
func _slab(st: SurfaceTool, c: Vector2i) -> void:
	var y0 := -(LEVEL_H - WALL_H) - 0.02
	var y1 := 0.0
	var col := Color("#d8d2c4")
	var x0 := float(c.x)
	var x1 := float(c.x + 1)
	var z0 := float(c.y)
	var z1 := float(c.y + 1)
	var quads := [
		[Vector3(x0, y0, z1), Vector3(x1, y0, z1), Vector3(x1, y0, z0), Vector3(x0, y0, z0), Vector3.DOWN],
	]
	# bordi del solaio verso il vuoto (niente pavimento accanto)
	if not floors.has(c + Vector2i(0, 1)) or holes.has(c + Vector2i(0, 1)):
		quads.append([Vector3(x0, y1, z1), Vector3(x1, y1, z1), Vector3(x1, y0, z1), Vector3(x0, y0, z1), Vector3.BACK])
	if not floors.has(c + Vector2i(0, -1)) or holes.has(c + Vector2i(0, -1)):
		quads.append([Vector3(x1, y1, z0), Vector3(x0, y1, z0), Vector3(x0, y0, z0), Vector3(x1, y0, z0), Vector3.FORWARD])
	if not floors.has(c + Vector2i(1, 0)) or holes.has(c + Vector2i(1, 0)):
		quads.append([Vector3(x1, y1, z1), Vector3(x1, y1, z0), Vector3(x1, y0, z0), Vector3(x1, y0, z1), Vector3.RIGHT])
	if not floors.has(c + Vector2i(-1, 0)) or holes.has(c + Vector2i(-1, 0)):
		quads.append([Vector3(x0, y1, z0), Vector3(x0, y1, z1), Vector3(x0, y0, z1), Vector3(x0, y0, z0), Vector3.LEFT])
	for q in quads:
		for i in [0, 1, 2, 0, 2, 3]:
			st.set_color(col if q[4] != Vector3.DOWN else Color("#ece8de"))
			st.set_normal(q[4])
			st.set_uv(Vector2(q[i].x + q[i].y, q[i].z) * 0.5)
			st.add_vertex(q[i])


## Mostra o nasconde il piano e ne attiva o spegne i clic (mobili, Sim, piatti).
func set_shown(shown: bool, pickable: bool) -> void:
	visible = shown
	set_pickable(self, pickable and shown)


static func set_pickable(n: Node, on: bool) -> void:
	if n is CollisionObject3D:
		var co := n as CollisionObject3D
		if not co.has_meta("pick_layer"):
			co.set_meta("pick_layer", co.collision_layer)
		co.collision_layer = int(co.get_meta("pick_layer")) if on else 0
	for ch in n.get_children():
		set_pickable(ch, on)


func _wall_mat(idx: int) -> Material:
	if not _wall_mats.has(idx):
		var m: ShaderMaterial = Ps1.mat(Catalog.WALL_COLORS[clampi(idx, 0, Catalog.WALL_COLORS.size() - 1)]).duplicate()
		m.set_shader_parameter("world_uv", true)   # stessa grana su muri pieni e pezzi intorno alle aperture
		m.set_shader_parameter("world_uv_scale", 2.0)
		_wall_mats[idx] = m
	return _wall_mats[idx]


func _rebuild_walls() -> void:
	_doors.clear()
	for ch in _walls_root.get_children():
		_walls_root.remove_child(ch)
		ch.queue_free()
	for e in walls:
		_build_wall(e, walls[e])
	_build_posts()
	_update_wall_items()


func _build_wall(e: Vector3i, w: Dictionary) -> void:
	var seg := Node3D.new()
	seg.position = Vector3(e.x + 0.5, 0.0, e.y) if e.z == 0 else Vector3(e.x, 0.0, e.y + 0.5)
	seg.rotation.y = 0.0 if e.z == 0 else PI * 0.5
	_walls_root.add_child(seg)
	var mat := [_wall_mat(int(w.color)), _wall_mat(int(w.get("color2", w.color)))]   # [lato celle[0], lato celle[1]]
	var h := wall_height(e)
	var L := SEG_L
	_wall_pieces(seg, w, h, mat)
	if h < WALL_H - 0.01:
		# muro tagliato: il pezzo basso lo vede solo la telecamera di gioco;
		# lo specchio vede una copia intera, a tutta altezza
		for c in seg.get_children():
			if c is MeshInstance3D:
				c.layers = MirrorView.CUT_LAYER
		var full := Node3D.new()
		seg.add_child(full)
		_wall_pieces(full, w, WALL_H, mat)
		for c in full.find_children("*", "MeshInstance3D", true, false):
			c.layers = MirrorView.REFLECTION_LAYER
			c.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF

	# muro tagliato: la parte mancante resta invisibile ma continua a fare ombra,
	# così le luci di casa non illuminano il giardino attraverso i muri
	if h < WALL_H - 0.01:
		var sh := MeshInstance3D.new()
		var bm := BoxMesh.new()
		bm.size = Vector3(L, WALL_H - h, WALL_T)
		sh.mesh = bm
		sh.position = Vector3(0, h + (WALL_H - h) * 0.5, 0)
		sh.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_SHADOWS_ONLY
		seg.add_child(sh)
	var body := StaticBody3D.new()
	body.collision_layer = LAYER_WALLS
	body.collision_mask = 0
	body.set_meta("edge", e)
	var cs := CollisionShape3D.new()
	var shape := BoxShape3D.new()
	shape.size = Vector3(1.0, h, WALL_T * 2.0)
	cs.shape = shape
	cs.position.y = h * 0.5
	body.add_child(cs)
	seg.add_child(body)
	_merge_static(seg)
	for ch in seg.get_children():
		if ch is Node3D and not ch is MeshInstance3D and not ch is StaticBody3D and not (ch as Node3D).has_meta("hinge"):
			_merge_static(ch)


## Unisce i pezzi fermi di un muro (stesso materiale, stessi strati, stessa ombra)
## in un'unica mesh: un muro con la finestra passa da una dozzina di disegni a tre.
## Le ante delle porte stanno sotto i loro cardini e restano separate (si muovono).
static func _merge_static(n: Node) -> void:
	var groups := {}
	for ch in n.get_children():
		if not ch is MeshInstance3D or ch.mesh == null:
			continue
		var mi := ch as MeshInstance3D
		var k := "%d|%d|%d" % [mi.material_override.get_instance_id() if mi.material_override else 0, mi.layers, mi.cast_shadow]
		if not groups.has(k):
			groups[k] = []
		groups[k].append(mi)
	for k in groups:
		var list: Array = groups[k]
		if list.size() < 2:
			continue
		var st := SurfaceTool.new()
		st.begin(Mesh.PRIMITIVE_TRIANGLES)
		for mi in list:
			st.append_from(mi.mesh, 0, mi.transform)
		var merged := MeshInstance3D.new()
		merged.mesh = st.commit()
		var first: MeshInstance3D = list[0]
		merged.material_override = first.material_override
		merged.layers = first.layers
		merged.cast_shadow = first.cast_shadow
		n.add_child(merged)
		for mi in list:
			n.remove_child(mi)
			mi.queue_free()


## Lunghezza di un pezzo di muro: si ferma prima dei vertici, dove c'è il pilastrino
## d'angolo (così agli incroci i muri non si compenetrano).
const SEG_L := 1.0 - WALL_T

## Aperture delle finestre per modello: [larghezza, davanzale, architrave].
const WINDOWS := [[0.6, 0.9, 2.0], [0.82, 0.7, 2.15], [0.48, 0.3, 2.25], [0.6, 0.9, 2.0]]


func _wall_pieces(seg: Node3D, w: Dictionary, h: float, mat: Array) -> void:
	var walls_up := h > WALL_LOW + 0.01
	var L := SEG_L
	var v := int(w.get("variant", 0))
	match w.type:
		"window":
			var spec: Array = WINDOWS[clampi(v, 0, WINDOWS.size() - 1)]
			var ow: float = spec[0]
			var y0: float = spec[1]
			var y1: float = spec[2]
			if walls_up and h > y1:
				var sw := (L - ow) * 0.5
				_wpiece(seg, Vector3(L, y0, WALL_T), Vector3(0, y0 * 0.5, 0), mat)
				_wpiece(seg, Vector3(L, h - y1, WALL_T), Vector3(0, y1 + (h - y1) * 0.5, 0), mat)
				_wpiece(seg, Vector3(sw, y1 - y0, WALL_T), Vector3(-(ow + sw) * 0.5, (y0 + y1) * 0.5, 0), mat)
				_wpiece(seg, Vector3(sw, y1 - y0, WALL_T), Vector3((ow + sw) * 0.5, (y0 + y1) * 0.5, 0), mat)
				_window_detail(seg, ow, y0, y1, v)
			else:
				_wpiece(seg, Vector3(L, h, WALL_T), Vector3(0, h * 0.5, 0), mat)
		"door":
			var ow := 0.84 if v == 2 else 0.8
			var sw := (L - ow) * 0.5
			_wpiece(seg, Vector3(sw, h, WALL_T), Vector3(-(ow + sw) * 0.5, h * 0.5, 0), mat)
			_wpiece(seg, Vector3(sw, h, WALL_T), Vector3((ow + sw) * 0.5, h * 0.5, 0), mat)
			if walls_up:
				_wpiece(seg, Vector3(ow, h - 2.1, WALL_T), Vector3(0, 2.1 + (h - 2.1) * 0.5, 0), mat)
				_door_detail(seg, ow, v)
		_:
			_wpiece(seg, Vector3(L, h, WALL_T), Vector3(0, h * 0.5, 0), mat)


## Cornice, vetri, traversi, davanzale (e persiane per il modello 3).
func _window_detail(seg: Node3D, ow: float, y0: float, y1: float, v: int) -> void:
	var t := 0.05
	var d := WALL_T + 0.04
	var hh := y1 - y0
	var cy := (y0 + y1) * 0.5
	_piece(seg, Vector3(ow + t * 2, t, d), Vector3(0, y1 + t * 0.5, 0), _trim_mat)
	_piece(seg, Vector3(ow + t * 2, t, d), Vector3(0, y0 - t * 0.5, 0), _trim_mat)
	_piece(seg, Vector3(t, hh, d), Vector3(-(ow + t) * 0.5, cy, 0), _trim_mat)
	_piece(seg, Vector3(t, hh, d), Vector3((ow + t) * 0.5, cy, 0), _trim_mat)
	_piece(seg, Vector3(ow, hh, 0.03), Vector3(0, cy, 0), _glass_mat)
	# traversi del telaio
	_piece(seg, Vector3(0.03, hh, 0.05), Vector3(0, cy, 0), _trim_mat)
	_piece(seg, Vector3(ow, 0.03, 0.05), Vector3(0, y0 + hh * (0.62 if v == 2 else 0.5), 0), _trim_mat)
	if v == 1:
		for k in [-1.0, 1.0]:
			_piece(seg, Vector3(0.025, hh, 0.045), Vector3(k * ow * 0.25, cy, 0), _trim_mat)
	# davanzale sporgente da entrambi i lati
	_piece(seg, Vector3(ow + 0.14, 0.04, WALL_T + 0.16), Vector3(0, y0 - 0.06, 0), _trim_mat)
	if v == 3:
		# persiane aperte, appoggiate al muro ai lati della finestra (fuori e dentro)
		for side in [-1.0, 1.0]:
			for face in [-1.0, 1.0]:
				var sh := Node3D.new()
				seg.add_child(sh)
				sh.position = Vector3(side * (ow * 0.5 + t + ow * 0.25 + 0.01), cy, face * (WALL_T * 0.5 + 0.02))
				_piece(sh, Vector3(ow * 0.5, hh, 0.025), Vector3.ZERO, _shutter_mat)
				for k in 7:
					_piece(sh, Vector3(ow * 0.5 - 0.04, 0.012, 0.035), Vector3(0, -hh * 0.42 + k * hh * 0.14, 0), _door_mats[1])


## Cornice e anta (o ante) della porta, con pannelli, vetri, maniglia e cerniere.
func _door_detail(seg: Node3D, ow: float, v: int) -> void:
	var t := 0.06
	var d := WALL_T + 0.05
	_piece(seg, Vector3(ow + t * 2, t, d), Vector3(0, 2.1 + t * 0.5, 0), _trim_mat if v != 3 else _door_mats[3])
	_piece(seg, Vector3(t, 2.1, d), Vector3(-(ow + t) * 0.5, 1.05, 0), _trim_mat if v != 3 else _door_mats[3])
	_piece(seg, Vector3(t, 2.1, d), Vector3((ow + t) * 0.5, 1.05, 0), _trim_mat if v != 3 else _door_mats[3])
	if v == 2:
		# doppia anta: due ante, una per lato, aperte
		for side in [-1.0, 1.0]:
			var hinge := Node3D.new()
			hinge.position = Vector3(side * ow * 0.5, 0, 0)
			seg.add_child(hinge)
			if side < 0.0:
				_doors.append({"seg": seg, "hinges": [], "signs": [], "open": 0.0})
			_doors[_doors.size() - 1].hinges.append(hinge)
			_doors[_doors.size() - 1].signs.append(-side)
			var leaf := Node3D.new()
			leaf.position = Vector3(-side * ow * 0.25, 0, 0)
			hinge.add_child(leaf)
			_leaf(leaf, ow * 0.5 - 0.01, 0, side)
		return
	var hinge := Node3D.new()
	hinge.position = Vector3(-ow * 0.5, 0, 0.0)
	seg.add_child(hinge)
	_doors.append({"seg": seg, "hinges": [hinge], "signs": [-1.0], "open": 0.0})
	var leaf := Node3D.new()
	leaf.position = Vector3(ow * 0.5, 0, 0)
	hinge.add_child(leaf)
	_leaf(leaf, ow - 0.02, v, 1.0)


func _leaf(n: Node3D, w: float, v: int, handle_side: float) -> void:
	var mat: Material = _door_mats[clampi(v, 0, 3)]
	var dark: Material = _door_mats[1] if v != 1 else _door_mats[0]
	_piece(n, Vector3(w, 2.05, 0.045), Vector3(0, 1.03, 0), mat)
	match v:
		1:
			# a vetri: tre riquadri di vetro in alto, pannello sotto
			for k in 3:
				_piece(n, Vector3(w - 0.16, 0.34, 0.05), Vector3(0, 1.35 + k * 0.24, 0), _glass_mat)
			_piece(n, Vector3(w - 0.16, 0.5, 0.055), Vector3(0, 0.55, 0), dark)
		3:
			# rustica: assi verticali e ferri a Z
			var k := -w * 0.5 + 0.06
			while k < w * 0.5:
				_piece(n, Vector3(0.008, 2.0, 0.055), Vector3(k, 1.03, 0), dark)
				k += 0.12
			for yy in [0.35, 1.7]:
				_piece(n, Vector3(w - 0.06, 0.05, 0.06), Vector3(0, yy, 0), _metal_mat)
		_:
			# classica: quattro pannelli in rilievo
			for px in [-1.0, 1.0]:
				for py in [0.55, 1.45]:
					_piece(n, Vector3(w * 0.36, 0.62, 0.055), Vector3(px * w * 0.22, py, 0), dark)
	# maniglia (da entrambe le facce) e cerniere
	_piece(n, Vector3(0.09, 0.025, 0.1), Vector3(handle_side * (w * 0.5 - 0.08), 1.0, 0), _metal_mat)
	for yy in [0.3, 1.75]:
		_piece(n, Vector3(0.03, 0.1, 0.06), Vector3(-handle_side * (w * 0.5 - 0.015), yy, 0), _metal_mat)


## Pilastrini agli incroci: quattro quarti, ognuno colorato come il lato del muro
## che dà su quel quadrante, così gli angoli sono pieni e pitturati.
func _build_posts() -> void:
	var verts := {}
	for e in walls:
		var a := Vector2i(e.x, e.y)
		var b := Vector2i(e.x + 1, e.y) if e.z == 0 else Vector2i(e.x, e.y + 1)
		verts[a] = true
		verts[b] = true
	var q := WALL_T * 0.5
	for vtx in verts:
		var att := {
			"+x": walls.get(Vector3i(vtx.x, vtx.y, 0)), "-x": walls.get(Vector3i(vtx.x - 1, vtx.y, 0)),
			"+z": walls.get(Vector3i(vtx.x, vtx.y, 1)), "-z": walls.get(Vector3i(vtx.x, vtx.y - 1, 1)),
		}
		var h := 0.0
		for k in att:
			if att[k] != null:
				var ee: Vector3i = {"+x": Vector3i(vtx.x, vtx.y, 0), "-x": Vector3i(vtx.x - 1, vtx.y, 0), "+z": Vector3i(vtx.x, vtx.y, 1), "-z": Vector3i(vtx.x, vtx.y - 1, 1)}[k]
				h = maxf(h, wall_height(ee))
		var post := Node3D.new()
		post.position = Vector3(vtx.x, 0, vtx.y)
		_walls_root.add_child(post)
		for sx in [-1, 1]:
			for sz in [-1, 1]:
				var col := _quadrant_color(att, sx, sz)
				var pos := Vector3(sx * q * 0.5, 0, sz * q * 0.5)
				_piece(post, Vector3(q, h, q), pos + Vector3(0, h * 0.5, 0), _wall_mat(col))
				if h < WALL_H - 0.01:
					var full := MeshInstance3D.new()
					var bm := BoxMesh.new()
					bm.size = Vector3(q, WALL_H, q)
					full.mesh = bm
					full.material_override = _wall_mat(col)
					full.position = pos + Vector3(0, WALL_H * 0.5, 0)
					full.layers = MirrorView.REFLECTION_LAYER
					full.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
					post.add_child(full)
		if h < WALL_H - 0.01:
			for c in post.get_children():
				if c is MeshInstance3D and c.layers != MirrorView.REFLECTION_LAYER:
					c.layers = MirrorView.CUT_LAYER
		_merge_static(post)


## Colore del quadrante (sx, sz) di un vertice: il lato del muro che ci affaccia.
## Muri lungo x: colore = lato -z, colore2 = lato +z. Muri lungo z: colore = lato -x.
func _quadrant_color(att: Dictionary, sx: int, sz: int) -> int:
	var along_x = att["+x"] if sx > 0 else att["-x"]
	if along_x != null:
		return int(along_x.color) if sz < 0 else int(along_x.get("color2", along_x.color))
	var along_z = att["+z"] if sz > 0 else att["-z"]
	if along_z != null:
		return int(along_z.color) if sx < 0 else int(along_z.get("color2", along_z.color))
	for k in ["+x", "-x"]:
		if att[k] != null:
			return int(att[k].color) if sz < 0 else int(att[k].get("color2", att[k].color))
	for k in ["+z", "-z"]:
		if att[k] != null:
			return int(att[k].color) if sx < 0 else int(att[k].get("color2", att[k].color))
	return 0


## Pezzo di muro a due facce: metà spessore per lato, ognuna col suo colore.
func _wpiece(parent: Node3D, size: Vector3, pos: Vector3, mats: Array) -> void:
	var half := Vector3(size.x, size.y, size.z * 0.5)
	_piece(parent, half, pos + Vector3(0, 0, -size.z * 0.25), mats[0])
	_piece(parent, half, pos + Vector3(0, 0, size.z * 0.25), mats[1])


func _piece(parent: Node3D, size: Vector3, pos: Vector3, mat: Material) -> void:
	var mi := MeshInstance3D.new()
	var b := BoxMesh.new()
	b.size = size
	mi.mesh = b
	mi.material_override = mat
	mi.position = pos
	parent.add_child(mi)


# --- salvataggio -------------------------------------------------------------

func serialize() -> Dictionary:
	var w: Array = []
	for e in walls:
		w.append([e.x, e.y, e.z, walls[e].type, walls[e].color, walls[e].get("color2", walls[e].color), int(walls[e].get("variant", 0))])
	var fl: Array = []
	for c in floors:
		fl.append([c.x, c.y, floors[c]])
	var te: Array = []
	for c in terrain:
		te.append([c.x, c.y, terrain[c]])
	var fu: Array = []
	for f in furniture:
		fu.append(f.serialize())
	var pu: Array = []
	for c in puddles:
		pu.append([c.x, c.y, 1 if puddles[c].has_meta("dark") else 0])
	var pl: Array = []
	for n in plates:
		pl.append([n.position.x, n.position.y, n.position.z, 1 if n.has_meta("no_count") else 0, float(n.get_meta("t", Game.minutes)), 1 if n.get_meta("rot", false) else 0, str(n.get_meta("style", "piatto"))])
	var hp: Array = []
	for n in full_plates():
		hp.append([n.position.x, n.position.y, n.position.z, float(n.get_meta("left")), float(n.get_meta("meal", 1.5)), float(n.get_meta("t", Game.minutes)), str(n.get_meta("style", "piatto"))])
	var bk: Array = []
	for n in books:
		if is_instance_valid(n):
			bk.append([n.position.x, n.position.z, str(n.get_meta("owner", ""))])
	return {"walls": w, "floors": fl, "terrain": te, "furniture": fu, "puddles": pu, "plates": pl, "books": bk, "half_plates": hp}


func clear_all() -> void:
	holes.clear()
	for f in furniture.duplicate():
		f.queue_free()
	furniture.clear()
	occupied.clear()
	for c in puddles.keys():
		puddles[c].queue_free()
	puddles.clear()
	for n in plates:
		n.queue_free()
	plates.clear()
	for n in papers:
		n.queue_free()
	papers.clear()
	for n in books:
		if is_instance_valid(n):
			n.queue_free()
	books.clear()
	walls.clear()
	floors.clear()
	terrain.clear()
	_rebuild_walls()
	_rebuild_floors()
	_mark_changed()


func deserialize(d: Dictionary) -> void:
	clear_all()
	for w in d.get("walls", []):
		walls[Vector3i(int(w[0]), int(w[1]), int(w[2]))] = {"type": str(w[3]), "color": int(w[4]), "color2": int(w[5]) if w.size() > 5 else int(w[4]), "variant": int(w[6]) if w.size() > 6 else 0}
	for fl in d.get("floors", []):
		floors[Vector2i(int(fl[0]), int(fl[1]))] = int(fl[2])
	for te in d.get("terrain", []):
		terrain[Vector2i(int(te[0]), int(te[1]))] = int(te[2])
	_rebuild_walls()
	_rebuild_floors()
	# prima i mobili, poi quello che ci va appoggiato sopra
	var furn: Array = d.get("furniture", []).filter(func(f): return Catalog.DEFS.has(str(f[0])) and not Catalog.DEFS[str(f[0])].get("top", false))
	furn.append_array(d.get("furniture", []).filter(func(f): return Catalog.DEFS.has(str(f[0])) and Catalog.DEFS[str(f[0])].get("top", false)))
	for f in furn:
		if Catalog.DEFS.has(str(f[0])):
			var fu := place_furniture(str(f[0]), Vector2i(int(f[1]), int(f[2])), int(f[3]))
			if f.size() > 4 and str(f[4]) != "":
				fu.set_label(str(f[4]))
			if f.size() > 5 and f[5] is Dictionary and not f[5].is_empty():
				fu.set_painting(f[5])
			if f.size() > 6 and f[6] is Dictionary:
				fu.apply_state(f[6])
	fix_wall_items()
	for p in d.get("puddles", []):
		add_puddle(Vector2i(int(p[0]), int(p[1])), p.size() > 2 and int(p[2]) == 1)
	for p in d.get("plates", []):
		var pn := add_plate(Vector3(float(p[0]), float(p[1]), float(p[2])), false, str(p[6]) if p.size() > 6 else "piatto")
		if p.size() > 3 and int(p[3]) == 1 and pn:
			pn.set_meta("no_count", true)
		if p.size() > 5 and pn:
			pn.set_meta("t", float(p[4]))
			if int(p[5]) == 1:
				set_plate_rot(pn, true)
	for p in d.get("half_plates", []):
		var hn := add_plate(Vector3(float(p[0]), float(p[1]), float(p[2])), true, str(p[6]) if p.size() > 6 else "piatto")
		hn.remove_meta("eating")
		hn.set_meta("left", float(p[3]))
		set_plate_amount(hn, float(p[3]))
		hn.set_meta("meal", float(p[4]))
		hn.set_meta("t", float(p[5]))
		for c in hn.get_children():
			if c is StaticBody3D:
				c.collision_layer = LAYER_PLATES
	for b in d.get("books", []):
		add_book(Vector3(float(b[0]), 0, float(b[1])), str(b[2]))
	ensure_mailbox()
	ensure_dumpster()
	_mark_changed()


## Casa di partenza: soggiorno-cucina-camera con bagno separato.
func build_starter_house() -> void:
	clear_all()
	var x0 := 6
	var x1 := 16
	var z0 := 4
	var z1 := 12
	for x in range(x0, x1):
		walls[Vector3i(x, z0, 0)] = {"type": "wall", "color": 0}
		walls[Vector3i(x, z1, 0)] = {"type": "wall", "color": 0}
	for z in range(z0, z1):
		walls[Vector3i(x0, z, 1)] = {"type": "wall", "color": 0}
		walls[Vector3i(x1, z, 1)] = {"type": "wall", "color": 0}
	# bagno in alto a destra
	for z in range(z0, 8):
		walls[Vector3i(12, z, 1)] = {"type": "wall", "color": 1}
	for x in range(12, x1):
		walls[Vector3i(x, 8, 0)] = {"type": "wall", "color": 1}
	walls[Vector3i(12, 6, 1)] = {"type": "door", "color": 1}
	# porta d'ingresso e finestre
	walls[Vector3i(10, z1, 0)] = {"type": "door", "color": 0}
	for e in [Vector3i(8, z1, 0), Vector3i(13, z1, 0), Vector3i(x0, 6, 1), Vector3i(x0, 9, 1),
			Vector3i(x1, 10, 1), Vector3i(8, z0, 0), Vector3i(13, z0, 0)]:
		walls[e] = {"type": "window", "color": 0}
	for x in range(x0, x1):
		for z in range(z0, z1):
			floors[Vector2i(x, z)] = 1 if (x >= 12 and z < 8) else 0
	_rebuild_walls()
	_rebuild_floors()
	place_furniture("letto", Vector2i(6, 4), 0)
	place_furniture("frigorifero", Vector2i(9, 4), 0)
	place_furniture("fornello", Vector2i(10, 4), 0)
	place_furniture("piano_cucina", Vector2i(11, 4), 0)
	place_furniture("wc", Vector2i(13, 4), 0)
	place_furniture("lavandino", Vector2i(14, 4), 0)
	place_furniture("specchio_bagno", Vector2i(14, 4), 0)
	place_furniture("doccia", Vector2i(15, 4), 0)
	place_furniture("tv", Vector2i(9, 7), 0)
	place_furniture("divano", Vector2i(9, 10), 2)
	place_furniture("telefono", Vector2i(15, 11), 2)
	place_furniture("lampada", Vector2i(6, 11), 0)
	place_furniture("pianta", Vector2i(11, 11), 0)
	place_furniture("foto_famiglia", Vector2i(14, 11), 2)
	ensure_mailbox()
	ensure_dumpster()
	_mark_changed()


## Le porte di casa stanno chiuse e si aprono quando un Sim ci passa vicino,
## poi si richiudono dietro di lui.
func _process(delta: float) -> void:
	if _doors.is_empty() or Game.speed == 0 or Game.mode != "live":
		return
	update_doors(delta * minf(Game.SPEEDS[Game.speed], 2.5))


func update_doors(dt: float) -> void:
	var alive: Array = []
	for d in _doors:
		var seg = d.seg
		if not is_instance_valid(seg) or not seg.is_inside_tree():
			continue
		alive.append(d)
		var c: Vector3 = seg.global_position
		var want := 0.0
		for sm in Game.sims:
			if is_instance_valid(sm) and sm.visible and sm.lot == self:
				var gp: Vector3 = sm.global_position
				if Vector2(gp.x - c.x, gp.z - c.z).length() < 1.15 and absf(gp.y - c.y) < 1.5:
					want = 1.0
					break
		var o: float = d.open
		o = move_toward(o, want, dt * 3.2)
		if o == d.open and o == 0.0 and d.get("shown", false):
			continue
		d.open = o
		d.shown = true
		var e := smoothstep(0.0, 1.0, o)
		for i in (d.hinges as Array).size():
			var h: Node3D = d.hinges[i]
			if is_instance_valid(h):
				h.rotation.y = deg_to_rad(100.0) * float(d.signs[i]) * e
	_doors = alive
