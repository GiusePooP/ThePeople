class_name Updater
extends CanvasLayer
## Aggiornamento automatico all'avvio.
##
## 1. Chiede a GitHub l'ultima release del repository REPO.
## 2. Se il tag (es. "v0.7.0") è più recente della versione in uso e la release
##    contiene il file ASSET_NAME, propone l'aggiornamento.
## 3. Scarica il .pck in user://aggiornamenti e riavvia il gioco: al riavvio
##    l'autoload Boot lo monta prima di tutto il resto.

const REPO := "GiusePooP/ThePeople"
const ASSET_NAME := "ThePeople-update.pck"
const API := "https://api.github.com/repos/%s/releases?per_page=10"

signal status(text: String)

var manual: bool = false
var before_restart: Callable      # es. salvataggio della partita
var _http: HTTPRequest
var _dl: HTTPRequest
var _root: Control
var _title: Label
var _body: Label
var _bar: ProgressBar
var _buttons: HBoxContainer
var _release: Dictionary = {}
var _asset_url: String = ""
var _target_file: String = ""


func _ready() -> void:
	layer = 25
	_http = HTTPRequest.new()
	_http.timeout = 10.0
	_http.request_completed.connect(_on_release_info)
	add_child(_http)
	_dl = HTTPRequest.new()
	_dl.max_redirects = 10
	_dl.request_completed.connect(_on_downloaded)
	add_child(_dl)
	_build()
	_root.visible = false


static func enabled_at_startup() -> bool:
	var cfg := ConfigFile.new()
	cfg.load(Game.SETTINGS_PATH)
	return bool(cfg.get_value("gioco", "aggiornamenti", true))


## manual = true: richiesta dal giocatore (avvisa anche se è già aggiornato).
func check(is_manual: bool = false) -> void:
	manual = is_manual
	if not is_manual and (OS.has_feature("editor") or DisplayServer.get_name() == "headless"):
		return
	if _http.get_http_client_status() != HTTPClient.STATUS_DISCONNECTED:
		return
	# THEPEOPLE_UPDATE_API permette di provare l'aggiornamento con un server locale
	var url := OS.get_environment("THEPEOPLE_UPDATE_API")
	if url == "":
		url = API % REPO
	var err := _http.request(url, ["Accept: application/vnd.github+json"])
	if err != OK:
		_say("Impossibile controllare gli aggiornamenti.")


func _on_release_info(result: int, code: int, _headers: PackedStringArray, body: PackedByteArray) -> void:
	if result != HTTPRequest.RESULT_SUCCESS or code != 200:
		_say("Nessun aggiornamento trovato (server non raggiungibile o repository privato).")
		return
	var parsed = JSON.parse_string(body.get_string_from_utf8())
	# elenco delle release (anche pre-release): si sceglie la versione più alta
	var list: Array = parsed if parsed is Array else ([parsed] if parsed is Dictionary else [])
	var data: Dictionary = {}
	for r in list:
		if not r is Dictionary or r.get("draft", false):
			continue
		if data.is_empty() or Boot.compare(str(r.get("tag_name", "")), str(data.get("tag_name", ""))) > 0:
			data = r
	if data.is_empty():
		_say("Nessuna release pubblicata.")
		return
	_release = data
	var tag := str(data.get("tag_name", ""))
	var current: String = Boot.current_version()
	_asset_url = ""
	for a in data.get("assets", []):
		if str(a.get("name", "")) == ASSET_NAME:
			_asset_url = str(a.get("browser_download_url", ""))
	if tag == "" or Boot.compare(tag, current) <= 0:
		_say("Il gioco è aggiornato (versione %s)." % current)
		return
	if _asset_url == "":
		_say("C'è la versione %s, ma va scaricata a mano da GitHub." % tag)
		return
	_show_offer(tag, current, str(data.get("body", "")))


func _say(text: String) -> void:
	status.emit(text)
	if manual:
		Game.notify(text)


# --- finestra ----------------------------------------------------------------

func _build() -> void:
	_root = Control.new()
	_root.set_anchors_preset(Control.PRESET_FULL_RECT)
	_root.theme = RetroUi.theme()
	add_child(_root)
	var dim := ColorRect.new()
	dim.color = Color(0, 0, 0, 0.75)
	dim.set_anchors_preset(Control.PRESET_FULL_RECT)
	_root.add_child(dim)
	var panel := PanelContainer.new()
	panel.set_anchors_preset(Control.PRESET_CENTER)
	panel.grow_horizontal = Control.GROW_DIRECTION_BOTH
	panel.grow_vertical = Control.GROW_DIRECTION_BOTH
	panel.custom_minimum_size = Vector2(640, 0)
	_root.add_child(panel)
	var col := VBoxContainer.new()
	col.add_theme_constant_override("separation", 12)
	panel.add_child(col)
	_title = RetroUi.label("", 44)
	col.add_child(_title)
	_body = RetroUi.label("", 26, RetroUi.DIM)
	_body.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	_body.custom_minimum_size.x = 600
	col.add_child(_body)
	_bar = ProgressBar.new()
	_bar.custom_minimum_size.y = 18
	_bar.show_percentage = false
	_bar.add_theme_stylebox_override("fill", RetroUi.box(RetroUi.RED, RetroUi.RED, 0))
	_bar.add_theme_stylebox_override("background", RetroUi.box(Color("#1a1916"), Color("#1a1916"), 0))
	_bar.visible = false
	col.add_child(_bar)
	_buttons = HBoxContainer.new()
	_buttons.add_theme_constant_override("separation", 12)
	col.add_child(_buttons)


func _set_buttons(list: Array) -> void:
	for c in _buttons.get_children():
		c.queue_free()
	for b in list:
		_buttons.add_child(RetroUi.button(b[0], b[1], 30))


func _show_offer(tag: String, current: String, notes: String) -> void:
	_title.text = "nuova versione: %s" % tag
	var short := notes.strip_edges()
	if short.length() > 420:
		short = short.substr(0, 420) + "…"
	_body.text = "Hai la %s. Vuoi aggiornare adesso? Il gioco si riavvierà da solo.\n\n%s" % [current, short]
	_bar.visible = false
	_set_buttons([["aggiorna ora", _download], ["più tardi", _close]])
	_root.visible = true


func _close() -> void:
	_root.visible = false


func _download() -> void:
	DirAccess.make_dir_recursive_absolute(Boot.UPDATE_DIR)
	var tag := str(_release.get("tag_name", "nuova")).trim_prefix("v")
	_target_file = Boot.UPDATE_DIR.path_join("ThePeople-%s.pck" % tag)
	_dl.download_file = _target_file + ".parziale"
	_title.text = "scarico l'aggiornamento..."
	_body.text = ""
	_bar.visible = true
	_bar.value = 0
	_set_buttons([])
	if _dl.request(_asset_url) != OK:
		_fail("Download non riuscito.")


func _process(_delta: float) -> void:
	if _bar and _bar.visible and _dl.get_http_client_status() == HTTPClient.STATUS_BODY:
		var total := _dl.get_body_size()
		if total > 0:
			_bar.value = 100.0 * _dl.get_downloaded_bytes() / total
			_body.text = "%.1f / %.1f MB" % [_dl.get_downloaded_bytes() / 1048576.0, total / 1048576.0]


func _on_downloaded(result: int, code: int, _headers: PackedStringArray, _body_bytes: PackedByteArray) -> void:
	if result != HTTPRequest.RESULT_SUCCESS or code != 200:
		_fail("Download non riuscito (errore %d)." % code)
		return
	var tmp := _target_file + ".parziale"
	if FileAccess.file_exists(_target_file):
		DirAccess.remove_absolute(_target_file)
	DirAccess.rename_absolute(tmp, _target_file)
	var cfg := ConfigFile.new()
	cfg.set_value("aggiornamento", "versione", str(_release.get("tag_name", "")).trim_prefix("v"))
	cfg.set_value("aggiornamento", "file", _target_file)
	cfg.save(Boot.INFO_PATH)
	_cleanup_old()
	_title.text = "aggiornamento pronto"
	_body.text = "Il gioco si riavvia per installarlo."
	_bar.value = 100
	_set_buttons([["riavvia", _restart]])


func _restart() -> void:
	if before_restart.is_valid():
		before_restart.call()
	OS.set_restart_on_exit(true)
	get_tree().quit()


func _fail(text: String) -> void:
	_title.text = "aggiornamento non riuscito"
	_body.text = text
	_bar.visible = false
	_set_buttons([["chiudi", _close]])


## Tiene solo l'ultimo aggiornamento scaricato.
func _cleanup_old() -> void:
	var d := DirAccess.open(Boot.UPDATE_DIR)
	if d == null:
		return
	for f in d.get_files():
		if f.ends_with(".pck") and Boot.UPDATE_DIR.path_join(f) != _target_file:
			d.remove(f)
