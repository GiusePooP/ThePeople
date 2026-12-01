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
var user = null                        # Sim che lo sta usando
var ghost: bool = false
var lamp_on: bool = false
var label_text: String = ""

var _meshes: Array[MeshInstance3D] = []
var _screens: Array[MeshInstance3D] = []
var _screen_mat: StandardMaterial3D
var _shade_mat: StandardMaterial3D
var _light: OmniLight3D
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


func set_placement(a: Vector2i, r: int) -> void:
	anchor = a
	rot = posmod(r, 4)
	var c := center()
	position = Vector3(c.x, 0.0, c.y)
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


func price() -> int:
	return def.price


func serialize() -> Array:
	return [def_id, anchor.x, anchor.y, rot, label_text]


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


func has_screen() -> bool:
	return _screen_mat != null


# --- stato visivo ------------------------------------------------------------

func set_active(on: bool) -> void:
	_active = on
	if _screen_mat:
		_screen_mat.emission_enabled = on
		if not on:
			_screen_mat.albedo_color = Color("#2f3a48")


func set_lamp(on: bool) -> void:
	lamp_on = on and _light != null
	if _light:
		_light.visible = on
	if _shade_mat:
		_shade_mat.emission_enabled = on


func set_ghost_valid(ok: bool) -> void:
	for m in _meshes:
		m.material_override = _ghost_ok if ok else _ghost_bad


func set_highlight(on: bool) -> void:
	for m in _meshes:
		m.material_overlay = _highlight if on else null


func _process(delta: float) -> void:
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
		elif p.get("lampshade", false):
			_shade_mat = StandardMaterial3D.new()
			_shade_mat.albedo_color = p.color
			_shade_mat.emission = Color("#ffcf73")
			_shade_mat.emission_energy_multiplier = 1.5
			mi.material_override = _shade_mat
		else:
			mi.material_override = _mat_for(p)
		add_child(mi)
		_meshes.append(mi)

	if ghost:
		return
	var body := StaticBody3D.new()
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
	body.add_child(cs)
	add_child(body)

	if def.get("light", false):
		_light = OmniLight3D.new()
		_light.position = def.light_pos
		_light.light_color = Color("#ffd9a0")
		_light.light_energy = 1.8
		_light.omni_range = 6.5
		_light.visible = false
		add_child(_light)


static func _mesh_for(p: Dictionary) -> Mesh:
	var key := "%s|%s|%s" % [p.shape, p.size, p.get("top", 1.0)]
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


static func _mat_for(p: Dictionary) -> StandardMaterial3D:
	var glass: bool = p.get("glass", false)
	var key := "%s|%s" % [p.color.to_html(), glass]
	if _mat_cache.has(key):
		return _mat_cache[key]
	var mat := StandardMaterial3D.new()
	mat.albedo_color = p.color
	mat.roughness = 0.75
	if glass:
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
