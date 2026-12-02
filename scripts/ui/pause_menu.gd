class_name PauseMenu
extends CanvasLayer
## Menù di pausa: Riprendi, Salva, Carica, Opzioni, Crediti, Esci dal gioco.
## Mette in pausa la partita e fa suonare piano la musica del menù.

signal resume_requested
signal save_requested
signal load_requested
signal quit_requested(save_first: bool)
signal ps1_changed(on: bool)
signal update_requested
signal title_requested(save_first: bool)
signal back_to_title

var _pages: Dictionary = {}
var _root: Control
var _was_speed := 1
var _from_title := false


func _ready() -> void:
	layer = 24
	visible = false
	_root = Control.new()
	_root.set_anchors_preset(Control.PRESET_FULL_RECT)
	_root.theme = RetroUi.theme()
	add_child(_root)
	var dim := ColorRect.new()
	dim.color = Color(0, 0, 0, 0.86)
	dim.set_anchors_preset(Control.PRESET_FULL_RECT)
	_root.add_child(dim)
	_pages.main = _page_main()
	_pages.options = _page_options()
	_pages.credits = _page_credits()
	_pages.quit = _page_quit()
	_pages.to_title = _page_to_title()
	for k in _pages:
		_root.add_child(_pages[k])


func open() -> void:
	if visible:
		return
	_from_title = false
	_was_speed = Game.speed if Game.speed > 0 else 1
	Game.set_speed(0)
	visible = true
	_show("main")
	Audio.play_music("res://assets/audio/musica/menu.ogg", 1.5)


## page: "main", "quit"...
func open_page(page: String) -> void:
	open()
	_show(page)


## Apre solo una pagina (opzioni o crediti) sopra il menù principale.
func open_from_title(page: String) -> void:
	_from_title = true
	visible = true
	_show(page)


func _back() -> void:
	if _from_title:
		visible = false
		_from_title = false
		back_to_title.emit()
	else:
		_show("main")


func close() -> void:
	if not visible:
		return
	if _from_title:
		_back()
		return
	visible = false
	Audio.mode_music(Game.mode, 1.2)      # torna la musica della modalità (o il silenzio)
	Game.set_speed(_was_speed)
	resume_requested.emit()


func _unhandled_input(event: InputEvent) -> void:
	if not visible:
		return
	if event.is_action_pressed("menu"):
		if _from_title:
			_back()
		elif _pages.main.visible:
			close()
		else:
			_show("main")
		get_viewport().set_input_as_handled()


func _show(page: String) -> void:
	for k in _pages:
		_pages[k].visible = k == page


func _column(title: String, sub: String = "") -> VBoxContainer:
	var col := VBoxContainer.new()
	col.set_anchors_preset(Control.PRESET_CENTER)
	col.grow_horizontal = Control.GROW_DIRECTION_BOTH
	col.grow_vertical = Control.GROW_DIRECTION_BOTH
	col.custom_minimum_size.x = 520
	col.add_theme_constant_override("separation", 12)
	col.add_child(RetroUi.label(title, 64))
	if sub != "":
		col.add_child(RetroUi.label(sub, 30, RetroUi.RED))
	col.add_child(HSeparator.new())
	return col


func _page_main() -> Control:
	var c := _column("THE PEOPLE", "pausa")
	c.add_child(RetroUi.button("riprendi", close))
	c.add_child(RetroUi.button("salva", func(): save_requested.emit()))
	var load_b := RetroUi.button("carica", func(): load_requested.emit())
	c.add_child(load_b)
	c.add_child(RetroUi.button("opzioni", func(): _show("options")))
	c.add_child(RetroUi.button("crediti", func(): _show("credits")))
	c.add_child(RetroUi.button("menù principale", func(): _show("to_title")))
	c.add_child(RetroUi.button("esci dal gioco", func(): _show("quit")))
	var v := RetroUi.label("versione %s" % Boot.current_version(), 22, RetroUi.DIM)
	v.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
	c.add_child(v)
	return c


func _page_options() -> Control:
	var c := _column("OPZIONI")
	for bus in ["Musica", "Effetti", "Voci"]:
		c.add_child(RetroUi.label(bus.to_lower(), 28, RetroUi.DIM))
		var sl := HSlider.new()
		sl.min_value = 0.0
		sl.max_value = 1.0
		sl.step = 0.05
		sl.value = Game.volumes.get(bus, 0.8)
		sl.custom_minimum_size = Vector2(480, 28)
		sl.value_changed.connect(func(v):
			Audio.set_volume(bus, v)
			if bus != "Musica":
				Audio.ui("ui_swatch"))
		c.add_child(sl)
	c.add_child(_toggle("grafica PS1", Ps1.enabled, func(on): ps1_changed.emit(on)))
	c.add_child(_toggle("schermo intero", Game.fullscreen, func(on): Game.set_fullscreen(on)))
	c.add_child(_toggle("traduzione nei fumetti", Game.subtitles, func(on):
		Game.subtitles = on
		Game.save_setting("gioco", "sottotitoli", on)))
	# lingua: un pulsante che passa da italiano a inglese e viceversa
	var lang_b := RetroUi.button("lingua: italiano" if Lang.current == "it" else "lingua: inglese", func(): pass)
	lang_b.pressed.connect(func():
		Lang.set_language("en" if Lang.current == "it" else "it")
		lang_b.text = "lingua: italiano" if Lang.current == "it" else "lingua: inglese")
	c.add_child(lang_b)
	c.add_child(_toggle("jumpscare (spaventi improvvisi)", Game.jumpscares, func(on):
		Game.jumpscares = on
		Game.save_setting("gioco", "jumpscare", on)))
	c.add_child(_toggle("cerca aggiornamenti all'avvio", Updater.enabled_at_startup(), func(on):
		Game.save_setting("gioco", "aggiornamenti", on)))
	c.add_child(RetroUi.button("cerca aggiornamenti adesso", func():
		update_requested.emit()
		close(), 28))
	c.add_child(RetroUi.button("< indietro", _back))
	return c


func _toggle(text: String, on: bool, cb: Callable) -> CheckButton:
	var t := CheckButton.new()
	t.text = text
	t.button_pressed = on
	t.focus_mode = Control.FOCUS_NONE
	t.add_theme_font_size_override("font_size", 30)
	Audio.hook(t)
	t.toggled.connect(cb)
	return t


func _page_credits() -> Control:
	var c := _column("CREDITI")
	var lines := [
		["THE PEOPLE", RetroUi.INK, 40],
		["un simulatore di vita che smette di esserlo", RetroUi.DIM, 26],
		["", RetroUi.INK, 12],
		["ideazione e direzione", RetroUi.RED, 26],
		["GiusePooP", RetroUi.INK, 32],
		["sviluppo", RetroUi.RED, 26],
		["GiusePooP con Claude (Anthropic)", RetroUi.INK, 32],
		["motore", RetroUi.RED, 26],
		["Godot Engine 4.7 (licenza MIT)", RetroUi.INK, 30],
		["font", RetroUi.RED, 26],
		["VT323 di Peter Hull (SIL Open Font License)", RetroUi.INK, 28],
		["musica, voci, effetti, modelli e texture", RetroUi.RED, 26],
		["generati dal codice del gioco", RetroUi.INK, 30],
		["", RetroUi.INK, 12],
		["nessun Sim è stato maltrattato. quasi.", RetroUi.DIM, 24],
	]
	for l in lines:
		var lab := RetroUi.label(l[0], l[2], l[1])
		lab.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
		c.add_child(lab)
	c.add_child(RetroUi.button("< indietro", _back))
	return c


func _page_to_title() -> Control:
	var c := _column("MENÙ PRINCIPALE", "vuoi salvare prima di tornare al menù?")
	c.add_child(RetroUi.button("salva e torna al menù", func(): title_requested.emit(true)))
	c.add_child(RetroUi.button("torna senza salvare", func(): title_requested.emit(false)))
	c.add_child(RetroUi.button("annulla", func(): _show("main")))
	return c


## Chiude il menù senza riprendere il tempo (per passare al menù principale).
func hide_silently() -> void:
	visible = false
	_from_title = false


func _page_quit() -> Control:
	var c := _column("ESCI", "vuoi salvare prima di uscire?")
	c.add_child(RetroUi.button("salva ed esci", func(): quit_requested.emit(true)))
	c.add_child(RetroUi.button("esci senza salvare", func(): quit_requested.emit(false)))
	c.add_child(RetroUi.button("annulla", func(): _show("main")))
	return c
