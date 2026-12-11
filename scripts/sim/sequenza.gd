class_name Sequenza
extends RefCounted
## Una piccola scena recitata dal Sim prima o dopo un'azione (aprire la doccia,
## entrarci, chiudere la porta...). È una lista di passi; ogni passo dura un po'
## e può: cambiare posa, spostare il Sim (camminando), girarlo, fargli
## allungare la mano verso un punto, muovere una parte di un mobile, far
## comparire o sparire un oggetto in mano, chiamare una funzione.
##
## Chiavi di un passo (tutte facoltative tranne dur):
##   dur: secondi
##   pose / seat / lie / blend: posa da prendere all'inizio (blend = durata del passaggio)
##   pos: dove si trova il Sim alla fine del passo (mondo); ci va gradualmente
##   yaw: verso dove guarda alla fine del passo
##   reach: {"side", "at": Callable -> Vector3, "base"} la mano segue quel punto
##   foot: {"side", "from": Vector3, "to": Vector3, "lift"} un piede scavalca (posa "step")
##   part: [mobile, nome, da, a]          sportello / porta
##   blanket: [mobile, da, a]             coperta rimboccata
##   prop / prop_end: oggetto in mano all'inizio / alla fine
##   call / call_end: Callable all'inizio / alla fine

var sim: Sim
var steps: Array = []
var done: Callable
var _i := -1
var _t := 0.0
var _from_pos := Vector3.ZERO
var _from_yaw := 0.0
var _touched: Array = []      # [mobile, parte] toccati: se la scena salta, tornano chiusi
var finished := false


func _init(s: Sim, st: Array, on_done: Callable) -> void:
	sim = s
	steps = st
	done = on_done


func start() -> void:
	_next()


## Avanza la scena (secondi "visti": il tempo delle animazioni).
func tick(dt: float) -> void:
	if finished:
		return
	var guard := 0
	while not finished and guard < 8:
		guard += 1
		var st: Dictionary = steps[_i]
		_t += dt
		dt = 0.0
		var dur: float = maxf(float(st.get("dur", 0.5)), 0.001)
		var k := clampf(_t / dur, 0.0, 1.0)
		_apply(st, k)
		if _t < dur:
			return
		dt = _t - dur
		_end_step(st)
		_next()


## Salta alla fine (il Sim non si vede, o serve subito): tutto va nello stato finale.
func skip() -> void:
	while not finished:
		var st: Dictionary = steps[_i]
		_apply(st, 1.0)
		_end_step(st)
		_next()


## Interrotta a metà: porte chiuse, coperte stese, niente in mano.
func abort() -> void:
	if finished:
		return
	finished = true
	for tp in _touched:
		var f = tp[0]
		if is_instance_valid(f):
			if tp[1] == "#coperta":
				f.set_blanket_fold(0.0)
			else:
				f.set_part(tp[1], f.part_rest(tp[1]))
	sim.body.set_prop("")


func _next() -> void:
	_i += 1
	_t = 0.0
	if _i >= steps.size():
		finished = true
		if done.is_valid():
			done.call()
		return
	var st: Dictionary = steps[_i]
	_from_pos = sim.position
	_from_yaw = sim.rotation.y
	if st.has("pose"):
		sim.body.set_pose(st.pose, float(st.get("seat", sim.body.seat_h)), float(st.get("lie", sim.body.lie_h)), false, float(st.get("blend", -1.0)))
	if st.has("reach"):
		var r: Dictionary = st.reach
		var at: Vector3 = (r.at as Callable).call()
		var side := int(r.get("side", 1))
		if side < 0:
			# "la mano più comoda": quella dal lato del punto, mai il braccio che attraversa il petto
			var prop_side := sim.body.prop_side()
			side = 1 if sim.body.rig_local(at).x >= 0.0 else 0
			if prop_side == side and r.get("free_hand", true):
				side = 1 - side
		sim.body.reach = {"side": side, "at": at, "base": str(r.get("base", "stand"))}
	if st.has("foot"):
		sim.body.set_pose("step", sim.body.seat_h, sim.body.lie_h, false, float(st.get("blend", 0.3)))
		sim.body.reach = {"side": int(st.foot.get("side", 1)), "at": st.foot.from, "base": "stand"}
	if st.has("prop"):
		sim.body.set_prop(st.prop)
	if st.has("part"):
		_touched.append([st.part[0], st.part[1]])
	if st.has("blanket"):
		_touched.append([st.blanket[0], "#coperta"])
	if st.has("call"):
		(st.call as Callable).call()


func _apply(st: Dictionary, k: float) -> void:
	var e := smoothstep(0.0, 1.0, k)
	if st.has("pos"):
		var to: Vector3 = st.pos
		# il Sim cammina: velocità costante, così i piedi seguono il passo
		sim.position = _from_pos.lerp(to, k if st.get("pose", "") == "walk" else e)
	if st.has("yaw"):
		sim.rotation.y = lerp_angle(_from_yaw, float(st.yaw), e)
	if st.has("reach"):
		sim.body.reach.at = (st.reach.at as Callable).call()
	if st.has("foot"):
		var ft: Dictionary = st.foot
		sim.body.reach.at = (ft.from as Vector3).lerp(ft.to, e) + Vector3(0, float(ft.get("lift", 0.25)) * sin(PI * k), 0)
	if st.has("part"):
		var f = st.part[0]
		if is_instance_valid(f):
			f.set_part(st.part[1], lerpf(float(st.part[2]), float(st.part[3]), e))
	if st.has("blanket"):
		var fb = st.blanket[0]
		if is_instance_valid(fb):
			fb.set_blanket_fold(lerpf(float(st.blanket[1]), float(st.blanket[2]), e))


func _end_step(st: Dictionary) -> void:
	if st.has("prop_end"):
		sim.body.set_prop(st.prop_end)
	if st.has("call_end"):
		(st.call_end as Callable).call()
