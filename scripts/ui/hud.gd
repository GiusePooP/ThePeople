class_name Hud
extends CanvasLayer
## Interfaccia di gioco costruita da codice: barra superiore, pannello inferiore
## che cambia con la modalità, menu a torta, notifiche e suggerimenti.

signal mode_requested(mode: String)
signal speed_requested(speed: int)
signal walls_cycle
signal floor_step(d: int)
signal ps1_toggled(on: bool)
signal save_requested
signal load_requested
signal load_pick_requested
signal new_requested
signal menu_requested
signal title_requested
signal buy_chosen(id: String)
signal sell_pressed
signal move_pressed
signal tool_chosen(tool: String, param: int)
signal queue_cancel(index: int)

var _root: Control
var _layout: VBoxContainer
var _clock: Label
var _day: Label
var _event_l: Label
var _event_alt := ""
var _event_alt_until := 0
var event_title := ""          # evento paranormale in corso (vuoto se nessuno)
var _money: Label
var _mode_btns: Dictionary = {}
var _speed_btns: Array[Button] = []
var _walls_btn: Button
var _floor_lbl: Label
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
var _sanity_box: HBoxContainer
var _sanity_bar: ProgressBar
var _tab := "bisogni"
var _tab_btns: Dictionary = {}
var _pages: Dictionary = {}
var _skill_bars: Dictionary = {}
var _skill_vals: Dictionary = {}
var _stats_label: Label
var _wish_box: VBoxContainer
var _mem_box: VBoxContainer
var _life_sig := ""
var _death: PanelContainer
var _death_title: Label
var _death_sub: Label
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
	Game.ghost_note.connect(_on_ghost_note)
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
	clock_box.add_theme_constant_override("separation", -5)
	clock_box.alignment = BoxContainer.ALIGNMENT_CENTER
	_clock = Label.new()
	_clock.add_theme_font_size_override("font_size", 19)
	_clock.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_day = Label.new()
	_day.add_theme_color_override("font_color", UiTheme.DIM)
	_day.add_theme_font_size_override("font_size", 11)
	_day.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_event_l = Label.new()
	_event_l.add_theme_font_size_override("font_size", 11)
	_event_l.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_event_l.material = _glitch_mat(0.0)
	clock_box.add_child(_clock)
	clock_box.add_child(_day)
	clock_box.add_child(_event_l)
	row.add_child(clock_box)

	var sgroup := ButtonGroup.new()
	for i in 4:
		var b := _button(Game.SPEED_LABELS[i], func(): speed_requested.emit(i))
		b.toggle_mode = true
		b.button_group = sgroup
		b.tooltip_text = Game.SPEED_TIPS[i]
		row.add_child(b)
		_speed_btns.append(b)

	_money = Label.new()
	_money.add_theme_font_size_override("font_size", 22)
	_money.add_theme_color_override("font_color", UiTheme.GOLD)
	_money.custom_minimum_size.x = 130
	_money.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
	row.add_child(_money)
	row.add_child(VSeparator.new())

	_light_btn = _button("Luce: reale", func():
		Game.day_light = not Game.day_light
		_light_btn.text = Lang.t("Luce: giorno" if Game.day_light else "Luce: reale"))
	_light_btn.tooltip_text = Lang.t("In Compra e Costruisci: vedi la casa come a mezzogiorno anche di notte")
	_light_btn.custom_minimum_size.x = 130
	_light_btn.visible = false
	row.add_child(_light_btn)
	_walls_btn = _button("Muri: tagliati", func(): walls_cycle.emit())
	_walls_btn.tooltip_text = "Tab: tagliati / alti / bassi"
	_walls_btn.custom_minimum_size.x = 150
	row.add_child(_walls_btn)
	# piani: giù / nome del piano / su (anche PagSu e PagGiù)
	var down := _icon_button("piano_giu", "Piano di sotto (PagGiù)", func(): floor_step.emit(-1), 38)
	row.add_child(down)
	_floor_lbl = Label.new()
	_floor_lbl.text = Lang.t("Piano terra")
	_floor_lbl.custom_minimum_size.x = 96
	_floor_lbl.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_floor_lbl.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	_floor_lbl.add_theme_font_size_override("font_size", 13)
	row.add_child(_floor_lbl)
	var up := _icon_button("piano_su", "Piano di sopra (PagSu)", func(): floor_step.emit(1), 38)
	row.add_child(up)
	var menu := _button("Menù", func(): menu_requested.emit())
	menu.tooltip_text = "Esc"
	menu.custom_minimum_size.x = 100
	row.add_child(menu)


func _build_bottom() -> void:
	var help := Label.new()
	help.text = "WASD sposta · Q/E ruota · rotella zoom · tasto centrale orbita (Maiusc sposta) · Tab muri · F4 PS1 · F5 salva · ò console"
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
	_mood_bar = _bar(180)
	_mood_bar.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	head.add_child(_mood_bar)
	# sanità mentale: sempre visibile (durante gli eventi è la "vita" del Sim)
	_sanity_box = HBoxContainer.new()
	_sanity_box.add_theme_constant_override("separation", 8)
	var sl := Label.new()
	sl.text = "Sanità mentale"
	sl.add_theme_color_override("font_color", Color("#d48cff"))
	_sanity_box.add_child(sl)
	_sanity_bar = _bar(160)
	_sanity_bar.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	_sanity_bar.tooltip_text = "Durante gli eventi è la vita del Sim: se arriva a zero, muore.\nScende con gli spaventi e stando vicino alle presenze; sale stando insieme agli altri."
	_sanity_box.add_child(_sanity_bar)
	_sanity_box.visible = false
	head.add_child(_sanity_box)
	mid.add_child(head)
	var tabs := HBoxContainer.new()
	tabs.add_theme_constant_override("separation", 6)
	var tg := ButtonGroup.new()
	for t in [["bisogni", "Bisogni"], ["abilita", "Abilità"], ["desideri", "Desideri e paure"], ["ricordi", "Ricordi"], ["relazioni", "Relazioni"], ["lavoro", "Lavoro"]]:
		var tb := _button(t[1], func(): _show_tab(t[0]))
		tb.toggle_mode = true
		tb.button_group = tg
		tb.add_theme_font_size_override("font_size", 12)
		tb.button_pressed = t[0] == _tab
		tabs.add_child(tb)
		_tab_btns[t[0]] = tb
	mid.add_child(tabs)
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
	_pages["bisogni"] = grid
	_pages["abilita"] = _build_skills_page()
	mid.add_child(_pages["abilita"])
	_pages["desideri"] = _build_scroll_page(true)
	mid.add_child(_pages["desideri"])
	_pages["ricordi"] = _build_scroll_page(false)
	mid.add_child(_pages["ricordi"])
	_pages["relazioni"] = _build_list_page("rel")
	mid.add_child(_pages["relazioni"])
	_pages["lavoro"] = _build_list_page("job")
	mid.add_child(_pages["lavoro"])
	_show_tab(_tab)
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


func _build_skills_page() -> Control:
	var box := HBoxContainer.new()
	box.add_theme_constant_override("separation", 18)
	var grid := GridContainer.new()
	grid.columns = 3
	grid.add_theme_constant_override("h_separation", 10)
	grid.add_theme_constant_override("v_separation", 2)
	for sk in SimLife.SKILLS:
		var l := Label.new()
		l.text = sk.label
		l.add_theme_font_size_override("font_size", 13)
		l.add_theme_color_override("font_color", UiTheme.DIM)
		grid.add_child(l)
		var b := _bar(150)
		b.max_value = 10.0
		b.size_flags_vertical = Control.SIZE_SHRINK_CENTER
		grid.add_child(b)
		_skill_bars[sk.id] = b
		var n := Label.new()
		n.add_theme_font_size_override("font_size", 13)
		n.add_theme_color_override("font_color", UiTheme.GOLD)
		grid.add_child(n)
		_skill_vals[sk.id] = n
	box.add_child(grid)
	_stats_label = Label.new()
	_stats_label.add_theme_font_size_override("font_size", 13)
	_stats_label.custom_minimum_size.x = 210
	box.add_child(_stats_label)
	return box


func _build_scroll_page(wishes: bool) -> Control:
	var sc := ScrollContainer.new()
	sc.custom_minimum_size = Vector2(560, 92)
	sc.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	var v := VBoxContainer.new()
	v.add_theme_constant_override("separation", 2)
	v.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	sc.add_child(v)
	if wishes:
		_wish_box = v
	else:
		_mem_box = v
	return sc


var _rel_box: VBoxContainer
var _jobp_box: VBoxContainer


func _build_list_page(kind: String) -> Control:
	var sc := ScrollContainer.new()
	sc.custom_minimum_size = Vector2(560, 92)
	sc.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	var v := VBoxContainer.new()
	v.add_theme_constant_override("separation", 3)
	v.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	sc.add_child(v)
	if kind == "rel":
		_rel_box = v
	else:
		_jobp_box = v
	return sc


## Pagina Relazioni: famiglia e vicini conosciuti, con barra dell'amicizia.
## Chi è morto resta in lista ma grigio; chi non dà più notizie col declino è "Nessuna notizia".
func _refresh_relations(sim: Sim) -> void:
	var sig := str(sim.get_instance_id()) + str(Game.neighbors.map(func(e): return [e.friend, e.get("met", false), e.get("phone", false), e.get("topics", [])])) + str(Game.departed)
	if sig == _life_sig:
		return
	_life_sig = sig
	for c in _rel_box.get_children():
		c.queue_free()
	for m in Game.family:
		if m.name == sim.sim_name:
			continue
		var dead: bool = Game.departed.has(m.name)
		_rel_row(m.name, "Famiglia" if not dead else "† Giorno %d" % int(Game.departed_day.get(m.name, 0)), 75.0, dead, false, "")
	var any := false
	for e in Game.neighbors:
		if not e.get("met", false):
			continue
		any = true
		var f := float(e.friend)
		var lab := "Ostile" if f < 10.0 else ("Conoscente" if f < 30.0 else ("Amico" if f < 70.0 else "Migliore amico"))
		var dead: bool = e.get("dead", false)
		var silent := not dead and Game.society() < 0.3
		if dead:
			lab = "†"
		elif silent:
			lab = "Nessuna notizia"
		var it := Socialita.interests(e.name)
		var known: Array = e.get("topics", [])
		var likes: Array = it.like.filter(func(k): return known.has(k)).map(func(k): return Lang.t(Socialita.TOPICS[k]))
		_rel_row(e.name, lab, f, dead, e.get("phone", false), (Lang.t("Gli piace: ") + ", ".join(likes)) if not likes.is_empty() else "")
	if not any:
		_rel_box.add_child(_small("Non conosci ancora nessun vicino: quando passano, vai a salutarli.", UiTheme.DIM))


func _rel_row(n: String, label: String, f: float, dead: bool, phone: bool, extra: String) -> void:
	var row := HBoxContainer.new()
	row.add_theme_constant_override("separation", 8)
	var name_l := _small(n + ("  ☎" if phone else ""), Color("#8a8a8a") if dead else Color.WHITE)
	name_l.custom_minimum_size.x = 150
	name_l.autowrap_mode = TextServer.AUTOWRAP_OFF
	row.add_child(name_l)
	var b := _bar(140)
	b.value = f
	b.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	if dead:
		b.modulate = Color(0.5, 0.5, 0.5, 0.6)
	row.add_child(b)
	row.add_child(_small(label, Color("#8a8a8a") if dead else (Color("#ff8a7a") if f < 10.0 else UiTheme.GOLD)))
	if extra != "":
		row.add_child(_small(extra, UiTheme.DIM))
	_rel_box.add_child(row)


## Pagina Lavoro: carriera, promozione, orario e giorni.
func _refresh_job_page(sim: Sim) -> void:
	var sig := str(sim.get_instance_id()) + str(sim.job) + str(sim.skills)
	if sig == _life_sig:
		return
	_life_sig = sig
	for c in _jobp_box.get_children():
		c.queue_free()
	if sim.job.is_empty():
		_jobp_box.add_child(_small("Disoccupato. Cerca lavoro col computer o sul giornale.", UiTheme.DIM))
		return
	var car: Dictionary = Catalog.JOBS[sim.job.career]
	_jobp_box.add_child(_small("Carriera: %s" % car.career, UiTheme.GOLD))
	var levels: Array = car.levels
	for i in levels.size():
		var mark := "▶ " if i == int(sim.job.level) else ("✓ " if i < int(sim.job.level) else "   ")
		_jobp_box.add_child(_small("%s%s · %s al giorno" % [mark, levels[i], Game.format_money(int(car.pay[i]))], Color.WHITE if i == int(sim.job.level) else UiTheme.DIM))
	if int(sim.job.level) < levels.size() - 1:
		var sk: String = car.skill
		_jobp_box.add_child(_small("Promozione: 4 giornate buone (%d/4) e %s %d (ora %d)" % [int(sim.job.good), SimLife.skill_label(sk), sim.promotion_skill_needed(), int(sim.skills.get(sk, 0.0))], Color("#9be27a")))
	else:
		_jobp_box.add_child(_small("Sei al massimo della carriera.", Color("#9be27a")))
	_jobp_box.add_child(_small("Orario: 9-17 · Giorni: lunedì-venerdì · La macchina passa alle 8 circa", UiTheme.DIM))
	_jobp_box.add_child(_small("Note negative: %d/3 (alla terza si viene licenziati)" % int(sim.job.bad), Color("#ff8a7a") if int(sim.job.bad) > 0 else UiTheme.DIM))


func _show_tab(t: String) -> void:
	_tab = t
	for k in _pages:
		_pages[k].visible = k == t
	_life_sig = ""


func _small(text: String, color: Color) -> Label:
	var l := Label.new()
	l.text = Lang.t(text)
	l.add_theme_font_size_override("font_size", 13)
	l.add_theme_color_override("font_color", color)
	l.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	return l


func _refresh_life(sim: Sim) -> void:
	match _tab:
		"relazioni":
			_refresh_relations(sim)
		"lavoro":
			_refresh_job_page(sim)
		"abilita":
			for id in _skill_bars:
				var v: float = sim.skills.get(id, 0.0)
				_skill_bars[id].value = v
				_skill_vals[id].text = "%d" % int(v)
			var st := ""
			for k in SimLife.STAT_LABELS:
				st += "%s: %d\n" % [SimLife.STAT_LABELS[k], int(sim.stats.get(k, 0))]
			if not sim.job.is_empty():
				var sk: String = Catalog.JOBS[sim.job.career].skill
				st += "Promozione: serve %s %d" % [SimLife.skill_label(sk), sim.promotion_skill_needed()]
			_stats_label.text = Lang.t(st)
		"desideri":
			var sig: String = str(sim.get_instance_id()) + str(sim.wishes) + str(sim.fears)
			if sig == _life_sig:
				return
			_life_sig = sig
			for c in _wish_box.get_children():
				c.queue_free()
			_wish_box.add_child(_small("Desideri (realizzarli rende felici e calmi)", UiTheme.DIM))
			for w in sim.wishes:
				_wish_box.add_child(_small("  + " + w.t, Color("#9be27a")))
			_wish_box.add_child(_small("Paure (se si avverano: umore a terra)", UiTheme.DIM))
			for f in sim.fears:
				_wish_box.add_child(_small("  - " + f.t, Color("#ff8a7a")))
		"ricordi":
			var sig: String = str(sim.get_instance_id()) + str(sim.memories.size()) + (sim.memories[0].t if not sim.memories.is_empty() else "")
			if sig == _life_sig:
				return
			_life_sig = sig
			for c in _mem_box.get_children():
				c.queue_free()
			if sim.memories.is_empty():
				_mem_box.add_child(_small("Ancora nessun ricordo importante.", UiTheme.DIM))
			for m in sim.memories:
				_mem_box.add_child(_small("Giorno %d · %s" % [int(m.d), m.t], Color("#cfe8c0") if m.g else Color("#f0b0a8")))


## Riquadro grande quando muore un Sim: chi, e perché.
func show_death(sim_name: String, cause: String) -> void:
	_death_title.text = Lang.t("%s è morto" % sim_name)
	_death_sub.text = Lang.t(cause[0].to_upper() + cause.substr(1))
	_death.visible = true
	_death.modulate.a = 1.0
	var tw := _death.create_tween()
	tw.tween_interval(6.0)
	tw.tween_property(_death, "modulate:a", 0.0, 1.0)
	tw.tween_callback(func(): _death.visible = false)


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
	for t in [["wall", "Muro", "muro"], ["door", "Porta", "porta"], ["window", "Finestra", "finestra"], ["floor", "Pavimento", "pavimento"],
			["paint", "Pittura muri", "pittura"], ["stairs", "Scale", "scale"], ["roof", "Tetto", "tetto_due"], ["plant", "Giardino", "giardino"]]:
		var b := _icon_button(t[2], t[1], func(): _choose_tool(t[0]))
		b.toggle_mode = true
		b.button_group = group
		tools.add_child(b)
		_tool_btns[t[0]] = b
	var tip := Label.new()
	tip.text = Lang.t("Ctrl + strumento: demolisci")
	tip.add_theme_font_size_override("font_size", 13)
	tip.add_theme_color_override("font_color", Color(0.8, 0.85, 1.0, 0.75))
	tip.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	tools.add_child(tip)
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
	var load_b := _button("Carica partita", func(): load_pick_requested.emit())
	load_b.size_flags_horizontal = Control.SIZE_SHRINK_CENTER
	oc.add_child(load_b)
	var to_title := _button("Menù principale", func(): title_requested.emit())
	to_title.size_flags_horizontal = Control.SIZE_SHRINK_CENTER
	oc.add_child(to_title)

	_death = PanelContainer.new()
	_death.add_theme_stylebox_override("panel", UiTheme.box(Color(0.12, 0.0, 0.02, 0.92), Color("#b3261e"), 10, 2, 18))
	_death.set_anchors_preset(Control.PRESET_CENTER)
	_death.grow_horizontal = Control.GROW_DIRECTION_BOTH
	_death.grow_vertical = Control.GROW_DIRECTION_BOTH
	_death.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_death.custom_minimum_size = Vector2(560, 0)
	_death.visible = false
	var dv := VBoxContainer.new()
	_death.add_child(dv)
	_death_title = Label.new()
	_death_title.add_theme_font_size_override("font_size", 34)
	_death_title.add_theme_color_override("font_color", Color("#ff6a5a"))
	_death_title.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	dv.add_child(_death_title)
	_death_sub = Label.new()
	_death_sub.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	_death_sub.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_death_sub.custom_minimum_size.x = 520
	dv.add_child(_death_sub)
	_root.add_child(_death)

	_pie = Control.new()
	_pie.set_anchors_preset(Control.PRESET_FULL_RECT)
	_pie.mouse_filter = Control.MOUSE_FILTER_STOP
	_pie.visible = false
	_pie.gui_input.connect(func(ev):
		if ev is InputEventMouseButton and ev.pressed:
			close_pie())
	_root.add_child(_pie)


## Pannello "Controlla le provviste": cosa c'è nel frigo e quando scade.
var _pantry: PanelContainer


func show_pantry() -> void:
	if _pantry:
		_pantry.queue_free()
	_pantry = PanelContainer.new()
	_pantry.add_theme_stylebox_override("panel", UiTheme.box(Color(0.05, 0.14, 0.35, 0.95), UiTheme.EDGE, 12, 2, 16))
	_pantry.set_anchors_preset(Control.PRESET_CENTER)
	_pantry.grow_horizontal = Control.GROW_DIRECTION_BOTH
	_pantry.grow_vertical = Control.GROW_DIRECTION_BOTH
	_pantry.custom_minimum_size = Vector2(460, 0)
	var v := VBoxContainer.new()
	v.add_theme_constant_override("separation", 10)
	_pantry.add_child(v)
	var t := Label.new()
	t.text = Lang.t("Provviste nel frigo")
	t.add_theme_font_size_override("font_size", 24)
	t.add_theme_color_override("font_color", UiTheme.GOLD)
	v.add_child(t)
	var tot := Label.new()
	tot.text = Lang.t("Porzioni buone: %d (circa %d pasti a testa per la famiglia)" % [Cucina.fresh_units(), int(Cucina.fresh_units() / maxf(1.0, Game.sims.filter(func(x): return not x.npc and not x.dead).size()) / 2.5)])
	v.add_child(tot)
	var r := RichTextLabel.new()
	r.bbcode_enabled = true
	r.fit_content = true
	r.custom_minimum_size = Vector2(430, 40)
	r.text = Cucina.summary()
	v.add_child(r)
	var close := _button("Chiudi", func():
		_pantry.queue_free()
		_pantry = null)
	close.size_flags_horizontal = Control.SIZE_SHRINK_END
	v.add_child(close)
	_root.add_child(_pantry)


# --- API per le modalità -----------------------------------------------------

## Menù a torta. Le voci si dispongono su un'ellisse abbastanza grande da non
## toccarsi mai né coprire il titolo; con tante voci (o voci lunghe che non ci
## stanno) diventa una colonna ordinata accanto al punto cliccato. Resta sempre
## dentro lo schermo e sopra al pannello in basso.
func show_pie(pos: Vector2, title: String, labels: Array, cb: Callable) -> void:
	close_pie()
	_pie_cb = cb
	var vp := _root.get_viewport_rect().size
	var bottom_limit := vp.y - 260.0      # pannello in basso
	var n := labels.size()
	var empty := n == 0
	if empty:
		labels = ["Nessuna azione"]
		n = 1
	var btns: Array = []
	for i in n:
		var b := _button(_wrap_label(Lang.t(str(labels[i]))), func():
			close_pie()
			if _pie_cb.is_valid():
				_pie_cb.call(i))
		b.disabled = empty
		var txt := str(labels[i])
		if txt.ends_with(")") and txt.contains("(serve"):
			b.modulate = Color(1, 1, 1, 0.55)   # voce non disponibile: grigia, col motivo
		b.add_theme_stylebox_override("normal", UiTheme.box(UiTheme.BUTTON, Color.WHITE, 22, 2, 9))
		_pie.add_child(b)
		b.reset_size()
		btns.append(b)
	var t := PanelContainer.new()
	t.add_theme_stylebox_override("panel", UiTheme.box(Color.WHITE, UiTheme.EDGE, 16, 2, 5))
	var tl := Label.new()
	tl.text = Lang.t(title)
	tl.add_theme_color_override("font_color", UiTheme.PANEL)
	t.add_child(tl)
	_pie.add_child(t)
	t.reset_size()
	var maxw := 0.0
	var maxh := 0.0
	for b in btns:
		maxw = maxf(maxw, b.size.x)
		maxh = maxf(maxh, b.size.y)
	if n > 6:
		_pie_sides(pos, t, btns, vp, bottom_limit)
		_pie.visible = true
		return
	# ellisse: abbastanza larga per le voci più lunghe, abbastanza alta per non sovrapporle
	var rx := maxf(maxw * 0.5 + t.size.x * 0.5 + 18.0, 90.0)
	var ry := maxf(maxh * (1.2 + n * 0.25), 70.0)
	if n <= 2:
		ry = maxh + 24.0
	var cx := clampf(pos.x, rx + maxw * 0.5 + 10.0, vp.x - rx - maxw * 0.5 - 10.0)
	var cy := clampf(pos.y, ry + maxh + 10.0, bottom_limit - ry - maxh)
	var center := Vector2(cx, cy)
	t.position = center - t.size * 0.5
	# le voci lunghe a destra e a sinistra, le corte in alto e in basso
	var order: Array = range(n)
	var angles: Array = []
	for i in n:
		angles.append(-PI * 0.5 + TAU * i / n)
	order.sort_custom(func(a, b): return btns[a].size.x > btns[b].size.x)
	var slots: Array = range(n)
	slots.sort_custom(func(a, b): return absf(cos(angles[a])) > absf(cos(angles[b])))
	for k in n:
		var b: Button = btns[order[k]]
		var ang: float = angles[slots[k]]
		b.position = center + Vector2(cos(ang) * rx, sin(ang) * ry) - b.size * 0.5
	# controllo finale: se due voci si toccano, colonna
	for i in n:
		for j in range(i + 1, n):
			if Rect2(btns[i].position, btns[i].size).grow(2).intersects(Rect2(btns[j].position, btns[j].size)):
				_pie_column(pos, t, btns, vp, bottom_limit)
				_pie.visible = true
				return
	_pie.visible = true


## Torta con tante voci: metà a sinistra e metà a destra del titolo, su due archi.
func _pie_sides(pos: Vector2, t: Control, btns: Array, vp: Vector2, bottom_limit: float) -> void:
	var n := btns.size()
	var left: Array = btns.slice(0, (n + 1) / 2)
	var right: Array = btns.slice((n + 1) / 2)
	var lw := 0.0
	var rw := 0.0
	var bh := 0.0
	for b in left:
		lw = maxf(lw, b.size.x)
		bh = maxf(bh, b.size.y)
	for b in right:
		rw = maxf(rw, b.size.x)
		bh = maxf(bh, b.size.y)
	var rows := left.size()
	var step := bh + 6.0
	var half_h := step * rows * 0.5
	var gap := t.size.x * 0.5 + 26.0
	var cx := clampf(pos.x, gap + lw + 30.0, vp.x - gap - rw - 30.0)
	var cy := clampf(pos.y, half_h + 70.0, bottom_limit - half_h)
	var center := Vector2(cx, cy)
	t.position = center - t.size * 0.5
	for side in [left, right]:
		var k := 0
		for b in side:
			var fy: float = (k + 0.5) / float(side.size()) - 0.5          # -0.5 .. 0.5
			var bulge: float = cos(fy * PI) * 28.0                         # arco: più fuori al centro
			var y: float = center.y + fy * step * rows - b.size.y * 0.5
			if side == left:
				b.position = Vector2(center.x - gap - bulge - b.size.x, y)
			else:
				b.position = Vector2(center.x + gap + bulge, y)
			k += 1


func _pie_column(pos: Vector2, t: Control, btns: Array, vp: Vector2, bottom_limit: float) -> void:
	var w := t.size.x
	var h := t.size.y + 6.0
	for b in btns:
		w = maxf(w, b.size.x)
		h += b.size.y + 4.0
	var x := pos.x + 24.0
	if x + w > vp.x - 10.0:
		x = pos.x - 24.0 - w
	var y := clampf(pos.y - h * 0.5, 70.0, maxf(70.0, bottom_limit - h))
	t.position = Vector2(x, y)
	y += t.size.y + 6.0
	for b in btns:
		b.custom_minimum_size.x = w
		b.size.x = w
		b.position = Vector2(x, y)
		y += b.size.y + 4.0


## Testi molto lunghi su due righe.
func _wrap_label(t: String) -> String:
	if t.length() <= 28 or t.contains("\n"):
		return t
	var mid := t.length() / 2
	var best := -1
	for i in t.length():
		if t[i] == " " and (best < 0 or absi(i - mid) < absi(best - mid)):
			best = i
	return t if best < 0 else t.substr(0, best) + "\n" + t.substr(best + 1)


func show_game_over(title: String, sub: String) -> void:
	_over_title.text = Lang.t(title)
	_over_sub.text = Lang.t(sub)
	_over.visible = true


func hide_game_over() -> void:
	_over.visible = false


func close_pie() -> void:
	for c in _pie.get_children():
		c.queue_free()
	_pie.visible = false


func set_hint(text: String) -> void:
	_hint.text = Lang.t(text)


func set_icon(id: String, tex: Texture2D) -> void:
	_icons[id] = tex
	if _item_btns.has(id):
		_item_btns[id].icon = tex


func update_buy_selection(selected: Furniture, info: String, holding: String) -> void:
	if selected and is_instance_valid(selected):
		_sel_label.text = Lang.t("%s\nValore di rivendita: %s" % [selected.def.name, Game.format_money(int(selected.price() * BuyMode.SELL_RATE))])
	elif info != "":
		_sel_label.text = Lang.t(info)
	else:
		_sel_label.text = Lang.t("Scegli un oggetto dal catalogo, oppure clicca un mobile in casa per venderlo o spostarlo.")
	_sell_btn.disabled = selected == null
	_move_btn.disabled = selected == null
	for id in _item_btns:
		_item_btns[id].button_pressed = id == holding


func set_ps1_button(_on: bool) -> void:
	pass


func set_floor_label(text: String, _level: int) -> void:
	if _floor_lbl:
		_floor_lbl.text = Lang.t(text)


func set_walls_button(mode: String) -> void:
	_walls_btn.text = Lang.t("Muri: " + {"cut": "tagliati", "up": "alti", "down": "bassi"}.get(mode, mode))


# --- aggiornamento -----------------------------------------------------------

func refresh() -> void:
	_clock.text = Lang.t(Game.clock_text())
	_day.text = Lang.t("Giorno %d · %s" % [Game.day() + 1, Game.DAY_NAMES[Game.day() % 7]])
	var now := Time.get_ticks_msec()
	if event_title != "":
		# niente nome dell'evento: solo un segnale vago
		var txt := "Qualcosa non va."
		var sim: Sim = Game.selected_sim
		if sim and is_instance_valid(sim) and sim.sanity < 40.0:
			if now > _event_alt_until and randf() < 0.004:
				_event_alt = ["Non sei solo.", "Non guardare fuori.", "Resta in casa."].pick_random()
				_event_alt_until = now + 900
			if now < _event_alt_until:
				txt = _event_alt
		_event_l.text = Lang.t(txt)
		var k := 0.5 + 0.5 * sin(now / 400.0)
		_event_l.add_theme_color_override("font_color", Color("#a32a24").lerp(Color("#ff4a3a"), k))
		(_event_l.material as ShaderMaterial).set_shader_parameter("strength", 0.9 if now % 3000 < 160 else 0.05)
	elif Game.auto_ultra and Game.speed > 0:
		_event_l.text = Lang.t("Ultra automatica sospesa (>>> per riattivarla)") if Game.ultra_off else Lang.t("Ultra automatica >>>>")
		_event_l.add_theme_color_override("font_color", UiTheme.DIM)
		(_event_l.material as ShaderMaterial).set_shader_parameter("strength", 0.0)
	else:
		_event_l.text = ""
	_money.text = Game.format_money(Game.money)
	_money.add_theme_color_override("font_color", UiTheme.GOLD if Game.money >= 0 else Color("#ff8a7a"))
	for i in _speed_btns.size():
		_speed_btns[i].set_pressed_no_signal(i == Game.speed)
	for m in _mode_btns:
		_mode_btns[m].set_pressed_no_signal(m == Game.mode)
		# durante un evento paranormale niente Compra e Costruisci
		_mode_btns[m].disabled = m != "live" and event_title != ""
	_free.set_pressed_no_signal(Game.free_will)
	if Game.mode == "live":
		_refresh_live()
	elif Game.mode == "buy":
		for id in _item_btns:
			_item_btns[id].disabled = Catalog.DEFS[id].get("unbuyable", false) or Game.money < int(Catalog.DEFS[id].price)


func _refresh_live() -> void:
	var fsig := ""
	for s in Game.sims:
		fsig += s.sim_name + str(s == Game.selected_sim) + str(s.at_work) + str(s.away_until >= 0.0)
	fsig += str(Game.departed)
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
			var away := " (spesa)" if s.away_until >= 0.0 else (" (lavoro)" if s.at_work else "")
			var why: String = Game.director.away_label(s) if s.at_work and Game.director else ""
			if why != "":
				away = " (%s)" % Lang.t(why)
			var b := _button(s.sim_name + away, func(): Game.select_sim(s))
			b.toggle_mode = true
			b.button_pressed = s == Game.selected_sim
			_family.add_child(b)
		# chi non c'è più resta nella lista, ma il nome si sfalda
		_dead_labels.clear()
		for n in Game.departed:
			if not Game.family.any(func(m): return m.name == n):
				continue
			var dl := Label.new()
			dl.text = n
			dl.set_meta("name", n)
			dl.add_theme_color_override("font_color", Color("#8a3030"))
			dl.material = _glitch_mat(0.85)
			_family.add_child(dl)
			_dead_labels.append(dl)
	for dl in _dead_labels:
		if is_instance_valid(dl):
			dl.text = _corrupt(str(dl.get_meta("name")))

	var sim: Sim = Game.selected_sim
	if sim == null:
		return
	_name.text = sim.sim_name
	_trait.text = Lang.t(SimLook.TRAITS.get(sim.look.get("trait", "normale"), ""))
	_set_bar(_mood_bar, (sim.mood() + 100.0) * 0.5)
	# durante gli eventi, o quando la mente del Sim è già scossa (specchio, medicine...)
	_sanity_box.visible = Game.get("dreaming") != true   # sempre visibile, tranne nei sogni
	if _sanity_box.visible:
		_set_bar(_sanity_bar, sim.sanity)
	if _tab == "bisogni":
		for id in _need_bars:
			_set_bar(_need_bars[id], _bar_value(sim, id))
	else:
		_refresh_life(sim)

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

	var why: String = Game.director.away_label(sim) if sim.at_work and Game.director else ""
	if why == "rapito":
		_job.text = Lang.t("%s è stato rapito. Nessuno sa dove sia." % sim.sim_name)
	elif why == "via":
		_job.text = Lang.t("%s se n'è andato senza dire niente. Nessuno sa dove sia." % sim.sim_name)
	elif sim.at_work:
		_job.text = Lang.t("%s è al lavoro come %s. Torna alle 17:00." % [sim.sim_name, sim.job_title()])
	elif sim.job.is_empty():
		_job.text = Lang.t("Disoccupato. Usa il computer (si compra in modalità Compra) per cercare lavoro.")
	else:
		_job.text = Lang.t("%s · %s al giorno · 9-17, lun-ven\nGiornate buone %d/4 per la promozione · Note negative %d/3" % [
			sim.job_title(), Game.format_money(sim.job_pay()), sim.job.good, sim.job.bad])


## Con la mente a pezzi le barre dei bisogni mentono: per qualche secondo
## mostrano un valore falso, e si vede che qualcosa non va (glitch).
var _lies: Dictionary = {}            # id -> {"v": valore falso, "until": ms}
var _dead_labels: Array = []
var _glitch_mats: Dictionary = {}


func _bar_value(sim: Sim, id: String) -> float:
	var b: ProgressBar = _need_bars[id]
	var now := Time.get_ticks_msec()
	if _lies.has(id) and now < int(_lies[id].until) and sim.sanity < 30.0:
		_glitch(b, 1.0)
		return float(_lies[id].v)
	_lies.erase(id)
	if sim.sanity < 30.0 and not sim.dead and randf() < 0.004 + (30.0 - sim.sanity) * 0.0004:
		_lies[id] = {"v": randf_range(0.0, 100.0) if randf() < 0.6 else 100.0, "until": now + randi_range(1200, 4000)}
	_glitch(b, 0.0 if sim.sanity >= 30.0 else (0.08 if randf() < 0.97 else 0.6))
	return sim.needs[id]


func _glitch_mat(strength: float) -> ShaderMaterial:
	var m := ShaderMaterial.new()
	m.shader = preload("res://shaders/ui_glitch.gdshader")
	m.set_shader_parameter("strength", strength)
	m.set_shader_parameter("seed", randf() * 100.0)
	return m


func _glitch(b: Control, strength: float) -> void:
	if strength <= 0.0:
		if b.material:
			b.material = null
		return
	if not _glitch_mats.has(b):
		_glitch_mats[b] = _glitch_mat(strength)
	b.material = _glitch_mats[b]
	(b.material as ShaderMaterial).set_shader_parameter("strength", strength)


const _GLYPHS := "#%&@§¥ÆØ?!░▒▓"


## Il nome di chi è morto: lettere che saltano, segni che si accavallano.
func _corrupt(n: String) -> String:
	var out := ""
	for i in n.length():
		var ch := n[i]
		var r := randf()
		if r < 0.18:
			ch = _GLYPHS[randi() % _GLYPHS.length()]
		elif r < 0.3:
			ch = ch.to_upper() if ch == ch.to_lower() else ch.to_lower()
		out += ch
		if randf() < 0.25:
			out += char(0x0300 + randi() % 0x30)    # segni diacritici accavallati
	return out


func _on_ghost_note(text: String) -> void:
	var p := PanelContainer.new()
	p.add_theme_stylebox_override("panel", UiTheme.box(Color(0.08, 0.0, 0.0, 0.95), Color("#5a0f0f"), 10, 1, 8))
	p.mouse_filter = Control.MOUSE_FILTER_IGNORE
	var l := Label.new()
	l.text = Lang.t(text)
	l.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	l.add_theme_color_override("font_color", Color("#d8c8c8"))
	p.add_child(l)
	_notes.add_child(p)
	_notes.move_child(p, 0)
	var tw := p.create_tween()
	tw.tween_interval(randf_range(0.35, 0.7))
	tw.tween_callback(p.queue_free)     # sparisce di colpo, senza dissolvenza


func _set_bar(b: ProgressBar, v: float) -> void:
	b.value = v
	var fill: StyleBoxFlat = b.get_theme_stylebox("fill")
	var c := Color.from_hsv(clampf(v / 100.0, 0.0, 1.0) * 0.33, 0.78, 0.85)
	if fill.bg_color != c:
		var nf := fill.duplicate() as StyleBoxFlat
		nf.bg_color = c
		b.add_theme_stylebox_override("fill", nf)


# --- interni -----------------------------------------------------------------

var _light_btn: Button


func _on_mode(m: String) -> void:
	if _light_btn:
		_light_btn.visible = m in ["buy", "build"]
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
		var label := "%s\n%s" % [d.name, Game.format_money(d.price)]
		var b := _button(label, func(): buy_chosen.emit(id))
		# già nello stato giusto: niente lampo di oggetti "comprabili" al cambio categoria
		b.disabled = d.get("unbuyable", false) or Game.money < int(d.price)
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
			tool_chosen.emit("floor", 0)
		"plant":
			for i in Giardino.IDS.size():
				var d: Dictionary = Catalog.DEFS[Giardino.IDS[i]]
				var b := _button("%s %s" % [d.name, Game.format_money(d.price)], func(): tool_chosen.emit("plant", i))
				b.custom_minimum_size = Vector2(150, 38)
				b.add_theme_font_size_override("font_size", 13)
				_swatches.add_child(b)
			tool_chosen.emit("plant", -1)
		"wall", "paint":
			for i in Catalog.WALL_COLORS.size():
				_swatches.add_child(_swatch(Catalog.WALL_COLORS[i], "", func(): tool_chosen.emit(t, i)))
			tool_chosen.emit(t, 0)
		"stairs":
			tool_chosen.emit("stairs", 0)
		"roof":
			_roof_swatches()
			tool_chosen.emit("roof", 0)
		"door", "window":
			var names: Array = ["Porta in legno", "Porta a vetri", "Porta a due ante", "Porta rustica"] if t == "door" else ["Finestra piccola", "Finestra grande", "Finestra alta", "Finestra con persiane"]
			var vg := ButtonGroup.new()
			for i in names.size():
				var vb := _icon_button("%s_%d" % ["porta" if t == "door" else "finestra", i], names[i], func(): tool_chosen.emit(t, i), 58)
				vb.toggle_mode = true
				vb.button_group = vg
				vb.set_pressed_no_signal(i == 0)
				_swatches.add_child(vb)
			tool_chosen.emit(t, 0)
		_:
			tool_chosen.emit(t, 0)


## Tetto: tipo (due falde, padiglione, piano), pendenza, lato del colmo, colore delle tegole.
func _roof_swatches() -> void:
	var pz = Game.piani
	if pz == null:
		return
	var tg := ButtonGroup.new()
	var types := [["due", "tetto_due", "Tetto a due falde"], ["padiglione", "tetto_padiglione", "Tetto a padiglione"], ["piano", "tetto_piano", "Tetto piano"]]
	for t in types:
		var b := _icon_button(t[1], t[2], func():
			pz.set_roof("tipo", t[0])
			_choose_tool("roof"), 52)
		b.toggle_mode = true
		b.button_group = tg
		b.set_pressed_no_signal(pz.roof.tipo == t[0])
		_swatches.add_child(b)
	var minus := _button("−", func():
		pz.set_roof("pendenza", clampf(float(pz.roof.pendenza) - 5.0, 15.0, 50.0))
		_choose_tool("roof"))
	minus.custom_minimum_size = Vector2(40, 40)
	minus.tooltip_text = Lang.t("Meno pendenza")
	_swatches.add_child(minus)
	var pl := Label.new()
	pl.text = Lang.t("Pendenza") + " %d°" % int(pz.roof.pendenza)
	pl.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	_swatches.add_child(pl)
	var plus := _button("+", func():
		pz.set_roof("pendenza", clampf(float(pz.roof.pendenza) + 5.0, 15.0, 50.0))
		_choose_tool("roof"))
	plus.custom_minimum_size = Vector2(40, 40)
	plus.tooltip_text = Lang.t("Più pendenza")
	_swatches.add_child(plus)
	var ridge := _button("Colmo: " + ("est-ovest" if int(pz.roof.colmo) == 0 else "nord-sud"), func():
		pz.set_roof("colmo", 1 - int(pz.roof.colmo))
		_choose_tool("roof"))
	ridge.custom_minimum_size = Vector2(170, 40)
	ridge.tooltip_text = Lang.t("Da che lato corre il colmo del tetto a due falde")
	_swatches.add_child(ridge)
	for i in Piani.TILE_COLORS.size():
		var idx: int = i
		_swatches.add_child(_swatch(Piani.TILE_COLORS[i], "", func():
			pz.set_roof("colore", idx)))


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


## Pulsante con un'icona a pixel; il nome compare passandoci sopra col mouse.
func _icon_button(icon: String, tooltip: String, cb: Callable, size: int = 52) -> Button:
	var b := Button.new()
	b.icon = load("res://assets/icone/%s.png" % icon)
	b.expand_icon = true
	b.icon_alignment = HORIZONTAL_ALIGNMENT_CENTER
	b.custom_minimum_size = Vector2(size, size)
	b.tooltip_text = Lang.t(tooltip)
	b.focus_mode = Control.FOCUS_NONE
	b.add_theme_constant_override("icon_max_width", size - 12)
	Audio.hook(b)
	b.pressed.connect(cb)
	return b


func _button(text: String, cb: Callable) -> Button:
	var b := Button.new()
	b.text = Lang.t(text)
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
