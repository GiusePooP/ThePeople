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
	_panel.custom_minimum_size = Vector2(860, 600)
	_panel.rotation = -0.012
	add_child(_panel)
	_body = VBoxContainer.new()
	_body.add_theme_constant_override("separation", 6)
	_panel.add_child(_body)
	visible = false


func is_open() -> bool:
	return visible


func open_for(sim, director) -> void:
	_fill(sim, director)
	_prev_speed = Game.speed if Game.speed > 0 else 1
	Game.set_speed(0)
	visible = true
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

func _fill(sim, director) -> void:
	for c in _body.get_children():
		c.queue_free()
	var rng := RandomNumberGenerator.new()
	rng.seed = Game.day() * 7919 + 13
	var day_name: String = Game.DAY_NAMES[Game.day() % 7]
	_text("LA GAZZETTA DEL POPOLO", 40, INK, HORIZONTAL_ALIGNMENT_CENTER)
	_text("Notizie dal quartiere  ·  Giorno %d, %s  ·  Prezzo: 1 simoleon" % [Game.day() + 1, day_name], 13, FADED, HORIZONTAL_ALIGNMENT_CENTER)
	_rule(3)
	# notizia principale: l'ultimo evento, se recente; altrimenti una stranezza
	var main: Array
	var last: String = director.last_event if director else ""
	var recent: bool = director != null and last != "" and Game.minutes - director.last_event_at < 3.5 * 1440.0
	var soc := Game.society()
	if soc < 0.8 and rng.randf() < 0.75:
		var k := clampi(int((1.0 - soc) * DECLINE.size()), 0, DECLINE.size() - 1)
		main = DECLINE[mini(k, DECLINE.size() - 1)]
	elif recent and EVENT_NEWS.has(last):
		main = EVENT_NEWS[last][rng.randi() % EVENT_NEWS[last].size()]
	else:
		main = WEIRD[rng.randi() % WEIRD.size()]
	_text(main[0], 26, INK)
	_text(main[1], 15, INK)
	_rule(1)
	var cols := HBoxContainer.new()
	cols.add_theme_constant_override("separation", 22)
	_body.add_child(cols)
	var left := _col(cols)
	var mid := _col(cols)
	var right := _col(cols)
	# colonna sinistra: due notizie brevi
	var used := [main[0]]
	for i in 2:
		var w: Array = WEIRD[rng.randi() % WEIRD.size()]
		if used.has(w[0]):
			continue
		used.append(w[0])
		_text(w[0], 15, INK, HORIZONTAL_ALIGNMENT_LEFT, left)
		_text(w[1], 12, INK, HORIZONTAL_ALIGNMENT_LEFT, left)
	# colonna centrale: annunci e lavoro
	_text("PICCOLI ANNUNCI", 15, INK, HORIZONTAL_ALIGNMENT_LEFT, mid)
	var dread: float = director.dread if director else 0.0
	for i in 3:
		var pool: Array = CREEPY_ADS if dread > 35.0 and rng.randf() < 0.35 else ADS
		_text("· " + pool[rng.randi() % pool.size()], 12, INK, HORIZONTAL_ALIGNMENT_LEFT, mid)
	_text("OFFERTE DI LAVORO", 15, INK, HORIZONTAL_ALIGNMENT_LEFT, mid)
	for j in 2:
		var job: Dictionary = Catalog.JOBS[(Game.day() + j) % Catalog.JOBS.size()]
		_text("· %s: cercasi %s, %s al giorno. Serve: %s." % [job.career, job.levels[0].to_lower(), Game.format_money(job.pay[0]), SimLife.skill_label(job.skill)], 12, INK, HORIZONTAL_ALIGNMENT_LEFT, mid)
	_text("(Raccogli il giornale e scegli «Cerca lavoro».)", 11, FADED, HORIZONTAL_ALIGNMENT_LEFT, mid)
	# colonna destra: oroscopo, meteo, necrologi
	_text("OROSCOPO", 15, INK, HORIZONTAL_ALIGNMENT_LEFT, right)
	for i in 2:
		_text(HOROSCOPE[rng.randi() % HOROSCOPE.size()], 12, INK, HORIZONTAL_ALIGNMENT_LEFT, right)
	_text("METEO", 15, INK, HORIZONTAL_ALIGNMENT_LEFT, right)
	var meteo := ["Sereno. Stanotte cielo limpido: ottimo per guardare le stelle (ma da lontano).",
		"Nuvoloso, con schiarite. Possibili cali di corrente in serata.",
		"Nebbia al mattino. Visibilità ridotta: contate i vostri familiari prima di uscire.",
		"Sole tutto il giorno. Nessuna anomalia prevista. Per ora."]
	_text(meteo[0 if dread < 20.0 else rng.randi() % meteo.size()], 12, INK, HORIZONTAL_ALIGNMENT_LEFT, right)
	var graves: Array = []
	if sim and sim.lot:
		for f in sim.lot.furniture:
			if f.def_id == "lapide" and f.label_text != "":
				graves.append(f.label_text.replace("R.I.P.\n", ""))
	if not graves.is_empty():
		_text("NECROLOGI", 15, INK, HORIZONTAL_ALIGNMENT_LEFT, right)
		for g in graves:
			_text("Ci ha lasciati %s. La famiglia ringrazia. Qualcuno, di notte, lo chiama ancora per nome." % g, 12, INK, HORIZONTAL_ALIGNMENT_LEFT, right)
	_rule(1)
	_text("Clicca fuori dalla pagina o premi Esc per chiudere.", 11, FADED, HORIZONTAL_ALIGNMENT_CENTER)


func _col(parent: Control) -> VBoxContainer:
	var v := VBoxContainer.new()
	v.custom_minimum_size.x = 260
	v.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	v.add_theme_constant_override("separation", 4)
	parent.add_child(v)
	return v


func _text(t: String, size: int, color: Color, align := HORIZONTAL_ALIGNMENT_LEFT, parent: Control = null) -> void:
	var l := Label.new()
	l.text = Lang.t(t)
	l.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	l.horizontal_alignment = align
	l.add_theme_font_size_override("font_size", size)
	l.add_theme_color_override("font_color", color)
	l.custom_minimum_size.x = 240 if parent else 800
	var f := SystemFont.new()
	f.font_names = PackedStringArray(["Georgia", "Times New Roman", "DejaVu Serif", "Liberation Serif", "Noto Serif", "serif"])
	f.font_weight = 700 if size >= 15 else 400
	l.add_theme_font_override("font", f)
	(parent if parent else _body).add_child(l)


func _rule(thick: int) -> void:
	var r := ColorRect.new()
	r.color = INK
	r.custom_minimum_size = Vector2(800, thick)
	_body.add_child(r)
