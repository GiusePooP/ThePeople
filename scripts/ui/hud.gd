class_name Hud
extends CanvasLayer
## Interfaccia di gioco costruita da codice: barra superiore, pannello inferiore
## che cambia con la modalità, menu a torta, notifiche e suggerimenti.

signal mode_requested(mode: String)
signal speed_requested(speed: int)
signal walls_cycle
signal ps1_toggled(on: bool)
signal save_requested
signal load_requested
signal new_requested
signal buy_chosen(id: String)
signal sell_pressed
signal move_pressed
signal tool_chosen(tool: String, param: int)
signal queue_cancel(index: int)

var _root: Control
var _layout: VBoxContainer
var _clock: Label
var _day: Label
var _money: Label
var _mode_btns: Dictionary = {}
var _speed_btns: Array[Button] = []
var _walls_btn: Button
var _ps1_btn: Button
var _trait: Label
var _notes: VBoxContainer
var _hint: Label
var _bottom: PanelContainer
var _live_box: Control
var _buy_box: Control
var _build_box: Control

# Vivi
var _family: VBoxContainer
var _name: Label
var _mood_bar: ProgressBar
var _need_bars: Dictionary = {}
var _queue: HBoxContainer
var _queue_sig: String = ""
var _job: Label
var _free: CheckBox
var _family_sig: String = ""

# Compra
var _cat_btns: Dictionary = {}
var _items: GridContainer
var _item_btns: Dictionary = {}
var _icons: Dictionary = {}
var _sel_label: Label
var _sell_btn: Button
var _move_btn: Button
var _category: String = "Sedute"

# Costruisci
var _tool_btns: Dictionary = {}
var _swatches: HFlowContainer
var _tool: String = "wall"

# Fine partita
var _over: Control
var _over_title: Label
var _over_sub: Label

# Menu a torta
var _pie: Control
var _pie_cb: Callable


func _ready() -> void:
	layer = 10
	_root = Control.new()
	_root.set_anchors_preset(Control.PRESET_FULL_RECT)
	_root.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_root.theme = UiTheme.build()
	add_child(_root)
	var margin := MarginContainer.new()
	margin.set_anchors_preset(Control.PRESET_FULL_RECT)
	margin.mouse_filter = Control.MOUSE_FILTER_IGNORE
	for side in ["left", "right", "top", "bottom"]:
		margin.add_theme_constant_override("margin_" + side, 10)
	_root.add_child(margin)
	_layout = VBoxContainer.new()
	_layout.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_layout.add_theme_constant_override("separation", 6)
	margin.add_child(_layout)
	_build_top()
	_build_bottom()
	_build_overlays()
	Game.notified.connect(_on_notify)
	Game.mode_changed.connect(_on_mode)
	_on_mode(Game.mode)


# --- costruzione -------------------------------------------------------------

func _build_top() -> void:
	var top := PanelContainer.new()
	_layout.add_child(top)
	var row := HBoxContainer.new()
	row.add_theme_constant_override("separation", 10)
	top.add_child(row)

	var title := Label.new()
	title.text = "The People"
	title.add_theme_font_size_override("font_size", 22)
	title.add_theme_color_override("font_color", UiTheme.OK)
	row.add_child(title)
	row.add_child(VSeparator.new())

	var group := ButtonGroup.new()
	for m in [["live", "Vivi"], ["buy", "Compra"], ["build", "Costruisci"]]:
		var b := _button(m[1], func(): mode_requested.emit(m[0]))
		b.toggle_mode = true
		b.button_group = group
		b.custom_minimum_size.x = 110
		b.tooltip_text = {"live": "F1", "buy": "F2", "build": "F3"}[m[0]]
		row.add_child(b)
		_mode_btns[m[0]] = b

	var spacer := Control.new()
	spacer.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	row.add_child(spacer)

	var clock_box := VBoxContainer.new()
	clock_box.add_theme_constant_override("separation", -4)
	_clock = Label.new()
	_clock.add_theme_font_size_override("font_size", 22)
	_day = Label.new()
	_day.add_theme_color_override("font_color", UiTheme.DIM)
	_day.add_theme_font_size_override("font_size", 13)
	clock_box.add_child(_clock)
	clock_box.add_child(_day)
	row.add_child(clock_box)

	var sgroup := ButtonGroup.new()
	for i in 4:
		var b := _button(["Pausa", "1x", "2x", "3x"][i], func(): speed_requested.emit(i))
		b.toggle_mode = true
		b.button_group = sgroup
		b.tooltip_text = ["Spazio", "1", "2", "3"][i]
		row.add_child(b)
		_speed_btns.append(b)

	_money = Label.new()
	_money.add_theme_font_size_override("font_size", 22)
	_money.add_theme_color_override("font_color", UiTheme.GOLD)
	_money.custom_minimum_size.x = 130
	_money.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
	row.add_child(_money)
	row.add_child(VSeparator.new())

	_walls_btn = _button("Muri: tagliati", func(): walls_cycle.emit())
	_walls_btn.tooltip_text = "Tab: tagliati / alti / bassi"
	_walls_btn.custom_minimum_size.x = 150
	row.add_child(_walls_btn)
	var ps1 := _button("PS1", func(): pass)
	ps1.toggle_mode = true
	ps1.button_pressed = Ps1.enabled
	ps1.tooltip_text = "Grafica stile PlayStation 1 (F4)"
	ps1.toggled.connect(func(on): ps1_toggled.emit(on))
	_ps1_btn = ps1
	row.add_child(ps1)
	row.add_child(_button("Salva", func(): save_requested.emit()))
	row.add_child(_button("Carica", func(): load_requested.emit()))
	row.add_child(_button("Nuova", func(): new_requested.emit()))


func _build_bottom() -> void:
	var help := Label.new()
	help.text = "WASD sposta · Q/E ruota · rotella zoom · tasto centrale orbita (Maiusc sposta) · Tab muri · F4 PS1 · F5 salva"
	help.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
	help.add_theme_font_size_override("font_size", 13)
	help.add_theme_color_override("font_outline_color", Color("#0c2358"))
	help.add_theme_constant_override("outline_size", 6)
	help.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_layout.add_child(help)
	var spacer := Control.new()
	spacer.size_flags_vertical = Control.SIZE_EXPAND_FILL
	spacer.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_layout.add_child(spacer)
	_hint = Label.new()
	_hint.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_hint.add_theme_font_size_override("font_size", 17)
	_hint.add_theme_color_override("font_outline_color", Color("#0c2358"))
	_hint.add_theme_constant_override("outline_size", 8)
	_hint.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_layout.add_child(_hint)
	var row := HBoxContainer.new()
	row.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_layout.add_child(row)
	_bottom = PanelContainer.new()
	row.add_child(_bottom)
	var stack := VBoxContainer.new()
	_bottom.add_child(stack)
	_live_box = _build_live()
	_buy_box = _build_buy()
	_build_box = _build_build()
	for b in [_live_box, _buy_box, _build_box]:
		stack.add_child(b)


func _build_live() -> Control:
	var row := HBoxContainer.new()
	row.add_theme_constant_override("separation", 14)

	_family = VBoxContainer.new()
	_family.custom_minimum_size.x = 120
	row.add_child(_family)
	row.add_child(VSeparator.new())

	var mid := VBoxContainer.new()
	mid.add_theme_constant_override("separation", 8)
	var head := HBoxContainer.new()
	head.add_theme_constant_override("separation", 12)
	_name = Label.new()
	_name.add_theme_font_size_override("font_size", 24)
	_name.custom_minimum_size.x = 120
	head.add_child(_name)
	_trait = Label.new()
	_trait.add_theme_font_size_override("font_size", 13)
	_trait.add_theme_color_override("font_color", UiTheme.GOLD)
	head.add_child(_trait)
	var ml := Label.new()
	ml.text = "Umore"
	ml.add_theme_color_override("font_color", UiTheme.DIM)
	head.add_child(ml)
	_mood_bar = _bar(220)
	_mood_bar.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	head.add_child(_mood_bar)
	mid.add_child(head)
	var grid := GridContainer.new()
	grid.columns = 4
	grid.add_theme_constant_override("h_separation", 16)
	grid.add_theme_constant_override("v_separation", 6)
	for n in Catalog.NEEDS:
		var cell := VBoxContainer.new()
		cell.add_theme_constant_override("separation", 2)
		var l := Label.new()
		l.text = n.label
		l.add_theme_font_size_override("font_size", 14)
		l.add_theme_color_override("font_color", UiTheme.DIM)
		cell.add_child(l)
		var b := _bar(130)
		cell.add_child(b)
		grid.add_child(cell)
		_need_bars[n.id] = b
	mid.add_child(grid)
	row.add_child(mid)
	row.add_child(VSeparator.new())

	var right := VBoxContainer.new()
	right.add_theme_constant_override("separation", 8)
	right.custom_minimum_size.x = 330
	var ql := Label.new()
	ql.text = "Azioni in coda (clic per annullare)"
	ql.add_theme_font_size_override("font_size", 14)
	ql.add_theme_color_override("font_color", UiTheme.DIM)
	right.add_child(ql)
	_queue = HBoxContainer.new()
	_queue.custom_minimum_size.y = 44
	right.add_child(_queue)
	_job = Label.new()
	_job.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	_job.custom_minimum_size = Vector2(330, 0)
	_job.add_theme_font_size_override("font_size", 14)
	right.add_child(_job)
	_free = CheckBox.new()
	_free.text = "Libero arbitrio"
	_free.button_pressed = Game.free_will
	_free.toggled.connect(func(on): Game.free_will = on)
	right.add_child(_free)
	row.add_child(right)
	return row


func _build_buy() -> Control:
	var row := HBoxContainer.new()
	row.add_theme_constant_override("separation", 14)
	var cats := GridContainer.new()
	cats.columns = 2
	var group := ButtonGroup.new()
	for c in Catalog.CATEGORIES:
		var b := _button(c, func(): _show_category(c))
		b.toggle_mode = true
		b.button_group = group
		b.custom_minimum_size.x = 120
		cats.add_child(b)
		_cat_btns[c] = b
	row.add_child(cats)
	row.add_child(VSeparator.new())

	var scroll := ScrollContainer.new()
	scroll.custom_minimum_size = Vector2(560, 200)
	scroll.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	_items = GridContainer.new()
	_items.columns = 4
	_items.add_theme_constant_override("h_separation", 8)
	_items.add_theme_constant_override("v_separation", 8)
	scroll.add_child(_items)
	row.add_child(scroll)
	row.add_child(VSeparator.new())

	var sel := VBoxContainer.new()
	sel.custom_minimum_size.x = 230
	sel.add_theme_constant_override("separation", 8)
	_sel_label = Label.new()
	_sel_label.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	_sel_label.custom_minimum_size = Vector2(230, 60)
	sel.add_child(_sel_label)
	_sell_btn = _button("Vendi", func(): sell_pressed.emit())
	_move_btn = _button("Sposta", func(): move_pressed.emit())
	sel.add_child(_sell_btn)
	sel.add_child(_move_btn)
	row.add_child(sel)
	_show_category(_category)
	return row


func _build_build() -> Control:
	var col := VBoxContainer.new()
	col.add_theme_constant_override("separation", 10)
	col.custom_minimum_size.x = 820
	var tools := HBoxContainer.new()
	var group := ButtonGroup.new()
	for t in [["wall", "Muro"], ["door", "Porta"], ["window", "Finestra"], ["floor", "Pavimento"],
			["paint", "Pittura muri"], ["demolish", "Abbatti muri"]]:
		var b := _button(t[1], func(): _choose_tool(t[0]))
		b.toggle_mode = true
		b.button_group = group
		b.custom_minimum_size.x = 120
		tools.add_child(b)
		_tool_btns[t[0]] = b
	col.add_child(tools)
	_swatches = HFlowContainer.new()
	_swatches.add_theme_constant_override("h_separation", 8)
	col.add_child(_swatches)
	_choose_tool("wall")
	return col


func _build_overlays() -> void:
	_notes = VBoxContainer.new()
	_notes.set_anchors_preset(Control.PRESET_CENTER_TOP)
	_notes.offset_top = 90
	_notes.offset_left = -330
	_notes.offset_right = 330
	_notes.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_notes.add_theme_constant_override("separation", 6)
	_root.add_child(_notes)

	_over = ColorRect.new()
	(_over as ColorRect).color = Color(0.0, 0.0, 0.0, 0.82)
	_over.set_anchors_preset(Control.PRESET_FULL_RECT)
	_over.visible = false
	_root.add_child(_over)
	var oc := VBoxContainer.new()
	oc.set_anchors_preset(Control.PRESET_CENTER)
	oc.grow_horizontal = Control.GROW_DIRECTION_BOTH
	oc.grow_vertical = Control.GROW_DIRECTION_BOTH
	oc.add_theme_constant_override("separation", 18)
	_over.add_child(oc)
	_over_title = Label.new()
	_over_title.add_theme_font_size_override("font_size", 46)
	_over_title.add_theme_color_override("font_color", Color("#e0e0e0"))
	_over_title.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	oc.add_child(_over_title)
	_over_sub = Label.new()
	_over_sub.add_theme_color_override("font_color", Color("#9a9aa6"))
	_over_sub.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	oc.add_child(_over_sub)
	var again := _button("Nuova partita", func(): new_requested.emit())
	again.size_flags_horizontal = Control.SIZE_SHRINK_CENTER
	oc.add_child(again)

	_pie = Control.new()
	_pie.set_anchors_preset(Control.PRESET_FULL_RECT)
	_pie.mouse_filter = Control.MOUSE_FILTER_STOP
	_pie.visible = false
	_pie.gui_input.connect(func(ev):
		if ev is InputEventMouseButton and ev.pressed:
			close_pie())
	_root.add_child(_pie)


# --- API per le modalità -----------------------------------------------------

func show_pie(pos: Vector2, title: String, labels: Array, cb: Callable) -> void:
	close_pie()
	_pie_cb = cb
	var vp := _root.get_viewport_rect().size
	var center := Vector2(clampf(pos.x, 170, vp.x - 170), clampf(pos.y, 130, vp.y - 130))
	var t := PanelContainer.new()
	t.add_theme_stylebox_override("panel", UiTheme.box(Color.WHITE, UiTheme.EDGE, 16, 2, 5))
	var tl := Label.new()
	tl.text = title
	tl.add_theme_color_override("font_color", UiTheme.PANEL)
	t.add_child(tl)
	_pie.add_child(t)
	t.reset_size()
	t.position = center - t.size * 0.5
	var n := labels.size()
	if n == 0:
		labels = ["Nessuna azione"]
		n = 1
	var radius := 70.0 if n <= 2 else 95.0 + n * 4.0
	for i in n:
		var ang := -PI * 0.5 + TAU * i / n
		var b := _button(labels[i], func():
			close_pie()
			if _pie_cb.is_valid():
				_pie_cb.call(i))
		if title != "" and labels[0] == "Nessuna azione":
			b.disabled = true
		b.add_theme_stylebox_override("normal", UiTheme.box(UiTheme.BUTTON, Color.WHITE, 22, 2, 9))
		_pie.add_child(b)
		b.reset_size()
		b.position = center + Vector2(cos(ang), sin(ang)) * radius - b.size * 0.5
	_pie.visible = true


func show_game_over(title: String, sub: String) -> void:
	_over_title.text = title
	_over_sub.text = sub
	_over.visible = true


func hide_game_over() -> void:
	_over.visible = false


func close_pie() -> void:
	for c in _pie.get_children():
		c.queue_free()
	_pie.visible = false


func set_hint(text: String) -> void:
	_hint.text = text


func set_icon(id: String, tex: Texture2D) -> void:
	_icons[id] = tex
	if _item_btns.has(id):
		_item_btns[id].icon = tex


func update_buy_selection(selected: Furniture, info: String, holding: String) -> void:
	if selected and is_instance_valid(selected):
		_sel_label.text = "%s\nValore di rivendita: %s" % [selected.def.name, Game.format_money(int(selected.price() * BuyMode.SELL_RATE))]
	elif info != "":
		_sel_label.text = info
	else:
		_sel_label.text = "Scegli un oggetto dal catalogo, oppure clicca un mobile in casa per venderlo o spostarlo."
	_sell_btn.disabled = selected == null
	_move_btn.disabled = selected == null
	for id in _item_btns:
		_item_btns[id].button_pressed = id == holding


func set_ps1_button(on: bool) -> void:
	_ps1_btn.set_pressed_no_signal(on)


func set_walls_button(mode: String) -> void:
	_walls_btn.text = "Muri: " + {"cut": "tagliati", "up": "alti", "down": "bassi"}.get(mode, mode)


# --- aggiornamento -----------------------------------------------------------

func refresh() -> void:
	_clock.text = Game.clock_text()
	_day.text = "Giorno %d · %s" % [Game.day() + 1, Game.DAY_NAMES[Game.day() % 7]]
	_money.text = Game.format_money(Game.money)
	_money.add_theme_color_override("font_color", UiTheme.GOLD if Game.money >= 0 else Color("#ff8a7a"))
	for i in _speed_btns.size():
		_speed_btns[i].set_pressed_no_signal(i == Game.speed)
	for m in _mode_btns:
		_mode_btns[m].set_pressed_no_signal(m == Game.mode)
	_free.set_pressed_no_signal(Game.free_will)
	if Game.mode == "live":
		_refresh_live()
	elif Game.mode == "buy":
		for id in _item_btns:
			_item_btns[id].disabled = Game.money < int(Catalog.DEFS[id].price)


func _refresh_live() -> void:
	var fsig := ""
	for s in Game.sims:
		fsig += s.sim_name + str(s == Game.selected_sim) + str(s.at_work)
	if fsig != _family_sig:
		_family_sig = fsig
		for c in _family.get_children():
			c.queue_free()
		var l := Label.new()
		l.text = "Famiglia"
		l.add_theme_color_override("font_color", UiTheme.DIM)
		l.add_theme_font_size_override("font_size", 14)
		_family.add_child(l)
		for s in Game.sims:
			var b := _button(s.sim_name + (" (lavoro)" if s.at_work else ""), func(): Game.select_sim(s))
			b.toggle_mode = true
			b.button_pressed = s == Game.selected_sim
			_family.add_child(b)

	var sim: Sim = Game.selected_sim
	if sim == null:
		return
	_name.text = sim.sim_name
	_trait.text = SimLook.TRAITS.get(sim.look.get("trait", "normale"), "")
	_set_bar(_mood_bar, (sim.mood() + 100.0) * 0.5)
	for id in _need_bars:
		_set_bar(_need_bars[id], sim.needs[id])

	var acts := sim.all_actions()
	var qsig := str(sim.get_instance_id())
	for a in acts:
		qsig += "|" + a.label + a.state
	if qsig != _queue_sig:
		_queue_sig = qsig
		for c in _queue.get_children():
			c.queue_free()
		if acts.is_empty():
			var e := Label.new()
			e.text = "Nessuna azione. Clicca un oggetto in casa."
			e.add_theme_color_override("font_color", UiTheme.DIM)
			_queue.add_child(e)
		for i in acts.size():
			var a := acts[i]
			var b := _button(a.label, func(): queue_cancel.emit(i))
			b.tooltip_text = "Annulla"
			b.add_theme_font_size_override("font_size", 13)
			if i == 0 and a == sim.current:
				b.add_theme_stylebox_override("normal", UiTheme.box(UiTheme.BUTTON, UiTheme.OK, 10, 2, 7))
			_queue.add_child(b)

	if sim.at_work:
		_job.text = "%s è al lavoro come %s. Torna alle 17:00." % [sim.sim_name, sim.job_title()]
	elif sim.job.is_empty():
		_job.text = "Disoccupato. Usa il computer (si compra in modalità Compra) per cercare lavoro."
	else:
		_job.text = "%s · %s al giorno · 9-17, lun-ven\nGiornate buone %d/4 per la promozione · Note negative %d/3" % [
			sim.job_title(), Game.format_money(sim.job_pay()), sim.job.good, sim.job.bad]


func _set_bar(b: ProgressBar, v: float) -> void:
	b.value = v
	var fill: StyleBoxFlat = b.get_theme_stylebox("fill")
	var c := Color.from_hsv(clampf(v / 100.0, 0.0, 1.0) * 0.33, 0.78, 0.85)
	if fill.bg_color != c:
		var nf := fill.duplicate() as StyleBoxFlat
		nf.bg_color = c
		b.add_theme_stylebox_override("fill", nf)


# --- interni -----------------------------------------------------------------

func _on_mode(m: String) -> void:
	_live_box.visible = m == "live"
	_buy_box.visible = m == "buy"
	_build_box.visible = m == "build"
	close_pie()
	set_hint("")


func _show_category(c: String) -> void:
	_category = c
	for k in _cat_btns:
		_cat_btns[k].set_pressed_no_signal(k == c)
	for ch in _items.get_children():
		ch.queue_free()
	_item_btns.clear()
	for id in Catalog.defs_in_category(c):
		var d: Dictionary = Catalog.DEFS[id]
		var b := _button("%s\n%s" % [d.name, Game.format_money(d.price)], func(): buy_chosen.emit(id))
		b.toggle_mode = true
		b.custom_minimum_size = Vector2(130, 92)
		b.icon_alignment = HORIZONTAL_ALIGNMENT_CENTER
		b.vertical_icon_alignment = VERTICAL_ALIGNMENT_TOP
		b.expand_icon = true
		b.add_theme_font_size_override("font_size", 13)
		b.add_theme_constant_override("icon_max_width", 52)
		if _icons.has(id):
			b.icon = _icons[id]
		_items.add_child(b)
		_item_btns[id] = b


func _choose_tool(t: String) -> void:
	_tool = t
	for k in _tool_btns:
		_tool_btns[k].set_pressed_no_signal(k == t)
	for c in _swatches.get_children():
		c.queue_free()
	match t:
		"floor":
			for i in Catalog.FLOORS.size():
				var f: Dictionary = Catalog.FLOORS[i]
				_swatches.add_child(_swatch(f.a, "%s %s" % [f.name, Game.format_money(f.price)], func(): tool_chosen.emit("floor", i)))
			_swatches.add_child(_button("Togli pavimento", func(): tool_chosen.emit("floor", -1)))
			tool_chosen.emit("floor", 0)
		"wall", "paint":
			for i in Catalog.WALL_COLORS.size():
				_swatches.add_child(_swatch(Catalog.WALL_COLORS[i], "", func(): tool_chosen.emit(t, i)))
			tool_chosen.emit(t, 0)
		_:
			tool_chosen.emit(t, 0)


func _swatch(c: Color, text: String, cb: Callable) -> Button:
	var b := _button(text, cb)
	b.custom_minimum_size = Vector2(46 if text == "" else 150, 40)
	var sb := UiTheme.box(c, Color.WHITE, 10, 2, 6)
	b.add_theme_stylebox_override("normal", sb)
	var hb := UiTheme.box(c.lightened(0.15), UiTheme.GOLD, 10, 3, 6)
	b.add_theme_stylebox_override("hover", hb)
	b.add_theme_stylebox_override("pressed", hb)
	if text != "":
		var dark := c.get_luminance() > 0.55
		b.add_theme_color_override("font_color", Color("#1b2a4a") if dark else Color.WHITE)
		b.add_theme_color_override("font_hover_color", Color("#1b2a4a") if dark else Color.WHITE)
	return b


func _on_notify(text: String) -> void:
	var p := PanelContainer.new()
	p.add_theme_stylebox_override("panel", UiTheme.box(Color(0.05, 0.14, 0.35, 0.92), UiTheme.EDGE, 10, 1, 8))
	p.mouse_filter = Control.MOUSE_FILTER_IGNORE
	var l := Label.new()
	l.text = text
	l.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	l.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	p.add_child(l)
	_notes.add_child(p)
	_notes.move_child(p, 0)
	while _notes.get_child_count() > 4:
		var last := _notes.get_child(_notes.get_child_count() - 1)
		_notes.remove_child(last)
		last.queue_free()
	var tw := p.create_tween()
	tw.tween_interval(5.5)
	tw.tween_property(p, "modulate:a", 0.0, 0.6)
	tw.tween_callback(p.queue_free)


func _button(text: String, cb: Callable) -> Button:
	var b := Button.new()
	b.text = text
	b.focus_mode = Control.FOCUS_NONE
	Audio.hook(b)
	b.pressed.connect(cb)
	return b


func _bar(w: float) -> ProgressBar:
	var b := ProgressBar.new()
	b.custom_minimum_size = Vector2(w, 14)
	b.show_percentage = false
	b.max_value = 100.0
	return b
