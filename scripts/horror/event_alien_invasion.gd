class_name EventAlienInvasion
extends HorrorEvent
## Invasione aliena: l'astronave sfreccia bassa sopra il lotto spazzando il
## terreno col faro, poi si ferma sopra la casa e sbarca gli alieni.
## Un alieno che tocca un Sim lo paralizza; l'astronave lo raggiunge e lo
## solleva col raggio traente. Un altro Sim può tirarlo giù ("Tira giù!").
## I rapiti tornano al mattino... non sempre.

const DURATION := 5.0 * 60.0
const SKY_PHASE := 45.0
const ABDUCT_TIME := 25.0
const UFO_HEIGHT := 6.0        # abbastanza basso da stare nell'inquadratura
const PASS_HEIGHT := 7.5
const PASS_SPEED := 14.0       # metri al secondo reale durante i passaggi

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
var _search: SpotLight3D
var _hum: AudioStreamPlayer3D
var _phase := "sky"            # sky -> descend -> landed
var _pass_to := Vector3.ZERO
var _next_chirp: Dictionary = {}


func start(resume_until: float = -1.0) -> void:
	id = "alien_invasion"
	title = "Invasione aliena"
	_start = Game.minutes
	ends_at = resume_until if resume_until > 0.0 else Game.minutes + DURATION
	ufo = HorrorFactory.ufo(lot)
	ufo.scale = Vector3.ONE * 0.8
	add_child(ufo)
	_beam = ufo.get_node("Raggio")
	_spot = ufo.get_node("Faro")
	# lo scafo fa ombra sul prato
	for mi in ufo.find_children("*", "MeshInstance3D", true, false):
		if not (mi.name.begins_with("Luce") or mi.name == "Raggio"):
			(mi as MeshInstance3D).cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_ON
	# faro di ricerca che spazza il terreno
	_search = SpotLight3D.new()
	_search.light_color = Color(0.7, 1.0, 0.75)
	_search.light_energy = 14.0
	_search.spot_range = 30.0
	_search.spot_angle = 11.0
	_search.shadow_enabled = true
	add_child(_search)
	_hum = Audio.player_3d("ufo_ronzio", 4.0, 18.0)
	ufo.add_child(_hum)
	_hum.play()
	_new_pass(true)
	if resume_until > 0.0:
		_start -= SKY_PHASE
	Game.notify("Un ronzio fa vibrare i vetri. Qualcosa passa basso sopra la casa, troppo veloce per essere un aereo.")


func tick(dm: float) -> void:
	if Game.minutes >= ends_at:
		over = true
		return
	var elapsed := Game.minutes - _start
	if _phase == "sky":
		if elapsed >= SKY_PHASE and fase >= 3:   # nelle prime fasi passa soltanto, basso, e se ne va
			_phase = "descend"
			ufo.position = Vector3(house_center().x - 22.0, PASS_HEIGHT + 4.0, house_center().y - 10.0)
			var hc := house_center()
			camera.focus_on(Vector3(hc.x, 0, hc.y))
			Game.notify("L'astronave rallenta. Si ferma sopra la casa.")
		return
	if _phase == "descend":
		# di solito scende in tempo reale (_process); se il tempo corre troppo, arriva comunque
		if elapsed >= SKY_PHASE + 15.0:
			_land()
		return
	_tick_aliens(dm)
	_tick_ufo(dm)


## Movimenti "di scena" in tempo reale: restano visibili anche a velocità x6.
func _process(delta: float) -> void:
	if over or ufo == null or Game.speed == 0:
		return
	_t_lights()
	var t := Time.get_ticks_msec() / 1000.0
	# il faro di ricerca disegna cerchi e otto sul terreno
	var aim := Vector3(sin(t * 0.9) * 5.0, -ufo.position.y, cos(t * 1.3) * 4.0)
	if _phase == "sky":
		aim = Vector3(sin(t * 2.0) * 3.0, -ufo.position.y, cos(t * 1.7) * 3.0)
	_search.visible = not _beam.visible
	if _phase == "sky":
		ufo.speed = PASS_SPEED
		if ufo.fly_to(_pass_to, delta):
			_new_pass(false)
	elif _phase == "descend":
		ufo.speed = 7.0
		if ufo.fly_to(_hover_point(), delta):
			_land()
	else:
		for al in aliens:
			if is_instance_valid(al) and t >= float(_next_chirp.get(al, 0.0)):
				_next_chirp[al] = t + randf_range(3.0, 8.0)
				Audio.sfx_at(self, al.global_position + Vector3(0, 1.0, 0), "alieno", 0.0, randf_range(0.85, 1.25))
	ufo.rotation.y = t * 0.9
	_search.position = ufo.position + Vector3(0, -0.7, 0)
	_search.look_at(ufo.position + aim, Vector3.FORWARD)


## Punto di stazionamento: oltre la casa rispetto alla telecamera, così non
## copre l'interno ma resta nell'inquadratura.
var _hover := Vector3.INF


func _hover_point() -> Vector3:
	if _hover == Vector3.INF:
		var hc := house_center()
		var cp := camera.cam.global_position if camera and camera.cam.is_inside_tree() else Vector3(hc.x + 10, 0, hc.y + 10)
		var away := Vector2(hc.x - cp.x, hc.y - cp.z).normalized() * 7.0
		var p := (hc + away).clamp(Vector2(2, 2), Vector2(Lot.SIZE) - Vector2(2, 2))
		_hover = Vector3(p.x, UFO_HEIGHT, p.y)
	return _hover


## Un passaggio radente: entra da un lato del lotto ed esce da quello opposto.
func _new_pass(first: bool) -> void:
	var hc := house_center()
	var a := randf() * TAU
	var dir := Vector3(cos(a), 0, sin(a))
	var side := Vector3(-dir.z, 0, dir.x) * randf_range(-4.0, 4.0)
	var from := Vector3(hc.x, PASS_HEIGHT, hc.y) - dir * 32.0 + side
	_pass_to = Vector3(hc.x, PASS_HEIGHT, hc.y) + dir * 32.0 + side
	ufo.position = from
	if not first:
		director.audio.sting()


func _land() -> void:
	if _phase == "landed":
		return
	_phase = "landed"
	_landed = true
	ufo.position = _hover_point()
	camera.shake(0.18, 1.2)
	_drop_aliens()


func _drop_aliens() -> void:
	director.sting()
	Game.notify("L'astronave è sopra la casa. Qualcosa è sceso nel giardino.")
	for i in [0, 0, 0, 2, 3, 5][fase]:
		var c = random_cell(func(c: Vector2i) -> bool: return lot.is_walkable(c) and not lot.is_indoor(c) and Vector2(c).distance_to(house_center()) < 9.0)
		if c == null:
			continue
		var al := HorrorFactory.alien(lot)
		add_child(al)
		al.position = Lot.cell_center(c)
		aliens.append(al)
		# scendono dall'astronave in una colonna di luce
		if is_inside_tree():
			al.position.y = UFO_HEIGHT - 1.0
			var tw := al.create_tween()
			tw.tween_interval(i * 0.6)
			tw.tween_property(al, "position:y", 0.0, 1.4).set_trans(Tween.TRANS_SINE).set_ease(Tween.EASE_OUT)
	Audio.sfx_at(self, ufo.global_position, "raggio", 4.0)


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
			target.lose_sanity(12.0, "è morto di paura quando l'alieno l'ha toccato.")
			if target.dead:
				continue
			target.stun(40.0)
			target.speak("stunned", 20.0)
			_alien_cool[al] = Game.minutes + 70.0
			Game.notify("Un alieno ha toccato %s. Non riesce più a muoversi." % target.sim_name)
		elif d < 4.0:
			target.scare(al.global_position, 0.7, "alien")
			target.lose_sanity(0.3 * dm, "")


func _tick_ufo(dm: float) -> void:
	# sceglie un bersaglio: prima i paralizzati, poi chi è in giardino
	if _target == null or not is_instance_valid(_target) or _target.dead or not _target.visible:
		_target = null
		if Game.minutes >= _ufo_cool and fase >= 4:   # il raggio solo dall'assedio in poi
			_target = nearest_sim(ufo.position, func(s): return s.is_stunned())
			if _target == null:
				_target = nearest_sim(ufo.position, func(s): return s.lot == lot and not lot.is_indoor(s.cell))
	if _target == null:
		_set_beam(false)
		ufo.speed = 3.0
		ufo.fly_to(_hover_point(), dm)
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
		_target.set_meta("beam_free", true)   # preso dal raggio senza essere paralizzato: può divincolarsi
	# si può scappare: chi è forte (e lucido) si divincola dal raggio
	var esc := (0.015 + float(_target.skills.get("fisico", 0.0)) * 0.006) * clampf(_target.sanity / 100.0 + 0.3, 0.3, 1.3)
	if _target.has_meta("beam_free") and _target.abduct > 0.1 and randf() < esc * dm:
		var t := _target
		Game.notify("%s si divincola dal raggio e ricade sull'erba!" % t.sim_name)
		rescue(t)
		t.lose_sanity(6.0, "")
		return
	_target.abduct += dm / ABDUCT_TIME
	_target.body.set_pose("float")
	_target.position.y = _target.abduct * (UFO_HEIGHT - 2.5)
	if _target.abduct >= 1.0:
		var s := _target
		_target = null
		_set_beam(false)
		abducted.append({"name": s.sim_name, "look": s.look, "job": s.job, "sim": s.serialize()})
		SimLife.deed(s, "alien")
		Game.notify("%s è stato risucchiato nell'astronave." % s.sim_name)
		director.sting()
		s.vanish()
		_ufo_cool = Game.minutes + 30.0


func rescue(target: Sim) -> void:
	if target.abduct <= 0.0 and not target.is_stunned():
		return
	target.remove_meta("beam_free")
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
	if on and not _beam.visible:
		Audio.sfx_at(self, ufo.global_position, "raggio", 6.0, randf_range(0.9, 1.1))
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
	if _hum:
		var tw0 := _hum.create_tween()
		tw0.tween_property(_hum, "pitch_scale", 2.2, 2.5)
	if is_instance_valid(_target):
		_target.abduct = 0.0
		_target.position.y = 0.0
	for al in aliens:
		if is_instance_valid(al):
			al.fade_out(0.8)
	if _search:
		_search.visible = false
	if ufo:
		var tw := ufo.create_tween()
		tw.tween_property(ufo, "position", ufo.position + Vector3(0, 60, 0), 2.5)
		tw.tween_callback(ufo.queue_free)
	if abducted.is_empty():
		Game.notify("L'astronave se ne va. Il cielo torna normale. Quasi.")
		return
	# chi è stato rapito: torna (scosso), non torna più, oppure torna "qualcosa"
	var fake_sent := false
	for a in abducted:
		# di solito si torna; raramente (5%, di più con la mente a pezzi) no
		var san := float(a.sim.get("sanity", 60.0)) if a.sim is Dictionary else 60.0
		var lost := 0.05 + clampf((50.0 - san) / 50.0, 0.0, 1.0) * 0.12
		var r := randf()
		if r < lost:
			director.memorial(a.name)
			Game.notify("%s non è mai tornato. Il cielo è vuoto." % a.name)
		elif r < lost + 0.1 and not fake_sent:
			# torna qualcuno con la sua faccia: diventa l'evento "Il Sim sbagliato"
			fake_sent = true
			director.memorial(a.name)
			director.followup_data = {"name": a.name, "look": a.look}
			set_meta("followup", "doppelganger")
		else:
			var s: Sim = director.respawn_sim(a.name, a.look, Lot.STOP_CELL)
			s.apply_saved(a.sim)
			s.change_lot(lot, Lot.STOP_CELL)
			for k in s.needs:
				s.needs[k] = minf(s.needs[k], 20.0)
			s.sanity = 30.0
			s.speak("stunned", 60.0)
			SimLife.remember(s, "Rapito dagli alieni. Non ricorda niente.", false)
			Game.notify("All'alba %s è tornato, in mezzo al prato. Ha un segno sul collo e non ricorda niente." % a.name)
