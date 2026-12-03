class_name Giardino
extends RefCounted
## Orto e giardino: alberi, ortaggi, piante e fiori si piantano in modalità
## Costruisci. Alberi solo all'aperto, non si annaffiano e non muoiono; ortaggi,
## piante e fiori vanno annaffiati spesso, altrimenti seccano. Dopo circa una
## settimana alberi da frutto e ortaggi danno il primo raccolto, poi a intervalli.
## Il raccolto si porta in frigo (provviste) oppure si vende.
## Piante e fiori sul pavimento diventano piante in vaso; sul prato tornano normali
## (tenendo premuto Shift restano in vaso anche fuori).

const GROW_DAYS := 7.0
const DRY_DAYS := 2.5          # senza acqua per così tanto, la pianta secca
const RIPE_DAYS := 4.0         # frutti non raccolti per così tanto cadono e marciscono
const POT_H := 0.34

## Ordine nel pannello Costruisci > Giardino.
const IDS := ["albero_melo", "albero_ciliegio", "albero_quercia", "albero_abete",
	"orto_pomodori", "orto_zucchine", "orto_lattuga", "cespuglio", "felce", "fiori_rose", "fiori_girasoli", "fiori_tulipani"]


static func info(f: Furniture) -> Dictionary:
	return f.def.get("garden", {})


static func is_tree(id: String) -> bool:
	return str(Catalog.DEFS.get(id, {}).get("garden", {}).get("kind", "")).begins_with("tree")


static func needs_water(f: Furniture) -> bool:
	return not is_tree(f.def_id)


static func produces(f: Furniture) -> bool:
	return info(f).has("produce")


static func new_state() -> Dictionary:
	return {"age": 0.0, "water": 1.0, "dead": false, "ripe": false, "next": GROW_DAYS * 1440.0, "ripe_at": 0.0}


static func ensure(f: Furniture) -> void:
	if f.plant.is_empty():
		f.plant = new_state()


static func growth(f: Furniture) -> float:
	return clampf(0.35 + 0.65 * float(f.plant.get("age", 0.0)) / (GROW_DAYS * 1440.0), 0.35, 1.0)


# --- tempo ----------------------------------------------------------------------

static func tick(lot: Lot, dm: float) -> void:
	for f in lot.furniture:
		if not f.def.has("garden"):
			continue
		ensure(f)
		var p := f.plant
		if p.dead:
			continue
		var g0 := snappedf(growth(f), 0.05)
		var was_ripe: bool = p.ripe
		if p.has("wet_until") and Game.minutes >= float(p.wet_until):
			p.erase("wet_until")    # la terra si asciuga
			f.update_plant()
		p.age = float(p.age) + dm
		if needs_water(f):
			p.water = float(p.water) - dm / (DRY_DAYS * 1440.0)
			if float(p.water) <= 0.0:
				p.dead = true
				p.ripe = false
				Game.notify("%s si è seccata: andava annaffiata." % f.def.name)
				f.update_plant()
				continue
		if produces(f):
			if not p.ripe and float(p.age) >= float(p.next):
				p.ripe = true
				p.ripe_at = float(p.age)
				Game.notify("%s: è ora di raccogliere." % f.def.name)
			elif p.ripe and float(p.age) - float(p.ripe_at) > RIPE_DAYS * 1440.0:
				# nessuno l'ha raccolto: cade e marcisce
				p.ripe = false
				p.next = float(p.age) + float(info(f).every) * 1440.0
		if snappedf(growth(f), 0.05) != g0 or was_ripe != p.ripe:
			f.update_plant()


## Evento: le piante seccano di colpo (il Signor Mezzanotte, la notte eterna...).
static func wither(lot: Lot, chance: float) -> void:
	for f in lot.furniture:
		if f.def.has("garden") and needs_water(f) and randf() < chance:
			ensure(f)
			f.plant.water = minf(float(f.plant.water), 0.08)


# --- azioni -------------------------------------------------------------------

## Voci del menù per una pianta, a seconda del suo stato.
static func menu(f: Furniture) -> Array:
	ensure(f)
	var p := f.plant
	var out: Array = []
	var gi := info(f)
	if p.dead:
		out.append({"id": "sostituisci", "label": "Sostituisci la pianta (%s)" % Game.format_money(int(f.def.price)), "dur": 8.0, "fx": {},
			"use": "near", "pose": "harvest", "special": "replant", "skill": "giardinaggio", "skill_rate": 0.01})
		return out
	if needs_water(f):
		out.append({"id": "annaffia", "label": "Annaffia (%d%%)" % int(clampf(float(p.water), 0.0, 1.0) * 100.0), "dur": 6.0, "fx": {},
			"use": "near", "pose": "water", "prop": "annaffiatoio", "special": "water", "skill": "giardinaggio", "skill_rate": 0.012})
	if produces(f):
		if p.ripe:
			out.append({"id": "raccogli", "label": "Raccogli e metti in frigo", "dur": 12.0, "fx": {"divertimento": 0.2},
				"use": "near", "pose": "harvest", "special": "harvest", "skill": "giardinaggio", "skill_rate": 0.015})
			out.append({"id": "vendi_raccolto", "label": "Raccogli e vendi (%s)" % Game.format_money(sell_value(f, null)), "dur": 12.0, "fx": {"divertimento": 0.2},
				"use": "near", "pose": "harvest", "special": "harvest_sell", "skill": "giardinaggio", "skill_rate": 0.015})
		else:
			var left := (float(p.next) - float(p.age)) / 1440.0
			out.append({"id": "guarda_pianta", "label": "Raccolto tra %d giorni" % maxi(1, int(ceil(left))), "dur": 3.0, "fx": {"divertimento": 0.1}, "use": "near", "pose": "use"})
	elif not needs_water(f):
		out.append({"id": "ammira", "label": "Ammira l'albero", "dur": 10.0, "fx": {"divertimento": 0.3, "comfort": 0.2}, "use": "near", "pose": "use"})
	return out


static func harvest_units(f: Furniture, sim) -> int:
	var bonus := 0
	if sim:
		bonus = int(float(sim.skills.get("giardinaggio", 0.0)) / 3.0)
	return int(info(f).get("yield", 3)) + bonus


static func sell_value(f: Furniture, sim) -> int:
	return harvest_units(f, sim) * int(info(f).get("sell", 8))


## Finita l'azione del Sim su una pianta. Restituisce le porzioni raccolte da
## portare in frigo (0 se non c'è niente da portare).
static func on_special(sim, f: Furniture, special: String) -> int:
	ensure(f)
	var p := f.plant
	match special:
		"water":
			p.water = 1.0
			p.wet_until = Game.minutes + 240.0
			SimLife.deed(sim, "use", "annaffia")
		"replant":
			if Game.spend(int(f.def.price)):
				f.plant = new_state()
				Game.notify("%s ha piantato una nuova %s." % [sim.sim_name, str(f.def.name).to_lower()])
		"harvest", "harvest_sell":
			if not p.ripe:
				return 0
			p.ripe = false
			p.next = float(p.age) + float(info(f).every) * 1440.0
			var n := harvest_units(f, sim)
			SimLife.bump(sim, "raccolti")
			SimLife.deed(sim, "use", "raccogli")
			if special == "harvest_sell":
				var gain := sell_value(f, sim)
				Game.earn(gain)
				Game.notify("%s ha venduto il raccolto di %s: %s." % [sim.sim_name, str(f.def.name).to_lower(), Game.format_money(gain)])
			else:
				f.update_plant()
				return n
	f.update_plant()
	return 0


# --- aspetto ----------------------------------------------------------------------

static func refresh_visual(f: Furniture) -> void:
	if not f.def.has("garden"):
		return
	ensure(f)
	var p := f.plant
	var g := 1.0 if f.ghost else growth(f)
	var lift := POT_H if f.potted else 0.0
	for mi in f.get_meshes():
		var tag: String = mi.get_meta("g", "")
		var base: Vector3 = mi.get_meta("base_pos", mi.position)
		mi.set_meta("base_pos", base)
		match tag:
			"pot":
				mi.visible = f.potted
			"soil":
				mi.visible = not f.potted
				if not mi.has_meta("dry_mat"):
					mi.set_meta("dry_mat", mi.material_override)
				mi.material_override = Ps1.mat(Color("#33210f")) if Game.minutes < float(p.get("wet_until", 0.0)) else mi.get_meta("dry_mat")
			"plant", "flower":
				mi.visible = not p.dead
				mi.scale = Vector3.ONE * g
				mi.position = Vector3(base.x * g, base.y * g + lift, base.z * g)
			"fruit":
				mi.visible = p.ripe and not p.dead
				mi.scale = Vector3.ONE * g
				mi.position = Vector3(base.x * g, base.y * g + lift, base.z * g)
			"dead":
				mi.visible = p.dead
				mi.position = Vector3(base.x, base.y + lift, base.z)
