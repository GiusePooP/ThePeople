class_name MorteScacchi
extends Node
## La Morte alla scacchiera. Chi gioca troppo spesso da solo a una scacchiera con
## due sedie vicine, prima o poi trova l'avversario: dalla fase 3, mentre gioca,
## la sedia vuota si sposta e si siede la Morte. Il Sim non può alzarsi: cinque
## domande di logica, ne servono tre giuste (più Logica = meno risposte sbagliate
## tra cui scegliere). Chi perde ha due giorni per la rivincita; se perde anche
## quella, muore (solo lui).

const SOLO_FEED := 5.0          # all'ora di scacchi da soli
const QUESTIONS := 5
const TO_WIN := 3
const REMATCH_AFTER := 2.0 * 1440.0
const CHAIRS := ["sedia", "poltrona"]
const POOL := [
	["Tutti i gatti sono animali, e alcuni animali sono neri. Allora...", ["Alcuni gatti sono neri", "Non si può sapere se qualche gatto è nero", "Tutti i gatti sono neri", "Nessun gatto è nero"], 1],
	["Che numero viene dopo? 2, 6, 12, 20, 30...", ["36", "40", "42", "44"], 2],
	["Un mattone pesa un chilo più mezzo mattone. Quanto pesa un mattone?", ["Un chilo", "Un chilo e mezzo", "Due chili", "Tre chili"], 2],
	["Cinque macchine fanno cinque pezzi in cinque minuti. Quanto ci mettono cento macchine a farne cento?", ["Cinque minuti", "Venti minuti", "Cento minuti", "Un minuto"], 0],
	["Una ninfea raddoppia ogni giorno e copre lo stagno in trenta giorni. Quando ne copriva metà?", ["Il giorno 15", "Il giorno 29", "Il giorno 20", "Il giorno 28"], 1],
	["Quanti mesi hanno ventotto giorni?", ["Uno", "Due", "Tutti e dodici", "Nessuno"], 2],
	["Il padre di Marco ha tre figli: Qui, Quo e...?", ["Qua", "Marco", "Paperino", "Nessuno"], 1],
	["Che numero manca? 1, 1, 2, 3, 5, 8...", ["11", "12", "13", "15"], 2],
	["Se ieri era il giorno dopo lunedì, domani che giorno è?", ["Mercoledì", "Giovedì", "Martedì", "Venerdì"], 1],
	["Una mazza e una palla costano 1,10 in tutto. La mazza costa 1 più della palla. Quanto costa la palla?", ["0,10", "0,05", "0,01", "0,15"], 1],
	["Quale parola non c'entra?", ["Torre", "Alfiere", "Cavallo", "Carta"], 3],
	["Quante mosse servono, come minimo, a un cavallo per tornare sulla casa da cui è partito?", ["Una", "Due", "Tre", "Quattro"], 1],
	["Più ne togli, più diventa grande. Che cos'è?", ["Un buco", "Un'ombra", "Il tempo", "Un debito"], 0],
	["Un uomo guarda una foto e dice: «Non ho fratelli né sorelle, ma il padre di quell'uomo è il figlio di mio padre.» Chi c'è nella foto?", ["Lui stesso", "Suo padre", "Suo figlio", "Suo nipote"], 2],
]

var director = null
var key := "morte"
var curse := "morte"
var rematch_at := -1.0
var rematch_sim := ""
var losses: Dictionary = {}
var _entity: HorrorEntity
var _playing := false


func reset() -> void:
	rematch_at = -1.0
	rematch_sim = ""
	losses.clear()
	_clear()


func ph() -> int:
	return director.mal.phase(curse) if director else 0


func _clear() -> void:
	if _entity and is_instance_valid(_entity):
		_entity.queue_free()
	_entity = null
	_playing = false


func _chairs_near(board: Furniture) -> Array:
	var l: Lot = Piani.lot_of(board) if Piani.lot_of(board) else director.lot
	return l.furniture.filter(func(f): return CHAIRS.has(f.def_id) and f.position.distance_to(board.position) < 1.8)


func on_action_tick(sim: Sim, a: SimAction, dm: float) -> void:
	if a.adef.get("id", "") != "scacchi" or not is_instance_valid(a.furniture) or sim.npc or _playing:
		return
	var due := rematch_sim == sim.sim_name and rematch_at > 0.0 and Game.minutes >= rematch_at
	if due or ph() >= 3:
		start_match(sim, a.furniture)
		return
	if _chairs_near(a.furniture).size() >= 2:
		director.provoke_quiet(curse, SOLO_FEED / 60.0 * dm)


func on_hour(_day: int, _hour: int) -> void:
	if rematch_at < 0.0 or Game.minutes < rematch_at or _playing:
		return
	var s := _sim(rematch_sim)
	if s == null:
		rematch_at = -1.0
		rematch_sim = ""
		return
	if s.at_work or not s.visible:
		return
	# è ora della rivincita: il Sim va alla scacchiera, che lo voglia o no
	var board := _board()
	if board == null:
		start_match(s, null)
		return
	if s.current and s.current.adef.get("id", "") == "scacchi":
		return
	s.interrupt()
	s.enqueue(SimAction.use(board, board.def.actions.filter(func(x): return x.id == "scacchi")[0], true))
	Game.notify("%s si alza di scatto e va alla scacchiera, come chiamato. Sono passati due giorni." % s.sim_name)


func _board() -> Furniture:
	for f in (Game.piani.all_furniture() if Game.piani else director.lot.furniture):
		if f.def_id == "scacchiera":
			return f
	return null


func _sim(n: String) -> Sim:
	for s in Game.sims:
		if s.sim_name == n and not s.dead:
			return s
	return null


## La Morte si siede: cinque domande.
func start_match(sim: Sim, board: Furniture) -> void:
	if _playing:
		return
	_playing = true
	_entity = HorrorFactory.death(sim.lot)
	sim.lot.add_child(_entity)
	var seat: Vector3 = sim.global_position + Vector3(0, 0, 1.4)
	if board:
		var chairs := _chairs_near(board)
		chairs.sort_custom(func(x, y): return x.global_position.distance_to(sim.global_position) > y.global_position.distance_to(sim.global_position))
		seat = chairs[0].global_position if not chairs.is_empty() else board.global_position + (board.global_position - sim.global_position).normalized() * 0.9
	_entity.global_position = Vector3(seat.x, sim.lot.global_position.y, seat.z)
	_entity.face(sim.global_position)
	director.audio.sting()
	Audio.sfx("respiro", 0.0, 0.6)
	var rematch := rematch_sim == sim.sim_name
	Game.notify(("La Morte è tornata, puntuale. Si siede. «La rivincita, %s.»" if rematch else "La sedia vuota dall'altra parte della scacchiera si sposta da sola. Si siede qualcuno con una tonaca nera. «Giochiamo, %s.» %s non riesce ad alzarsi.") % ([sim.sim_name] if rematch else [sim.sim_name, sim.sim_name]))
	var qs: Array = POOL.duplicate()
	qs.shuffle()
	_ask(sim, qs.slice(0, QUESTIONS), 0, 0)


func _ask(sim: Sim, qs: Array, i: int, right: int) -> void:
	var q: Array = qs[i]
	var lg := float(sim.skills.get("logica", 0.0))
	var drop := 2 if lg >= 7.0 else (1 if lg >= 4.0 else 0)
	var wrong: Array = []
	for k in q[1].size():
		if k != int(q[2]):
			wrong.append(k)
	wrong.shuffle()
	var keep: Array = [int(q[2])] + wrong.slice(0, 3 - drop)
	keep.sort()
	var opts: Array = []
	var def_i := 0
	for k in keep:
		var ok: bool = k == int(q[2])
		if ok:
			def_i = opts.size()
		opts.append({"label": Lang.t(q[1][k]), "fn": func():
			var r2 := right + (1 if ok else 0)
			if i + 1 >= qs.size():
				return _end_match(sim, r2)
			_ask(sim, qs, i + 1, r2)
			return ""})
	var t := Lang.t("Mossa %d di %d (giuste: %d, ne servono %d). La Morte sposta un pezzo e chiede:") % [i + 1, qs.size(), right, TO_WIN] + " " + Lang.t(q[0])
	ChoiceUi.ask("La Morte agli scacchi", t, opts, def_i)


func _end_match(sim: Sim, right: int) -> String:
	var won := right >= TO_WIN
	if _entity and is_instance_valid(_entity):
		_entity.fade_out(1.5)
	_entity = null
	_playing = false
	if won:
		losses.erase(sim.sim_name)
		rematch_at = -1.0
		rematch_sim = ""
		SimLife.remember(sim, "Ha battuto la Morte a scacchi.", true)
		director.resolve(curse, "")
		return "%d su %d. La Morte guarda a lungo la scacchiera, poi inclina il teschio. «Un'altra volta, %s.» Quando alzi gli occhi, la sedia è vuota." % [right, QUESTIONS, sim.sim_name]
	var n := int(losses.get(sim.sim_name, 0)) + 1
	losses[sim.sim_name] = n
	if n >= 2:
		losses.erase(sim.sim_name)
		rematch_at = -1.0
		rematch_sim = ""
		director.resolve(curse, "")
		sim.die("ha perso a scacchi con la Morte. Due volte.")
		return "%d su %d. Scacco matto. La Morte si alza, gira attorno al tavolo e posa una mano ossuta sulla spalla di %s." % [right, QUESTIONS, sim.sim_name]
	rematch_at = Game.minutes + REMATCH_AFTER
	rematch_sim = sim.sim_name
	SimLife.remember(sim, "Ha perso a scacchi con la Morte. Ha due giorni per la rivincita.", false)
	sim.lose_sanity(15.0, "")
	return "%d su %d. La Morte rovescia il re di %s con un dito. «Ti concedo la rivincita. Tra due giorni.» Poi non c'è più." % [right, QUESTIONS, sim.sim_name]


func serialize() -> Dictionary:
	return {"at": rematch_at, "who": rematch_sim, "loss": losses.duplicate()}


func deserialize(d: Dictionary) -> void:
	reset()
	rematch_at = float(d.get("at", -1.0))
	rematch_sim = str(d.get("who", ""))
	for k in d.get("loss", {}):
		losses[str(k)] = int(d.loss[k])
