class_name CucinaStato
extends RefCounted
## Quello che resta in giro mentre si cucina e si mangia, e cosa ci succede col tempo.
## - Il tagliere con gli ingredienti tagliati resta sul piano di lavoro: si può
##   riprendere a cucinare, ma fuori dal frigo dopo qualche ora marcisce.
## - La padella resta sul fornello: si riprende da dove si era. Se il fornello resta
##   acceso senza nessuno a guardare, prima o poi prende fuoco.
## - Il piatto lasciato a metà si può finire; poi si fredda e va a male.
## - I piatti sporchi dopo un giorno marciscono; i giornali per terra anche.

const BOARD_ROT := 240.0        # minuti fuori dal frigo prima che il tagliere vada a male
const PAN_ROT := 720.0          # la padella spenta col cibo dentro (12 ore)
const PAN_FIRE_AFTER := 15.0    # minuti di fornello acceso senza nessuno prima del rischio
const PAN_FIRE_P := 0.006       # probabilità al minuto, dopo
const PLATE_FULL_ROT := 720.0     # 12 ore: un piatto cucinato fuori dal frigo
const PLATE_DIRTY_ROT := 1440.0
const PAPER_ROT := 1440.0
const TINKER_FIRE := 0.08       # smanettare col fornello

const RESUME_COOK := {"id": "riprendi_cucina", "label": "Continua a cucinare", "dur": 2.0, "fx": {}, "use": "near", "pose": "use", "expand": "resume"}
const TOSS_BOARD := {"id": "butta_tagliere", "label": "Butta gli ingredienti andati a male", "dur": 3.0, "fx": {}, "use": "near", "pose": "use", "special": "toss_board"}
const PAN_OFF := {"id": "spegni_fornello", "label": "Spegni il fornello", "dur": 1.0, "fx": {}, "use": "near", "pose": "use", "special": "pan_off"}
const TOSS_PAN := {"id": "butta_padella", "label": "Butta il cibo della padella", "dur": 3.0, "fx": {}, "use": "near", "pose": "use", "special": "toss_pan"}


# --- tagliere -----------------------------------------------------------------------

static func set_board(counter: Furniture, chain: String, meal: float, rem: float) -> void:
	if not is_instance_valid(counter):
		return
	var old: Dictionary = counter.get_meta("tagliere", {})
	counter.set_meta("tagliere", {"t": float(old.get("t", Game.minutes)), "chain": chain, "meal": meal, "rem": maxf(0.0, rem), "rot": false})
	counter.refresh_meta_parts()


## Prende il tagliere dal piano di lavoro (per metterlo in padella o nel piatto).
static func take_board(counter: Furniture) -> Dictionary:
	if not is_instance_valid(counter) or not counter.has_meta("tagliere"):
		return {}
	var d: Dictionary = counter.get_meta("tagliere")
	counter.remove_meta("tagliere")
	counter.refresh_meta_parts()
	counter.set_stink(false)
	return d


static func board_ok(f: Furniture) -> bool:
	return is_instance_valid(f) and f.has_meta("tagliere") and not bool((f.get_meta("tagliere") as Dictionary).get("rot", false))


# --- padella ------------------------------------------------------------------------

static func set_pan(stove: Furniture, meal: float, rem: float, on: bool) -> void:
	if not is_instance_valid(stove):
		return
	stove.set_meta("padella", {"t": Game.minutes, "meal": meal, "rem": maxf(1.0, rem), "on": on, "rot": false})
	stove.refresh_meta_parts()
	stove.set_active(on)


static func take_pan(stove: Furniture) -> Dictionary:
	if not is_instance_valid(stove) or not stove.has_meta("padella"):
		return {}
	var d: Dictionary = stove.get_meta("padella")
	stove.remove_meta("padella")
	stove.refresh_meta_parts()
	stove.set_stink(false)
	return d


static func pan_on(f: Furniture) -> bool:
	return is_instance_valid(f) and f.has_meta("padella") and bool((f.get_meta("padella") as Dictionary).get("on", false))


# --- azioni in più nel menù dei mobili ------------------------------------------------

static func extra_actions(f: Furniture) -> Array:
	var out: Array = []
	if f.has_meta("tagliere"):
		out.append(TOSS_BOARD if not board_ok(f) else RESUME_COOK.merged({"label": "Continua a cucinare (ingredienti tagliati)"}, true))
	if f.has_meta("padella"):
		var d: Dictionary = f.get_meta("padella")
		if bool(d.get("rot", false)):
			out.append(TOSS_PAN)
		else:
			out.append(RESUME_COOK)
			if bool(d.get("on", false)):
				out.append(PAN_OFF)
	return out


## Le azioni che riprendono la cucina da dove si era rimasti. [] se non c'è niente.
static func resume_chain(sim: Sim, f: Furniture) -> Array:
	var lot: Lot = Piani.lot_of(f) if Piani.lot_of(f) else sim.lot
	var cid := randi()
	var chain: Array = []
	if f.has_meta("padella"):
		var d: Dictionary = f.get_meta("padella")
		chain.append(_cook_step(sim, f, float(d.meal), float(d.rem)))
	elif board_ok(f):
		var d: Dictionary = f.get_meta("tagliere")
		var meal := float(d.meal)
		if float(d.rem) > 0.5:
			var chop := {"id": "taglia", "label": "Finisci di tagliare", "dur": float(d.rem), "fx": {}, "use": "near", "pose": "chop", "prop": "coltello", "lean": 0.28,
				"skill": "cucina", "skill_rate": 0.01, "chain": str(d.chain), "meal": meal, "resumed": true}
			var c := SimAction.use(f, chop, true)
			c.extra = f
			chain.append(c)
		if str(d.chain) == "pasto":
			chain.append(SimAction.use(f, {"id": "impiatta", "label": "Prepara il piatto", "dur": 2.0, "fx": {}, "use": "near", "pose": "use", "special": "meal", "meal": meal, "board_from": true}, true))
		else:
			var stove := Cucina._nearest(lot, sim, ["fornello"])
			if stove == null:
				Game.notify("Serve un fornello libero per cuocere gli ingredienti.")
				return []
			chain.append(_cook_step(sim, stove, meal, 20.0))
	for x in chain:
		x.chain_id = cid
		x.autonomous = false
	return chain


static func _cook_step(_sim: Sim, stove: Furniture, meal: float, dur: float) -> SimAction:
	var cook := {"id": "cucina", "label": "Cucina un pasto", "dur": dur, "fx": {"divertimento": 0.15}, "use": "near", "pose": "cook", "prop": "mestolo",
		"lean": 0.3, "special": "meal", "meal": meal, "skill": "cucina", "skill_rate": 0.012, "on_stove": true}
	return SimAction.use(stove, cook, true)


# --- piatti -----------------------------------------------------------------------------

## Piatto lasciato a metà: resta pieno, con quanto ne manca.
static func leave_half(lot: Lot, n: Node3D, meal: float, left: float) -> void:
	if not is_instance_valid(n):
		return
	n.set_meta("left", clampf(left, 0.05, 1.0))
	n.set_meta("meal", meal)
	n.set_meta("t", Game.minutes)
	lot.set_plate_food(n, true)
	lot.set_plate_amount(n, left)


static func is_half(n: Node3D) -> bool:
	return is_instance_valid(n) and n.has_meta("left") and not bool(n.get_meta("rot", false))


# --- il tempo passa ------------------------------------------------------------------

## Ogni dieci minuti di gioco (dm = minuti passati).
static func tick(lot: Lot, dm: float) -> void:
	if lot == null:
		return
	var now := Game.minutes
	for f in (Game.piani.all_furniture() if Game.piani else lot.furniture):
		# sedia rimasta scostata senza nessuno vicino che la stia usando: torna accostata
		if is_instance_valid(f) and f.has_part("sedia") and f.occupants().is_empty() and absf(f.part_open("sedia") - f.part_rest("sedia")) > 0.05 \
				and not Game.sims.any(func(s): return is_instance_valid(s) and s._seq != null and s.position.distance_to(f.position) < 2.5):
			f.close_parts()
	for f in (Game.piani.all_furniture() if Game.piani else lot.furniture):
		if not is_instance_valid(f):
			continue
		if f.has_meta("tagliere"):
			var b: Dictionary = f.get_meta("tagliere")
			var busy: bool = f.occupants().size() > 0
			if busy:
				b.t = now      # chi taglia lo sta usando: il conto parte quando lo lascia
			elif not bool(b.get("rot", false)) and now - float(b.t) > BOARD_ROT:
				b.rot = true
				f.set_stink(true)
				Game.notify("Il tagliere lasciato sul piano di lavoro è andato a male: c'è un odore dolciastro in cucina.")
			f.set_meta("tagliere", b)
		if f.has_meta("padella"):
			var p: Dictionary = f.get_meta("padella")
			var watched: bool = f.occupants().size() > 0
			if watched:
				p.t = now
			elif bool(p.get("on", false)):
				if now - float(p.t) > PAN_FIRE_AFTER:
					var chance := 1.0 - pow(1.0 - PAN_FIRE_P * (1.0 + float(f.get_meta("sporco", 0.0)) / 100.0), dm)
					if randf() < chance:
						_pan_fire(f)
						continue
			elif not bool(p.get("rot", false)) and now - float(p.t) > PAN_ROT:
				p.rot = true
				f.set_stink(true)
				Game.notify("Il cibo lasciato nella padella è andato a male.")
			f.set_meta("padella", p)
	for n in lot.plates.duplicate() + lot.full_plates():
		if not is_instance_valid(n) or n.has_meta("eating"):
			continue
		if not n.has_meta("t"):
			n.set_meta("t", now)
		var age := now - float(n.get_meta("t"))
		if n.has_meta("left"):
			if age > PLATE_FULL_ROT:
				n.remove_meta("left")
				n.set_meta("t", now - PLATE_DIRTY_ROT)   # il cibo rimasto è già marcio
				lot.set_plate_food(n, false)
				lot.set_plate_rot(n, true)
		elif not bool(n.get_meta("rot", false)) and age > PLATE_DIRTY_ROT:
			lot.set_plate_rot(n, true)
	for n in lot.papers:
		if not is_instance_valid(n):
			continue
		if not n.has_meta("t"):
			n.set_meta("t", now)
		if not bool(n.get_meta("rot", false)) and now - float(n.get_meta("t")) > PAPER_ROT:
			lot.set_paper_rot(n)


static func _pan_fire(f: Furniture) -> void:
	var fire = Game.director.module("fuoco") if Game.director else null
	take_pan(f)
	if fire:
		fire.ignite(f)
		Game.notify("La padella dimenticata sul fuoco ha preso fiamma: %s è in fiamme!" % f.def.name.to_lower())
	else:
		f.set_active(false)
		Game.notify("La padella dimenticata sul fuoco si è bruciata. Il cibo è da buttare.")


## Smanettare col fornello: manualità in cambio di un po' di rischio.
static func tinker(sim: Sim, f: Furniture) -> void:
	var risk := maxf(0.02, TINKER_FIRE - (float(sim.skills.get("manualita", 0.0)) - 5.0) * 0.012)
	if randf() < risk:
		var fire = Game.director.module("fuoco") if Game.director else null
		if fire:
			fire.ignite(f)
			Game.notify("%s ha toccato il tubo sbagliato: una fiammata, e %s prende fuoco!" % [sim.sim_name, f.def.name.to_lower()])
			return
	Game.notify("%s smonta e rimonta i bruciatori. Ora la fiamma è più regolare." % sim.sim_name)
