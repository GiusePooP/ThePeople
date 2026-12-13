class_name HorrorDirector
extends Node3D
## Il regista dell'orrore. Finché nessuno provoca niente, è una casa normale.
## Le maledizioni (vedi Maledizioni) salgono quando la famiglia fa la cosa
## sbagliata: il telescopio, la frequenza vuota, il buio, lo specchio, l'orologio
## caricato troppo, un morto in casa, il deep web. Ogni maledizione ha cinque fasi:
## indizi sempre più chiari (fasi 1-3, si torna indietro smettendo), poi gli
## episodi veri (fasi 4-5, si va avanti finché non la si risolve).

signal event_started(id: String)
signal event_ended(id: String)

const MAJOR: Array[String] = ["eternal_night", "alien_invasion", "haunting", "doppelganger"]
## A che ora può cominciare un episodio di ciascuna maledizione.
const START_HOUR := {"eternal_night": 21, "alien_invasion": 23, "haunting": 0, "doppelganger": 23, "hacker": 2}
## Da che fase ci sono episodi veri (prima solo indizi).
const EP_MIN_PHASE := {"eternal_night": 2, "alien_invasion": 2, "haunting": 2, "doppelganger": 2, "mezzanotte": 2, "hacker": 5}
const EP_CHANCE := [0.0, 0.0, 0.1, 0.2, 0.4, 0.65]          # probabilità per notte, per fase
const EP_GAP := [0.0, 0.0, 2.5, 1.6, 1.0, 0.5]              # giorni minimi tra due episodi, per fase
const EP_DUR := [1.0, 1.0, 0.45, 0.7, 1.0, 1.3]             # durata degli episodi, per fase
const CLUE_CHANCE := [0.0, 0.05, 0.08, 0.12, 0.16, 0.2]     # indizi all'ora, per fase
const MAX_EVENT_MIN := 18.0 * 60.0     # nessun episodio dura più di così, qualunque cosa succeda
const QUIET_AFTER := 6.0 * 60.0        # dopo un episodio, qualche ora senza stranezze
## Quanto sale una maledizione a ogni provocazione (se l'azione non dice altro).
const FEED := {"alien_invasion": 6.0, "eternal_night": 3.0, "doppelganger": 4.0, "mezzanotte": 7.0, "haunting": 6.0, "hacker": 3.0}
const DEATH_FEED := 35.0               # un morto in casa richiama qualcosa
const DARK_FEED := 1.0                 # per ogni Sim sveglio al buio, ogni ora di notte

const WHISPERS := [
	"Senti dei passi in soffitta. Non avete una soffitta.",
	"Qualcuno ha bussato tre volte alla porta. Fuori non c'è nessuno.",
	"Il frigorifero è pieno di terra umida.",
	"%s giura di aver sentito %s chiamare dal giardino. Ma %s era in casa.",
	"Sullo specchio del bagno c'è scritto NON DORMIRE.",
	"Il cane dei vicini abbaia verso la vostra finestra da un'ora. I vicini non hanno un cane.",
	"Nella cassetta della posta c'è una foto di %s che dorme. Scattata da dentro casa.",
	"Le tende si muovono. Le finestre sono chiuse.",
]

## Una riga a volte, mentre si fa la cosa sbagliata.
const SPECIAL_LORE := {
	"haunting": ["Una voce dall'altra parte del telefono ripete il tuo indirizzo, poi ride.", "Il diario dice: \"Lei è ancora qui. Non dormite alle tre.\""],
	"doppelganger": ["Per un istante, il riflesso ha sorriso un secondo dopo.", "Il riflesso di %s ha sbattuto le palpebre. %s no."],
	"alien_invasion": ["Nel telescopio, una stella si è mossa. Poi un'altra. Poi si sono girate verso di te.", "Tra le scariche della frequenza vuota, un ritmo. Tre impulsi, una pausa. Tre impulsi."],
	"eternal_night": ["Al buio, %s ha sentito qualcuno respirare nell'angolo della stanza."],
	"mezzanotte": ["La molla dell'orologio scricchiola. %s gira la chiavetta ancora un po'.", "Il pendolo batte più forte, adesso. Quasi impaziente."],
	"hacker": ["Una finestra si apre da sola sullo schermo: «ciao %s».", "Il modem fischia anche dopo che %s si è scollegato."],
}

## Gli indizi: dicono, velati, cosa la sta provocando e come se ne esce.
const CLUES := {
	"haunting": [
		"Il vecchio diario è aperto sul tavolo. Nessuno l'ha preso dalla libreria.",
		"Una sedia a tavola è spostata, come se aspettasse qualcuno che non c'è più.",
		"Sulla porta della camera, all'altezza di un bambino, qualcuno ha inciso una croce.",
		"Le pagine della preghiera di liberazione sono segnate con un'orecchia.",
		"Odore di fiori appassiti in corridoio. Come a un funerale.",
	],
	"doppelganger": [
		"Lo specchio è appannato dall'interno.",
		"%s ha sentito la propria voce chiamarlo dal bagno.",
		"Sul vetro dello specchio, l'impronta di una mano. Dalla parte sbagliata.",
		"Qualcuno ha girato lo specchio verso il muro. Nessuno ammette di averlo fatto.",
		"Il riflesso di %s ha le spalle più larghe. Come se si stesse preparando.",
	],
	"alien_invasion": [
		"Sopra il tetto, tre luci ferme in triangolo. Poi niente.",
		"La radio si accende sulla frequenza vuota. Il ritmo è sempre lo stesso: tre impulsi.",
		"Il telescopio è girato verso il cielo, anche se nessuno l'ha toccato.",
		"Nel prato, un cerchio d'erba schiacciata.",
		"Gli impulsi della radio sembrano una domanda. Aspettano una risposta.",
	],
	"eternal_night": [
		"Fuori dalla finestra c'è qualcuno fermo, al buio. Dove arriva la luce del lampione non c'è più.",
		"Le ombre in casa sono più lunghe del solito. Sotto le lampade, invece, sono normali.",
		"Il sole è tramontato prima. Di parecchio.",
		"Una lampadina si è fulminata da sola. Al buio, qualcuno ha riso.",
		"Chi resta sveglio al buio dice di sentire dei passi. Chi accende la luce, no.",
	],
	"infestazione": [
		"Odore di cibo andato a male. Viene dai piatti lasciati in giro.",
		"Sulle briciole di un piatto sporco cammina qualcosa.",
		"Nel frigo c'è un buco rosicchiato nel cartone del latte.",
		"Sul davanzale, un'esca per topi che nessuno ha messo. Sopra c'è scritto un numero: la disinfestazione.",
	],
	"fogna": [
		"Lo scarico gorgoglia anche quando nessuno lo usa.",
		"Sul bordo del lavandino, un anello nero che non va via.",
		"Dai tubi arriva un rumore di passi, piccoli e bagnati.",
		"Sotto la porta del bagno filtra un rivolo scuro.",
	],
	"pianoforte": [
		"Sul leggio del pianoforte c'è uno spartito che nessuno ha comprato. Le note sono scritte a mano, in una scala che non esiste.",
		"Un tasto del pianoforte resta abbassato, come se qualcuno ci tenesse sopra un dito.",
		"Dopo la musica antica, in casa fa più freddo. Dopo il jazz, no.",
		"Su un foglio infilato nel pianoforte: «Non la suonate più. Se non basta, bruciatelo.»",
	],
	"morte": [
		"Un pezzo degli scacchi è caduto. Il re bianco, a faccia in giù.",
		"Sulla scacchiera qualcuno ha mosso il nero. Nessuno gioca col nero.",
		"Qualcuno ha lasciato un biglietto sotto la scacchiera: «Gioca con me. Ma pensa, prima di muovere.»",
		"La sedia di fronte alla scacchiera è fredda come il marmo.",
	],
	"quadro": [
		"Sulla tela del cavalletto c'è un'impronta umida, come di una mano palmata.",
		"La vernice verde del quadro non si asciuga. Odora di mare.",
		"Chi guarda il quadro troppo a lungo sente il rumore delle onde.",
		"Nel vecchio diario, un'ultima pagina parla di un quadro e di un rito. Andrebbe letta.",
	],
	"bambola": [
		"Il vestito della bambola è stirato, anche se nessuno l'ha toccato.",
		"Sotto la bambola c'è un biglietto a pastello: «Di giorno dormo».",
		"La bambola ha un graffio di cenere sulla guancia, come se si fosse avvicinata al fuoco. E poi allontanata.",
		"Di giorno la bambola è fredda e pesante. Di notte, chi la prende in braccio giura che è tiepida.",
	],
	"mezzanotte": [
		"L'orologio a pendolo ha battuto tredici colpi.",
		"Le lancette del pendolo sono andate avanti di un'ora. Poi indietro di due.",
		"Dentro l'orologio, dietro lo sportello, qualcosa tamburella con le dita.",
		"La chiavetta dell'orologio è calda, come se qualcuno l'avesse appena girata.",
		"Su un biglietto, una calligrafia vecchia: «Chi ferma le lancette mi rimanda a casa».",
	],
}

## Quando una maledizione cambia fase.
const PHASE_UP := {
	"haunting": ["", "La casa è più fredda del solito.", "Di notte, una porta si apre e si chiude. Sempre la stessa.", "Qualcuno cammina per casa di notte. Qualcuno che non c'è più.", "Lei ha deciso di restare. Da qui non se ne va più da sola.", "La casa non è più vostra. È sua."],
	"doppelganger": ["", "Lo specchio sembra più profondo di prima.", "Il riflesso tarda a seguire i movimenti.", "Qualcosa, nel riflesso, ha imparato la vostra voce.", "L'altro ha imparato tutto. Ora vuole il suo posto.", "L'altro non aspetta più che gli apriate."],
	"alien_invasion": ["", "Strane luci nel cielo, nelle notti limpide.", "Il cielo sopra la casa ronza.", "Qualcosa lassù ha guardato giù. E ha visto voi.", "Le stelle si sono fermate. Non è più solo la vostra casa.", "Il cielo è pieno. Ovunque."],
	"eternal_night": ["", "Il buio in casa sembra più denso.", "La notte arriva prima.", "Fuori, al buio, qualcuno aspetta.", "La notte non vuole più finire.", "Il sole è solo un ricordo."],
	"mezzanotte": ["", "Il ticchettio del pendolo si sente in tutta la casa.", "Lo sportello dell'orologio è socchiuso.", "A mezzanotte, nell'orologio, qualcuno ride.", "Il Signor Mezzanotte ha preso confidenza. Torna quando vuole.", "In casa è sempre mezzanotte."],
	"infestazione": ["", "Una mosca ronza attorno ai piatti sporchi. Poi un'altra.", "Una fila di formiche attraversa la cucina, dritta verso il frigo.", "Uno scarafaggio corre sotto il frigo quando si accende la luce.", "Di notte, nei muri, qualcosa zampetta. Tanti qualcosa.", "I ratti non scappano più quando entrate in una stanza."],
	"fogna": ["", "Dagli scarichi sale un odore strano.", "L'acqua nera risale dagli scarichi.", "L'acqua nera trabocca e si allarga sul pavimento.", "La casa sta allagando. Serve un idraulico.", "L'acqua nera è dappertutto."],
	"pianoforte": ["", "Il pianoforte sembra scordato, anche se nessuno l'ha toccato.", "Di notte, dal pianoforte, qualche nota.", "Il pianoforte suona da solo, sempre più a lungo.", "Il pianoforte non smette più di suonare.", "La musica antica riempie la casa, giorno e notte."],
	"morte": ["", "Il re nero sulla scacchiera è girato verso la sedia vuota.", "La sedia vuota davanti alla scacchiera è sempre un po' spostata, come se qualcuno si fosse appena alzato.", "Mentre giochi da solo, senti qualcuno respirare dall'altra parte del tavolo.", "", ""],
	"quadro": ["", "Dal mare arriva un odore di alghe, fin qui.", "La mattina c'è nebbia. Viene dal mare.", "In città tutti hanno fatto lo stesso sogno.", "Il quadro è finito. Sotto il mare, qualcosa ha aperto un occhio.", "Il mare è salito. E con lui, Lui."],
	"bambola": ["", "La bambola sembra sempre guardare chi entra nella stanza.", "La bambola non sta mai ferma dove la lasciate.", "La bambola si fa trovare dove dormite.", "La bambola ha deciso di giocare. Con voi.", "La casa è il suo giocattolo."],
	"hacker": ["", "La ventola del computer gira forte anche da spento.", "Il computer è più lento. Qualcun altro lo sta usando.", "Lo schermo del computer è nero. Una riga verde lampeggia: PAGA.", "La casa non risponde più a voi. Risponde a lui.", "Qualcuno ha pagato perché voi smettiate di esistere."],
}

var lot: Lot
var camera: CameraRig
var audio: DroneAudio
var mal := Maledizioni.new()
var hacker: Hacker
## Moduli della casa che seguono le maledizioni (hacker, infestazione, fogna, acquario...):
## ognuno può avere reset, on_hour, on_phase, on_resolved, action_ok, action_label,
## on_special, on_used, serialize/deserialize, e le variabili key e curse.
var modules: Array = []
## Tensione complessiva (0..100), calcolata dalle maledizioni: la leggono musica e giornale.
var dread: float:
	get:
		return mal.tension()
	set(_v):
		pass
var pending: String = ""
var used: Array = []
var active: HorrorEvent = null
var active_since: float = 0.0
var last_event: String = ""
var last_event_at: float = -99999.0
var quiet_until: float = 0.0
var next_ep: Dictionary = {}         # id -> minuto dal quale può tornare un episodio
var forced_night: bool = false
var blackout_until: float = -1.0
var _known: Dictionary = {}          # id -> ultima fase vista (per gli avvisi)
var _ep_deaths := 0                  # morti durante l'episodio in corso
var _timed_screens: Array = []       # [Furniture, minuto di spegnimento]
var _watchers: Array = []            # [entità, minuto di sparizione]
var _respawn: Callable                # (name, look, cell) -> Sim, fornita da main
var _postponed := false
var jumpscare: Jumpscare
var followup_data: Dictionary = {}     # per il sosia che "torna" dopo gli alieni
var mirror_data: Dictionary = {}       # per lo skinwalker che esce dallo specchio


func setup(l: Lot, c: CameraRig, respawn: Callable) -> void:
	lot = l
	camera = c
	_respawn = respawn
	audio = DroneAudio.new()
	add_child(audio)
	jumpscare = Jumpscare.new()
	jumpscare.camera = c
	add_child(jumpscare)
	hacker = Hacker.new()
	for m in [hacker, Infestazione.new(), Fogna.new(), Acquario.new(), PianoforteInfestato.new(), Fuoco.new(), Propaganda.new(), MorteScacchi.new(), Paralisi.new(), QuadroSenzaNome.new(), BambolaModulo.new(), Incubo.new()]:
		m.director = self
		add_child(m)
		modules.append(m)
	if not Game.sim_died.is_connected(_on_sim_died):
		Game.sim_died.connect(_on_sim_died)


func reset() -> void:
	if active:
		active.finish()
		active.queue_free()
		active = null
	mal = Maledizioni.new()
	for m in modules:
		m.reset()
	pending = ""
	_postponed = false
	used.clear()
	next_ep.clear()
	_known.clear()
	last_event = ""
	quiet_until = 0.0
	forced_night = false
	blackout_until = -1.0
	Game.clock_glitch = false
	for w in _watchers:
		if is_instance_valid(w[0]):
			w[0].queue_free()
	_watchers.clear()
	_timed_screens.clear()


# --- maledizioni ---------------------------------------------------------------

## Si fa la cosa sbagliata: la maledizione sale (e, ogni tanto, se ne accorge).
func provoke(id: String, amount: float = -1.0, sim: Sim = null) -> void:
	if not Maledizioni.ARCS.has(id):
		return
	if amount < 0.0:
		amount = float(FEED.get(id, 4.0))
	if mal.frozen(id):
		return
	mal.feed(id, amount)
	var lore: Array = SPECIAL_LORE.get(id, [])
	if sim and not lore.is_empty() and mal.phase(id) >= 1 and randf() < 0.25:
		var line: String = lore.pick_random()
		var n := line.count("%s")
		Game.notify(line % ([sim.sim_name, sim.sim_name].slice(0, n)) if n > 0 else line)
	_sync_phases()


## Come provoke, ma senza righe di colore (per le azioni continue).
func provoke_quiet(id: String, amount: float) -> void:
	if mal.frozen(id):
		return
	mal.feed(id, amount)
	_sync_phases()


## Una maledizione è risolta: torna la calma (in casa; i segni sul mondo restano).
func resolve(id: String, text: String = "") -> void:
	if mal.level(id) <= 0.0 and text == "":
		return
	mal.resolve(id)
	_known[id] = 0
	next_ep[id] = Game.minutes + 1440.0
	for m in modules:
		if m.curse == id and m.has_method("on_resolved"):
			m.on_resolved()
	if text != "":
		Game.notify(text)
	audio.sting()
	for s in Game.sims:
		if not s.dead and not s.is_fake and not s.npc:
			SimLife.remember(s, "È finita: %s." % Lang.t(Maledizioni.ARCS[id].nome), true)
			s.add_mood(12.0, 720.0)


## Controlla i cambi di fase e li fa sentire.
func _sync_phases() -> void:
	for id in Maledizioni.ARCS:
		var p := mal.phase(id)
		var old := int(_known.get(id, 0))
		if p == old:
			continue
		_known[id] = p
		for m in modules:
			if m.curse == id and m.has_method("on_phase"):
				m.on_phase(old, p)
		if p > old:
			var line: String = PHASE_UP[id][p]
			if line != "":
				_note(line)
			if p >= 4 and old < 4:
				audio.sting()
				if Maledizioni.ARCS[id].globale:
					_note("Fuori, lontano, le sirene. Tante.")
		elif p == 0:
			_note("Da qualche giorno non succede più niente di strano. Forse è passata.")
		elif p < old:
			_note("La casa sembra più tranquilla, ultimamente.")


## Al buio, di notte, chi è sveglio in casa richiama le ombre: una casa senza
## lampade (o con le luci saltate). Un po' di buio ogni tanto non basta.
func _feed_darkness(hour: int) -> void:
	if not (hour >= 22 or hour < 5):
		return
	var amount := 0.0
	for s in Game.sims:
		if s.dead or s.npc or s.is_fake or s.at_work or not s.visible or s.is_sleeping():
			continue
		var l: Lot = s.lot if s.lot else lot
		if not l.is_indoor(s.cell):
			continue
		if is_blackout() or not _house_has_lamps():
			amount += DARK_FEED
	if amount > 0.0:
		mal.feed("eternal_night", amount)


func _house_has_lamps() -> bool:
	for f in (Game.piani.all_furniture() if Game.piani else lot.furniture):
		if f.has_light():
			return true
	return false


func _on_sim_died(_n: String, _cause: String) -> void:
	if active:
		_ep_deaths += 1
	if not mal.frozen("haunting"):
		mal.feed("haunting", DEATH_FEED)
		_sync_phases()


func module(k: String):
	for m in modules:
		if m.key == k:
			return m
	return null


## La fase di una maledizione (comoda per azioni e menu).
func phase(id: String) -> int:
	return mal.phase(id)


## Un'azione del menu si può fare adesso? (eventi in corso, fasi, computer bloccato)
func action_ok(f: Furniture, ad: Dictionary) -> bool:
	if ad.has("requires_event") and active_id() != ad.requires_event:
		return false
	if ad.has("requires_curse") and active_id() != ad.requires_curse:
		var p := mal.phase(str(ad.requires_curse))
		if p < int(ad.get("curse_min", 1)) or p > int(ad.get("curse_max", 5)):
			return false
	for m in modules:
		if m.has_method("action_ok") and not m.action_ok(f, ad):
			return false
	return true


## L'etichetta da mostrare nel menù (un modulo può aggiungere "(intasato!)" e simili).
func action_label(f: Furniture, ad: Dictionary) -> String:
	var l: String = ad.label
	for m in modules:
		if m.has_method("action_label"):
			l = m.action_label(f, ad, l)
	return l


## Ogni passo di un'azione marcata "hook" (il canale notturno, il pianoforte...).
func on_action_tick(sim: Sim, a: SimAction, dm: float) -> void:
	for m in modules:
		if m.has_method("on_action_tick"):
			m.on_action_tick(sim, a, dm)


## Un Sim si rifiuta di obbedire? (propaganda)
func refuses(sim: Sim, a: SimAction) -> bool:
	for m in modules:
		if m.has_method("refuses") and m.refuses(sim, a):
			return true
	return false


## Azioni che sostituiscono il menù di un oggetto (guasto, in fiamme...). [] = nessuna.
func menu_override(f: Furniture) -> Array:
	for m in modules:
		if m.has_method("menu_override"):
			var acts: Array = m.menu_override(f)
			if not acts.is_empty():
				return acts
	return []


## Perché un Sim non è in casa (rapito, via...), "" se è al lavoro o a casa.
func away_label(s: Sim) -> String:
	for m in modules:
		if m.has_method("away_label"):
			var l: String = m.away_label(s)
			if l != "":
				return l
	return ""


## Un Sim ha finito di usare un oggetto (anche senza special): i moduli lo sanno.
func on_used(sim: Sim, f: Furniture, ad: Dictionary) -> void:
	for m in modules:
		if m.has_method("on_used"):
			m.on_used(sim, f, ad)


# --- orologio ----------------------------------------------------------------

func on_hour(day: int, hour: int) -> void:
	if hour == 0:
		mal.daily()
		_midnight_chime(day)
	_feed_darkness(hour)
	_sync_phases()
	for m in modules:
		if m.has_method("on_hour"):
			m.on_hour(day, hour)
	if active:
		active.on_hour(day, hour)
		return
	_clues(hour)
	_schedule(hour)


## Gli indizi: una stranezza legata alla maledizione più sveglia, sempre più chiara.
func _clues(hour: int) -> void:
	if Game.minutes < quiet_until or not someone_home():
		return
	var night := hour >= 21 or hour < 6
	for id in mal.awake():
		if id == "hacker":
			continue    # l'hacker lascia i suoi indizi da solo (addebiti, mail, modem)
		if id == "mezzanotte" and not has_clock():
			continue    # il ticchettio e i rintocchi solo se c'è davvero un pendolo in casa
		var p := mal.phase(id)
		var ch: float = CLUE_CHANCE[p] * (1.6 if night else 1.0) * (1.5 if Inquietudini.late_night() else 1.0)
		if randf() < ch:
			clue(id)
			return


func clue(id: String) -> void:
	var p := mal.phase(id)
	# un'azione (a volte) e una riga che dice qualcosa (più chiara con le fasi)
	match id:
		"haunting":
			match randi() % 4:
				0:
					_whisper()
				1:
					blackout(6.0)
				2:
					if Game.inquietudini:
						Game.inquietudini.ring("muto")
				_:
					if Game.inquietudini:
						Game.inquietudini.footsteps()
		"doppelganger":
			if randf() < 0.4:
				_move_something()
		"alien_invasion":
			if randf() < 0.4:
				poltergeist()
		"eternal_night":
			if randf() < 0.5:
				_spawn_watcher()
			else:
				blackout(8.0)
		"mezzanotte":
			Game.clock_glitch = true
			get_tree().create_timer(3.0).timeout.connect(func():
				if not (active is EventEternalNight):
					Game.clock_glitch = false)
	var lines: Array = CLUES.get(id, [])
	if lines.is_empty():
		return
	# le prime righe sono le più vaghe: con le fasi si sbloccano quelle più chiare
	var upto := clampi(p + 1, 2, lines.size())
	var line: String = lines[randi() % upto]
	var names: Array = Game.sims.filter(func(s): return not s.dead and not s.npc).map(func(s): return s.sim_name)
	var who: String = names.pick_random() if not names.is_empty() else "qualcuno"
	var n := line.count("%s")
	_note(line % [who, who].slice(0, n) if n > 0 else line)


## Gli episodi veri: arrivano alla loro ora, più spesso con le fasi alte.
func _schedule(hour: int) -> void:
	if pending != "":
		if (_postponed or hour == int(START_HOUR.get(pending, -1))) and someone_home():
			start_event(pending)
		return
	var ids: Array = START_HOUR.keys()
	ids.shuffle()
	for id in ids:
		if hour != int(START_HOUR[id]) or not episode_ready(id):
			continue
		if randf() < EP_CHANCE[mal.phase(id)]:
			start_event(id)
			return


func has_clock() -> bool:
	return (Game.piani.all_furniture() if Game.piani else lot.furniture).any(func(f): return f.def_id == "pendolo")


func episode_ready(id: String) -> bool:
	if id == "mezzanotte" and not has_clock():
		return false
	var p := mal.phase(id)
	return p >= int(EP_MIN_PHASE.get(id, 2)) and not mal.frozen(id) and Game.minutes >= float(next_ep.get(id, 0.0))


func tick(dm: float) -> void:
	if active:
		active.tick(dm)
		# rete di sicurezza: ogni evento si chiude da solo, anche se qualcosa va storto
		var cap: float = active.max_minutes() if active.has_method("max_minutes") else MAX_EVENT_MIN
		if not active.over and (Game.minutes >= active.ends_at + 30.0 or Game.minutes - active_since >= cap):
			active.over = true
		if active.over:
			end_event()
	for t in _timed_screens.duplicate():
		if Game.minutes >= t[1]:
			if is_instance_valid(t[0]) and t[0].user == null:
				t[0].set_active(false)
			_timed_screens.erase(t)
	for w in _watchers.duplicate():
		if not is_instance_valid(w[0]):
			_watchers.erase(w)
			continue
		var s = _nearest(w[0].position)
		if s:
			w[0].face(s.global_position)
		if Game.minutes >= w[1]:
			w[0].fade_out(0.6)
			_watchers.erase(w)
	for m in modules:
		if m.has_method("tick"):
			m.tick(dm)
	audio.intensity = clampf(dread / 100.0 * 0.55 + (0.45 if active else 0.0), 0.0, 1.0)


# --- episodi -----------------------------------------------------------------

## C'è almeno un Sim sul lotto (non al lavoro)?
func someone_home() -> bool:
	for s in Game.sims:
		if not s.dead and not s.at_work:
			return true
	return false


## Le notizie sulle stranezze arrivano solo se qualcuno è in casa a notarle.
func _note(text: String) -> void:
	if someone_home():
		Game.notify(text)


func start_event(id: String, resume_until: float = -1.0, force: bool = false, fase_override: int = 0) -> void:
	if active:
		return
	if resume_until < 0.0 and not force and not someone_home():
		pending = id
		_postponed = true
		return
	# il fantasma arriva solo di notte: se è giorno aspetta la mezzanotte
	if id == "haunting" and resume_until < 0.0 and not force:
		var h := Game.hour_f()
		if h >= 2.5 and h < 22.0:
			pending = id
			_postponed = false
			return
	var ev: HorrorEvent
	var returned: Dictionary = followup_data
	followup_data = {}
	match id:
		"eternal_night":
			ev = EventEternalNight.new()
		"alien_invasion":
			ev = EventAlienInvasion.new()
		"haunting":
			ev = EventHaunting.new()
		"doppelganger":
			ev = EventDoppelganger.new()
			(ev as EventDoppelganger).returned = returned
			if not mirror_data.is_empty():
				(ev as EventDoppelganger).mirror_sim = mirror_data.sim
				(ev as EventDoppelganger).mirror = mirror_data.mirror
		"mezzanotte":
			ev = EventMezzanotte.new()
		"hacker":
			ev = EventSicari.new()
		_:
			return
	pending = ""
	_postponed = false
	# la fase decide quanto è grave l'episodio (avviato a mano senza maledizione: completo)
	var f := fase_override if fase_override > 0 else mal.phase(id)
	ev.fase = f if f >= 2 else 4
	add_child(ev)
	ev.setup(self, lot, camera)
	active = ev
	active_since = Game.minutes
	_ep_deaths = 0
	var cap: float = ev.max_minutes() if ev.has_method("max_minutes") else MAX_EVENT_MIN
	if resume_until > 0.0:
		resume_until = minf(resume_until, Game.minutes + cap)
	ev.start(resume_until)
	# episodi più brevi nelle prime fasi, più lunghi al culmine
	if resume_until <= 0.0 and not ev.over and id in ["eternal_night", "alien_invasion", "haunting", "mezzanotte"]:
		var mult: float = EP_DUR[ev.fase]
		if id == "haunting":
			mult = minf(mult, 1.0)    # mai oltre l'alba
		ev.ends_at = Game.minutes + minf((ev.ends_at - Game.minutes) * mult, cap)
	if not used.has(id):
		used.append(id)
	sting()
	if Game.mode != "live":
		Game.mode = "live"
		Game.mode_changed.emit("live")
	event_started.emit(id)


func end_event() -> void:
	if active == null:
		return
	var id := active.id
	var f := active.fase
	active.finish()
	var follow: String = active.get_meta("followup", "")
	active.queue_free()
	active = null
	_survived(id)
	if follow != "":
		# un evento che ne genera un altro (il rapito che "torna"): niente pausa
		event_ended.emit(id)
		start_event(follow, -1.0, true, mal.phase(follow) if mal.phase(follow) >= 2 else f)
		return
	next_ep[id] = maxf(float(next_ep.get(id, 0.0)), Game.minutes + float(EP_GAP[clampi(f, 2, 5)]) * 1440.0 * randf_range(0.85, 1.3))
	quiet_until = Game.minutes + QUIET_AFTER
	last_event = id
	last_event_at = Game.minutes
	pending = ""
	_postponed = false
	blackout_until = -1.0
	event_ended.emit(id)
	# la notte eterna si spezza se si arriva all'alba di una notte d'assedio senza perdere nessuno
	if id == "eternal_night" and f >= 4 and _ep_deaths == 0 and mal.phase(id) >= 4 and someone_home():
		resolve(id, "Il sole sorge. Questa volta è un'alba vera: le ombre si ritirano sotto i mobili e ci restano. La notte ha perso.")


## A mezzanotte ogni orologio a pendolo batte dodici rintocchi. Se qualcuno l'ha
## caricato troppo, all'ultimo esce il Signor Mezzanotte.
func _midnight_chime(_day: int) -> void:
	var clocks: Array = (Game.piani.all_furniture() if Game.piani else lot.furniture).filter(func(f): return f.def_id == "pendolo")
	if clocks.is_empty():
		return
	for c in clocks:
		var ch := ClockChime.new()
		add_child(ch)
		ch.global_position = c.global_position + Vector3(0, 1.6, 0)
	if active == null and episode_ready("mezzanotte") and someone_home() and randf() < EP_CHANCE[mal.phase("mezzanotte")] * 1.5:
		start_event("mezzanotte", -1.0, true)


func _survived(id: String) -> void:
	var names := {"eternal_night": "Notte eterna", "alien_invasion": "Invasione aliena", "haunting": "Casa infestata", "doppelganger": "L'altro", "mezzanotte": "Il Signor Mezzanotte", "hacker": "I sicari"}
	for s in Game.sims:
		if not s.dead and not s.is_fake and not s.npc and not s.at_work:
			SimLife.bump(s, "eventi")
			SimLife.remember(s, "È sopravvissuto: %s." % names.get(id, id), true)


func active_id() -> String:
	return active.id if active else ""


# --- azioni dei Sim ----------------------------------------------------------

## Chiamato quando un Sim finisce un'azione con "special".
func on_special(sim: Sim, special: String) -> void:
	match special:
		"exorcism":
			_exorcism(sim)
			return
		"answer_signal":
			_answer_signal(sim)
			return
	for m in modules:
		if m.has_method("on_special") and m.on_special(sim, special):
			return
	if not special.begins_with("horror:"):
		return
	var parts := special.split(":")
	var id := parts[1]
	var amount := float(parts[2]) if parts.size() > 2 else -1.0
	if id == "alien_invasion" and parts.size() <= 2 and not (Game.hour_f() >= 20.0 or Game.hour_f() < 5.0):
		amount = (amount if amount > 0.0 else float(FEED[id])) * 0.3   # di giorno le stelle non si vedono
	provoke(id, amount, sim)


## La preghiera di liberazione: davanti a lei la scaccia; altrimenti, nelle
## prime fasi, la allontana un poco.
func _exorcism(sim: Sim) -> void:
	if active is EventHaunting:
		active.exorcise(sim)
		resolve("haunting")
		return
	var p := mal.phase("haunting")
	if p >= 4:
		Game.notify("%s prega a voce alta. La casa resta in silenzio, come se ascoltasse e aspettasse. Le parole servono quando lei è qui." % sim.sim_name)
	elif p >= 1:
		mal.step_down("haunting")
		_sync_phases()
		Game.notify("%s prega a voce alta. Il freddo in corridoio si ritira, per ora." % sim.sim_name)
	else:
		Game.notify("%s recita la preghiera. Non succede niente, ed è un bene." % sim.sim_name)


## Rispondere al segnale col telescopio: con abbastanza logica si chiude la
## conversazione con le stelle. Se si sbaglia, si fanno solo più vicine.
func _answer_signal(sim: Sim) -> void:
	var lg := float(sim.skills.get("logica", 0.0))
	var ok := randf() < clampf(0.2 + lg * 0.08, 0.2, 0.9)
	if ok:
		SimLife.remember(sim, "Ha risposto al segnale. Le stelle se ne sono andate.", true)
		resolve("alien_invasion", "%s ripete i tre impulsi al contrario, con la torcia, verso il cielo. Le luci lassù si fermano. Poi, una alla volta, si spengono. Hanno avuto la loro risposta." % sim.sim_name)
		return
	sim.lose_sanity(10.0, "è impazzito cercando di parlare con le stelle.")
	mal.feed("alien_invasion", 4.0)
	_sync_phases()
	Game.notify("%s prova a rispondere al segnale. Il ritmo cambia, si fa più veloce. Qualcosa lassù si è avvicinato. (Serve più Logica.)" % sim.sim_name)


func on_rescue(by: Sim, target: Sim) -> void:
	if active is EventAlienInvasion:
		active.rescue(target)
	elif target.is_stunned():
		target.interrupt()
	by.speak("hold", 10.0)


## Il riflesso esce dallo specchio: lo skinwalker prende la faccia di chi ci parlava.
func skinwalker_from_mirror(sim: Sim, mirror: Furniture) -> void:
	if active:
		return
	mirror_data = {"sim": sim, "mirror": mirror}
	start_event("doppelganger", -1.0, true)
	mirror_data = {}


func on_banish(by: Sim, target: Sim) -> void:
	if active is EventDoppelganger:
		active.banish(by, target)


# --- piccoli eventi ----------------------------------------------------------

func minor_event() -> void:
	var kinds := ["flicker", "screen", "phone", "moved", "watcher", "whisper", "cold"]
	match kinds.pick_random():
		"flicker":
			blackout(10.0)
			_note("Le luci tremolano per qualche minuto.")
		"screen":
			poltergeist()
		"phone":
			# il telefono squilla davvero: chi risponde sente solo un respiro
			if Game.inquietudini:
				Game.inquietudini.ring("muto")
		"moved":
			_move_something()
		"watcher":
			_spawn_watcher()
		"whisper":
			_whisper()
		"cold":
			for s in Game.sims:
				if not s.at_work:
					s.needs.comfort = maxf(0.0, s.needs.comfort - 15.0)
			_note("Un'ondata di gelo attraversa la casa.")


func poltergeist() -> void:
	var screens := lot.furniture.filter(func(f): return f.has_screen() and f.user == null and not f.is_active())
	if screens.is_empty():
		_move_something()
		return
	var f: Furniture = screens.pick_random()
	f.set_active(true)
	_timed_screens.append([f, Game.minutes + 40.0])
	_note("%s si è acceso da solo." % f.def.name)


func blackout(minutes: float) -> void:
	blackout_until = Game.minutes + minutes


func is_blackout() -> bool:
	return Game.minutes < blackout_until


func _move_something() -> void:
	var cands := lot.furniture.filter(func(f): return f.user == null and f.def_id != "lapide" and not f.has_meta("in_fiamme"))
	cands.shuffle()
	for f in cands:
		var r: int = (f.rot + 1 + randi() % 3) % 4
		var id: String = f.def_id
		var a: Vector2i = f.anchor
		if lot.placement_error(id, a, r, f) == "":
			var st: Dictionary = f.state_data()
			var pt: Dictionary = f.painting.duplicate()
			lot.remove_furniture(f)
			var nf := lot.place_furniture(id, a, r)
			nf.apply_state(st)      # gli stati (bambola maledetta, guasti...) restano
			if not pt.is_empty():
				nf.set_painting(pt)
			_note("Qualcuno ha girato %s. Nessuno l'ha toccato." % Catalog.DEFS[id].name.to_lower())
			return


func _spawn_watcher() -> void:
	for i in 60:
		var c := Vector2i(randi() % Lot.SIZE.x, randi() % Lot.SIZE.y)
		if not lot.is_walkable(c) or lot.is_indoor(c):
			continue
		var s = _nearest(Lot.cell_center(c))
		if s and Vector2(c).distance_to(Vector2(s.cell)) < 8.0:
			continue
		var e := HorrorFactory.shadow_figure(lot)
		add_child(e)
		e.position = Lot.cell_center(c)
		_watchers.append([e, Game.minutes + randf_range(15.0, 35.0)])
		if Game.hour_f() >= 20.0 or Game.hour_f() < 6.0:
			_note("C'è qualcuno fermo in giardino. Guarda verso la casa.")
		return


func _whisper() -> void:
	var names: Array = Game.sims.map(func(s): return s.sim_name)
	if names.is_empty():
		return
	names.shuffle()
	var line: String = WHISPERS.pick_random()
	var n := line.count("%s")
	var other: String = names[1 % names.size()]
	var args: Array = [names[0], other, other].slice(0, n)
	_note(line % args if n > 0 else line)


func _nearest(p: Vector3) -> Sim:
	var best: Sim = null
	var bd := INF
	for s in Game.sims:
		if s.dead or not s.visible:
			continue
		var d := p.distance_to(s.position)
		if d < bd:
			bd = d
			best = s
	return best


func sting() -> void:
	audio.sting()


## Spavento a tutto schermo per il giocatore (rispetta l'opzione dei jumpscare).
func scare_player() -> void:
	audio.sting()
	jumpscare.play()


# --- utilità per gli eventi --------------------------------------------------

## Un Sim che non fa parte della famiglia (vicino, sosia): non si controlla.
func spawn_npc(n: String, look: Dictionary, c: Vector2i) -> Sim:
	var s := Sim.new()
	s.name = "PNG_" + n
	s.npc = true
	s.invited = false        # da fuori non entra in casa finché non lo si invita
	get_parent().add_child(s)
	s.setup(n, look, lot, c)
	return s


func respawn_sim(n: String, look: Dictionary, c: Vector2i) -> Sim:
	return _respawn.call(n, look, c)


func memorial(n: String) -> void:
	lot.place_gravestone(Lot.STOP_CELL - Vector2i(0, 2), n)


## Valori per l'atmosfera (nebbia e colori), letti da main.
func fog_density() -> float:
	return dread / 100.0 * 0.02 + (0.025 if active else 0.0) + mal.phase("quadro") * 0.007   # la nebbia del mare


func saturation() -> float:
	return clampf(1.0 - dread / 100.0 * 0.35 - (0.2 if active else 0.0), 0.35, 1.0)


# --- salvataggio -------------------------------------------------------------

func serialize() -> Dictionary:
	var mods := {}
	for m in modules:
		mods[m.key] = m.serialize()
	return {"mal": mal.serialize(), "mods": mods, "pending": pending, "used": used,
		"next_ep": next_ep.duplicate(), "known": _known.duplicate(),
		"last": last_event, "last_at": last_event_at, "quiet_until": quiet_until,
		"active": active_id(), "active_until": active.ends_at if active else 0.0, "active_fase": active.fase if active else 0}


func deserialize(d: Dictionary) -> void:
	reset()
	mal.deserialize(d.get("mal", {}))
	var mods: Dictionary = d.get("mods", {})
	for m in modules:
		m.deserialize(mods.get(m.key, d.get(m.key, {})))
	pending = str(d.get("pending", ""))
	used = d.get("used", [])
	next_ep = {}
	for k in d.get("next_ep", {}):
		next_ep[str(k)] = float(d.next_ep[k])
	_known = {}
	for k in d.get("known", {}):
		_known[str(k)] = int(d.known[k])
	last_event = str(d.get("last", ""))
	last_event_at = float(d.get("last_at", -99999.0))
	quiet_until = float(d.get("quiet_until", 0.0))
	var act := str(d.get("active", ""))
	if act != "":
		start_event(act, float(d.get("active_until", Game.minutes + 60.0)), false, int(d.get("active_fase", 0)))
