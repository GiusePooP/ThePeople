class_name Paralisi
extends Node
## La paralisi del sonno: raramente, verso le tre di notte, un Sim che dorme "si
## sveglia" ma non può muoversi. Ai piedi del letto c'è una figura (altissima, o
## a volte solo un'ombra). Resta lì per un po', poi sparisce. Lascia meno sanità
## mentale ed energia. Più la mente è fragile, più capita.

const LENGTH := 25.0

var director = null
var key := "paralisi"
var curse := ""
var _fig: HorrorEntity
var _victim: Sim
var _until := -1.0


func reset() -> void:
	_end(false)


func chance(s: Sim) -> float:
	return 0.004 + maxf(0.0, 60.0 - s.sanity) / 60.0 * 0.025


func on_hour(_day: int, hour: int) -> void:
	if hour < 2 or hour > 4 or _fig != null or director.active != null:
		return
	for s in Game.sims:
		if s.dead or s.npc or s.is_fake or s.at_work or not s.is_sleeping():
			continue
		if randf() < chance(s):
			start(s)
			return


func start(s: Sim) -> void:
	if _fig != null or s.current == null or not is_instance_valid(s.current.furniture):
		return
	var bed: Furniture = s.current.furniture
	_victim = s
	_fig = HorrorFactory.sleep_figure(s.lot) if randf() < 0.65 else HorrorFactory.shadow_figure(s.lot)
	s.lot.add_child(_fig)
	var inc = director.module("incubo")
	if inc:
		inc.meet(s, "figura")      # nel sogno del magazzino potrà tornare
	var foot := bed.global_position + bed.global_basis.z * 1.25
	_fig.global_position = Vector3(foot.x, s.lot.global_position.y, foot.z)
	_fig.face(s.global_position)
	_until = Game.minutes + LENGTH
	Audio.sfx("respiro", 2.0, 0.8)
	director.audio.sting()
	Game.notify("%s apre gli occhi nel buio e non riesce a muoversi. Né le braccia, né la voce. Ai piedi del letto c'è qualcuno, in piedi, che lo guarda." % s.sim_name)


func tick(_dm: float) -> void:
	if _fig != null and Game.minutes >= _until:
		_end(true)


func _end(notify: bool) -> void:
	if _fig and is_instance_valid(_fig):
		if notify:
			_fig.fade_out(0.8)
		else:
			_fig.queue_free()
	_fig = null
	if notify and _victim and is_instance_valid(_victim) and not _victim.dead:
		_victim.lose_sanity(10.0, "è morto di paura, paralizzato nel letto.")
		_victim.needs.energia = maxf(0.0, _victim.needs.energia - 15.0)
		SimLife.remember(_victim, "Una notte non riusciva a muoversi. Ai piedi del letto c'era qualcuno.", false)
		if not _victim.dead:
			Game.notify("La figura non c'è più. %s riesce di nuovo a muovere le dita, poi tutto il resto. Fino all'alba non chiude occhio." % _victim.sim_name)
	_victim = null
	_until = -1.0


func serialize() -> Dictionary:
	return {}


func deserialize(_d: Dictionary) -> void:
	_end(false)
