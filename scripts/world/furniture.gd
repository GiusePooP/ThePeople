class_name Furniture
extends Node3D
## Un oggetto piazzato sul lotto (o la sua anteprima "fantasma" in modalità Compra).
##
## Il nodo è posizionato al centro dell'impronta e ruotato di rot * 90°.
## Il modello viene costruito a partire dalle primitive del catalogo.

const LAYER_FURNITURE := 2

var def_id: String = ""
var def: Dictionary = {}
var anchor: Vector2i = Vector2i.ZERO   # cella in alto a sinistra dell'impronta ruotata
var rot: int = 0                       # 0..3, multipli di 90°
var user = null                        # un Sim che lo sta usando (null se libero)
var seat_users: Dictionary = {}        # posto -> Sim, per gli oggetti con più posti (divano)
var ghost: bool = false
var lamp_on: bool = false
var label_text: String = ""
var _body: StaticBody3D
var base_y: float = 0.0                # appoggiato su un piano (lampada da tavolo, computer): l'altezza del piano

var _meshes: Array[MeshInstance3D] = []
var _screens: Array[MeshInstance3D] = []
var _screen_mat: StandardMaterial3D
var _shade_mats: Array[StandardMaterial3D] = []
var _bulb_mats: Array[StandardMaterial3D] = []
var _light: OmniLight3D
var _light_fill: OmniLight3D          # la luce che passa attraverso il paralume (senza ombre)
var _active_parts: Array[MeshInstance3D] = []
var _blanket: MeshInstance3D
var _blanket_rest: Transform3D
var _active: bool = false
var _flicker: float = 0.0

static var _mesh_cache: Dictionary = {}
static var _mat_cache: Dictionary = {}
static var _ghost_ok: StandardMaterial3D
static var _ghost_bad: StandardMaterial3D
static var _highlight: StandardMaterial3D


func setup(id: String, a: Vector2i, r: int, is_ghost: bool = false) -> void:
	def_id = id
	def = Catalog.DEFS[id]
	ghost = is_ghost
	_build()
	set_placement(a, r)
	if ghost:
		show_front(true)


func set_placement(a: Vector2i, r: int) -> void:
	anchor = a
	rot = posmod(r, 4)
	var c := center()
	position = Vector3(c.x, base_y, c.y)
	rotation.y = rot * PI * 0.5


func rotated_size() -> Vector2i:
	var s: Vector2i = def.size
	return s if rot % 2 == 0 else Vector2i(s.y, s.x)


func center() -> Vector2:
	return Vector2(anchor) + Vector2(rotated_size()) * 0.5


func cells() -> Array[Vector2i]:
	return Furniture.footprint(def_id, anchor, rot)


static func footprint(id: String, a: Vector2i, r: int) -> Array[Vector2i]:
	var s: Vector2i = Catalog.DEFS[id].size
	var rs := s if posmod(r, 2) == 0 else Vector2i(s.y, s.x)
	var out: Array[Vector2i] = []
	for x in rs.x:
		for y in rs.y:
			out.append(a + Vector2i(x, y))
	return out


## Ruota un offset locale (in metri) con la stessa rotazione del nodo.
func rotate_local(p: Vector2) -> Vector2:
	var ang := rot * PI * 0.5
	return Vector2(p.x * cos(ang) + p.y * sin(ang), -p.x * sin(ang) + p.y * cos(ang))


## Celle da cui un Sim può usare l'oggetto (già filtrate dal lotto per muri e ostacoli).
func raw_access_cells() -> Array[Vector2i]:
	var out: Array[Vector2i] = []
	var c := center()
	for p in def.access:
		var w := c + (rotate_local(p) * 2.0).round() * 0.5
		out.append(Vector2i(floori(w.x), floori(w.y)))
	return out


func world_point(local: Vector3) -> Vector3:
	var lp := rotate_local(Vector2(local.x, local.z))
	var c := center()
	return Vector3(c.x + lp.x, local.y, c.y + lp.y)


# --- occupazione ---------------------------------------------------------------

## Che oggetto è "di fatto": le varianti (divano in pelle, lavello...) si comportano
## come l'oggetto di base da cui derivano.
func kind() -> String:
	return str(def.get("like", def_id))


func seat_count() -> int:
	return def.get("seats", []).size()


## Libero per questo Sim? whole = serve tutto l'oggetto (es. sdraiarsi sul divano).
func is_free_for(sim, whole: bool = false) -> bool:
	if seat_count() > 0:
		if seat_users.values().has(sim):
			return true
		return seat_users.is_empty() if whole else seat_users.size() < seat_count()
	return user == null or user == sim


## Occupa l'oggetto; restituisce l'indice del posto (0 se ha un solo posto) o -1.
func claim(sim, whole: bool = false) -> int:
	if not is_free_for(sim, whole):
		return -1
	if seat_count() > 0:
		for i in seat_count():
			if seat_users.get(i) == sim:
				return i
		var idx := -1
		for i in seat_count():
			if not seat_users.has(i):
				if idx < 0:
					idx = i
				if whole:
					seat_users[i] = sim
		if not whole:
			seat_users[idx] = sim
		user = sim
		return idx
	user = sim
	return 0


func release(sim) -> void:
	for k in seat_users.keys():
		if seat_users[k] == sim:
			seat_users.erase(k)
	if user == sim:
		user = seat_users.values()[0] if not seat_users.is_empty() else null


func occupants() -> Array:
	if seat_count() > 0:
		var out: Array = []
		for v in seat_users.values():
			if not out.has(v):
				out.append(v)
		return out
	return [user] if user != null else []


func seat_pos(i: int) -> Vector3:
	var seats: Array = def.get("seats", [])
	return seats[i] if i >= 0 and i < seats.size() else Vector3.ZERO


func price() -> int:
	return def.price


func serialize() -> Array:
	return [def_id, anchor.x, anchor.y, rot, label_text, painting.duplicate(), state_data()]


## Stato extra salvato con l'oggetto (pattumiera, piante dell'orto...).
func state_data() -> Dictionary:
	var d := {}
	if has_meta("fill"):
		d.fill = int(get_meta("fill"))
	if has_meta("units"):
		d.units = int(get_meta("units"))
		d.kind = str(get_meta("kind", "spesa"))
	if not plant.is_empty():
		d.plant = plant.duplicate()
	if potted:
		d.pot = true
	if not painting.is_empty():
		d.painting = painting.duplicate()     # il quadro sul cavalletto si sposta con lui
	for k in SAVED_META:
		if has_meta(k):
			d[k] = get_meta(k)
	return d


## Stati degli eventi salvati con l'oggetto (guasti, sanitari sporchi, pesci...).
const SAVED_META := ["guasto", "sporco", "intasato", "fed_at", "pesci", "in_fiamme", "fuoco_controllato", "bambola", "nata", "tagliere", "padella"]


func apply_state(d: Dictionary) -> void:
	if d.has("fill"):
		set_meta("fill", int(d.fill))
	if d.has("units"):
		set_meta("units", int(d.units))
		set_meta("kind", str(d.get("kind", "spesa")))
	if d.has("plant"):
		plant = d.plant.duplicate()
	potted = bool(d.get("pot", false))
	if d.has("painting"):
		set_painting(d.painting)
	for k in SAVED_META:
		if d.has(k):
			set_meta(k, d[k])
	if has_meta("pesci"):
		set_fish(str(get_meta("pesci")))
	refresh_meta_parts()
	if has_meta("padella") and bool((get_meta("padella") as Dictionary).get("on", false)):
		set_active(true)
	if def.has("garden"):
		update_plant()


# --- quadro sul cavalletto -----------------------------------------------------

const PAINTINGS := 10
const PAINTING_TITLES := ["La famiglia", "Alla finestra", "Il bosco ci guarda", "Il sorriso", "Luna rossa",
	"Il raggio", "Chi ti guarda dormire", "Dalla porta", "Allo specchio", "Il Signor Mezzanotte", "Il quadro senza nome"]
var painting: Dictionary = {}          # {"img": 1..10, "progress": 0..1, "value": int}
var _canvas_mat: ShaderMaterial


func painting_progress() -> float:
	return float(painting.get("progress", 0.0))


func painting_done() -> bool:
	return not painting.is_empty() and painting_progress() >= 1.0


func start_painting() -> void:
	painting = {"img": randi_range(1, PAINTINGS), "progress": 0.0, "value": 0}
	_update_canvas()


func clear_painting() -> void:
	painting = {}
	_update_canvas()


func painting_title() -> String:
	return PAINTING_TITLES[clampi(int(painting.get("img", 1)) - 1, 0, PAINTING_TITLES.size() - 1)]


func set_painting(d: Dictionary) -> void:
	painting = d.duplicate()
	_update_canvas()


func _update_canvas() -> void:
	if _canvas_mat == null:
		return
	if painting.is_empty():
		_canvas_mat.set_shader_parameter("progress", 0.0)
		_canvas_mat.set_shader_parameter("tex", null)
		return
	_canvas_mat.set_shader_parameter("tex", load("res://assets/quadri/quadro_%02d.png" % int(painting.img)))
	_canvas_mat.set_shader_parameter("progress", painting_progress())


func add_painting_progress(amount: float) -> void:
	if painting.is_empty():
		start_painting()
	painting.progress = minf(1.0, painting_progress() + amount)
	_update_canvas()


func set_label(text: String) -> void:
	label_text = text
	var l := Label3D.new()
	l.text = text
	l.font_size = 40
	l.pixel_size = 0.004
	l.modulate = Color("#2b2b30")
	l.position = Vector3(0, 0.5, 0.025)
	add_child(l)


func is_active() -> bool:
	return _active


## Pesci dell'acquario: "vivi", "morti" (a pancia in su, grigi), "strano" (uno è... diverso).
var _fish_parts: Array = []


func set_fish(mode: String) -> void:
	for i in _fish_parts.size():
		var mi: MeshInstance3D = _fish_parts[i][0]
		mi.transform = _fish_parts[i][1]
		var col: Color = _fish_parts[i][2]
		match mode:
			"morti":
				mi.rotate_z(PI)
				mi.position.y = 1.17
				col = Color("#9a9a8a")
			"strano":
				if i == 0:
					mi.scale = Vector3(2.2, 2.4, 1.6)
					col = Color("#8fa03a")
		mi.material_override = _mat_for({"color": col, "kind": "box"})


func has_screen() -> bool:
	return _screen_mat != null


# --- stato visivo ------------------------------------------------------------

var _door_pivot: Node3D
var _hinges: Dictionary = {}       # nome -> {node, axis, angle, open}: sportelli e porte che si aprono
var _blanket_fold := 0.0          # 0 = coperta stesa, 1 = rimboccata verso i piedi
var _idle_parts: Array = []        # visibili solo quando nessuno usa l'oggetto (il bilanciere sul supporto)
var _meta_parts: Array = []        # [mesh, meta]: visibili quando il mobile ha quel meta (la padella, il tagliere)


## Le parti legate a uno stato (padella sul fuoco, tagliere sul piano) si vedono o no.
func refresh_meta_parts() -> void:
	for e in _meta_parts:
		if is_instance_valid(e[0]):
			(e[0] as Node3D).visible = has_meta(e[1])


## Durante la partita, a turno, un pezzo si alza, si sposta di qualche casella e si
## riappoggia (con un piccolo arco), come lo muoverebbe una mano.
func _chess_tick(dt: float) -> void:
	if not _chess_move.is_empty():
		var mv := _chess_move
		mv.t = minf(1.0, float(mv.t) + dt / 0.6)
		var m: MeshInstance3D = mv.m
		var k: float = mv.t
		m.position = (mv.from as Vector3).lerp(mv.to, k) + Vector3(0, sin(k * PI) * 0.07, 0)
		if k >= 1.0:
			_chess_move = {}
		return
	_chess_t += dt
	if _chess_t < 2.6:
		return
	_chess_t = 0.0
	var mine := _chess.filter(func(m): return is_instance_valid(m) and float(m.get_meta("side", 0)) == float(_chess_turn))
	if mine.is_empty():
		return
	var m: MeshInstance3D = mine.pick_random()
	var sq := 0.0625
	var target := Vector3.ZERO
	for tries in 12:
		var dx := randi_range(-2, 2) * sq
		var dz := -float(_chess_turn) * randi_range(1, 2) * sq
		target = m.position + Vector3(dx, 0, dz)
		if absf(target.x) <= 0.22 and absf(target.z) <= 0.22 and not _chess.any(func(o): return o != m and (o.position - target).length() < 0.02):
			break
		target = m.position
	_chess_move = {"m": m, "from": m.position, "to": target, "t": 0.0}
	_chess_turn = -_chess_turn
	Audio.sfx_at(self, global_position + Vector3(0, 0.8, 0), "ui_click", -16.0)


func set_active(on: bool) -> void:
	_active = on
	if _door_pivot:
		_door_pivot.rotation.y = -1.7 if on else 0.0   # sportello aperto mentre lo si usa
	for m in _active_parts:
		m.visible = on
	for m in _idle_parts:
		m.visible = not on
	if _screen_mat:
		_screen_mat.emission_enabled = on
		if not on:
			_screen_mat.albedo_color = Color("#2f3a48")


## Apre (1) o chiude (0) una parte mobile; i valori in mezzo sono a metà.
func set_part(name: String, amount: float) -> void:
	if not _hinges.has(name):
		return
	var h: Dictionary = _hinges[name]
	# le parti scorrevoli possono anche andare un po' "in dentro" (la sedia accostata alla scrivania)
	h.open = clampf(amount, -1.0 if h.slide else 0.0, 1.0)
	var n: Node3D = h.node
	var e := smoothstep(0.0, 1.0, absf(h.open)) * signf(h.open) if h.open < 0.0 else smoothstep(0.0, 1.0, h.open)
	if h.slide:
		n.position = (h.base as Vector3) + (h.move as Vector3) * e
	else:
		n.transform.basis = Basis((h.axis as Vector3).normalized(), float(h.angle) * e)


## Chiude di colpo tutto quello che è rimasto aperto (azione finita male).
func close_parts() -> void:
	for n in _hinges:
		if float(_hinges[n].open) != float(_hinges[n].rest):
			set_part(n, float(_hinges[n].rest))
	# la coperta no: il letto resta disfatto finché qualcuno non lo rifà


## La posizione "a riposo" di una parte (il coperchio del WC sta chiuso).
func part_rest(name: String) -> float:
	return float(_hinges[name].rest) if _hinges.has(name) else 0.0


func part_open(name: String) -> float:
	return float(_hinges[name].open) if _hinges.has(name) else 0.0


func has_part(name: String) -> bool:
	return _hinges.has(name)


## Un punto attaccato alla parte mobile (per esempio la maniglia), nel mondo.
## local è rispetto al perno della parte.
func part_point(name: String, local: Vector3) -> Vector3:
	if not _hinges.has(name):
		return global_position
	return (_hinges[name].node as Node3D).global_transform * local


## Coperta rimboccata: 0 stesa, 1 piegata verso i piedi (per entrare nel letto).
func set_blanket_fold(k: float) -> void:
	if _blanket == null:
		return
	_blanket_fold = clampf(k, 0.0, 1.0)
	var e := smoothstep(0.0, 1.0, _blanket_fold)
	var half := _blanket_size.y * 0.5
	# si accorcia verso il fondo del letto (il perno è ai piedi) e si alza un po', perché è piegata in due
	var fold := Transform3D(Basis.from_scale(Vector3(1.0, 1.0 + e * 0.6, 1.0 - 0.62 * e)), Vector3(0, 0.035 * e, half * 0.62 * e))
	_blanket.transform = _blanket_rest * fold


func blanket_fold() -> float:
	return _blanket_fold


## Un punto del letto in coordinate del mobile → nel mondo (per afferrare la coperta).
func blanket_point(local: Vector3) -> Vector3:
	if _blanket == null:
		return global_position
	return _blanket.global_transform * local


## La coperta del letto copre il Sim che dorme: una forma vera che segue il
## corpo, scende oltre il bordo del materasso e ha il risvolto del lenzuolo.
var _blanket_size := Vector2.ONE
var _blanket_color := Color.WHITE
var _sleepers: Array = []           # posizioni x (locali) di chi ci dorme sotto


var _sleeper_roll: Dictionary = {}


## Chi dorme si è girato su un fianco: la coperta prende la forma nuova.
func set_sleeper_roll(sim_x: float, roll: float) -> void:
	if _blanket == null or _sleepers.is_empty():
		return
	var best: float = _sleepers[0]
	for x in _sleepers:
		if absf(x - sim_x) < absf(best - sim_x):
			best = x
	if absf(float(_sleeper_roll.get(best, 0.0)) - roll) < 0.2:
		return
	_sleeper_roll[best] = roll
	_blanket.mesh = _blanket_mesh(_sleepers)
	set_blanket_fold(_blanket_fold)


func set_covered(on: bool, sim_x: float = 0.0) -> void:
	if _blanket == null:
		return
	if on:
		if not _sleepers.has(sim_x):
			_sleepers.append(sim_x)
	elif not _sleepers.is_empty():
		var best: float = _sleepers[0]
		for x in _sleepers:
			if absf(x - sim_x) < absf(best - sim_x):
				best = x
		_sleepers.erase(best)
		_sleeper_roll.erase(best)
	_blanket.mesh = _blanket_mesh(_sleepers)
	set_blanket_fold(_blanket_fold)


func _blanket_mesh(sleepers: Array) -> ArrayMesh:
	var w := _blanket_size.x
	var L := _blanket_size.y
	var over := 0.1                 # quanto scende oltre il bordo
	var nx := 14
	var nz := 14
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	var pts: Array = []
	for iz in nz + 1:
		var row: Array = []
		for ix in nx + 1:
			var u := float(ix) / nx
			var v := float(iz) / nz
			var x := lerpf(-w * 0.5 - over, w * 0.5 + over, u)
			var z := lerpf(-L * 0.5, L * 0.5 + over * 0.6, v)
			var y := 0.0
			var ax := absf(x) - w * 0.5
			if ax > 0.0:
				y -= ax / over * 0.16                      # ricade sul fianco del materasso
			if z > L * 0.5:
				y -= (z - L * 0.5) / (over * 0.6) * 0.14   # e in fondo, sui piedi
			for sx in sleepers:
				# il corpo sotto: busto alto, gambe più basse, i piedi che alzano la punta
				# (abbastanza alto da coprire davvero il corpo: spalle, braccia e piedi sotto)
				var r := float(_sleeper_roll.get(sx, 0.0))
				var side := absf(r) / 1.25
				var prof := 0.26 * (1.0 + 0.3 * side) * smoothstep(-L * 0.56, -L * 0.36, z) * (1.0 - smoothstep(L * 0.05, L * 0.45, z) * (0.4 - 0.2 * side))
				# i piedi (più in su quando ha le gambe raccolte sul fianco): ben coperti fino in fondo
				var fz := lerpf(L * 0.41, L * 0.3, side)
				prof += lerpf(0.24, 0.12, side) * exp(-pow((z - fz) / 0.16, 2.0))
				# sezione piatta in alto e larga: copre anche le braccia lungo i fianchi; sul fianco è più stretta e alta
				var cx := float(sx) + signf(r) * 0.06 * side
				y += prof * exp(-pow((x - cx) / lerpf(0.36, 0.28, side), 4.0))
			y += sin(x * 9.0 + z * 4.0) * 0.006            # pieghe
			row.append(Vector3(x, y, z))
		pts.append(row)
	var light: Color = _blanket_color
	var dark: Color = _blanket_color.darkened(0.25)
	var sheet := Color("#f4efe4")
	for iz in nz:
		for ix in nx:
			var v := float(iz) / nz
			var col: Color = light if (ix / 2 + iz / 2) % 2 == 0 else light.lerp(dark, 0.45)
			if ix % 2 == 0 and iz % 2 == 0:
				col = col.darkened(0.08)                  # cuciture della trapunta
			if v < 0.11:
				col = sheet                                 # risvolto del lenzuolo
			var q := [pts[iz][ix], pts[iz][ix + 1], pts[iz + 1][ix + 1], pts[iz + 1][ix]]
			for idx in [0, 1, 2, 0, 2, 3]:
				st.set_color(col)
				st.set_uv(Vector2(q[idx].x, q[idx].z) * 2.0)
				st.add_vertex(q[idx] + Vector3(0, 0.04, 0))
	st.generate_normals()
	return st.commit()


## Oggetto da appendere: lo spigolo di muro su cui sta (dietro alla cella).
func wall_edge() -> Vector3i:
	var back := rotate_local(Vector2(0, -1)).round()
	return Lot.edge_between(anchor, anchor + Vector2i(int(back.x), int(back.y)))


func is_wall_item() -> bool:
	return def.get("wall", false)


## Si appoggia sopra un tavolo, una scrivania o un piano (non occupa il pavimento).
func is_top_item() -> bool:
	return def.get("top", false)


func set_meshes_visible(v: bool) -> void:
	for mi in _meshes:
		if is_instance_valid(mi):
			mi.visible = v
	if _body:
		_body.collision_layer = LAYER_FURNITURE if v else 0


## Appeso al soffitto (lampadari, plafoniere): non occupa il pavimento.
func is_ceiling_item() -> bool:
	return def.get("ceiling", false)


## Contorno sottile quando ci si passa sopra col mouse.
static var _outline: ShaderMaterial


func set_hover(on: bool) -> void:
	if _outline == null:
		_outline = ShaderMaterial.new()
		_outline.shader = preload("res://shaders/contorno.gdshader")
	for mi in _meshes:
		if is_instance_valid(mi):
			# il vetro dello specchio (un quad) non ha contorno: lo coprirebbe tutto
			if mi.mesh is QuadMesh or mi.material_override is ShaderMaterial and (mi.material_override as ShaderMaterial).shader.resource_path.ends_with("specchio.gdshader"):
				mi.material_overlay = null
				continue
			mi.material_overlay = _outline if on else null


func has_blanket() -> bool:
	return _blanket != null


func set_lamp(on: bool) -> void:
	lamp_on = on and _light != null
	if _light:
		_light.visible = on
	if _light_fill:
		_light_fill.visible = on
	for m in _shade_mats:
		m.emission_enabled = on
	for m in _bulb_mats:
		m.emission_enabled = on


func set_ghost_valid(ok: bool) -> void:
	for m in _meshes:
		m.material_override = _ghost_ok if ok else _ghost_bad


func set_highlight(on: bool) -> void:
	for m in _meshes:
		m.material_overlay = _highlight if on else null
	show_front(on and Game.mode == "buy")


## Freccia gialla sul pavimento davanti all'oggetto: indica il suo lato frontale
## (quello da cui si usa) mentre lo si piazza o lo si sposta.
var _arrow: MeshInstance3D


func show_front(on: bool) -> void:
	if not on:
		if _arrow:
			_arrow.visible = false
		return
	if _arrow == null:
		var half: float = def.size.y * 0.5
		var st := SurfaceTool.new()
		st.begin(Mesh.PRIMITIVE_TRIANGLES)
		var z0 := half + 0.08
		var pts := [
			# asta
			Vector3(-0.07, 0, z0), Vector3(0.07, 0, z0), Vector3(0.07, 0, z0 + 0.28),
			Vector3(-0.07, 0, z0), Vector3(0.07, 0, z0 + 0.28), Vector3(-0.07, 0, z0 + 0.28),
			# punta
			Vector3(-0.2, 0, z0 + 0.28), Vector3(0.2, 0, z0 + 0.28), Vector3(0, 0, z0 + 0.55),
		]
		for p in pts:
			st.set_normal(Vector3.UP)
			st.add_vertex(p)
		_arrow = MeshInstance3D.new()
		_arrow.mesh = st.commit()
		var m := StandardMaterial3D.new()
		m.albedo_color = Color(1.0, 0.85, 0.15, 0.95)
		m.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
		m.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
		m.cull_mode = BaseMaterial3D.CULL_DISABLED
		m.no_depth_test = true
		m.render_priority = 10
		_arrow.material_override = m
		_arrow.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		_arrow.position.y = 0.06
		add_child(_arrow)
	_arrow.visible = true


var _swing: Array = []


## Orto e giardino: stato della pianta (vedi Giardino) e vaso.
var plant: Dictionary = {}
var _photo_mat: StandardMaterial3D
var potted: bool = false


func get_meshes() -> Array[MeshInstance3D]:
	return _meshes


func update_plant() -> void:
	Giardino.refresh_visual(self)


## Puzza (frigo con cibo marcio, pattumiera piena): fili verdastri che salgono.
var _stink: Node3D = null


func set_stink(on: bool) -> void:
	if on == (_stink != null):
		return
	if not on:
		_stink.queue_free()
		_stink = null
		return
	_stink = Node3D.new()
	add_child(_stink)
	var mat := StandardMaterial3D.new()
	mat.albedo_color = Color(0.62, 0.78, 0.18, 0.6)
	mat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	mat.billboard_mode = BaseMaterial3D.BILLBOARD_FIXED_Y
	mat.cull_mode = BaseMaterial3D.CULL_DISABLED
	for i in 7:
		var w := MeshInstance3D.new()
		var q := QuadMesh.new()
		q.size = Vector2(0.09, 0.42)
		w.mesh = q
		w.material_override = mat
		w.position = Vector3(randf_range(-0.3, 0.3), def.height * 0.6, randf_range(0.1, 0.45))
		w.set_meta("ph", randf() * TAU)
		w.set_meta("x", w.position.x)
		_stink.add_child(w)
	# mosche che ronzano intorno
	var fly := StandardMaterial3D.new()
	fly.albedo_color = Color(0.05, 0.05, 0.05)
	fly.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	for i in 4:
		var m := MeshInstance3D.new()
		var sm := SphereMesh.new()
		sm.radius = 0.025
		sm.height = 0.05
		sm.radial_segments = 4
		sm.rings = 2
		m.mesh = sm
		m.material_override = fly
		m.set_meta("fly", randf() * TAU)
		_stink.add_child(m)


var _breath_t := 0.0
var _swing_t := 0.0
var _chess: Array = []          # i pezzi degli scacchi
var _chess_t := 0.0
var _chess_move: Dictionary = {}   # mossa in corso: {"m", "from", "to", "t"}
var _chess_turn := 1


func has_stink() -> bool:
	return _stink != null


func _process(delta: float) -> void:
	if _blanket:
		# respiro lento sotto la coperta
		# il tempo del respiro scorre solo col gioco in movimento: in pausa la coperta si ferma
		if Game.speed > 0 and not _sleepers.is_empty():
			_breath_t += delta * minf(float(Game.speed), 2.0)
		_blanket.scale.y = 1.0 + sin(_breath_t * 1.6) * 0.08 if not _sleepers.is_empty() else 1.0
	if _stink:
		var t := Time.get_ticks_msec() / 1000.0
		for w in _stink.get_children():
			if w.has_meta("fly"):
				var fp: float = w.get_meta("fly")
				w.position = Vector3(cos(t * 3.1 + fp) * 0.45, def.height * 0.75 + sin(t * 4.3 + fp * 2.0) * 0.25, 0.3 + sin(t * 2.7 + fp) * 0.35)
				continue
			var ph: float = w.get_meta("ph")
			var k := fmod(t * 0.3 + ph / TAU, 1.0)
			w.position.y = def.height * 0.5 + k * (def.height * 0.6 + 0.4)
			w.position.x = float(w.get_meta("x")) + sin(t * 2.0 + ph) * 0.06
			w.rotation.z = sin(t * 3.0 + ph) * 0.45
			w.scale = Vector3.ONE * maxf(0.05, 1.0 - absf(k - 0.5) * 1.8)
	if not _chess.is_empty() and _active and Game.speed > 0:
		_chess_tick(delta * minf(float(Game.speed), 3.0))
	if not _swing.is_empty():
		# il pendolo va col tempo del gioco: in pausa si ferma dov'è
		if Game.speed > 0:
			_swing_t += delta
		var a := sin(_swing_t * PI) * 0.22
		for pv in _swing:
			pv.rotation.z = a
	if not _active or _screen_mat == null:
		return
	_flicker += delta * maxf(Game.SPEEDS[Game.speed], 0.5)
	if _flicker > 0.45:
		_flicker = 0.0
		var c := Color.from_hsv(randf(), 0.45, 1.0)
		_screen_mat.albedo_color = c
		_screen_mat.emission = c


# --- costruzione del modello -------------------------------------------------

func _build() -> void:
	_ensure_shared_materials()
	for p in def.parts:
		var mi := MeshInstance3D.new()
		mi.mesh = _mesh_for(p)
		mi.position = p.pos
		mi.rotation = p.get("rot", Vector3.ZERO)
		if p.get("oval", false) and p.shape != "box":
			# cilindri e anelli ovali: allungati lungo la profondità
			mi.scale.z = float(p.size.z) / maxf(float(p.size.x), 0.001)
		if ghost:
			mi.material_override = _ghost_ok
			mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		elif p.get("screen", false):
			if _screen_mat == null:
				_screen_mat = StandardMaterial3D.new()
				_screen_mat.albedo_color = p.color
				_screen_mat.emission_energy_multiplier = 1.4
				_screen_mat.roughness = 0.2
			mi.material_override = _screen_mat
			_screens.append(mi)
		elif p.get("glow", false):
			var gm := StandardMaterial3D.new()
			gm.albedo_color = p.color
			gm.emission_enabled = true
			gm.emission = p.color
			gm.emission_energy_multiplier = 2.5
			gm.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
			mi.material_override = gm
		elif p.get("photo", false) and not ghost:
			var q := QuadMesh.new()
			q.size = Vector2(p.size.x, p.size.y)
			mi.mesh = q
			_photo_mat = StandardMaterial3D.new()
			_photo_mat.texture_filter = BaseMaterial3D.TEXTURE_FILTER_NEAREST
			_photo_mat.albedo_texture = FotoFamiglia.texture()
			_photo_mat.roughness = 0.4
			mi.material_override = _photo_mat
			Game.family_changed.connect(func(): _photo_mat.albedo_texture = FotoFamiglia.texture())
		elif p.get("canvas", false):
			_canvas_mat = ShaderMaterial.new()
			_canvas_mat.shader = load("res://shaders/canvas_paint.gdshader")
			var q := QuadMesh.new()
			q.size = Vector2(p.size.x, p.size.y)
			mi.mesh = q
			mi.material_override = _canvas_mat
		elif p.get("lampshade", false):
			# paralume: traslucido (o di metallo), acceso dalla sua stessa luce
			var sm := StandardMaterial3D.new()
			var opaque: bool = p.get("shade_opaque", false)
			sm.albedo_color = p.color
			sm.cull_mode = BaseMaterial3D.CULL_DISABLED
			sm.roughness = 0.6 if opaque else 0.9
			if not opaque:
				sm.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
				sm.albedo_color.a = 0.82
			sm.emission = p.color.lerp(Color("#ffd27a"), 0.45)
			sm.emission_energy_multiplier = 0.35 if opaque else 0.75
			mi.material_override = sm
			_shade_mats.append(sm)
		elif p.get("bulb", false) and not ghost:
			var bm := StandardMaterial3D.new()
			bm.albedo_color = p.color.darkened(0.15)
			bm.emission = p.color
			bm.emission_energy_multiplier = 3.0
			mi.material_override = bm
			_bulb_mats.append(bm)
		else:
			mi.material_override = _mat_for(p)
		add_child(mi)
		_meshes.append(mi)
		if p.get("mirror", false) and not ghost:
			var mv := MirrorView.new()
			add_child(mv)
			mv.setup(self, mi, Vector2(p.size.x, p.size.y))
		if p.has("g"):
			mi.set_meta("g", p.g)
		if p.get("idle_only", false) and not ghost:
			_idle_parts.append(mi)
		if p.get("fish", false) and not ghost:
			_fish_parts.append([mi, mi.transform, p.color])
		if p.has("chess") and not ghost:
			mi.set_meta("side", float(p.chess))
			_chess.append(mi)
		if p.get("active_only", false) and not ghost:
			mi.visible = false
			_active_parts.append(mi)
		if p.has("when_meta") and not ghost:
			mi.visible = has_meta(p.when_meta)
			_meta_parts.append([mi, p.when_meta])
		if (p.has("hinge") or p.has("slide")) and not ghost:
			# parte mobile: ruota attorno a un perno (sportello, porta, coperchio)
			# o scorre (la sedia che si scosta dal tavolo)
			var hn: String = p.get("hinge", p.get("slide", ""))
			if not _hinges.has(hn):
				var hp := Node3D.new()
				hp.name = "Parte_" + hn
				hp.position = p.get("pivot", Vector3.ZERO)
				add_child(hp)
				_hinges[hn] = {"node": hp, "axis": p.get("axis", Vector3.RIGHT if p.has("slide") else Vector3.UP),
					"angle": float(p.get("angle", -1.6)), "move": p.get("move", Vector3.ZERO),
					"slide": p.has("slide"), "base": hp.position, "open": 0.0, "rest": float(p.get("rest", 0.0))}
			var hnode: Node3D = _hinges[hn].node
			remove_child(mi)
			hnode.add_child(mi)
			mi.position = p.pos - p.get("pivot", Vector3.ZERO)
		if p.get("door_swing", false) and not ghost:
			_door_pivot = Node3D.new()
			_door_pivot.position = p.pos - Vector3(p.size.x * 0.5, 0, 0)
			add_child(_door_pivot)
			remove_child(mi)
			_door_pivot.add_child(mi)
			mi.position = Vector3(p.size.x * 0.5, 0, 0)
		if p.get("blanket", false):
			_blanket = mi
			_blanket_rest = mi.transform
			_blanket_size = Vector2(p.size.x, p.size.z)
			_blanket_color = p.color
			mi.mesh = _blanket_mesh([])
			mi.material_override = Ps1.vertex_colored()
		if p.has("swing") and not ghost:
			# pendolo: la parte oscilla attorno a un perno
			var pivot := Node3D.new()
			pivot.position = p.swing
			add_child(pivot)
			remove_child(mi)
			pivot.add_child(mi)
			mi.position = p.pos - p.swing
			_swing.append(pivot)

	for hn in _hinges:
		set_part(hn, float(_hinges[hn].rest))
	if def.has("garden"):
		Giardino.refresh_visual(self)
	if ghost:
		return
	var body := StaticBody3D.new()
	_body = body
	body.collision_layer = LAYER_FURNITURE
	body.collision_mask = 0
	body.set_meta("furniture", self)
	var cs := CollisionShape3D.new()
	var shape := BoxShape3D.new()
	var s: Vector2i = def.size
	var h: float = maxf(def.height, 0.3)
	shape.size = Vector3(s.x * 0.92, h, s.y * 0.92)
	cs.shape = shape
	cs.position.y = h * 0.5
	if def.get("wall", false):
		# appeso: si clicca solo l'oggetto sul muro, non tutta la cella
		shape.size = Vector3(0.75, 0.8, 0.25)
		cs.position = Vector3(0, 1.45, -0.33)
	elif def.get("ceiling", false):
		# appeso al soffitto: si clicca solo il lampadario, lassù
		var lo: float = float(def.get("hang_low", h - 0.5))
		shape.size = Vector3(0.7, h - lo, 0.7)
		cs.position.y = (h + lo) * 0.5
	body.add_child(cs)
	add_child(body)

	if def.get("light", false):
		_light = OmniLight3D.new()
		_light.position = def.light_pos
		_light.light_color = def.get("light_color", Color("#ffd9a0"))
		_light.light_energy = _light_energy()
		_light.omni_range = float(def.get("light_range", 6.5))
		_light.shadow_enabled = def.get("light_shadow", true)    # ombre dinamiche di Sim e oggetti
		_light.shadow_bias = 0.05
		_light.visible = false
		add_child(_light)
		var translucent := false
		for p in def.parts:
			if p.get("lampshade", false) and not p.get("shade_opaque", false):
				translucent = true
		if translucent:
			# il paralume fa ombra (sopra e sotto esce la luce piena), ma un po' di luce lo attraversa
			_light_fill = OmniLight3D.new()
			_light_fill.position = def.light_pos
			_light_fill.light_color = _light.light_color
			_light_fill.light_energy = _light_energy() * 0.4
			_light_fill.omni_range = _light.omni_range * 0.7
			_light_fill.shadow_enabled = false
			_light_fill.visible = false
			add_child(_light_fill)
		# il palo, la base e la lampadina non fanno ombra alla loro stessa luce;
		# il paralume sì (e la fa anche col sole)
		var i := 0
		for p in def.parts:
			if i < _meshes.size():
				var shade: bool = p.get("lampshade", false) and def.get("light_shadow", true)
				_meshes[i].cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_ON if shade else GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
			i += 1


func _light_energy() -> float:
	return float(def.get("light_energy", 1.8))


## Intensità della luce (1 = normale): usata per farla tremolare quando passa il fantasma.
func set_light_level(k: float) -> void:
	if _light:
		_light.light_energy = _light_energy() * k
	if _light_fill:
		_light_fill.light_energy = _light_energy() * 0.4 * k


func has_light() -> bool:
	return _light != null


static func _mesh_for(p: Dictionary) -> Mesh:
	var key := "%s|%s|%s|%s" % [p.shape, p.size, p.get("top", 1.0), p.get("inner", 0.6)]
	if _mesh_cache.has(key):
		return _mesh_cache[key]
	var m: Mesh
	var s: Vector3 = p.size
	match p.shape:
		"cyl":
			var c := CylinderMesh.new()
			c.bottom_radius = s.x * 0.5
			c.top_radius = s.x * 0.5 * float(p.get("top", 1.0))
			c.height = s.y
			c.radial_segments = 20
			m = c
		"tub":
			m = _tub_mesh(s, float(p.get("top", 1.0)), float(p.get("inner", 0.06)))
		"ring":
			var tr := TorusMesh.new()
			tr.outer_radius = s.x * 0.5
			tr.inner_radius = s.x * 0.5 * float(p.get("inner", 0.6))
			tr.rings = 24
			tr.ring_segments = 8
			m = tr
		"sph":
			var sp := SphereMesh.new()
			sp.radius = s.x * 0.5
			sp.height = s.y
			sp.radial_segments = 16
			sp.rings = 8
			m = sp
		_:
			var b := BoxMesh.new()
			b.size = s
			m = b
	_mesh_cache[key] = m
	return m


## Un recipiente cavo aperto in alto (vasca, lavabo, lavello): parete esterna, bordo,
## parete interna e fondo, con lo spazio vuoto dentro. s.x diametro, s.y altezza,
## top: allargamento in alto, wall: spessore della parete (metri).
static func _tub_mesh(s: Vector3, top: float, wall: float) -> ArrayMesh:
	var h := s.y * 0.5
	var rb := s.x * 0.5
	var rt := rb * top
	var w := clampf(wall, 0.01, rb * 0.45)
	var floor_y := -h + maxf(0.03, w * 0.8)
	# profilo da girare: (raggio, altezza), dal centro del fondo fuori fino al centro del fondo dentro
	var prof: Array[Vector2] = [Vector2(0.0, -h), Vector2(rb, -h), Vector2(rt, h), Vector2(rt - w, h),
		Vector2(rb * 0.9 + (rt - rb) * 0.35 - w, floor_y + (h - floor_y) * 0.25), Vector2((rb - w) * 0.82, floor_y), Vector2(0.0, floor_y)]
	var seg := 28
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	for i in prof.size() - 1:
		var a := prof[i]
		var b := prof[i + 1]
		var d := (b - a).normalized()
		var n2 := Vector2(d.y, -d.x)     # verso l'esterno del guscio (o verso la conca, dentro)
		for k in seg:
			var t0 := TAU * k / seg
			var t1 := TAU * (k + 1) / seg
			var c0 := Vector2(cos(t0), sin(t0))
			var c1 := Vector2(cos(t1), sin(t1))
			var q := [[Vector3(c0.x * a.x, a.y, c0.y * a.x), c0], [Vector3(c0.x * b.x, b.y, c0.y * b.x), c0], [Vector3(c1.x * b.x, b.y, c1.y * b.x), c1],
				[Vector3(c0.x * a.x, a.y, c0.y * a.x), c0], [Vector3(c1.x * b.x, b.y, c1.y * b.x), c1], [Vector3(c1.x * a.x, a.y, c1.y * a.x), c1]]
			for v in q:
				var cc: Vector2 = v[1]
				st.set_normal(Vector3(cc.x * n2.x, n2.y, cc.y * n2.x).normalized())
				st.add_vertex(v[0])
	return st.commit()


static func _mat_for(p: Dictionary) -> Material:
	var glass: bool = p.get("glass", false)
	if not glass:
		return Ps1.mat(p.color)
	var key := "%s|glass" % p.color.to_html()
	if _mat_cache.has(key):
		return _mat_cache[key]
	var mat := StandardMaterial3D.new()
	mat.albedo_color = p.color
	mat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	mat.albedo_color.a = 0.28
	mat.roughness = 0.05
	mat.metallic_specular = 0.9
	_mat_cache[key] = mat
	return mat


static func _ensure_shared_materials() -> void:
	if _ghost_ok:
		return
	_ghost_ok = StandardMaterial3D.new()
	_ghost_ok.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	_ghost_ok.albedo_color = Color(0.45, 1.0, 0.55, 0.55)
	_ghost_ok.emission_enabled = true
	_ghost_ok.emission = Color(0.1, 0.4, 0.15)
	_ghost_bad = _ghost_ok.duplicate()
	_ghost_bad.albedo_color = Color(1.0, 0.35, 0.3, 0.55)
	_ghost_bad.emission = Color(0.45, 0.08, 0.05)
	_highlight = StandardMaterial3D.new()
	_highlight.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	_highlight.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	_highlight.albedo_color = Color(1.0, 0.88, 0.3, 0.35)
