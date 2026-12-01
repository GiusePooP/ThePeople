class_name EventAlienInvasion
extends HorrorEvent
## Invasione aliena: luci nel cielo, poi l'astronave scende e sbarca gli alieni.
## Un alieno che tocca un Sim lo paralizza; l'astronave lo raggiunge e lo
## solleva col raggio traente. Un altro Sim può tirarlo giù ("Tira giù!").
## I rapiti tornano al mattino... non sempre.

const DURATION := 7.0 * 60.0
const SKY_PHASE := 90.0
const ABDUCT_TIME := 25.0
const UFO_HEIGHT := 10.0

var ufo: HorrorEntity
var aliens: Array[HorrorEntity] = []
var abducted: Array = []          # [{"name", "look", "job"}]
var _start: float = 0.0
var _landed := false
var _target: Sim = null
var _alien_cool: Dictionary = {}  # alieno -> minuto in cui può riattaccare
var _ufo_cool: float = 0.0
var _beam: MeshInstance3D
var _spot: SpotLight3D


func start(resume_until: float = -1.0) -> void:
	id = "alien_invasion"
	title = "Invasione aliena"
	_start = Game.minutes
	ends_at = resume_until if resume_until > 0.0 else Game.minutes + DURATION
	ufo = HorrorFactory.ufo(lot)
	add_child(ufo)
	ufo.position = Vector3(-30, 45, -20)
	_beam = ufo.get_node("Raggio")
	_spot = ufo.get_node("Faro")
	if resume_until > 0.0:
		_start -= SKY_PHASE
	Game.notify("Luci strane nel cielo. Si muovono in un modo in cui niente dovrebbe muoversi.")


func tick(dm: float) -> void:
	_t_lights()
	if Game.minutes >= ends_at:
		over = true
		return
	var elapsed := Game.minutes - _start
	if elapsed < SKY_PHASE:
		var a := elapsed * 0.08
		ufo.speed = 20.0
		ufo.fly_to(Vector3(12 + cos(a) * 35.0, 40, 10 + sin(a * 1.7) * 25.0), dm)
		return
	if not _landed:
		var over_lot := Vector3(house_center().x, UFO_HEIGHT, house_center().y)
		ufo.speed = 8.0
		if ufo.fly_to(over_lot, dm):
			_landed = true
			_drop_aliens()
		return
	_tick_aliens(dm)
	_tick_ufo(dm)


func _drop_aliens() -> void:
	director.sting()
	Game.notify("L'astronave è sopra la casa. Qualcosa è sceso nel giardino.")
	for i in 3:
		var c = random_cell(func(c: Vector2i) -> bool: return lot.is_walkable(c) and not lot.is_indoor(c) and Vector2(c).distance_to(house_center()) < 9.0)
		if c == null:
			continue
		var al := HorrorFactory.alien(lot)
		add_child(al)
		al.position = Lot.cell_center(c)
		aliens.append(al)


func _tick_aliens(dm: float) -> void:
	for al in aliens:
		if Game.minutes < float(_alien_cool.get(al, 0.0)):
			# dopo un attacco si allontana a ispezionare il giardino
			continue
		var target := nearest_sim(al.position, func(s): return not s.is_stunned() and s.abduct <= 0.0)
		if target == null:
			continue
		al.walk_to(sim_goals(target), dm)
		var d := al.dist_to(target)
		if d < 0.9:
			target.stun(40.0)
			target.speak("stunned", 20.0)
			_alien_cool[al] = Game.minutes + 70.0
			Game.notify("Un alieno ha toccato %s. Non riesce più a muoversi." % target.sim_name)
		elif d < 4.0:
			target.scare(al.global_position, 0.7, "alien")


func _tick_ufo(dm: float) -> void:
	# sceglie un bersaglio: prima i paralizzati, poi chi è in giardino
	if _target == null or not is_instance_valid(_target) or _target.dead or not _target.visible:
		_target = null
		if Game.minutes >= _ufo_cool:
			_target = nearest_sim(ufo.position, func(s): return s.is_stunned())
			if _target == null:
				_target = nearest_sim(ufo.position, func(s): return not lot.is_indoor(s.cell))
	if _target == null:
		_set_beam(false)
		ufo.speed = 3.0
		ufo.fly_to(Vector3(house_center().x, UFO_HEIGHT, house_center().y), dm)
		return
	var above := Vector3(_target.position.x, UFO_HEIGHT, _target.position.z)
	ufo.speed = 5.0
	var arrived := ufo.fly_to(above, dm)
	if not arrived and ufo.position.distance_to(above) > 1.2:
		_set_beam(false)
		return
	_set_beam(true)
	if not _target.is_stunned():
		_target.stun(ABDUCT_TIME + 5.0)
	_target.abduct += dm / ABDUCT_TIME
	_target.body.set_pose("float")
	_target.position.y = _target.abduct * (UFO_HEIGHT - 2.5)
	if _target.abduct >= 1.0:
		var s := _target
		_target = null
		_set_beam(false)
		abducted.append({"name": s.sim_name, "look": s.look, "job": s.job})
		Game.notify("%s è stato risucchiato nell'astronave." % s.sim_name)
		director.sting()
		s.vanish()
		_ufo_cool = Game.minutes + 30.0


func rescue(target: Sim) -> void:
	if target.abduct <= 0.0 and not target.is_stunned():
		return
	target.abduct = 0.0
	target.position.y = 0.0
	target.interrupt()
	target.speak("thanks", 15.0)
	if _target == target:
		_target = null
	_set_beam(false)
	_ufo_cool = Game.minutes + 45.0
	Game.notify("%s è stato tirato giù appena in tempo!" % target.sim_name)


func _set_beam(on: bool) -> void:
	_beam.visible = on
	_spot.visible = on
	if on:
		var h := ufo.position.y
		_beam.scale = Vector3(1, h, 1)
		_beam.position.y = -h * 0.5


func _t_lights() -> void:
	if ufo == null:
		return
	var k := int(Time.get_ticks_msec() / 150.0)
	for i in 10:
		var n := ufo.get_node_or_null("Luce%d" % i)
		if n:
			n.visible = (i + k) % 3 != 0


func finish() -> void:
	if is_instance_valid(_target):
		_target.abduct = 0.0
		_target.position.y = 0.0
	for al in aliens:
		if is_instance_valid(al):
			al.fade_out(0.8)
	if ufo:
		var tw := ufo.create_tween()
		tw.tween_property(ufo, "position", ufo.position + Vector3(0, 60, 0), 2.5)
		tw.tween_callback(ufo.queue_free)
	if abducted.is_empty():
		Game.notify("L'astronave se ne va. Il cielo torna normale. Quasi.")
		return
	for a in abducted:
		if randf() < 0.5:
			var s: Sim = director.respawn_sim(a.name, a.look, Lot.STOP_CELL)
			s.job = a.job
			for k in s.needs:
				s.needs[k] = 12.0
			s.speak("stunned", 60.0)
			Game.notify("All'alba %s è tornato, in mezzo al prato. Non ricorda niente. Non sbatte le palpebre." % a.name)
		else:
			director.memorial(a.name)
			Game.notify("%s non è mai tornato." % a.name)
