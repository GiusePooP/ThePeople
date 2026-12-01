extends Node
## Stato globale della partita: tempo, soldi, modalità di gioco, velocità,
## Sim selezionato, notifiche e accesso al file di salvataggio.

signal money_changed(value: int)
signal mode_changed(mode: String)
signal speed_changed(speed: int)
signal notified(text: String)
signal selected_sim_changed(sim)
signal hour_passed(day: int, hour: int)
signal sim_removed(sim)

const SPEEDS: Array[float] = [0.0, 1.0, 3.0, 8.0]   # minuti di gioco per secondo reale
const DAY_NAMES: Array[String] = ["Lunedì", "Martedì", "Mercoledì", "Giovedì", "Venerdì", "Sabato", "Domenica"]
const SAVE_PATH := "user://salvataggio.json"
const SAVE_VERSION := 1
const START_MONEY := 6000
const START_MINUTES := 7.0 * 60.0 + 30.0

var money: int = START_MONEY
var minutes: float = START_MINUTES
var speed: int = 1
var mode: String = "live"            # "live", "buy", "build"
var free_will: bool = true
var sims: Array = []
var selected_sim = null
var director = null                 # HorrorDirector
var clock_glitch: bool = false


const SETTINGS_PATH := "user://impostazioni.cfg"
const BUILD_NOTE := "base"


## Impostazioni (salvate in user://impostazioni.cfg).
var subtitles: bool = true
var volumes: Dictionary = {"Musica": 0.8, "Effetti": 0.8, "Voci": 0.9}
var fullscreen: bool = false


func _ready() -> void:
	_setup_input()
	var cfg := ConfigFile.new()
	if cfg.load(SETTINGS_PATH) == OK:
		Ps1.enabled = bool(cfg.get_value("grafica", "ps1", true))
		subtitles = bool(cfg.get_value("gioco", "sottotitoli", true))
		fullscreen = bool(cfg.get_value("grafica", "schermo_intero", false))
		for b in volumes:
			volumes[b] = float(cfg.get_value("audio", b, volumes[b]))
	if fullscreen:
		set_fullscreen.call_deferred(true)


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
	money = START_MONEY
	minutes = START_MINUTES
	speed = 1
	mode = "live"
	free_will = true
	sims.clear()
	selected_sim = null
	clock_glitch = false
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
	return real_delta * SPEEDS[speed]


## Fa avanzare l'orologio ed emette un segnale per ogni ora intera superata.
func advance(dm: float) -> void:
	var before := int(minutes / 60.0)
	minutes += dm
	var after := int(minutes / 60.0)
	for h in range(before + 1, after + 1):
		hour_passed.emit(int(h / 24.0), h % 24)


func set_speed(s: int) -> void:
	speed = clampi(s, 0, SPEEDS.size() - 1)
	speed_changed.emit(speed)


func set_mode(m: String) -> void:
	if m == mode:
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
	return true


func earn(amount: int) -> void:
	money += amount
	money_changed.emit(money)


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
	notified.emit(text)


# --- salvataggio -------------------------------------------------------------

func write_save(data: Dictionary) -> bool:
	data["version"] = SAVE_VERSION
	var f := FileAccess.open(SAVE_PATH, FileAccess.WRITE)
	if f == null:
		notify("Impossibile salvare la partita.")
		return false
	f.store_string(JSON.stringify(data, "\t"))
	return true


func read_save() -> Dictionary:
	if not FileAccess.file_exists(SAVE_PATH):
		return {}
	var txt := FileAccess.get_file_as_string(SAVE_PATH)
	var parsed = JSON.parse_string(txt)
	if parsed is Dictionary:
		return parsed
	return {}


func has_save() -> bool:
	return FileAccess.file_exists(SAVE_PATH)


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
