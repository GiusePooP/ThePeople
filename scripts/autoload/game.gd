extends Node
## Stato globale della partita: tempo, soldi, modalità di gioco, velocità,
## Sim selezionato, notifiche e accesso al file di salvataggio.

signal pantry_requested
signal ghost_note(text: String)         # notifica di nessuno: compare e sparisce
signal family_changed
signal money_changed(value: int)
signal mode_changed(mode: String)
signal speed_changed(speed: int)
signal notified(text: String)
signal selected_sim_changed(sim)
signal hour_passed(day: int, hour: int)
signal sim_removed(sim)
signal sim_died(sim_name: String, cause: String)
signal newspaper_read(sim)

## Minuti di gioco per secondo reale. Come in The Sims: normale, veloce, ultra
## (+ ultra automatica quando tutti dormono o sono fuori casa).
const SPEEDS: Array[float] = [0.0, 1.5, 6.0, 18.0]
const SPEED_LABELS: Array[String] = ["Pausa", ">", ">>", ">>>"]
const SPEED_TIPS: Array[String] = ["Pausa (Spazio)", "Normale (1)", "Veloce (2)", "Ultra (3)"]
const AUTO_ULTRA := 45.0
const DAY_NAMES: Array[String] = ["Lunedì", "Martedì", "Mercoledì", "Giovedì", "Venerdì", "Sabato", "Domenica"]
const SAVE_VERSION := 1
const START_MONEY := 6000
const EMPTY_LOT_MONEY := 20000
const START_MINUTES := 7.0 * 60.0 + 30.0

var money: int = START_MONEY
var minutes: float = START_MINUTES
var speed: int = 1
var mode: String = "live"            # "live", "buy", "build"
var free_will: bool = true
var sims: Array = []
var selected_sim = null
var director = null                 # HorrorDirector
var quartiere = null                # Quartiere (vicini, strada, declino)
var clock_glitch: bool = false
var mail_day: int = -1
var mail_waiting: bool = false      # il postino ha lasciato posta nella cassetta
var bills: Array = []               # [{"amount": int, "day": int}] bollette da pagare
var pantry: Array = []              # frigo: [{"t": tipo, "q": porzioni, "exp": minuto di scadenza, "rot": bool}]
var deliveries: Array = []          # spese ordinate: minuto di consegna
var family: Array = []              # la famiglia della foto: [{"name", "look" (salvato)}]
var departed: Array = []
var departed_day: Dictionary = {}    # nome -> giorno della morte            # chi non c'è più: nomi
var emergency_done: bool = false    # il segnale d'emergenza è andato in onda (lampioni spenti)
var inquietudini = null
var weather = null                  # Meteo (stagioni e tempo)
var piani = null                    # Piani (scantinato, piano terra, piani di sopra, tetti)
var deep_thefts: int = 0            # furti subiti navigando nel deep web
var services: Dictionary = {}       # Servizi: scherzi telefonici, malware del computer
var day_light: bool = false        # Compra/Costruisci: luce di mezzogiorno anche di notte
var auto_ultra: bool = false
var ui_hold: int = 0             # finestre che tengono il gioco in pausa (giornale)
var dreaming: bool = false           # il Sim sta facendo il sogno del magazzino
var dreams_enabled: bool = true      # i test lo spengono: il sogno casuale fermerebbe il mondo
## Il giocatore ha scelto una velocità mentre l'ultra automatica era attiva
## (es. il Sim è al lavoro): la si rispetta finché la situazione non cambia.
var ultra_off: bool = false
var game_over: bool = false
## Vicini di casa: [{"name", "seed", "friend" -100..100, "works", "met"}].
var neighbors: Array = []

## Il mondo fuori crolla piano piano: 1 = tutto normale, 0 = non c'è più nessuno.
const NEIGHBOR_NAMES := ["Ornella", "Pasquale", "Rita", "Tonino", "Graziella", "Vito", "Assunta", "Cosimo"]        # impostata da main: tutti dormono o sono fuori
var start_kind: String = "casa"     # "casa" (arredata) o "vuoto" (lotto vuoto, più soldi)


const SETTINGS_PATH := "user://impostazioni.cfg"
const BUILD_NOTE := "base"


## Impostazioni (salvate in user://impostazioni.cfg).
var subtitles: bool = true
var volumes: Dictionary = {"Musica": 0.8, "Effetti": 0.8, "Voci": 0.9}
var fullscreen: bool = false
var jumpscares: bool = true
## Dimensione dell'interfaccia (HUD e menù di pausa), da 0.75 a 1.5.
var ui_scale: float = 1.0
signal ui_scale_changed(s: float)


func _ready() -> void:
	_setup_input()
	var cfg := ConfigFile.new()
	if cfg.load(SETTINGS_PATH) == OK:
		Ps1.enabled = bool(cfg.get_value("grafica", "ps1", true))
		subtitles = bool(cfg.get_value("gioco", "sottotitoli", true))
		fullscreen = bool(cfg.get_value("grafica", "schermo_intero", false))
		jumpscares = bool(cfg.get_value("gioco", "jumpscare", true))
		UiTheme.style = str(cfg.get_value("grafica", "interfaccia", "arco"))
		ui_scale = clampf(float(cfg.get_value("grafica", "scala_interfaccia", 1.0)), 0.75, 1.5)
		for b in volumes:
			volumes[b] = float(cfg.get_value("audio", b, volumes[b]))
	if fullscreen:
		set_fullscreen.call_deferred(true)


func set_ui_scale(s: float) -> void:
	s = clampf(snappedf(s, 0.05), 0.75, 1.5)
	if is_equal_approx(s, ui_scale):
		return
	ui_scale = s
	save_setting("grafica", "scala_interfaccia", s)
	ui_scale_changed.emit(s)


func set_fullscreen(on: bool) -> void:
	fullscreen = on
	if DisplayServer.get_name() != "headless":
		DisplayServer.window_set_mode(DisplayServer.WINDOW_MODE_FULLSCREEN if on else DisplayServer.WINDOW_MODE_WINDOWED)
	save_setting("grafica", "schermo_intero", on)


func save_setting(section: String, key: String, value) -> void:
	var cfg := ConfigFile.new()
	cfg.load(SETTINGS_PATH)
	cfg.set_value(section, key, value)
	cfg.save(SETTINGS_PATH)


func reset() -> void:
	ui_hold = 0
	money = START_MONEY
	minutes = START_MINUTES
	speed = 1
	mode = "live"
	free_will = true
	sims.clear()
	selected_sim = null
	clock_glitch = false
	mail_waiting = false
	bills.clear()
	pantry.clear()
	deliveries.clear()
	family.clear()
	deep_thefts = 0
	services = {}
	departed.clear()
	departed_day.clear()
	emergency_done = false
	game_over = false
	money_changed.emit(money)


# --- tempo -------------------------------------------------------------------

func day() -> int:
	return int(minutes / 1440.0)


func hour_f() -> float:
	return fmod(minutes, 1440.0) / 60.0


func is_weekday() -> bool:
	return day() % 7 < 5


func clock_text() -> String:
	if clock_glitch:
		return "%s %d%d:%d%d" % [DAY_NAMES[day() % 7].substr(0, 3), randi() % 3, randi() % 10, randi() % 6, randi() % 10]
	var m := int(fmod(minutes, 1440.0))
	return "%s %02d:%02d" % [DAY_NAMES[day() % 7].substr(0, 3), int(m / 60.0), m % 60]


func game_delta(real_delta: float) -> float:
	if mode != "live":
		return 0.0   # come nel gioco originale, Compra e Costruisci fermano il tempo
	if speed > 0 and auto_ultra and not ultra_off:
		return real_delta * AUTO_ULTRA
	return real_delta * SPEEDS[speed]


## Fa avanzare l'orologio ed emette un segnale per ogni ora intera superata.
func advance(dm: float) -> void:
	var before := int(minutes / 60.0)
	minutes += dm
	var after := int(minutes / 60.0)
	for h in range(before + 1, after + 1):
		hour_passed.emit(int(h / 24.0), h % 24)


## Velocità scelta dal giocatore (tasti o pulsanti): interrompe anche l'ultra automatica.
func user_speed(s: int) -> void:
	if auto_ultra:
		ultra_off = s != 3   # ">>>" la riattiva, le altre la sospendono
	set_speed(s)


func set_speed(s: int) -> void:
	if game_over and s > 0:
		return   # a partita finita il mondo resta fermo
	if ui_hold > 0 and s > 0:
		return   # c'è una pagina aperta (il giornale): il tempo resta fermo finché non si chiude
	speed = clampi(s, 0, SPEEDS.size() - 1)
	speed_changed.emit(speed)


## Quanto si guastano musica e suoni: il mondo che crolla, o una maledizione in casa.
func distortion() -> float:
	var k := 1.0 - society()
	if director:
		k = maxf(k, director.dread / 100.0 * 0.7)
	return clampf(k, 0.0, 1.0)


## Quanto è "normale" il mondo fuori (1 = tutto a posto, 0 = non c'è più nessuno).
## Non dipende più dai giorni: crolla solo con le fasi finali di un evento globale.
func society() -> float:
	if director and director.mal:
		return director.mal.society()
	return 1.0


func init_neighbors() -> void:
	neighbors.clear()
	var names := NEIGHBOR_NAMES.duplicate()
	names.shuffle()
	for i in 6:
		neighbors.append({"name": names[i], "seed": randi(), "friend": 0.0, "works": randf() < 0.5, "met": false})


func neighbor(n: String) -> Dictionary:
	for e in neighbors:
		if e.name == n:
			return e
	return {}


## Aspetto del vicino, sempre lo stesso (generato dal suo seme).
func neighbor_look(e: Dictionary) -> Dictionary:
	if e.get("look", null) is Dictionary and not e.look.is_empty():
		return SimLook.from_save(e.look)      # un Sim di un'altra famiglia del quartiere
	seed(int(e.seed))
	var look := SimLook.random()
	randomize()
	return look


func add_friendship(n: String, amount: float) -> void:
	var e := neighbor(n)
	if e.is_empty():
		return
	var before := float(e.friend)
	e.met = true
	e.friend = clampf(before + amount, -100.0, 100.0)
	if before < 50.0 and e.friend >= 50.0:
		notify("%s ora è un amico di famiglia." % n)


func set_mode(m: String) -> void:
	if m == mode:
		return
	if m != "live" and director and director.active:
		notify("Non è il momento di mettersi a costruire. Qualcosa è in casa con voi.")
		mode_changed.emit(mode)
		return
	mode = m
	mode_changed.emit(mode)


func select_sim(s) -> void:
	selected_sim = s
	selected_sim_changed.emit(s)


# --- soldi -------------------------------------------------------------------

func spend(amount: int) -> bool:
	if amount > money:
		notify("Non hai abbastanza simoleon (servono %s)." % format_money(amount))
		return false
	money -= amount
	money_changed.emit(money)
	if amount > 0:
		Audio.sfx("cassa", -6.0, randf_range(0.97, 1.03))   # ogni pagamento: registratore di cassa
	return true


func earn(amount: int) -> void:
	money += amount
	money_changed.emit(money)
	if amount > 0:
		Audio.sfx("moneta", -10.0, randf_range(0.97, 1.05))


func charge(amount: int) -> void:
	## Addebito forzato (bollette): il saldo può andare in negativo.
	money -= amount
	money_changed.emit(money)


static func format_money(v: int) -> String:
	var s := str(absi(v))
	var out := ""
	while s.length() > 3:
		out = "." + s.substr(s.length() - 3) + out
		s = s.substr(0, s.length() - 3)
	return ("-§ " if v < 0 else "§ ") + s + out


func notify(text: String) -> void:
	notified.emit(Lang.t(text))


# --- salvataggio (4 slot) ------------------------------------------------------

const SAVE_DIR := "user://salvataggi"
const SLOTS := 4
const OLD_SAVE := "user://salvataggio.json"

var current_slot: int = 0      # 0 = partita mai salvata


static func slot_path(slot: int) -> String:
	return "%s/slot_%d.json" % [SAVE_DIR, slot]


## Il lotto del quartiere in gioco (-1: nessuno) e il cognome della famiglia.
var current_lot: int = -1
var current_surname: String = ""


## Salva sul lotto (di solito quello in gioco). Senza lotto (partite di prova)
## prende il primo libero, con un cognome a caso.
func write_save(data: Dictionary, lot_i: int = -1) -> bool:
	if lot_i < 0:
		lot_i = current_lot
	if lot_i < 0:
		var free := Vicinato.free_lots()
		if free.is_empty():
			notify("Nel quartiere non ci sono lotti liberi: impossibile salvare.")
			return false
		lot_i = int(free[0].id)
	if current_surname == "":
		current_surname = Vicinato.random_surname()
	data["version"] = SAVE_VERSION
	data["surname"] = current_surname
	var r: Dictionary = data.get("riepilogo", {})
	r.merge({
		"famiglia": sims.map(func(s): return s.sim_name),
		"giorno": day() + 1,
		"soldi": money,
		"data": Time.get_datetime_string_from_system(false, true),
	}, true)
	data["riepilogo"] = r
	if not Vicinato.write_lot(lot_i, data, current_surname):
		notify("Impossibile salvare la partita.")
		return false
	current_lot = lot_i
	return true


func read_save(lot_i: int = -1) -> Dictionary:
	if lot_i < 0:
		lot_i = current_lot if current_lot >= 0 else Vicinato.last_playable()
	if lot_i < 0:
		return {}
	var d := Vicinato.read_lot(lot_i)
	if not d.is_empty():
		current_lot = lot_i
		current_surname = str(Vicinato.lot(lot_i).get("family", d.get("surname", "")))
	return d


## Riepilogo di uno slot per i menù ({} se vuoto).
func slot_info(slot: int) -> Dictionary:
	_migrate_old_save()
	if not FileAccess.file_exists(slot_path(slot)):
		return {}
	var parsed = JSON.parse_string(FileAccess.get_file_as_string(slot_path(slot)))
	if not parsed is Dictionary:
		return {}
	var info: Dictionary = parsed.get("riepilogo", {})
	if info.is_empty():
		info = {"famiglia": parsed.get("sims", []).map(func(x): return x.get("name", "?")), "giorno": int(float(parsed.get("minutes", 0)) / 1440.0) + 1, "soldi": int(parsed.get("money", 0)), "data": ""}
	info["modificato"] = FileAccess.get_modified_time(slot_path(slot))
	return info


func latest_slot() -> int:
	var best := 0
	var best_t := -1
	for i in range(1, SLOTS + 1):
		if FileAccess.file_exists(slot_path(i)):
			var t := FileAccess.get_modified_time(slot_path(i))
			if t > best_t:
				best_t = t
				best = i
	return best


func has_save() -> bool:
	return Vicinato.last_playable() >= 0


## I salvataggi della versione 0.6 (un solo file) diventano lo slot 1.
func _migrate_old_save() -> void:
	if FileAccess.file_exists(OLD_SAVE) and not FileAccess.file_exists(slot_path(1)):
		DirAccess.make_dir_recursive_absolute(SAVE_DIR)
		DirAccess.rename_absolute(OLD_SAVE, slot_path(1))


func delete_save(slot: int) -> void:
	if FileAccess.file_exists(slot_path(slot)):
		DirAccess.remove_absolute(slot_path(slot))
	if current_slot == slot:
		current_slot = 0   # la partita in corso non ha più uno slot: al prossimo salvataggio si sceglie


func delete_all_saves() -> void:
	for i in range(1, SLOTS + 1):
		if FileAccess.file_exists(slot_path(i)):
			DirAccess.remove_absolute(slot_path(i))
	Vicinato.reset_all()
	current_slot = 0
	current_lot = -1
	current_surname = ""


# --- comandi -----------------------------------------------------------------

func _setup_input() -> void:
	_bind("cam_left", [KEY_A, KEY_LEFT])
	_bind("cam_right", [KEY_D, KEY_RIGHT])
	_bind("cam_forward", [KEY_W, KEY_UP])
	_bind("cam_back", [KEY_S, KEY_DOWN])
	_bind("cam_rotate_left", [KEY_Q])
	_bind("cam_rotate_right", [KEY_E])
	_bind("rotate_object", [KEY_R, KEY_PERIOD])
	_bind("toggle_pause", [KEY_SPACE, KEY_P])
	_bind("speed_1", [KEY_1])
	_bind("speed_2", [KEY_2])
	_bind("speed_3", [KEY_3])
	_bind("mode_live", [KEY_F1])
	_bind("mode_buy", [KEY_F2])
	_bind("mode_build", [KEY_F3])
	_bind("toggle_walls", [KEY_TAB])
	_bind("toggle_ps1", [KEY_F4])
	_bind("cancel", [KEY_ESCAPE])
	_bind("delete", [KEY_DELETE, KEY_BACKSPACE])
	_bind("quick_save", [KEY_F5])
	_bind("quick_load", [KEY_F9])
	_bind("menu", [KEY_ESCAPE])
	_bind("console", [KEY_QUOTELEFT, KEY_BACKSLASH, KEY_F12])
	var undo := InputEventKey.new()
	undo.physical_keycode = KEY_Z
	undo.ctrl_pressed = true
	if not InputMap.has_action("undo"):
		InputMap.add_action("undo")
	InputMap.action_add_event("undo", undo)


func _bind(action: String, keys: Array) -> void:
	if not InputMap.has_action(action):
		InputMap.add_action(action)
	for k in keys:
		var ev := InputEventKey.new()
		ev.physical_keycode = k
		InputMap.action_add_event(action, ev)
