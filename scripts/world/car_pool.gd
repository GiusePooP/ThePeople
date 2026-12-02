class_name CarPool
extends Node3D
## Il pulmino del lavoro: arriva alle 8:00 nei giorni feriali, aspetta fino alle 9:00
## i Sim alla fermata, li riporta a casa alle 17:00.

const ROAD_Z := Lot.SIZE.y + 3.0
const SPEED := 14.0      # metri per minuto di gioco
const START_X := -18.0
const END_X := 44.0

var state: String = "idle"   # idle, arriving, waiting, leaving, returning, dropping
var _target_x: float = Lot.STOP_CELL.x + 0.5
var _passengers: Array = []
var _wait_until: float = 0.0
var _wheels: Array[MeshInstance3D] = []


func _ready() -> void:
	_build()
	visible = false


func morning() -> void:
	var workers := _workers()
	if workers.is_empty():
		return
	for s in workers:
		s.go_to_work()
	Game.notify("Sta arrivando il pulmino del lavoro!")
	position = Vector3(START_X, 0, ROAD_Z)
	visible = true
	state = "arriving"
	_wait_until = Game.minutes + 75.0


func evening() -> void:
	_passengers = Game.sims.filter(func(s): return s.at_work and s.away_until < 0.0)
	if _passengers.is_empty():
		return
	position = Vector3(START_X, 0, ROAD_Z)
	visible = true
	state = "returning"


func tick(dm: float) -> void:
	match state:
		"arriving", "returning":
			position.x = move_toward(position.x, _target_x, SPEED * dm)
			_spin(dm)
			if is_equal_approx(position.x, _target_x):
				if state == "arriving":
					state = "waiting"
				else:
					for s in _passengers:
						s.come_home()
					_passengers.clear()
					state = "leaving"
		"waiting":
			for s in Game.sims:
				if s.is_waiting_for_car():
					s.board_car()
			var pending: Array = Game.sims.filter(func(s): return s.is_busy_with_work())
			if pending.is_empty() or Game.minutes >= _wait_until:
				for s in pending:
					s.interrupt()
					s.register_missed_work()
				state = "leaving"
		"leaving":
			position.x = move_toward(position.x, END_X, SPEED * dm)
			_spin(dm)
			if is_equal_approx(position.x, END_X):
				state = "idle"
				visible = false


func reset() -> void:
	state = "idle"
	visible = false
	_passengers.clear()


func _workers() -> Array:
	return Game.sims.filter(func(s): return not s.job.is_empty() and not s.at_work)


func _spin(dm: float) -> void:
	for w in _wheels:
		w.rotate_object_local(Vector3.UP, -SPEED * dm / 0.35)


func _build() -> void:
	var yellow := Color("#f2c230")
	_box(Vector3(4.2, 0.9, 1.9), Vector3(0, 0.75, 0), yellow)
	_box(Vector3(3.0, 0.75, 1.8), Vector3(-0.3, 1.55, 0), yellow)
	_box(Vector3(2.8, 0.5, 1.82), Vector3(-0.3, 1.6, 0), Color("#24384f"))
	_box(Vector3(0.05, 0.25, 1.6), Vector3(2.11, 0.75, 0), Color("#ddd6b0"))
	_box(Vector3(4.25, 0.12, 1.95), Vector3(0, 0.38, 0), Color("#333333"))
	for x in [-1.3, 1.3]:
		for z in [-0.9, 0.9]:
			var mi := MeshInstance3D.new()
			var c := CylinderMesh.new()
			c.top_radius = 0.35
			c.bottom_radius = 0.35
			c.height = 0.25
			mi.mesh = c
			var m := StandardMaterial3D.new()
			m.albedo_color = Color("#1d1d1d")
			mi.material_override = m
			mi.position = Vector3(x, 0.35, z)
			mi.rotation.x = PI * 0.5
			add_child(mi)
			_wheels.append(mi)


func _box(size: Vector3, pos: Vector3, color: Color) -> void:
	var mi := MeshInstance3D.new()
	var b := BoxMesh.new()
	b.size = size
	mi.mesh = b
	var m := StandardMaterial3D.new()
	m.albedo_color = color
	m.roughness = 0.5
	mi.material_override = m
	mi.position = pos
	add_child(mi)
