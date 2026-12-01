class_name Autonomy
extends RefCounted
## Libero arbitrio: quando un Sim non ha nulla da fare sceglie da solo
## l'azione che soddisfa meglio i suoi bisogni più bassi, pesata con la distanza.

const THRESHOLD := 70.0


static func choose(sim: Sim) -> void:
	var best_score := 0.0
	var best: SimAction = null

	for f in sim.lot.furniture:
		if f.user != null:
			continue
		for ad in f.def.actions:
			if ad.get("special", "") != "":
				continue
			var s := _score(sim, ad.fx)
			if s <= 0.0:
				continue
			var d := Vector2(sim.cell).distance_to(f.center())
			s /= 1.0 + d * 0.06
			if s > best_score:
				best_score = s
				best = SimAction.use(f, ad, true)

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

	# se va tutto bene, pulisce le pozzanghere
	if best == null and not sim.lot.puddles.is_empty():
		var c: Vector2i = sim.lot.puddles.keys()[0]
		best = SimAction.clean(c, true)

	if best:
		sim.enqueue(best)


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
