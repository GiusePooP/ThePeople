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
		if not prefer.has(f.kind()) or not f.is_free_for(sim):
			continue
		if room != -999 and lot.room_of(f.anchor) != room:
			continue
		if lot.access_cells_for(f).is_empty():
			continue
		var d := Vector2(sim.cell).distance_to(f.center()) - prefer.find(f.kind()) * 0.01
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
		if f.kind() in ["sedia", "sedia_ufficio"]:
			var t := facing(lot, f)
			var sa := seat_adef(f)
			ad = {"seat": sa.get("seat", 0.47), "use_pos": sa.get("use_pos", Vector3.ZERO)}
			var front := f.center() + f.rotate_local(Vector2(0, 1))
			var busy: bool = t != null and lot.top_at(Vector2i(floori(front.x), floori(front.y))) != null
			if t and busy:
				tier = 2     # lì davanti c'è il computer o una lampada: niente piatto sul tavolo
			elif t and t.kind() == "tavolo":
				tier = 0
			elif t and DESKS.has(t.kind()):
				tier = 1
			else:
				tier = 2
			if tier < 2:
				# il piatto vicino al bordo, davanti alla sedia, appoggiato sul piano
				var fw := f.center() + f.rotate_local(Vector2(0, 1)) * 0.64
				plate = Vector3(fw.x, float(t.def.surface) + 0.013, fw.y)
				# lì davanti ci sono i piatti sporchi (o un piatto lasciato a metà): non ci si siede
				if _plate_near(lot, plate):
					continue
		elif SEATS.has(f.kind()):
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


static func _plate_near(lot: Lot, p: Vector3) -> bool:
	for n in lot.plates + lot.full_plates():
		if is_instance_valid(n) and Vector2(n.position.x, n.position.z).distance_to(Vector2(p.x, p.z)) < 0.3 and absf(n.position.y - p.y) < 0.25:
			return true
	return false


## Quanto dura un pasto intero (minuti di gioco): si mangia con calma.
const EAT_TIME := 50.0


## Dopo aver cucinato: si mangia seduti se c'è un posto, altrimenti in piedi.
## style: "piatto" o "ciotola" (la colazione). amount: quanto ce n'è (piatto a metà).
static func eat_action(lot: Lot, sim: Sim, meal: float, style: String = "piatto", amount: float = 1.0) -> SimAction:
	meal *= 1.0 + float(sim.skills.get("cucina", 0.0)) * 0.08   # chi sa cucinare sfama di più
	# la stessa sazietà di prima, distribuita su un pasto più lungo
	var fx := {"fame": meal * 30.0 / EAT_TIME, "comfort": 0.2}
	var dur := maxf(4.0, EAT_TIME * amount)
	var hand := "ciotola" if style == "ciotola" else "piatto"
	var ds := dining_seat(lot, sim)
	if not ds.is_empty():
		var seat: Furniture = ds.seat
		var ad := {"id": "mangia", "label": "Mangia", "dur": dur, "fx": fx, "use": "on", "pose": "sit_eat",
			"prop": hand, "leave_plate": true, "stop_when": "fame", "keep": true, "style": style, "amount": amount}
		ad.merge(ds.adef, true)
		if ds.plate != Vector3.INF:
			ad.table_plate = ds.plate
			ad.prop = "forchetta"
		var a := SimAction.use(seat, ad, true)
		a.label = "Mangia a tavola" if ds.tier == 0 else ("Mangia alla scrivania" if ds.tier == 1 else "Mangia seduto")
		if style == "ciotola":
			a.label = "Fa colazione" + (" a tavola" if ds.tier == 0 else "")
		return a
	var b := SimAction.new()
	b.kind = "eat_here"
	b.label = "Fa colazione" if style == "ciotola" else "Mangia"
	b.adef = {"id": "mangia", "label": "Mangia", "prop": hand, "leave_plate": true, "stop_when": "fame", "keep": true, "style": style, "amount": amount}
	b.fx = fx
	b.dur = dur
	b.pose = "eat"
	return b


## Riprendere un piatto lasciato a metà sul tavolo: se davanti c'è una sedia libera
## rivolta verso quel piatto, ci si siede e lo si finisce lì, senza spostarlo.
static func resume_at_table(lot: Lot, sim: Sim, plate: Node3D) -> SimAction:
	if not is_instance_valid(plate):
		return null
	for f in lot.furniture:
		if not f.kind() in ["sedia", "sedia_ufficio"] or not f.is_free_for(sim) or lot.access_cells_for(f).is_empty():
			continue
		var t := facing(lot, f)
		if t == null or not (t.kind() == "tavolo" or DESKS.has(t.kind())):
			continue
		var fw := f.center() + f.rotate_local(Vector2(0, 1)) * 0.64
		if Vector2(fw.x, fw.y).distance_to(Vector2(plate.position.x, plate.position.z)) > 0.35:
			continue
		var left := float(plate.get_meta("left", 0.5))
		var a := eat_action(lot, sim, float(plate.get_meta("meal", 1.5)), str(plate.get_meta("style", "piatto")), left)
		var sa := seat_adef(f)
		var ad: Dictionary = a.adef.duplicate() if a.kind == "use" else {}
		if ad.is_empty():
			return null
		ad.seat = sa.get("seat", 0.47)
		ad.use_pos = sa.get("use_pos", Vector3.ZERO)
		ad.table_plate = plate.position
		ad.prop = "forchetta"
		var r := SimAction.use(f, ad, false)
		r.label = "Finisce di mangiare"
		r.set_meta("reuse_plate", plate)
		return r
	return null


## Guardare la TV da un posto a sedere nella stessa stanza.
static func tv_seat_action(lot: Lot, tv: Furniture, sim: Sim, auto: bool = false) -> SimAction:
	# solo i posti da cui lo schermo si vede: davanti alla TV, non dietro né di fianco
	var seat: Furniture = null
	var bd := INF
	var room := lot.room_of(tv.anchor)
	var fwd := tv.rotate_local(Vector2(0, 1))
	var prefer := ["divano", "poltrona", "sedia"]
	for f in lot.furniture:
		if not prefer.has(f.kind()) or not f.is_free_for(sim) or lot.room_of(f.anchor) != room or lot.access_cells_for(f).is_empty():
			continue
		var to := f.center() - tv.center()
		if to.length() < 0.9 or to.normalized().dot(fwd) < 0.35:
			continue
		var d := Vector2(sim.cell).distance_to(f.center()) + to.length() * 0.3 - prefer.find(f.kind()) * 0.01
		if d < bd:
			bd = d
			seat = f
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
