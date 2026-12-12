class_name Hacker
extends Node
## L'hacker: lo si attira navigando nel deep web. È una maledizione locale (la
## città resta normale): ruba dal conto, si prende il computer, poi la casa, e al
## culmine manda i sicari. Fasi:
##   1 piccoli addebiti sconosciuti (§5-20) con un codice, la ventola del PC
##   2 furti più grossi (§50-200), mail strane, il PC rallenta
##   3 il PC si blocca, il conto perde soldi ogni ora
##   4 (senza ritorno) la casa obbedisce a lui: TV di notte, luci, frigo, stereo, guasti
##   5 i sicari, di notte
## Nelle fasi 1-2 un antivirus (con molta Logica) fa tornare indietro di una fase.
## Si risolve così: si ripara il PC (Manualità), si traccia la connessione
## (Logica e il codice degli addebiti), si chiama la polizia (rimborsa metà dei furti).
## Indizi: il codice degli addebiti è lo stesso che una voce legge dopo il fischio del
## modem nelle telefonate mute; di notte la TV lampeggia il suo numero.

const PREFIX := ["TRX", "NX", "KRV", "VX", "ZT", "QM"]
const REPAIR_AD := {"id": "ripara_guasto", "label": "Ripara il guasto", "dur": 45.0, "fx": {}, "use": "near", "pose": "use",
	"special": "fix_broken", "skill": "manualita", "skill_rate": 0.02}
const BREAKABLE := ["frigorifero", "tv", "stereo", "forno", "lavastoviglie", "lavatrice", "microonde"]
const PAY_MIN := 600
const RANSOM_MIN := 400
const MAILS := [
	"«Ti vediamo, %s.»",
	"«La tua password era il nome del cane. Carino.»",
	"«Grazie per i soldi. Ne servono altri.»",
	"«Sei ancora collegato? Noi sì.»",
	"Solo una foto: la vostra casa, vista dalla strada. Di notte.",
]

var director = null
var key := "hacker"
var curse := "hacker"
var code := ""             # codice degli addebiti (torna nel fischio del modem)
var number := ""           # il numero che la TV lampeggia di notte
var stolen := 0            # quanto ha rubato finora (la polizia ne restituisce metà)
var pc_blocked := false
var pc_fixed := false
var traced := false
var kidnap_used := false   # al massimo un rapimento per famiglia
var kidnapped := ""        # nome del rapito
var kidnap_since := 0.0
var kidnap_only := false   # era l'ultimo della famiglia
var escape_tries := 0
var _escape_day := -1
var _ransom_day := -1


func reset() -> void:
	code = ""
	number = ""
	stolen = 0
	pc_blocked = false
	pc_fixed = false
	traced = false
	kidnap_used = false
	kidnapped = ""
	kidnap_since = 0.0
	kidnap_only = false
	escape_tries = 0
	_escape_day = -1
	_ransom_day = -1


func ph() -> int:
	return director.mal.phase("hacker") if director else 0


func _ensure_codes() -> void:
	if code == "":
		code = "%s-%04d" % [PREFIX.pick_random(), randi_range(1000, 9999)]
		number = "%03d %04d" % [randi_range(100, 999), randi_range(1000, 9999)]


func _lot() -> Lot:
	return director.lot


func _all_furniture() -> Array:
	return Game.piani.all_furniture() if Game.piani else _lot().furniture


func _find(def_id: String) -> Furniture:
	for f in _all_furniture():
		if f.def_id == def_id:
			return f
	return null


# --- fasi --------------------------------------------------------------------

func on_phase(old: int, p: int) -> void:
	_ensure_codes()
	if p >= 3 and old < 3:
		pc_blocked = true
		pc_fixed = false
	elif p < 3:
		pc_blocked = false
	if p == 0:
		traced = false
		pc_fixed = false


## Chiamato quando la maledizione è risolta (polizia).
func on_resolved() -> void:
	pc_blocked = false
	pc_fixed = false
	traced = false
	stolen = 0
	code = ""
	number = ""
	for f in _all_furniture():
		if f.has_meta("guasto"):
			f.remove_meta("guasto")
	if kidnapped != "":
		release("La polizia ha trovato %s in un capannone fuori città. È magro, spaventato, ma vivo. È tornato a casa.")


func on_hour(day: int, hour: int) -> void:
	if kidnapped != "":
		_kidnap_hour(day, hour)
	var p := ph()
	if p == 0:
		return
	_ensure_codes()
	var night := hour >= 22 or hour < 5
	# i furti
	match p:
		1:
			if randf() < 0.07:
				steal(randi_range(5, 20))
		2:
			if randf() < 0.07:
				steal(randi_range(50, 200))
		_:
			steal(5 + int(Game.money * 0.004))
	if not director.someone_home():
		return
	# gli indizi
	if p == 1 and randf() < 0.05 and _find("computer"):
		director._note("La ventola del computer gira forte anche da spento.")
	if p == 2 and randf() < 0.06:
		var names: Array = _family().map(func(s): return s.sim_name)
		if not names.is_empty():
			var m: String = MAILS.pick_random()
			director._note("Una mail senza mittente per %s: %s" % [names.pick_random(), Lang.t(m % names.pick_random()) if m.contains("%s") else Lang.t(m)])
	if p >= 2 and randf() < 0.03 and Game.inquietudini:
		Game.inquietudini.ring("modem")
	# la casa obbedisce a lui
	if p >= 4 and night and randf() < (0.25 if p == 4 else 0.4):
		sabotage()
	if p >= 4 and pc_fixed and not pc_blocked and randf() < 0.03:
		pc_blocked = true
		pc_fixed = false
		director._note("Lo schermo del computer torna nero. La riga verde lampeggia di nuovo: PAGA.")


func _family() -> Array:
	return Game.sims.filter(func(s): return not s.dead and not s.npc and not s.is_fake)


## Un addebito sconosciuto, con il suo codice.
func steal(amount: int) -> void:
	amount = mini(amount, Game.money)
	if amount <= 0:
		return
	_ensure_codes()
	Game.money -= amount
	Game.money_changed.emit(Game.money)
	stolen += amount
	Game.notify("Addebito sconosciuto sul conto: %s (causale %s)." % [Game.format_money(amount), code])


## Fase 4: qualcosa in casa smette di obbedire.
func sabotage(kind: String = "") -> void:
	if kind == "":
		kind = ["tv", "luci", "frigo", "stereo", "guasto", "telefono", "corto"].pick_random()
	match kind:
		"tv":
			var tv := _find("tv")
			if tv and tv.user == null:
				tv.set_active(true)
				director._timed_screens.append([tv, Game.minutes + 40.0])
			director._note("La TV si accende da sola nel cuore della notte. Sullo schermo nero, un numero che lampeggia: %s." % number)
		"luci":
			director.blackout(45.0)
			director._note("Tutte le luci di casa si spengono insieme. Il contatore è a posto.")
		"frigo":
			if _find("frigorifero"):
				Cucina.spoil(0.5, true)
				director._note("Il frigorifero si è spento da solo per ore. Il cibo è andato a male.")
		"stereo":
			var st := _find("stereo")
			if st == null:
				return
			if st.user == null:
				st.set_active(true)
				director._timed_screens.append([st, Game.minutes + 30.0])
			Audio.sfx("sting_2", -2.0, 0.6)
			for s in _family():
				if s.is_sleeping() and not s.at_work and randf() < 0.6:
					s.interrupt()
					s.needs.energia = maxf(0.0, s.needs.energia - 10.0)
			director._note("Lo stereo parte a tutto volume alle %s. Nessuno l'ha toccato." % Game.clock_text())
		"guasto":
			var cands := _all_furniture().filter(func(f): return f.def_id in BREAKABLE and not f.has_meta("guasto") and f.user == null)
			if cands.is_empty():
				return
			var f: Furniture = cands.pick_random()
			f.set_meta("guasto", true)
			f.set_active(false)
			director._note("%s si è rotto. Dal retro esce un filo di fumo e odore di plastica bruciata." % f.def.name)
		"telefono":
			if Game.inquietudini:
				Game.inquietudini.ring("modem")
		"corto":
			# un cortocircuito: un elettrodomestico prende fuoco
			var fire = director.module("fuoco")
			var cands := _all_furniture().filter(func(f): return f.def_id in BREAKABLE + ["computer"] and not f.has_meta("in_fiamme"))
			if fire and not cands.is_empty() and randf() < 0.5:
				var f: Furniture = cands.pick_random()
				director._note("Uno schiocco, una scintilla dalla presa di %s. Poi il fumo." % f.def.name.to_lower())
				fire.ignite(f)


# --- azioni ------------------------------------------------------------------

func menu_override(f: Furniture) -> Array:
	return [REPAIR_AD] if f.has_meta("guasto") and not f.has_meta("in_fiamme") else []


func away_label(s: Sim) -> String:
	return "rapito" if kidnapped != "" and s.sim_name == kidnapped else ""


## Si può usare quest'azione adesso? (computer bloccato, cose rotte, tracciamento)
func action_ok(f: Furniture, ad: Dictionary) -> bool:
	var aid: String = ad.get("id", "")
	if f.def_id == "computer":
		if pc_blocked:
			return aid == "ripara_pc"
		if aid == "ripara_pc":
			return false
		if aid == "traccia":
			return ph() >= 2 and not traced
	return true


## Gli special dell'hacker. Restituisce true se l'ha gestito.
func on_special(sim: Sim, special: String) -> bool:
	match special:
		"antivirus":
			var p := ph()
			if p < 1 or p > 2:
				Game.notify("L'antivirus non trova niente. O non vuole trovarlo.")
				return true
			if randf() < clampf(0.15 + float(sim.skills.get("logica", 0.0)) * 0.1, 0.15, 0.95):
				director.mal.step_down("hacker")
				director._sync_phases()
				Game.notify("%s installa un antivirus. Trova qualcosa nascosto in una cartella senza nome e lo cancella. La ventola si calma." % sim.sim_name)
			else:
				Game.notify("L'antivirus si chiude da solo a metà scansione. Poi si disinstalla. (Serve più Logica.)")
		"fix_pc":
			if randf() < clampf(0.25 + float(sim.skills.get("manualita", 0.0)) * 0.1, 0.25, 0.95):
				pc_blocked = false
				pc_fixed = true
				Game.notify("%s smonta il computer, cambia il disco, rimonta tutto. Lo schermo verde è sparito. Ora si potrebbe tracciare la connessione." % sim.sim_name)
			else:
				sim.lose_sanity(2.0, "")
				Game.notify("%s armeggia col computer per un'ora. Una scintilla, e lo schermo torna nero. (Serve più Manualità.)" % sim.sim_name)
		"trace":
			trace_quiz(sim)
		"police":
			if not (traced and ph() >= 1):
				return false     # niente da denunciare per l'hacker: la polizia passa e basta
			call_police(sim)
		"fix_broken":
			var f: Furniture = sim.current.furniture if sim.current and is_instance_valid(sim.current.furniture) else null
			if f == null or not f.has_meta("guasto"):
				return true
			if randf() < clampf(0.35 + float(sim.skills.get("manualita", 0.0)) * 0.1, 0.35, 0.98):
				f.remove_meta("guasto")
				Game.notify("%s ha riparato %s. Dentro c'era un pezzo che non dovrebbe esserci: una scheda con un'antenna." % [sim.sim_name, f.def.name.to_lower()])
			else:
				Game.notify("%s non riesce a capire cosa si è rotto. (Serve più Manualità.)" % sim.sim_name)
		_:
			return false
	return true


## Tracciare la connessione: tra i server, quello con il codice degli addebiti.
## Con più Logica si scartano le risposte sbagliate.
func trace_quiz(sim: Sim) -> void:
	_ensure_codes()
	var fakes: Array = []
	while fakes.size() < 3:
		var c: String = "%s-%04d" % [PREFIX.pick_random(), randi_range(1000, 9999)]
		if c != code and not fakes.has(c):
			fakes.append(c)
	var lg := float(sim.skills.get("logica", 0.0))
	var drop := 2 if lg >= 7.0 else (1 if lg >= 4.0 else 0)
	var opts: Array = [code] + fakes.slice(0, 3 - drop)
	opts.shuffle()
	var options: Array = []
	var right := 0
	for i in opts.size():
		var c: String = opts[i]
		if c == code:
			right = i
		options.append({"label": "Server %s" % c, "fn": func(): return _trace_answer(sim, c == code)})
	var t := "La connessione rimbalza su %d server, sparsi nel mondo. Solo uno è quello vero: ha lo stesso codice degli addebiti sul conto. Quale?" % opts.size()
	if drop > 0:
		t += " " + Lang.t("(Con la sua Logica, %s ne ha già scartati %d.)") % [sim.sim_name, drop]
	ChoiceUi.ask("Traccia la connessione", t, options, right)


func _trace_answer(sim: Sim, ok: bool) -> String:
	if ok:
		traced = true
		SimLife.remember(sim, "Ha tracciato l'hacker fino a un indirizzo.", true)
		return "Un indirizzo. Un capannone fuori città, a nome di una ditta che non esiste. Ora si può chiamare la polizia."
	director.mal.feed("hacker", 5.0)
	director._sync_phases()
	sim.lose_sanity(4.0, "")
	return "Sbagliato. Sullo schermo compare una riga: «ACQUA». Poi «FUOCO». Poi lo schermo si spegne. Si è accorto di voi."


func call_police(sim: Sim) -> void:
	if not traced:
		Game.notify("Alla polizia serve un indirizzo. Prima bisogna tracciare la connessione.")
		return
	@warning_ignore("integer_division")
	var refund := stolen / 2
	if refund > 0:
		Game.earn(refund)
	SimLife.remember(sim, "Ha fatto arrestare l'hacker.", true)
	var text := "%s dà l'indirizzo alla polizia. Due ore dopo, al telegiornale: arrestato un uomo in un capannone pieno di schermi. Sui muri, le foto di tante case. Anche la vostra." % sim.sim_name
	if refund > 0:
		text += " " + Lang.t("La banca restituisce %s.") % Game.format_money(refund)
	director.resolve("hacker", text)


# --- sicari ------------------------------------------------------------------

func pay_amount() -> int:
	return maxi(PAY_MIN, int(Game.money * 0.5))


## Affrontare i sicari: conta soprattutto il Fisico, un po' la Logica.
func fight(s: Sim) -> String:
	var score := float(s.skills.get("fisico", 0.0)) * 0.1 + float(s.skills.get("logica", 0.0)) * 0.03 + randf() * 0.5
	if score >= 0.7:
		s.needs.energia = maxf(0.0, s.needs.energia - 30.0)
		s.needs.comfort = maxf(0.0, s.needs.comfort - 20.0)
		s.lose_sanity(10.0, "")
		SimLife.remember(s, "Ha messo in fuga due sicari, sulla porta di casa.", true)
		director.next_ep["hacker"] = Game.minutes + 2.0 * 1440.0
		return "%s li affronta sulla porta. Uno cade sui gradini, l'altro lo trascina via. L'auto scura riparte a fari spenti. Torneranno." % s.sim_name
	if not kidnap_used and randf() < 0.6:
		kidnap(s)
		return "%s prova a chiudere la porta, ma sono in due. Lo caricano in macchina. L'auto sparisce in fondo alla strada." % s.sim_name
	s.die("è stato ucciso dai sicari dell'hacker.")
	return "Si sente un colpo solo, attutito. Poi l'auto scura riparte."


func pay_hitmen(s: Sim) -> String:
	var amount := pay_amount()
	if Game.money < amount:
		return fight(s)
	Game.money -= amount
	Game.money_changed.emit(Game.money)
	stolen += amount
	director.next_ep["hacker"] = Game.minutes + 3.0 * 1440.0
	SimLife.remember(s, "Ha pagato due uomini per farli andare via.", false)
	return "%s consegna %s in una busta. Uno dei due conta i soldi, sorride, e se ne vanno. «A presto», dice." % [s.sim_name, Game.format_money(amount)]


# --- rapimento ---------------------------------------------------------------

func kidnap(s: Sim) -> void:
	kidnap_used = true
	kidnapped = s.sim_name
	kidnap_since = Game.minutes
	escape_tries = 0
	var others := _family().filter(func(x): return x != s)
	kidnap_only = others.is_empty()
	s.interrupt()
	s.queue.clear()
	s.at_work = true
	s.visible = false
	s.away_until = 1.0e12
	s.set_meta("rapito", true)
	s.queue_changed.emit()
	if Game.selected_sim == s and not others.is_empty():
		Game.select_sim(others[0])
	SimLife.remember(s, "È stato rapito.", false)
	for o in others:
		o.lose_sanity(15.0, "")
		SimLife.remember(o, "Hanno rapito %s." % s.sim_name, false)
	Game.family_changed.emit()


func kidnapped_sim() -> Sim:
	for s in Game.sims:
		if s.sim_name == kidnapped and not s.dead:
			return s
	return null


func release(text: String) -> void:
	var s := kidnapped_sim()
	kidnapped = ""
	if s == null:
		return
	s.remove_meta("rapito")
	s.at_work = false
	s.away_until = -1.0
	s.visible = true
	if s.lot != director.lot:
		s.change_lot(director.lot, Lot.STOP_CELL)
	s.teleport(Lot.STOP_CELL)
	s.lose_sanity(12.0, "")
	s.needs.fame = maxf(5.0, s.needs.fame * 0.3)
	s.needs.igiene = maxf(5.0, s.needs.igiene * 0.3)
	SimLife.remember(s, "È tornato a casa dopo il rapimento.", true)
	s.queue_changed.emit()
	Game.notify(text % s.sim_name if text.contains("%s") else text)
	Game.family_changed.emit()


func _kidnap_hour(day: int, hour: int) -> void:
	var s := kidnapped_sim()
	if s == null:
		kidnapped = ""
		return
	if kidnap_only:
		# l'ultimo della famiglia: ogni giorno una possibilità di fuga, poi basta
		if hour == 10 and day != _escape_day:
			_escape_day = day
			escape_scene(s)
		return
	if hour == 9 and day != _escape_day:
		_escape_day = day
		var days := (Game.minutes - kidnap_since) / 1440.0
		if randf() < 0.06 + days * 0.06:
			release("%s è riuscito a scappare. È arrivato a piedi, scalzo, dalla statale.")
			return
	if hour == 20 and day != _ransom_day and director.someone_home() and Game.inquietudini:
		_ransom_day = day
		Game.inquietudini.ring("riscatto")


## La telefonata del riscatto: si paga e torna (e l'hacker si calma di una fase).
func ransom_call(sim: Sim) -> void:
	var s := kidnapped_sim()
	if s == null:
		Game.notify("Dall'altra parte, solo il fischio di un modem.")
		return
	var amount := maxi(RANSOM_MIN, int(Game.money * 0.4))
	var t := "Una voce sintetica: «%s sta bene. Per ora. %s, sul conto che vi diamo. Avete un minuto.»" % [s.sim_name, Game.format_money(amount)]
	var opts: Array = [
		{"label": "Paga il riscatto (%s)" % Game.format_money(amount), "off": Game.money < amount, "fn": func(): return _pay_ransom(amount)},
		{"label": "Riattacca", "fn": func(): return "%s riattacca. Le mani tremano." % sim.sim_name},
	]
	ChoiceUi.ask("Il riscatto", t, opts, 0 if Game.money >= amount else 1)


func _pay_ransom(amount: int) -> String:
	if Game.money < amount:
		return "Non ci sono abbastanza soldi. La voce riattacca."
	Game.money -= amount
	Game.money_changed.emit(Game.money)
	stolen += amount
	director.mal.step_down("hacker")
	director._sync_phases()
	release("All'alba un'auto scura rallenta davanti a casa. Si apre una portiera: è %s. L'auto riparte prima che si chiuda.")
	return "Il bonifico parte. La voce dice solo: «Domattina.»"


const ESCAPES := [
	{"skill": "fisico", "label": "Sfonda la porta", "ok": "%s prende la rincorsa e la porta cede. Corre nel buio finché non vede le luci della statale."},
	{"skill": "manualita", "label": "Scassina la serratura con un filo di ferro", "ok": "Click. %s esce in punta di piedi. Nessuno se ne accorge."},
	{"skill": "carisma", "label": "Convinci la guardia a lasciarti andare", "ok": "%s parla per ore. Alla fine la guardia apre, e guarda dall'altra parte."},
	{"skill": "logica", "label": "Indovina il codice del lucchetto", "ok": "Quattro cifre, tre tentativi. Al terzo il lucchetto si apre. %s non ci crede neanche lui."},
]


func escape_chance(s: Sim, skill: String) -> float:
	return clampf(0.12 + float(s.skills.get(skill, 0.0)) * 0.07, 0.12, 0.85)


## Il rapito era l'ultimo della famiglia: una scena al giorno, per tre giorni.
func escape_scene(s: Sim) -> void:
	escape_tries += 1
	var t := "Giorno %d. Una stanza senza finestre, una lampadina, una sedia. Fuori qualcuno guarda la TV. %s ha una sola occasione oggi." % [escape_tries, s.sim_name]
	var opts: Array = []
	var best := 0
	for i in ESCAPES.size():
		var e: Dictionary = ESCAPES[i]
		var ch := escape_chance(s, e.skill)
		if ch > escape_chance(s, ESCAPES[best].skill):
			best = i
		opts.append({"label": "%s (%d%%)" % [Lang.t(e.label), int(round(ch * 100.0))], "fn": func(): return _try_escape(s, e)})
	ChoiceUi.ask("Prigioniero", t, opts, best)


func _try_escape(s: Sim, e: Dictionary) -> String:
	if randf() < escape_chance(s, e.skill):
		var ok: String = Lang.t(e.ok) % s.sim_name
		release("%s è tornato a casa, a piedi, all'alba.")
		return ok
	if escape_tries >= 3:
		_kill_kidnapped(s)
		return "Questa volta se ne accorgono. La porta si chiude, e non si riapre più."
	s.lose_sanity(8.0, "")
	return "Lo riprendono subito. Domani ci riproverà."


func _kill_kidnapped(s: Sim) -> void:
	kidnapped = ""
	s.remove_meta("rapito")
	s.at_work = false
	s.away_until = -1.0
	if s.lot != director.lot:
		s.change_lot(director.lot, Lot.STOP_CELL)
	s.teleport(Lot.STOP_CELL)
	s.visible = true
	s.die("non è mai tornato dal rapimento. Hanno ritrovato i suoi vestiti piegati sul vialetto.")


# --- salvataggio ---------------------------------------------------------------

func serialize() -> Dictionary:
	return {"code": code, "number": number, "stolen": stolen, "blocked": pc_blocked, "fixed": pc_fixed, "traced": traced,
		"kused": kidnap_used, "kid": kidnapped, "ksince": kidnap_since, "konly": kidnap_only, "tries": escape_tries,
		"eday": _escape_day, "rday": _ransom_day}


func deserialize(d: Dictionary) -> void:
	reset()
	code = str(d.get("code", ""))
	number = str(d.get("number", ""))
	stolen = int(d.get("stolen", 0))
	pc_blocked = bool(d.get("blocked", false))
	pc_fixed = bool(d.get("fixed", false))
	traced = bool(d.get("traced", false))
	kidnap_used = bool(d.get("kused", false))
	kidnapped = str(d.get("kid", ""))
	kidnap_since = float(d.get("ksince", 0.0))
	kidnap_only = bool(d.get("konly", false))
	escape_tries = int(d.get("tries", 0))
	_escape_day = int(d.get("eday", -1))
	_ransom_day = int(d.get("rday", -1))
	var s := kidnapped_sim()
	if s:
		s.set_meta("rapito", true)
		s.at_work = true
		s.visible = false
		s.away_until = 1.0e12
