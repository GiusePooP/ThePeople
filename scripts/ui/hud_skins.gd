class_name HudSkins
extends RefCounted
## Le tre vesti dell'interfaccia. Il motore (Hud) è lo stesso: le vesti decidono solo
## come appaiono e dove stanno le cose.
##   arco     A · plancia blu ad arco col medaglione del ritratto (predefinita)
##   salotto  B · mobile radio anni '70: legno, ottone, termometri
##   diario   C · fogli, polaroid, candela e battito, appoggiati sullo schermo
## Le misure sono in punti "di progetto" (schermo 1280×720); la veste si ingrandisce
## di SCALE per riempire lo schermo di base del gioco (1600×900).

const SKINS := ["arco", "salotto", "diario"]
const NAMES := {"arco": "plancia ad arco", "salotto": "salotto anni '70", "diario": "diario di notte"}
const SCALE := 1.25
const TABS := [["bisogni", "Bisogni"], ["abilita", "Abilità"], ["desideri", "Desideri e paure"], ["ricordi", "Ricordi"], ["relazioni", "Relazioni"], ["lavoro", "Lavoro"], ["statistiche", "Statistiche"]]


## Le schede di una veste: nella plancia ad arco desideri e paure stanno attorno al ritratto.
static func tabs_for(skin: String) -> Array:
	if skin == "arco":
		return TABS.filter(func(t): return t[0] != "desideri")
	return TABS


static func valid(s: String) -> String:
	return s if s in SKINS else "arco"


# --- temi ---------------------------------------------------------------------

static func sbox(bg: Color, border: Color, radius: int, bw: int, pad: int) -> StyleBoxFlat:
	return UiTheme.box(bg, border, radius, bw, pad)


static func theme_for(skin: String) -> Theme:
	var t := UiTheme.build("scuro")
	match skin:
		"arco":
			t.default_font = HudArt.font("fredoka")
			t.set_stylebox("normal", "Button", sbox(Color("#2a55b8"), Color("#8fb6ff"), 14, 2, 6))
			t.set_stylebox("hover", "Button", sbox(Color("#3a6ad6"), Color("#cfe2ff"), 14, 2, 6))
			t.set_stylebox("pressed", "Button", sbox(Color("#4f8cf5"), Color("#ffe066"), 14, 2, 6))
			t.set_stylebox("hover_pressed", "Button", sbox(Color("#4f8cf5"), Color("#ffe066"), 14, 2, 6))
			t.set_stylebox("background", "ProgressBar", sbox(Color("#0c2358"), Color(0, 0, 0, 0), 8, 0, 0))
			t.set_stylebox("fill", "ProgressBar", sbox(UiTheme.OK, Color(0, 0, 0, 0), 8, 0, 0))
		"salotto":
			var ink := Color("#3a2412")
			t.default_font = HudArt.font("baloo")
			t.set_stylebox("normal", "Button", sbox(Color("#f6ecd2"), Color("#7a5a2a"), 8, 2, 6))
			t.set_stylebox("hover", "Button", sbox(Color("#fff6dc"), Color("#b8892e"), 8, 2, 6))
			t.set_stylebox("pressed", "Button", sbox(Color("#ffe7a0"), Color("#b8892e"), 8, 3, 6))
			t.set_stylebox("hover_pressed", "Button", sbox(Color("#ffe7a0"), Color("#b8892e"), 8, 3, 6))
			t.set_stylebox("disabled", "Button", sbox(Color("#ddd0b2"), Color("#a8946a"), 8, 2, 6))
			for c in ["font_color", "font_hover_color", "font_pressed_color", "font_hover_pressed_color", "font_focus_color"]:
				t.set_color(c, "Button", ink)
			t.set_color("font_disabled_color", "Button", Color("#8a7a5a"))
			t.set_color("font_color", "Label", ink)
			t.set_color("font_color", "CheckBox", ink)
			t.set_color("font_hover_color", "CheckBox", ink)
			t.set_color("font_pressed_color", "CheckBox", ink)
			t.set_stylebox("background", "ProgressBar", sbox(Color("#d8c9a2"), Color("#7a5a2a"), 6, 1, 0))
			t.set_stylebox("fill", "ProgressBar", sbox(Color("#5bbf5a"), Color(0, 0, 0, 0), 6, 0, 0))
			t.set_stylebox("panel", "PanelContainer", sbox(Color("#f3e6c8"), Color("#6b3d1f"), 10, 2, 8))
		"diario":
			var ink := Color("#2a2218")
			t.default_font = HudArt.font("elite")
			t.set_stylebox("normal", "Button", sbox(Color("#f2ead2"), Color("#7a6a4a"), 3, 1, 6))
			t.set_stylebox("hover", "Button", sbox(Color("#fff8e4"), Color("#2a2218"), 3, 1, 6))
			t.set_stylebox("pressed", "Button", sbox(Color("#2a2218"), Color("#2a2218"), 3, 1, 6))
			t.set_stylebox("hover_pressed", "Button", sbox(Color("#2a2218"), Color("#2a2218"), 3, 1, 6))
			t.set_stylebox("disabled", "Button", sbox(Color("#d9cfb4"), Color("#a89a7a"), 3, 1, 6))
			for c in ["font_color", "font_hover_color", "font_focus_color"]:
				t.set_color(c, "Button", ink)
			t.set_color("font_pressed_color", "Button", Color("#f2ead2"))
			t.set_color("font_hover_pressed_color", "Button", Color("#f2ead2"))
			t.set_color("font_disabled_color", "Button", Color("#8a7a5a"))
			t.set_color("font_color", "Label", ink)
			t.set_color("font_color", "CheckBox", ink)
			t.set_color("font_hover_color", "CheckBox", ink)
			t.set_color("font_pressed_color", "CheckBox", ink)
			t.set_stylebox("background", "ProgressBar", sbox(Color("#1a1a40"), Color(0, 0, 0, 0), 4, 0, 0))
			t.set_stylebox("fill", "ProgressBar", sbox(Color("#2e7a2e"), Color(0, 0, 0, 0), 5, 0, 0))
			t.set_stylebox("panel", "PanelContainer", sbox(Color("#f2ead2"), Color("#7a6a4a"), 3, 1, 8))
	return t


# --- aiuti --------------------------------------------------------------------

static func place(parent: Control, c: Control, pos: Vector2, sz: Vector2 = Vector2.ZERO) -> Control:
	parent.add_child(c)
	c.position = pos
	if sz != Vector2.ZERO:
		c.custom_minimum_size = sz
		c.size = sz
	return c


static func label(text: String, fsize: int, col: Color, font_id: String = "") -> Label:
	var l := Label.new()
	l.text = Lang.t(text)
	l.add_theme_font_size_override("font_size", fsize)
	l.add_theme_color_override("font_color", col)
	if font_id != "":
		l.add_theme_font_override("font", HudArt.font(font_id))
	l.mouse_filter = Control.MOUSE_FILTER_IGNORE
	return l


## Bottone con l'icona a pixel e uno stile dato (rotondo, ottone, timbro...).
static func icon_btn(h, icon: String, tip: String, cb: Callable, sz: int, normal: StyleBox, pressed: StyleBox = null, hover: StyleBox = null) -> Button:
	var b: Button = h._icon_button(icon, tip, cb, sz)
	b.add_theme_constant_override("icon_max_width", sz - 12)
	for st in ["normal", "disabled", "focus"]:
		b.add_theme_stylebox_override(st, normal if st != "focus" else StyleBoxEmpty.new())
	b.add_theme_stylebox_override("hover", hover if hover else normal)
	b.add_theme_stylebox_override("pressed", pressed if pressed else normal)
	b.add_theme_stylebox_override("hover_pressed", pressed if pressed else normal)
	return b


static func round_box(bg: Color, border: Color, sz: int, bw: int = 3) -> StyleBoxFlat:
	var s := sbox(bg, border, sz / 2, bw, 3)
	s.shadow_color = Color(0, 0, 0, 0.45)
	s.shadow_size = 4
	s.shadow_offset = Vector2(0, 3)
	return s


static func portrait(h, parent: Control, rect: Rect2, oval: float, round: bool) -> TextureRect:
	var p := TextureRect.new()
	p.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	p.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_COVERED
	p.material = HudArt.portrait_material(oval)
	(p.material as ShaderMaterial).set_shader_parameter("round", round)
	p.mouse_filter = Control.MOUSE_FILTER_IGNORE
	place(parent, p, rect.position, rect.size)
	h._portrait = p
	return p


## Barre dei bisogni come capsule (A) o tratti d'inchiostro (C): etichetta e barra.
static func need_bars(h, cols: int, lab_w: float, bar_w: float, bar_h: float, fsize: int, col: Color, vsep: int) -> GridContainer:
	var g := GridContainer.new()
	g.columns = cols * 2
	g.add_theme_constant_override("h_separation", 8)
	g.add_theme_constant_override("v_separation", vsep)
	for n in Catalog.NEEDS:
		var l := label(n.label, fsize, col)
		l.custom_minimum_size.x = lab_w
		g.add_child(l)
		h._need_labels[n.id] = l
		var b: ProgressBar = h._bar(bar_w)
		b.custom_minimum_size.y = bar_h
		b.size_flags_vertical = Control.SIZE_SHRINK_CENTER
		g.add_child(b)
		h._need_bars[n.id] = b
	return g


## Le pagine diverse da Bisogni, con «Libero arbitrio» e la riga del lavoro.
static func pages(h, box: VBoxContainer, needs: Control, w: float, page_h: float) -> void:
	h._page_size = Vector2(w, page_h)
	box.add_child(needs)
	h._pages["bisogni"] = needs
	for p in [["abilita", h._build_skills_page()], ["desideri", h._build_scroll_page(true)], ["ricordi", h._build_scroll_page(false)], ["relazioni", h._build_list_page("rel")], ["statistiche", h._build_stats_page()]]:
		box.add_child(p[1])
		h._pages[p[0]] = p[1]
	h._job = Label.new()
	h._job.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	h._job.custom_minimum_size = Vector2(w, 0)
	h._job.add_theme_font_size_override("font_size", 12)
	box.add_child(h._job)
	h._pages["lavoro"] = h._build_list_page("job")
	box.add_child(h._pages["lavoro"])


static func free_will(h, fsize: int) -> CheckBox:
	var f := CheckBox.new()
	f.text = Lang.t("Libero arbitrio")
	f.add_theme_font_size_override("font_size", fsize)
	f.tooltip_text = Lang.t("I Sim scelgono da soli cosa fare quando non hanno ordini")
	f.button_pressed = Game.free_will
	f.focus_mode = Control.FOCUS_NONE
	f.toggled.connect(func(on): Game.free_will = on)
	h._free = f
	return f


static func speeds(h, parent: Control, pos: Vector2, vertical: bool, sz: Vector2, normal: StyleBox, on: StyleBox, fsize: int) -> void:
	var box: BoxContainer = VBoxContainer.new() if vertical else HBoxContainer.new()
	box.add_theme_constant_override("separation", 3 if vertical else 4)
	var g := ButtonGroup.new()
	for i in 4:
		var b: Button = h._button(Game.SPEED_LABELS[i], func(): h.speed_requested.emit(i))
		b.toggle_mode = true
		b.button_group = g
		b.tooltip_text = Game.SPEED_TIPS[i]
		b.custom_minimum_size = sz
		b.add_theme_font_size_override("font_size", fsize)
		if normal:
			b.add_theme_stylebox_override("normal", normal)
			b.add_theme_stylebox_override("hover", normal)
			b.add_theme_stylebox_override("pressed", on)
			b.add_theme_stylebox_override("hover_pressed", on)
		box.add_child(b)
		h._speed_btns.append(b)
	place(parent, box, pos)


static func tabs(h, parent: Control, pos: Vector2, cols: int, sz: int, normal: StyleBox, on: StyleBox) -> GridContainer:
	var g := GridContainer.new()
	g.columns = cols
	g.add_theme_constant_override("h_separation", 6)
	g.add_theme_constant_override("v_separation", 6)
	var grp := ButtonGroup.new()
	for t in tabs_for(h._skin):
		var b := icon_btn(h, "scheda_" + t[0], t[1], func(): h._show_tab(t[0]), sz, normal, on)
		b.toggle_mode = true
		b.button_group = grp
		b.button_pressed = t[0] == h._tab
		g.add_child(b)
		h._tab_btns[t[0]] = b
	place(parent, g, pos)
	return g


static func modes(h, parent: Control, spots: Array, sz: int, normal: StyleBox, on: StyleBox, with_text: bool = false) -> void:
	var g := ButtonGroup.new()
	var defs := [["live", "Vivi", "modo_vivi", "F1"], ["buy", "Compra", "modo_compra", "F2"], ["build", "Costruisci", "modo_costruisci", "F3"], ["menu", "Menù", "menu", "Esc"]]
	for i in defs.size():
		var d: Array = defs[i]
		var cb := func(): h.menu_requested.emit() if d[0] == "menu" else h.mode_requested.emit(d[0])
		var b := icon_btn(h, d[2], "%s (%s)" % [d[1], d[3]], cb, sz, normal, on)
		if with_text:
			b.text = Lang.t(str(d[1])).to_upper()
			b.add_theme_font_size_override("font_size", 8)
			b.vertical_icon_alignment = VERTICAL_ALIGNMENT_TOP
			b.add_theme_constant_override("icon_max_width", sz - 34)
		if d[0] != "menu":
			b.toggle_mode = true
			b.button_group = g
			h._mode_btns[d[0]] = b
		place(parent, b, spots[i], Vector2(sz, sz))
		h._art["modes"] = h._art.get("modes", []) + [b]


## I bottoni della telecamera: zoom, rotazione, piani, muri, luce (Compra/Costruisci).
static func cam(h, parent: Control, spots: Dictionary, sz: int, normal: StyleBox, on: StyleBox) -> void:
	var defs := {
		"zoom_piu": ["Avvicina (rotella)", func(): h.cam_zoom.emit(0.8)],
		"zoom_meno": ["Allontana (rotella)", func(): h.cam_zoom.emit(1.25)],
		"ruota_sx": ["Ruota a sinistra (Q)", func(): h.cam_rotate.emit(-1)],
		"ruota_dx": ["Ruota a destra (E)", func(): h.cam_rotate.emit(1)],
		"piano_su": ["Piano di sopra (PagSu)", func(): h.floor_step.emit(1)],
		"piano_giu": ["Piano di sotto (PagGiù)", func(): h.floor_step.emit(-1)],
		"muri": ["Muri: tagliati (Tab)", func(): h.walls_cycle.emit()],
	}
	for k in spots:
		var p: Vector2 = spots[k]
		if k == "luce":
			var lb := icon_btn(h, "modo_vivi", "In Compra e Costruisci: vedi la casa come a mezzogiorno anche di notte", func():
				Game.day_light = not Game.day_light
				h._light_btn.set_pressed_no_signal(Game.day_light), sz, normal, on)
			lb.icon = null
			lb.text = "☀"
			for fc in ["font_color", "font_hover_color", "font_pressed_color", "font_hover_pressed_color"]:
				lb.add_theme_color_override(fc, (normal as StyleBoxFlat).border_color if normal is StyleBoxFlat else Color.WHITE)
			lb.toggle_mode = true
			lb.visible = false
			h._light_btn = lb
			place(parent, lb, p, Vector2(sz, sz))
			continue
		var b := icon_btn(h, k, defs[k][0], defs[k][1], sz, on if k == "muri" else normal, on)
		place(parent, b, p, Vector2(sz, sz))
		if k == "muri":
			h._walls_btn = b


# ==============================================================================
# A · Plancia ad arco
# ==============================================================================

static func build_arco(h) -> Control:
	var root := Control.new()
	root.mouse_filter = Control.MOUSE_FILTER_IGNORE
	root.size = Vector2(900, 320)
	var deck := HudArt.Deck.new()
	place(root, deck, Vector2.ZERO, Vector2(900, 320))
	h._art["deck"] = deck
	# umore e mente: archi nei solchi attorno al ritratto
	var mood := HudArt.Meter.new("arc")
	mood.center = HudArt.Deck.CENTER
	mood.a0 = 125.0
	mood.a1 = 235.0
	mood.tooltip_text = Lang.t("Umore: sale con i bisogni soddisfatti, scende con quelli in rosso.")
	place(root, mood, Vector2.ZERO, Vector2(300, 230))
	h._mood_bar = mood
	var mind := HudArt.Meter.new("arc")
	mind.center = HudArt.Deck.CENTER
	mind.a0 = 55.0
	mind.a1 = -55.0
	mind.color = Color("#b36ae0")
	mind.tooltip_text = Lang.t("Sanità mentale. Durante gli eventi è la vita del Sim: se arriva a zero, muore.\nScende con gli spaventi e stando vicino alle presenze; sale stando insieme agli altri.")
	place(root, mind, Vector2.ZERO, Vector2(300, 230))
	h._sanity_bar = mind
	h._sanity_box = mind
	# le aree sensibili dei due archi non devono coprire il ritratto e i bottoni:
	# passano il clic (MOUSE_FILTER_PASS) ma il tooltip resta
	place(root, label("umore", 11, Color("#a9c2ee")), Vector2(40, 192))
	place(root, label("mente", 11, Color("#a9c2ee")), Vector2(222, 192))
	# desideri (a sinistra, verdi) e paure (a destra, rosse) attorno al ritratto
	h._wish_dots = []
	h._fear_dots = []
	var spots_l := [Vector2(30, 58), Vector2(12, 100), Vector2(26, 142)]
	var spots_r := [Vector2(240, 58), Vector2(258, 100), Vector2(244, 142)]
	for k in 3:
		for side in 2:
			var b := Button.new()
			b.focus_mode = Control.FOCUS_NONE
			b.expand_icon = true
			b.icon_alignment = HORIZONTAL_ALIGNMENT_CENTER
			b.add_theme_constant_override("icon_max_width", 24)
			var st := round_box(Color("#0c2358"), Color("#7be07a") if side == 0 else Color("#ff6a5a"), 34, 3)
			for nm in ["normal", "hover", "pressed", "disabled"]:
				b.add_theme_stylebox_override(nm, st)
			b.visible = false
			place(root, b, (spots_l if side == 0 else spots_r)[k], Vector2(34, 34))
			(h._wish_dots if side == 0 else h._fear_dots).append(b)
	portrait(h, root, Rect2(96, 58, 108, 108), 1.0, true)
	var ring := HudArt.Frame.new(false)
	place(root, ring, Vector2(92, 54), Vector2(116, 116))
	h._art["frame"] = ring
	h._name = label("", 20, Color("#eaf3ff"), "fredoka_bold")
	h._name.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	h._name.add_theme_color_override("font_shadow_color", Color("#0c2358"))
	h._name.add_theme_constant_override("shadow_offset_y", 2)
	h._name.clip_text = true
	place(root, h._name, Vector2(60, 208), Vector2(180, 26))
	h._trait = label("", 12, Color("#ffe066"))
	h._trait.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	place(root, h._trait, Vector2(60, 232), Vector2(180, 16))
	# incavo con ora, giorno, soldi e velocità, sotto il ritratto
	var strip := Panel.new()
	var ss := sbox(Color(0.047, 0.137, 0.345, 0.7), Color(0.36, 0.56, 0.91, 0.35), 18, 2, 0)
	strip.add_theme_stylebox_override("panel", ss)
	strip.mouse_filter = Control.MOUSE_FILTER_IGNORE
	place(root, strip, Vector2(16, 252), Vector2(282, 62))
	h._clock = label("", 26, Color("#eaf3ff"), "fredoka_bold")
	place(root, h._clock, Vector2(30, 252))
	h._day = label("", 12, Color("#cfe0ff"))
	place(root, h._day, Vector2(30, 286))
	h._money = label("", 21, Color("#ffe066"), "fredoka_bold")
	h._money.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
	place(root, h._money, Vector2(150, 254), Vector2(138, 28))
	speeds(h, root, Vector2(150, 284), false, Vector2(31, 22), sbox(Color("#244a9e"), Color("#79aefc"), 11, 2, 0), sbox(Color("#45d35f"), Color("#d8ffe0"), 11, 2, 0), 11)
	# modalità e famiglia sull'arco del medaglione
	var mn := round_box(Color("#2a55b8"), Color("#a9c8ff"), 48)
	var mo := round_box(Color("#4f8cf5"), Color("#ffe066"), 48)
	modes(h, root, [Vector2(-4, -2), Vector2(54, -36), Vector2(122, -50), Vector2(190, -36)], 48, mn, mo)
	var fam := HBoxContainer.new()
	fam.add_theme_constant_override("separation", 4)
	place(root, fam, Vector2(248, -2))
	h._family = fam
	# evento in corso: una scritta sopra la plancia
	h._event_l = label("", 14, Color("#ff6a6a"))
	h._event_l.material = h._glitch_mat(0.0)
	place(root, h._event_l, Vector2(340, 112), Vector2(420, 22))
	# Vivi: schede in fila, bisogni a capsule, libero arbitrio
	var live := Control.new()
	live.mouse_filter = Control.MOUSE_FILTER_IGNORE
	place(root, live, Vector2.ZERO, Vector2(900, 320))
	var tn := round_box(Color("#16337a"), Color("#5d8ee8"), 32, 2)
	var to := round_box(Color("#ffe066"), Color("#fff6c8"), 32, 2)
	tabs(h, live, Vector2(338, 160), 6, 32, tn, to)
	var pv := VBoxContainer.new()
	pv.add_theme_constant_override("separation", 2)
	place(live, pv, Vector2(340, 198))
	pages(h, pv, need_bars(h, 2, 76, 104, 15, 14, Color("#cfe0ff"), 4), 410, 92)
	place(live, free_will(h, 13), Vector2(338, 290))
	h._live_box = live
	# Compra e Costruisci nell'incavo, che si allunga
	_mode_boxes(h, root, Vector2(334, 160), Vector2(686, 148))
	# telecamera: una rosa di bottoni a destra
	var cn := round_box(Color("#2a55b8"), Color("#a9c8ff"), 36, 2)
	var co := round_box(Color("#ffe066"), Color("#ffffff"), 36, 2)
	var camc := Control.new()
	camc.mouse_filter = Control.MOUSE_FILTER_IGNORE
	place(root, camc, Vector2(900 - 150, 176), Vector2(146, 140))
	h._art["cam"] = camc
	cam(h, camc, {"zoom_piu": Vector2(36, 0), "zoom_meno": Vector2(36, 72), "ruota_sx": Vector2(0, 36), "ruota_dx": Vector2(72, 36), "muri": Vector2(36, 36),
		"piano_su": Vector2(114, 4), "luce": Vector2(114, 40), "piano_giu": Vector2(114, 76)}, 36, cn, co)
	h._floor_lbl = label("", 11, Color("#a9c2ee"))
	h._floor_lbl.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	place(camc, h._floor_lbl, Vector2(-10, 114), Vector2(130, 16))
	# quello che compare quando la mente cede
	var sc := HudArt.Scribble.new()
	sc.font_id = "fredoka_bold"
	sc.items = [[0.35, "text", Vector2(360, 136), "NON SEI SOLO", 16, Color("#ff6a6a"), -2.0], [0.6, "eyes", Vector2(129, 100), 30.0]]
	place(root, sc, Vector2.ZERO, Vector2(900, 320))
	h._art["scribble"] = sc
	return root


# ==============================================================================
# B · Salotto anni '70
# ==============================================================================

static func build_salotto(h) -> Control:
	var W := 1080.0
	var root := Control.new()
	root.mouse_filter = Control.MOUSE_FILTER_IGNORE
	root.size = Vector2(W + 80, 226)
	var cab := HudArt.Cabinet.new()
	place(root, cab, Vector2.ZERO, Vector2(W, 226))
	cab.set_width(W)
	h._art["deck"] = cab
	var ink := Color("#3a2412")
	var dial := HudArt.Dial.new()
	place(root, dial, Vector2(32, 30), Vector2(150, 150))
	h._art["dial"] = dial
	h._clock = label("", 13, ink, "elite")
	h._clock.visible = false
	place(root, h._clock, Vector2(32, 186))
	h._day = label("", 12, Color("#7a5a2a"), "elite")
	h._day.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	place(root, h._day, Vector2(20, 186), Vector2(174, 18))
	# velocità: tasti di pianoforte
	var key := sbox(Color("#fbf5e6"), Color("#7a5a2a"), 0, 2, 4)
	key.corner_radius_bottom_left = 7
	key.corner_radius_bottom_right = 7
	key.shadow_color = Color("#9a8460")
	key.shadow_size = 1
	key.shadow_offset = Vector2(0, 4)
	var key_on := key.duplicate() as StyleBoxFlat
	key_on.bg_color = Color("#ffe39a")
	key_on.shadow_offset = Vector2(0, 1)
	key_on.content_margin_top = 8
	speeds(h, root, Vector2(204, 30), false, Vector2(36, 54), key, key_on, 13)
	# soldi su un display a tubi
	var nix := Panel.new()
	nix.add_theme_stylebox_override("panel", sbox(Color("#1a0f08"), Color("#3a2412"), 10, 2, 0))
	nix.mouse_filter = Control.MOUSE_FILTER_IGNORE
	place(root, nix, Vector2(204, 100), Vector2(162, 44))
	h._money = label("", 26, Color("#ff9a3a"), "elite")
	h._money.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	h._money.add_theme_color_override("font_outline_color", Color(1.0, 0.45, 0.05, 0.35))
	h._money.add_theme_constant_override("outline_size", 6)
	place(root, h._money, Vector2(204, 104), Vector2(162, 36))
	h._art["nixie"] = h._money
	# manopole d'ottone
	var kn := round_box(Color("#c9982e"), Color("#6e4f14"), 28, 2)
	var ko := round_box(Color("#ffe08a"), Color("#6e4f14"), 28, 2)
	cam(h, root, {"zoom_piu": Vector2(204, 156), "zoom_meno": Vector2(234, 156), "ruota_sx": Vector2(264, 156), "ruota_dx": Vector2(294, 156),
		"muri": Vector2(324, 156), "piano_giu": Vector2(354, 156), "piano_su": Vector2(384, 156), "luce": Vector2(384, 120)}, 28, kn, ko)
	h._floor_lbl = label("", 10, Color("#7a5a2a"), "elite")
	place(root, h._floor_lbl, Vector2(206, 188), Vector2(200, 14))
	# il cammeo con la targhetta, la famiglia accanto
	var sep := ColorRect.new()
	sep.color = Color("#b8892e")
	sep.mouse_filter = Control.MOUSE_FILTER_IGNORE
	place(root, sep, Vector2(426, 24), Vector2(3, 178))
	var live := Control.new()
	live.mouse_filter = Control.MOUSE_FILTER_IGNORE
	place(root, live, Vector2.ZERO, Vector2(W, 226))
	var fam := VBoxContainer.new()
	fam.add_theme_constant_override("separation", 4)
	place(live, fam, Vector2(438, 18))
	h._family = fam
	portrait(h, live, Rect2(500, 26, 110, 140), 0.79, true)
	var fr := HudArt.Frame.new(true)
	place(live, fr, Vector2(491, 17), Vector2(128, 158))
	h._art["frame"] = fr
	var plate := Panel.new()
	var ps := sbox(Color("#d9a840"), Color("#6e4f14"), 6, 1, 0)
	plate.add_theme_stylebox_override("panel", ps)
	plate.mouse_filter = Control.MOUSE_FILTER_IGNORE
	place(live, plate, Vector2(498, 180), Vector2(114, 24))
	h._name = label("", 15, ink, "elite")
	h._name.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	h._name.clip_text = true
	place(live, h._name, Vector2(498, 181), Vector2(114, 22))
	h._trait = label("", 11, Color("#7a5a2a"), "elite")
	h._trait.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	h._trait.visible = false
	place(live, h._trait, Vector2(498, 204), Vector2(114, 14))
	# termometri: umore e mente grandi, poi i bisogni
	var mood := HudArt.Meter.new("tube")
	mood.tooltip_text = Lang.t("Umore: sale con i bisogni soddisfatti, scende con quelli in rosso.")
	place(live, mood, Vector2(640, 24), Vector2(34, 158))
	h._mood_bar = mood
	place(live, label("umore", 11, ink), Vector2(632, 184), Vector2(50, 14)).horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	var mind := HudArt.Meter.new("tube")
	mind.color = Color("#8a3ac8")
	mind.tooltip_text = Lang.t("Sanità mentale. Durante gli eventi è la vita del Sim: se arriva a zero, muore.\nScende con gli spaventi e stando vicino alle presenze; sale stando insieme agli altri.")
	place(live, mind, Vector2(680, 24), Vector2(34, 158))
	h._sanity_bar = mind
	h._sanity_box = mind
	place(live, label("mente", 11, ink), Vector2(672, 184), Vector2(50, 14)).horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	var sep2 := ColorRect.new()
	sep2.color = Color("#b8892e")
	sep2.mouse_filter = Control.MOUSE_FILTER_IGNORE
	place(live, sep2, Vector2(724, 24), Vector2(2, 170))
	var needs := HBoxContainer.new()
	needs.add_theme_constant_override("separation", 2)
	for n in Catalog.NEEDS:
		var col := VBoxContainer.new()
		col.add_theme_constant_override("separation", 0)
		var t := HudArt.Meter.new("tube")
		t.custom_minimum_size = Vector2(28, 140)
		t.tooltip_text = Lang.t(n.label)
		col.add_child(t)
		var l := label(n.label.left(6).to_lower(), 10, ink)
		l.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
		l.custom_minimum_size.x = 28
		l.clip_text = true
		col.add_child(l)
		needs.add_child(col)
		h._need_bars[n.id] = t
		h._need_labels[n.id] = l
	var pv := VBoxContainer.new()
	pv.add_theme_constant_override("separation", 2)
	place(live, pv, Vector2(732, 26))
	pages(h, pv, needs, 240, 160)
	tabs(h, live, Vector2(W - 104, 22), 2, 38, round_box(Color("#c9982e"), Color("#6e4f14"), 16, 2), round_box(Color("#ffe08a"), Color("#fff6c8"), 16, 3))
	place(live, free_will(h, 13), Vector2(W - 120, 172))
	h._live_box = live
	_mode_boxes(h, root, Vector2(440, 24), Vector2(700, 180))
	# modalità: grandi bottoni crema col bordo di legno, fuori dal mobile
	var mn := round_box(Color("#efe0bd"), Color("#6b3d1f"), 58, 5)
	var mo := round_box(Color("#ffe39a"), Color("#e6a530"), 58, 5)
	modes(h, root, [Vector2(W + 14, -40), Vector2(W + 14, 26), Vector2(W + 14, 92), Vector2(W + 14, 158)], 58, mn, mo)
	h._event_l = label("", 16, Color("#ff7a5a"), "elite")
	h._event_l.add_theme_color_override("font_outline_color", Color(0, 0, 0, 0.8))
	h._event_l.add_theme_constant_override("outline_size", 6)
	h._event_l.material = h._glitch_mat(0.0)
	place(root, h._event_l, Vector2(640, -30), Vector2(400, 24))
	var sc := HudArt.Scribble.new()
	sc.items = [[0.5, "text", Vector2(742, 24), "è ancora qui", 18, Color("#a01a10"), -4.0], [0.6, "eyes", Vector2(536, 82), 30.0],
		[0.7, "strike", Vector2(508, 193), Vector2(602, 191)]]
	place(root, sc, Vector2.ZERO, Vector2(W, 226))
	h._art["scribble"] = sc
	return root


# ==============================================================================
# C · Diario di notte
# ==============================================================================

static func build_diario(h) -> Control:
	var root := Control.new()
	root.mouse_filter = Control.MOUSE_FILTER_IGNORE
	root.size = Vector2(1240, 300)
	var ink := Color("#2a2218")
	# la polaroid del Sim, col nastro adesivo
	var pola := HudArt.Paper.new("polaroid")
	place(root, pola, Vector2(28, 76), Vector2(168, 200))
	pola.pivot_offset = Vector2(84, 100)
	pola.rotation_degrees = -5.0
	h._art["polaroid"] = pola
	portrait(h, pola, Rect2(10, 10, 148, 148), 1.0, false)
	h._name = label("", 22, Color("#1a1a40"), "elite")
	h._name.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	h._name.clip_text = true
	place(pola, h._name, Vector2(6, 162), Vector2(156, 30))
	h._trait = label("", 11, Color("#6a5a3a"), "elite")
	h._trait.visible = false
	place(pola, h._trait, Vector2(6, 188), Vector2(156, 12))
	var tape := ColorRect.new()
	tape.color = Color(0.91, 0.86, 0.63, 0.75)
	tape.mouse_filter = Control.MOUSE_FILTER_IGNORE
	place(root, tape, Vector2(78, 64), Vector2(70, 22))
	tape.rotation_degrees = -9.0
	var fam := HBoxContainer.new()
	fam.add_theme_constant_override("separation", 8)
	place(root, fam, Vector2(36, -12))
	h._family = fam
	# la candela (umore) e il battito (mente)
	var candle := HudArt.Meter.new("candle")
	candle.tooltip_text = Lang.t("Umore: sale con i bisogni soddisfatti, scende con quelli in rosso.")
	place(root, candle, Vector2(208, 92), Vector2(44, 180))
	h._mood_bar = candle
	place(root, label("umore", 13, Color("#e8dcc0"), "elite"), Vector2(198, 276), Vector2(64, 18)).horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	var ekg := HudArt.Meter.new("ekg")
	ekg.color = Color("#b78ae8")
	ekg.tooltip_text = Lang.t("Sanità mentale. Durante gli eventi è la vita del Sim: se arriva a zero, muore.\nScende con gli spaventi e stando vicino alle presenze; sale stando insieme agli altri.")
	place(root, ekg, Vector2(566, 70), Vector2(240, 52))
	h._sanity_bar = ekg
	h._sanity_box = ekg
	place(root, label("mente", 13, Color("#b78ae8"), "elite"), Vector2(572, 52))
	# il foglio a righe coi bisogni, e le linguette delle schede
	var paper := HudArt.Paper.new("lined")
	place(root, paper, Vector2(268, 136), Vector2(392, 146))
	paper.pivot_offset = Vector2(196, 73)
	paper.rotation_degrees = 1.2
	h._art["paper"] = paper
	var live := Control.new()
	live.mouse_filter = Control.MOUSE_FILTER_IGNORE
	place(paper, live, Vector2.ZERO, Vector2(392, 146))
	var tn := sbox(Color("#d9cfb4"), Color(0, 0, 0, 0), 0, 0, 2)
	tn.corner_radius_top_left = 6
	tn.corner_radius_top_right = 6
	var to := tn.duplicate() as StyleBoxFlat
	to.bg_color = Color("#f2ead2")
	tabs(h, live, Vector2(26, -40), 7, 36, tn, to)
	var pv := VBoxContainer.new()
	pv.add_theme_constant_override("separation", 0)
	place(live, pv, Vector2(42, 10))
	pages(h, pv, need_bars(h, 2, 70, 84, 8, 15, ink, 6), 340, 108)
	place(live, free_will(h, 13), Vector2(40, 116))
	h._live_box = live
	_mode_boxes(h, paper, Vector2(36, 12), Vector2(590, 150))
	# il biglietto con l'ora, il giorno e i soldi
	var ticket := HudArt.Paper.new("ticket", Color("#e9e2cc"))
	place(root, ticket, Vector2(680, 154), Vector2(250, 122))
	ticket.pivot_offset = Vector2(125, 61)
	ticket.rotation_degrees = -2.0
	h._art["ticket"] = ticket
	h._clock = label("", 30, ink, "elite")
	place(ticket, h._clock, Vector2(14, 10))
	h._day = label("", 12, Color("#6a5a3a"), "elite")
	place(ticket, h._day, Vector2(14, 54), Vector2(140, 16))
	h._money = label("", 22, Color("#2a6a2a"), "elite")
	place(ticket, h._money, Vector2(14, 74))
	speeds(h, ticket, Vector2(184, 8), true, Vector2(54, 24), null, null, 11)
	# telecamera: bottoni scuri, rotondi
	var cn := round_box(Color(0.16, 0.13, 0.09, 0.85), Color("#e8dcc0"), 34, 2)
	var co := round_box(Color("#e8dcc0"), Color("#ffffff"), 34, 2)
	var camc := Control.new()
	camc.mouse_filter = Control.MOUSE_FILTER_IGNORE
	place(root, camc, Vector2(944, 186), Vector2(164, 80))
	cam(h, camc, {"zoom_piu": Vector2(0, 0), "ruota_sx": Vector2(40, 0), "piano_su": Vector2(80, 0), "muri": Vector2(120, 0),
		"zoom_meno": Vector2(0, 40), "ruota_dx": Vector2(40, 40), "piano_giu": Vector2(80, 40), "luce": Vector2(120, 40)}, 34, cn, co)
	h._floor_lbl = label("", 11, Color("#e8dcc0"), "elite")
	place(camc, h._floor_lbl, Vector2(0, 80), Vector2(160, 14))
	# le modalità: timbri rossi
	var st := sbox(Color("#f2ead2"), Color("#b02a20"), 36, 4, 2)
	st.shadow_color = Color(0, 0, 0, 0.6)
	st.shadow_size = 6
	st.shadow_offset = Vector2(0, 4)
	var st_on := st.duplicate() as StyleBoxFlat
	st_on.bg_color = Color("#ffd8c8")
	st_on.border_color = Color("#ff3a2a")
	modes(h, root, [Vector2(1104, 126), Vector2(1176, 132), Vector2(1104, 206), Vector2(1176, 212)], 68, st, st_on, true)
	for k in h._mode_btns:
		h._mode_btns[k].add_theme_color_override("font_color", Color("#b02a20"))
		h._mode_btns[k].add_theme_color_override("font_pressed_color", Color("#b02a20"))
		h._mode_btns[k].add_theme_color_override("font_hover_pressed_color", Color("#b02a20"))
		h._mode_btns[k].add_theme_color_override("font_hover_color", Color("#b02a20"))
		h._mode_btns[k].pivot_offset = Vector2(34, 34)
		h._mode_btns[k].rotation_degrees = {"live": -8.0, "buy": 6.0, "build": -14.0}[k]
	h._event_l = label("", 16, Color("#ff7a6a"), "elite")
	h._event_l.material = h._glitch_mat(0.0)
	place(root, h._event_l, Vector2(690, 124), Vector2(300, 22))
	h._event_l.rotation_degrees = 3.0
	# quello che compare quando la mente cede
	var sc := HudArt.Scribble.new()
	sc.items = [
		[0.4, "blot", Vector2(330, 196), 34.0],
		[0.5, "strike", Vector2(306, 182), Vector2(372, 178)],
		[0.5, "strike", Vector2(306, 226), Vector2(366, 222)],
		[0.55, "text", Vector2(486, 268), "non è lui", 20, Color("#7a0a0a"), -6.0],
		[0.65, "lines", [Vector2(48, 120), Vector2(170, 210)]],
		[0.65, "lines", [Vector2(62, 104), Vector2(160, 186)]],
		[0.75, "text", Vector2(712, 144), "03:00 03:00 03:00", 16, Color("#9a1a1a"), 3.0],
		[0.8, "blot", Vector2(612, 160), 18.0]]
	place(root, sc, Vector2.ZERO, Vector2(1240, 300))
	h._art["scribble"] = sc
	return root


# --- Compra e Costruisci, uguali per tutte e tre --------------------------------

static func _mode_boxes(h, parent: Control, pos: Vector2, sz: Vector2) -> void:
	h._content_size = sz
	h._buy_box = h._build_buy()
	h._build_box = h._build_build()
	place(parent, h._buy_box, pos)
	place(parent, h._build_box, pos)


## Larghezza della veste per modalità: in Compra e Costruisci si allunga.
static func on_mode(h, skin: String, m: String) -> void:
	var wide := m != "live"
	match skin:
		"arco":
			var w := 1180.0 if wide else 900.0
			h._art["deck"].set_width(w)
			h._art["cam"].position.x = w - 150
			h._dock.size.x = w
		"salotto":
			var w := 1180.0 if wide else 1080.0
			h._art["deck"].set_width(w)
			var ys := [-40.0, 26.0, 92.0, 158.0]
			for k in h._art["modes"].size():
				h._art["modes"][k].position = Vector2(w + 14, ys[k])
			h._dock.size.x = w + 80
		"diario":
			var paper: Control = h._art["paper"]
			paper.size = Vector2(652, 176) if wide else Vector2(392, 146)
			paper.position = Vector2(268, 96) if wide else Vector2(268, 136)
			paper.queue_redraw()
			# in Compra e Costruisci il biglietto si fa piccolo sopra i bottoni della
			# telecamera, invece di restare a mezz'aria sopra la casa
			var t: Control = h._art["ticket"]
			t.scale = Vector2.ONE * (0.7 if wide else 1.0)
			t.position = Vector2(928, 50) if wide else Vector2(680, 154)


# --- la coda delle azioni ---------------------------------------------------------

const KIND_ICONS := {"goto": "az_cammina", "stairs": "az_scale", "wash": "az_lava", "clean": "az_mocio", "work": "az_lavoro",
	"shopping": "az_spesa", "eat_here": "az_mangia", "flee": "az_scappa", "collapse": "az_svenuto", "stunned": "az_fissa", "stare": "az_fissa",
	"social": "az_parla", "talk": "az_parla", "await_talk": "az_parla", "leave": "az_cammina"}


static func icon(name: String) -> Texture2D:
	var path := "res://assets/icone/%s.png" % name
	return load(path) if ResourceLoader.exists(path) else null


## L'icona di un'azione in coda, come in The Sims 1: l'oggetto, il ritratto di chi si
## va a trovare (o si chiama), oppure un disegno per le azioni senza oggetto.
static func action_icon(h, a: SimAction) -> Texture2D:
	var who: Dictionary = {}
	if is_instance_valid(a.target_sim) and a.kind in ["social", "talk", "await_talk", "eat_here"]:
		who = a.target_sim.look
	elif a.adef.has("friend"):
		var e: Dictionary = Game.neighbor(str(a.adef.friend))
		if not e.is_empty():
			who = Game.neighbor_look(e)
	if not who.is_empty() and h._portraits:
		var pt: Texture2D = h._portraits.portrait(who)
		if pt:
			return pt
	if a.kind == "paper":
		return icon("az_butta" if a.adef.get("id", "") == "trash" or a.label.begins_with("Butta") else "az_giornale")
	if str(a.adef.get("prop", "")) == "sacco" or str(a.adef.get("carry", "")) == "sacco":
		return icon("az_sacco")
	if a.furniture and is_instance_valid(a.furniture) and h._icons.has(a.furniture.def_id):
		return h._icons[a.furniture.def_id]
	if KIND_ICONS.has(a.kind):
		return icon(KIND_ICONS[a.kind])
	return icon("az_generica")


static func queue_item(h, skin: String, a: SimAction, first: bool, i: int) -> Control:
	var tex: Texture2D = action_icon(h, a)
	var b: Button = h._button("", func(): h.queue_cancel.emit(i))
	b.tooltip_text = Lang.t(a.label) + " · " + Lang.t("Clic per annullare")
	b.expand_icon = true
	b.icon_alignment = HORIZONTAL_ALIGNMENT_CENTER
	match skin:
		"arco":
			var sz := 72 if first else 54
			b.custom_minimum_size = Vector2(sz, sz)
			var n := round_box(Color("#2a55b8"), Color("#ffe066") if first else Color("#cfe2ff"), sz, 3)
			for st in ["normal", "hover", "pressed"]:
				b.add_theme_stylebox_override(st, n)
			b.add_theme_constant_override("icon_max_width", sz - 18)
			b.icon = tex
		"salotto":
			b.text = Lang.t(a.label)
			b.icon = tex
			b.icon_alignment = HORIZONTAL_ALIGNMENT_LEFT
			b.add_theme_constant_override("icon_max_width", 28)
			b.add_theme_font_size_override("font_size", 18 if first else 14)
			b.custom_minimum_size.y = 46 if first else 38
			var c := sbox(Color("#ffe7a0") if first else Color("#f3e6c8"), Color("#b8892e") if first else Color("#6b3d1f"), 10, 2, 8)
			c.shadow_color = Color(0, 0, 0, 0.45)
			c.shadow_size = 5
			c.shadow_offset = Vector2(0, 3)
			for st in ["normal", "hover", "pressed"]:
				b.add_theme_stylebox_override(st, c)
			if first:
				b.pivot_offset = Vector2(60, 20)
				b.rotation_degrees = -1.5
		"diario":
			var cols := [Color("#f6e27a"), Color("#f0d8e0"), Color("#d8ecd0"), Color("#d8e4f4")]
			var c := sbox(cols[i % cols.size()], Color(0, 0, 0, 0), 0, 0, 8)
			c.shadow_color = Color(0, 0, 0, 0.55)
			c.shadow_size = 6
			c.shadow_offset = Vector2(0, 5)
			for st in ["normal", "hover", "pressed"]:
				b.add_theme_stylebox_override(st, c)
			b.text = Lang.t(a.label)
			b.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
			b.custom_minimum_size = Vector2(120, 92) if first else Vector2(104, 80)
			b.add_theme_font_size_override("font_size", 15 if first else 13)
			b.alignment = HORIZONTAL_ALIGNMENT_LEFT
			b.vertical_icon_alignment = VERTICAL_ALIGNMENT_TOP
			b.icon = tex
			b.add_theme_constant_override("icon_max_width", 26)
			b.pivot_offset = b.custom_minimum_size * 0.5
			b.rotation_degrees = [-3.0, 2.0, -1.0, 2.5][i % 4]
	b.size_flags_vertical = Control.SIZE_SHRINK_BEGIN
	return b


## Il ritratto piccolo di un familiare, nella forma della veste.
static func family_button(h, skin: String, s: Sim, tex: Texture2D) -> Button:
	var b := Button.new()
	b.focus_mode = Control.FOCUS_NONE
	b.expand_icon = true
	b.icon_alignment = HORIZONTAL_ALIGNMENT_CENTER
	var st: StyleBoxFlat
	match skin:
		"arco":
			b.custom_minimum_size = Vector2(40, 40)
			st = round_box(Color("#0c2358"), Color("#a9c8ff"), 40, 3)
		"salotto":
			b.custom_minimum_size = Vector2(42, 50)
			st = round_box(Color("#3a2a1a"), Color("#b8892e"), 42, 4)
		_:
			b.custom_minimum_size = Vector2(58, 68)
			st = sbox(Color("#f4f1e8"), Color(0, 0, 0, 0), 0, 0, 4)
			st.content_margin_bottom = 14
			st.shadow_color = Color(0, 0, 0, 0.6)
			st.shadow_size = 5
			st.shadow_offset = Vector2(0, 4)
			b.pivot_offset = Vector2(29, 34)
			b.rotation_degrees = 7.0 if Game.sims.find(s) % 2 == 0 else -4.0
	for k in ["normal", "hover", "pressed"]:
		b.add_theme_stylebox_override(k, st)
	b.add_theme_constant_override("icon_max_width", int(b.custom_minimum_size.x) - 8)
	if tex:
		b.icon = tex
	else:
		b.text = s.sim_name.left(1)
	return b


# --- la mente che cede ------------------------------------------------------------

## decay: 0 finché la sanità mentale è sopra 40, 1 quando scende a 15.
static func apply_decay(h, skin: String, decay: float) -> void:
	for k in ["deck", "frame", "dial", "polaroid", "paper", "ticket"]:
		if h._art.has(k) and "decay" in h._art[k]:
			if absf(h._art[k].decay - decay) > 0.01:
				h._art[k].decay = decay
				h._art[k].queue_redraw()
	if h._art.has("scribble"):
		h._art["scribble"].decay = decay
	for m in [h._mood_bar, h._sanity_bar]:
		if m is HudArt.Meter:
			m.decay = decay
	for id in h._need_bars:
		if h._need_bars[id] is HudArt.Meter:
			h._need_bars[id].decay = decay
	if h._portrait and h._portrait.material:
		var mat: ShaderMaterial = h._portrait.material
		mat.set_shader_parameter("gray", decay if skin == "diario" else decay * 0.4)
		mat.set_shader_parameter("dark", decay * 0.25)
	match skin:
		"arco":
			var tint := Color.WHITE.lerp(Color(0.7, 0.95, 0.9), decay * 0.8)
			for b in h._mode_btns.values():
				b.modulate = tint
			if h._sanity_bar is HudArt.Meter:
				h._sanity_bar.set_color(Color("#b36ae0").lerp(Color("#ff3a6a"), decay))
			# i nomi dei bisogni si sfaldano, e uno chiede aiuto
			for id in h._need_labels:
				var l: Label = h._need_labels[id]
				var base: String = Lang.t(Catalog.NEEDS.filter(func(n): return n.id == id)[0].label)
				if decay > 0.5 and randf() < 0.02:
					l.text = h._corrupt(base) if randf() < 0.8 else Lang.t("aiuto")
				elif decay <= 0.5 or randf() < 0.01:
					l.text = base
		"salotto":
			if h._sanity_bar is HudArt.Meter:
				h._sanity_bar.set_color(Color("#8a3ac8").lerp(Color("#2a0a1a"), decay))
			h._money.add_theme_color_override("font_color", Color("#ff9a3a").lerp(Color("#ff2a1a"), clampf(decay * 2.0 - 0.6, 0.0, 1.0)))
		"diario":
			if decay > 0.85:
				h._clock.text = "03:00"
