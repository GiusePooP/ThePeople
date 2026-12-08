class_name PianoforteInfestato
extends Node
## Il pianoforte infestato. Suonare troppa musica antica lo sveglia: nelle fasi
## 1-3 di notte suona qualche nota da solo, sempre più spesso (si torna indietro
## cambiando genere e lasciando stare la musica antica per qualche giorno).
## Nelle fasi 4-5 non smette più di suonare, non si può usare e non fa dormire.
## Si risolve distruggendolo: smontandolo (Manualità) o bruciandolo.

const ANTICA_FEED := 6.0       # all'ora di musica antica
const SOOTHE := 2.5            # all'ora di altri generi (fasi 1-3)

var director = null
var key := "pianoforte"
var curse := "pianoforte"
var _ghosts: Dictionary = {}   # pianoforte -> Pianista fantasma


func reset() -> void:
	_stop_all()


func ph() -> int:
	return director.mal.phase(curse) if director else 0


func _pianos() -> Array:
	return (Game.piani.all_furniture() if Game.piani else director.lot.furniture).filter(func(f): return f.def_id == "pianoforte" and not f.has_meta("in_fiamme"))


func on_action_tick(_sim: Sim, a: SimAction, dm: float) -> void:
	if not a.adef.get("piano", false):
		return
	if a.adef.get("genre", "") == "antica":
		director.provoke_quiet(curse, ANTICA_FEED / 60.0 * dm)
	elif ph() <= 3:
		director.mal.soothe(curse, SOOTHE / 60.0 * dm)


func action_ok(f: Furniture, ad: Dictionary) -> bool:
	if f.def_id == "pianoforte" and ad.get("piano", false) and ph() >= 4:
		return false      # suona da solo, giorno e notte
	if ad.get("id", "") == "smonta_piano" or ad.get("id", "") == "brucia_piano":
		return ph() >= 1
	return true


func on_hour(_day: int, hour: int) -> void:
	var p := ph()
	if p == 0:
		_stop_all()
		return
	var pianos := _pianos()
	if pianos.is_empty():
		return
	var night := hour >= 22 or hour < 5
	if p >= 4:
		for f in pianos:
			if not _ghosts.has(f) or not is_instance_valid(_ghosts[f]):
				_play(f, -1)
		if night:
			for s in Game.sims:
				if s.is_sleeping() and not s.at_work and randf() < (0.35 if p == 4 else 0.55):
					s.interrupt()
					s.needs.energia = maxf(0.0, s.needs.energia - 5.0)
					s.lose_sanity(2.0, "è impazzito: il pianoforte suonava da solo, notte dopo notte.")
					director._note("%s si sveglia: di sotto il pianoforte suona da solo. Sempre la stessa melodia, lentissima." % s.sim_name)
		return
	if night and randf() < 0.12 * p:
		_play(pianos.pick_random(), [0, 4, 9, 18][p])
		if director.someone_home():
			director._note(["Di notte, il pianoforte ha suonato qualche nota. Il coperchio era chiuso.", "Una melodia lenta, in una scala che nessuno di voi conosce, viene dal pianoforte.", "Il pianoforte suona da solo. Si ferma quando qualcuno accende la luce."][p - 1])


func _play(f: Furniture, notes: int) -> void:
	if _ghosts.has(f) and is_instance_valid(_ghosts[f]):
		return
	var g := Pianista.new()
	f.add_child(g)
	g.position = Vector3(0, 0.9, 0)
	g.setup(null)
	g.notes_left = notes
	_ghosts[f] = g


func _stop_all() -> void:
	for f in _ghosts:
		if is_instance_valid(_ghosts[f]):
			_ghosts[f].queue_free()
	_ghosts.clear()


func on_special(sim: Sim, special: String) -> bool:
	var f: Furniture = sim.current.furniture if sim.current and is_instance_valid(sim.current.furniture) else null
	match special:
		"dismantle_piano":
			if f == null:
				return true
			if randf() < clampf(0.2 + float(sim.skills.get("manualita", 0.0)) * 0.1, 0.2, 0.95):
				var l: Lot = Piani.lot_of(f) if Piani.lot_of(f) else director.lot
				_stop_all()
				sim.current.furniture = null
				l.remove_furniture(f)
				SimLife.remember(sim, "Ha smontato il pianoforte, pezzo per pezzo.", true)
				director.resolve(curse, "%s smonta il pianoforte: le corde, i martelletti, la tavola armonica. Quando toglie l'ultima vite, in casa scende un silenzio che non si sentiva da giorni." % sim.sim_name)
			else:
				sim.lose_sanity(5.0, "")
				Game.notify("%s prova a smontarlo, ma una corda si spezza con uno schiocco e gli taglia la mano. Il pianoforte suona un accordo, come una risata. (Serve più Manualità, o il fuoco.)" % sim.sim_name)
		"burn_piano":
			if f == null:
				return true
			var fire = director.module("fuoco")
			if fire:
				fire.ignite(f, true)
				Game.notify("%s cosparge il pianoforte di alcol e accende un fiammifero. Il fuoco resta lì, controllato. Dalle corde che bruciano esce un'ultima nota lunghissima." % sim.sim_name)
		_:
			return false
	return true


## Il fuoco l'ha distrutto.
func on_burned(f: Furniture) -> void:
	if f.def_id == "pianoforte" and ph() >= 1:
		_stop_all()
		director.resolve(curse, "Del pianoforte resta solo la cornice di ghisa, annerita. Nessuna nota. Finalmente.")


func on_resolved() -> void:
	_stop_all()


func serialize() -> Dictionary:
	return {}


func deserialize(_d: Dictionary) -> void:
	_stop_all()
