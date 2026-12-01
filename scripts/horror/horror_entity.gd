class_name HorrorEntity
extends Node3D
## Base per le presenze degli eventi (figure nere, alieni, fantasmi, astronavi):
## costruzione rapida di mesh e movimento sulla griglia del lotto o in volo libero.

var lot: Lot
var speed: float = 1.0          # metri per minuto di gioco
var _path: Array = []
var _goal_sig: String = ""
var _repath: float = 0.0
var _t: float = 0.0


func cell() -> Vector2i:
	return Lot.cell_at(position)


## Cammina verso una delle celle obiettivo seguendo i percorsi dei Sim.
## can_enter (facoltativa) può vietare l'ingresso in una cella: l'entità si ferma.
func walk_to(goals: Array, dm: float, mult: float = 1.0, can_enter: Callable = Callable()) -> void:
	_repath -= dm
	var sig := str(goals)
	if _path.is_empty() or _repath <= 0.0 or sig != _goal_sig:
		_repath = 4.0
		_goal_sig = sig
		var p = lot.find_path(cell(), goals)
		_path = p if p != null else []
	var dist := speed * mult * dm
	while dist > 0.0 and not _path.is_empty():
		var tgt: Vector3 = _path[0]
		if can_enter.is_valid() and not can_enter.call(Lot.cell_at(tgt)):
			return
		var to := Vector3(tgt.x - position.x, 0.0, tgt.z - position.z)
		var length := to.length()
		if length > 0.001:
			rotation.y = atan2(to.x, to.z)
		if length <= dist:
			position.x = tgt.x
			position.z = tgt.z
			dist -= length
			_path.pop_front()
		else:
			position += to / length * dist
			dist = 0.0


## Movimento in linea retta (attraversa i muri).
func fly_to(p: Vector3, dm: float, mult: float = 1.0) -> bool:
	var to := p - position
	var length := to.length()
	var step := speed * mult * dm
	if length <= step:
		position = p
		return true
	position += to / length * step
	if Vector2(to.x, to.z).length() > 0.01:
		rotation.y = atan2(to.x, to.z)
	return false


func face(p: Vector3) -> void:
	var d := p - global_position
	if Vector2(d.x, d.z).length() > 0.01:
		rotation.y = atan2(d.x, d.z)


func dist_to(n: Node3D) -> float:
	var a := global_position
	var b := n.global_position
	return Vector2(a.x, a.z).distance_to(Vector2(b.x, b.z))


func fade_out(seconds: float = 1.0) -> void:
	var tw := create_tween()
	tw.tween_property(self, "scale", Vector3(scale.x * 0.1, scale.y * 1.3, scale.z * 0.1), seconds)
	tw.tween_callback(queue_free)


# --- helper mesh -------------------------------------------------------------

static func mat(color: Color, unshaded: bool = false, emission: float = 0.0, alpha: float = 1.0) -> StandardMaterial3D:
	var m := StandardMaterial3D.new()
	m.albedo_color = Color(color, alpha)
	m.roughness = 0.6
	if unshaded:
		m.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	if emission > 0.0:
		m.emission_enabled = true
		m.emission = color
		m.emission_energy_multiplier = emission
	if alpha < 1.0:
		m.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	return m


func add_mesh(mesh: Mesh, pos: Vector3, material: Material, parent: Node3D = null) -> MeshInstance3D:
	var mi := MeshInstance3D.new()
	mi.mesh = mesh
	mi.position = pos
	mi.material_override = material
	(parent if parent else self).add_child(mi)
	return mi


static func capsule(r: float, h: float) -> CapsuleMesh:
	var c := CapsuleMesh.new()
	c.radius = r
	c.height = h
	return c


static func sphere(r: float, h: float = -1.0) -> SphereMesh:
	var s := SphereMesh.new()
	s.radius = r
	s.height = h if h > 0.0 else r * 2.0
	return s


static func cyl(top: float, bottom: float, h: float, seg: int = 24) -> CylinderMesh:
	var c := CylinderMesh.new()
	c.top_radius = top
	c.bottom_radius = bottom
	c.height = h
	c.radial_segments = seg
	return c
