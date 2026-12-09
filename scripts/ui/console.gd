class_name GameConsole
extends CanvasLayer
## Console dei comandi (tasto \ o F12). Scrivi "aiuto" per l'elenco.

var main: Node   # scena principale (salvataggi, lotto, regista)
var _panel: PanelContainer
var _log: RichTextLabel
var _input: LineEdit
var _history: Array[String] = []
var _hist_i := -1

const EVENT_ALIASES := {
	"notte": "eternal_night", "notte_eterna": "eternal_night", "eternal_night": "eternal_night",
	"alieni": "alien_invasion", "invasione": "alien_invasion", "alien_invasion": "alien_invasion",
	"fantasma": "haunting", "infestata": "haunting", "haunting": "haunting",
	"sosia": "doppelganger", "doppelganger": "doppelganger",
	"mezzanotte": "mezzanotte", "orologio": "mezzanotte",
	"hacker": "hacker", "sicari": "hacker",
}

const HELP := [
	["aiuto", "questo elenco"],
	["soldi <n>", "aggiunge (o toglie, se negativo) simoleon"],
	["evento <notte|alieni|fantasma|sosia|mezzanotte|sicari>", "fa partire subito un episodio"],
	["sogno [variante] [nome]", "fa partire il sogno del magazzino (normale, blackout, allagato, nebbia, scaffali, fine)"],
	["fine_evento", "chiude l'episodio in corso"],
	["stranezza", "provoca una piccola stranezza"],
	["maledizioni", "le maledizioni e la loro fase"],
	["fase <evento> <0-5>", "porta una maledizione a quella fase"],
	["risolvi <evento>", "risolve una maledizione"],
	["ora <hh[:mm]>", "porta l'orologio a quell'ora (oggi o domani)"],
	["velocita <0-3>", "cambia la velocità del gioco"],
	["bisogni <0-100> [nome]", "imposta tutti i bisogni (di tutti o di un Sim)"],
	["lavoro <nome>", "trova un lavoro al Sim"],
	["uccidi <nome>", "il Sim muore"],
	["svela", "dice chi è il sosia"],
	["parla <frase> [nome]", "il Sim dice una frase (es. parla chat)"],
	["traduci <parola>", "significato di una parola in Popolese"],
	["pozzanghera / pulisci", "crea o toglie pozzanghere"],
	["salva / carica", "salvataggio rapido"],
	["aggiorna", "cerca subito una nuova versione su GitHub"],
	["versione", "versione in uso"],
	["pulisci_console", "svuota la console"],
]


func _ready() -> void:
	layer = 30
	visible = false
	var root := Control.new()
	root.set_anchors_preset(Control.PRESET_FULL_RECT)
	root.mouse_filter = Control.MOUSE_FILTER_IGNORE
	root.theme = RetroUi.theme()
	add_child(root)
	_panel = PanelContainer.new()
	_panel.set_anchors_preset(Control.PRESET_TOP_WIDE)
	_panel.custom_minimum_size.y = 380
	root.add_child(_panel)
	var col := VBoxContainer.new()
	_panel.add_child(col)
	_log = RichTextLabel.new()
	_log.bbcode_enabled = true
	_log.scroll_following = true
	_log.size_flags_vertical = Control.SIZE_EXPAND_FILL
	_log.add_theme_font_override("normal_font", RetroUi.font())
	_log.add_theme_font_override("bold_font", RetroUi.font())
	_log.add_theme_font_size_override("normal_font_size", 24)
	_log.add_theme_font_size_override("bold_font_size", 24)
	col.add_child(_log)
	_input = LineEdit.new()
	_input.placeholder_text = "comando... (aiuto)"
	_input.add_theme_font_size_override("font_size", 28)
	_input.text_submitted.connect(_on_submit)
	_input.gui_input.connect(_on_input_key)
	col.add_child(_input)
	print_line("[color=#b8322e]THE PEOPLE[/color] console. Scrivi [b]aiuto[/b].")


func is_open() -> bool:
	return visible


func toggle() -> void:
	visible = not visible
	if visible:
		_input.clear()
		_input.grab_focus.call_deferred()
	else:
		_input.release_focus()


func print_line(t: String) -> void:
	_log.append_text(t + "\n")


func _on_input_key(ev: InputEvent) -> void:
	if not (ev is InputEventKey and ev.pressed):
		return
	match ev.keycode:
		KEY_UP:
			if not _history.is_empty():
				_hist_i = clampi(_hist_i - 1 if _hist_i >= 0 else _history.size() - 1, 0, _history.size() - 1)
				_input.text = _history[_hist_i]
				_input.caret_column = _input.text.length()
			_input.accept_event()
		KEY_DOWN:
			if _hist_i >= 0:
				_hist_i += 1
				_input.text = _history[_hist_i] if _hist_i < _history.size() else ""
				if _hist_i >= _history.size():
					_hist_i = -1
			_input.accept_event()
		KEY_ESCAPE, KEY_QUOTELEFT, KEY_BACKSLASH, KEY_F12:
			toggle()
			_input.accept_event()


func _on_submit(text: String) -> void:
	_input.clear()
	text = text.strip_edges()
	if text == "":
		return
	_history.append(text)
	_hist_i = -1
	print_line("[color=#7d786c]> %s[/color]" % text)
	print_line(run(text))


## Esegue un comando e restituisce il testo di risposta.
func run(text: String) -> String:
	var parts := text.split(" ", false)
	var cmd := parts[0].to_lower()
	var args := parts.slice(1)
	var d: HorrorDirector = Game.director
	match cmd:
		"aiuto", "help":
			var out := ""
			for h in HELP:
				out += "[b]%s[/b] — %s\n" % h
			return out
		"soldi", "money":
			var n := int(args[0]) if args.size() > 0 else 1000
			Game.earn(n)
			return "Saldo: %s" % Game.format_money(Game.money)
		"evento":
			if args.is_empty():
				return "Quale? notte, alieni, fantasma, sosia"
			var id: String = EVENT_ALIASES.get(args[0].to_lower(), "")
			if id == "":
				return "Evento sconosciuto: %s" % args[0]
			if d.active:
				return "C'è già un evento in corso (%s). Usa fine_evento." % d.active.title
			d.start_event(id, -1.0, true)
			return "Evento avviato: %s" % (d.active.title if d.active else id)
		"sogno":
			var who: Array = _sims(args.slice(1)) if args.size() > 1 else Game.sims.filter(func(x): return not x.npc and not x.is_fake and not x.dead)
			if who.is_empty():
				return "Nessun Sim per sognare."
			var v: String = args[0].to_lower() if args.size() > 0 else ""
			if v != "" and not v in Sogno.VARIANTS:
				return "Varianti: %s" % ", ".join(Sogno.VARIANTS)
			if not main.start_dream(who[0], v):
				return "Adesso non si può sognare."
			return "Buon sogno."
		"fine_evento":
			if d.active == null:
				return "Nessun evento in corso."
			var t: String = d.active.title
			d.end_event()
			return "Evento chiuso: %s" % t
		"stranezza":
			d.minor_event()
			return "Fatto."
		"maledizioni", "tensione":
			var out: Array = []
			for k in Maledizioni.ARCS:
				out.append("%s: fase %d (%.0f)%s" % [Lang.t(Maledizioni.ARCS[k].nome), d.mal.phase(k), d.mal.level(k), " [ferma]" if d.mal.frozen(k) else ""])
			return "\n".join(out)
		"fase":
			if args.size() < 2:
				return "Uso: fase <evento> <0-5>"
			var fid: String = EVENT_ALIASES.get(args[0].to_lower(), "")
			if fid == "":
				return "Evento sconosciuto: %s" % args[0]
			d.mal.set_phase(fid, int(args[1]))
			d._sync_phases()
			return "%s: fase %d" % [Lang.t(Maledizioni.ARCS[fid].nome), d.mal.phase(fid)]
		"risolvi":
			var rid: String = EVENT_ALIASES.get(args[0].to_lower(), "") if not args.is_empty() else ""
			if rid == "":
				return "Quale? notte, alieni, fantasma, sosia, mezzanotte, hacker"
			d.resolve(rid, "")
			return "Risolto: %s" % Lang.t(Maledizioni.ARCS[rid].nome)
		"ora":
			if args.is_empty():
				return Game.clock_text()
			var hm := args[0].split(":")
			var target := int(hm[0]) * 60.0 + (int(hm[1]) if hm.size() > 1 else 0)
			var day_start := Game.day() * 1440.0
			var t := day_start + target
			if t <= Game.minutes:
				t += 1440.0
			main.fast_forward(t - Game.minutes)
			return "Ora: %s" % Game.clock_text()
		"velocita":
			Game.set_speed(int(args[0]) if args.size() > 0 else 1)
			return "Velocità: %d" % Game.speed
		"bisogni":
			var v := clampf(float(args[0]) if args.size() > 0 else 100.0, 0.0, 100.0)
			for s in _sims(args.slice(1)):
				for k in s.needs:
					s.needs[k] = v
			return "Bisogni a %.0f." % v
		"dio":
			for s in Game.sims:
				for k in s.needs:
					s.needs[k] = 100.0
			return "Tutti i bisogni al massimo."
		"lavoro":
			for s in _sims(args):
				s.find_job()
			return "Fatto."
		"uccidi":
			if args.is_empty():
				return "Chi? Scrivi il nome."
			var victims := _sims(args)
			if victims.is_empty():
				return "Nessun Sim con quel nome."
			for s in victims:
				s.die("è morto. Qualcuno ha scritto un comando.")
			return "Fatto."
		"svela":
			var fakes := Game.sims.filter(func(s): return s.is_fake)
			if Game.director and Game.director.active is EventDoppelganger and is_instance_valid(Game.director.active.fake):
				fakes = [Game.director.active.fake]
			if fakes.is_empty():
				return "Nessun sosia. Per ora."
			return "Il sosia è %s, in posizione %s." % [fakes[0].sim_name, str(fakes[0].cell)]
		"parla":
			if args.is_empty():
				return "Chiavi: " + ", ".join(PackedStringArray(Lingua.data().frasi.keys()))
			var who := _sims(args.slice(1))
			if who.is_empty() and Game.selected_sim:
				who = [Game.selected_sim]
			for s in who:
				s.speak(args[0], 10.0)
			return "Fatto." if Lingua.has_phrase(args[0]) else "Frase sconosciuta."
		"traduci":
			if args.is_empty():
				return "Quale parola?"
			var m := Lingua.meaning(args[0].to_lower())
			return "%s = %s" % [args[0], m] if m != "" else "Parola sconosciuta in Popolese."
		"pozzanghera":
			var s: Sim = Game.selected_sim
			if s:
				main.lot.add_puddle(s.cell)
			return "Che schifo."
		"pulisci":
			for c in main.lot.puddles.keys():
				main.lot.remove_puddle(c)
			return "Pavimento pulito."
		"salva":
			main.save_game()
			return "Salvato."
		"carica":
			main.load_game()
			return "Caricato."
		"aggiorna":
			main.updater.check(true)
			return "Controllo gli aggiornamenti..."
		"versione":
			return "The People %s (base %s)" % [Boot.current_version(), Boot.base_version]
		"pulisci_console", "clear":
			_log.clear()
			return ""
	return "Comando sconosciuto: %s (scrivi aiuto)" % cmd


func _sims(names: Array) -> Array:
	if names.is_empty():
		return Game.sims.duplicate()
	var n := " ".join(PackedStringArray(names)).to_lower()
	return Game.sims.filter(func(s): return s.sim_name.to_lower() == n)
