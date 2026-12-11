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
				if f.def_id == "tv":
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
