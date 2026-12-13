class_name Consigli
extends RefCounted
## I consigli a comparsa delle prime ore di gioco, come l'aiuto del primo The Sims:
## ognuno compare una volta sola (per tutto il gioco, non per partita), e si
## possono spegnere tutti con "Basta consigli".

const FILE := "user://consigli.cfg"

const TIPS := {
	"inizio": ["Benvenuti in casa", "Clicca su un oggetto o su un altro Sim per vedere cosa può fare il tuo Sim: si apre un menù a torta con la sua testa al centro. Tieni d'occhio i bisogni in basso: quando una barra diventa rossa, il Sim è di cattivo umore."],
	"compra": ["Modalità Compra", "Passa sopra un'icona per vederne il prezzo, cliccala per prenderla e poggiarla in casa. Con il doppio clic leggi la scheda dell'oggetto, con il nome completo e la descrizione del venditore."],
	"costruisci": ["Modalità Costruisci", "Trascina per tirare su muri, posa porte e finestre, dipingi le pareti. Tieni premuto Ctrl con uno strumento per demolire."],
	"bisogno": ["Un bisogno è basso", "Quando una barra dei bisogni è quasi vuota il Sim è di cattivo umore e lavora peggio. Fame: frigorifero. Energia: letto. Vescica: WC. Igiene: doccia o vasca. Divertimento: TV, stereo, giochi."],
	"lavoro": ["Il primo lavoro", "Il pulmino passa alle 8 dal lunedì al venerdì: il Sim deve essere sveglio e di buon umore. Le giornate buone e le abilità giuste portano alla promozione. Se serve, dal telefono si può chiedere un giorno libero."],
	"giornale": ["Il giornale", "Ogni mattina feriale il ragazzo dei giornali lascia il giornale davanti a casa: leggerlo tiene informati e ogni giorno c'è un'offerta di lavoro. I giornali vecchi vanno buttati, o marciscono."],
	"notte": ["Si fa tardi", "Di notte i Sim stanchi vanno a letto da soli (e si mettono il pigiama). Lasciare le luci accese tiene lontane le ombre… di solito. Se avete paura dei ladri, in Elettronica c'è l'antifurto."],
	"soldi": ["Pochi soldi", "Il conto è quasi vuoto. Un lavoro, i quadri del cavalletto, le riparazioni al banco da lavoro e i raccolti dell'orto fanno entrare soldi. Le bollette arrivano il lunedì: pagatele entro pochi giorni."],
}

static var _cfg: ConfigFile


static func _load() -> ConfigFile:
	if _cfg == null:
		_cfg = ConfigFile.new()
		_cfg.load(FILE)
	return _cfg


static func enabled() -> bool:
	return not bool(_load().get_value("consigli", "spenti", false))


static func set_enabled(on: bool) -> void:
	var c := _load()
	c.set_value("consigli", "spenti", not on)
	if on:
		for k in TIPS:
			c.set_value("visti", k, false)
	c.save(FILE)


## Mostra il consiglio una volta sola.
static func show(key: String) -> void:
	if Game.has_meta("no_popups") or not TIPS.has(key) or not enabled():
		return
	var c := _load()
	if bool(c.get_value("visti", key, false)):
		return
	c.set_value("visti", key, true)
	c.save(FILE)
	var t: Array = TIPS[key]
	ChoiceUi.ask("Consiglio · " + str(t[0]), str(t[1]), [
		{"label": "Ho capito", "fn": func(): pass},
		{"label": "Basta consigli", "fn": func(): set_enabled(false)},
	], 0)
