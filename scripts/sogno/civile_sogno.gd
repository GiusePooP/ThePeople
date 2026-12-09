class_name CivileSogno
extends CharacterBody3D
## Una persona qualunque nel magazzino: gira tra gli scaffali e scappa dai mostri.
## Si può colpire (non cambia niente): conta solo abbattere i mostri.

var sogno: Node
var dead := false
var _body: SimBody
var _agent: NavigationAgent3D
var _goal_t := 0.0
var _speed := 1.4


func _ready() -> void:
	collision_layer = GiocatoreFps.L_CIVIL
	collision_mask = GiocatoreFps.L_WORLD | GiocatoreFps.L_SHELF
	var cs := CollisionShape3D.new()
	var cap := CapsuleShape3D.new()
	cap.radius = 0.3
	cap.height = 1.75
	cs.shape = cap
	cs.position.y = 0.875
	add_child(cs)
	_body = SimBody.new()
	_body.build(SimLook.random())
	_body.set_pose("walk")
	add_child(_body)
	_agent = NavigationAgent3D.new()
	_agent.path_desired_distance = 0.8
	_agent.target_desired_distance = 1.2
	add_child(_agent)


var _scare_from := Vector3.INF


## Uno sparo (o un'esplosione) vicino: scappa nella direzione opposta.
var _scream_cd := 0.0


func scare(from: Vector3) -> void:
	if dead:
		return
	if _scream_cd <= 0.0 and randf() < 0.35:
		_scream_cd = 6.0
		sogno.sfx_at(global_position + Vector3(0, 1.6, 0), "urlo%d" % (randi() % 3), -6.0, randf_range(0.9, 1.2))
	_scare_from = from
	_goal_t = 0.0


func on_shot(_dmg: float, at: Vector3, _dir: Vector3, _from_player: bool = true) -> void:
	if dead:
		return
	dead = true
	sogno.blood(at)
	collision_layer = 0
	sogno.sfx_at(global_position + Vector3(0, 1.6, 0), "urlo_morte", -4.0, randf_range(0.9, 1.15))
	# barcolla, poi cade (in avanti o all'indietro) con un tonfo, e sotto si allarga il sangue
	var back := randf() < 0.5
	var side := randf_range(-0.35, 0.35)
	var tw := create_tween()
	tw.tween_property(_body, "rotation", Vector3(-0.15 if back else 0.15, 0, side * 0.5), 0.25).set_trans(Tween.TRANS_SINE)
	tw.tween_property(_body, "rotation", Vector3(-PI * 0.5 if back else PI * 0.5, 0, side), 0.5).set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_IN)
	tw.tween_callback(func():
		sogno.sfx_at(global_position, "tonfo", -4.0, randf_range(0.85, 1.1))
		_pool())
	tw.tween_property(_body, "position:y", 0.05, 0.12)
	tw.tween_interval(12.0)
	tw.tween_property(self, "position:y", position.y - 1.0, 2.0)
	tw.tween_callback(queue_free)


func _pool() -> void:
	var pool := MeshInstance3D.new()
	var cm := CylinderMesh.new()
	cm.top_radius = 0.6
	cm.bottom_radius = 0.6
	cm.height = 0.01
	cm.radial_segments = 10
	pool.mesh = cm
	var m := StandardMaterial3D.new()
	m.albedo_color = Color(0.3, 0.0, 0.02)
	m.roughness = 0.15
	pool.material_override = m
	pool.position = Vector3(0, 0.02, 0)
	pool.scale = Vector3(0.1, 1, 0.1)
	add_child(pool)
	pool.top_level = true
	pool.global_position = global_position + Vector3(0, 0.02, 0)
	create_tween().tween_property(pool, "scale", Vector3(1.4, 1, 1.1), 3.0)


func _physics_process(delta: float) -> void:
	if sogno.paused:
		return
	if dead:
		return
	_body.animate(delta)
	_scream_cd -= delta
	_goal_t -= delta
	# scappa dal mostro più vicino, altrimenti passeggia
	var threat: Node3D = sogno.nearest_enemy(global_position, 9.0)
	var from := Vector3.INF
	if _scare_from != Vector3.INF:
		from = _scare_from
		_scare_from = Vector3.INF
	elif threat and _goal_t < 4.0:
		from = threat.global_position
	if from != Vector3.INF:
		var away := global_position - from
		away.y = 0.0
		_agent.target_position = sogno.nav_point_near(global_position + away.normalized() * 12.0)
		_goal_t = 4.5
		_speed = 3.6
	elif _goal_t <= 0.0 or _agent.is_navigation_finished():
		_agent.target_position = sogno.nav_point_near(global_position + Vector3(randf_range(-15, 15), 0, randf_range(-15, 15)))
		_goal_t = randf_range(6.0, 12.0)
		_speed = 1.4
	var next := _agent.get_next_path_position()
	var d := next - global_position
	d.y = 0.0
	if d.length() > 0.1:
		d = d.normalized() * _speed
		look_at(global_position + d + Vector3(0.0001, 0, 0), Vector3.UP, true)
	else:
		d = Vector3.ZERO
	velocity.x = d.x
	velocity.z = d.z
	if is_on_floor():
		velocity.y = 0.0
		if is_on_wall() and d.length() > 0.5:
			velocity.y = 4.6   # scalino: saltello
	else:
		velocity.y -= 13.0 * delta
	move_and_slide()
