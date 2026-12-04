class_name JobEventUi
extends CanvasLayer
## Finestra degli imprevisti del lavoro: racconto, due scelte (o le risposte del
## quiz), poi l'esito. Il gioco resta in pausa finché non si chiude.

var sim: Sim
var ev: Dictionary
var _col: VBoxContainer
var _prev_speed := 1


static func show_for(s: Sim, e: Dictionary) -> void:
	var ui := JobEventUi.new()
	ui.sim = s
	ui.ev = e
	s.get_tree().root.add_child(ui)


func _ready() -> void:
	layer = 21
	process_mode = Node.PROCESS_MODE_ALWAYS
	_prev_speed = Game.speed if Game.speed > 0 else 1
	Game.set_speed(0)
	Game.ui_hold += 1
	var root := Control.new()
	root.set_anchors_preset(Control.PRESET_FULL_RECT)
	root.theme = RetroUi.theme()
	add_child(root)
	var dim := ColorRect.new()
	dim.color = Color(0, 0, 0, 0.6)
	dim.set_anchors_preset(Control.PRESET_FULL_RECT)
	root.add_child(dim)
	var panel := PanelContainer.new()
	panel.set_anchors_preset(Control.PRESET_CENTER)
	panel.grow_horizontal = Control.GROW_DIRECTION_BOTH
	panel.grow_vertical = Control.GROW_DIRECTION_BOTH
	panel.custom_minimum_size = Vector2(760, 0)
	panel.add_theme_stylebox_override("panel", RetroUi.box(Color(0.03, 0.03, 0.04, 0.97), RetroUi.RED, 2))
	root.add_child(panel)
	_col = VBoxContainer.new()
	_col.add_theme_constant_override("separation", 12)
	panel.add_child(_col)
	_ask()
	Audio.ui("ui_click")


func _head() -> void:
	for c in _col.get_children():
		c.queue_free()
	var job: Dictionary = Catalog.JOBS[int(sim.job.career)]
	var h := RetroUi.label(Lang.t("Al lavoro") + " — %s, %s" % [sim.sim_name, Lang.t(job.levels[int(sim.job.level)]).to_lower()], 34, RetroUi.RED)
	_col.add_child(h)
	_col.add_child(HSeparator.new())


func _para(t: String, size: int = 28, col: Color = RetroUi.INK) -> void:
	var l := RetroUi.label(Lang.t(t), size, col)
	l.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	l.horizontal_alignment = HORIZONTAL_ALIGNMENT_LEFT
	l.custom_minimum_size.x = 720
	_col.add_child(l)


func _ask() -> void:
	_head()
	if ev.get("quiz", false):
		_para(ev.q)
		for i in ev.r.size():
			var idx: int = i
			_col.add_child(RetroUi.button("%s) %s" % [["A", "B", "C", "D"][i], Lang.t(ev.r[i])], func(): _answer(idx), 28))
		return
	_para(ev.t)
	var pct := int(round(LavoroEventi.chance(sim) * 100.0))
	_col.add_child(RetroUi.button(Lang.t(ev.a) + "  (%d%%)" % pct, func(): _risk(), 28))
	_col.add_child(RetroUi.button(Lang.t("Lascio perdere"), func(): _safe(), 28))


func _risk() -> void:
	var ok := randf() < LavoroEventi.chance(sim)
	var fx := LavoroEventi.apply(sim, ok, true)
	_outcome(ev.ok if ok else ev.ko, fx, ok)


func _safe() -> void:
	_outcome("Fai finta di niente e finisci il turno. Nessuno ci fa caso.", "", true)


func _answer(i: int) -> void:
	var ok: bool = i == int(ev.c)
	var fx := LavoroEventi.apply(sim, ok, false)
	_outcome("Risposta giusta! Il capo annuisce, colpito." if ok else "Risposta sbagliata. Il capo sospira e scrive qualcosa sul suo taccuino.", fx, ok)


func _outcome(t: String, fx: String, good: bool) -> void:
	_head()
	_para(t)
	if fx != "":
		_para("(" + fx + ")", 24, Color("#9be27a") if good else RetroUi.RED)
	SimLife.remember(sim, Lang.t(t), good)
	_col.add_child(RetroUi.button("OK", func(): _close(), 30))


func _close() -> void:
	Game.ui_hold = maxi(0, Game.ui_hold - 1)
	Game.set_speed(_prev_speed)
	queue_free()
