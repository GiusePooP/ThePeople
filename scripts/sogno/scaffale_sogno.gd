class_name ScaffaleSogno
extends AnimatableBody3D
## Uno scaffale del supermercato: pesante, ma il giocatore lo può spingere.
## Mostri e civili no (per loro è un muro).

const L_SHELF := 16

var sogno: Node
var aabb: AABB                  # nello spazio locale (Z in alto, come in Unreal)
var _scrape := 0.0


func _ready() -> void:
	sync_to_physics = false
	collision_layer = L_SHELF
	collision_mask = 1 | L_SHELF
	add_to_group("scaffali_sogno")


## Spinta dal giocatore: si sposta (lentamente) nella direzione della spinta e ruota un po'
## se spinto di lato; si ferma contro muri e altri scaffali.
func push(motion: Vector3, at: Vector3) -> void:
	motion.y = 0.0
	if motion.length() < 0.0005:
		return
	var hit := move_and_collide(motion * 0.45)
	# spinto fuori centro: gira un poco
	var arm := at - global_position
	arm.y = 0.0
	var turn := arm.cross(motion).y * 0.25
	if hit == null and absf(turn) > 0.0001:
		rotate_y(clampf(turn, -0.01, 0.01))
	_scrape -= get_physics_process_delta_time()
	if _scrape <= 0.0:
		_scrape = 0.55
		sogno.sfx_at(global_position + Vector3(0, 0.5, 0), "scaffale", -10.0, randf_range(0.85, 1.1))
	sogno.nav_dirty()
