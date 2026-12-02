class_name EventHaunting
extends HorrorEvent
## Casa infestata (una notte). Una donna pallida vaga attraverso i muri,
## si lamenta, fa tremolare le luci e accende gli schermi. Ogni tanto compare
## proprio dove sta guardando il giocatore, immobile, a fissarlo: a volte
## sparisce, a volte no (jumpscare). Chi la osserva troppo da vicino se la
## ritrova addosso. Verso le 3 cerca chi dorme: se lo trova addormentato,
## non si sveglierà più. Si scaccia con la preghiera di liberazione alla libreria.
##
## Lamenti, rumori e apparizioni vanno a tempo reale (secondi veri), così
## restano spaventosi anche a velocità x6; si fermano in pausa.

const DURATION := 3.0 * 60.0       # qualche ora, sempre e solo di notte (mezzanotte - 3)
const DAWN := 5.5 * 60.0            # alle 5:30 se ne va comunque
const HUNT_WINDOW := 72.0
const MAX_JUMPSCARES := 3
const JUMPSCARE_GAP := 40.0        # secondi reali tra un jumpscare e l'altro
const STARE_LIMIT := 3.0           # secondi a guardarla da vicino prima che reagisca

var ghost: HorrorEntity
var _goal: Vector3
var _hunting: Sim = null
var _scared: Dictionary = {}
var _hunt_at: float = 0.0
var _hunt_done := false
var _voice: AudioStreamPlayer3D
var _neck: Node3D
var _rt := 0.0
var _next_moan := 3.0
var _next_sound := 9.0
var _next_appear := 25.0
var _appear_until := -1.0
var _appear_scare := false
var _last_js := -999.0
var _js_count := 0
var _stare := 0.0
var _twitch := 0.0
var _flickering: Array = []


func start(resume_until: float = -1.0) -> void:
	id = "haunting"
	title = "Casa infestata"
	ends_at = resume_until if resume_until > 0.0 else Game.minutes + DURATION
	if resume_until <= 0.0:
		Cucina.spoil(0.5, false)    # il fantasma fa andare a male il cibo prima del tempo
	# mai oltre l'alba
	var dawn := floorf(Game.minutes / 1440.0) * 1440.0 + DAWN
	if dawn <= Game.minutes:
		dawn += 1440.0
	if Game.hour_f() >= 20.0 or Game.hour_f() < 5.5:
		ends_at = minf(ends_at, dawn)
	# la caccia è a metà dell'evento (verso le 2 se arriva a mezzanotte)
	_hunt_at = Game.minutes + (ends_at - Game.minutes) * 0.55
	ghost = HorrorFactory.ghost(lot)
	add_child(ghost)
	ghost.position = _random_floor_point()
	_goal = _random_floor_point()
	_neck = ghost.get_node_or_null("Collo")
	_voice = Audio.player_3d("lamento_1", 2.0, 11.0)
	_voice.position.y = 1.6
	ghost.add_child(_voice)
	_next_appear = randf_range(20.0, 35.0)
	Audio.sfx("porta", -2.0)
	Game.notify("Una porta sbatte. La temperatura in casa è scesa di colpo. Qualcuno ha scritto qualcosa sul vetro appannato del bagno.")


func tick(dm: float) -> void:
	if Game.minutes >= ends_at:
		over = true
		return
	ghost.position.y = 0.25 + sin(Time.get_ticks_msec() / 600.0) * 0.08
	if not _hunt_done and Game.minutes >= _hunt_at:
		_hunt(dm)
	elif _appear_until < 0.0:
		_hunting = null
		ghost.speed = 0.8
		if ghost.fly_to(Vector3(_goal.x, ghost.position.y, _goal.z), dm):
			_goal = _random_floor_point()
	for s in alive_sims():
		if ghost.dist_to(s) < 1.6 and Game.minutes - float(_scared.get(s, -999.0)) > 90.0:
			_scared[s] = Game.minutes
			s.scare(ghost.global_position, 1.0, "ghost")
		elif ghost.dist_to(s) < 3.5:
			s.lose_sanity(0.12 * dm, "è impazzito: diceva che la donna pallida non smetteva di fissarlo.")
	if randf() < dm * 0.02:
		director.poltergeist()


# --- tempo reale: suoni, luci, apparizioni ----------------------------------

func _process(delta: float) -> void:
	if over or Game.speed == 0 or ghost == null:
		return
	_rt += delta
	_flicker_lamps()
	_twitch_head(delta)
	if _rt >= _next_moan:
		_next_moan = _rt + randf_range(8.0, 18.0)
		_voice.stream = load("res://assets/audio/sfx/%s.wav" % ["lamento_1", "lamento_2", "lamento_3"].pick_random())
		_voice.pitch_scale = randf_range(0.85, 1.08)
		_voice.play()
	if _rt >= _next_sound:
		_next_sound = _rt + randf_range(12.0, 26.0)
		var snd: String = ["bussare", "porta", "sussurro", "respiro", "sussurro"].pick_random()
		Audio.sfx(snd, -3.0 if snd != "respiro" else 0.0, randf_range(0.9, 1.05))
		if snd == "porta":
			camera.shake(0.12, 0.35)
	# apparizione davanti alla telecamera
	if _appear_until < 0.0 and _rt >= _next_appear and _hunting == null:
		_appear()
	elif _appear_until >= 0.0 and _rt >= _appear_until:
		_appear_until = -1.0
		_next_appear = _rt + randf_range(30.0, 60.0)
		if _appear_scare and _can_jumpscare():
			_jumpscare()
		else:
			Audio.sfx("sting_3", -8.0, 0.7)
		ghost.position = _random_floor_point()   # e non c'è più
		_goal = _random_floor_point()
	# guardarla troppo da vicino
	var near: bool = in_view(ghost.global_position + Vector3(0, 1.2, 0)) and camera.dist < 11.0 \
		and Vector2(ghost.position.x, ghost.position.z).distance_to(Vector2(camera.target.x, camera.target.z)) < 6.0
	if near and _appear_until < 0.0:
		_stare += delta
		if _stare >= STARE_LIMIT and _can_jumpscare():
			_stare = 0.0
			ghost.face(camera.cam.global_position)
			_jumpscare()
			ghost.position = _random_floor_point()
	else:
		_stare = maxf(0.0, _stare - delta * 0.5)


func _appear() -> void:
	var t := camera.target
	var best = null
	for i in 40:
		var c := Vector2i(int(t.x) + randi_range(-4, 4), int(t.z) + randi_range(-4, 4))
		if not lot.floors.has(c):
			continue
		var p := Lot.cell_center(c)
		if in_view(p + Vector3(0, 1.0, 0)) and in_view(p):
			best = p
			break
	if best == null:
		_next_appear = _rt + 8.0
		return
	ghost.position = Vector3(best.x, ghost.position.y, best.z)
	ghost.face(camera.cam.global_position)
	_appear_until = _rt + randf_range(1.8, 3.4)
	_appear_scare = randf() < 0.5
	Audio.sfx("respiro", 2.0)
	Audio.sfx("sting_2", -6.0, 0.8)


func _can_jumpscare() -> bool:
	return _js_count < MAX_JUMPSCARES and _rt - _last_js >= JUMPSCARE_GAP and _rt > 12.0 \
		and not director.jumpscare.is_playing()


func _jumpscare() -> void:
	_js_count += 1
	_last_js = _rt
	director.scare_player()


func _twitch_head(delta: float) -> void:
	if _neck == null:
		return
	_twitch -= delta
	if _twitch <= 0.0:
		_twitch = randf_range(0.08, 2.2) if randf() < 0.7 else randf_range(0.04, 0.1)
		_neck.rotation = Vector3(0.25 + randf_range(-0.2, 0.35), randf_range(-0.6, 0.6) if randf() < 0.3 else 0.0, 0.3 + randf_range(-0.5, 0.5))


func _flicker_lamps() -> void:
	for f in _flickering:
		if is_instance_valid(f):
			f.set_light_level(1.0)
	_flickering.clear()
	for f in lot.furniture:
		if f.has_light() and Vector2(f.position.x, f.position.z).distance_to(Vector2(ghost.position.x, ghost.position.z)) < 3.5:
			f.set_light_level(0.03 if randf() < 0.35 else randf_range(0.3, 1.3))
			_flickering.append(f)


# --- la caccia delle 3 ------------------------------------------------------

func _hunt(dm: float) -> void:
	if Game.minutes > _hunt_at + HUNT_WINDOW:
		_hunt_done = true
		_hunting = null
		return
	if _hunting == null or not is_instance_valid(_hunting) or _hunting.dead:
		_hunting = null
		var sleepers := alive_sims().filter(func(s): return _sleeping(s))
		if sleepers.is_empty():
			return
		_hunting = sleepers.pick_random()
		Audio.sfx_at(self, ghost.global_position + Vector3(0, 1.5, 0), "urlo", 6.0)
		Audio.sfx("urlo", -10.0, 0.8)
		Game.notify("Fa freddo. Molto freddo. Qualcuno sta respirando vicino al letto di %s." % _hunting.sim_name)
	_appear_until = -1.0
	ghost.speed = 1.3
	var p := _hunting.global_position
	ghost.fly_to(Vector3(p.x, ghost.position.y, p.z), dm)
	if ghost.dist_to(_hunting) < 0.7:
		if _sleeping(_hunting):
			director.scare_player()
			if randf() < 0.25 and _hunting.sanity < 70.0:
				_hunting.die("ha avuto un infarto nel sonno. Aveva gli occhi spalancati.")
			else:
				_hunting.interrupt()
				_hunting.lose_sanity(55.0, "si è svegliato con lei sopra il letto. Il cuore non ha retto.")
				if not _hunting.dead:
					_hunting.scare(ghost.global_position, 1.2, "ghost")
					Game.notify("%s si sveglia urlando: la donna pallida era sopra di lui." % _hunting.sim_name)
		else:
			_hunting.scare(ghost.global_position, 1.2, "no")
			Audio.sfx_at(self, ghost.global_position + Vector3(0, 1.5, 0), "urlo", 4.0, 0.9)
		_hunting = null
		_hunt_done = true
		_goal = _random_floor_point()


func _sleeping(s: Sim) -> bool:
	return s.current != null and s.current.state == "do" and s.current.pose in ["lie", "doze"]


func exorcise(by: Sim) -> void:
	Audio.sfx("urlo", 0.0, 0.7)
	Game.notify("%s finisce la preghiera. Un urlo attraversa i muri, poi silenzio. La casa sembra più leggera." % by.sim_name)
	over = true


func _random_floor_point() -> Vector3:
	if lot.floors.is_empty():
		return Lot.cell_center(Vector2i(randi() % Lot.SIZE.x, randi() % Lot.SIZE.y))
	var c: Vector2i = lot.floors.keys().pick_random()
	return Lot.cell_center(c)


func finish() -> void:
	for f in _flickering:
		if is_instance_valid(f):
			f.set_light_level(1.0)
	_flickering.clear()
	if _voice:
		_voice.stop()
	if ghost:
		ghost.fade_out(1.0)
	if Game.minutes >= ends_at:
		Game.notify("Il freddo se n'è andato. Per ora.")
