class_name EventDoppelganger
extends HorrorEvent
## Il Sim sbagliato. Una cosa che indossa la faccia di un familiare.
## Arriva in due modi:
##  - "bussa" (di notte): qualcuno bussa e chiama con la voce di un familiare
##    che invece è in casa. Se un Sim gli apre, entra. Se nessuno apre, bussa,
##    poi si sposta davanti alle finestre a fissare dentro; all'alba se ne va.
##  - "ritorno" (dopo l'invasione aliena): il rapito "torna a casa". Non è lui.
## Non si può controllare: gira per casa, fissa la telecamera, parla al
## contrario e logora la sanità mentale di chi gli sta vicino. La notte si china
## su chi dorme. Si caccia con "Caccia via" (costa sanità mentale a chi lo fa).

const KNOCK_UNTIL_HOUR := 6.0
const DRAIN_DIST := 2.5

var mode := "bussa"
var fake: Sim = null
var copied: String = ""
var phase := "outside"           # outside -> inside -> hunting -> leaving
var door: Array = []
var _rt := 0.0
var _next_knock := 2.0
var _next_window := 0.0
var _wander_at := 0.0
var _victim: Sim = null
var _hunt_from := 0.0
var _resume := false


## Dati per il modo "ritorno": {"name", "look"} del rapito.
var returned: Dictionary = {}


func start(resume_until: float = -1.0) -> void:
	id = "doppelganger"
	title = "Il Sim sbagliato"
	door = lot.front_door()
	if not returned.is_empty():
		mode = "ritorno"
	var look: Dictionary
	if mode == "ritorno":
		copied = returned.name
		look = returned.look
	else:
		var fam := alive_sims().filter(func(s): return not s.is_fake)
		if fam.is_empty():
			fam = Game.sims.filter(func(s): return not s.dead)
		if fam.is_empty():
			over = true
			return
		var who: Sim = fam.pick_random()
		copied = who.sim_name
		look = who.look
	fake = director.spawn_npc(copied, look, door[0] if mode == "bussa" else Lot.STOP_CELL)
	fake.make_fake()
	fake.set_meta("doppelganger", true)
	# fino alla notte successiva (e comunque il regista lo chiude dopo 18 ore al massimo)
	var next_dawn := floorf(Game.minutes / 1440.0) * 1440.0 + KNOCK_UNTIL_HOUR * 60.0
	if next_dawn <= Game.minutes + 120.0:
		next_dawn += 1440.0
	ends_at = resume_until if resume_until > 0.0 else next_dawn
	_hunt_from = floorf(Game.minutes / 1440.0) * 1440.0 + 1440.0 + 60.0   # dall'1 di notte
	if Game.hour_f() >= 21.0 or Game.hour_f() < 1.0:
		_hunt_from = minf(_hunt_from, Game.minutes + 150.0)
	if mode == "ritorno":
		phase = "inside"
		_wander_at = Game.minutes + 20.0
		fake.speak("home", 8.0, true)
		Game.notify("%s è tornato. È in mezzo al prato, sorride. Non sbatte le palpebre. E non risponde quando lo chiami." % copied)
	else:
		fake.rotation.y = 0.0
		_face_house()
		Audio.sfx("bussare", 0.0)
		Game.notify("Bussano alla porta. «Sono io, %s! Fammi entrare!» Ma %s è in casa." % [copied, copied])


func tick(dm: float) -> void:
	if over:
		return
	if fake == null or not is_instance_valid(fake) or fake.dead:
		over = true
		return
	fake.tick(dm)
	if Game.minutes >= ends_at and phase != "hunting":
		_leave("All'alba %s non c'è più. Sul vialetto restano impronte di piedi nudi, troppo lunghe." % copied)
		return
	# chi gli sta vicino perde la ragione
	for s in alive_sims():
		if s.position.distance_to(fake.position) < DRAIN_DIST:
			s.lose_sanity(0.35 * dm, "è impazzito dopo aver guardato troppo a lungo l'altro %s." % copied)
	match phase:
		"outside":
			if Game.minutes >= _next_window:
				_next_window = Game.minutes + randf_range(50.0, 90.0)
				_move_outside()
		"inside":
			if Game.minutes >= _wander_at and fake.current == null:
				_wander_at = Game.minutes + randf_range(25.0, 60.0)
				_wander()
			if Game.minutes >= _hunt_from:
				var sleepers := alive_sims().filter(func(s): return s.is_sleeping())
				if not sleepers.is_empty():
					_victim = sleepers.pick_random()
					phase = "hunting"
					fake.interrupt()
					Game.notify("Si sentono passi lenti nel corridoio. Si fermano davanti a %s, che dorme." % _victim.sim_name)
		"hunting":
			_hunt()
		"leaving":
			if fake.current == null:
				fake.vanish()
				over = true


## Bussa e chiama in tempo reale (resta inquietante anche a velocità alta).
func _process(delta: float) -> void:
	if over or phase != "outside" or Game.speed == 0 or fake == null or not is_instance_valid(fake):
		return
	_rt += delta
	if _rt >= _next_knock:
		_next_knock = _rt + randf_range(7.0, 14.0)
		Audio.sfx_at(self, fake.global_position + Vector3(0, 1.4, 0), "bussare", 4.0, randf_range(0.9, 1.1))
		fake.speak("knock", 4.0, true)


## Un Sim apre la porta: la cosa entra.
func let_in(by: Sim) -> void:
	if phase != "outside":
		return
	phase = "inside"
	Audio.sfx("porta", -2.0, 0.8)
	by.lose_sanity(10.0, "")
	_wander_at = Game.minutes + 10.0
	fake.enqueue(SimAction.goto(door[1]))
	Game.notify("%s apre la porta. Fuori c'è %s, che entra senza dire niente. Il vero %s è ancora in casa." % [by.sim_name, copied, copied])


func banish(by: Sim, target: Sim) -> void:
	if target != fake:
		return
	by.lose_sanity(15.0, "è morto di terrore guardando la cosa in faccia.")
	Game.notify("%s urla contro l'altro %s. La cosa apre la bocca troppo, molto più del possibile... e si scioglie in fumo nero." % [by.sim_name, copied])
	SimLife.remember(by, "Ha cacciato la cosa con la faccia di %s." % copied, true)
	fake.vanish()
	over = true


func _hunt() -> void:
	if _victim == null or not is_instance_valid(_victim) or _victim.dead:
		_leave("")
		return
	if fake.position.distance_to(_victim.position) < 1.3:
		if _victim.is_sleeping() and randf() < 0.6:
			_victim.die("è stato ucciso nel sonno. Chi l'ha visto giura che l'assassino aveva la faccia di %s." % copied)
			director.scare_player()
		else:
			_victim.interrupt()
			_victim.lose_sanity(45.0, "si è svegliato con la propria faccia a un palmo dal naso. Il cuore non ha retto.")
			if not _victim.dead:
				_victim.scare(fake.global_position, 1.0, "no")
				Game.notify("%s si sveglia di colpo: c'è %s chino sul letto, immobile, che lo fissa." % [_victim.sim_name, copied])
		_leave("La porta d'ingresso sbatte. %s se n'è andato nella notte." % copied)
		return
	if fake.current == null:
		var goals: Array = lot.free_neighbors(_victim.cell)
		if goals.is_empty():
			goals = [_victim.cell]
		fake.enqueue(SimAction.goto(goals.pick_random()))


func _leave(msg: String) -> void:
	if phase == "leaving":
		return
	phase = "leaving"
	if msg != "":
		Game.notify(msg)
	fake.interrupt()
	fake.enqueue(SimAction.goto(Lot.STOP_CELL + Vector2i(0, 0)))


func _wander() -> void:
	if lot.floors.is_empty():
		return
	var c: Vector2i = lot.floors.keys().pick_random()
	if lot.is_walkable(c):
		fake.enqueue(SimAction.goto(c))


## Fuori: davanti alla porta o a una finestra, a fissare dentro.
func _move_outside() -> void:
	var spots: Array = [door[0]]
	for e in lot.walls:
		if lot.walls[e].type == "window":
			for c in Lot.edge_cells(e):
				if Lot.in_bounds(c) and not lot.is_indoor(c) and lot.is_walkable(c):
					spots.append(c)
	fake.teleport(spots.pick_random())
	_face_house()
	Audio.sfx("sting_2", -10.0, 0.7)


func _face_house() -> void:
	var hc := house_center()
	fake.rotation.y = atan2(hc.x - fake.position.x, hc.y - fake.position.z)


func finish() -> void:
	if fake and is_instance_valid(fake) and not fake.dead:
		fake.vanish()
