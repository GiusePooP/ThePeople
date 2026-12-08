class_name BambolaModulo
extends Node
## Il banco da lavoro e le bambole (0.9.6).
## "Costruisci qualcosa" al banco fa uscire un oggetto a caso: sedia, lampada,
## cavallino, casetta per uccelli, scultura... o una bambola. Quasi sempre è una
## bambola qualunque (ci si gioca: Sociale e Divertimento).
## Raramente è MALEDETTA: sale tenendola in casa e, di più, giocandoci. È fastidiosa,
## non assassina: si gira, cambia stanza, ride di notte, si fa trovare sul letto,
## nasconde le cose, sveglia, ruba il cibo. Dalla fase 4, se la si butta, torna.
## Rarissimamente è il BAMBOLOTTO: di notte si muove piano verso un Sim e, se lo
## raggiunge, c'è una lotta (conta il Fisico; si rischia poco di morire, ma ne
## esce male; ogni tanto lo si distrugge).
## Si risolvono bruciandole di giorno: di notte scappano dalle fiamme.

const BUILD := [["sedia", 20], ["lampada", 14], ["giocattolo", 20], ["casetta_uccelli", 14], ["scultura", 8], ["bambola", 24]]
const CURSED := 1.0 / 6.0
const KILLER := 1.0 / 30.0
const HOUSE_FEED := 0.25        # all'ora, solo perché è in casa
const PLAY_FEED := 6.0          # all'ora di gioco
const NIGHT_ESCAPE := 0.85
const WIN_BASE := 0.25
const DEATH := 0.1
const BREAK := 0.15

var director = null
var key := "bambola"
var curse := "bambola"
var comes_back := false        # buttata in fase 4-5: il mattino dopo è di nuovo in casa
var _walker: HorrorEntity
var _walker_doll: Furniture
var _walker_done := false


func reset() -> void:
	comes_back = false
	_stop_walker()


func ph() -> int:
	return director.mal.phase(curse) if director else 0


func _all() -> Array:
	return Game.piani.all_furniture() if Game.piani else director.lot.furniture


static func kind(f: Furniture) -> String:
	if f.def_id == "bambolotto":
		return "assassina"
	return str(f.get_meta("bambola", "normale")) if f.def_id == "bambola" else ""


func cursed_doll() -> Furniture:
	for f in _all():
		if kind(f) == "maledetta":
			return f
	return null


func killer_doll() -> Furniture:
	for f in _all():
		if kind(f) == "assassina":
			return f
	return null


static func night() -> bool:
	var h := Game.hour_f()
	return h >= 21.0 or h < 6.0


func _lot_of(f: Furniture) -> Lot:
	return Piani.lot_of(f) if Piani.lot_of(f) else director.lot


# --- il banco da lavoro -------------------------------------------------------

func on_special(sim: Sim, special: String) -> bool:
	var f: Furniture = sim.current.furniture if sim.current and is_instance_valid(sim.current.furniture) else null
	match special:
		"build_random":
			if f:
				build(sim, f)
		"sell_doll":
			if f:
				_sell(sim, f)
		"burn_doll":
			if f:
				_burn(sim, f)
		_:
			return false
	return true


func _pick_build() -> String:
	var tot := 0
	for b in BUILD:
		tot += int(b[1])
	var r := randi() % tot
	for b in BUILD:
		r -= int(b[1])
		if r < 0:
			return b[0]
	return "giocattolo"


## Costruisce un oggetto a caso e lo mette accanto al banco (se non c'è posto, lo vende).
func build(sim: Sim, bench: Furniture, forced: String = "", forced_kind: String = "") -> Furniture:
	var id := forced if forced != "" else _pick_build()
	var dk := forced_kind
	if id == "bambola" and dk == "":
		var r := randf()
		dk = "assassina" if r < KILLER else ("maledetta" if r < KILLER + CURSED else "normale")
	if dk == "assassina":
		id = "bambolotto"
	var l := _lot_of(bench)
	var made: Furniture = null
	for rad in range(1, 5):
		var cells: Array = []
		for dx in range(-rad, rad + 1):
			for dy in range(-rad, rad + 1):
				cells.append(bench.anchor + Vector2i(dx, dy))
		cells.shuffle()
		for c in cells:
			if l.placement_error(id, c, randi() % 4) == "":
				made = l.place_furniture(id, c, randi() % 4)
				break
		if made:
			break
	var nm: String = Catalog.DEFS[id].name
	SimLife.remember(sim, "Ha costruito: %s." % nm.to_lower(), true)
	if made == null:
		var gain := int(float(Catalog.DEFS[id].price) * 0.5 * (1.0 + float(sim.skills.get("manualita", 0.0)) * 0.1))
		Game.earn(gain)
		Game.notify("%s ha costruito %s, ma in casa non c'è posto: l'ha venduto per %s." % [sim.sim_name, nm.to_lower(), Game.format_money(gain)])
		return null
	if id == "bambola":
		made.set_meta("bambola", dk)
	if dk != "":
		made.set_meta("nata", Game.minutes)
	Game.notify("%s ha costruito %s. È venuto bene." % [sim.sim_name, nm.to_lower()] if dk != "assassina" else "%s ha costruito un bambolotto vestito da marinaio. Non ricorda di avergli dipinto quel sorriso." % sim.sim_name)
	return made


# --- la bambola maledetta -----------------------------------------------------

func on_action_tick(_sim: Sim, a: SimAction, dm: float) -> void:
	if not is_instance_valid(a.furniture) or kind(a.furniture) != "maledetta":
		return
	if a.adef.get("id", "") in ["gioca_bambola", "pettina"]:
		director.provoke_quiet(curse, PLAY_FEED / 60.0 * dm)


func on_hour(_day: int, hour: int) -> void:
	var doll := cursed_doll()
	if doll == null and comes_back and hour == 7:
		_return_doll()
		doll = cursed_doll()
	if doll:
		director.provoke_quiet(curse, HOUSE_FEED)
		_pranks(doll, hour)
	_killer_hour(hour)


func _pranks(doll: Furniture, hour: int) -> void:
	var p := ph()
	if p == 0 or not director.someone_home():
		return
	var nt := hour >= 21 or hour < 6
	match p:
		1:
			if randf() < 0.1:
				doll.rotation.y += PI * 0.5 * (1 if randf() < 0.5 else -1)
				director._note("La bambola è girata verso di te. Prima guardava il muro.")
		2:
			if randf() < 0.1:
				_relocate(doll)
				director._note("La bambola non è più dove l'avevate lasciata. È in un'altra stanza, seduta composta.")
			elif nt and randf() < 0.15:
				Audio.sfx_at(doll, doll.global_position + Vector3(0, 0.4, 0), "risatina", 0.0, 1.4)
				director._note("Di notte, dalla stanza della bambola, una risatina di bambina.")
		3:
			if hour == 7:
				var sleepers: Array = Game.sims.filter(func(s): return not s.dead and not s.npc and not s.at_work)
				if not sleepers.is_empty():
					var s: Sim = sleepers.pick_random()
					doll = _relocate(doll, s.cell)
					s.lose_sanity(4.0, "")
					director._note("%s si sveglia e la bambola è lì, accanto al cuscino. Lo guarda." % s.sim_name)
			elif randf() < 0.12:
				director._move_something()
		_:
			if randf() < (0.2 if p == 4 else 0.35):
				_prank(doll, nt)


## Fase 4-5: un dispetto. Toglie sanità mentale a chi è in casa.
func _prank(doll: Furniture, nt: bool) -> void:
	var options := ["nasconde", "cibo", "muri", "sposta"]
	if nt:
		options.append("sveglia")
	match options.pick_random():
		"nasconde":
			director._move_something()
		"cibo":
			var n := Cucina.take(randi_range(1, 3))
			if n > 0:
				director._note("Il frigo è aperto. Mancano %d porzioni. Sul pavimento, impronte di piedini di porcellana." % n)
		"muri":
			director._note("Sul muro del corridoio, all'altezza di un bambino, c'è scritto a pastello: GIOCA CON ME.")
		"sposta":
			_relocate(doll)
			director._note("La bambola si è spostata di nuovo. Stavolta è in mezzo al corridoio, rivolta verso la camera da letto.")
		"sveglia":
			for s in Game.sims:
				if s.is_sleeping() and not s.at_work and randf() < 0.6:
					s.interrupt()
					s.needs.energia = maxf(0.0, s.needs.energia - 8.0)
			director._note("Nel cuore della notte, una cantilena: «Svegliatevi, svegliatevi». Viene dalla bambola.")
	for s in Game.sims:
		if not s.dead and not s.npc and not s.at_work and s.visible:
			s.lose_sanity(2.0, "è impazzito per colpa di una bambola che non smetteva mai di giocare.")


## Sposta la bambola in un'altra cella (vicino a near, se data). Restituisce la nuova.
func _relocate(doll: Furniture, near: Vector2i = Vector2i(-99, -99)) -> Furniture:
	if doll == null or not is_instance_valid(doll):
		return doll
	var l := _lot_of(doll)
	var cells: Array = []
	if near.x > -99:
		for c in l.free_neighbors(near):
			cells.append(c)
	if cells.is_empty():
		for c in l.floors:
			if l.is_indoor(c):
				cells.append(c)
	cells.shuffle()
	var id := doll.def_id
	var k := kind(doll)
	var born := float(doll.get_meta("nata", Game.minutes))
	for c in cells.slice(0, 40):
		if c == doll.anchor:
			continue
		var r := randi() % 4
		if l.placement_error(id, c, r, doll) == "":
			var st: Dictionary = doll.state_data()
			st.erase("in_fiamme")
			st.erase("fuoco_controllato")
			l.remove_furniture(doll)
			var nd := l.place_furniture(id, c, r)
			nd.apply_state(st)
			if id == "bambola":
				nd.set_meta("bambola", k)
			nd.set_meta("nata", born)
			return nd
	return doll


func _return_doll() -> void:
	comes_back = false
	var l: Lot = director.lot
	var door: Array = l.front_door()
	var c: Vector2i = door[1] if door.size() > 1 else Lot.STOP_CELL
	for nc in [c] + l.free_neighbors(c):
		if l.placement_error("bambola", nc, 0) == "":
			var d := l.place_furniture("bambola", nc, 0)
			d.set_meta("bambola", "maledetta")
			d.set_meta("nata", Game.minutes)
			director._note("La mattina la bambola è seduta davanti alla porta, dentro casa. Ha le scarpine sporche di terra.")
			return
	comes_back = true


func _sell(sim: Sim, doll: Furniture) -> void:
	var k := kind(doll)
	var l := _lot_of(doll)
	if k == "maledetta" and ph() >= 4:
		comes_back = true
		_stop_walker()
		l.remove_furniture(doll)
		Game.notify("%s porta via la bambola e la lascia lontano, in un cassonetto. Nessuno la compra. Nessuno la vuole." % sim.sim_name)
		return
	var gain := 30 + int(float(sim.skills.get("carisma", 0.0)) * 5.0)
	Game.earn(gain)
	_stop_walker()
	l.remove_furniture(doll)
	Game.notify("%s ha venduto la bambola per %s." % [sim.sim_name, Game.format_money(gain)])
	if k == "maledetta" and ph() >= 1:
		director.resolve(curse, "")
	elif k == "assassina":
		Game.notify("Il bambolotto ora è di qualcun altro. Speriamo per loro.")


## Bruciarla: di giorno resta ferma; di notte scappa dalle fiamme.
func _burn(sim: Sim, doll: Furniture) -> void:
	if doll.has_meta("in_fiamme"):
		return
	var k := kind(doll)
	if k in ["maledetta", "assassina"] and night() and randf() < NIGHT_ESCAPE:
		var nd := _relocate(doll)
		sim.lose_sanity(5.0, "")
		Game.notify("%s accende il fiammifero, ma la bambola salta giù e corre via nel buio, ridendo. Ora è da un'altra parte. (Di giorno non si muove.)" % sim.sim_name if nd != doll else "%s avvicina il fiammifero, ma la bambola si gira di scatto e il fiammifero si spegne. Di notte è sveglia." % sim.sim_name)
		return
	var fire = director.module("fuoco")
	if fire:
		fire.ignite(doll, true)
		Game.notify("%s mette la bambola nel camino di casa e le dà fuoco. La porcellana si annerisce, e per un attimo si sente un pianto." % sim.sim_name if k != "normale" else "%s brucia la bambola." % sim.sim_name)


func on_burned(f: Furniture) -> void:
	if f == _walker_doll:
		_stop_walker()
	match kind(f):
		"maledetta":
			comes_back = false
			if ph() >= 1:
				director.resolve(curse, "Della bambola resta solo un occhio di vetro, che rotola via dalla cenere. Silenzio.")
		"assassina":
			Game.notify("Il bambolotto brucia. Il sorriso dipinto è l'ultima cosa a sparire.")


func action_ok(f: Furniture, _ad: Dictionary) -> bool:
	if f == _walker_doll and is_instance_valid(_walker):
		return false     # non c'è: è in giro per casa
	return true


# --- il bambolotto ------------------------------------------------------------

func _killer_hour(hour: int) -> void:
	var k := killer_doll()
	if k == null:
		_stop_walker()
		return
	if hour == 22 and _walker == null and Game.minutes - float(k.get_meta("nata", Game.minutes)) >= 1440.0 and director.someone_home():
		_start_walker(k)
	elif hour == 6:
		_stop_walker()


func _start_walker(k: Furniture) -> void:
	var l := _lot_of(k)
	_walker = HorrorFactory.killer_doll(l)
	l.add_child(_walker)
	_walker.position = k.position
	_walker_doll = k
	_walker_done = false
	k.visible = false
	Audio.sfx_at(k, k.global_position + Vector3(0, 0.4, 0), "risatina", -2.0, 0.8)


func _stop_walker() -> void:
	if _walker and is_instance_valid(_walker):
		_walker.queue_free()
	_walker = null
	if _walker_doll and is_instance_valid(_walker_doll):
		_walker_doll.visible = true
	_walker_doll = null


func tick(dm: float) -> void:
	if _walker == null or not is_instance_valid(_walker) or _walker_done:
		return
	if not is_instance_valid(_walker_doll):
		_stop_walker()
		return
	var target: Sim = null
	var best := INF
	for s in Game.sims:
		if s.dead or s.npc or s.at_work or not s.visible or s.lot != _walker.lot:
			continue
		var d := _walker.dist_to(s)
		if d < best:
			best = d
			target = s
	if target == null:
		return
	var goals: Array = target.lot.free_neighbors(target.cell)
	goals.append(target.cell)
	_walker.walk_to(goals, dm)
	if _walker.dist_to(target) < 0.8:
		fight(target)


## La lotta: conta il Fisico. Raramente si muore; di solito se ne esce male.
func fight(s: Sim) -> String:
	_walker_done = true
	var won := randf() < clampf(WIN_BASE + float(s.skills.get("fisico", 0.0)) * 0.065, WIN_BASE, 0.9)
	var text := ""
	if s.is_sleeping():
		s.interrupt()
	if won:
		if randf() < BREAK:
			var doll := _walker_doll
			_stop_walker()
			if doll and is_instance_valid(doll):
				_lot_of(doll).remove_furniture(doll)
			text = "%s afferra il bambolotto e lo scaraventa contro il muro. La porcellana va in mille pezzi. Dentro non c'è niente: solo segatura e un odore di cantina." % s.sim_name
			SimLife.remember(s, "Ha distrutto il bambolotto a mani nude.", true)
		else:
			s.needs.energia = maxf(0.0, s.needs.energia - 15.0)
			s.lose_sanity(8.0, "")
			text = "%s si sveglia con il bambolotto sul petto e lo scaccia via con una manata. Lui cade, si rialza e scappa nel buio, ridendo." % s.sim_name
			_stop_walker()
	else:
		if randf() < DEATH:
			_stop_walker()
			s.die("è stato trovato all'alba, con un bambolotto da marinaio seduto accanto.")
			return "Un grido nel buio, poi più niente."
		s.lose_sanity(20.0, "è impazzito dopo la lotta con il bambolotto.")
		s.needs.energia = maxf(0.0, s.needs.energia - 20.0)
		s.needs.comfort = maxf(0.0, s.needs.comfort - 25.0)
		s.add_mood(-15.0, 600.0)
		SimLife.remember(s, "Il bambolotto l'ha aggredito di notte.", false)
		text = "Il bambolotto salta addosso a %s. Una lotta confusa, nel buio. Alla fine %s è pieno di graffi e il bambolotto è di nuovo al suo posto, seduto composto, col coltellino in grembo." % [s.sim_name, s.sim_name]
		_stop_walker()
	director.audio.sting()
	Game.notify(text)
	return text


func serialize() -> Dictionary:
	return {"back": comes_back}


func deserialize(d: Dictionary) -> void:
	reset()
	comes_back = bool(d.get("back", false))
