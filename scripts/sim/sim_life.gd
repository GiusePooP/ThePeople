class_name SimLife
extends RefCounted
## La "vita interiore" di un Sim: abilità, desideri e paure, ricordi e
## statistiche. Dati tenuti nel Sim; qui le regole.

const SKILLS := [
	{"id": "cucina", "label": "Cucina"},
	{"id": "manualita", "label": "Manualità"},
	{"id": "carisma", "label": "Carisma"},
	{"id": "fisico", "label": "Fisico"},
	{"id": "logica", "label": "Logica"},
	{"id": "creativita", "label": "Creatività"},
	{"id": "pulizia", "label": "Pulizia"},
	{"id": "giardinaggio", "label": "Giardinaggio"},
]
const MAX_SKILL := 10.0
const MAX_MEMORIES := 40
const STAT_LABELS := {
	"pasti": "Pasti cucinati", "giornali": "Giornali letti", "lavoro": "Giornate di lavoro",
	"spaventi": "Spaventi presi", "eventi": "Eventi sopravvissuti", "desideri": "Desideri realizzati",
	"raccolti": "Raccolti dell'orto",
}

## Desideri possibili: [id, testo, condizione (Callable sim -> bool) facoltativa].
## Gli id "use:<azione>" si realizzano finendo quell'azione; "skill:<id>" salendo di livello.
const USE_WISHES := {
	"cucina": "Cucinare un buon pasto", "balla": "Ballare a tutto volume", "stelle": "Guardare le stelle",
	"bagno": "Fare un bagno rilassante", "gioca": "Giocare al computer", "giornale": "Leggere il giornale",
	"chiama": "Sentire un amico al telefono", "dipingi": "Dipingere un quadro", "scacchi": "Fare una partita a scacchi",
	"pesi": "Allenarsi coi pesi", "suona": "Suonare il pianoforte", "ripara": "Aggiustare qualcosa al banco da lavoro",
	"leggi": "Leggere un libro", "guarda": "Guardare la TV",
	"annaffia": "Curare l'orto", "raccogli": "Raccogliere i frutti dell'orto",
}
const FEARS := {
	"ghost": "Vedere un fantasma", "shadow": "Restare al buio con qualcuno là fuori", "alien": "Essere rapito dagli alieni",
	"fired": "Essere licenziato", "dirty": "Vivere in una casa sporca", "death": "Perdere qualcuno della famiglia",
	"alone": "Sentirsi solo", "bills": "Bollette non pagate", "knock": "Qualcuno che bussa di notte",
}


static func new_skills() -> Dictionary:
	var d := {}
	for s in SKILLS:
		d[s.id] = 0.0
	return d


static func skill_label(id: String) -> String:
	for s in SKILLS:
		if s.id == id:
			return s.label
	return id


## Fa crescere un'abilità; restituisce true se ha superato un livello intero.
const SKILL_SPEED := 0.354


static func train(sim, id: String, amount: float) -> bool:
	if not sim.skills.has(id):
		return false
	var before: float = sim.skills[id]
	if before >= MAX_SKILL:
		return false
	# ritmo: con un'attività tipica (skill_rate 0.02) servono ~50 ore da 0 a 10,
	# il primo punto in 2-3 ore, l'ultimo in quasi 8
	var after := minf(MAX_SKILL, before + amount * SKILL_SPEED / (1.0 + before * 0.25))
	sim.skills[id] = after
	if int(after) > int(before) and not sim.is_fake and not sim.npc:
		var lvl := int(after)
		Game.notify("%s ha raggiunto il livello %d di %s." % [sim.sim_name, lvl, skill_label(id)])
		remember(sim, "Livello %d di %s." % [lvl, skill_label(id)], true)
		deed(sim, "skill", id)
		if lvl == 5 or lvl == 10:
			Servizi.letter("Lettera dal Comune", "«Il Comune si congratula con %s per i traguardi raggiunti in %s. Ecco un riconoscimento per il suo impegno.»" % [sim.sim_name, skill_label(id)], 100 if lvl == 5 else 300)
		return true
	return false


static func remember(sim, text: String, good: bool) -> void:
	if sim.is_fake:
		return
	sim.memories.push_front({"d": Game.day() + 1, "t": text, "g": good})
	if sim.memories.size() > MAX_MEMORIES:
		sim.memories.resize(MAX_MEMORIES)


static func bump(sim, stat: String, n: int = 1) -> void:
	sim.stats[stat] = int(sim.stats.get(stat, 0)) + n


# --- desideri e paure --------------------------------------------------------

## Completa la lista: 3 desideri e 2 paure, scelti in base alla situazione.
static func refresh(sim) -> void:
	var pool: Array = []
	var lot: Lot = sim.lot
	var have := {}
	if lot:
		for f in lot.furniture:
			for ad in f.def.actions:
				have[ad.id] = true
	have["giornale"] = true
	for k in USE_WISHES:
		if have.has(k):
			pool.append({"id": "use:" + k, "t": USE_WISHES[k]})
	for s in SKILLS:
		pool.append({"id": "skill:" + s.id, "t": "Migliorare in %s" % s.label})
	for o in Game.sims:
		if o != sim and not o.is_fake:
			pool.append({"id": "social:" + o.sim_name, "t": "Passare del tempo con %s" % o.sim_name})
	pool.append({"id": "social:vicino", "t": "Fare due chiacchiere con un vicino"})
	pool.append({"id": "buy", "t": "Comprare qualcosa di nuovo per la casa"})
	var target := (int(Game.money / 1000.0) + 2) * 1000
	pool.append({"id": "money:%d" % target, "t": "Avere %s da parte" % Game.format_money(target)})
	if sim.job.is_empty():
		pool.append({"id": "job", "t": "Trovare un lavoro"})
	else:
		pool.append({"id": "promotion", "t": "Ottenere una promozione"})
	var taken: Array = sim.wishes.map(func(w): return w.id)
	pool = pool.filter(func(w): return not taken.has(w.id))
	pool.shuffle()
	while sim.wishes.size() < 3 and not pool.is_empty():
		sim.wishes.append(pool.pop_back())
	var fpool: Array = []
	for k in FEARS:
		if k == "fired" and sim.job.is_empty():
			continue
		fpool.append({"id": k, "t": FEARS[k]})
	var ftaken: Array = sim.fears.map(func(w): return w.id)
	fpool = fpool.filter(func(w): return not ftaken.has(w.id))
	fpool.shuffle()
	var nf := 3 if sim.look.get("trait", "") == "fifone" else 2
	while sim.fears.size() < nf and not fpool.is_empty():
		sim.fears.append(fpool.pop_back())


## Qualcosa è successo al Sim: controlla desideri e paure.
static func deed(sim, kind: String, arg: String = "") -> void:
	var key := kind if arg == "" else "%s:%s" % [kind, arg]
	for w in sim.wishes.duplicate():
		if w.id == key:
			_wish_done(sim, w)
	for f in sim.fears.duplicate():
		if f.id == key or f.id == kind:
			_fear_done(sim, f)


## Controlli periodici (soldi, solitudine, casa sporca).
static func check(sim) -> void:
	for w in sim.wishes.duplicate():
		if w.id.begins_with("money:") and Game.money >= int(w.id.substr(6)):
			_wish_done(sim, w)
	if sim.needs.sociale < 8.0:
		deed(sim, "alone")
	if sim.lot and sim.lot.plates.size() + sim.lot.puddles.size() >= 4:
		deed(sim, "dirty")


static func _wish_done(sim, w: Dictionary) -> void:
	if sim.is_fake or sim.npc:
		sim.wishes.erase(w)
		return
	sim.wishes.erase(w)
	sim.add_mood(25.0, 8.0 * 60.0)
	sim.sanity = minf(100.0, sim.sanity + 10.0)
	bump(sim, "desideri")
	remember(sim, "Desiderio realizzato: %s." % w.t.to_lower(), true)
	Game.notify("%s è felice: «%s» si è avverato!" % [sim.sim_name, w.t])
	refresh(sim)


static func _fear_done(sim, f: Dictionary) -> void:
	if sim.is_fake or sim.npc:
		sim.fears.erase(f)
		return
	sim.fears.erase(f)
	sim.add_mood(-25.0, 8.0 * 60.0)
	sim.lose_sanity(8.0, "")
	remember(sim, "La sua paura si è avverata: %s." % f.t.to_lower(), false)
	Game.notify("La peggiore paura di %s si è avverata: %s." % [sim.sim_name, f.t.to_lower()])
	refresh(sim)
