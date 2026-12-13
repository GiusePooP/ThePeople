class_name EventMezzanotte
extends HorrorEvent
## Il Signor Mezzanotte (raro, breve). Dopo i dodici rintocchi dell'orologio a
## pendolo, dallo sportello esce un uomo altissimo con un quadrante al posto
## della faccia. Non uccide: fa dispetti. Ruba la cena, rigira le lancette a
## chi dorme, versa il tè addosso, racconta indovinelli senza risposta...
## Ogni dispetto toglie parte di un bisogno (e un po' di sanità mentale).
## All'una e mezza torna nell'orologio. Si manda via prima con "Ferma le
## lancette" sull'orologio.

const DURATION := 90.0
const PRANK_EVERY := 12.0

const PRANKS := [
	{"need": "fame", "amount": 30.0, "text": "Il Signor Mezzanotte ha rubato la cena di %s e l'ha mangiata, piatto compreso."},
	{"need": "energia", "amount": 28.0, "text": "Il Signor Mezzanotte ha rigirato le lancette a %s: si sente come se non dormisse da giorni."},
	{"need": "igiene", "amount": 35.0, "text": "Il Signor Mezzanotte ha versato una tazza di tè freddo addosso a %s. «È l'ora del tè», dice. È sempre l'ora del tè."},
	{"need": "divertimento", "amount": 30.0, "text": "Il Signor Mezzanotte ha raccontato a %s un indovinello che non ha risposta. Ci penserà per giorni."},
	{"need": "vescica", "amount": 35.0, "text": "Il Signor Mezzanotte ha fatto il solletico a %s con le dita lunghissime. Troppo solletico."},
	{"need": "sociale", "amount": 28.0, "text": "Il Signor Mezzanotte ha sussurrato a %s che nessuno gli vuole bene. Per un attimo ci ha creduto."},
	{"need": "comfort", "amount": 30.0, "text": "Il Signor Mezzanotte ha spostato tutti i cuscini di casa sul tetto. %s non trova pace."},
]

var who: HorrorEntity
var clock: Furniture
var _target: Sim = null
var _next_prank := 0.0
var _tick_voice: AudioStreamPlayer3D
var _hands: Node3D
var _leaving := false
var _head: Node3D
var _arms: Array = []
var _tick_t := 0.0


func start(resume_until: float = -1.0) -> void:
	id = "mezzanotte"
	title = "Il Signor Mezzanotte"
	ends_at = resume_until if resume_until > 0.0 else Game.minutes + DURATION
	if resume_until <= 0.0:
		Cucina.spoil(0.8, true)     # a mezzanotte il latte caglia, tutto marcisce di colpo
		Giardino.wither(lot, 0.5)
	var clocks: Array = (Game.piani.all_furniture() if Game.piani else lot.furniture).filter(func(f): return f.def_id == "pendolo")
	clock = clocks[0] if not clocks.is_empty() else null
	if clock == null:
		# senza orologio in casa non c'è nessun Signor Mezzanotte (né il suo ticchettio)
		over = true
		return
	who = HorrorFactory.mezzanotte(lot)
	add_child(who)
	if clock:
		who.global_position = clock.global_position + clock.global_basis.z * 0.8
	else:
		who.position = Lot.cell_center(lot.front_door()[1])
	_hands = who.find_child("Lancette", true, false)
	_head = who.find_child("Testa", true, false)
	_arms = [who.find_child("SpallaS", true, false), who.find_child("SpallaD", true, false)]
	_tick_voice = Audio.player_3d("tic_tac", 3.0, 9.0)
	_tick_voice.position.y = 2.2
	who.add_child(_tick_voice)
	_tick_voice.play()
	_next_prank = Game.minutes + 4.0
	Audio.sfx("risatina", 0.0)
	Game.notify("Il dodicesimo rintocco non finisce. Lo sportello dell'orologio si apre, e ne esce qualcuno molto alto, con un cilindro in testa e un orologio al posto della faccia.")


func tick(dm: float) -> void:
	if who == null:
		over = true
		return
	if Game.minutes >= ends_at and not _leaving:
		_go_home("Il Signor Mezzanotte guarda il suo quadrante, fa un inchino e rientra nell'orologio. Il pendolo riparte.")
	if _leaving:
		var dest := clock.global_position if clock and is_instance_valid(clock) else who.global_position
		if who.fly_to(dest, dm) or not is_instance_valid(clock):
			over = true
		return
	if _target == null or not is_instance_valid(_target) or _target.dead:
		var victims := alive_sims()
		if victims.is_empty():
			return
		_target = victims.pick_random()
	if Game.minutes < _next_prank:
		return
	var p := _target.global_position
	if who.fly_to(p, dm) or who.dist_to(_target) < 0.9:   # sale e scende i piani passando per i solai
		_prank(_target)
		_target = null
		_next_prank = Game.minutes + PRANK_EVERY * randf_range(0.7, 1.3) * (1.4 if fase <= 2 else (0.7 if fase >= 5 else 1.0))


func _process(delta: float) -> void:
	if over or Game.speed == 0 or who == null:
		return
	if _hands:
		_hands.rotation.z -= delta * (6.0 if not _leaving else 1.0)   # le lancette impazzite
	# si muove a scatti, a tempo col ticchettio: la testa scatta di lato ogni mezzo secondo
	_tick_t += delta
	if _tick_t >= 0.5:
		_tick_t = 0.0
		if _head:
			_head.rotation.z = randf_range(-0.5, 0.6) if randf() < 0.35 else _head.rotation.z * 0.5 + 0.1
			_head.rotation.y = randf_range(-0.4, 0.4) if randf() < 0.25 else 0.0
	var t := Time.get_ticks_msec() / 1000.0
	for i in _arms.size():
		if _arms[i]:
			_arms[i].rotation.x = -0.35 + sin(t * 1.3 + i * 2.0) * 0.18
			_arms[i].rotation.z = (-1.0 if i == 0 else 1.0) * (0.12 + absf(sin(t * 0.7 + i)) * 0.15)


func _prank(s: Sim) -> void:
	var pr: Dictionary = PRANKS.pick_random()
	if pr.need == "energia" and s.is_sleeping():
		s.interrupt()
	s.needs[pr.need] = maxf(0.0, s.needs[pr.need] - pr.amount)
	s.lose_sanity(2.0 + fase * 1.5, "è morto di paura davanti al Signor Mezzanotte. Lui si è tolto il cilindro, dispiaciuto.")
	if not s.dead:
		s.scare(who.global_position, 0.5, "what_is")
	Audio.sfx_at(self, who.global_position + Vector3(0, 2.0, 0), "risatina", 2.0, randf_range(0.9, 1.15))
	Game.notify(pr.text % s.sim_name)


## Un Sim ferma le lancette dell'orologio: il Signor Mezzanotte deve tornare dentro.
func stop_clock(by: Sim) -> void:
	by.lose_sanity(5.0, "")
	director.resolve("mezzanotte")
	_go_home("%s blocca il pendolo con la mano. Il Signor Mezzanotte si gira di scatto, il quadrante fermo sulle dodici, e torna nell'orologio senza dire niente." % by.sim_name)


func _go_home(msg: String) -> void:
	if _leaving:
		return
	_leaving = true
	who.speed = 2.5
	Game.notify(msg)


func finish() -> void:
	if _tick_voice:
		_tick_voice.stop()
	if who:
		who.fade_out(0.8)
