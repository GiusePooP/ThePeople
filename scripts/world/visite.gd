class_name Visite
extends RefCounted
## Le visite in stile primo The Sims, oltre a postino, giornali e vicini:
## - i passanti sul marciapiede (ogni tanto un vicino conosciuto che saluta);
## - il fattorino della pizza ordinata al telefono;
## - la donna delle pulizie, che passa ogni mattina finché è assunta;
## - il ladro di notte, l'antifurto e la volante della polizia.
## I personaggi sono "camminatori" del Quartiere: qui c'è quello che fanno.

const PIZZA_PRICE := 40
const PIZZA_WAIT := 50.0          # minuti di gioco tra la telefonata e il campanello
const MAID_PRICE := 50
const MAID_HOUR := 9
const MAID_SHIFT := 180.0         # minuti al massimo per visita
const THIEF_MIN_DAY := 3
const THIEF_STEAL := ["tv", "tv_lcd", "arcade", "radio", "macchina_cucire", "microscopio", "stereo", "computer", "telescopio", "scultura", "acquario", "pendolo", "scacchiera", "cavalletto", "lampada_arco", "lampadario", "specchio", "panca_pesi"]

static var q: Quartiere


static func state() -> Dictionary:
	return Servizi.state()


# --- orari ----------------------------------------------------------------------

static func on_hour(day: int, hour: int) -> void:
	if q == null or Game.sims.is_empty():
		return
	var busy := q._busy()
	if not busy and hour >= 7 and hour <= 20 and randf() < 0.35 * Game.society():
		passerby()
	if bool(state().get("maid", false)) and hour == MAID_HOUR and not busy:
		maid()
	if hour == 2 and not busy and day >= THIEF_MIN_DAY and randf() < 0.06 * Game.society() and not _has("ladro"):
		thief()


## Ogni minuto: la pizza che arriva.
static func tick() -> void:
	if q == null:
		return
	for w in q._walkers.duplicate():
		if w.role == "ladro":
			thief_tick(w)
	var st := state()
	if st.has("pizza_at") and Game.minutes >= float(st.pizza_at):
		st.erase("pizza_at")
		pizza_guy()


static func _has(role: String) -> bool:
	return q._walkers.any(func(w): return w.role == role and w.stage != "leave")


static func _exit_cell(w: Dictionary) -> Vector2i:
	return Vector2i(Lot.SIZE.x - 1 if w.left else 0, Lot.STOP_CELL.y)


# --- telefono -------------------------------------------------------------------

static func order_pizza(sim: Sim) -> void:
	var st := state()
	if st.has("pizza_at") or _has("pizza"):
		Game.notify("La pizza è già stata ordinata: arriva a momenti.")
		return
	if Game.hour_f() >= 23.5 or Game.hour_f() < 11.0:
		Game.notify("La pizzeria «Da Gennaro» a quest'ora è chiusa. Risponde la segreteria: «Riapriamo alle 11.»")
		return
	st.pizza_at = Game.minutes + PIZZA_WAIT
	Game.notify("%s ordina una pizza famiglia alla pizzeria «Da Gennaro»: arriva tra circa un'ora (%s alla consegna)." % [sim.sim_name, Game.format_money(PIZZA_PRICE)])


static func paper_off() -> bool:
	return q != null and bool(state().get("no_paper", false))


static func toggle_paper(sim: Sim) -> void:
	var st := state()
	if bool(st.get("no_paper", false)):
		ChoiceUi.ask("Giornale", "La consegna del giornale è sospesa. Vuoi riattivarla? Il ragazzo dei giornali passa nei giorni feriali alle 7.", [
			{"label": "Sì, riattiva", "fn": func():
				st.no_paper = false
				Game.notify("%s riattiva l'abbonamento: da domani il giornale arriva di nuovo davanti alla porta." % sim.sim_name)},
			{"label": "No", "fn": func(): pass}], 0)
	else:
		ChoiceUi.ask("Giornale", "Il ragazzo dei giornali passa nei giorni feriali alle 7. Vuoi annullare la consegna?", [
			{"label": "Sì, annulla", "fn": func():
				st.no_paper = true
				Game.notify("%s disdice il giornale. Niente più rotoli sul vialetto." % sim.sim_name)},
			{"label": "No", "fn": func(): pass}], 1)


static func toggle_maid(sim: Sim) -> void:
	var st := state()
	if bool(st.get("maid", false)):
		ChoiceUi.ask("Donna delle pulizie", "La donna delle pulizie passa ogni mattina alle %d. Vuoi disdirla?" % MAID_HOUR, [
			{"label": "Sì, disdici", "fn": func():
				st.maid = false
				Game.notify("%s disdice la donna delle pulizie. «Mi raccomando, i piatti nel lavello.»" % sim.sim_name)},
			{"label": "No", "fn": func(): pass}], 1)
	else:
		ChoiceUi.ask("Donna delle pulizie", "Una donna delle pulizie passerà ogni mattina alle %d: lava i piatti, asciuga le pozzanghere e butta i giornali. Costa %s a visita." % [MAID_HOUR, Game.format_money(MAID_PRICE)], [
			{"label": "Assumila", "fn": func():
				st.maid = true
				Game.notify("%s assume la donna delle pulizie: da domani passa alle %d." % [sim.sim_name, MAID_HOUR])},
			{"label": "No", "fn": func(): pass}], 0)


## La polizia chiamata al telefono mentre c'è un ladro in casa: arriva subito.
static func police_for_thief(sim: Sim) -> bool:
	if not _has("ladro"):
		return false
	Game.notify("%s chiama la polizia sussurrando. «Restate dove siete, arriviamo.»" % sim.sim_name)
	police()
	return true


# --- passanti -------------------------------------------------------------------

static func passerby() -> void:
	if q._walkers.filter(func(w): return w.role == "passante").size() >= 2:
		return
	var known := Game.neighbors.filter(func(e): return e.get("met", false) and float(e.friend) > 10.0)
	var w: Dictionary
	var left := randf() < 0.5
	if not known.is_empty() and randf() < 0.35:
		var e: Dictionary = known.pick_random()
		if q._walkers.any(func(x): return x.get("entry", {}).get("name", "") == e.name):
			return
		w = q._spawn("passante", e.name, Game.neighbor_look(e), left)
		w.entry = e
	else:
		var look := SimLook.random("donna" if randf() < 0.5 else "uomo")
		w = q._spawn("passante", "Passante", look, left)
	w.sim.enqueue(SimAction.goto(_exit_cell({"left": not left})))


static func _step_passerby(w: Dictionary) -> void:
	var s: Sim = w.sim
	if w.stage == "go":
		# arrivato in fondo al marciapiede: se ne va
		if s.cell.x <= 0 or s.cell.x >= Lot.SIZE.x - 1:
			q._remove(w)
			return
		s.enqueue(SimAction.goto(_exit_cell({"left": not w.left})))


## Un vicino che conosci, passando, saluta chi è in giardino.
static func wave(w: Dictionary) -> void:
	if not w.has("entry") or w.get("waved", false):
		return
	var s: Sim = w.sim
	for o in Game.sims:
		if not o.dead and not o.npc and o.visible and not q.lot.is_indoor(o.cell) and o.global_position.distance_to(s.global_position) < 7.0:
			w.waved = true
			s.speak("neighbor", 3.0)
			Game.notify("%s passa sul marciapiede e saluta %s con la mano." % [s.sim_name, o.sim_name])
			Game.add_friendship(s.sim_name, 1.0)
			return


# --- pizza ----------------------------------------------------------------------

static func pizza_guy() -> void:
	var look := SimLook.random("uomo")
	look.top = "maglietta"
	look.top_color = Color("#c92a2a")
	look.bottom = "pantaloni"
	look.bottom_color = Color("#2b2b30")
	var w := q._spawn("pizza", "Fattorino", look, randf() < 0.5)
	var door: Array = q.lot.front_door()
	var goals: Array = q.lot.free_neighbors(door[0]).filter(func(c): return not q.lot.is_indoor(c))
	w.sim.enqueue(SimAction.goto(goals.pick_random() if not goals.is_empty() else Lot.STOP_CELL))


static func _step_pizza(w: Dictionary) -> void:
	if w.stage != "go":
		if w.stage == "leave":
			q._remove(w)
		return
	w.stage = "ring"
	var s: Sim = w.sim
	Audio.sfx("campanello", -2.0)
	s.speak("neighbor", 4.0)
	var pay := func():
		if not Game.spend(PIZZA_PRICE):
			Game.notify("Non ci sono abbastanza soldi per la pizza. Il fattorino se ne va scuotendo la testa.")
		else:
			_serve_pizza()
		q._send_away(w)
	var refuse := func():
		Game.notify("«Come sarebbe, non l'avete ordinata?» Il fattorino se ne va con la pizza. Il cartone, chissà come, è ancora caldo anche domani.")
		q._send_away(w)
	ChoiceUi.ask("Pizzeria «Da Gennaro»", "Din-don! «Pizza famiglia per voi! Sono %s, grazie.»" % Game.format_money(PIZZA_PRICE),
		[{"label": "Paga (%s)" % Game.format_money(PIZZA_PRICE), "fn": pay}, {"label": "Manda via", "fn": refuse}], 0)


## Le fette della pizza: un piatto pieno per ogni Sim, sul tavolo (o sul piano di lavoro).
static func _serve_pizza() -> void:
	var lot := q.lot
	var tables := lot.furniture.filter(func(f): return f.def_id in ["tavolo", "piano_cucina", "scrivania", "tavolino"])
	var door: Array = lot.front_door()
	var near: Vector3 = tables.pick_random().global_position if not tables.is_empty() else Lot.cell_center(door[0])
	var n := mini(4, maxi(1, Game.sims.filter(func(s): return not s.dead and not s.npc).size()))
	for i in n:
		var pl := lot.add_plate(lot.plate_spot(near), true)
		CucinaStato.leave_half(lot, pl, 1.6, 1.0)
	Game.notify("La pizza è sul tavolo: %d fette ancora calde. Cliccate un piatto per mangiare." % n)


# --- idraulico ed elettricista ---------------------------------------------------

## Un tecnico vero (idraulico o elettricista): arriva a piedi, entra, va a ogni oggetto
## da riparare, lo ripara (sempre: è il suo mestiere) e se ne va. fix: Callable(f) che
## sistema l'oggetto; done: Callable() alla fine del giro.
static func technician(kind: String, jobs: Array, fix: Callable, done: Callable) -> void:
	var look := SimLook.random("uomo")
	look.top = "maglietta"
	look.top_color = Color("#2f5d8a") if kind == "idraulico" else Color("#d9a33a")
	look.bottom = "pantaloni"
	look.bottom_color = Color("#2b3a52") if kind == "idraulico" else Color("#3a3a40")
	var w := q._spawn("tecnico", "Idraulico" if kind == "idraulico" else "Elettricista", look, randf() < 0.5)
	w.sim.invited = true
	w.kind = kind
	w.jobs = jobs.duplicate()
	w.fix = fix
	w.done_cb = done
	w.doing = null
	w.until = Game.minutes + 300.0
	w.sim.enqueue(SimAction.goto(q.lot.front_door()[0]))


static func _step_tech(w: Dictionary) -> void:
	var s: Sim = w.sim
	match w.stage:
		"go":
			w.stage = "work"
			s.speak("neighbor", 3.0)
			_step_tech(w)
		"work":
			# l'oggetto appena lavorato: riparato, senza tiri di dado
			if w.doing != null and is_instance_valid(w.doing):
				(w.fix as Callable).call(w.doing)
			w.doing = null
			while not w.jobs.is_empty() and Game.minutes < float(w.until):
				var f = w.jobs.pop_front()
				if not (f is Furniture) or not is_instance_valid(f):
					continue
				if Piani.lot_of(f) != q.lot or Piani.access(f).is_empty():
					(w.fix as Callable).call(f)     # a un altro piano: lo sistema lo stesso
					continue
				var ad: Dictionary = {"id": "ripara", "label": "Ripara %s" % f.def.name.to_lower(), "dur": 25.0, "fx": {}, "use": "near",
					"pose": "use", "prop": "martello"}
				for x in f.def.get("actions", []):
					if w.kind == "idraulico" and x.get("special", "") == "unclog":
						ad = x.duplicate(true)
						ad.label = "Stura %s" % f.def.name.to_lower()
						ad.erase("skill")
						ad.erase("special")
				w.doing = f
				s.enqueue(SimAction.use(f, ad, true))
				return
			for f in w.jobs:
				if f is Furniture and is_instance_valid(f):
					(w.fix as Callable).call(f)
			w.jobs.clear()
			(w.done_cb as Callable).call()
			s.invited = false
			q._send_away(w)
		"leave", "done":
			q._remove(w)


# --- donna delle pulizie --------------------------------------------------------

static func maid() -> void:
	if _has("domestica"):
		return
	var look := SimLook.random("donna")
	look.top = "camicia"
	look.top_color = Color("#6fa8c9")
	look.bottom = "gonna"
	look.bottom_color = Color("#2c4a8a")
	var w := q._spawn("domestica", "Donna delle pulizie", look, randf() < 0.5)
	w.sim.invited = true
	w.until = Game.minutes + MAID_SHIFT
	w.done = 0
	var door: Array = q.lot.front_door()
	w.sim.enqueue(SimAction.goto(door[0]))


static func _step_maid(w: Dictionary) -> void:
	var s: Sim = w.sim
	match w.stage:
		"go":
			w.stage = "work"
			s.speak("neighbor", 3.0)
		"work":
			var a := Autonomy._chore(s) if Game.minutes < float(w.until) else null
			if a != null:
				w.done = int(w.done) + 1
				s.enqueue(a)
				return
			# finito (o finito il turno): si fa pagare e se ne va
			if Game.spend(MAID_PRICE):
				Game.notify("La donna delle pulizie ha finito (%d faccende) e se ne va: %s." % [int(w.done), Game.format_money(MAID_PRICE)] if int(w.done) > 0 else "La donna delle pulizie trova la casa già in ordine. Si fa pagare lo stesso: %s." % Game.format_money(MAID_PRICE))
			else:
				state().maid = false
				Game.notify("Non ci sono soldi per pagare la donna delle pulizie: se ne va e non tornerà più.")
			s.invited = false
			q._send_away(w)
		"leave":
			q._remove(w)


# --- ladro e polizia ------------------------------------------------------------

static func thief() -> void:
	var lot := q.lot
	var loot := lot.furniture.filter(func(f): return f.def_id in THIEF_STEAL and lot.is_indoor(f.anchor))
	if loot.is_empty():
		return
	loot.sort_custom(func(a, b): return a.price() > b.price())
	var target: Furniture = loot[0]
	var look := SimLook.random("uomo")
	look.top = "felpa"
	look.top_color = Color("#1c1c22")
	look.bottom = "pantaloni"
	look.bottom_color = Color("#22222a")
	look.hair = Color("#141414")
	var w := q._spawn("ladro", "Ladro", look, randf() < 0.5)
	w.sim.invited = true
	w.sim.set_meta("sneak", true)       # accucciato, in punta di piedi, piano piano
	w.target = target
	w.seen = []
	var goals: Array = []
	for c in target.cells():
		goals += lot.free_neighbors(c).filter(func(x): return lot.is_indoor(x))
	w.sim.enqueue(SimAction.goto(goals.pick_random() if not goals.is_empty() else lot.front_door()[0]))
	# l'antifurto scatta appena entra
	if lot.furniture.any(func(f): return f.def_id == "allarme"):
		w.alarm = true


## Quanto ci mette a staccare e portarsi via la refurtiva (minuti di gioco).
const THIEF_WORK := 40.0


static func _step_thief(w: Dictionary) -> void:
	var s: Sim = w.sim
	match w.stage:
		"go":
			if w.get("alarm", false) and not w.get("rang", false):
				w.rang = true
				w.stage = "caught_wait"
				Audio.sfx("allarme", 2.0)
				Game.notify("SCATTA L'ANTIFURTO! Un ladro è entrato in casa. La centrale ha già avvisato la polizia.")
				_wake_all()
				police()
				return
			var t: Furniture = w.target
			if not is_instance_valid(t):
				_thief_leave(w)
				return
			# si mette al lavoro: stacca i cavi, smonta, impacchetta. Ci vuole il suo tempo
			w.stage = "steal"
			w.until = Game.minutes + THIEF_WORK
			s._face(Vector3(t.center().x, 0, t.center().y))
			s.body.set_pose("use")
		"caught_wait":
			pass      # resta lì, paralizzato dall'allarme, finché non arriva la polizia
		"leave":
			q._remove(w)


## Ogni passo del quartiere: il furto va avanti, e chi è sveglio può accorgersene.
static func thief_tick(w: Dictionary) -> void:
	var s: Sim = w.sim
	if not is_instance_valid(s) or w.stage in ["caught_wait"]:
		return
	if w.stage == "steal" and Game.minutes >= float(w.until):
		var t: Furniture = w.target
		if is_instance_valid(t):
			var val := t.price()
			var nm: String = t.def.name
			w.loot = {"id": t.def_id, "anchor": t.anchor, "rot": t.rot, "name": nm, "value": val}
			q.lot.remove_furniture(t)
			state()["stolen"] = {"name": nm, "value": val}
			s.body.set_prop("sacco")
			Game.notify("Qualcuno esce di casa in punta di piedi con %s sotto il braccio…" % nm.to_lower())
		_thief_leave(w)
		return
	if not q.lot.is_indoor(s.cell) and w.stage != "steal":
		return
	# chi lo vede la prima volta si spaventa e scappa; poi si può affrontarlo
	for o in Game.sims:
		if o.dead or o.npc or not o.visible or o.is_sleeping() or o.lot != s.lot or w.seen.has(o.sim_name):
			continue
		if o.global_position.distance_to(s.global_position) < 6.0:
			w.seen.append(o.sim_name)
			o.scare(s.global_position, 0.7, "scream")
			Game.notify("%s si trova davanti un ladro in casa e scappa terrorizzato! (Cliccate sul ladro per affrontarlo: conta l'abilità Fisico.)" % o.sim_name)


static func _thief_leave(w: Dictionary) -> void:
	w.sim.invited = false
	q._send_away(w)


## Il Sim affronta il ladro. Vince più spesso chi è allenato (Fisico).
static func fight_thief(sim: Sim, thief_sim: Sim) -> void:
	var w := {}
	for x in q._walkers:
		if x.sim == thief_sim and x.role == "ladro":
			w = x
	if w.is_empty() or not is_instance_valid(thief_sim):
		Game.notify("Il ladro se n'è già andato.")
		return
	var fis := float(sim.skills.get("fisico", 0.0))
	var chance := clampf(0.2 + fis * 0.07, 0.2, 0.92)
	sim._face(thief_sim.position)
	thief_sim._face(sim.position)
	if randf() < chance:
		thief_sim.remove_meta("sneak")
		var back := ""
		if w.has("loot"):
			var l: Dictionary = w.loot
			var f: Furniture = q.lot.place_furniture(str(l.id), l.anchor, int(l.rot))
			if f == null:
				Game.earn(int(l.value))      # il posto è occupato: si rivende e si incassa
				back = " Il ladro lascia cadere %s (il posto è occupato: rivenduto per %s)." % [str(l.name).to_lower(), Game.format_money(int(l.value))]
			else:
				back = " %s torna al suo posto." % str(l.name)
			w.erase("loot")
			state().erase("stolen")
			thief_sim.body.set_prop("")
		Game.notify("%s si lancia sul ladro e ha la meglio! Il ladro scappa a gambe levate.%s" % [sim.sim_name, back])
		SimLife.remember(sim, "Ha messo in fuga un ladro a mani nude.", true)
		SimLife.train(sim, "fisico", 0.3)
		sim.speak("scream", 3.0)
		w.stage = "leave"
		w.left_at = Game.minutes
		thief_sim.interrupt()
		thief_sim.queue.clear()
		var run := SimAction.new()
		run.kind = "flee"
		run.label = "Scappa!"
		run.target_cell = Vector2i(Lot.SIZE.x - 1 if w.left else 0, Lot.STOP_CELL.y)
		thief_sim.queue.append(run)
		thief_sim.invited = false
	else:
		Game.notify("%s prova ad affrontare il ladro, ma ha la peggio: uno spintone e finisce a terra. (Più Fisico, più possibilità.)" % sim.sim_name)
		sim.needs.comfort = maxf(0.0, float(sim.needs.comfort) - 25.0)
		sim.needs.energia = maxf(0.0, float(sim.needs.energia) - 15.0)
		SimLife.remember(sim, "Ha affrontato un ladro e ha perso.", true)
		sim.speak("scream", 3.0)


static func _wake_all() -> void:
	for o in Game.sims:
		if not o.dead and not o.npc and o.is_sleeping():
			o.interrupt()


static func police() -> void:
	if _has("polizia"):
		return
	var look := SimLook.random("uomo")
	look.top = "camicia"
	look.top_color = Color("#1f3a6b")
	look.bottom = "pantaloni"
	look.bottom_color = Color("#16213a")
	Audio.sfx("sirena", 0.0)
	var w := q._spawn("polizia", "Agente", look, randf() < 0.5)
	w.sim.invited = true
	var thief_w: Array = q._walkers.filter(func(x): return x.role == "ladro" and x.stage != "leave")
	var goal: Vector2i = thief_w[0].sim.cell if not thief_w.is_empty() else q.lot.front_door()[0]
	var goals: Array = q.lot.free_neighbors(goal)
	w.sim.enqueue(SimAction.goto(goals.pick_random() if not goals.is_empty() else goal))


static func _step_police(w: Dictionary) -> void:
	var s: Sim = w.sim
	match w.stage:
		"go":
			w.stage = "done"
			var thief_w: Array = q._walkers.filter(func(x): return x.role == "ladro" and x.stage != "leave")
			if thief_w.is_empty():
				Game.notify("La polizia fa il giro della casa con la torcia. Del ladro, nessuna traccia.")
			else:
				var t: Dictionary = thief_w[0]
				q._remove(t)
				var reward := 200
				Game.earn(reward)
				state()["arrests"] = int(state().get("arrests", 0)) + 1
				Game.notify("La polizia arresta il ladro e lo porta via in manette! Il comune vi ringrazia con una ricompensa di %s." % Game.format_money(reward))
				for o in Game.sims:
					if not o.dead and not o.npc:
						SimLife.remember(o, "La polizia ha arrestato un ladro in casa.", true)
			s.invited = false
			q._send_away(w)
		"leave", "done":
			q._remove(w)


## Il mattino dopo un furto: la notizia (se nessuno se n'è accorto prima).
static func morning_news() -> void:
	var st := state()
	if st.has("stolen"):
		var d: Dictionary = st.stolen
		st.erase("stolen")
		Game.notify("Questa notte i ladri hanno rubato: %s (valore %s). Un antifurto avrebbe chiamato la polizia." % [d.name, Game.format_money(int(d.value))])


# --- passo per passo ------------------------------------------------------------

static func step(w: Dictionary) -> bool:
	match w.role:
		"passante":
			_step_passerby(w)
		"pizza":
			_step_pizza(w)
		"domestica":
			_step_maid(w)
		"tecnico":
			_step_tech(w)
		"ladro":
			_step_thief(w)
		"polizia":
			_step_police(w)
		_:
			return false
	return true
