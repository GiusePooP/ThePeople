class_name HorrorEvent
extends Node3D
## Base degli eventi paranormali maggiori. Il direttore lo crea, lo aggiorna
## a ogni passo di simulazione e lo rimuove quando over diventa true.

var id: String = ""
var title: String = ""
var director = null          # HorrorDirector
var lot: Lot
var camera: CameraRig
var ends_at: float = 0.0
var over: bool = false
var fase: int = 4            # fase della maledizione quando è iniziato l'episodio (2..5)


func setup(d, l: Lot, c: CameraRig) -> void:
	director = d
	lot = l
	camera = c


## resume_until >= 0 quando l'evento riprende da un salvataggio.
func start(_resume_until: float = -1.0) -> void:
	pass


func tick(_dm: float) -> void:
	pass


func on_hour(_day: int, _hour: int) -> void:
	pass


## Pulizia finale (sempre chiamata dal direttore).
func finish() -> void:
	pass


func alive_sims() -> Array:
	return Game.sims.filter(func(s): return not s.dead and s.visible and not s.at_work)


func in_view(p: Vector3) -> bool:
	return camera.cam.is_position_in_frustum(p)


func random_cell(pred: Callable, tries: int = 300) -> Variant:
	for i in tries:
		var c := Vector2i(randi() % Lot.SIZE.x, randi() % Lot.SIZE.y)
		if pred.call(c):
			return c
	return null


func house_center() -> Vector2:
	if lot.floors.is_empty():
		return Vector2(Lot.SIZE) * 0.5
	var acc := Vector2.ZERO
	for c in lot.floors:
		acc += Vector2(c) + Vector2(0.5, 0.5)
	return acc / lot.floors.size()


func nearest_sim(from: Vector3, pred: Callable = Callable()) -> Sim:
	var best: Sim = null
	var bd := INF
	for s in alive_sims():
		if pred.is_valid() and not pred.call(s):
			continue
		var d := Vector2(from.x, from.z).distance_to(Vector2(s.position.x, s.position.z))
		if d < bd:
			bd = d
			best = s
	return best


func sim_goals(s: Sim) -> Array:
	var l: Lot = s.lot if s.lot else lot
	var g: Array = l.free_neighbors(s.cell)
	if l.is_walkable(s.cell):
		g.append(s.cell)
	return g


func hour() -> float:
	return Game.hour_f()
