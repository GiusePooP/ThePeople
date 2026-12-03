class_name NewspaperUi
extends CanvasLayer
## La pagina del giornale di quartiere. Notizie buffe e strane, annunci,
## oroscopo, necrologi della famiglia e, a volte, quello che è successo
## l'ultima volta che il cielo è diventato verde. Il gioco resta in pausa
## mentre lo si legge.

const PAPER := Color("#ece4cc")
const INK := Color("#2a2520")
const FADED := Color("#6b6152")

const EVENT_NEWS := {
	"alien_invasion": [
		["LUCI VERDI SOPRA IL QUARTIERE: «ERANO PALLONI SONDA» DICE IL COMUNE",
			"Decine di segnalazioni di un ronzio e di un faro verde che spazzava i giardini. Il comune parla di palloni sonda. Il signor Tonino, 71 anni, sostiene di aver «perso tre ore» e di avere un segno sul collo."],
		["RAPIMENTI? «NON DITE SCIOCCHEZZE»",
			"Il commissario invita alla calma dopo le voci di persone sparite nella notte. «La gente si allontana da casa per mille motivi», ha dichiarato, senza guardare il cielo."],
	],
	"haunting": [
		["DONNA IN BIANCO ALLE FINESTRE: IL PARROCO INVITA ALLA CALMA",
			"Più residenti giurano di aver visto una donna pallida, scalza, con i capelli davanti al viso, attraversare un muro. Don Peppino ricorda che una preghiera non ha mai fatto male a nessuno."],
		["FREDDO IMPROVVISO IN UNA SOLA CASA: I TECNICI NON TROVANO GUASTI",
			"Termosifoni accesi, finestre chiuse, eppure il termometro segnava quattro gradi. I vicini hanno sentito lamenti fino all'alba. «Sarà il vento», ha detto qualcuno, che però abita lontano."],
	],
	"eternal_night": [
		["L'ALBA IN RITARDO DI TRE ORE: GLI ESPERTI NON SANNO SPIEGARLO",
			"Gli orologi impazziti, il cielo nero fino a metà mattina. All'osservatorio parlano di «fenomeno atmosferico raro». Nessuno ha voluto commentare le impronte nell'erba, tutte rivolte verso le case."],
		["FIGURE SCURE NEI GIARDINI: «STAVANO FERME, MA SOLO QUANDO LE GUARDAVO»",
			"Il racconto di una pensionata che non dorme da due giorni. Il consiglio comunale valuta nuovi lampioni. «Le luci accese aiutano», ha detto, senza sapere quanto avesse ragione."],
	],
	"doppelganger": [
		["«MIO MARITO È TORNATO, MA NON È LUI»: DENUNCIA SENZA SEGUITO",
			"Una donna del quartiere sostiene che il marito «non sbatte le palpebre» e «parla al contrario». Gli agenti hanno trovato l'uomo in perfetta salute, sorridente. Molto sorridente."],
		["QUALCUNO BUSSA DI NOTTE IMITANDO LE VOCI: NON APRITE",
			"Più famiglie raccontano di una voce identica a quella di un parente che chiedeva di entrare. Il parente, però, era in casa. Il consiglio della polizia: non aprite. Mai."],
	],
}
## Quando il mondo comincia a crollare (Game.society() scende).
const DECLINE := [
	["SIRENE TUTTA LA NOTTE: «NESSUN MOTIVO DI ALLARME»", "Il sindaco invita a restare in casa dopo il tramonto «per semplice prudenza». Non ha voluto rispondere alle domande sui camion militari visti sulla provinciale."],
	["CHIUSE LE SCUOLE E IL MERCATO: «SOLO PER QUALCHE GIORNO»", "Il comune parla di una misura temporanea. I negozi del centro hanno abbassato le serrande senza appendere cartelli."],
	["I TELEFONI SQUILLANO A VUOTO: GUASTO O ALTRO?", "Sempre più famiglie non riescono a contattare parenti e vicini. La compagnia telefonica assicura che le linee funzionano. Le linee funzionano."],
	["COPRIFUOCO DALLE 20: CHI ESCE LO FA A PROPRIO RISCHIO", "L'ordinanza è stata affissa nella notte. Nessuno ha visto chi l'ha attaccata ai pali. In fondo al foglio, a penna: «non aprite a nessuno»."],
	["ULTIMA EDIZIONE?", "La redazione è rimasta in tre. Stampiamo finché c'è carta. Se state leggendo, chiudete bene la porta e accendete tutte le luci."],
]
const WEIRD := [
	["GATTO ELETTO RAPPRESENTANTE DI CONDOMINIO", "Ha vinto con il 63% dei voti. «Ha più buon senso di tutti noi», commenta un inquilino. Primo provvedimento: abolire il lunedì."],
	["SAGRA DEL PAESE: RECORD DI SCONTRINI IN UN'ORA", "Merito delle nuove casse automatiche, dicono gli organizzatori. Le code per la porchetta sono durate meno della porchetta stessa."],
	["IL CAMPANILE SUONA TREDICI VOLTE", "Il sacrestano giura di non essere stato lui. Le campane, interrogate, non hanno risposto."],
	["PIOGGIA DI RANE? NO, ERANO CALZINI", "Un furgone della lavanderia ha perso il portellone sulla provinciale. Ritrovati 412 calzini spaiati. Nessuna coppia."],
	["NUOVA PAROLA POPOLESE: SIGNIFICA «TOSTAPANE TRISTE»", "L'accademia della lingua l'ha approvata dopo tre ore di dibattito. Si pronuncia come uno starnuto educato."],
	["UOMO PARLA CON I PICCIONI: «MI HANNO DETTO DI NON FIDARMI DEL GIOVEDÌ»", "Il signor Cosimo li nutre da trent'anni. Sostiene che i piccioni sappiano cose. Oggi è giovedì?"],
	["CONCORSO GIARDINI: VINCE UN PRATO «TROPPO VERDE»", "La giuria è rimasta colpita dal colore innaturale dell'erba. Il proprietario non ricorda di averla mai seminata."],
	["SCOMPARSO IL NANO DA GIARDINO DELLA SIGNORA RITA", "Ricomparso tre giorni dopo con un'abbronzatura e una cartolina da Rimini. Si indaga."],
	["IL PULMINO DEL LAVORO ARRIVA IN ANTICIPO: SCONCERTO IN CITTÀ", "Per la prima volta nella storia, l'autista è arrivato alle 7:58. «Non succederà più», ha promesso."],
	["ASTA BENEFICA: VENDUTA UNA SEDIA «CHE DONDOLA DA SOLA»", "Acquistata per 3 simoleon dall'unico offerente. La sedia è stata restituita il giorno dopo, senza spiegazioni."],
	["RECORD DI ZUCCHINE: 2 METRI E 14", "Il coltivatore, il signor Vito, rifiuta di dire cosa ci mette nell'acqua. «È un segreto di famiglia», dice, con lo sguardo assente."],
]
const ADS := [
	"VENDESI divano a due posti, quasi nuovo. Il cuscino sinistro è sempre caldo. Chiedere di Ornella.",
	"CERCASI baby-sitter per le notti di luna piena. Ben pagato. Non fare domande.",
	"REGALO specchio da terra. Funziona benissimo. A volte troppo.",
	"LEZIONI di Popolese per principianti. Impara a dire «aiuto» in tre modi diversi.",
	"AFFITTASI casa con giardino. Silenziosa. Vicini tranquilli. Nessun vicino, a dire il vero.",
	"SMARRITO cane nero, rispondeva al nome di Fido. Se lo trovate e vi parla, non rispondete.",
	"OFFRO riparazioni di piccoli elettrodomestici. Radio che captano frequenze vuote: gratis.",
	"VENDO telescopio, usato una sola volta. Mai più.",
]
const CREEPY_ADS := [
	"CERCASI la persona che bussa alle tre. Vogliamo solo parlare. Da lontano.",
	"A CHI HA PRESO IN PRESTITO LA MIA FACCIA: per favore riportala. Non è la stessa senza.",
	"NON GUARDATE FUORI STANOTTE. Pubblicità offerta da: un amico.",
	"Se state leggendo questo annuncio, siete ancora in tempo.",
]
const HOROSCOPE := [
	"Ariete: giornata ideale per cucinare. Evitate i coltelli dopo mezzanotte.",
	"Toro: qualcuno pensa a voi. Molto. Troppo.",
	"Gemelli: incontrerete qualcuno identico a voi. Non salutatelo.",
	"Cancro: le bollette arrivano, i soldi no. Coraggio.",
	"Leone: il vostro carisma è alle stelle. Anche le stelle vi guardano.",
	"Vergine: fate le pulizie. Sotto il letto, soprattutto.",
	"Bilancia: un vicino passerà a salutare. Offritegli un caffè, non la vostra anima.",
	"Scorpione: il telefono squillerà. Se non c'è nessuno, riattaccate subito.",
	"Sagittario: la fortuna è dalla vostra. Fino alle 3.",
	"Capricorno: lavorate sodo, la promozione è vicina. Studiate.",
	"Acquario: le luci tremolano? È solo la corrente. Probabilmente.",
	"Pesci: giornata tranquilla. Godetevela.",
]

var _panel: PanelContainer
var _body: VBoxContainer
var _prev_speed := 1
var _stain: TextureRect


func _ready() -> void:
	layer = 19
	process_mode = Node.PROCESS_MODE_ALWAYS
	var dim := ColorRect.new()
	dim.color = Color(0, 0, 0, 0.55)
	dim.set_anchors_preset(Control.PRESET_FULL_RECT)
	dim.gui_input.connect(func(ev):
		if ev is InputEventMouseButton and ev.pressed:
			close())
	add_child(dim)
	_panel = PanelContainer.new()
	var st := StyleBoxFlat.new()
	st.bg_color = PAPER
	st.border_color = Color("#b9ad8a")
	st.set_border_width_all(2)
	st.set_content_margin_all(26)
	st.shadow_color = Color(0, 0, 0, 0.5)
	st.shadow_size = 18
	_panel.add_theme_stylebox_override("panel", st)
	_panel.set_anchors_preset(Control.PRESET_CENTER)
	_panel.grow_horizontal = Control.GROW_DIRECTION_BOTH
	_panel.grow_vertical = Control.GROW_DIRECTION_BOTH
	_panel.custom_minimum_size = Vector2(880, 0)    # l'altezza si adatta al contenuto
	add_child(_panel)
	_stain = TextureRect.new()
	_stain.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_stain.stretch_mode = TextureRect.STRETCH_SCALE
	_stain.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	_panel.add_child(_stain)
	_body = VBoxContainer.new()
	_body.add_theme_constant_override("separation", 6)
	_panel.add_child(_body)
	_panel.move_child(_stain, 0)
	visible = false


func is_open() -> bool:
	return visible


func open_for(sim, director) -> void:
	_fill(sim, director)
	_prev_speed = Game.speed if Game.speed > 0 else 1
	Game.set_speed(0)
	visible = true
	_panel.reset_size()
	await get_tree().process_frame
	_panel.reset_size()
	_panel.position = (_panel.get_viewport_rect().size - _panel.size) * 0.5
	_panel.pivot_offset = _panel.size * 0.5
	_panel.scale = Vector2(0.92, 0.92)
	var tw := _panel.create_tween()
	tw.tween_property(_panel, "scale", Vector2.ONE, 0.18).set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)
	Audio.ui("ui_click")


func close() -> void:
	if not visible:
		return
	visible = false
	Game.set_speed(_prev_speed)


func _unhandled_input(event: InputEvent) -> void:
	if visible and event is InputEventKey and event.pressed and event.keycode == KEY_ESCAPE:
		close()
		get_viewport().set_input_as_handled()


# --- contenuto ---------------------------------------------------------------

const FILLER := [
	"I testimoni raccontano versioni diverse, ma tutti concordano su un dettaglio: è successo di notte.",
	"La redazione ha provato a contattare le autorità, che hanno promesso di richiamare.",
	"Chi sa qualcosa è pregato di scrivere al giornale. Le lettere anonime vengono lette lo stesso.",
	"In paese non si parla d'altro, soprattutto a bassa voce.",
	"Il bar della piazza ha già inventato un panino in onore della notizia.",
]


func _fill(sim, director) -> void:
	for c in _body.get_children():
		c.queue_free()
	var rng := RandomNumberGenerator.new()
	rng.seed = Game.day() * 7919 + 13
	var soc := Game.society()
	_paper_look(soc, rng)
	var day_name: String = Game.DAY_NAMES[Game.day() % 7]
	# testata
	_text("LA GAZZETTA DEL POPOLO", 42, INK, HORIZONTAL_ALIGNMENT_CENTER)
	_rule(3)
	_text("Notizie dal quartiere   ·   Anno I, numero %d   ·   Giorno %d, %s   ·   Prezzo: 1 simoleon" % [Game.day() + 1, Game.day() + 1, day_name], 12, FADED, HORIZONTAL_ALIGNMENT_CENTER)
	_rule(1)
	# notizia principale: l'ultimo evento, se recente; altrimenti una stranezza
	var main: Array
	var last: String = director.last_event if director else ""
	var recent: bool = director != null and last != "" and Game.minutes - director.last_event_at < 3.5 * 1440.0
	if soc < 0.8 and rng.randf() < 0.75:
		var k := clampi(int((1.0 - soc) * DECLINE.size()), 0, DECLINE.size() - 1)
		main = DECLINE[mini(k, DECLINE.size() - 1)]
	elif recent and EVENT_NEWS.has(last):
		main = EVENT_NEWS[last][rng.randi() % EVENT_NEWS[last].size()]
	else:
		main = WEIRD[rng.randi() % WEIRD.size()]
	_text(main[0], 28, INK, HORIZONTAL_ALIGNMENT_CENTER)
	_text(main[1], 15, INK, HORIZONTAL_ALIGNMENT_CENTER, null, true)
	_text(FILLER[rng.randi() % FILLER.size()] + " " + FILLER[(rng.randi() + 2) % FILLER.size()], 13, INK, HORIZONTAL_ALIGNMENT_LEFT)
	_rule(1)
	var cols := HBoxContainer.new()
	cols.add_theme_constant_override("separation", 12)
	_body.add_child(cols)
	var left := _col(cols)
	_vline(cols)
	var mid := _col(cols)
	_vline(cols)
	var right := _col(cols)
	# colonna sinistra: notizie brevi (e a volte una "foto")
	if rng.randf() < 0.6:
		_photo(left, rng, soc)
	var used := [main[0]]
	var shorts := 2 if soc > 0.4 else 1
	for i in shorts:
		var w: Array = WEIRD[rng.randi() % WEIRD.size()]
		if used.has(w[0]):
			continue
		used.append(w[0])
		_text(w[0], 15, INK, HORIZONTAL_ALIGNMENT_LEFT, left)
		_text(w[1], 12, INK, HORIZONTAL_ALIGNMENT_LEFT, left)
	# colonna centrale: annunci e lavoro
	_heading("Piccoli annunci", mid)
	var dread: float = director.dread if director else 0.0
	for i in (3 if soc > 0.4 else 2):
		var pool: Array = CREEPY_ADS if (dread > 35.0 or soc < 0.5) and rng.randf() < 0.4 else ADS
		_text("· " + pool[rng.randi() % pool.size()], 12, INK, HORIZONTAL_ALIGNMENT_LEFT, mid)
	if soc > 0.3:
		_heading("Offerte di lavoro", mid)
		for j in 2:
			var job: Dictionary = Catalog.JOBS[(Game.day() + j) % Catalog.JOBS.size()]
			_text("· %s: cercasi %s, %s al giorno. Serve: %s." % [job.career, job.levels[0].to_lower(), Game.format_money(job.pay[0]), SimLife.skill_label(job.skill)], 12, INK, HORIZONTAL_ALIGNMENT_LEFT, mid)
		_text("(Raccogli il giornale e scegli «Cerca lavoro».)", 11, FADED, HORIZONTAL_ALIGNMENT_LEFT, mid)
	# colonna destra: oroscopo, meteo, necrologi
	_heading("Oroscopo", right)
	for i in 2:
		_text(HOROSCOPE[rng.randi() % HOROSCOPE.size()], 12, INK, HORIZONTAL_ALIGNMENT_LEFT, right)
	_heading("Meteo", right)
	_text(Meteo.forecast_text() if Game.weather else "Sereno.", 12, INK, HORIZONTAL_ALIGNMENT_LEFT, right)
	var dead: Array = []
	if sim and sim.lot:
		for f in sim.lot.furniture:
			if f.def_id == "lapide" and f.label_text != "":
				dead.append(f.label_text.replace("R.I.P.\n", ""))
	for e in Game.neighbors:
		if e.get("dead", false):
			dead.append(e.name)
	# col declino i necrologi si allungano: anche gente che nessuno conosceva
	var strangers := int((1.0 - soc) * 6.0)
	var names := ["Ines Caputo", "Mario Fanelli", "la famiglia Russo, tutta", "Don Peppino", "il signor Cosimo", "Rita De Luca", "un bambino senza nome"]
	for i in strangers:
		dead.append(names[(rng.randi() + i) % names.size()])
	if not dead.is_empty():
		_heading("Necrologi", right)
		for g in dead:
			_text("† %s. La famiglia ringrazia. Qualcuno, di notte, lo chiama ancora per nome." % g if dead.size() < 4 else "† %s." % g, 12, INK, HORIZONTAL_ALIGNMENT_LEFT, right)
	_rule(1)
	_text("Clicca fuori dalla pagina o premi Esc per chiudere.", 11, FADED, HORIZONTAL_ALIGNMENT_CENTER)


## Carta: più gialla e macchiata col declino.
func _paper_look(soc: float, rng: RandomNumberGenerator) -> void:
	var st: StyleBoxFlat = _panel.get_theme_stylebox("panel")
	st.bg_color = PAPER.lerp(Color("#d9c99a"), (1.0 - soc) * 0.7)
	var img := Image.create(110, 80, false, Image.FORMAT_RGBA8)
	img.fill(Color(0, 0, 0, 0))
	var n := 4 + int((1.0 - soc) * 14.0)
	for k in n:
		var c := Vector2(rng.randf_range(0, 110), rng.randf_range(0, 80))
		var r := rng.randf_range(2.0, 6.0 + (1.0 - soc) * 8.0)
		var col := Color("#8a6a3a") if rng.randf() < 0.8 else Color("#5a2a1a")
		for y in range(int(c.y - r), int(c.y + r) + 1):
			for x in range(int(c.x - r), int(c.x + r) + 1):
				if x >= 0 and y >= 0 and x < 110 and y < 80 and Vector2(x, y).distance_to(c) < r * rng.randf_range(0.7, 1.0):
					img.set_pixel(x, y, Color(col, 0.08 + (1.0 - soc) * 0.1))
	_stain.texture = ImageTexture.create_from_image(img)


func _heading(t: String, parent: Control) -> void:
	_text(t.to_upper(), 14, INK, HORIZONTAL_ALIGNMENT_LEFT, parent)
	var r := ColorRect.new()
	r.color = INK
	r.custom_minimum_size = Vector2(0, 1)
	parent.add_child(r)


func _vline(parent: Control) -> void:
	var r := ColorRect.new()
	r.color = Color(INK, 0.6)
	r.custom_minimum_size = Vector2(1, 0)
	parent.add_child(r)


## "Foto" in bianco e nero a pixel: una casa del quartiere, a volte con qualcuno sullo sfondo.
func _photo(parent: Control, rng: RandomNumberGenerator, soc: float) -> void:
	var w := 64
	var h := 40
	var img := Image.create(w, h, false, Image.FORMAT_RGBA8)
	for y in h:
		for x in w:
			var g := 0.75 - float(y) / h * 0.3 + rng.randf_range(-0.06, 0.06)
			img.set_pixel(x, y, Color(g, g, g))
	var hx := rng.randi_range(8, 30)
	for y in range(18, h):
		for x in range(hx, hx + 24):
			img.set_pixel(x, y, Color(0.3, 0.3, 0.3) if not ((x - hx) % 7 < 3 and y > 22 and y < 30) else Color(0.85, 0.85, 0.8))
	for k in 12:
		for x in range(hx - 2 + k, hx + 26 - k):
			img.set_pixel(clampi(x, 0, w - 1), 18 - k, Color(0.2, 0.2, 0.2))
	if soc < 0.8 or rng.randf() < 0.3:
		var fx := rng.randi_range(44, 58)
		for y in range(20, 34):
			img.set_pixel(fx, y, Color(0.05, 0.05, 0.05))
			img.set_pixel(fx + 1, y, Color(0.05, 0.05, 0.05))
		for y in range(16, 20):
			for x in range(fx - 1, fx + 3):
				img.set_pixel(x, y, Color(0.05, 0.05, 0.05))
	var tr := TextureRect.new()
	tr.texture = ImageTexture.create_from_image(img)
	tr.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	tr.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
	tr.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	tr.custom_minimum_size = Vector2(250, 150)
	parent.add_child(tr)
	_text("Il quartiere visto dalla collina. (Foto della redazione)", 10, FADED, HORIZONTAL_ALIGNMENT_LEFT, parent, true)


func _col(parent: Control) -> VBoxContainer:
	var v := VBoxContainer.new()
	v.custom_minimum_size.x = 268
	v.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	v.add_theme_constant_override("separation", 4)
	parent.add_child(v)
	return v


func _text(t: String, size: int, color: Color, align := HORIZONTAL_ALIGNMENT_LEFT, parent: Control = null, italic := false) -> void:
	var l := Label.new()
	l.text = Lang.t(t)
	l.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	l.horizontal_alignment = align
	l.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	l.add_theme_font_size_override("font_size", size)
	l.add_theme_color_override("font_color", color)
	l.custom_minimum_size.x = 240 if parent else 820
	var f := SystemFont.new()
	f.font_names = PackedStringArray(["Georgia", "Times New Roman", "DejaVu Serif", "Liberation Serif", "Noto Serif", "serif"])
	f.font_weight = 700 if size >= 14 and not italic else 400
	f.font_italic = italic
	l.add_theme_font_override("font", f)
	(parent if parent else _body).add_child(l)


func _rule(thick: int) -> void:
	var r := ColorRect.new()
	r.color = INK
	r.custom_minimum_size = Vector2(820, thick)
	_body.add_child(r)
