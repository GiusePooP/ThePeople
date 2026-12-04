class_name LavoroEventi
extends RefCounted
## Imprevisti del lavoro (come le "carte" di The Sims): a fine turno, ogni tanto,
## al Sim capita qualcosa e il giocatore sceglie se rischiare o no; oppure il capo
## fa una domanda a bruciapelo (quiz). Ogni carriera ha i suoi, e cambiano con il
## declino del mondo: normali, poi inquieti, poi da fine del mondo.
## La riuscita dipende dall'abilità della carriera (e un po' dal livello).
##
## Evento: {t: testo, a: scelta rischiosa, ok: se va bene, ko: se va male}
## Quiz:   {q: domanda, r: [risposte], c: indice giusta}

const CHANCE := 0.3               # probabilità che a fine turno succeda qualcosa

const EVENTS := [
	# --- Ristorazione (cucina) ---
	[
		[
			{"t": "Il cuoco si è ustionato una mano e la sagra è piena: qualcuno deve prendere il suo posto ai fornelli.", "a": "Mi metto io ai fornelli", "ok": "Duecento porzioni senza un errore. Il titolare ti offre una birra e una busta.", "ko": "Il ragù si è attaccato al fondo. Il titolare ti trattiene i danni dalla paga."},
			{"t": "Un critico gastronomico è seduto al tavolo 7 e chiede di parlare con chi ha cucinato.", "a": "Vado a presentarmi", "ok": "«Il miglior risotto della provincia.» Il locale è pieno per una settimana.", "ko": "Il critico scrive che il risotto «sapeva di rimpianto». Il capo non ti parla."},
		],
		[
			{"t": "I fornitori non sono arrivati. In dispensa ci sono solo patate, uova e una zucca.", "a": "Invento un menù con quello che c'è", "ok": "La frittata di zucca va a ruba. Nessuno nota che mancano i piatti del giorno.", "ko": "I clienti se ne vanno uno dopo l'altro. Il capo ti guarda come se fosse colpa tua."},
			{"t": "Un cliente insiste: vuole la carne «cotta come la faceva sua madre». Non vuole dire come.", "a": "Provo a indovinare", "ok": "Il cliente piange. «È proprio lei.» Lascia una mancia enorme e se ne va senza mangiare.", "ko": "Il cliente fissa il piatto per mezz'ora, poi lo rovescia per terra. Lo paghi tu."},
		],
		[
			{"t": "Il ristorante è chiuso, ma in cucina qualcuno ha acceso i fornelli. Si sente odore di brodo.", "a": "Entro a vedere", "ok": "Era il vecchio lavapiatti, che non sapeva dove altro andare. Dividete il brodo. Ti regala i suoi coltelli.", "ko": "In cucina non c'è nessuno, ma la pentola bolle. Sul vapore, per un attimo, una faccia. Scappi."},
			{"t": "Fuori dal locale c'è la fila: gente affamata, silenziosa. Il capo dice di chiudere a chiave.", "a": "Distribuisco quello che resta", "ok": "Ti ringraziano uno per uno. Una signora ti lascia in mano dei soldi vecchi, ma veri.", "ko": "La fila non finisce mai. Qualcuno ti afferra il braccio e non lo lascia. Torni a casa senza grembiule."},
		],
	],
	# --- Tecnologia (logica) ---
	[
		[
			{"t": "Le casse della sagra si bloccano tutte insieme mentre la coda per la porchetta arriva in strada.", "a": "Provo a sistemarle io", "ok": "Un cavo staccato e un riavvio: dieci minuti e tutto riparte. L'organizzatore ti stringe la mano.", "ko": "Riavvii la cassa sbagliata e perdi gli incassi della serata. Ti tocca rimborsare."},
			{"t": "Il capo progetto ti chiede di presentare il nuovo software ai clienti. Lui ha «un impegno».", "a": "Faccio la presentazione", "ok": "La demo fila liscia e i clienti firmano. Il capo si prende il merito, ma ti allunga un premio.", "ko": "Il proiettore si spegne a metà e tu ti blocchi. I clienti escono in silenzio."},
		],
		[
			{"t": "I server registrano accessi da un indirizzo che non esiste. Sempre alle 3:33.", "a": "Resto a indagare", "ok": "Era un vecchio programma dimenticato. Lo spegni e l'azienda ti ringrazia.", "ko": "Alle 3:33 sullo schermo compare il tuo nome. Poi il tuo indirizzo. Stacchi la spina e scappi."},
			{"t": "Un collega ti chiede di firmare un collaudo senza averlo fatto. «Tanto nessuno controlla.»", "a": "Lo rifaccio io da capo", "ok": "Trovi tre errori gravi e li correggi. Il capo nota il lavoro fatto bene.", "ko": "Ci metti tutta la notte e non trovi niente. Il collega ride. Il capo ti rimprovera per il ritardo."},
		],
		[
			{"t": "La rete è morta in tutta la città. Il capo vuole che tu tenga in piedi «almeno il centralino».", "a": "Ci provo con i pezzi che ho", "ok": "Con due modem e del nastro adesivo riaccendi il centralino. Le chiamate arrivano. Nessuno parla, ma arrivano.", "ko": "Il centralino si accende e da tutte le linee arriva lo stesso respiro. Lo spegni per sempre."},
			{"t": "Il computer del capo mostra una mappa del quartiere. Sopra, dei puntini rossi. Uno è casa tua.", "a": "Copio i file prima che torni", "ok": "Scopri dove non passeranno i camion stanotte. Informazioni che valgono oro.", "ko": "Il capo ti trova davanti allo schermo. Non dice niente. Ti accompagna alla porta, sorridendo troppo."},
		],
	],
	# --- Commercio (carisma) ---
	[
		[
			{"t": "Una cliente vuole restituire un tostapane «che non tosta bene». È evidentemente nuovo.", "a": "Provo a venderle anche il forno", "ok": "Esce con il tostapane, un forno e una tessera fedeltà. Il direttore ti fa i complimenti.", "ko": "La cliente chiama il direttore e poi un avvocato. Il rimborso lo paghi tu."},
			{"t": "Il direttore cerca qualcuno per guidare la promozione del sabato con il microfono.", "a": "Prendo io il microfono", "ok": "La gente ride, compra e torna. Le vendite raddoppiano.", "ko": "Il microfono fischia, tu balbetti, un bambino piange. Il direttore ti toglie il microfono."},
		],
		[
			{"t": "Da giorni un cliente gira tra gli scaffali senza comprare niente. Oggi ti chiede l'ora, tre volte.", "a": "Gli parlo con gentilezza", "ok": "È solo un uomo solo. Torna ogni giorno a comprare qualcosa, e porta gli amici.", "ko": "Ti guarda negli occhi e ti dice l'ora esatta in cui morirai. Poi compra una caramella."},
			{"t": "Il magazzino è quasi vuoto e due clienti litigano per l'ultima confezione di candele.", "a": "Faccio da paciere", "ok": "Le dividi a metà, se ne vanno sorridendo. Il direttore ti nomina «dipendente del mese».", "ko": "Alla fine le candele si rompono e se la prendono con te. Ti tocca ripagarle."},
		],
		[
			{"t": "Il direttore non si vede da giorni. Il negozio è aperto, i clienti arrivano. Qualcuno deve decidere.", "a": "Prendo in mano il negozio", "ok": "Organizzi turni e prezzi giusti. La gente si fida di te. Le casse si riempiono.", "ko": "Nessuno ti ascolta. A fine giornata la cassa è vuota e la porta del magazzino è aperta."},
			{"t": "Un uomo in divisa vuole comprare tutto il magazzino. Paga in contanti, ma non vuole dire per chi.", "a": "Tratto sul prezzo", "ok": "Contratti come un leone e ottieni il doppio. Il direttore ti lascia una parte dell'incasso.", "ko": "L'uomo smette di sorridere. Prende la merce e se ne va senza pagare. Nessuno lo ferma."},
		],
	],
]

const QUIZ := [
	[
		{"q": "Il capo ti mette alla prova: quanto sale va nell'acqua della pasta, più o meno, per un litro?", "r": ["Un cucchiaio da tavola", "Circa 10 grammi", "Mezzo chilo"], "c": 1},
		{"q": "«Una porzione di tiramisù costa 4 simoleon. Quante ne vendo con 100 simoleon di incasso?»", "r": ["20", "25", "40"], "c": 1},
		{"q": "Quale di questi ingredienti NON va nella carbonara tradizionale?", "r": ["Guanciale", "Panna", "Pecorino"], "c": 1},
		{"q": "A che temperatura bolle l'acqua al livello del mare?", "r": ["90 gradi", "100 gradi", "120 gradi"], "c": 1},
	],
	[
		{"q": "Il capo progetto ti interroga: quanti byte ci sono in un kilobyte (in informatica classica)?", "r": ["1000", "1024", "512"], "c": 1},
		{"q": "Una cassa non stampa lo scontrino. Qual è la prima cosa da controllare?", "r": ["La carta nella stampante", "Il sistema operativo", "Chiamare un esorcista"], "c": 0},
		{"q": "Quanto fa 7 × 8?", "r": ["54", "56", "64"], "c": 1},
		{"q": "Cosa vuol dire riavviare un computer?", "r": ["Spegnerlo e riaccenderlo", "Formattarlo", "Cambiare la password"], "c": 0},
	],
	[
		{"q": "Il direttore ti chiede: un prodotto da 50 simoleon con lo sconto del 20%, quanto costa?", "r": ["30 simoleon", "40 simoleon", "45 simoleon"], "c": 1},
		{"q": "Un cliente è arrabbiato. Qual è la prima cosa da fare?", "r": ["Ascoltarlo", "Dargli torto", "Chiamare la sicurezza"], "c": 0},
		{"q": "Compri a 60 e vendi a 90: qual è il guadagno?", "r": ["30", "50", "150"], "c": 0},
		{"q": "Cosa si mette in vetrina per vendere di più?", "r": ["I prodotti più nuovi e visibili", "Gli scatoloni vuoti", "Niente, così incuriosisce"], "c": 0},
	],
]


static func phase() -> int:
	var soc := Game.society()
	if soc >= 0.8:
		return 0
	return 1 if soc >= 0.4 else 2


## Decide se oggi c'è un imprevisto. Restituisce {} se no.
static func roll(sim: Sim) -> Dictionary:
	if sim.job.is_empty() or randf() > CHANCE:
		return {}
	var c := int(sim.job.career)
	if c < 0 or c >= EVENTS.size():
		return {}
	if randf() < 0.35 and phase() < 2:
		var q: Dictionary = QUIZ[c].pick_random()
		return {"quiz": true, "q": q.q, "r": q.r, "c": q.c}
	var ev: Dictionary = EVENTS[c][phase()].pick_random()
	return ev


## Probabilità che la scelta rischiosa vada bene.
static func chance(sim: Sim) -> float:
	var sk: String = Catalog.JOBS[int(sim.job.career)].skill
	return clampf(0.3 + float(sim.skills.get(sk, 0.0)) * 0.07 + int(sim.job.level) * 0.04, 0.15, 0.9)


## Applica l'esito. Restituisce il testo degli effetti, da mostrare sotto il racconto.
static func apply(sim: Sim, good: bool, big: bool = true) -> String:
	var pay := sim.job_pay()
	var lines: Array = []
	if good:
		var bonus := int(pay * (0.8 if big else 0.4))
		Game.earn(bonus)
		lines.append(Lang.t("+%s di premio") % Game.format_money(bonus))
		if big:
			sim.job.good = int(sim.job.good) + 1
			lines.append(Lang.t("una giornata buona in più verso la promozione"))
		var sk: String = Catalog.JOBS[int(sim.job.career)].skill
		sim.skills[sk] = minf(10.0, float(sim.skills.get(sk, 0.0)) + 0.25)
		sim.add_mood(15.0, 480.0)
		sim.show_reaction(1, big)
	else:
		var loss := int(pay * (0.4 if big else 0.15))
		Game.money = maxi(0, Game.money - loss)
		Game.money_changed.emit(Game.money)
		lines.append(Lang.t("-%s") % Game.format_money(loss))
		if big:
			sim.job.bad = int(sim.job.bad) + 1
			lines.append(Lang.t("una giornata storta in più"))
		sim.add_mood(-15.0, 480.0)
		if phase() == 2:
			sim.lose_sanity(8.0, "")
			lines.append(Lang.t("la mente vacilla"))
		sim.show_reaction(-1, big)
	return ", ".join(PackedStringArray(lines))
