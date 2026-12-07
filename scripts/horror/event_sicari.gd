class_name EventSicari
extends HorrorEvent
## Il culmine dell'hacker: di notte un'auto scura si ferma davanti a casa e ne
## scendono due uomini. Bussano. Qualcuno deve aprire: affrontarli (conta il
## Fisico, un po' la Logica) o pagare una cifra alta (e torneranno). Chi perde
## viene ucciso, o portato via (al massimo un rapimento per famiglia).

const KNOCK_AFTER := 20.0
const LEAVE_AFTER := 15.0

var men: Array = []
var _asked := false
var _ask_at := 0.0
var _leave_at := -1.0
var _rt := 0.0
var _next_knock := 0.0


func start(resume_until: float = -1.0) -> void:
	id = "hacker"
	title = "I sicari"
	if resume_until > 0.0:
		over = true      # da un salvataggio non tornano: torneranno un'altra notte
		return
	ends_at = Game.minutes + 120.0
	var door: Array = lot.front_door()
	for i in 2:
		var look := SimLook.random("uomo")
		look.top_color = Color("#1c1c20")
		look.bottom_color = Color("#141416")
		look.beard = "nessuna"
		var c: Vector2i = Lot.STOP_CELL + Vector2i(i, 0)
		var m: Sim = director.spawn_npc("Sconosciuto %d" % (i + 1), look, c)
		m.set_meta("sicario", true)
		men.append(m)
		if not door.is_empty():
			m.enqueue(SimAction.goto(door[0] + Vector2i(i, 0) if lot.is_walkable(door[0] + Vector2i(i, 0)) else door[0]))
	_ask_at = Game.minutes + KNOCK_AFTER
	Audio.sfx("sting_2", -4.0, 0.7)
	Game.notify("Un'auto scura si ferma davanti a casa, a fari spenti. Scendono due uomini in impermeabile. Camminano verso la porta.")


func tick(dm: float) -> void:
	if over:
		return
	for m in men:
		if is_instance_valid(m) and not m.dead:
			m.tick(dm)
	if _leave_at > 0.0:
		if Game.minutes >= _leave_at:
			over = true
		return
	if not _asked and Game.minutes >= _ask_at:
		_asked = true
		_confront()


## Bussano in tempo reale (si sente anche a velocità alta).
func _process(delta: float) -> void:
	if over or _asked or Game.speed == 0 or men.is_empty():
		return
	_rt += delta
	if _rt >= _next_knock:
		_next_knock = _rt + randf_range(4.0, 7.0)
		var m: Sim = men[0]
		if is_instance_valid(m):
			Audio.sfx_at(self, m.global_position + Vector3(0, 1.4, 0), "bussare", 6.0, 0.8)


## Chi va ad aprire: il Sim selezionato se è sveglio in casa, se no il più forte.
func defender() -> Sim:
	var fam: Array = alive_sims().filter(func(s): return not s.is_fake and not s.npc)
	if fam.is_empty():
		return null
	if Game.selected_sim in fam and not Game.selected_sim.is_sleeping():
		return Game.selected_sim
	fam.sort_custom(func(a, b): return float(a.skills.get("fisico", 0.0)) > float(b.skills.get("fisico", 0.0)))
	var s: Sim = fam[0]
	if s.is_sleeping():
		s.interrupt()
	return s


func _confront() -> void:
	var s := defender()
	if s == null:
		Game.notify("Bussano a lungo. Nessuno apre. Poi l'auto scura riparte.")
		_depart()
		return
	var h: Hacker = director.hacker
	var amount := h.pay_amount()
	var t := "Bussano. %s apre la porta con la catenella. Due uomini, impermeabili scuri, guanti. «Ci manda un amico che vi conosce bene. Possiamo parlarne... o no.» Vogliono %s." % [s.sim_name, Game.format_money(amount)]
	var opts: Array = [
		{"label": "Affrontali (Fisico %d)" % int(s.skills.get("fisico", 0.0)), "fn": func(): return _done(h.fight(s))},
		{"label": "Paga (%s)" % Game.format_money(amount), "off": Game.money < amount, "fn": func(): return _done(h.pay_hitmen(s))},
	]
	ChoiceUi.ask("I sicari", t, opts, 1 if Game.money >= amount else 0)


func _done(text: String) -> String:
	_depart()
	return text


func _depart() -> void:
	_leave_at = Game.minutes + LEAVE_AFTER
	for m in men:
		if is_instance_valid(m) and not m.dead:
			m.interrupt()
			m.enqueue(SimAction.goto(Lot.STOP_CELL))


func finish() -> void:
	for m in men:
		if is_instance_valid(m) and not m.dead:
			m.vanish()
	men.clear()
