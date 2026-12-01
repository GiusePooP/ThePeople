class_name Sim
extends Node3D
## Un Sim: bisogni, coda di azioni, movimento sulla griglia, lavoro e aspetto.

signal queue_changed

const WALK_SPEED := 1.25      # metri per minuto di gioco (a x1 circa 1,9 m/s)
const MAX_QUEUE := 6
const LAYER_SIMS := 8

var sim_name: String = "Sim"
var look: Dictionary = {}
var needs: Dictionary = {}
var queue: Array[SimAction] = []
var current: SimAction = null
var cell: Vector2i = Vector2i.ZERO
var job: Dictionary = {}          # {"career": int, "level": int, "good": int, "bad": int}
var at_work: bool = false
var leave_mood: float = 0.0
var lot: Lot
var is_fake: bool = false         # il sosia dell'evento "Il Sim sbagliato"
var dead: bool = false
var abduct: float = 0.0           # avanzamento del rapimento alieno (0..1)

var body: SimBody
var _plumbob: MeshInstance3D
var _plumb_mat: StandardMaterial3D
var _ring: MeshInstance3D
var _bubble: Label3D
var _path: Array = []
var _goals: Array = []
var _dest: Vector2i = Vector2i.ZERO
var _path_version: int = -1
var _stand_cell: Vector2i
var _idle: float = 0.0
var _warn_at: float = -9999.0
var _t: float = 0.0
var _scare_cool: float = -9999.0
var _shout_until: float = -1.0
var _shout_text: String = ""
var _shout_sub: String = ""
var _voice: AudioStreamPlayer3D
var _pitch: float = 1.0
var _sub: Label3D
var _chat_t: float = 1.0
var _need_said_at: float = -9999.0


func setup(n: String, appearance: Dictionary, the_lot: Lot, start: Vector2i) -> void:
	sim_name = n
	look = SimLook.normalized(appearance)
	lot = the_lot
	for nd in Catalog.NEEDS:
		needs[nd.id] = 75.0
	needs.ambiente = 45.0
	body = SimBody.new()
	add_child(body)
	body.build(look)
	_build_overlay()
	_pitch = Lingua.voice_pitch(look, n)
	teleport(start)


func teleport(c: Vector2i) -> void:
	cell = c
	position = Lot.cell_center(c)


func mood() -> float:
	var s := 0.0
	for nd in Catalog.NEEDS:
		s += needs[nd.id]
	return (s / Catalog.NEEDS.size() - 50.0) * 2.0


func lowest_need() -> Array:
	var best := ""
	var v := 101.0
	for nd in Catalog.NEEDS:
		if needs[nd.id] < v:
			v = needs[nd.id]
			best = nd.id
	return [best, v]


func job_title() -> String:
	if job.is_empty():
		return ""
	return Catalog.JOBS[job.career].levels[job.level]


func job_pay() -> int:
	if job.is_empty():
		return 0
	return Catalog.JOBS[job.career].pay[job.level]


# --- coda --------------------------------------------------------------------

func enqueue(a: SimAction) -> bool:
	if at_work:
		Game.notify("%s è al lavoro fino alle 17:00." % sim_name)
		return false
	if queue.size() >= MAX_QUEUE:
		if not a.autonomous:
			Game.notify("La coda di %s è piena." % sim_name)
		return false
	queue.append(a)
	queue_changed.emit()
	return true


func all_actions() -> Array[SimAction]:
	var out: Array[SimAction] = []
	if current:
		out.append(current)
	out.append_array(queue)
	return out


## Annulla l'azione i-esima di all_actions().
func cancel(i: int) -> void:
	if current:
		if i == 0:
			if current.kind == "work":
				Game.notify("%s ha rinunciato ad andare al lavoro." % sim_name)
				register_missed_work()
			_end()
			return
		i -= 1
	if i >= 0 and i < queue.size():
		queue.remove_at(i)
		queue_changed.emit()


func interrupt() -> void:
	queue.clear()
	if current:
		_end()
	queue_changed.emit()


func is_busy_with_work() -> bool:
	return current != null and current.kind == "work"


func available_for_social() -> bool:
	if at_work or not visible:
		return false
	if current == null:
		return true
	if current.kind in ["collapse", "work", "talk", "social"]:
		return false
	return not (current.state == "do" and current.pose in ["lie", "shower"])


# --- simulazione -------------------------------------------------------------

func tick(dm: float) -> void:
	if dm <= 0.0 or dead:
		return
	_decay(dm)
	if at_work:
		return
	_update_action(dm)
	_check_critical()


func _decay(dm: float) -> void:
	if is_fake:
		return   # i bisogni del sosia non si muovono mai: è un indizio
	var doing := current != null and current.state == "do"
	var sleeping := doing and current.fx.has("energia") and current.pose in ["lie", "doze"]
	var seated := doing and current.pose in ["sit", "lie", "doze"]
	for nd in Catalog.NEEDS:
		var id: String = nd.id
		if id == "ambiente":
			continue
		var r: float = Catalog.AWAY_DECAY[id] if at_work else nd.decay
		if not at_work:
			if sleeping and id != "energia":
				r *= 0.4
			if id == "comfort" and seated:
				r = 0.0
		needs[id] = clampf(needs[id] - r * dm, 0.0, 100.0)
	if not at_work:
		needs.ambiente = move_toward(needs.ambiente, lot.ambience_score(), 0.4 * dm)


func _update_action(dm: float) -> void:
	if current == null:
		if queue.is_empty():
			_idle += dm
			if Game.free_will and _idle > 12.0:
				_idle = 0.0
				Autonomy.choose(self)
			return
		current = queue.pop_front()
		queue_changed.emit()
		_begin(current)
		return
	_idle = 0.0
	match current.state:
		"walk":
			_walk(dm)
		"do":
			_do(dm)


func _begin(a: SimAction) -> void:
	var goals: Array = []
	match a.kind:
		"use":
			if not is_instance_valid(a.furniture) or not lot.furniture.has(a.furniture):
				_end()
				return
			if not a.furniture.is_free_for(self, a.adef.get("whole", false)):
				_fail("%s è già occupato." % a.furniture.def.name, a)
				return
			goals = lot.access_cells_for(a.furniture)
		"goto":
			goals = [a.target_cell]
		"wash":
			if a.plate == null or not is_instance_valid(a.plate) or not lot.plates.has(a.plate):
				_end()
				return
			goals = lot.plate_goals(a.plate)
		"clean":
			if not lot.puddles.has(a.target_cell):
				_end()
				return
			goals = lot.free_neighbors(a.target_cell)
			goals.append(a.target_cell)
		"social":
			var t: Sim = a.target_sim
			if not is_instance_valid(t) or not t.available_for_social():
				_fail("%s adesso non può." % (t.sim_name if is_instance_valid(t) else "L'altro Sim"), a)
				return
			goals = lot.free_neighbors(t.cell)
		"work":
			goals = [Lot.STOP_CELL]
		"flee":
			goals = [a.target_cell]
		"rescue", "banish":
			var t: Sim = a.target_sim
			if not is_instance_valid(t) or t.dead:
				_end()
				return
			goals = lot.free_neighbors(t.cell)
			goals.append(t.cell)
		"collapse", "talk", "stunned", "eat_here":
			_enter_do(a)
			return
	goals = _prefer_free(goals)
	if goals.is_empty() or not _plan(goals):
		_fail("%s non riesce ad arrivarci." % sim_name, a)
		if a.kind == "work":
			register_missed_work()
		return
	a.state = "walk"
	body.set_pose("walk")


## Preferisce celle dove non c'è già un altro Sim (se possibile).
func _prefer_free(goals: Array) -> Array:
	var taken: Array = []
	for s in Game.sims:
		if s != self and s.visible:
			taken.append(s.cell)
			if s.current and s.current.state == "walk":
				taken.append(s._dest)
	var free := goals.filter(func(g): return not taken.has(g))
	return free if not free.is_empty() else goals


func _fail(msg: String, a: SimAction) -> void:
	if not a.autonomous:
		Game.notify(msg)
	_end()


func _plan(goals: Array) -> bool:
	var p = lot.find_path(cell, goals)
	if p == null:
		return false
	_path = p
	_goals = goals
	_dest = Lot.cell_at(p[p.size() - 1]) if not p.is_empty() else cell
	_path_version = lot.version
	return true


func _walk(dm: float) -> void:
	if lot.version != _path_version:
		# il lotto è cambiato: ricalcola, aggiornando anche gli obiettivi
		if current.kind == "use" and is_instance_valid(current.furniture):
			_goals = lot.access_cells_for(current.furniture)
		if current.kind == "social" and is_instance_valid(current.target_sim):
			_goals = lot.free_neighbors(current.target_sim.cell)
		if _goals.is_empty() or not _plan(_goals):
			_fail("%s non riesce più ad arrivarci." % sim_name, current)
			return
	var dist := WALK_SPEED * dm * (1.9 if current.kind == "flee" else 1.0)
	while dist > 0.0 and not _path.is_empty():
		var tgt: Vector3 = _path[0]
		var to := tgt - position
		to.y = 0.0
		if current == null:
			return
		var length := to.length()
		if length > 0.001:
			rotation.y = atan2(to.x, to.z)
		if length <= dist:
			position = Vector3(tgt.x, 0.0, tgt.z)
			dist -= length
			_path.pop_front()
		else:
			position += to / length * dist
			dist = 0.0
	cell = Lot.cell_at(position)
	if _path.is_empty():
		_arrive()


func _arrive() -> void:
	var a := current
	position = Lot.cell_center(cell)
	match a.kind:
		"goto", "flee":
			_end()
		"rescue", "banish":
			var target: Sim = a.target_sim
			_end()
			if is_instance_valid(target) and Game.director:
				if a.kind == "rescue":
					Game.director.on_rescue(self, target)
				else:
					Game.director.on_banish(self, target)
		"work":
			a.state = "wait"
			body.set_pose("stand")
			rotation.y = 0.0   # guarda la strada
		"use":
			var f := a.furniture
			var seat := f.claim(self, a.adef.get("whole", false)) if is_instance_valid(f) else -1
			if seat < 0:
				_fail("%s è già occupato." % (f.def.name if is_instance_valid(f) else "L'oggetto"), a)
				return
			_stand_cell = cell
			if a.adef.get("use", "near") == "on":
				a.on_object = true
				var up: Vector3 = a.adef.get("use_pos", Vector3.ZERO)
				if f.seat_count() > 0 and not a.adef.get("whole", false):
					up = f.seat_pos(seat)
				position = f.world_point(up)
				rotation.y = f.rotation.y + float(a.adef.get("use_yaw", 0.0))
			else:
				_face(Vector3(f.center().x, 0, f.center().y))
			_enter_do(a)
		"clean":
			_face(Lot.cell_center(a.target_cell))
			_enter_do(a)
		"wash":
			_wash_step(a)
		"social":
			var t: Sim = a.target_sim
			if not is_instance_valid(t) or not t.available_for_social():
				_fail("%s adesso non può." % sim_name, a)
				return
			_face(t.position)
			t.receive_social(self, a)
			_enter_do(a)


func _enter_do(a: SimAction) -> void:
	a.owner = self
	a.state = "do"
	a.elapsed = 0.0
	body.set_pose(a.pose, float(a.adef.get("seat", 0.45)), float(a.adef.get("lie_h", 0.0)))
	body.set_prop(str(a.adef.get("prop", "")))
	if a.furniture and is_instance_valid(a.furniture):
		a.furniture.set_active(true)
		if a.pose == "lie" and a.furniture.has_blanket():
			a.furniture.set_covered(true)
	if a.extra and is_instance_valid(a.extra):
		a.extra.set_active(true)


## Lavare un piatto: prima lo si raccoglie, poi lo si porta al lavandino.
func _wash_step(a: SimAction) -> void:
	if a.stage == 0:
		if is_instance_valid(a.plate):
			_face(a.plate.position)
			lot.remove_plate(a.plate)
		a.plate = null
		body.set_prop("piatto_sporco")
		var sinks := lot.furniture.filter(func(f): return f.def_id == "lavandino" and f.is_free_for(self))
		var goals: Array = []
		var sink: Furniture = null
		for f in sinks:
			goals = lot.access_cells_for(f)
			if not goals.is_empty():
				sink = f
				break
		if sink == null:
			Game.notify("Non c'è un lavandino libero: %s butta via il piatto." % sim_name)
			_end()
			return
		a.stage = 1
		a.furniture = sink
		if not _plan(goals):
			_end()
			return
		a.state = "walk"
		body.set_pose("walk")
		return
	var f := a.furniture
	if f.claim(self) < 0:
		_fail("Il lavandino è occupato.", a)
		return
	_face(Vector3(f.center().x, 0, f.center().y))
	a.adef = {"id": "lava", "prop": "piatto_sporco"}
	a.fx = {"igiene": 0.3}
	a.dur = 8.0
	a.pose = "wash"
	_enter_do(a)


## Lato passivo di un'interazione: interrompe ciò che sta facendo e partecipa.
func receive_social(from: Sim, a: SimAction) -> void:
	var t := SimAction.new()
	t.kind = "talk"
	t.label = "%s con %s" % [a.adef.label, from.sim_name]
	t.adef = a.adef
	t.dur = a.dur
	t.fx = a.fx
	t.pose = "talk"
	t.partner = a
	a.partner = t
	if current:
		var keep := current
		_end()
		if keep.kind == "use" or keep.kind == "goto":
			keep.state = "pending"
			queue.push_front(keep)
	current = t
	_face(from.position)
	_enter_do(t)
	queue_changed.emit()


func _do(dm: float) -> void:
	var a := current
	a.elapsed += dm
	for k in a.fx:
		needs[k] = clampf(needs[k] + float(a.fx[k]) * dm, 0.0, 100.0)
	var full := false
	var stop_need: String = a.adef.get("stop_when", "")
	if stop_need != "":
		full = needs[stop_need] >= 99.5
	elif not a.fx.is_empty():
		full = true
		for k in a.fx:
			if a.fx[k] > 0 and needs[k] < 99.5:
				full = false
	if a.elapsed >= a.dur or full:
		_finish()


func _finish() -> void:
	var a := current
	var special: String = a.adef.get("special", "")
	if special == "job":
		find_job()
	elif special == "meal":
		_end()
		queue.push_front(Interazioni.eat_action(lot, self, float(a.adef.get("meal", 1.5))))
		queue_changed.emit()
		return
	elif special == "mail":
		Interazioni.check_mail(self)
	elif special != "" and Game.director:
		Game.director.on_special(self, special)
	if a.kind == "clean":
		lot.remove_puddle(a.target_cell)
	_end()


func _end() -> void:
	var a := current
	if a == null:
		return
	current = null
	if a.adef.get("leave_plate", false) and a.state == "do" and a.elapsed > 2.0:
		lot.add_plate(lot.plate_spot(global_position + Vector3(sin(rotation.y), 0, cos(rotation.y)) * 0.5))
	if a.furniture and is_instance_valid(a.furniture) and a.furniture.occupants().has(self):
		a.furniture.release(self)
		if a.furniture.occupants().is_empty():
			a.furniture.set_active(false)
			a.furniture.set_covered(false)
	if a.extra and is_instance_valid(a.extra):
		var others := Game.sims.filter(func(s): return s != self and s.current and s.current.extra == a.extra)
		if others.is_empty() and a.extra.user == null:
			a.extra.set_active(false)
	body.set_prop("")
	if a.on_object:
		teleport(_stand_cell)
	if a.partner:
		var p := a.partner
		a.partner = null
		p.partner = null
		var other = p.owner
		if other and is_instance_valid(other) and other.current == p:
			other._end()
	_path.clear()
	body.set_pose("stand")
	queue_changed.emit()


func _face(p: Vector3) -> void:
	var d := p - position
	if Vector2(d.x, d.z).length() > 0.01:
		rotation.y = atan2(d.x, d.z)


func _check_critical() -> void:
	if needs.vescica <= 0.0:
		interrupt()
		lot.add_puddle(cell)
		needs.vescica = 100.0
		needs.igiene = maxf(0.0, needs.igiene - 35.0)
		Game.notify("Oh no! %s non ha fatto in tempo ad arrivare in bagno." % sim_name)
	var sleeping := current != null and current.state == "do" and current.fx.has("energia") and current.pose in ["lie", "doze"]
	if needs.energia <= 0.0 and not sleeping and not (current and current.kind == "collapse"):
		interrupt()
		var a := SimAction.new()
		a.kind = "collapse"
		a.label = "Crollato dal sonno"
		a.dur = 240.0
		a.fx = {"energia": 0.22}
		a.pose = "lie"
		current = a
		_enter_do(a)
		Game.notify("%s è crollato sul pavimento dalla stanchezza." % sim_name)
		queue_changed.emit()
	if needs.fame < 8.0 and Game.minutes - _warn_at > 360.0:
		_warn_at = Game.minutes
		Game.notify("%s sta morendo di fame! Mandalo al frigorifero." % sim_name)


# --- lavoro ------------------------------------------------------------------

func find_job() -> void:
	var c := randi() % Catalog.JOBS.size()
	job = {"career": c, "level": 0, "good": 0, "bad": 0}
	Game.notify("%s è stato assunto come %s: %s al giorno. Il pulmino passa alle 8:00, dal lunedì al venerdì." % [sim_name, job_title(), Game.format_money(job_pay())])


func go_to_work() -> void:
	if job.is_empty() or at_work:
		return
	interrupt()
	speak("work_leave", 10.0)
	queue.append(SimAction.work())
	queue_changed.emit()


func is_waiting_for_car() -> bool:
	return current != null and current.kind == "work" and current.state == "wait"


func board_car() -> void:
	leave_mood = mood()
	current = null
	queue.clear()
	at_work = true
	visible = false
	queue_changed.emit()


func come_home() -> void:
	at_work = false
	visible = true
	teleport(Lot.STOP_CELL)
	speak("home", 8.0)
	var pay := job_pay()
	var title := job_title()
	if leave_mood >= -20.0:
		Game.earn(pay)
		job.good += 1
		Game.notify("%s è tornato dal lavoro: %s guadagnati." % [sim_name, Game.format_money(pay)])
		if job.good >= 4 and job.level < Catalog.JOBS[job.career].levels.size() - 1:
			job.level += 1
			job.good = 0
			Game.notify("Promozione! %s ora è %s (%s al giorno)." % [sim_name, job_title(), Game.format_money(job_pay())])
	else:
		@warning_ignore("integer_division")
		var half := pay / 2
		Game.earn(half)
		job.bad += 1
		Game.notify("%s è andato al lavoro di cattivo umore come %s: solo %s." % [sim_name, title, Game.format_money(half)])
		_check_fired()
	queue_changed.emit()


func register_missed_work() -> void:
	if job.is_empty():
		return
	job.bad += 1
	Game.notify("%s ha perso il pulmino: giornata di lavoro persa." % sim_name)
	_check_fired()


func _check_fired() -> void:
	if job.bad >= 3:
		Game.notify("%s è stato licenziato. Può cercare un nuovo lavoro al computer." % sim_name)
		job = {}


# --- paura e morte -----------------------------------------------------------

## Parla in Popolese: fumetto con la frase (e la traduzione) e voce.
## Il sosia parla al contrario.
func speak(key: String, minutes: float = 6.0) -> void:
	var ph := Lingua.phrase(key)
	if ph.is_empty():
		return
	_shout_text = Lingua.display(ph, is_fake)
	_shout_sub = "" if is_fake else "(%s)" % ph.get("ita", "")
	_shout_until = Game.minutes + minutes
	if _voice and visible:
		_voice.stream = Lingua.stream_for(ph, is_fake)
		_voice.pitch_scale = _pitch * randf_range(0.97, 1.03)
		_voice.volume_db = 3.0 if str(ph.pop).contains("!") else 0.0
		_voice.play()


## Spavento: il Sim urla, perde bisogni e scappa lontano dalla fonte.
## Con l'umore a pezzi può morire di paura.
func scare(src: Vector3, strength: float = 1.0, shout: String = "scream") -> void:
	if dead or at_work or is_fake or Game.minutes - _scare_cool < 45.0:
		return
	if current and current.kind in ["stunned", "collapse"]:
		return
	_scare_cool = Game.minutes
	strength *= SimLook.trait_fear(look)
	needs.comfort = maxf(0.0, needs.comfort - 15.0 * strength)
	needs.vescica = maxf(0.0, needs.vescica - 25.0 * strength)
	needs.divertimento = maxf(0.0, needs.divertimento - 10.0 * strength)
	needs.energia = maxf(0.0, needs.energia - 5.0 * strength)
	var limit := -30.0 if look.get("trait", "") == "fifone" else -45.0
	if mood() < limit and randf() < 0.2 * strength:
		die("è morto di paura.")
		return
	interrupt()
	speak(shout if randf() < 0.75 else "scream", 8.0)
	var away := _flee_cell(src)
	if away != cell:
		var a := SimAction.new()
		a.kind = "flee"
		a.label = "Scappa!"
		a.target_cell = away
		queue.push_front(a)
		queue_changed.emit()


func _flee_cell(src: Vector3) -> Vector2i:
	var best := cell
	var best_d := Vector2(src.x, src.z).distance_to(Vector2(position.x, position.z))
	for i in 40:
		var c := cell + Vector2i(randi_range(-7, 7), randi_range(-7, 7))
		if not lot.is_walkable(c):
			continue
		var d := Vector2(src.x, src.z).distance_to(Vector2(c.x + 0.5, c.y + 0.5))
		if d > best_d and lot.find_path(cell, [c]) != null:
			best_d = d
			best = c
	return best


## Paralizza il Sim per alcuni minuti di gioco (alieni).
func stun(minutes: float) -> void:
	if dead:
		return
	interrupt()
	var a := SimAction.new()
	a.kind = "stunned"
	a.label = "Paralizzato"
	a.dur = minutes
	a.pose = "stunned"
	current = a
	_enter_do(a)
	queue_changed.emit()


func is_stunned() -> bool:
	return current != null and current.kind == "stunned"


func die(cause: String) -> void:
	if dead:
		return
	if current:
		_end()
	queue.clear()
	dead = true
	Game.sims.erase(self)
	Game.notify("%s %s" % [sim_name, cause])
	lot.place_gravestone(cell, sim_name)
	body.set_pose("lie")
	var tw := create_tween()
	tw.tween_interval(1.5)
	tw.tween_property(self, "scale", Vector3(1, 0.01, 1), 0.8)
	tw.tween_callback(queue_free)
	Game.sim_removed.emit(self)


## Sparisce senza lasciare un corpo (rapito, cacciato, sosia dissolto).
func vanish(with_grave: bool = false) -> void:
	if dead:
		return
	if current:
		_end()
	queue.clear()
	dead = true
	Game.sims.erase(self)
	if with_grave:
		lot.place_gravestone(cell, sim_name)
	var tw := create_tween()
	tw.tween_property(self, "scale", Vector3(0.05, 1.6, 0.05), 0.6)
	tw.tween_callback(queue_free)
	Game.sim_removed.emit(self)


func make_fake() -> void:
	is_fake = true
	body.set_shadows(false)   # il sosia non ha ombra


# --- grafica -----------------------------------------------------------------

func _build_overlay() -> void:
	# rombo sopra la testa: due piramidi a base quadrata
	_plumbob = MeshInstance3D.new()
	var top := CylinderMesh.new()
	top.top_radius = 0.0
	top.bottom_radius = 0.13
	top.height = 0.22
	top.radial_segments = 4
	top.rings = 1
	var am := ArrayMesh.new()
	var st := SurfaceTool.new()
	st.append_from(top, 0, Transform3D(Basis(), Vector3(0, 0.11, 0)))
	st.append_from(top, 0, Transform3D(Basis(Vector3.RIGHT, PI), Vector3(0, -0.11, 0)))
	am = st.commit()
	_plumbob.mesh = am
	_plumb_mat = StandardMaterial3D.new()
	_plumb_mat.albedo_color = Color(0.3, 0.9, 0.35)
	_plumb_mat.emission_enabled = true
	_plumb_mat.emission_energy_multiplier = 0.7
	_plumb_mat.roughness = 0.2
	_plumbob.material_override = _plumb_mat
	_plumbob.position.y = 2.15
	_plumbob.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	add_child(_plumbob)

	_ring = MeshInstance3D.new()
	var tor := TorusMesh.new()
	tor.inner_radius = 0.36
	tor.outer_radius = 0.42
	_ring.mesh = tor
	var rm := StandardMaterial3D.new()
	rm.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	rm.albedo_color = Color(0.35, 1.0, 0.45)
	_ring.material_override = rm
	_ring.position.y = 0.04
	_ring.scale = Vector3(1, 0.15, 1)
	_ring.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	add_child(_ring)

	_bubble = Label3D.new()
	_bubble.billboard = BaseMaterial3D.BILLBOARD_ENABLED
	_bubble.no_depth_test = true
	_bubble.fixed_size = true        # stessa grandezza a ogni distanza della telecamera
	_bubble.pixel_size = 0.0007
	_bubble.font_size = 40
	_bubble.outline_size = 14
	_bubble.modulate = Color(1, 1, 1)
	_bubble.outline_modulate = Color(0.08, 0.15, 0.35)
	_bubble.position.y = 2.5
	_bubble.visible = false
	add_child(_bubble)
	_sub = Label3D.new()
	_sub.billboard = BaseMaterial3D.BILLBOARD_ENABLED
	_sub.no_depth_test = true
	_sub.fixed_size = true
	_sub.pixel_size = 0.0007
	_sub.font_size = 28
	_sub.outline_size = 10
	_sub.modulate = Color(0.85, 0.88, 0.95)
	_sub.outline_modulate = Color(0.05, 0.08, 0.2)
	_sub.position.y = 2.5
	_sub.offset = Vector2(0, -34)
	_sub.visible = false
	add_child(_sub)
	_voice = AudioStreamPlayer3D.new()
	_voice.bus = "Voci"
	_voice.position.y = 1.6
	_voice.unit_size = 6.0
	_voice.max_distance = 45.0
	add_child(_voice)

	var area := Area3D.new()
	area.collision_layer = LAYER_SIMS
	area.collision_mask = 0
	area.monitoring = false
	area.set_meta("sim", self)
	var cs := CollisionShape3D.new()
	var cap := CapsuleShape3D.new()
	cap.radius = 0.32
	cap.height = 1.9
	cs.shape = cap
	cs.position.y = 0.95
	area.add_child(cs)
	add_child(area)


func _process(delta: float) -> void:
	var rate := minf(Game.SPEEDS[Game.speed], 2.5) if Game.mode == "live" else 0.0
	_t += delta
	body.animate(delta * rate)
	var selected: bool = Game.selected_sim == self
	_plumbob.visible = selected
	_ring.visible = selected
	if selected:
		_plumbob.rotation.y = _t * 1.6
		_plumbob.position.y = 2.15 + sin(_t * 2.0) * 0.04
		var hue := clampf((mood() + 100.0) / 200.0, 0.0, 1.0) * 0.33
		var c := Color.from_hsv(hue, 0.85, 0.9)
		_plumb_mat.albedo_color = c
		_plumb_mat.emission = c
	if is_fake and current == null and queue.is_empty():
		var cam := get_viewport().get_camera_3d()
		if cam:
			var d := cam.global_position - global_position
			rotation.y = lerp_angle(rotation.y, atan2(d.x, d.z), minf(1.0, delta * 3.0))
	_chatter(delta)
	_update_bubble()


func _update_bubble() -> void:
	var text := ""
	var sub := ""
	if Game.minutes < _shout_until:
		text = _shout_text
		sub = _shout_sub
	elif current and current.state == "do" and (current.pose == "lie" and current.fx.has("energia") or current.pose == "doze"):
		text = "z z Z"
	elif current == null and queue.is_empty() and not at_work:
		var ln := lowest_need()
		if ln[1] < 25.0 and Game.minutes - _need_said_at > 60.0 and Game.mode == "live" and Game.speed > 0:
			_need_said_at = Game.minutes
			speak(ln[0], 15.0)
	_bubble.visible = text != ""
	_bubble.text = text
	_sub.visible = text != "" and sub != "" and Game.subtitles
	_sub.text = sub


## Mentre chiacchiera, telefona, balla... dice frasi a intervalli.
func _chatter(delta: float) -> void:
	if current == null or current.state != "do" or Game.mode != "live" or Game.speed == 0:
		return
	var key := ""
	if current.kind in ["social", "talk"]:
		key = current.adef.get("voice", "chat")
	else:
		key = current.adef.get("voice", "")
	if key == "":
		return
	_chat_t -= delta * minf(Game.SPEEDS[Game.speed], 2.0)
	if _chat_t <= 0.0:
		_chat_t = randf_range(2.2, 3.8) / float(current.adef.get("voice_rate", 1.0))
		speak(key, 3.0)


# --- salvataggio -------------------------------------------------------------

func serialize() -> Dictionary:
	return {"name": sim_name, "look": SimLook.to_save(look), "needs": needs.duplicate(), "cell": [cell.x, cell.y],
		"job": job.duplicate(), "at_work": at_work, "leave_mood": leave_mood, "is_fake": is_fake}


static func decode_look(d: Dictionary) -> Dictionary:
	return SimLook.from_save(d)


func apply_saved(d: Dictionary) -> void:
	for k in d.get("needs", {}):
		needs[k] = float(d.needs[k])
	var j: Dictionary = d.get("job", {})
	if not j.is_empty():
		job = {"career": int(j.career), "level": int(j.level), "good": int(j.good), "bad": int(j.bad)}
	at_work = d.get("at_work", false)
	leave_mood = float(d.get("leave_mood", 0.0))
	if d.get("is_fake", false):
		make_fake()
	visible = not at_work
	var c: Array = d.get("cell", [Lot.STOP_CELL.x, Lot.STOP_CELL.y])
	teleport(Vector2i(int(c[0]), int(c[1])))
