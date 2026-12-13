class_name Autonomy
extends RefCounted
## Libero arbitrio: quando un Sim non ha nulla da fare sceglie da solo
## l'azione che soddisfa meglio i suoi bisogni più bassi, pesata con la distanza.

const THRESHOLD := 70.0


static func choose(sim: Sim) -> void:
	var best_score := 0.0
	var best: SimAction = null

	# oggetti di tutti i piani: quelli lontani (o a un altro piano) pesano meno
	var reach := {}
	for f in (Game.piani.all_furniture() if Game.piani else sim.lot.furniture):
		if not f.is_free_for(sim) or f.def.get("stairs", false) or f.has_meta("guasto") or f.get_meta("intasato", false):
			continue
		if f.def_id == "computer" and Game.director and Game.director.hacker and Game.director.hacker.pc_blocked:
			continue
		if f.def.get("needs_chair", false):
			var pl: Lot = Piani.lot_of(f)
			var ch: Furniture = pl.pc_chair(f) if pl else null
			if ch == null or not ch.is_free_for(sim):
				continue
		var fl: Lot = Piani.lot_of(f)
		var dl := 0
		if fl != null and fl != sim.lot:
			if not reach.has(fl):
				reach[fl] = not Game.piani.route(sim.lot, fl).is_empty()
			if not reach[fl]:
				continue
			dl = absi(fl.level - sim.lot.level)
		for ad in f.def.actions:
			if ad.get("paint", false) and f.painting_done():
				continue
			if ad.get("special", "") not in ["", "meal"]:
				continue
			if ad.get("no_auto", false) or (Game.director and not Game.director.action_ok(f, ad)):
				continue
			if ad.has("food_cost") and Cucina.fresh_units() < int(ad.food_cost):
				continue
			if ad.has("hours") and (Game.hour_f() < float(ad.hours[0]) or Game.hour_f() >= float(ad.hours[1])):
				continue    # la colazione si fa la mattina
			if not LiveMode._skill_ok(sim, ad):
				continue
			if ad.get("special", "") == "make_bed" and (f.blanket_fold() < 0.3 or not f.occupants().is_empty() or randf() > 0.15):
				continue
			if ad.has("min_need") and ad.min_need.keys().any(func(k): return float(sim.needs.get(k, 100.0)) < float(ad.min_need[k])):
				continue
			if ad.get("expand", "") == "meal" and Cucina.fresh_units() < int(Cucina.COST.get(ad.get("chain", ""), 1)):
				continue
			if ad.has("expand") and ad.expand != "meal":
				continue
			var s := _score(sim, ad.get("score_fx", ad.fx))
			if s <= 0.0:
				continue
			var d := Vector2(sim.cell).distance_to(f.center()) + dl * 8.0
			s /= 1.0 + d * 0.06
			if s > best_score:
				best_score = s
				best = SimAction.use(f, ad, true)
				if f.kind() == "tv":
					# meglio guardarla comodi, se c'è un posto a sedere vicino
					var seated := Interazioni.tv_seat_action(fl if fl else sim.lot, f, sim, true)
					if seated:
						best = seated

	# compagnia: un altro Sim libero
	for other in Game.sims:
		if other == sim or not other.available_for_social():
			continue
		for ad in Catalog.SOCIAL_ACTIONS:
			var s := _score(sim, ad.fx) * 0.9
			var d := Vector2(sim.cell).distance_to(Vector2(other.cell))
			s /= 1.0 + d * 0.06
			if s > best_score:
				best_score = s
				best = SimAction.social(other, ad, true)

	# fame: prima si finisce il piatto lasciato a metà, poi si riprende quel che si stava cucinando
	if float(sim.needs.get("fame", 100.0)) < 60.0:
		for n in sim.lot.full_plates():
			if CucinaStato.is_half(n) and not Game.sims.any(func(o): return o != sim and is_instance_valid(o) and o.current and o.current.plate == n):
				var w := SimAction.wash(n, true)
				w.label = "Finisce di mangiare"
				w.adef = {"resume_eat": true}
				sim.enqueue(w)
				return
		for f in sim.lot.furniture:
			if (CucinaStato.board_ok(f) or (f.has_meta("padella") and not bool((f.get_meta("padella") as Dictionary).get("rot", false)))) \
					and f.is_free_for(sim) and not Game.sims.any(func(o): return o != sim and is_instance_valid(o) and o.current and o.current.furniture == f):
				var r := SimAction.use(f, CucinaStato.RESUME_COOK.merged({"expand": "resume"}, true), true)
				sim.enqueue(r)
				return

	# buste della spesa davanti alla porta: qualcuno le porta in frigo
	for f in (Game.piani.all_furniture() if Game.piani else sim.lot.furniture):
		if f.def_id == "pacco_spesa" and f.is_free_for(sim) and not Game.sims.any(func(o): return o != sim and is_instance_valid(o) and o.current and o.current.furniture == f):
			for ad in f.def.actions:
				if ad.get("special", "") == "carry_groceries" and (best == null or Cucina.fresh_units() < 10 or randf() < 0.5):
					sim.enqueue(SimAction.use(f, ad, true))
					return

	# frigo vuoto e fame: ordina la spesa (telefono o computer), se nessuno l'ha già fatto
	if float(sim.needs.get("fame", 100.0)) < 55.0 and Cucina.fresh_units() < 8 and Game.deliveries.is_empty() and not _groceries_waiting(sim) \
			and Game.society() >= 0.3 and Game.money >= Cucina.ORDER_PRICE + 20 \
			and not Game.sims.any(func(o): return o != sim and is_instance_valid(o) and (o.current and o.current.adef.get("special", "") == "order_food" \
				or o.queue.any(func(q): return q.adef.get("special", "") == "order_food"))):
		var order := _order_action(sim)
		if order:
			sim.enqueue(order)
			return

	# casa sporca (piatti marci, giornali vecchi, pozzanghere): se non ha bisogni urgenti
	# ci pensa anche se avrebbe altro da fare, prima le cose che marciscono
	var chore := _chore(sim)
	if chore != null:
		var urgent := float(sim.needs.get("fame", 100.0)) < 25.0 or float(sim.needs.get("vescica", 100.0)) < 20.0 or float(sim.needs.get("energia", 100.0)) < 18.0
		if not urgent and (best == null or randf() < clampf(_mess(sim.lot) * 0.12, 0.0, 0.7)):
			sim.enqueue(chore)
			return

	# se va tutto bene, pulisce le pozzanghere e lava i piatti
	if best == null and not sim.lot.puddles.is_empty():
		var c: Vector2i = sim.lot.puddles.keys()[0]
		best = SimAction.clean(c, true)
	if best == null and not sim.lot.plates.is_empty() and randf() < 0.6:
		best = SimAction.wash(sim.lot.plates[0], true)
	# cibo marcio nel frigo, pattumiera piena: se ne occupa chi è libero
	if best == null and randf() < 0.35:
		for f in (Game.piani.all_furniture() if Game.piani else sim.lot.furniture):
			if f.def_id == "frigorifero" and Cucina.has_spoiled():
				for x in Cucina.trash_chain(sim, f):
					x.autonomous = true
					sim.queue.append(x)
				sim.queue_changed.emit()
				return
			if f.def_id == "cestino" and int(f.get_meta("fill", 0)) >= Cucina.BIN_SIZE:
				for x in Cucina.empty_bin_chain(sim, f):
					x.autonomous = true
					sim.queue.append(x)
				sim.queue_changed.emit()
				return

	if best:
		sim.enqueue(best)


static func _groceries_waiting(sim: Sim) -> bool:
	for f in (Game.piani.all_furniture() if Game.piani else sim.lot.furniture):
		if f.def_id == "pacco_spesa":
			return true
	return false


## L'azione per ordinare la spesa sul telefono o sul computer più vicino, libero.
static func _order_action(sim: Sim) -> SimAction:
	var best: SimAction = null
	var bd := INF
	for f in (Game.piani.all_furniture() if Game.piani else sim.lot.furniture):
		if f.def.get("needs_chair", false) and (Piani.lot_of(f) == null or Piani.lot_of(f).pc_chair(f) == null):
			continue
		if not f.is_free_for(sim) or f.has_meta("guasto"):
			continue
		if f.def_id == "computer" and Game.director and Game.director.hacker and Game.director.hacker.pc_blocked:
			continue
		for ad in f.def.actions:
			if ad.get("special", "") == "order_food":
				var d := Vector2(sim.cell).distance_to(f.center())
				if d < bd:
					bd = d
					best = SimAction.use(f, ad, true)
	return best


static func _score(sim: Sim, fx: Dictionary) -> float:
	var s := 0.0
	for k in fx:
		var gain: float = fx[k]
		if gain <= 0.0:
			continue
		var v: float = sim.needs[k]
		if v >= THRESHOLD:
			continue
		var deficit := 100.0 - v
		s += deficit * gain * (2.5 if v < 30.0 else 1.0)
	return s


## Quanto è in disordine la casa (pesa di più quello che marcisce).
static func _mess(lot: Lot) -> float:
	var m := lot.puddles.size() * 3.0
	for n in lot.plates:
		if is_instance_valid(n):
			m += 2.5 if bool(n.get_meta("rot", false)) else 1.0
	for n in lot.papers:
		if is_instance_valid(n) and bool(n.get_meta("rot", false)):
			m += 1.5
	return m


## La faccenda più utile: piatto marcio, giornale marcio, pozzanghera, piatto sporco
## (che nessun altro stia già facendo).
static func _chore(sim: Sim) -> SimAction:
	var lot: Lot = sim.lot
	# chi è ordinato mette a posto prima, chi è disordinato lascia correre di più
	var tidy := 1.0 if sim.npc else 1.6 - 0.12 * SimLook.pers(sim.look, "ordinato")
	if _mess(lot) < 2.5 * tidy:
		return null
	var taken := func(n) -> bool:
		return Game.sims.any(func(o): return o != sim and is_instance_valid(o) and (o.current and o.current.plate == n or o.queue.any(func(q): return q.plate == n)))
	var best: Node3D = null
	var bd := INF
	for n in lot.plates:
		if is_instance_valid(n) and bool(n.get_meta("rot", false)) and not taken.call(n):
			var d := Vector2(sim.position.x, sim.position.z).distance_to(Vector2(n.position.x, n.position.z))
			if d < bd:
				bd = d
				best = n
	if best:
		return SimAction.wash(best, true)
	for n in lot.papers:
		if is_instance_valid(n) and bool(n.get_meta("rot", false)) and not taken.call(n):
			var pa := SimAction.paper(n, "trash")
			pa.autonomous = true
			return pa
	if not lot.puddles.is_empty():
		return SimAction.clean(lot.puddles.keys()[0], true)
	for n in lot.plates:
		if is_instance_valid(n) and not taken.call(n):
			return SimAction.wash(n, true)
	return null
