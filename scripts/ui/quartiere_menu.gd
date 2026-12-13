class_name QuartiereMenu
extends CanvasLayer
## Il menù principale come il quartiere del primo The Sims: l'isola coi suoi dieci
## lotti. Un clic su un lotto apre la sua scheda (Gioca, Sfratta, Trasloca qui);
## in basso i bottoni fissi: Nuova famiglia, Famiglie, Continua, Opzioni, Esci.

signal play_requested(lot_i: int)
signal new_family_requested
signal move_in_requested(bin_i: int, lot_i: int)
signal options_requested
signal quit_requested

var island: Isola
var _vp: SubViewport
var _view: SubViewportContainer
var _root: Control
var _panel: PanelContainer
var _panel_box: VBoxContainer
var _bin_panel: PanelContainer
var _bin_box: VBoxContainer
var _hint: Label
var _sub: Label
var _cont: Button
var _portraits: SimPortraits
var _hover := -1
var _sel := -1
var _bin_sel := -1          # famiglia scelta per il trasloco
var _drag := false
var open_bin_on_start := false
var select_bin_on_start := -1


func _ready() -> void:
	layer = 22
	_root = Control.new()
	_root.set_anchors_preset(Control.PRESET_FULL_RECT)
	_root.theme = UiTheme.build()
	add_child(_root)
	_view = SubViewportContainer.new()
	_view.set_anchors_preset(Control.PRESET_FULL_RECT)
	_view.stretch = true
	_root.add_child(_view)
	_vp = SubViewport.new()
	_vp.own_world_3d = true
	_vp.msaa_3d = Viewport.MSAA_2X
	_vp.physics_object_picking = false
	_view.add_child(_vp)
	island = Isola.new()
	_vp.add_child(island)
	_view.gui_input.connect(_on_view_input)
	_portraits = SimPortraits.new()
	add_child(_portraits)
	_portraits.ready_portrait.connect(func(_k, _t): _refresh_panels())
	_build_ui()
	refresh()
	Audio.play_music("res://assets/audio/musica/menu.ogg", 2.5)
	if open_bin_on_start:
		_bin_sel = select_bin_on_start
		_show_bin(true)


# --- interfaccia -------------------------------------------------------------------

func _build_ui() -> void:
	_hint = Label.new()
	_hint.text = "Clicca su un lotto per vedere chi ci abita"
	_hint.add_theme_font_size_override("font_size", 17)
	_hint.add_theme_color_override("font_color", Color.WHITE)
	var hp := PanelContainer.new()
	hp.add_theme_stylebox_override("panel", UiTheme.box(Color(0.04, 0.12, 0.33, 0.85), UiTheme.EDGE, 16, 2, 9))
	hp.add_child(_hint)
	hp.set_anchors_preset(Control.PRESET_CENTER_TOP)
	hp.grow_horizontal = Control.GROW_DIRECTION_BOTH
	hp.offset_top = 16
	hp.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_root.add_child(hp)

	# barra in basso
	var bar := PanelContainer.new()
	bar.add_theme_stylebox_override("panel", _bar_box())
	bar.set_anchors_preset(Control.PRESET_BOTTOM_WIDE)
	bar.offset_top = -112
	_root.add_child(bar)
	var row := HBoxContainer.new()
	row.add_theme_constant_override("separation", 22)
	row.alignment = BoxContainer.ALIGNMENT_CENTER
	bar.add_child(row)
	var title := VBoxContainer.new()
	title.add_theme_constant_override("separation", 0)
	title.custom_minimum_size.x = 250
	var t1 := _label("THE PEOPLE", 13, UiTheme.DIM)
	var t2 := _label(Vicinato.NAME, 28, Color.WHITE)
	_sub = _label("", 14, UiTheme.GOLD)
	for l in [t1, t2, _sub]:
		title.add_child(l)
	row.add_child(title)
	row.add_child(_round("des_amico", "Nuova famiglia", func(): new_family_requested.emit()))
	row.add_child(_round("scheda_relazioni", "Famiglie", func(): _show_bin(not _bin_panel.visible)))
	_cont = _round("modo_vivi", "Continua", func():
		var i := Vicinato.last_playable()
		if i >= 0:
			play_requested.emit(i))
	row.add_child(_cont)
	row.add_child(_round("menu", "Opzioni", func(): options_requested.emit()))
	row.add_child(_round("porta", "Esci", func(): quit_requested.emit()))
	var ver := _label("v%s" % Boot.current_version(), 12, UiTheme.DIM)
	ver.size_flags_vertical = Control.SIZE_SHRINK_END
	row.add_child(ver)

	_panel = _make_panel()
	_panel_box = _panel.get_child(0)
	_root.add_child(_panel)
	_bin_panel = _make_panel()
	_bin_box = _bin_panel.get_child(0)
	_bin_panel.position = Vector2(24, 70)
	_root.add_child(_bin_panel)


func _bar_box() -> StyleBoxFlat:
	var sb := UiTheme.box(UiTheme.PANEL, UiTheme.EDGE, 0, 3, 12)
	sb.corner_radius_top_left = 44
	sb.corner_radius_top_right = 44
	sb.border_width_bottom = 0
	return sb


func _make_panel() -> PanelContainer:
	var p := PanelContainer.new()
	p.add_theme_stylebox_override("panel", UiTheme.box(Color(0.03, 0.06, 0.38, 0.96), Color("#9ab4ff"), 10, 2, 16))
	p.custom_minimum_size.x = 360
	p.visible = false
	var v := VBoxContainer.new()
	v.add_theme_constant_override("separation", 8)
	p.add_child(v)
	return p


func _label(text: String, size: int, col: Color) -> Label:
	var l := Label.new()
	l.text = text
	l.add_theme_font_size_override("font_size", size)
	l.add_theme_color_override("font_color", col)
	return l


func _wrap(text: String, size: int, col: Color) -> Label:
	var l := _label(text, size, col)
	l.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	l.custom_minimum_size.x = 320
	return l


func _round(icon: String, text: String, cb: Callable) -> Button:
	var b := Button.new()
	b.text = text
	b.icon = load("res://assets/icone/%s.png" % icon)
	b.expand_icon = true
	b.add_theme_constant_override("icon_max_width", 34)
	b.icon_alignment = HORIZONTAL_ALIGNMENT_CENTER
	b.vertical_icon_alignment = VERTICAL_ALIGNMENT_TOP
	b.custom_minimum_size = Vector2(96, 84)
	b.focus_mode = Control.FOCUS_NONE
	b.add_theme_font_size_override("font_size", 14)
	b.add_theme_color_override("font_color", Color.WHITE)
	for st in ["normal", "hover", "pressed"]:
		b.add_theme_stylebox_override(st, UiTheme.box(UiTheme.BUTTON if st == "normal" else (UiTheme.BUTTON_HOVER if st == "hover" else UiTheme.BUTTON_ON), UiTheme.EDGE, 18, 2, 6))
	b.add_theme_stylebox_override("disabled", UiTheme.box(Color(0.2, 0.25, 0.4, 0.7), Color(0.4, 0.45, 0.6), 18, 2, 6))
	Audio.hook(b)
	b.pressed.connect(cb)
	return b


func _button(text: String, col: Color, cb: Callable, wide := true) -> Button:
	var b := Button.new()
	b.text = text
	b.focus_mode = Control.FOCUS_NONE
	b.custom_minimum_size = Vector2(0, 42)
	if wide:
		b.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	b.add_theme_font_size_override("font_size", 17)
	b.add_theme_color_override("font_color", Color.WHITE)
	b.add_theme_stylebox_override("normal", UiTheme.box(col, Color.WHITE.lerp(col, 0.5), 20, 2, 8))
	b.add_theme_stylebox_override("hover", UiTheme.box(col.lightened(0.15), Color.WHITE, 20, 2, 8))
	b.add_theme_stylebox_override("pressed", UiTheme.box(col.darkened(0.1), Color.WHITE, 20, 2, 8))
	b.add_theme_stylebox_override("disabled", UiTheme.box(Color(0.25, 0.28, 0.4), Color(0.45, 0.48, 0.6), 20, 2, 8))
	Audio.hook(b)
	b.pressed.connect(cb)
	return b


func _faces(members: Array, size: int = 56) -> HBoxContainer:
	var h := HBoxContainer.new()
	h.add_theme_constant_override("separation", 8)
	for m in members:
		var v := VBoxContainer.new()
		v.add_theme_constant_override("separation", 0)
		var pic := TextureRect.new()
		pic.custom_minimum_size = Vector2(size, size)
		pic.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
		pic.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_COVERED
		pic.material = HudArt.portrait_material(1.0)
		(pic.material as ShaderMaterial).set_shader_parameter("round", true)
		var lk = m.get("look", {})
		if lk is Dictionary and not lk.is_empty():
			pic.texture = _portraits.portrait(Sim.decode_look(lk))
		v.add_child(pic)
		if size >= 48:
			var n := _label(str(m.get("name", "")), 12, Color.WHITE)
			n.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
			v.add_child(n)
		h.add_child(v)
	return h


# --- stato ---------------------------------------------------------------------------

func refresh() -> void:
	var lots: Array = Vicinato.index().lots
	for l in lots:
		island.set_lot(int(l.id), l)
	var fam := lots.filter(func(l): return str(l.family) != "" and not bool(l.dead)).size()
	var sale := lots.filter(func(l): return str(l.family) == "").size()
	_sub.text = "%d famiglie · %d lotti in vendita" % [fam, sale]
	_cont.disabled = Vicinato.last_playable() < 0
	_refresh_panels()
	_update_highlights()


func _refresh_panels() -> void:
	if _panel.visible and _sel >= 0:
		_fill_lot_panel(_sel)
	if _bin_panel.visible:
		_fill_bin()


func _update_highlights() -> void:
	for i in Vicinato.LOTS:
		var col: Variant = null
		if _bin_sel >= 0 and _bin_sel < Vicinato.index().bin.size() and not Vicinato.occupied(i):
			col = Color("#5fe07a") if Vicinato.can_afford(Vicinato.index().bin[_bin_sel], i) else Color("#8a8f99")
		if i == _hover:
			col = Color("#fff6c8")
		if i == _sel:
			col = Color("#ffe066")
		island.highlight(i, col)


# --- scheda del lotto ------------------------------------------------------------------

func _select(i: int) -> void:
	_sel = i
	if i < 0:
		_panel.visible = false
	else:
		_fill_lot_panel(i)
		_panel.visible = true
		_place_panel.call_deferred()
	_update_highlights()


func _place_panel() -> void:
	if not _panel.visible or _sel < 0:
		return
	_panel.reset_size()
	var vs := _root.size
	var p := island.lot_screen_pos(_sel) * (vs / Vector2(_vp.size))
	var x := p.x + 40.0 if p.x < vs.x * 0.5 else p.x - _panel.size.x - 40.0
	_panel.position = Vector2(clampf(x, 12.0, vs.x - _panel.size.x - 12.0), clampf(p.y - _panel.size.y * 0.35, 60.0, vs.y - 120.0 - _panel.size.y))


func _clear(box: Control) -> void:
	for c in box.get_children():
		box.remove_child(c)
		c.queue_free()


func _fill_lot_panel(i: int) -> void:
	_clear(_panel_box)
	var l := Vicinato.lot(i)
	var fam := str(l.family)
	var head := HBoxContainer.new()
	var x := Button.new()
	x.text = "✕"
	x.focus_mode = Control.FOCUS_NONE
	x.pressed.connect(func(): _select(-1))
	if fam == "":
		var title := "Casa in vendita" if str(l.kind) != "vuoto" else "Lotto in vendita"
		var tl := _label(title, 22, Color.WHITE)
		tl.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		head.add_child(tl)
		head.add_child(_label(Game.format_money(int(l.price)), 20, UiTheme.GOLD))
		head.add_child(x)
		_panel_box.add_child(head)
		var desc := {"vuoto": "Un lotto vuoto, col prato e i picchetti: la casa si costruisce da zero.",
			"iniziale": "Una casetta arredata, pronta da abitare: cucina, bagno, letto, divano e TV.",
			"casa": "La casa di chi ci abitava prima, con i suoi mobili. Qualcuno dice che non se ne sono mai andati del tutto."}
		_panel_box.add_child(_wrap(desc.get(str(l.kind), ""), 14, Color("#dfe6ff")))
		var bin: Array = Vicinato.index().bin
		if _bin_sel >= 0 and _bin_sel < bin.size():
			var b: Dictionary = bin[_bin_sel]
			var ok := Vicinato.can_afford(b, i)
			_panel_box.add_child(_wrap("La famiglia %s ha %s." % [b.surname, Game.format_money(int(b.money))], 14, Color("#9fe8a0") if ok else Color("#ff9a8a")))
			var go := _button("Trasloca qui la famiglia %s" % b.surname, Color("#2fa84a"), func(): move_in_requested.emit(_bin_sel, i))
			go.disabled = not ok
			_panel_box.add_child(go)
		else:
			_panel_box.add_child(_wrap("Scegli una famiglia da «Famiglie» per farla traslocare qui, o creane una nuova.", 13, UiTheme.DIM))
		return
	var s: Dictionary = l.get("summary", {})
	var tl2 := _label("Famiglia %s" % fam, 22, Color.WHITE)
	tl2.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	head.add_child(tl2)
	if not bool(l.dead):
		head.add_child(_label(Game.format_money(int(s.get("money", 0))), 20, UiTheme.GOLD))
	head.add_child(x)
	_panel_box.add_child(head)
	if bool(l.dead):
		_panel_box.add_child(_wrap("Disabitata. Non è rimasto nessuno: in giardino ci sono solo le lapidi. Di notte, a volte, una finestra si accende lo stesso.", 14, Color("#cfcfd4")))
		_panel_box.add_child(_button("Sgombera il lotto", Color("#b8322e"), func(): _ask_evict(i)))
		return
	var members: Array = s.get("members", [])
	_panel_box.add_child(_faces(members))
	var lines: Array = ["Giorno %d" % int(s.get("day", 1))]
	for m in members:
		if str(m.get("job", "")) != "":
			lines.append("%s lavora come %s" % [m.name, str(m.job).to_lower()])
	lines.append("Valore della casa: %s" % Game.format_money(int(s.get("house", 0))))
	_panel_box.add_child(_wrap("\n".join(lines), 14, Color("#dfe6ff")))
	if str(s.get("date", "")) != "":
		_panel_box.add_child(_wrap("Ultimo salvataggio: %s" % _date(str(s.date)), 13, Color("#9fe8a0")))
	if bool(l.event):
		_panel_box.add_child(_wrap("In questa casa sta succedendo qualcosa. Le luci verdi si vedono dalla strada.", 13, Color("#8affb0")))
	elif float(s.get("dread", 0.0)) > 30.0:
		_panel_box.add_child(_wrap("Ultimamente in casa si sentono rumori di notte.", 13, Color("#ff9a8a")))
	var row := HBoxContainer.new()
	row.add_theme_constant_override("separation", 10)
	row.add_child(_button("Gioca", Color("#2fa84a"), func(): play_requested.emit(i)))
	var ev := _button("Sfratta", Color("#b8322e"), func(): _ask_evict(i), false)
	ev.custom_minimum_size.x = 120
	row.add_child(ev)
	_panel_box.add_child(row)


func _date(iso: String) -> String:
	# "2026-12-13T02:40:11" -> "13/12/2026, ore 02:40"
	var p := iso.split("T")
	if p.size() < 2:
		return iso
	var d := p[0].split("-")
	return "%s/%s/%s, ore %s" % [d[2], d[1], d[0], p[1].substr(0, 5)] if d.size() == 3 else iso


func _ask_evict(i: int) -> void:
	var l := Vicinato.lot(i)
	var s: Dictionary = l.get("summary", {})
	var house := maxi(Vicinato.MIN_HOUSE_PRICE, int(s.get("house", 0)))
	var furn := int(s.get("furniture", 0))
	var dead := bool(l.dead)
	var who := "la famiglia %s" % l.family
	var text := ("Nessuno abita più qui. Il lotto torna in vendita." if dead else
		"%s lascia il lotto e finisce tra le famiglie senza casa, con soldi, abilità, lavoro e ricordi. La casa vale %s." % [who.capitalize(), Game.format_money(house)])
	ChoiceUi.ask("Sgomberare il lotto?" if dead else "Sfrattare %s?" % who, text, [
		{"label": "Lascia la casa in vendita" + ("" if dead else " (+%s)" % Game.format_money(house)), "fn": func(): _do_evict(i, false)},
		{"label": "Demolisci" + ("" if dead else " (+%s)" % Game.format_money(furn)), "fn": func(): _do_evict(i, true)},
		{"label": "Annulla", "fn": func(): pass},
	], 2)


func _do_evict(i: int, demolish: bool) -> void:
	var fam := str(Vicinato.lot(i).family)
	var dead := bool(Vicinato.lot(i).dead)
	Vicinato.evict(i, demolish)
	_select(-1)
	refresh()
	if not dead:
		_bin_sel = -1
		_show_bin(true)
		_hint.text = "La famiglia %s ora è tra le famiglie senza casa." % fam


# --- famiglie senza casa ---------------------------------------------------------------

func _show_bin(on: bool) -> void:
	_bin_panel.visible = on
	if on:
		_fill_bin()
	else:
		_bin_sel = -1
		_hint.text = "Clicca su un lotto per vedere chi ci abita"
	_update_highlights()
	if _panel.visible:
		_fill_lot_panel(_sel)


func _fill_bin() -> void:
	_clear(_bin_box)
	var head := HBoxContainer.new()
	var t := _label("Famiglie senza casa", 22, Color.WHITE)
	t.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	head.add_child(t)
	var x := Button.new()
	x.text = "✕"
	x.focus_mode = Control.FOCUS_NONE
	x.pressed.connect(func(): _show_bin(false))
	head.add_child(x)
	_bin_box.add_child(head)
	var bin: Array = Vicinato.index().bin
	if bin.is_empty():
		_bin_box.add_child(_wrap("Nessuna famiglia senza casa. Crea una nuova famiglia, oppure sfratta qualcuno.", 14, UiTheme.DIM))
		return
	_bin_box.add_child(_wrap("Scegli una famiglia, poi clicca un lotto in vendita (in verde quelli che può permettersi).", 13, UiTheme.DIM))
	for k in bin.size():
		var b: Dictionary = bin[k]
		var on := k == _bin_sel
		var card := PanelContainer.new()
		card.add_theme_stylebox_override("panel", UiTheme.box(UiTheme.BUTTON_ON if on else UiTheme.PANEL_DARK, UiTheme.GOLD if on else Color(0, 0, 0, 0), 8, 2, 8))
		var h := HBoxContainer.new()
		h.add_theme_constant_override("separation", 10)
		card.add_child(h)
		var members: Array = []
		if not b.get("sims", []).is_empty():
			for sd in b.sims:
				members.append({"name": sd.get("name", ""), "look": sd.get("look", {})})
		else:
			members = b.get("family", [])
		h.add_child(_faces(members.slice(0, 4), 36))
		var v := VBoxContainer.new()
		v.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		v.add_child(_label("Famiglia %s%s" % [b.surname, " (nuova)" if b.get("new", false) else ""], 16, Color.WHITE))
		v.add_child(_label(Game.format_money(int(b.money)), 14, UiTheme.GOLD))
		h.add_child(v)
		var del := Button.new()
		del.text = "✕"
		del.tooltip_text = "Elimina la famiglia"
		del.focus_mode = Control.FOCUS_NONE
		del.pressed.connect(func():
			ChoiceUi.ask("Eliminare la famiglia %s?" % b.surname, "La famiglia sparisce per sempre, con i suoi soldi e i suoi ricordi.", [
				{"label": "Elimina", "fn": func():
					Vicinato.index().bin.erase(b)
					Vicinato.save_index()
					_bin_sel = -1
					refresh()},
				{"label": "Annulla", "fn": func(): pass}], 1))
		h.add_child(del)
		card.gui_input.connect(func(ev: InputEvent):
			if ev is InputEventMouseButton and ev.pressed and ev.button_index == MOUSE_BUTTON_LEFT:
				_bin_sel = -1 if _bin_sel == k else k
				_hint.text = "Clicca un lotto in vendita per la famiglia %s" % b.surname if _bin_sel >= 0 else "Clicca su un lotto per vedere chi ci abita"
				_fill_bin()
				_update_highlights()
				if _panel.visible:
					_fill_lot_panel(_sel))
		_bin_box.add_child(card)


# --- mouse sull'isola ------------------------------------------------------------------

func _on_view_input(ev: InputEvent) -> void:
	var scale := Vector2(_vp.size) / _view.size if _view.size.x > 0.0 else Vector2.ONE
	if ev is InputEventMouseMotion:
		if _drag:
			island.rotate_view(-ev.relative.x * 0.006)
			return
		var h := island.pick(ev.position * scale)
		if h != _hover:
			_hover = h
			_update_highlights()
			if h >= 0:
				Audio.sfx("ui_hover", -14.0)
	elif ev is InputEventMouseButton and ev.pressed:
		match ev.button_index:
			MOUSE_BUTTON_LEFT:
				var i := island.pick(ev.position * scale)
				_select(i)
				if i >= 0:
					Audio.sfx("ui_click", -6.0)
			MOUSE_BUTTON_WHEEL_UP:
				island.zoom(-8.0)
			MOUSE_BUTTON_WHEEL_DOWN:
				island.zoom(8.0)
			MOUSE_BUTTON_RIGHT, MOUSE_BUTTON_MIDDLE:
				_drag = true
	elif ev is InputEventMouseButton and not ev.pressed and ev.button_index in [MOUSE_BUTTON_RIGHT, MOUSE_BUTTON_MIDDLE]:
		_drag = false


func _unhandled_input(ev: InputEvent) -> void:
	if ev is InputEventKey and ev.pressed and not ev.echo:
		match ev.keycode:
			KEY_Q, KEY_LEFT:
				island.rotate_view(0.35)
			KEY_E, KEY_RIGHT:
				island.rotate_view(-0.35)
			KEY_ESCAPE:
				_select(-1)
