class_name CarPool
extends Node3D
## Il pulmino del lavoro: arriva alle 8:00 nei giorni feriali, aspetta fino alle 9:00
## i Sim alla fermata, li riporta a casa alle 17:00.

const ROAD_Z := Lot.SIZE.y + 2.4      # corsia vicina alla casa (verso sinistra)
const SPEED := 14.0      # metri per minuto di gioco
const START_X := Lot.SIZE.x + 22.0
const END_X := -22.0

var state: String = "idle"   # idle, arriving, waiting, leaving, returning, dropping
var _target_x: float = Lot.STOP_CELL.x + 0.5
var _passengers: Array = []
var _wait_until: float = 0.0
var _wheels: Array[MeshInstance3D] = []


var _engine: AudioStreamPlayer3D
var _honked := 0.0
var _door: Node3D
var _door_t := 0.0
var _door_want := 0.0
var _boarding: Array = []
var _unload_until := 0.0
var _honk2 := false


func _ready() -> void:
	_build()
	rotation.y = PI
	visible = false


func heading() -> float:
	return -1.0


## Il clacson: due colpi quando arriva, un altro dopo un po' se nessuno esce.
func honk() -> void:
	Audio.sfx_at(self, global_position + Vector3(0, 1.0, 0), "clacson", 2.0)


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
	_engine.play()
	_wait_until = Game.minutes + 75.0


func evening() -> void:
	_passengers = Game.sims.filter(func(s): return s.at_work and s.away_until < 0.0)
	if _passengers.is_empty():
		return
	position = Vector3(START_X, 0, ROAD_Z)
	visible = true
	state = "returning"
	_engine.play()


func tick(dm: float) -> void:
	_door_tick(dm)
	match state:
		"arriving", "returning":
			position.x = move_toward(position.x, _target_x, SPEED * dm)
			_spin(dm)
			if is_equal_approx(position.x, _target_x):
				honk()
				_honked = Game.minutes
				_honk2 = false
				if state == "arriving":
					state = "waiting"
					Game.notify("La macchina per il lavoro è qui fuori.")
				else:
					open_door(true)
					var i := 0
					for s in _passengers:
						s.come_home(self, i)
						i += 1
					_unload_until = Game.minutes + 8.0 + 2.0 * i
					_passengers.clear()
					state = "dropping"
		"waiting":
			if not _honk2 and Game.minutes - _honked > 15.0 and Game.sims.any(func(s): return s.is_busy_with_work()):
				_honk2 = true
				honk()
			for s in Game.sims:
				if s.is_waiting_for_car():
					if _boarding.is_empty():
						open_door(true)
					s.board_car_scene(self, _boarding.size())
			_boarding = _boarding.filter(func(s): return is_instance_valid(s) and s.visible and s.current != null and s.current.kind == "work")
			var pending: Array = Game.sims.filter(func(s): return s.is_busy_with_work() and not _boarding.has(s))
			if _boarding.is_empty() and (pending.is_empty() or Game.minutes >= _wait_until):
				for s in pending:
					s.interrupt()
					s.register_missed_work()
				open_door(false)
				state = "closing"
		"closing", "dropping":
			if state == "dropping" and Game.minutes < _unload_until:
				pass
			else:
				open_door(false)
				if _door_t <= 0.0:
					state = "leaving"
		"leaving":
			position.x = move_toward(position.x, END_X, SPEED * dm)
			_spin(dm)
			if is_equal_approx(position.x, END_X):
				state = "idle"
				visible = false
				_engine.stop()


func reset() -> void:
	state = "idle"
	_boarding.clear()
	_door_want = 0.0
	_door_t = 0.0
	visible = false
	if _engine:
		_engine.stop()
	_passengers.clear()


## Portellone: si apre per salire e scendere.
func open_door(on: bool) -> void:
	_door_want = 1.0 if on else 0.0


func _door_tick(dm: float) -> void:
	_door_t = move_toward(_door_t, _door_want, dm * Sim.scene_scale() * 1.6)
	if _door:
		var out := smoothstep(0.0, 0.25, _door_t)
		var slide := smoothstep(0.2, 1.0, _door_t)
		_door.position.z = 1.85 * 0.5 + out * 0.07
		_door.position.x = -0.35 + 0.55 - slide * 0.95


## Dove si sta per salire (fuori dal portellone) e dove si finisce (dentro), nel mondo.
func door_out() -> Vector3:
	return global_transform * Vector3(0.2, 0.0, 0.925 + 0.45)


func door_in() -> Vector3:
	return global_transform * Vector3(0.2, 0.36, 0.2)


func door_sill() -> Vector3:
	return global_transform * Vector3(0.2, 0.34, 0.85)


## Un Sim ha cominciato a salire / ha finito.
func boarding(s, on: bool) -> void:
	if on and not _boarding.has(s):
		_boarding.append(s)
	elif not on:
		_boarding.erase(s)


func _workers() -> Array:
	return Game.sims.filter(func(s): return not s.job.is_empty() and not s.at_work and not Servizi.skips_work(s))


func _spin(dm: float) -> void:
	Veicoli.spin(_body, SPEED * dm)
	if _engine:
		_engine.pitch_scale = 0.9 if state == "waiting" else 1.0


var _body: Node3D


func _build() -> void:
	_body = Veicoli.build("pulmino", Color("#f2c230"), false)
	add_child(_body)
	_door = _body.get_meta("door")
	_engine = Veicoli.engine(_body, 0.9, 0.0)
	_engine.stop()


func _build_old() -> void:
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
