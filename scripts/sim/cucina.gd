class_name Cucina
extends RefCounted
## Cibo e rifiuti.
##
## Il frigo è un inventario vero (Game.pantry): ogni voce ha un tipo, una
## quantità e una scadenza, e marcisce per conto suo. Si riempie con la spesa
## (a piedi, al telefono o al computer) e col raccolto dell'orto.
## Mangiare consuma provviste: spuntino 1, pasto veloce 2, pasto completo 3
## (una spesa da 60 porzioni basta a una coppia per circa una settimana).
## Cucinare è una catena di azioni: ingredienti dal frigo -> tagliere sul piano
## di lavoro -> padella sul fornello -> piatto. Senza piano di lavoro si salta il
## tagliere, ma il pasto viene peggiore.
## Il cibo marcio fa puzzare il frigo e va buttato nel cestino di casa o nel
## cassonetto in strada; il cestino si riempie e va svuotato nel cassonetto.

const KINDS := {
	"spesa": {"label": "Spesa (pasta, scatolame, uova)", "days": 5.0},
	"frutta": {"label": "Frutta dell'orto", "days": 3.5},
	"verdura": {"label": "Verdura dell'orto", "days": 3.0},
}
const COST := {"spuntino": 1, "pasto": 2, "cucina": 3, "griglia": 3}
const SHOP_UNITS := 60
const SHOP_PRICE := 90
const ORDER_PRICE := 120
const ORDER_DELAY := 120.0
const SHOP_TIME := 60.0
const BIN_SIZE := 5
const START_UNITS := 30


# --- inventario ------------------------------------------------------------------

static func add(kind: String, qty: int) -> void:
	if qty <= 0:
		return
	var days: float = KINDS.get(kind, KINDS.spesa).days
	Game.pantry.append({"t": kind, "q": qty, "exp": Game.minutes + days * 1440.0 * randf_range(0.9, 1.1), "rot": false})


static func fresh_units() -> int:
	var n := 0
	for it in Game.pantry:
		if not it.rot:
			n += int(it.q)
	return n


static func has_spoiled() -> bool:
	return Game.pantry.any(func(it): return it.rot)


## Prende n porzioni fresche, prima quelle che scadono prima. Restituisce quante ne ha prese.
static func take(n: int) -> int:
	var fresh := Game.pantry.filter(func(it): return not it.rot)
	fresh.sort_custom(func(a, b): return float(a.exp) < float(b.exp))
	var got := 0
	for it in fresh:
		if got >= n:
			break
		var k := mini(n - got, int(it.q))
		it.q = int(it.q) - k
		got += k
	Game.pantry = Game.pantry.filter(func(it): return int(it.q) > 0)
	return got


static func throw_spoiled() -> int:
	var n := 0
	for it in Game.pantry:
		if it.rot:
			n += int(it.q)
	Game.pantry = Game.pantry.filter(func(it): return not it.rot)
	return n


## Il tempo passa: il cibo scaduto marcisce. Restituisce true se è cambiato qualcosa.
static func age() -> bool:
	var changed := false
	for it in Game.pantry:
		if not it.rot and Game.minutes >= float(it.exp):
			it.rot = true
			changed = true
	return changed


## Eventi (fantasma, Signor Mezzanotte): una parte del cibo marcisce subito o quasi.
static func spoil(fraction: float, instant: bool) -> void:
	for it in Game.pantry:
		if it.rot or randf() > fraction:
			continue
		if instant:
			it.rot = true
		else:
			it.exp = minf(float(it.exp), Game.minutes + randf_range(60.0, 360.0))


static func summary() -> String:
	if Game.pantry.is_empty():
		return Lang.t("Il frigo è vuoto.")
	var lines: Array = []
	var items := Game.pantry.duplicate()
	items.sort_custom(func(a, b): return float(a.exp) < float(b.exp))
	for it in items:
		var label: String = Lang.t(KINDS.get(it.t, KINDS.spesa).label)
		if it.rot:
			lines.append("[color=#ff5a4a]%s: %d — %s[/color]" % [label, int(it.q), Lang.t("andato a male")])
		else:
			var d := (float(it.exp) - Game.minutes) / 1440.0
			lines.append("%s: %d — %s" % [label, int(it.q), Lang.t("scade tra %d giorni") % maxi(0, int(ceil(d))) if d >= 1.0 else Lang.t("scade oggi")])
	return "\n".join(lines)


## Aggiorna la puzza di frigo e cestino (effetto visivo + ambiente).
static func refresh_stink(lot: Lot) -> void:
	var rot := has_spoiled()
	for f in lot.furniture:
		if f.def_id == "frigorifero":
			f.set_stink(rot)
		elif f.def_id == "cestino":
			f.set_stink(int(f.get_meta("fill", 0)) >= BIN_SIZE)


## Una cosa in più nel cestino (confezioni dopo un pasto, cibo marcio buttato).
static func bin_add(lot: Lot, sim: Sim, n: int, bin: Furniture = null) -> void:
	if bin == null:
		var bins := lot.furniture.filter(func(f): return f.def_id == "cestino")
		if bins.is_empty():
			return
		bin = bins[0]
		for x in bins:
			if Vector2(sim.cell).distance_to(x.center()) < Vector2(sim.cell).distance_to(bin.center()):
				bin = x
	var was := int(bin.get_meta("fill", 0))
	bin.set_meta("fill", mini(BIN_SIZE, was + n))
	if was < BIN_SIZE and int(bin.get_meta("fill", 0)) >= BIN_SIZE:
		Game.notify("La pattumiera è piena e comincia a puzzare: va svuotata nel cassonetto.")
	refresh_stink(lot)


# --- catene di cucina --------------------------------------------------------------

## Trasforma "Cucina un pasto" / "Prepara un pasto veloce" / "grigliata" nella
## catena completa. Restituisce [] se non si può (frigo vuoto...).
static func meal_chain(sim: Sim, a: SimAction) -> Array:
	var lot: Lot = sim.lot
	if a.furniture and is_instance_valid(a.furniture) and Piani.lot_of(a.furniture):
		lot = Piani.lot_of(a.furniture)   # la cucina è al piano del frigo, non per forza a quello del Sim
	var what: String = a.adef.get("chain", "")
	var units: int = COST.get(what, 1)
	var fridge: Furniture = _nearest(lot, sim, ["frigorifero"])
	if fridge == null:
		Game.notify("Serve un frigorifero per prendere gli ingredienti.")
		return []
	if fresh_units() < units:
		Game.notify("Nel frigo non c'è abbastanza cibo%s. Bisogna %s." % [" buono" if has_spoiled() else "", "cercare provviste" if Game.society() < 0.5 else "comprare provviste"])
		return []
	var chain: Array = []
	var cid := randi()
	var take := {"id": "ingredienti", "label": "Prendi gli ingredienti", "dur": 3.0, "fx": {}, "use": "near", "pose": "use", "food_cost": units}
	chain.append(SimAction.use(fridge, take, a.autonomous))
	var counter: Furniture = _nearest(lot, sim, ["piano_cucina", "isola_cucina"])
	var meal: float = float(a.adef.get("meal", 1.5))
	if counter:
		var chop := {"id": "taglia", "label": "Taglia gli ingredienti", "dur": 10.0 if what != "pasto" else 8.0, "fx": {}, "use": "near", "pose": "chop", "prop": "coltello", "lean": 0.28, "skill": "cucina", "skill_rate": 0.01,
			"chain": what, "meal": meal}
		var c := SimAction.use(counter, chop, a.autonomous)
		c.extra = counter
		chain.append(c)
	else:
		meal *= 0.65
	if what == "pasto":
		# pasto veloce: niente fornello, si mangia appena pronto
		var plate := {"id": "impiatta", "label": "Prepara il piatto", "dur": 2.0, "fx": {}, "use": "near", "pose": "use", "special": "meal", "meal": meal, "no_counter": counter == null}
		chain.append(SimAction.use(counter if counter else fridge, plate, a.autonomous))
	else:
		# si cuoce sul fornello (o sul barbecue, per la grigliata)
		var stove: Furniture = a.furniture if a.furniture and a.furniture.def_id == "barbecue" else _nearest(lot, sim, ["fornello"])
		if stove == null:
			Game.notify("Serve un fornello libero per cucinare un pasto.")
			return []
		var cook: Dictionary = {"id": "cucina", "label": "Cucina un pasto", "fx": {"divertimento": 0.15}, "use": "near", "pose": "cook", "prop": "mestolo",
			"lean": 0.3, "special": "meal", "skill": "cucina", "skill_rate": 0.012}
		if a.furniture and a.furniture.def_id == "barbecue":
			cook = a.adef.duplicate()
			cook.erase("chain")
			cook.erase("expand")
		cook.meal = meal
		cook.no_counter = counter == null
		cook.dur = 20.0
		chain.append(SimAction.use(stove, cook, a.autonomous))
	for x in chain:
		x.chain_id = cid
	return chain


static func _nearest(lot: Lot, sim: Sim, ids: Array) -> Furniture:
	var best: Furniture = null
	var bd := INF
	for f in lot.furniture:
		if ids.has(f.def_id) and f.is_free_for(sim) and not lot.access_cells_for(f).is_empty():
			var d := Vector2(sim.cell).distance_to(f.center())
			if d < bd:
				bd = d
				best = f
	return best


# --- spesa --------------------------------------------------------------------------

static func shop_label() -> String:
	return "Cercare provviste (a piedi)" if Game.society() < 0.5 else "Comprare provviste (a piedi, %s)" % Game.format_money(SHOP_PRICE)


## Il Sim esce a piedi: SimAction che lo porta alla strada e poi lo fa sparire per un'ora.
static func shop_action() -> SimAction:
	var a := SimAction.goto(Lot.STOP_CELL)
	a.kind = "shopping"
	a.label = shop_label()
	return a


## Al ritorno dalla spesa: cosa porta (o se torna).
static func shop_return(sim: Sim) -> void:
	var soc := Game.society()
	# rischio di non tornare: raro, cresce coi giorni (max 5%) e con la mente fragile
	var risk := minf(0.05, 0.006 + Game.day() * 0.0015) * (1.0 + (100.0 - sim.sanity) / 200.0)
	if soc < 0.9 and randf() < risk:
		sim.vanish(true)
		Game.notify("%s è uscito a cercare provviste e non è più tornato." % sim.sim_name)
		if Game.director:
			Game.director.memorial(sim.sim_name)
		return
	sim.visible = true
	sim.teleport(Lot.STOP_CELL)
	var n := SHOP_UNITS
	if soc >= 0.5:
		Game.notify("%s è tornato con le buste della spesa." % sim.sim_name)
	else:
		n = int(randf_range(0.0, SHOP_UNITS * (soc + 0.25)))
		if n <= 1:
			Game.notify("%s torna a mani vuote. I negozi sono chiusi, alcuni sfondati. Non c'era più niente." % sim.sim_name)
			sim.lose_sanity(6.0, "")
			n = 0
		else:
			Game.notify("%s torna con quello che ha trovato tra gli scaffali vuoti: %d porzioni." % [sim.sim_name, n])
	SimLife.deed(sim, "use", "spesa")
	if n > 0:
		# prima di tutto la spesa va in frigo
		sim.queue.push_front(store_action(sim, n, "spesa"))
		sim.queue_changed.emit()


## Spesa al telefono o al computer: arriva dopo un paio d'ore. Smette di funzionare alla fine.
static func order(sim: Sim) -> void:
	if Game.society() < 0.3:
		Game.notify("Nessuno risponde. Il servizio di consegne non esiste più.")
		return
	if not Game.spend(ORDER_PRICE):
		return
	Game.deliveries.append(Game.minutes + ORDER_DELAY)
	Game.notify("%s ha ordinato la spesa: arriva tra un paio d'ore." % sim.sim_name)


static func tick_deliveries() -> void:
	for t in Game.deliveries.duplicate():
		if Game.minutes >= float(t):
			Game.deliveries.erase(t)
			var lot: Lot = Game.quartiere.lot if Game.quartiere else null
			if lot == null:
				add("spesa", SHOP_UNITS)
				continue
			var door: Array = lot.front_door()
			var c: Vector2i = door[0]
			for n in lot.free_neighbors(door[0]):
				if not lot.is_indoor(n):
					c = n
					break
			lot.drop_groceries(c, SHOP_UNITS)
			Game.notify("È arrivata la spesa: il fattorino ha lasciato le buste davanti alla porta. Vanno messe in frigo.")


## Portare la spesa in frigo (con le buste in mano).
static func store_action(sim: Sim, units: int, kind: String) -> SimAction:
	var fridge: Furniture = null
	for f in (Game.piani.all_furniture() if Game.piani else sim.lot.furniture):
		if f.def_id == "frigorifero" and not Piani.access(f).is_empty():
			fridge = f
	var ad := {"id": "riponi", "label": "Metti la spesa in frigo", "dur": 4.0, "fx": {}, "use": "near", "pose": "use",
		"prop": "sacchetto", "carry": "sacchetto", "special": "store_harvest", "units": units, "produce": kind}
	if fridge == null:
		ad.special = ""
		add(kind, units)
		return SimAction.goto(sim.cell)
	return SimAction.use(fridge, ad)


# --- rifiuti ---------------------------------------------------------------------

## Dove buttare la spazzatura: il cestino di casa se c'è posto, altrimenti il cassonetto.
static func trash_target(lot: Lot, sim: Sim) -> Furniture:
	var bins := lot.furniture.filter(func(f): return f.def_id == "cestino" and int(f.get_meta("fill", 0)) < BIN_SIZE)
	if not bins.is_empty():
		var b: Furniture = bins[0]
		for x in bins:
			if Vector2(sim.cell).distance_to(x.center()) < Vector2(sim.cell).distance_to(b.center()):
				b = x
		return b
	for f in lot.furniture:
		if f.def_id == "cassonetto":
			return f
	return null


## Butta il cibo marcio: dal frigo al cestino (o al cassonetto).
static func trash_chain(sim: Sim, fridge: Furniture) -> Array:
	if not has_spoiled():
		Game.notify("Nel frigo non c'è niente di andato a male.")
		return []
	var dest := trash_target(Piani.lot_of(fridge) if Piani.lot_of(fridge) else sim.lot, sim)
	var take := {"id": "prendi_marcio", "label": "Prendi il cibo andato a male", "dur": 3.0, "fx": {"igiene": -1.0}, "use": "near", "pose": "use", "special": "take_rotten"}
	var a := SimAction.use(fridge, take)
	if dest == null:
		Game.notify("Non c'è un cestino né un cassonetto: il cibo marcio finisce... da qualche parte.")
		return [a]
	var drop := {"id": "butta", "label": "Butta la spazzatura", "dur": 2.0, "fx": {}, "use": "near", "pose": "use", "prop": "sacchetto", "carry": "sacchetto", "special": "drop_trash"}
	var b := SimAction.use(dest, drop)
	var cid := randi()
	a.chain_id = cid
	b.chain_id = cid
	return [a, b]


## Svuota il cestino di casa nel cassonetto.
## Il giornale da buttare: nel cestino di casa più vicino, o nel cassonetto in strada.
static func paper_trash_action(sim: Sim, label: String = "Butta il giornale", prop: String = "giornale_rotolo") -> SimAction:
	var best: Furniture = null
	var bd := INF
	for f in (Game.piani.all_furniture() if Game.piani else sim.lot.furniture):
		if f.def_id in ["cestino", "cassonetto"] and not Piani.access(f).is_empty():
			if f.def_id == "cestino" and int(f.get_meta("fill", 0)) >= BIN_SIZE:
				continue
			var d := Vector2(sim.cell).distance_to(f.center()) + (0.0 if Piani.lot_of(f) == sim.lot else 8.0)
			if d < bd:
				bd = d
				best = f
	if best == null:
		return null
	var ad := {"id": "butta_giornale", "label": label, "dur": 2.0, "fx": {}, "use": "near", "pose": "use",
		"prop": prop, "carry": prop, "special": "drop_trash", "keep": true}
	return SimAction.use(best, ad, true)


static func empty_bin_chain(sim: Sim, bin: Furniture) -> Array:
	var dump: Furniture = null
	for f in (Game.piani.lot(0).furniture if Game.piani else sim.lot.furniture):
		if f.def_id == "cassonetto":
			dump = f
	if dump == null:
		Game.notify("Non c'è un cassonetto dove svuotarlo.")
		return []
	var take := {"id": "prendi_sacco", "label": "Togli il sacco dal cestino", "dur": 3.0, "fx": {}, "use": "near", "pose": "use", "special": "bin_out"}
	var drop := {"id": "butta", "label": "Butta il sacco nel cassonetto", "dur": 2.0, "fx": {}, "use": "near", "pose": "use", "prop": "sacco", "carry": "sacco", "special": "drop_trash"}
	var a := SimAction.use(bin, take)
	var b := SimAction.use(dump, drop)
	var cid := randi()
	a.chain_id = cid
	b.chain_id = cid
	return [a, b]
