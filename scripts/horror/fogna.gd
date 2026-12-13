class_name Fogna
extends Node
## WC, lavandini, docce e vasche si sporcano a ogni uso e, sporchi, si intasano.
## Si puliscono ("Pulisci") e si sturano ("Sturalo", con la Manualità). Usarli
## intasati provoca la fogna: l'acqua nera risale, trabocca e poi allaga la casa
## cella dopo cella, rompendo gli oggetti che tocca. Fino alla fase 3 basta
## sturare e smettere; dopo serve l'idraulico (dal telefono), poi si pulisce.

const SANITARI := {"wc": "usa", "lavandino": "lava", "doccia": "doccia", "vasca": "bagno"}
const DIRT_USE := {"wc": 9.0, "lavandino": 5.0, "doccia": 6.0, "vasca": 7.0}
const DIRTY := 60.0
const CLOG_CHANCE := 0.12
const CLOG_FEED := 12.0
const PLUMBER_PRICE := 250
const SPREAD := [0, 0, 0, 2, 4, 7]     # nuove celle d'acqua nera all'ora, per fase

var director = null
var key := "fogna"
var curse := "fogna"


func reset() -> void:
	pass


func ph() -> int:
	return director.mal.phase(curse) if director else 0


func _fixtures() -> Array:
	return (Game.piani.all_furniture() if Game.piani else director.lot.furniture).filter(func(f): return SANITARI.has(f.def_id))


static func dirt(f: Furniture) -> float:
	return float(f.get_meta("sporco", 0.0))


static func clogged(f: Furniture) -> bool:
	return bool(f.get_meta("intasato", false))


## Dopo ogni uso: si sporca; sporco, a volte si intasa; intasato, risale l'acqua nera.
func on_used(sim: Sim, f: Furniture, ad: Dictionary) -> void:
	if not SANITARI.has(f.def_id) or ad.get("id", "") != SANITARI[f.def_id]:
		return
	if clogged(f):
		director.provoke_quiet(curse, CLOG_FEED)
		_black_water(f, 1)
		sim.needs.igiene = maxf(0.0, sim.needs.igiene - 25.0)
		sim.add_mood(-8.0, 120.0)
		Game.notify("%s è intasato: l'acqua nera risale e trabocca sul pavimento. Puzza di fogna." % f.def.name)
		return
	f.set_meta("sporco", minf(100.0, dirt(f) + float(DIRT_USE[f.def_id])))
	if dirt(f) >= DIRTY and randf() < CLOG_CHANCE:
		f.set_meta("intasato", true)
		Game.notify("%s si è intasato. L'acqua scende lentissima, gorgogliando. (Sturalo, prima di usarlo ancora.)" % f.def.name)
	elif dirt(f) >= DIRTY and dirt(f) - float(DIRT_USE[f.def_id]) < DIRTY:
		Game.notify("%s è sporco. Andrebbe pulito." % f.def.name)


func action_ok(f: Furniture, ad: Dictionary) -> bool:
	match ad.get("id", ""):
		"pulisci_sanitario":
			return dirt(f) >= 25.0
		"stura":
			return clogged(f)
	return true


func action_label(f: Furniture, ad: Dictionary, label: String) -> String:
	if SANITARI.has(f.def_id) and ad.get("id", "") == SANITARI[f.def_id]:
		if clogged(f):
			return label + " " + Lang.t("(intasato!)")
		if dirt(f) >= DIRTY:
			return label + " " + Lang.t("(sporco)")
	return label


func on_special(sim: Sim, special: String) -> bool:
	var f: Furniture = sim.current.furniture if sim.current and is_instance_valid(sim.current.furniture) else null
	match special:
		"clean_fixture":
			if f:
				f.set_meta("sporco", 0.0)
				sim.needs.igiene = maxf(0.0, sim.needs.igiene - 5.0)
				Game.notify("%s ha pulito %s. Brilla." % [sim.sim_name, f.def.name.to_lower()])
		"unclog":
			if f == null:
				return true
			if randf() < clampf(0.35 + float(sim.skills.get("manualita", 0.0)) * 0.1, 0.35, 0.97):
				f.set_meta("intasato", false)
				f.set_meta("sporco", minf(dirt(f), 40.0))
				Game.notify("%s ha sturato %s. Dallo scarico è uscito qualcosa di nero e peloso. Meglio non sapere." % [sim.sim_name, f.def.name.to_lower()])
			else:
				Game.notify("%s ci prova per mezz'ora, ma lo scarico resta intasato. (Serve più Manualità, o l'idraulico.)" % sim.sim_name)
		"plumber":
			if not Game.spend(PLUMBER_PRICE):
				Game.notify("L'idraulico costa %s. Non ci sono abbastanza soldi." % Game.format_money(PLUMBER_PRICE))
				return true
			SimLife.remember(sim, "Ha chiamato l'idraulico.", true)
			# va a ogni sanitario intasato, rotto o sporco e lo sistema (sempre)
			var jobs: Array = _fixtures().filter(func(x): return bool(x.get_meta("intasato", false)) or x.has_meta("guasto") or dirt(x) > 30.0)
			var fix := func(x: Furniture):
				x.set_meta("intasato", false)
				x.set_meta("sporco", 0.0)
				x.remove_meta("guasto")
			var cursed := ph() >= 1
			var finish := func():
				for x in _fixtures():
					fix.call(x)
				if cursed and director.mal.phase(curse) >= 1:
					director.resolve(curse, "L'idraulico ha smontato i tubi, tirato fuori metri di qualcosa che non nomina e rimontato tutto. «Ora l'acqua scende.» Il pavimento, però, va pulito.")
				else:
					Game.notify("L'idraulico ha finito: tutti gli scarichi funzionano.")
			if jobs.is_empty() and not cursed:
				Game.notify("L'idraulico controlla tutto per telefono: è tutto a posto. La chiamata si paga lo stesso.")
				return true
			if jobs.is_empty():
				jobs = _fixtures().slice(0, 1)
			Game.notify("L'idraulico sta arrivando.")
			if Visite.q == null:
				finish.call()
				return true
			Visite.technician("idraulico", jobs, fix, finish)
		_:
			return false
	return true


func on_hour(_day: int, hour: int) -> void:
	var p := ph()
	if p == 0:
		return
	var home: bool = director.someone_home()
	var fx := _fixtures()
	if fx.is_empty():
		return
	if p >= 1 and home and randf() < 0.08 * p:
		director._note(["Dagli scarichi sale un gorgoglio, come se qualcuno respirasse nei tubi.", "In bagno puzza di fogna, anche con la finestra aperta.", "L'acqua del lavandino esce scura per qualche secondo.", "Dallo scarico della doccia è uscito uno scarafaggio bianco."].pick_random())
	if p >= 2 and randf() < 0.15 * p:
		_black_water(fx.pick_random(), 1)
	if p >= 3:
		_spread(SPREAD[p])
	# l'acqua nera rovina quello che tocca
	if p >= 4 and randf() < 0.25:
		_ruin()
	if p >= 5 and home and hour % 3 == 0:
		for s in Game.sims:
			if not s.dead and not s.npc and not s.at_work and s.visible and s.lot.puddles.has(s.cell):
				s.needs.igiene = maxf(0.0, s.needs.igiene - 10.0)
				s.lose_sanity(2.0, "")


## Acqua nera vicino a un sanitario.
func _black_water(f: Furniture, n: int) -> void:
	var l: Lot = Piani.lot_of(f) if Piani.lot_of(f) else director.lot
	var cells: Array = l.access_cells_for(f)
	if cells.is_empty():
		cells = [f.anchor]
	for i in n:
		var c: Vector2i = cells.pick_random()
		l.add_puddle(c, true)


## L'allagamento: l'acqua nera si allarga alle celle vicine.
func _spread(n: int) -> void:
	for l in (Game.piani.levels.values() if Game.piani else [director.lot]):
		var dark: Array = l.puddles.keys().filter(func(c): return l.puddles[c].has_meta("dark"))
		if dark.is_empty():
			continue
		var added := 0
		dark.shuffle()
		for c in dark:
			for d in [Vector2i(1, 0), Vector2i(-1, 0), Vector2i(0, 1), Vector2i(0, -1)]:
				var nc: Vector2i = c + d
				if added >= n:
					return
				if l.puddles.has(nc) or not l.floors.has(nc) or not l.is_indoor(nc):
					continue
				var e := Lot.edge_between(c, nc)
				if l.walls.has(e) and l.walls[e].type != "door":
					continue     # i muri la fermano, le porte no
				l.add_puddle(nc, true)
				added += 1


## Un oggetto sull'acqua nera si rovina (si guasta, va riparato).
func _ruin() -> void:
	for l in (Game.piani.levels.values() if Game.piani else [director.lot]):
		var hit: Array = l.furniture.filter(func(f): return not f.has_meta("guasto") and f.def_id in Hacker.BREAKABLE + ["computer", "pianoforte", "letto", "divano"] \
				and l.puddles.has(f.anchor) and l.puddles[f.anchor].has_meta("dark"))
		if not hit.is_empty():
			var f: Furniture = hit.pick_random()
			f.set_meta("guasto", true)
			f.set_active(false)
			director._note("L'acqua nera ha rovinato %s. Va riparato." % f.def.name.to_lower())
			return


func on_resolved() -> void:
	pass


func serialize() -> Dictionary:
	return {}


func deserialize(_d: Dictionary) -> void:
	pass
