class_name ScaffaleSogno
extends StaticBody3D
## Uno scaffale del supermercato: pesante, ma il giocatore lo può spingere.
## È un corpo statico: niente lo muove tranne push() (mostri e civili ci sbattono e basta).
## La collisione è un filo più piccola dello scaffale: così, appena compare, non tocca
## i vicini.

const L_SHELF := 16
const GAP := 0.985

var sogno: Node
var aabb: AABB                  # nello spazio locale (Z in alto, come in Unreal)
var _scrape := 0.0


func _ready() -> void:
	collision_layer = L_SHELF
	collision_mask = 0
	add_to_group("scaffali_sogno")


func _shape() -> CollisionShape3D:
	for c in get_children():
		if c is CollisionShape3D:
			return c
	return null


## Spinta dal giocatore: scorre nella direzione della spinta finché non tocca un muro
## o un altro scaffale; se spinto di lato gira un poco.
func push(motion: Vector3, at: Vector3) -> void:
	motion.y = 0.0
	motion *= 0.45
	if motion.length() < 0.0005:
		return
	var cs := _shape()
	if cs == null:
		return
	var q := PhysicsShapeQueryParameters3D.new()
	q.shape = cs.shape
	q.transform = global_transform * cs.transform
	q.motion = motion
	q.collision_mask = 1 | L_SHELF
	q.exclude = [get_rid()]
	var res := get_world_3d().direct_space_state.cast_motion(q)
	var safe: float = res[0] if res.size() > 0 else 0.0
	if safe <= 0.001:
		return
	global_position += motion * safe * 0.98
	var arm := at - global_position
	arm.y = 0.0
	var turn := clampf(arm.cross(motion).y * 0.25, -0.008, 0.008)
	if safe >= 1.0 and absf(turn) > 0.0001:
		rotate_y(turn)
	_scrape -= get_physics_process_delta_time()
	if _scrape <= 0.0:
		_scrape = 0.55
		sogno.sfx_at(global_position + Vector3(0, 0.5, 0), "scaffale", -10.0, randf_range(0.85, 1.1))
	sogno.nav_dirty()
