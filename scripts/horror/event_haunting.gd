class_name EventHaunting
extends HorrorEvent
## Casa infestata (due notti): un fantasma vaga attraverso i muri, gli oggetti
## si accendono da soli. Alle 3:00 il fantasma cerca chi dorme: se lo trova
## ancora addormentato, non si sveglierà più. Si scaccia recitando una
## preghiera di liberazione alla libreria.

const DURATION := 48.0 * 60.0

var ghost: HorrorEntity
var _goal: Vector3
var _hunting: Sim = null
var _scared: Dictionary = {}


func start(resume_until: float = -1.0) -> void:
	id = "haunting"
	title = "Casa infestata"
	ends_at = resume_until if resume_until > 0.0 else Game.minutes + DURATION
	ghost = HorrorFactory.ghost(lot)
	add_child(ghost)
	ghost.position = _random_floor_point()
	_goal = _random_floor_point()
	Game.notify("La temperatura in casa è scesa di colpo. Qualcuno ha scritto qualcosa sul vetro appannato del bagno.")


func is_night() -> bool:
	var h := hour()
	return h >= 21.0 or h < 6.0


func tick(dm: float) -> void:
	if Game.minutes >= ends_at:
		over = true
		return
	var night := is_night()
	ghost.visible = night or randf() < 0.002
	ghost.position.y = 0.25 + sin(Time.get_ticks_msec() / 600.0) * 0.08
	var h := hour()
	if h >= 3.0 and h < 4.2 and night:
		_hunt(dm)
	else:
		_hunting = null
		ghost.speed = 0.8
		if ghost.fly_to(Vector3(_goal.x, ghost.position.y, _goal.z), dm):
			_goal = _random_floor_point()
	if not night:
		return
	for s in alive_sims():
		if ghost.dist_to(s) < 1.6 and Game.minutes - float(_scared.get(s, -999.0)) > 90.0:
			_scared[s] = Game.minutes
			s.scare(ghost.global_position, 1.0, "Un fantasma!")
	# poltergeist
	if randf() < dm * 0.02:
		director.poltergeist()


func _hunt(dm: float) -> void:
	if _hunting == null or not is_instance_valid(_hunting) or _hunting.dead:
		_hunting = null
		var sleepers := alive_sims().filter(func(s): return _sleeping(s))
		if sleepers.is_empty():
			return
		_hunting = sleepers.pick_random()
		Game.notify("Fa freddo. Molto freddo. Qualcuno sta respirando vicino al letto di %s." % _hunting.sim_name)
	ghost.speed = 1.3
	ghost.visible = true
	var p := _hunting.global_position
	ghost.fly_to(Vector3(p.x, ghost.position.y, p.z), dm)
	if ghost.dist_to(_hunting) < 0.7:
		if _sleeping(_hunting):
			_hunting.die("è morto nel sonno. Aveva gli occhi spalancati.")
			director.sting()
		else:
			_hunting.scare(ghost.global_position, 1.2, "NO!")
		_hunting = null
		_goal = _random_floor_point()


func _sleeping(s: Sim) -> bool:
	return s.current != null and s.current.state == "do" and s.current.pose in ["lie", "doze"]


func exorcise(by: Sim) -> void:
	Game.notify("%s finisce la preghiera. Una porta sbatte, poi silenzio. La casa sembra più leggera." % by.sim_name)
	over = true


func _random_floor_point() -> Vector3:
	if lot.floors.is_empty():
		return Lot.cell_center(Vector2i(randi() % Lot.SIZE.x, randi() % Lot.SIZE.y))
	var c: Vector2i = lot.floors.keys().pick_random()
	return Lot.cell_center(c)


func finish() -> void:
	if ghost:
		ghost.fade_out(1.0)
	if Game.minutes >= ends_at:
		Game.notify("Il freddo se n'è andato. Per ora.")
