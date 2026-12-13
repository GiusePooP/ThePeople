class_name Servizi
extends RefCounted
## Telefonate di servizio e di lavoro, la malattia "normale", il medico che passa
## a controllare chi si è dato malato e i malware del computer presi nel deep web.
## Lo stato di casa sta in Game.services (salvato): scherzi, malware, giorni.

const ELECTRICIAN_PRICE := 200
const IT_PRICE := 180
const DOCTOR_PRICE := 150
const DAYS_OFF_FREE := 2          # giorni liberi a settimana senza conseguenze
const PRANKS_FOR_EVENT := 3       # scherzi in pochi giorni che fanno arrabbiare "qualcuno"
const PRANK_WINDOW := 3 * 1440.0
const DOCTOR_HOUR := 11           # ora della visita di controllo (giorni feriali)
const ILL_DAYS := Vector2(2.0, 3.5)

const ELECTRIC := ["frigorifero", "tv", "tv_lcd", "arcade", "radio", "ventilatore", "caffettiera", "tostapane", "tapis_roulant", "stereo", "forno", "lavastoviglie", "lavatrice", "microonde", "computer", "fornello", "telefono", "lampada", "radio", "console", "acquario"]

const PRANKS := [
	"«Pronto, è il frigorifero che cammina? Allora corra a prenderlo!» Click. %s ride da solo per un minuto buono.",
	"%s chiama un numero a caso e chiede del signor Armando Sacchi. Dall'altra parte, un lungo silenzio. Poi qualcuno respira.",
	"%s fa la voce di un sondaggio telefonico: «Lei crede ai fantasmi?» Dall'altra parte: «Non più.»",
	"%s ordina dodici pizze a un indirizzo inventato. La voce dall'altra parte ripete il suo indirizzo, quello vero.",
]


static func state() -> Dictionary:
	if not Game.services is Dictionary:
		Game.services = {}
	return Game.services


## Una lettera nella cassetta della posta (premi, complimenti): si legge con "Controlla la posta".
static func letter(title: String, text: String, money: int = 0) -> void:
	var st := state()
	var l: Array = st.get("letters", [])
	l.append({"title": title, "text": text, "money": money})
	st.letters = l
	Game.mail_waiting = true
	Game.notify("È arrivata una lettera: è nella cassetta della posta.")


## Legge le lettere arrivate (dalla cassetta). Restituisce true se ce n'erano.
static func read_letters(sim: Sim) -> bool:
	var st := state()
	var l: Array = st.get("letters", [])
	if l.is_empty():
		return false
	st.letters = []
	for e in l:
		var m := int(e.get("money", 0))
		if m > 0:
			Game.earn(m)
		Game.notify("%s: %s%s" % [e.title, e.text, ("  (+%s)" % Game.format_money(m)) if m > 0 else ""])
	sim.needs.divertimento = minf(100.0, sim.needs.divertimento + 8.0)
	return true


static func week() -> int:
	@warning_ignore("integer_division")
	return Game.day() / 7


static func is_weekday(day: int) -> bool:
	return day % 7 < 5


## Il prossimo giorno lavorativo per cui vale la telefonata (oggi, se si fa in tempo).
static func target_day() -> int:
	var d := Game.day()
	if is_weekday(d) and Game.hour_f() < 9.0:
		return d
	d += 1
	while not is_weekday(d):
		d += 1
	return d


## Oggi non si va al lavoro (giorno libero o malattia).
static func skips_work(sim: Sim) -> bool:
	if sim.job.is_empty():
		return false
	var d := Game.day()
	return int(sim.job.get("off_day", -1)) == d or int(sim.job.get("sick_day", -1)) == d


# --- telefonate -----------------------------------------------------------------

## Gli special del telefono. true se gestito.
static func handle(sim: Sim, special: String) -> bool:
	match special:
		"prank_call":
			_prank(sim)
		"electrician":
			_electrician(sim)
		"it_guy":
			_it_guy(sim)
		"doctor":
			_doctor(sim)
		"day_off":
			_day_off(sim)
		"call_sick":
			_call_sick(sim)
		"quit_job":
			_quit(sim)
		"dishwasher":
			# la lavastoviglie si porta via tutti i piatti sporchi di casa
			var n := 0
			for pl in sim.lot.plates.duplicate():
				if is_instance_valid(pl) and not pl.has_meta("left"):
					sim.lot.remove_plate(pl)
					n += 1
			Game.notify("%s carica la lavastoviglie: %s" % [sim.sim_name, ("%d piatti tornano puliti." % n) if n > 0 else "non c'era niente da lavare, ma il rumore rilassa."])
		"hide":
			Game.notify("%s si chiude nell'armadio, al buio, tra i cappotti. Respira piano. Fuori, per un po', non succede niente." % sim.sim_name)
		"order_pizza":
			Visite.order_pizza(sim)
		"maid":
			Visite.toggle_maid(sim)
		"paper_toggle":
			Visite.toggle_paper(sim)
		"police":
			var d = Game.director
			if d and d.hacker and d.hacker.traced and d.mal.phase("hacker") >= 1:
				return false     # è il caso dell'hacker: ci pensa lui
			if Visite.police_for_thief(sim):
				return true
			Game.notify("Arriva una pattuglia. Due agenti fanno il giro della casa con la torcia, guardano %s da capo a piedi e se ne vanno. «Tutto tranquillo.»" % sim.sim_name)
		_:
			return false
	return true


static func _prank(sim: Sim) -> void:
	var st := state()
	var pr: Array = st.get("pranks", [])
	pr = pr.filter(func(t): return Game.minutes - float(t) < PRANK_WINDOW)
	pr.append(Game.minutes)
	st["pranks"] = pr
	if pr.size() >= PRANKS_FOR_EVENT:
		st["pranks"] = []
		Game.notify("%s compone l'ennesimo numero a caso. Risponde una voce che conosce il suo nome. «Adesso chiamo io te.»" % sim.sim_name)
		if Game.director:
			Game.director.on_special(sim, "horror:haunting:2")
		return
	Game.notify(PRANKS.pick_random() % sim.sim_name)


static func _electrician(sim: Sim) -> void:
	var broken: Array = _house_furniture().filter(func(f): return f.has_meta("guasto") and (f.def_id in ELECTRIC or f.def.get("light", false) or f.has_screen()))
	if not Game.spend(ELECTRICIAN_PRICE):
		Game.notify("L'elettricista costa %s. Non ci sono abbastanza soldi." % Game.format_money(ELECTRICIAN_PRICE))
		return
	if broken.is_empty():
		Game.notify("L'elettricista controlla il quadro, prova le prese e se ne va. «Era tutto a posto, ma la chiamata si paga.»")
		return
	var hack: bool = Game.director != null and Game.director.hacker != null and Game.director.hacker.pc_blocked
	broken = broken.filter(func(f): return not (f.def_id == "computer" and hack))    # quello è un lavoro da informatico
	if broken.is_empty():
		Game.notify("L'elettricista guarda il computer e alza le mani: «Questo è un lavoro da informatico.»")
		return
	var names: String = ", ".join(broken.map(func(f): return str(f.def.name).to_lower()))
	Game.notify("L'elettricista sta arrivando: deve riparare %s." % names)
	SimLife.remember(sim, "Ha chiamato l'elettricista.", true)
	var fix := func(f: Furniture): f.remove_meta("guasto")
	if Visite.q == null:
		for f in broken:
			fix.call(f)
		return
	Visite.technician("elettricista", broken, fix, func():
		Game.notify("L'elettricista ha riparato tutto: %s. «Le saldature, signora mia, le saldature.»" % names))


static func _it_guy(sim: Sim) -> void:
	if not Game.spend(IT_PRICE):
		Game.notify("L'informatico costa %s. Non ci sono abbastanza soldi." % Game.format_money(IT_PRICE))
		return
	var st := state()
	var mw := int(st.get("malware", 0))
	st["malware"] = 0
	var fixed := false
	for f in _house_furniture():
		if f.def_id == "computer" and f.has_meta("guasto") and bool(f.get_meta("malware_rotto", false)):
			f.remove_meta("guasto")
			f.remove_meta("malware_rotto")
			fixed = true
	var lines: Array = []
	if mw > 0:
		lines.append("toglie %d malware" % mw)
	if fixed:
		lines.append("rimette in piedi il computer")
	var d = Game.director
	if d and d.hacker:
		var p: int = d.mal.phase("hacker")
		if p >= 1:
			d.hacker.pc_blocked = false
			if p <= 2:
				d.resolve("hacker", "L'informatico passa due ore al computer di %s, borbottando. Alla fine stacca il modem, lo rimette, cambia tutte le password. «Chiunque fosse, adesso è fuori.»" % sim.sim_name)
				return
			d.mal.step_down("hacker")
			d._sync_phases()
			lines.append("trova qualcuno collegato da fuori e lo rallenta (ma non lo ferma del tutto)")
	if lines.is_empty():
		Game.notify("L'informatico fa una scansione completa: il computer è pulito. Lascia il biglietto da visita.")
	else:
		Game.notify("L'informatico %s. «Niente più siti strani, eh.»" % ", ".join(lines))


static func _doctor(sim: Sim) -> void:
	if not Game.spend(DOCTOR_PRICE):
		Game.notify("La guardia medica costa %s. Non ci sono abbastanza soldi." % Game.format_money(DOCTOR_PRICE))
		return
	var infest = Game.director.module("infestazione") if Game.director else null
	var rats: bool = infest != null and infest.sick.has(sim.sim_name)
	if not is_ill(sim) and not rats:
		Game.notify("Il medico visita %s: «Lei sta benissimo. Dorma di più.» La visita si paga lo stesso." % sim.sim_name)
		return
	cure(sim, false)
	if rats:
		infest.heal(sim)
	Game.notify("%s va in guardia medica. Torna dopo un paio d'ore con una ricetta e la febbre già scesa." % sim.sim_name)
	sim.leave_for(120.0)


static func _day_off(sim: Sim) -> void:
	if sim.job.is_empty():
		return
	var day := target_day()
	var wk := week()
	if int(sim.job.get("off_week", -1)) != wk:
		sim.job["off_week"] = wk
		sim.job["off_count"] = 0
	sim.job["off_count"] = int(sim.job.get("off_count", 0)) + 1
	sim.job["off_day"] = day
	var n := int(sim.job.off_count)
	var when := "oggi" if day == Game.day() else "domani" if day == Game.day() + 1 else "lunedì"
	if n <= DAYS_OFF_FREE:
		Game.notify("Il capo di %s accorda il giorno libero per %s (non pagato). Giorni liberi questa settimana: %d/%d." % [sim.sim_name, when, n, DAYS_OFF_FREE])
	elif n == DAYS_OFF_FREE + 1:
		sim.job.good = maxi(0, int(sim.job.good) - 2)
		sim.job.bad = int(sim.job.bad) + 1
		Game.notify("«Ancora?» Il capo di %s concede il giorno, ma è l'ultimo: rendimento in calo e un richiamo. Al prossimo giorno libero questa settimana, %s perde il lavoro." % [sim.sim_name, sim.sim_name])
		sim.check_fired()
	else:
		Game.notify("«Non disturbarti a tornare.» %s è stato licenziato per troppe assenze." % sim.sim_name)
		sim.fire("Licenziato per troppe assenze.")


static func _call_sick(sim: Sim) -> void:
	if sim.job.is_empty():
		return
	var day := target_day()
	sim.job["sick_day"] = day
	sim.job["sick_real"] = is_ill(sim) or sim.sick
	var when := "oggi" if day == Game.day() else "domani" if day == Game.day() + 1 else "lunedì"
	if sim.job.sick_real:
		Game.notify("%s chiama il lavoro con la voce roca: malattia per %s. «Si riguardi.» Passerà un medico per il controllo." % [sim.sim_name, when])
	else:
		Game.notify("%s tossisce un po' troppo forte al telefono: malattia per %s. Attenzione, un medico passa a controllare." % [sim.sim_name, when])


static func _quit(sim: Sim) -> void:
	if sim.job.is_empty():
		return
	var title := sim.job_title()
	sim.job = {}
	Game.notify("%s chiama il capo e si licenzia. Non è più %s." % [sim.sim_name, title])
	SimLife.remember(sim, "Si è licenziato (era %s)." % title, false)
	sim.queue_changed.emit()


# --- ogni ora ----------------------------------------------------------------------

static func on_hour(lot: Lot, day: int, hour: int) -> void:
	for s in Game.sims.duplicate():
		if not is_instance_valid(s) or s.npc or s.dead:
			continue
		_illness_hour(s, lot)
		if s.job.is_empty():
			continue
		if int(s.job.get("sick_day", -1)) == day and is_weekday(day):
			if hour == DOCTOR_HOUR:
				_doctor_visit(s)
			elif hour == 17 and not bool(s.job.get("caught", false)):
				var pay: int = s.job_pay()
				Game.earn(pay)
				Game.notify("Giornata di malattia pagata a %s: %s." % [s.sim_name, Game.format_money(pay)])
		if hour == 0:
			s.job.erase("caught")
	_malware_hour(lot)
	if hour == 3:
		# col tempo i rapporti si raffreddano (e i rancori si spengono): un punto al giorno verso 0
		for e in Game.neighbors:
			var fv := float(e.friend)
			if absf(fv) >= 1.0:
				e.friend = fv - signf(fv)


## Il medico fiscale: suona, controlla, e chi non è malato rischia.
static func _doctor_visit(s: Sim) -> void:
	var home: bool = not s.at_work and s.visible
	var ill: bool = is_ill(s) or s.sick
	if ill:
		Game.notify("Passa il medico per il controllo: %s è davvero malato. «Riposo e liquidi.» Tutto in regola." % s.sim_name)
		return
	var p := 1.0 if not home else clampf(0.45 - float(s.skills.get("carisma", 0.0)) * 0.04, 0.12, 0.45)
	if randf() < p:
		s.job["caught"] = true
		s.job.good = maxi(0, int(s.job.good) - 2)
		s.job.bad = int(s.job.bad) + 1
		if home:
			Game.notify("Il medico del controllo trova %s in perfetta salute. Rapporto al lavoro: niente paga oggi, rendimento in calo e un richiamo." % s.sim_name)
		else:
			Game.notify("Il medico del controllo suona, ma %s non è in casa. Rapporto al lavoro: niente paga oggi, rendimento in calo e un richiamo." % s.sim_name)
		s.check_fired()
	else:
		Game.notify("Passa il medico per il controllo. %s fa la parte del malato con convinzione. Il medico firma e se ne va." % s.sim_name)


# --- malattia ----------------------------------------------------------------------

static func is_ill(s: Sim) -> bool:
	return not s.illness.is_empty()


static func make_ill(s: Sim, why: String) -> void:
	if is_ill(s) or s.dead or s.npc:
		return
	s.illness = {"until": Game.minutes + randf_range(ILL_DAYS.x, ILL_DAYS.y) * 1440.0, "why": why}
	s.sick = true
	SimLife.remember(s, "Si è ammalato (%s)." % why, false)
	Game.notify("%s si è ammalato: %s. Si muove a fatica e si stanca presto. Guarirà in qualche giorno, o subito chiamando il medico." % [s.sim_name, why])


static func cure(s: Sim, notify: bool = true) -> void:
	if not is_ill(s):
		return
	s.illness = {}
	var infest = Game.director.module("infestazione") if Game.director else null
	s.sick = infest != null and infest.sick.has(s.sim_name)
	if notify:
		Game.notify("%s è guarito." % s.sim_name)


static func _illness_hour(s: Sim, lot: Lot) -> void:
	if is_ill(s):
		s.needs.energia = maxf(0.0, s.needs.energia - 3.0)
		s.needs.comfort = maxf(0.0, s.needs.comfort - 2.0)
		if Game.minutes >= float(s.illness.until):
			cure(s)
		return
	if s.at_work or not s.visible:
		return
	# casa sporca: piatti marci, mosche, spazzatura che puzza
	var mess := Autonomy._mess(lot) if lot else 0.0
	var stink := lot.furniture.filter(func(f): return is_instance_valid(f) and f.has_stink()).size() if lot else 0
	var p := maxf(0.0, mess - 4.0) * 0.0015 + stink * 0.003
	if s.needs.igiene < 15.0:
		p += 0.004
	if randf() < p:
		make_ill(s, "un'infezione presa in una casa troppo sporca" if mess > 4.0 else "qualcosa preso tra la spazzatura")


# --- malware del computer ---------------------------------------------------------

## Navigando nel deep web ogni tanto entra qualcosa.
static func deepweb_tick(sim: Sim) -> void:
	if randf() >= 0.22:
		return
	var st := state()
	var mw := int(st.get("malware", 0)) + 1
	st["malware"] = mw
	var msg: Dictionary = {1: "Il computer ha scaricato qualcosa da solo. Sembra tutto normale.", 3: "Il computer rallenta. Una finestra si apre e si chiude da sola.",
		5: "Il computer è pieno di virus: finestre che si aprono, la ventola sempre al massimo. Diverte molto meno.", 7: "Il computer fa un rumore di disco che gratta. Non durerà molto."}
	if msg.has(mw):
		Game.notify("%s, nel deep web: %s" % [sim.sim_name, Lang.t(msg[mw])])


static func malware() -> int:
	return int(state().get("malware", 0))


## Più malware, più il computer è lento e meno diverte. [moltiplicatore tempo, moltiplicatore divertimento]
static func pc_factor(a: SimAction) -> Vector2:
	if a == null or not is_instance_valid(a.furniture) or a.furniture.def_id != "computer":
		return Vector2.ONE
	var mw := malware()
	if mw <= 0:
		return Vector2.ONE
	return Vector2(clampf(1.0 - mw * 0.07, 0.5, 1.0), 1.0 if mw < 5 else clampf(1.0 - (mw - 4) * 0.15, 0.3, 1.0))


static func _malware_hour(lot: Lot) -> void:
	var mw := malware()
	if mw < 3:
		return
	for f in _house_furniture():
		if f.def_id != "computer" or f.has_meta("guasto"):
			continue
		var used: bool = not f.occupants().is_empty()
		if used and randf() < 0.35:
			Game.notify(["Sul computer si aprono da sole tre finestre di pubblicità. Una parla.", "Il puntatore del computer si muove da solo per qualche secondo.", "Lo schermo del computer sfarfalla e mostra per un attimo una stanza buia."].pick_random())
		if mw >= 6 and randf() < (0.08 if not used else 0.2) * (mw - 5):
			f.set_meta("guasto", true)
			f.set_meta("malware_rotto", true)
			Game.notify("Il computer si spegne con uno schiocco e non si riaccende più. I virus l'hanno finito: serve l'informatico.")


static func _house_furniture() -> Array:
	if Game.piani:
		return Game.piani.all_furniture()
	for s in Game.sims:
		if is_instance_valid(s) and s.lot:
			return s.lot.furniture
	return []
