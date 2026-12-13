class_name Interazioni
extends RefCounted
## Azioni che coinvolgono più oggetti: mangiare seduti, guardare la TV dal
## divano, controllare la posta.

const SEATS := ["sedia", "sedia_ufficio", "divano", "poltrona"]

const MAIL_PLAIN := [
	"Un volantino: \"Pizzeria Da Gino, la 616 è in offerta\".",
	"Un catalogo di mobili. Le foto hanno qualcosa di strano: nessuno sorride.",
	"La pubblicità di un'agenzia di viaggi. Destinazione: \"lontano da qui\".",
	"Una cartolina di un amico dal mare. %s sorride.",
]
const MAIL_CREEPY := [
	"Una busta senza francobollo. Dentro, una foto della vostra casa scattata stanotte.",
	"Una lettera scritta a mano: \"SAPPIAMO CHE SEI LÌ\".",
	"Una busta piena di terra umida.",
	"Una lettera indirizzata a %s. È la sua calligrafia. %s non l'ha mai scritta.",
	"Un biglietto: \"non dormite alle tre\".",
]


static func seat_adef(seat: Furniture) -> Dictionary:
	for ad in seat.def.actions:
		if ad.id == "siedi":
			return ad
	return {}


## Il posto a sedere libero più vicino (facoltativo: nella stessa stanza di room_cell).
static func find_seat(lot: Lot, sim: Sim, room_cell: Vector2i = Vector2i(-1, -1), prefer: Array = SEATS) -> Furniture:
	var best: Furniture = null
	var bd := INF
	var room := lot.room_of(room_cell) if room_cell.x >= 0 else -999
	for f in lot.furniture:
		if not prefer.has(f.def_id) or not f.is_free_for(sim):
			continue
		if room != -999 and lot.room_of(f.anchor) != room:
			continue
		if lot.access_cells_for(f).is_empty():
			continue
		var d := Vector2(sim.cell).distance_to(f.center()) - prefer.find(f.def_id) * 0.01
		if d < bd:
			bd = d
			best = f
	return best


const DESKS := ["scrivania", "scacchiera", "banco_lavoro"]


## Il mobile davanti a una sedia (la cella verso cui è rivolta).
static func facing(lot: Lot, chair: Furniture) -> Furniture:
	var w := chair.center() + chair.rotate_local(Vector2(0, 1))
	var c := Vector2i(floori(w.x), floori(w.y))
	return lot.occupied.get(c, null)


## Dove mangiare, in ordine: sedie al tavolo da pranzo (piatto sul tavolo),
## sedie a una scrivania o la sedia del computer, poi qualsiasi posto a sedere.
## Restituisce {"seat", "adef", "plate"} oppure {} se non c'è niente: si mangia in piedi.
static func dining_seat(lot: Lot, sim: Sim) -> Dictionary:
	var best := {}
	var best_score := INF
	for f in lot.furniture:
		var tier := -1
		var ad := {}
		var plate := Vector3.INF
		if f.def_id in ["sedia", "sedia_ufficio"]:
			var t := facing(lot, f)
			var sa := seat_adef(f)
			ad = {"seat": sa.get("seat", 0.47), "use_pos": sa.get("use_pos", Vector3.ZERO)}
			var front := f.center() + f.rotate_local(Vector2(0, 1))
			var busy: bool = t != null and lot.top_at(Vector2i(floori(front.x), floori(front.y))) != null
			if t and busy:
				tier = 2     # lì davanti c'è il computer o una lampada: niente piatto sul tavolo
			elif t and t.def_id == "tavolo":
				tier = 0
			elif t and DESKS.has(t.def_id):
				tier = 1
			else:
				tier = 2
			if tier < 2:
				# il piatto vicino al bordo, davanti alla sedia, appoggiato sul piano
				var fw := f.center() + f.rotate_local(Vector2(0, 1)) * 0.64
				plate = Vector3(fw.x, float(t.def.surface) + 0.013, fw.y)
		elif SEATS.has(f.def_id) or f.def_id == "poltrona":
			var sa := seat_adef(f)
			ad = {"seat": sa.get("seat", 0.47), "use_pos": sa.get("use_pos", Vector3.ZERO)}
			tier = 2
		if tier < 0 or not f.is_free_for(sim) or lot.access_cells_for(f).is_empty():
			continue
		var sc := tier * 1000.0 + Vector2(sim.cell).distance_to(f.center())
		if sc < best_score:
			best_score = sc
			best = {"seat": f, "adef": ad, "plate": plate, "tier": tier}
	return best


## Dopo aver cucinato: si mangia seduti se c'è un posto, altrimenti in piedi.
static func eat_action(lot: Lot, sim: Sim, meal: float) -> SimAction:
	meal *= 1.0 + float(sim.skills.get("cucina", 0.0)) * 0.08   # chi sa cucinare sfama di più
	var fx := {"fame": meal, "comfort": 0.2}
	var ds := dining_seat(lot, sim)
	if not ds.is_empty():
		var seat: Furniture = ds.seat
		var ad := {"id": "mangia", "label": "Mangia", "dur": 30.0, "fx": fx, "use": "on", "pose": "sit_eat",
			"prop": "piatto", "leave_plate": true, "stop_when": "fame"}
		ad.merge(ds.adef, true)
		if ds.plate != Vector3.INF:
			ad.table_plate = ds.plate
			ad.prop = "forchetta"
		var a := SimAction.use(seat, ad, true)
		a.label = "Mangia a tavola" if ds.tier == 0 else ("Mangia alla scrivania" if ds.tier == 1 else "Mangia seduto")
		return a
	var b := SimAction.new()
	b.kind = "eat_here"
	b.label = "Mangia"
	b.adef = {"id": "mangia", "label": "Mangia", "prop": "piatto", "leave_plate": true, "stop_when": "fame"}
	b.fx = fx
	b.dur = 30.0
	b.pose = "eat"
	return b


## Guardare la TV da un posto a sedere nella stessa stanza.
static func tv_seat_action(lot: Lot, tv: Furniture, sim: Sim, auto: bool = false) -> SimAction:
	var seat := find_seat(lot, sim, tv.anchor, ["divano", "poltrona", "sedia"])
	if seat == null:
		return null
	var sa := seat_adef(seat)
	var ad := {"id": "tv_seduto", "label": "Guarda la TV seduto", "dur": 120.0,
		"fx": {"divertimento": 0.8, "comfort": 0.9}, "use": "on", "pose": "sit_tv",
		"seat": sa.get("seat", 0.47), "use_pos": sa.get("use_pos", Vector3.ZERO), "voice": "tv", "voice_rate": 0.3, "continuous": true}
	var a := SimAction.use(seat, ad, auto)
	a.label = "Guarda la TV dal %s" % seat.def.name.to_lower()
	a.extra = tv
	return a


## Controlla la posta: la porta il postino una volta a settimana (bollette,
## lettere, pubblicità). Più cresce la tensione, più la posta diventa strana.
static func check_mail(sim: Sim) -> void:
	if not Game.mail_waiting:
		Game.notify("La cassetta è vuota. Il postino passa il lunedì mattina.")
		return
	Game.mail_waiting = false
	if Servizi.read_letters(sim) and Game.bills.is_empty():
		return      # solo lettere: le bollette e il resto arrivano col postino
	Game.mail_day = Game.day()
	if not Game.bills.is_empty():
		var tot := 0
		for b in Game.bills:
			tot += int(b.amount)
		Game.notify("Nella posta ci sono le bollette: %s da pagare (clicca la cassetta: «Paga le bollette»)." % Game.format_money(tot))
		sim.speak("bills", 5.0)
	var dread: float = Game.director.dread if Game.director else 0.0
	var r := randf()
	if dread > 30.0 and r < 0.15 + dread / 300.0:
		var line: String = MAIL_CREEPY.pick_random()
		Game.notify(line.replace("%s", sim.sim_name))
		sim.scare(sim.global_position + Vector3(0, 0, 1), 0.4, "what_is")
	elif r < 0.35:
		var amount := randi_range(20, 140)
		Game.earn(amount)
		Game.notify("Anche un rimborso inatteso: %s." % Game.format_money(amount))
	elif r < 0.55:
		sim.needs.sociale = minf(100.0, sim.needs.sociale + 15.0)
		Game.notify("C'è anche una lettera di un vecchio amico. %s si sente meno solo." % sim.sim_name)
	else:
		var line: String = MAIL_PLAIN.pick_random()
		Game.notify(line.replace("%s", sim.sim_name))


static func bills_total() -> int:
	var tot := 0
	for b in Game.bills:
		tot += Quartiere.bill_due(b)
	return tot


static func pay_bills(sim: Sim) -> void:
	var tot := 0
	for b in Game.bills:
		tot += Quartiere.bill_due(b)
	if tot <= 0:
		Game.notify("Non ci sono bollette da pagare.")
		return
	if not Game.spend(tot):
		return
	Game.bills.clear()
	Game.notify("%s ha pagato le bollette: %s." % [sim.sim_name, Game.format_money(tot)])
	if Game.quartiere:
		Game.quartiere._stop_debt_ring()
