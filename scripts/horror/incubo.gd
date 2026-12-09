class_name Incubo
extends Node
## Il sogno del magazzino (0.9.7): chi passa troppe ore a «Gioca al computer» comincia
## a dormire male. Il contatore è per ogni Sim.
##   1-3 dorme meno bene e si dimena nel letto (smettendo di giocare si torna indietro)
##   4   il sonno disturbato è più frequente e ogni tanto si sveglia di soprassalto
##   5   dormendo può partire il sogno: un magazzino, in prima persona, fino all'alba
## Sopravvivere a tutte le ondate chiude la maledizione per sempre: quel Sim non potrà
## più averla. Perdere costa sanità (nella fase 5 si può non svegliarsi più) e il sogno
## può tornare nelle notti successive.
## Nel sogno ci sono solo i mostri che il Sim ha già incontrato; se non ne ha mai visti,
## i dipendenti del negozio, i clienti, la polizia e il dirigente.

const FEED := 5.0                     # all'ora di videogiochi
const DECAY_AFTER := 2.0 * 1440.0
const DECAY_DAY := 6.0
const GROW_DAY := 4.0
const SLEEP_LOSS := [0.0, 0.15, 0.25, 0.35, 0.45, 0.5]    # quanta energia del sonno va persa
const TOSS_HOUR := [0.0, 0.6, 1.0, 1.5, 2.2, 2.6]          # quante volte all'ora si dimena
const WAKE := [0.0, 0.0, 0.0, 0.0, 0.18, 0.25]             # probabilità all'ora di svegliarsi di colpo
const DREAM := 0.3                    # fase 5: probabilità all'ora (notte fonda) che parta il sogno
const DEATH := 0.1                    # fase 5: morire nel sogno, a volte, è per sempre
## Gli eventi in cui il Sim incontra un mostro, e il mostro che diventa nel sogno.
const MET := {"eternal_night": "figura", "alien_invasion": "alieno", "haunting": "fantasma", "doppelganger": "skinwalker"}

var director = null
var key := "incubo"
var curse := ""
var levels: Dictionary = {}    # nome -> contatore
var fed_at: Dictionary = {}    # nome -> minuto
var immune: Dictionary = {}    # nome -> true: ha vinto il sogno, non lo farà più
var met: Dictionary = {}       # nome -> mostri incontrati


func _ready() -> void:
	if director and not director.event_started.is_connected(_on_event):
		director.event_started.connect(_on_event)


func reset() -> void:
	levels.clear()
	fed_at.clear()
	immune.clear()
	met.clear()


func level_of(s: Sim) -> float:
	return float(levels.get(s.sim_name, 0.0))


func phase_of(s: Sim) -> int:
	return Maledizioni.phase_of(level_of(s))


func set_level(s: Sim, v: float) -> void:
	levels[s.sim_name] = clampf(v, 0.0, 100.0)
	fed_at[s.sim_name] = Game.minutes


func monsters_met(s: Sim) -> Array:
	return met.get(s.sim_name, []) if s else []


## Il Sim ha visto un mostro con i suoi occhi: nel sogno potrà tornare.
func meet(s: Sim, kind: String) -> void:
	if s == null or s.npc or s.is_fake:
		return
	var arr: Array = met.get(s.sim_name, [])
	if not kind in arr:
		arr.append(kind)
	met[s.sim_name] = arr


func _on_event(id: String) -> void:
	if not MET.has(id):
		return
	for s in Game.sims:
		if not s.dead and not s.npc and not s.is_fake and not s.at_work:
			meet(s, MET[id])


func on_action_tick(sim: Sim, a: SimAction, dm: float) -> void:
	if not a.adef.get("incubo", false) or sim.npc or sim.is_fake or immune.has(sim.sim_name):
		return
	set_level(sim, level_of(sim) + FEED / 60.0 * dm)


func tick(dm: float) -> void:
	if Game.dreaming:
		return
	for s in Game.sims:
		if s.dead or s.npc or s.is_fake or not s.is_sleeping():
			continue
		var p := phase_of(s)
		if p == 0:
			continue
		# dorme meno bene: parte dell'energia del sonno va persa
		var gain := float(s.current.fx.get("energia", 0.0)) * dm
		s.needs.energia = maxf(0.0, s.needs.energia - gain * SLEEP_LOSS[p])
		if randf() < TOSS_HOUR[p] / 60.0 * dm:
			_toss(s)


## Si gira e rigira nel letto.
func _toss(s: Sim) -> void:
	if s.body == null or s.has_meta("tossing"):
		return
	s.set_meta("tossing", true)
	var b: Node3D = s.body
	var r0 := b.rotation
	var tw := s.create_tween()
	for i in 3:
		tw.tween_property(b, "rotation:z", r0.z + randf_range(-0.35, 0.35), 0.18)
		tw.tween_property(b, "rotation:x", r0.x + randf_range(-0.12, 0.12), 0.14)
	tw.tween_property(b, "rotation", r0, 0.25)
	tw.tween_callback(func(): s.remove_meta("tossing"))


func on_hour(_day: int, hour: int) -> void:
	for s in Game.sims:
		if s.dead or s.npc or s.is_fake:
			continue
		var n: String = s.sim_name
		if not levels.has(n):
			continue
		var p := phase_of(s)
		if hour == 0:
			if p >= 4:
				levels[n] = minf(100.0, float(levels[n]) + GROW_DAY)
			elif p >= 1 and Game.minutes - float(fed_at.get(n, 0.0)) > DECAY_AFTER:
				levels[n] = maxf(0.0, float(levels[n]) - DECAY_DAY)
		if p >= 1 and p <= 3 and hour == 7 and randf() < 0.3 + 0.1 * p and not s.at_work:
			director._note("%s ha dormito male: le lenzuola sono tutte attorcigliate e ha gli occhi rossi." % n)
		if not s.is_sleeping() or hour > 6:
			continue
		if p == 5 and hour >= 1 and hour <= 5 and _can_dream(s) and randf() < DREAM:
			dream(s)
		elif WAKE[p] > 0.0 and randf() < WAKE[p] and Game.minutes - float(s.get_meta("incubo_wake", -9999.0)) > 600.0:
			s.set_meta("incubo_wake", Game.minutes)
			s.needs.energia = maxf(0.0, s.needs.energia - 5.0)
			s.interrupt()
			s.speak("scared", 4.0)
			Game.notify("%s si sveglia di soprassalto, sudato. Gli rimbombano nelle orecchie degli spari." % n)


func _can_dream(s: Sim) -> bool:
	return Game.dreams_enabled and not Game.dreaming and director.active == null \
		and Game.minutes - float(s.get_meta("dream_at", -9999.0)) > 1200.0


func _main() -> Node:
	return director.get_parent() if director else null


func dream(s: Sim, variant: String = "") -> bool:
	var m := _main()
	if m == null or not m.has_method("start_dream"):
		return false
	s.set_meta("dream_at", Game.minutes)
	return m.start_dream(s, variant)


## Il sogno è finito: si è svegliati all'alba (vinto) o si è morti nel sogno.
func on_dream_end(s: Sim, survived: bool, kills: int) -> void:
	if s == null or not is_instance_valid(s) or s.dead:
		return
	var p := phase_of(s)
	if survived:
		s.add_mood(18.0, 720.0)
		s.needs.divertimento = minf(100.0, s.needs.divertimento + 35.0)
		SimLife.remember(s, "Ho sognato un magazzino pieno di mostri. Ho resistito fino all'alba.", false)
		var line := "%s ha sognato un magazzino pieno di mostri e ha resistito fino all'alba (%d abbattuti). Si sente stranamente bene." % [s.sim_name, kills]
		if levels.has(s.sim_name):
			levels.erase(s.sim_name)
			fed_at.erase(s.sim_name)
			immune[s.sim_name] = true
			line += " " + Lang.t("Quel sogno non tornerà più.")
		Game.notify(line)
		return
	s.lose_sanity(10.0, "")
	s.needs.divertimento = maxf(0.0, s.needs.divertimento - 30.0)
	s.add_mood(-18.0, 600.0)
	if p >= 5 and randf() < DEATH:
		s.die("non si è più svegliato: è morto nel sonno, in un magazzino pieno di mostri.")
		return
	SimLife.remember(s, "Nel sogno sono morto, in un magazzino. Mi sono svegliato urlando.", false)
	Game.notify("%s si sveglia di colpo, urlando: nel sogno è morto, in un magazzino pieno di mostri." % s.sim_name)
	if s.is_sleeping():
		s.interrupt()
	s.speak("scared", 6.0)


func serialize() -> Dictionary:
	return {"lv": levels.duplicate(), "fed": fed_at.duplicate(), "immune": immune.keys(), "met": met.duplicate(true)}


func deserialize(d: Dictionary) -> void:
	reset()
	for k in d.get("lv", {}):
		levels[str(k)] = float(d.lv[k])
	for k in d.get("fed", {}):
		fed_at[str(k)] = float(d.fed[k])
	for n in d.get("immune", []):
		immune[str(n)] = true
	for k in d.get("met", {}):
		var arr: Array = []
		for x in d.met[k]:
			arr.append(str(x))
		met[str(k)] = arr
