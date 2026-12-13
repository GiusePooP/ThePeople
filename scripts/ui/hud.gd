class_name Hud
extends CanvasLayer
## Interfaccia di gioco costruita da codice, alla maniera di The Sims: la coda delle
## azioni in alto a sinistra, un pannello compatto in basso a sinistra che cambia con
## la modalità, menu a torta, finestrelle per le notizie importanti e suggerimenti.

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
signal cam_zoom(factor: float)
signal cam_rotate(step: int)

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
var _family: BoxContainer
var _sanity_box: Control
var _dock: Control
var _skin := "arco"
var _skin_theme: Theme
var _art: Dictionary = {}
var _need_labels: Dictionary = {}
var _page_size := Vector2(400, 118)
var _content_size := Vector2(680, 150)
var _decay := 0.0
var _portrait: TextureRect
var _portraits: SimPortraits
var _portrait_gen := 0
var _tab_title: Label
var _sanity_bar: Control
var _tab := "bisogni"
var _tab_btns: Dictionary = {}
var _pages: Dictionary = {}
var _skill_bars: Dictionary = {}
var _skill_vals: Dictionary = {}
var _stats_label: Label
var _stats_grid: GridContainer
var _wish_dots: Array = []
var _fear_dots: Array = []
var _dots_sig := ""
var _wish_box: VBoxContainer
var _mem_box: VBoxContainer
var _life_sig := ""
var _death: PanelContainer
var _death_title: Label
var _death_sub: Label
var _name: Label
var _mood_bar: Control
var _need_bars: Dictionary = {}
var _queue: HBoxContainer
var _queue_sig: String = ""
var _job: Label
var _free: CheckBox
var _family_sig: String = ""
var _queue_box: VBoxContainer
var _queue_lab: Label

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
	_root.size = get_viewport().get_visible_rect().size
	_root.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_root.theme = UiTheme.build("scuro")
	add_child(_root)
	_portraits = SimPortraits.new()
	add_child(_portraits)
	_portraits.ready_portrait.connect(_on_portrait)
	_build_top()
	_build_bottom()
	_build_overlays()
	_apply_skin_theme()
	Game.notified.connect(_on_notify)
	Game.ghost_note.connect(_on_ghost_note)
	Game.mode_changed.connect(_on_mode)
	Game.ui_scale_changed.connect(func(_s): _apply_ui_scale())
	get_viewport().size_changed.connect(_apply_ui_scale)
	_on_mode(Game.mode)


## Dimensione scelta nelle opzioni: ingrandisce tutto lo strato dell'interfaccia.
## Se la veste non ci starebbe (in larghezza o oltre il 60% dell'altezza), si
## rimpicciolisce da sola quanto basta.
var _ui_scale := 1.0

func _apply_ui_scale() -> void:
	var vp := get_viewport().get_visible_rect().size
	var s := Game.ui_scale
	if _dock and _dock.size.x > 0.0:
		s = minf(s, (vp.x - 16.0) / (_dock.size.x * HudSkins.SCALE + 20.0))
		s = minf(s, vp.y * 0.6 / (_dock.size.y * HudSkins.SCALE + 8.0))
	s = maxf(s, 0.5)
	_ui_scale = s
	scale = Vector2(s, s)
	_root.position = Vector2.ZERO
	_root.size = vp / s
	if _dock:
		_place_dock()
		_place_hint()


## Cambia la veste dell'interfaccia (arco, salotto, diario) e la ricostruisce.
func set_style(s: String) -> void:
	UiTheme.style = HudSkins.valid(s)
	if _dock:
		_root.remove_child(_dock)
		_dock.queue_free()
	for c in _queue.get_children():
		c.queue_free()
	_mode_btns.clear()
	_speed_btns.clear()
	_tab_btns.clear()
	_need_bars.clear()
	_need_labels.clear()
	_pages.clear()
	_cat_btns.clear()
	_item_btns.clear()
	_tool_btns.clear()
	_art.clear()
	_lies.clear()
	_glitch_mats.clear()
	_family_sig = ""
	_queue_sig = ""
	_life_sig = ""
	_build_skin()
	_apply_skin_theme()
	_on_mode(Game.mode)
	refresh()


func _apply_skin_theme() -> void:
	_queue_box.theme = _skin_theme
	if _dialog:
		_dialog.theme = _skin_theme


# --- costruzione -------------------------------------------------------------

## In alto resta solo la coda delle azioni, a sinistra, come in The Sims:
## niente barra, lo schermo è della casa.
## In alto resta solo la coda delle azioni, a sinistra, come in The Sims:
## niente barra, lo schermo è della casa.
func _build_top() -> void:
	_queue_box = VBoxContainer.new()
	_queue_box.position = Vector2(14, 14)
	_queue_box.scale = Vector2.ONE * HudSkins.SCALE
	_queue_box.add_theme_constant_override("separation", 4)
	_queue_box.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_root.add_child(_queue_box)
	_queue = HBoxContainer.new()
	_queue.add_theme_constant_override("separation", 10)
	_queue.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_queue_box.add_child(_queue)
	_queue_lab = Label.new()
	_queue_lab.add_theme_font_size_override("font_size", 15)
	_queue_lab.add_theme_color_override("font_color", Color.WHITE)
	_queue_lab.add_theme_color_override("font_outline_color", Color(0, 0, 0, 0.8))
	_queue_lab.add_theme_constant_override("outline_size", 5)
	_queue_lab.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_queue_box.add_child(_queue_lab)


## Bottoni-icona con poco bordo interno, così l'icona riempie il bottone.
## Il pannello in basso a sinistra: modalità, orologio e telecamera, poi il
## contenuto della modalità (il Sim in Vivi, il catalogo in Compra, gli attrezzi in Costruisci).
## In basso a sinistra, la veste scelta: modalità, orologio, telecamera, il Sim
## in Vivi, il catalogo in Compra, gli attrezzi in Costruisci.
func _build_bottom() -> void:
	_hint = Label.new()
	_root.add_child(_hint)
	_hint.anchor_left = 0.0
	_hint.anchor_right = 1.0
	_hint.anchor_top = 1.0
	_hint.anchor_bottom = 1.0
	_hint.offset_left = 0
	_hint.offset_right = 0
	_hint.offset_top = -250
	_hint.offset_bottom = -222
	_hint.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_hint.add_theme_font_size_override("font_size", 17)
	_hint.add_theme_color_override("font_outline_color", Color("#0c2358"))
	_hint.add_theme_constant_override("outline_size", 8)
	_hint.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_build_skin()


func _build_skin() -> void:
	_skin = HudSkins.valid(UiTheme.style)
	_skin_theme = HudSkins.theme_for(_skin)
	match _skin:
		"salotto":
			_dock = HudSkins.build_salotto(self)
		"diario":
			_dock = HudSkins.build_diario(self)
		_:
			_dock = HudSkins.build_arco(self)
	_dock.theme = _skin_theme
	_dock.scale = Vector2.ONE * HudSkins.SCALE
	_root.add_child(_dock)
	_root.move_child(_dock, _hint.get_index())
	_place_dock()
	_show_tab(_tab)


## La veste sta in basso a sinistra; è disegnata in punti di progetto e ingrandita.
func _place_dock() -> void:
	var vp := _root.size if _root.size.y > 0.0 else Vector2(1600, 900)
	_dock.position = Vector2(10, vp.y - _dock.size.y * HudSkins.SCALE - 8)


## Orologio, velocità, soldi e i bottoni rotondi della telecamera.
func _tiny(text: String, col: Color = _dim()) -> Label:
	var l := Label.new()
	l.text = Lang.t(text)
	l.add_theme_font_size_override("font_size", 10)
	l.add_theme_color_override("font_color", col)
	l.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	return l


func _build_skills_page() -> Control:
	# due colonne (abilità a sinistra e a destra) se c'è posto: tutto visibile, niente scorrere
	var two := _page_size.x >= 320.0
	var grid := GridContainer.new()
	grid.columns = 6 if two else 3
	grid.add_theme_constant_override("h_separation", 8)
	grid.add_theme_constant_override("v_separation", 3 if two else 2)
	var bar_w := (_page_size.x - 2.0 * 112.0) / 2.0 if two else maxf(60.0, _page_size.x - 130.0)
	var order: Array = SimLife.SKILLS.duplicate()
	if two:
		# riga per riga: sinistra la prima metà, destra la seconda
		var half := int(ceil(order.size() / 2.0))
		var mixed: Array = []
		for i in half:
			mixed.append(order[i])
			if i + half < order.size():
				mixed.append(order[i + half])
		order = mixed
	for sk in order:
		var l := Label.new()
		l.text = Lang.t(sk.label)
		l.custom_minimum_size.x = 84 if two else 0
		l.add_theme_font_size_override("font_size", 12)
		l.add_theme_color_override("font_color", _dim())
		grid.add_child(l)
		var b := _bar(maxf(50.0, bar_w))
		b.max_value = 10.0
		b.size_flags_vertical = Control.SIZE_SHRINK_CENTER
		grid.add_child(b)
		_skill_bars[sk.id] = b
		var n := Label.new()
		n.custom_minimum_size.x = 14
		n.add_theme_font_size_override("font_size", 13)
		n.add_theme_color_override("font_color", _gold())
		grid.add_child(n)
		_skill_vals[sk.id] = n
	_stats_label = Label.new()      # (compatibilità: ora le statistiche hanno la loro scheda)
	if two:
		grid.custom_minimum_size = _page_size
		return grid
	var sc := ScrollContainer.new()
	sc.custom_minimum_size = _page_size
	sc.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	grid.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	sc.add_child(grid)
	return sc


## Statistiche: due colonne di voce e numero.
func _build_stats_page() -> Control:
	_stats_grid = GridContainer.new()
	_stats_grid.columns = 4 if _page_size.x >= 320.0 else 2
	_stats_grid.add_theme_constant_override("h_separation", 10)
	_stats_grid.add_theme_constant_override("v_separation", 1)
	_stats_grid.custom_minimum_size = _page_size
	return _stats_grid


func _build_scroll_page(wishes: bool) -> Control:
	var sc := ScrollContainer.new()
	sc.custom_minimum_size = _page_size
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
	sc.custom_minimum_size = _page_size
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
	var sig := str(sim.get_instance_id()) + str(Game.neighbors.map(func(e): return [int(e.friend), e.get("met", false), e.get("phone", false), e.get("topics", [])])) + str(Game.departed) + str(_portrait_gen)
	if sig == _life_sig:
		return
	_life_sig = sig
	for c in _rel_box.get_children():
		c.queue_free()
	for m in Game.family:
		if m.name == sim.sim_name:
			continue
		var dead: bool = Game.departed.has(m.name)
		_rel_row(m.name, "Famiglia" if not dead else "† Giorno %d" % int(Game.departed_day.get(m.name, 0)), 75.0, dead, false, "", m.get("look", {}))
	var any := false
	for e in Game.neighbors:
		if not e.get("met", false):
			continue
		any = true
		var f := float(e.friend)
		var lab := "Nemico" if f < -40.0 else ("Antipatico" if f < 0.0 else ("Conoscente" if f < 30.0 else ("Amico" if f < 70.0 else "Migliore amico")))
		var dead: bool = e.get("dead", false)
		var silent := not dead and Game.society() < 0.3
		if dead:
			lab = "†"
		elif silent:
			lab = "Nessuna notizia"
		var it := Socialita.interests(e.name)
		var known: Array = e.get("topics", [])
		var likes: Array = it.like.filter(func(k): return known.has(k)).map(func(k): return Lang.t(Socialita.TOPICS[k]))
		_rel_row(e.name, lab, f, dead, e.get("phone", false), (Lang.t("Gli piace: ") + ", ".join(likes)) if not likes.is_empty() else "", Game.neighbor_look(e))
	if not any:
		_rel_box.add_child(_small("Non conosci ancora nessun vicino: quando passano, vai a salutarli.", _dim()))


func _rel_row(n: String, label: String, f: float, dead: bool, phone: bool, extra: String, look: Dictionary = {}) -> void:
	var row := HBoxContainer.new()
	row.add_theme_constant_override("separation", 6)
	# il ritratto tondo del Sim
	var pic := TextureRect.new()
	pic.custom_minimum_size = Vector2(24, 24)
	pic.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	pic.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_COVERED
	pic.material = HudArt.portrait_material(1.0)
	(pic.material as ShaderMaterial).set_shader_parameter("round", true)
	if not look.is_empty():
		pic.texture = _portraits.portrait(look)
	if dead:
		pic.modulate = Color(0.45, 0.45, 0.45, 0.8)
	row.add_child(pic)
	var name_l := _small(n + ("  ☎" if phone else ""), Color("#8a8a8a") if dead else (Color.WHITE if _skin == "arco" else _gold()))
	name_l.custom_minimum_size.x = 118
	name_l.autowrap_mode = TextServer.AUTOWRAP_OFF
	name_l.clip_text = true
	row.add_child(name_l)
	# la barra parte dal centro: verde a destra se il rapporto è buono, rossa a sinistra se è cattivo
	var b := FriendBar.new()
	b.value = f
	b.custom_minimum_size = Vector2(120, 12)
	b.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	b.tooltip_text = "%+d" % int(f)
	if dead:
		b.modulate = Color(0.5, 0.5, 0.5, 0.6)
	row.add_child(b)
	var num := _small("%+d" % int(f), _bad() if f < 0.0 else _good())
	num.autowrap_mode = TextServer.AUTOWRAP_OFF
	num.custom_minimum_size.x = 40
	row.add_child(num)
	# in una riga orizzontale un'etichetta che va a capo resta larga zero e si scrive
	# una lettera per riga: il tipo di rapporto sta su una riga sola
	var lab_l := _small(label, Color("#8a8a8a") if dead else (_bad() if f < 0.0 else _gold()))
	lab_l.autowrap_mode = TextServer.AUTOWRAP_OFF
	lab_l.custom_minimum_size.x = 96
	row.add_child(lab_l)
	if extra != "":
		var ex := _small(extra, _dim())
		ex.size_flags_horizontal = Control.SIZE_EXPAND_FILL   # i gusti prendono lo spazio che resta
		row.add_child(ex)
	_rel_box.add_child(row)


## Barra dell'amicizia da -100 a +100 che parte dal centro.
class FriendBar extends Control:
	var value := 0.0

	func _draw() -> void:
		var r := Rect2(Vector2.ZERO, size)
		draw_rect(r, Color(0.05, 0.1, 0.25, 0.85))
		var mid := size.x * 0.5
		var w := clampf(absf(value) / 100.0, 0.0, 1.0) * mid
		if value >= 0.0:
			draw_rect(Rect2(mid, 1, w, size.y - 2), Color("#5fd35a"))
		else:
			draw_rect(Rect2(mid - w, 1, w, size.y - 2), Color("#ff5a4a"))
		draw_line(Vector2(mid, 0), Vector2(mid, size.y), Color(1, 1, 1, 0.8), 1.0)
		draw_rect(r, Color(1, 1, 1, 0.25), false, 1.0)


## Pagina Lavoro: due colonne. A sinistra dove sei (carriera, livelli a tacche, paga,
## orario), a destra come stai andando (promozione, richiami, giorni liberi, malattia).
func _refresh_job_page(sim: Sim) -> void:
	var sig := str(sim.get_instance_id()) + str(sim.job) + str(sim.skills) + str(sim.at_work) + str(Servizi.is_ill(sim))
	if sig == _life_sig:
		return
	_life_sig = sig
	for c in _jobp_box.get_children():
		c.queue_free()
	var wide := _page_size.x >= 360.0     # nelle pagine strette le due colonne vanno una sotto l'altra
	var cols: BoxContainer = HBoxContainer.new() if wide else VBoxContainer.new()
	cols.add_theme_constant_override("separation", 16 if wide else 4)
	_jobp_box.add_child(cols)
	var left := VBoxContainer.new()
	var right := VBoxContainer.new()
	for v in [left, right]:
		v.add_theme_constant_override("separation", 1)
		v.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		v.custom_minimum_size.x = (_page_size.x - 16.0) * 0.5 if wide else 0.0
		cols.add_child(v)
	if sim.job.is_empty():
		left.add_child(_small("Disoccupato", _gold()))
		left.add_child(_small("Cerca lavoro al computer o sul giornale del mattino.", _dim()))
		right.add_child(_small("Carriere (abilità che conta):", _dim()))
		for j in Catalog.JOBS:
			right.add_child(_small("%s · %s" % [j.career, SimLife.skill_label(j.skill)], Color.WHITE if _skin == "arco" else _gold()))
		return
	var car: Dictionary = Catalog.JOBS[sim.job.career]
	var lvl := int(sim.job.level)
	var levels: Array = car.levels
	var head := HBoxContainer.new()
	head.add_theme_constant_override("separation", 6)
	var ic := TextureRect.new()
	ic.texture = HudSkins.icon("az_lavoro")
	ic.custom_minimum_size = Vector2(22, 22)
	ic.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	ic.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
	head.add_child(ic)
	var tl := _small("%s · %s" % [car.career, levels[lvl]], _gold())
	tl.autowrap_mode = TextServer.AUTOWRAP_OFF
	head.add_child(tl)
	left.add_child(head)
	# i livelli come tacche: piene le passate, gialla l'attuale, vuote le future
	var notches := HBoxContainer.new()
	notches.add_theme_constant_override("separation", 3)
	for i in levels.size():
		var n := Panel.new()
		n.custom_minimum_size = Vector2(26, 9)
		var col := Color("#ffe066") if i == lvl else (Color("#5fd35a") if i < lvl else Color(1, 1, 1, 0.15))
		n.add_theme_stylebox_override("panel", HudSkins.sbox(col, Color(0, 0, 0, 0.4), 3, 1, 0))
		n.tooltip_text = "%s · %s al giorno" % [levels[i], Game.format_money(int(car.pay[i]))]
		n.mouse_filter = Control.MOUSE_FILTER_PASS
		notches.add_child(n)
	var pay := _small("  %s al giorno" % Game.format_money(int(car.pay[lvl])), _good())
	pay.autowrap_mode = TextServer.AUTOWRAP_OFF
	notches.add_child(pay)
	left.add_child(notches)
	left.add_child(_small("Lun-Ven · 9-17 · pulmino alle 8", _dim()))
	if sim.at_work:
		left.add_child(_small("Adesso è al lavoro: torna alle 17.", _good()))
	elif Servizi.skips_work(sim):
		left.add_child(_small("Oggi a casa (%s)." % ("malattia" if int(sim.job.get("sick_day", -1)) == Game.day() else "giorno libero"), _gold()))
	# colonna destra
	if lvl < levels.size() - 1:
		var sk: String = car.skill
		right.add_child(_mini_row("Giornate buone", int(sim.job.good), 4))
		right.add_child(_mini_row(SimLife.skill_label(sk), int(sim.skills.get(sk, 0.0)), sim.promotion_skill_needed()))
	else:
		right.add_child(_small("Al massimo della carriera.", _good()))
	var bad := int(sim.job.bad)
	var dots := ""
	for i in 3:
		dots += "●" if i < bad else "○"
	var rl := _small("Richiami %s" % dots, _bad() if bad > 0 else _dim())
	rl.tooltip_text = "Al terzo richiamo si viene licenziati."
	rl.mouse_filter = Control.MOUSE_FILTER_PASS
	right.add_child(rl)
	var off := int(sim.job.get("off_count", 0)) if int(sim.job.get("off_week", -1)) == Servizi.week() else 0
	right.add_child(_small("Giorni liberi (settimana): %d/%d" % [off, Servizi.DAYS_OFF_FREE], Color("#ffb347") if off >= Servizi.DAYS_OFF_FREE else _dim()))
	if Servizi.is_ill(sim) or int(sim.job.get("sick_day", -1)) >= Game.day():
		right.add_child(_small("In malattia: passa il medico" if int(sim.job.get("sick_day", -1)) >= Game.day() else "Malato", _bad()))


## Una riga "nome  ▮▮▮▯ 3/4".
func _mini_row(text: String, v: int, need: int) -> Control:
	var h := HBoxContainer.new()
	h.add_theme_constant_override("separation", 6)
	var l := _small(text, _dim())
	l.autowrap_mode = TextServer.AUTOWRAP_OFF
	l.custom_minimum_size.x = 82
	h.add_child(l)
	var b := _bar(52)
	b.max_value = maxf(1.0, float(need))
	b.value = minf(float(v), float(need))
	b.custom_minimum_size.y = 9
	b.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	h.add_child(b)
	var n := _small("✓" if v >= need else "%d/%d" % [v, need], _good() if v >= need else _gold())
	n.autowrap_mode = TextServer.AUTOWRAP_OFF
	h.add_child(n)
	return h


const TAB_TITLES := {"bisogni": "Bisogni", "abilita": "Abilità", "desideri": "Desideri e paure", "ricordi": "Ricordi", "relazioni": "Relazioni", "lavoro": "Lavoro", "statistiche": "Statistiche"}


func _show_tab(t: String) -> void:
	_tab = t
	if _tab_title:
		_tab_title.text = Lang.t(TAB_TITLES.get(t, ""))
	for k in _tab_btns:
		_tab_btns[k].set_pressed_no_signal(k == t)
	if _job:
		_job.visible = false     # la pagina Lavoro dice già tutto; la riga resta per gli avvisi
	for k in _pages:
		_pages[k].visible = k == t
	_life_sig = ""


## Colori del testo secondo la veste: sul blu toni chiari, su crema e carta inchiostro.
func _dim() -> Color:
	return {"salotto": Color("#7a5a2a"), "diario": Color("#6a5a3a")}.get(_skin, UiTheme.DIM)


func _gold() -> Color:
	return {"salotto": Color("#8a5a10"), "diario": Color("#7a1a10")}.get(_skin, UiTheme.GOLD)


func _good() -> Color:
	return {"salotto": Color("#2e6a1e"), "diario": Color("#2e6a2e")}.get(_skin, Color("#9be27a"))


func _bad() -> Color:
	return {"salotto": Color("#a02a10"), "diario": Color("#a02020")}.get(_skin, Color("#ff8a7a"))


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
		"statistiche":
			var sig: String = str(sim.get_instance_id()) + str(sim.stats)
			if sig == _life_sig:
				return
			_life_sig = sig
			for c in _stats_grid.get_children():
				c.queue_free()
			for k in SimLife.STAT_LABELS:
				var l := _small(SimLife.STAT_LABELS[k], _dim())
				l.autowrap_mode = TextServer.AUTOWRAP_OFF
				l.custom_minimum_size.x = 150 if _stats_grid.columns == 4 else 0
				_stats_grid.add_child(l)
				var v := _small("%d" % int(sim.stats.get(k, 0)), _gold())
				v.custom_minimum_size.x = 34
				_stats_grid.add_child(v)
		"desideri":
			var sig: String = str(sim.get_instance_id()) + str(sim.wishes) + str(sim.fears)
			if sig == _life_sig:
				return
			_life_sig = sig
			for c in _wish_box.get_children():
				c.queue_free()
			_wish_box.add_child(_small("Desideri (realizzarli rende felici e calmi)", _dim()))
			for w in sim.wishes:
				_wish_box.add_child(_small("  + " + w.t, _good()))
			_wish_box.add_child(_small("Paure (se si avverano: umore a terra)", _dim()))
			for f in sim.fears:
				_wish_box.add_child(_small("  - " + f.t, _bad()))
		"ricordi":
			var sig: String = str(sim.get_instance_id()) + str(sim.memories.size()) + (sim.memories[0].t if not sim.memories.is_empty() else "")
			if sig == _life_sig:
				return
			_life_sig = sig
			for c in _mem_box.get_children():
				c.queue_free()
			if sim.memories.is_empty():
				_mem_box.add_child(_small("Ancora nessun ricordo importante.", _dim()))
			for m in sim.memories:
				_mem_box.add_child(_small("Giorno %d · %s" % [int(m.d), m.t], _good() if m.g else _bad()))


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
	row.add_theme_constant_override("separation", 10)
	var cats := GridContainer.new()
	cats.add_theme_constant_override("v_separation", 3)
	cats.columns = 2
	var group := ButtonGroup.new()
	for c in Catalog.CATEGORIES:
		var b := _button(c, func(): _show_category(c))
		b.toggle_mode = true
		b.button_group = group
		b.custom_minimum_size = Vector2(92, 26)
		b.add_theme_font_size_override("font_size", 12)
		cats.add_child(b)
		_cat_btns[c] = b
	row.add_child(cats)
	row.add_child(VSeparator.new())

	var scroll := ScrollContainer.new()
	var sw := maxf(220.0, _content_size.x - 190.0 - 150.0 - 70.0)
	scroll.custom_minimum_size = Vector2(sw, _content_size.y)
	# come nel primo The Sims: le icone su due file che scorrono in orizzontale
	scroll.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_AUTO
	scroll.vertical_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	_items = GridContainer.new()
	_items.columns = maxi(2, int(sw / 104.0))
	_items.add_theme_constant_override("h_separation", 8)
	_items.add_theme_constant_override("v_separation", 8)
	scroll.add_child(_items)
	row.add_child(scroll)
	row.add_child(VSeparator.new())

	var sel := VBoxContainer.new()
	sel.custom_minimum_size.x = 150
	sel.add_theme_constant_override("separation", 6)
	_sel_label = Label.new()
	_sel_label.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	_sel_label.custom_minimum_size = Vector2(150, 60)
	_sel_label.add_theme_font_size_override("font_size", 12)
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
	col.custom_minimum_size.x = _content_size.x
	var tools := HBoxContainer.new()
	var group := ButtonGroup.new()
	for t in [["wall", "Muro", "muro"], ["door", "Porta", "porta"], ["window", "Finestra", "finestra"], ["floor", "Pavimento", "pavimento"],
			["paint", "Pittura muri", "pittura"], ["terrain", "Terreno", "terreno"], ["stairs", "Scale", "scale"], ["roof", "Tetto", "tetto_due"], ["plant", "Giardino", "giardino"]]:
		var b := _icon_button(t[2], t[1], func(): _choose_tool(t[0]))
		b.toggle_mode = true
		b.button_group = group
		b.gui_input.connect(func(ev: InputEvent):
			if ev is InputEventMouseButton and ev.pressed and ev.double_click and ev.button_index == MOUSE_BUTTON_LEFT:
				show_tool_info(t[0], t[2]))
		if Descrizioni.TOOLS.has(t[0]) and Descrizioni.TOOLS[t[0]].size() > 3:
			b.mouse_entered.connect(func(): _price_at(b, str(Descrizioni.TOOLS[t[0]][3])))
			b.mouse_exited.connect(func(): if _price_tip: _price_tip.visible = false)
		tools.add_child(b)
		_tool_btns[t[0]] = b
	var tip := Label.new()
	tip.text = Lang.t("Ctrl + strumento: demolisci")
	tip.add_theme_font_size_override("font_size", 13)
	tip.add_theme_color_override("font_color", _dim())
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
	_notes.offset_top = 16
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
	var load_b := _button("Ricarica l'ultimo salvataggio", func(): load_pick_requested.emit())
	load_b.size_flags_horizontal = Control.SIZE_SHRINK_CENTER
	oc.add_child(load_b)
	var to_title := _button("Torna al quartiere", func(): title_requested.emit())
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

	_build_dialog()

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
	t.add_theme_color_override("font_color", _gold())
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
	pos /= _ui_scale                     # il punto cliccato, nelle misure dell'interfaccia
	var vp := _root.size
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
	var tv := VBoxContainer.new()
	tv.add_theme_constant_override("separation", 2)
	t.add_child(tv)
	# come nel primo The Sims: al centro del menù la testa del Sim che farà l'azione
	var who: Sim = Game.selected_sim
	if who and is_instance_valid(who) and not who.dead:
		var head := TextureRect.new()
		head.custom_minimum_size = Vector2(56, 56)
		head.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
		head.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_COVERED
		head.material = HudArt.portrait_material(1.0)
		(head.material as ShaderMaterial).set_shader_parameter("round", true)
		head.texture = _portraits.portrait(who.look)
		head.size_flags_horizontal = Control.SIZE_SHRINK_CENTER
		head.mouse_filter = Control.MOUSE_FILTER_IGNORE
		tv.add_child(head)
	var tl := Label.new()
	tl.text = Lang.t(title)
	tl.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	tl.add_theme_color_override("font_color", UiTheme.PANEL)
	tv.add_child(tl)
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
	_place_hint()


## Il suggerimento sta sempre appena sopra il pannello, qualunque sia la sua altezza.
func _place_hint() -> void:
	if _dock and _dock.size.y > 0.0:
		_hint.offset_bottom = -(_dock.size.y * HudSkins.SCALE + 18.0)
		_hint.offset_top = _hint.offset_bottom - 28.0


var _plant_btns := {}

func set_icon(id: String, tex: Texture2D) -> void:
	_icons[id] = tex
	if _item_btns.has(id):
		_item_btns[id].icon = tex
	if _plant_btns.has(id) and is_instance_valid(_plant_btns[id]):
		_plant_btns[id].icon = tex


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
	_walls_btn.tooltip_text = Lang.t("Muri: " + {"cut": "tagliati", "up": "alti", "down": "bassi"}.get(mode, mode)) + " (Tab)"


# --- aggiornamento -----------------------------------------------------------

func refresh() -> void:
	_place_hint()
	_place_dock()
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
		_event_l.add_theme_color_override("font_color", _dim())
		(_event_l.material as ShaderMaterial).set_shader_parameter("strength", 0.0)
	else:
		_event_l.text = ""
	_money.text = Game.format_money(Game.money)
	_money.add_theme_color_override("font_color", _gold() if Game.money >= 0 else _bad())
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
		fsig += s.sim_name + str(s == Game.selected_sim) + str(s.at_work) + str(s.away_until >= 0.0) + SimPortraits.key_of(s.look)
	fsig += str(Game.departed) + str(_portrait_gen)
	if fsig != _family_sig:
		_family_sig = fsig
		for c in _family.get_children():
			c.queue_free()
		for s in Game.sims:
			if s == Game.selected_sim and Game.sims.size() > 1:
				continue
			var away := " (spesa)" if s.away_until >= 0.0 else (" (lavoro)" if s.at_work else "")
			var why: String = Game.director.away_label(s) if s.at_work and Game.director else ""
			if why != "":
				away = " (%s)" % Lang.t(why)
			var b := HudSkins.family_button(self, _skin, s, _portraits.portrait(s.look))
			b.tooltip_text = s.sim_name + away
			if s.at_work or s.away_until >= 0.0:
				b.modulate = Color(1, 1, 1, 0.45)
			Audio.hook(b)
			b.pressed.connect(func(): Game.select_sim(s))
			_family.add_child(b)
		# chi non c'è più resta tra i ritratti, ma il nome si sfalda
		_dead_labels.clear()
		for n in Game.departed:
			if not Game.family.any(func(m): return m.name == n):
				continue
			var dl := Label.new()
			dl.text = n
			dl.set_meta("name", n)
			dl.add_theme_font_size_override("font_size", 10)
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
	_name.tooltip_text = sim.sim_name
	_portrait.texture = _portraits.portrait(sim.look)
	_refresh_dots(sim)
	_trait.text = Lang.t(SimLook.TRAITS.get(sim.look.get("trait", "normale"), ""))
	_set_bar(_mood_bar, (sim.mood() + 100.0) * 0.5)
	_sanity_box.visible = Game.get("dreaming") != true   # sempre visibile, tranne nei sogni
	if _sanity_box.visible:
		_set_bar(_sanity_bar, sim.sanity, false)
	# la mente che cede si vede anche sull'interfaccia
	var dk := 0.0 if Game.get("dreaming") == true else clampf((40.0 - sim.sanity) / 25.0, 0.0, 1.0)
	if absf(dk - _decay) > 0.01 or dk > 0.5:
		_decay = dk
		HudSkins.apply_decay(self, _skin, dk)
	if _tab == "bisogni":
		for id in _need_bars:
			_set_bar(_need_bars[id], _bar_value(sim, id))
	else:
		_refresh_life(sim)

	# la coda delle azioni, in alto a sinistra: quella in corso è più grande
	var acts := sim.all_actions()
	var qsig := str(sim.get_instance_id())
	for a in acts:
		qsig += "|" + a.label + a.state
	if qsig != _queue_sig:
		_queue_sig = qsig
		for c in _queue.get_children():
			c.queue_free()
		_queue_lab.text = ""
		for i in acts.size():
			var a := acts[i]
			var first := i == 0 and a == sim.current
			_queue.add_child(HudSkins.queue_item(self, _skin, a, first, i))
			if i == 0 and _skin == "arco":
				_queue_lab.text = Lang.t(a.label)

	var why: String = Game.director.away_label(sim) if sim.at_work and Game.director else ""
	if why == "rapito":
		_job.text = Lang.t("%s è stato rapito. Nessuno sa dove sia." % sim.sim_name)
	elif why == "via":
		_job.text = Lang.t("%s se n'è andato senza dire niente. Nessuno sa dove sia." % sim.sim_name)
	elif sim.at_work:
		_job.text = Lang.t("%s è al lavoro come %s. Torna alle 17:00." % [sim.sim_name, sim.job_title()])
	elif sim.job.is_empty():
		_job.text = Lang.t("Disoccupato. Cerca lavoro col computer (si compra in modalità Compra) o sul giornale.")
	else:
		_job.text = Lang.t("%s · %s al giorno · 9-17, lun-ven\nGiornate buone %d/4 per la promozione · Note negative %d/3" % [
			sim.job_title(), Game.format_money(sim.job_pay()), sim.job.good, sim.job.bad])
	# al lavoro, rapito o sparito: si vede anche senza aprire la scheda Lavoro
	_job.visible = why != "" or (sim.at_work and _tab != "lavoro")


func _on_portrait(_key: String, _tex: Texture2D) -> void:
	_portrait_gen += 1


## Con la mente a pezzi le barre dei bisogni mentono: per qualche secondo
## mostrano un valore falso, e si vede che qualcosa non va (glitch).
var _lies: Dictionary = {}            # id -> {"v": valore falso, "until": ms}
var _dead_labels: Array = []
var _glitch_mats: Dictionary = {}


func _bar_value(sim: Sim, id: String) -> float:
	var b: Control = _need_bars[id]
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


func _set_bar(b: Control, v: float, recolor: bool = true) -> void:
	if b is HudArt.Meter:
		b.value = v
		if recolor:
			b.set_color(Color.from_hsv(clampf(v / 100.0, 0.0, 1.0) * 0.33, 0.78, 0.85 if _skin == "arco" else 0.7))
		return
	b.value = v
	var fill: StyleBoxFlat = b.get_theme_stylebox("fill")
	var c := Color.from_hsv(clampf(v / 100.0, 0.0, 1.0) * 0.33, 0.78, 0.85)
	if fill.bg_color != c:
		var nf := fill.duplicate() as StyleBoxFlat
		nf.bg_color = c
		b.add_theme_stylebox_override("fill", nf)


# --- interni -----------------------------------------------------------------

var _light_btn: Button


var _mode_now := "live"

func _on_mode(m: String) -> void:
	var was := _mode_now
	_mode_now = m
	if _light_btn:
		_light_btn.visible = m in ["buy", "build"]
	_live_box.visible = m == "live"
	_buy_box.visible = m == "buy"
	if m == "buy":
		Consigli.show("compra")
	elif m == "build":
		Consigli.show("costruisci")
	if m != was:
		if _info:
			_info.visible = false
		if _price_tip:
			_price_tip.visible = false
	_build_box.visible = m == "build"
	HudSkins.on_mode(self, _skin, m)
	_apply_ui_scale()
	close_pie()
	set_hint("")


func _show_category(c: String) -> void:
	_category = c
	for k in _cat_btns:
		_cat_btns[k].set_pressed_no_signal(k == c)
	for ch in _items.get_children():
		ch.queue_free()
	_item_btns.clear()
	var ids: Array = Catalog.defs_in_category(c)
	var side_r := clampf((_content_size.y - 8.0) * 0.5, 58.0, 76.0)
	var rows := maxi(1, int((_content_size.y + 8.0) / (side_r + 8.0)))
	_items.columns = maxi(1, ceili(float(ids.size()) / rows))
	for id in ids:
		var d: Dictionary = Catalog.DEFS[id]
		# come nel primo The Sims: solo l'icona. Il prezzo compare passandoci sopra,
		# un clic prende l'oggetto, il doppio clic apre la sua scheda
		var b := _button("", func(): buy_chosen.emit(id))
		# già nello stato giusto: niente lampo di oggetti "comprabili" al cambio categoria
		b.disabled = d.get("unbuyable", false) or Game.money < int(d.price)
		b.toggle_mode = true
		var side := clampf((_content_size.y - 8.0) * 0.5, 58.0, 76.0)
		b.custom_minimum_size = Vector2(side, side)
		b.icon_alignment = HORIZONTAL_ALIGNMENT_CENTER
		b.vertical_icon_alignment = VERTICAL_ALIGNMENT_CENTER
		b.expand_icon = true
		b.add_theme_constant_override("icon_max_width", int(side - 10.0))
		if _icons.has(id):
			b.icon = _icons[id]
		b.mouse_entered.connect(func(): _show_price(b, id))
		b.mouse_exited.connect(func(): _price_tip.visible = false if _price_tip else false)
		b.gui_input.connect(func(ev: InputEvent):
			if ev is InputEventMouseButton and ev.pressed and ev.double_click and ev.button_index == MOUSE_BUTTON_LEFT:
				show_item_info(id))
		_items.add_child(b)
		_item_btns[id] = b


## L'etichetta bianca col prezzo sopra l'icona (come nel primo The Sims).
var _price_tip: PanelContainer
var _price_lbl: Label

func _show_price(b: Control, id: String) -> void:
	var d: Dictionary = Catalog.DEFS[id]
	_price_at(b, Game.format_money(int(d.price)) if not d.get("unbuyable", false) else "—", Game.money >= int(d.price))


func _price_at(b: Control, text: String, ok: bool = true) -> void:
	if _price_tip == null:
		_price_tip = PanelContainer.new()
		_price_tip.add_theme_stylebox_override("panel", UiTheme.box(Color("#fbfaf2"), Color("#2a2a2a"), 2, 1, 3))
		_price_tip.mouse_filter = Control.MOUSE_FILTER_IGNORE
		_price_tip.z_index = 50
		_price_lbl = Label.new()
		_price_lbl.add_theme_font_size_override("font_size", 13)
		_price_tip.add_child(_price_lbl)
		_root.add_child(_price_tip)
	_price_lbl.text = text
	_price_lbl.add_theme_color_override("font_color", Color("#1a1a1a") if ok else Color("#c0281e"))
	_price_tip.reset_size()
	_price_tip.visible = true
	var r := b.get_global_rect()
	_price_tip.global_position = Vector2(r.position.x + r.size.x * 0.5 - _price_tip.size.x * 0.5, r.position.y - _price_tip.size.y - 3.0)


## La scheda dell'oggetto (doppio clic nel catalogo): in basso a destra, appoggiata
## sopra la barra, immagine grande a sinistra; nome e prezzo, la descrizione del
## venditore e in verde i voti (Comfort: 2, Energia: 7...) come nel primo The Sims.
var _info: PanelContainer
var _info_title: Label
var _info_price: Label
var _info_use: Label
var _info_desc: Label
var _info_pic: TextureRect

func show_item_info(id: String) -> void:
	var d: Dictionary = Catalog.DEFS[id]
	var t := Descrizioni.of(id)
	_open_info(t[0], Game.format_money(int(d.price)) if not d.get("unbuyable", false) else "Non in vendita", t[1], _icons.get(id, null), _item_uses(d))


## Scheda di uno strumento di Costruisci (muri, porte, pavimenti...).
func show_tool_info(tool_id: String, icon_name: String) -> void:
	var t: Array = Descrizioni.TOOLS.get(tool_id, [tool_id, "", ""])
	var txt := str(t[1])
	if str(t[2]) != "":
		txt += "\n\nConsigli: " + str(t[2])
	_open_info(str(t[0]), str(t[3]) if t.size() > 3 else "", txt, load("res://assets/icone/%s.png" % icon_name), "")


func _open_info(title: String, price: String, desc: String, pic: Texture2D, uses: String) -> void:
	if _info == null:
		_info = PanelContainer.new()
		_info.add_theme_stylebox_override("panel", UiTheme.box(Color(0.03, 0.06, 0.38, 0.97), Color("#9ab4ff"), 6, 2, 14))
		_info.custom_minimum_size = Vector2(560, 0)
		_info.z_index = 40
		var top := HBoxContainer.new()
		top.add_theme_constant_override("separation", 16)
		_info.add_child(top)
		_info_pic = TextureRect.new()
		_info_pic.custom_minimum_size = Vector2(120, 120)
		_info_pic.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
		_info_pic.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
		_info_pic.size_flags_vertical = Control.SIZE_SHRINK_CENTER
		top.add_child(_info_pic)
		var v := VBoxContainer.new()
		v.add_theme_constant_override("separation", 4)
		v.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		top.add_child(v)
		var head := HBoxContainer.new()
		head.add_theme_constant_override("separation", 24)
		v.add_child(head)
		_info_title = Label.new()
		_info_title.add_theme_font_size_override("font_size", 18)
		_info_title.add_theme_color_override("font_color", Color.WHITE)
		head.add_child(_info_title)
		_info_price = Label.new()
		_info_price.add_theme_font_size_override("font_size", 18)
		_info_price.add_theme_color_override("font_color", Color.WHITE)
		head.add_child(_info_price)
		var sp := Control.new()
		sp.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		head.add_child(sp)
		var x := _button("✕", func(): _info.visible = false)
		x.custom_minimum_size = Vector2(26, 26)
		head.add_child(x)
		_info_desc = Label.new()
		_info_desc.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
		_info_desc.custom_minimum_size.x = 400
		_info_desc.add_theme_font_size_override("font_size", 14)
		_info_desc.add_theme_color_override("font_color", Color("#eef0ff"))
		v.add_child(_info_desc)
		_info_use = Label.new()
		_info_use.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
		_info_use.custom_minimum_size.x = 400
		_info_use.add_theme_font_size_override("font_size", 14)
		_info_use.add_theme_color_override("font_color", Color("#3ee05a"))
		v.add_child(_info_use)
		_root.add_child(_info)
	_info_title.text = title
	_info_price.text = price
	_info_price.visible = price != ""
	_info_desc.text = desc
	_info_pic.texture = pic
	_info_use.text = uses
	_info_use.visible = uses != ""
	_info.visible = true
	_place_info()
	_place_info.call_deferred()      # le scritte a capo si misurano solo al fotogramma dopo


func _place_info() -> void:
	if _info == null or not _info.visible:
		return
	_info.size = Vector2(_info.custom_minimum_size.x, 0.0)
	_info.reset_size()
	# in basso a destra, appoggiata sopra il pannello di Compra/Costruisci
	var vp := get_viewport().get_visible_rect().size
	var top := vp.y - (_content_size.y + 60.0)
	var right := vp.x - 8.0
	var area: Control = _items if _mode_now == "buy" else (_swatches.get_parent() as Control if _swatches else null)
	if area and area.is_inside_tree() and area.is_visible_in_tree():
		var r := area.get_global_rect()
		top = r.position.y - 10.0
		right = minf(vp.x - 8.0, r.end.x + 160.0)
	_info.global_position = Vector2(clampf(right - _info.size.x, 8.0, vp.x - _info.size.x - 8.0), maxf(8.0, top - _info.size.y))


## I voti dell'oggetto come nel primo The Sims: per ogni bisogno un numero da 1 a 10,
## rispetto all'oggetto migliore del catalogo per quel bisogno; poi le abilità.
static var _best: Dictionary = {}

func _item_uses(d: Dictionary) -> String:
	var needs := {"fame": "Fame", "comfort": "Comfort", "igiene": "Igiene", "vescica": "Vescica", "energia": "Energia", "divertimento": "Divertimento", "sociale": "Sociale", "ambiente": "Ambiente"}
	if _best.is_empty():
		for id in Catalog.DEFS:
			var v := _need_values(Catalog.DEFS[id])
			for k in v:
				_best[k] = maxf(float(_best.get(k, 0.0)), float(v[k]))
	var mine := _need_values(d)
	var parts: Array = []
	for k in needs:
		if mine.has(k) and float(_best.get(k, 0.0)) > 0.0:
			parts.append("%s: %d" % [needs[k], clampi(ceili(10.0 * float(mine[k]) / float(_best[k])), 1, 10)])
	var skills: Array = []
	for a in d.get("actions", []):
		var sk := str(a.get("skill", ""))
		if sk != "" and not SimLife.skill_label(sk) in skills:
			skills.append(SimLife.skill_label(sk))
	if not skills.is_empty():
		parts.append("Abilità: " + ", ".join(skills))
	return "   ".join(parts)


## Quanto rende un oggetto per bisogno: il ritmo migliore fra le sue azioni.
static func _need_values(d: Dictionary) -> Dictionary:
	var out := {}
	for a in d.get("actions", []):
		var fx: Dictionary = a.get("fx", {})
		var dur := maxf(1.0, float(a.get("dur", 10.0)))
		for k in fx:
			var v := float(fx[k])
			if v <= 0.0:
				continue
			# i valori sotto 1 sono ritmi al minuto, quelli grandi sono totali per l'azione
			var rate := v if v < 1.0 else v / dur
			out[k] = maxf(float(out.get(k, 0.0)), rate)
	var amb := float(d.get("decor", 0.0)) + (0.6 if d.get("light", false) else 0.0)
	if amb > 0.0:
		out["ambiente"] = maxf(float(out.get("ambiente", 0.0)), amb)
	return out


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
		"terrain":
			for i in Catalog.TERRAINS.size():
				var tr: Dictionary = Catalog.TERRAINS[i]
				_swatches.add_child(_swatch(tr.a, "%s %s" % [tr.name, Game.format_money(tr.price)], func(): tool_chosen.emit("terrain", i)))
			tool_chosen.emit("terrain", 1)
		"plant":
			# come nel menù Compra: le immagini delle piante, prezzo al passaggio,
			# clic per sceglierla, doppio clic per la scheda
			var pg := ButtonGroup.new()
			_plant_btns.clear()
			for i in Giardino.IDS.size():
				var pid: String = Giardino.IDS[i]
				var d: Dictionary = Catalog.DEFS[pid]
				var b := _button("", func(): tool_chosen.emit("plant", i))
				b.toggle_mode = true
				b.button_group = pg
				b.custom_minimum_size = Vector2(44, 44)
				b.expand_icon = true
				b.icon_alignment = HORIZONTAL_ALIGNMENT_CENTER
				b.add_theme_constant_override("icon_max_width", 40)
				if _icons.has(pid):
					b.icon = _icons[pid]
				b.disabled = Game.money < int(d.price)
				b.mouse_entered.connect(func(): _show_price(b, pid))
				b.mouse_exited.connect(func(): if _price_tip: _price_tip.visible = false)
				b.gui_input.connect(func(ev: InputEvent):
					if ev is InputEventMouseButton and ev.pressed and ev.double_click and ev.button_index == MOUSE_BUTTON_LEFT:
						show_item_info(pid))
				_swatches.add_child(b)
				_plant_btns[pid] = b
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
	var hb := UiTheme.box(c.lightened(0.15), _gold(), 10, 3, 6)
	b.add_theme_stylebox_override("hover", hb)
	b.add_theme_stylebox_override("pressed", hb)
	if text != "":
		var dark := c.get_luminance() > 0.55
		b.add_theme_color_override("font_color", Color("#1b2a4a") if dark else Color.WHITE)
		b.add_theme_color_override("font_hover_color", Color("#1b2a4a") if dark else Color.WHITE)
	return b


## Come in The Sims: le notizie importanti arrivano in una finestrella al centro
## e il gioco si ferma finché non si preme OK; le altre sono una riga che sparisce.
const IMPORTANT := ["mort", "muore", "licenzia", "promoss", "promozione", "bollett", "pignor", "rapit", "riscatto",
	"sicari", "pompier", "polizia", "incendio", "prende fuoco", "fiamme", "è nat", "arrestat", "furto", "ladr",
	"debit", "multa", "assunt", "lavoro nuovo", "risolt", "per sempre", "se n'è andato", "è tornat", "è scappat",
	"malat", "guarit", "disinfestazion", "idraulico", "nessuno sa dove"]

var _dialog: PanelContainer
var _dialog_text: Label
var _dialog_queue: Array = []
var _dialog_speed := -1


func is_important(text: String) -> bool:
	var t := text.to_lower()
	for k in IMPORTANT:
		if t.contains(k):
			return true
	return false


func _on_notify(text: String) -> void:
	if is_important(text) and not Game.has_meta("no_popups") and not Game.get("dreaming"):
		_dialog_queue.append(text)
		if not _dialog.visible:
			_next_dialog()
		return
	_note_line(text)


func _next_dialog() -> void:
	if _dialog_queue.is_empty():
		_dialog.visible = false
		if _dialog_speed >= 0 and Game.speed == 0:
			speed_requested.emit(_dialog_speed)
		_dialog_speed = -1
		return
	_dialog_text.text = _dialog_queue.pop_front()
	if not _dialog.visible:
		_dialog_speed = Game.speed
		if Game.speed != 0:
			speed_requested.emit(0)
	_dialog.visible = true
	Audio.ui("ui_click")


func _build_dialog() -> void:
	_dialog = PanelContainer.new()
	_dialog.set_anchors_preset(Control.PRESET_CENTER)
	_dialog.grow_horizontal = Control.GROW_DIRECTION_BOTH
	_dialog.grow_vertical = Control.GROW_DIRECTION_BOTH
	_dialog.custom_minimum_size = Vector2(460, 0)
	_dialog.visible = false
	var v := VBoxContainer.new()
	v.add_theme_constant_override("separation", 12)
	_dialog.add_child(v)
	_dialog_text = Label.new()
	_dialog_text.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	_dialog_text.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_dialog_text.custom_minimum_size.x = 420
	v.add_child(_dialog_text)
	var ok := _button("OK", _next_dialog)
	ok.custom_minimum_size = Vector2(120, 40)
	ok.size_flags_horizontal = Control.SIZE_SHRINK_CENTER
	v.add_child(ok)
	_root.add_child(_dialog)


func _note_line(text: String) -> void:
	var p := PanelContainer.new()
	p.add_theme_stylebox_override("panel", UiTheme.box(Color(0.05, 0.14, 0.35, 0.92), UiTheme.EDGE, 10, 1, 8))
	p.mouse_filter = Control.MOUSE_FILTER_IGNORE
	var l := Label.new()
	l.text = text
	l.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	l.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	l.add_theme_font_size_override("font_size", 14)
	p.add_child(l)
	_notes.add_child(p)
	_notes.move_child(p, 0)
	while _notes.get_child_count() > 3:
		var last := _notes.get_child(_notes.get_child_count() - 1)
		_notes.remove_child(last)
		last.queue_free()
	var tw := p.create_tween()
	tw.tween_interval(4.5)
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


# --- desideri e paure attorno al ritratto (plancia ad arco) ----------------------

const WISH_FURN := {"cucina": "fornello", "balla": "stereo", "stelle": "telescopio", "gioca": "computer", "chiama": "telefono",
	"dipingi": "cavalletto", "scacchi": "scacchiera", "pesi": "panca_pesi", "suona": "pianoforte", "ripara": "banco_lavoro",
	"leggi": "libreria", "guarda": "tv"}
const WISH_ART := {"bagno": "des_bagno", "giornale": "az_giornale", "annaffia": "des_orto", "raccogli": "des_orto"}
const FEAR_ART := {"ghost": "pau_fantasma", "shadow": "pau_ombra", "alien": "pau_alieno", "fired": "pau_licenziato", "dirty": "pau_sporco",
	"death": "pau_morte", "alone": "pau_solo", "bills": "pau_bollette", "knock": "pau_bussa"}


func _wish_icon(id: String) -> Texture2D:
	if id.begins_with("use:"):
		var k := id.substr(4)
		if WISH_FURN.has(k) and _icons.has(WISH_FURN[k]):
			return _icons[WISH_FURN[k]]
		return HudSkins.icon(WISH_ART.get(k, "des_compra"))
	if id.begins_with("skill:"):
		return HudSkins.icon("abil_" + id.substr(6))
	if id.begins_with("social:"):
		var who := id.substr(7)
		for o in Game.sims:
			if is_instance_valid(o) and o.sim_name == who:
				var pt: Texture2D = _portraits.portrait(o.look)
				if pt:
					return pt
		return HudSkins.icon("des_amico")
	if id.begins_with("money:"):
		return HudSkins.icon("des_soldi")
	return HudSkins.icon({"buy": "des_compra", "job": "des_lavoro", "promotion": "des_promozione"}.get(id, "des_compra"))


func _refresh_dots(sim: Sim) -> void:
	if _wish_dots.is_empty():
		return
	var sig := str(sim.get_instance_id()) + str(sim.wishes) + str(sim.fears) + str(_portrait_gen)
	if sig == _dots_sig:
		return
	var same_sim := _dots_sig.begins_with(str(sim.get_instance_id()))
	_dots_sig = sig
	for side in 2:
		var dots: Array = _wish_dots if side == 0 else _fear_dots
		var items: Array = sim.wishes if side == 0 else sim.fears
		for k in dots.size():
			var b: Button = dots[k]
			if k >= items.size():
				b.visible = false
				b.set_meta("id", "")
				continue
			var it: Dictionary = items[k]
			var changed: bool = same_sim and str(b.get_meta("id", "")) != "" and str(b.get_meta("id", "")) != str(it.id)
			b.set_meta("id", str(it.id))
			b.visible = true
			b.icon = _wish_icon(str(it.id)) if side == 0 else HudSkins.icon(FEAR_ART.get(str(it.id), "pau_fantasma"))
			b.tooltip_text = Lang.t(it.t) + "\n" + (Lang.t("Desiderio: se si avvera, umore +25 e mente più calma.") if side == 0 else Lang.t("Paura: se succede, umore -25 e mente scossa."))
			if changed:
				# lampo: verde se un desiderio si è avverato, rosso se una paura è successa
				b.modulate = Color(2.2, 2.6, 2.2) if side == 0 else Color(2.6, 1.6, 1.6)
				b.scale = Vector2(1.3, 1.3)
				b.pivot_offset = b.size * 0.5
				var tw := b.create_tween().set_parallel()
				tw.tween_property(b, "modulate", Color.WHITE, 0.9)
				tw.tween_property(b, "scale", Vector2.ONE, 0.6)
