class_name Sim
extends Node3D
## Un Sim: bisogni, coda di azioni, movimento sulla griglia, lavoro e aspetto.

signal queue_changed

var _seq: Sequenza = null       # scenetta in corso (entrare nella doccia, mettersi a letto...)
var _quick_end := false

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
var away_until: float = -1.0       # fuori casa a fare la spesa fino a questo minuto
var leave_mood: float = 0.0
var lot: Lot
var is_fake: bool = false         # il sosia dell'evento "Il Sim sbagliato"
var dead: bool = false
var abduct: float = 0.0           # avanzamento del rapimento alieno (0..1)
var npc: bool = false             # vicino di passaggio / sosia: non fa parte della famiglia
var invited: bool = true           # PNG e sosia: entrano in casa solo se invitati
var wild: bool = false            # PNG con bisogni e libero arbitrio (lo skinwalker)
## Sanità mentale: la "vita" durante gli eventi paranormali (a 0 il Sim muore).
var sanity: float = 100.0
var skills: Dictionary = {}
var wishes: Array = []            # [{"id", "t"}]
var fears: Array = []
var memories: Array = []          # [{"d": giorno, "t": testo, "g": bello?}]
var stats: Dictionary = {}
var mood_mods: Array = []         # [[valore, fino_a_minuto]]
var _sanity_warn := 100.0
var sick := false                # malato (infestazione): si muove e fa tutto più lentamente
var illness: Dictionary = {}     # malattia "normale" (Servizi): {"until": minuto, "why": testo}
var mirror_talk := 0.0           # minuti di fila passati a parlare col riflesso
var _life_t := 0.0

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
	skills = SimLife.new_skills()
	body = SimBody.new()
	add_child(body)
	body.build(look)
	_build_overlay()
	# i Sim veri non compaiono nello specchio: lì c'è il loro riflesso (MirrorView)
	body.set_layers(MirrorView.SIM_LAYER)
	SimBody.apply_layers(self, MirrorView.SIM_LAYER)
	_pitch = Lingua.voice_pitch(look, n)
	teleport(start)


func teleport(c: Vector2i) -> void:
	if not _seat_hold.is_empty():
		_seat_hold = {}
		body.set_pose("stand")
	cell = c
	position = Lot.cell_center(c)


func mood() -> float:
	var s := 0.0
	for nd in Catalog.NEEDS:
		s += needs[nd.id]
	var m := (s / Catalog.NEEDS.size() - 50.0) * 2.0
	for mm in mood_mods:
		m += float(mm[0])
	return clampf(m, -100.0, 100.0)


## Umore extra temporaneo (desideri realizzati, paure avverate...).
func add_mood(v: float, minutes: float) -> void:
	mood_mods.append([v, Game.minutes + minutes])


## Toglie sanità mentale. A zero il Sim muore: cause descrive come.
func lose_sanity(amount: float, cause: String) -> void:
	if dead or is_fake or npc or amount <= 0.0:
		return
	amount *= SimLook.trait_fear(look)
	sanity = maxf(0.0, sanity - amount)
	if sanity <= 0.0:
		die(cause if cause != "" else "ha perso la ragione: il cuore non ha retto al terrore.")
		return
	for th in [50.0, 25.0, 10.0]:
		if sanity <= th and _sanity_warn > th:
			_sanity_warn = th
			Game.notify("%s sta perdendo la ragione (sanità mentale %d). Tienilo lontano da ciò che lo spaventa." % [sim_name, int(sanity)])
			break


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
	if not a.autonomous and not at_work and Game.director and Game.director.refuses(self, a):
		return false
	if at_work and a.autonomous:
		return false
	if at_work and queue.is_empty():
		# fuori casa: l'ordine resta in coda e lo farà appena torna
		Game.notify("%s è fuori casa: lo farà appena torna." % sim_name)
	if a.kind == "use" and a.adef.has("stairs") and is_instance_valid(a.furniture):
		a = SimAction.stairs(a.furniture, int(a.adef.stairs), a.autonomous)
	if a.kind == "use" and a.adef.has("expand"):
		var list := _expand(a)
		if list.is_empty():
			return false
		if not a.autonomous:
			_drop_autonomous()
		if queue.size() >= MAX_QUEUE:
			if not a.autonomous:
				Game.notify("La coda di %s è piena." % sim_name)
			return false
		for x in list:
			x.autonomous = a.autonomous
			queue.append(x)
		queue_changed.emit()
		return true
	if not a.autonomous:
		_drop_autonomous()
	if queue.size() >= MAX_QUEUE:
		if not a.autonomous:
			Game.notify("La coda di %s è piena." % sim_name)
		return false
	queue.append(a)
	queue_changed.emit()
	return true


## Azioni composte: cucinare, buttare la spazzatura, uscire a fare la spesa.
func _expand(a: SimAction) -> Array:
	match str(a.adef.expand):
		"meal":
			return Cucina.meal_chain(self, a)
		"trash_food":
			return Cucina.trash_chain(self, a.furniture)
		"empty_bin":
			if int(a.furniture.get_meta("fill", 0)) <= 0:
				Game.notify("Il cestino è già vuoto.")
				return []
			return Cucina.empty_bin_chain(self, a.furniture)
		"shop":
			return [Cucina.shop_action()]
		"resume":
			return CucinaStato.resume_chain(self, a.furniture)
	return []


## Toglie dalla coda le azioni collegate a quella che è saltata.
func _drop_chain(a: SimAction) -> void:
	if a == null or a.chain_id == 0:
		return
	var before := queue.size()
	queue.assign(queue.filter(func(q): return q.chain_id != a.chain_id))
	if before != queue.size():
		queue_changed.emit()


## Gli ordini del giocatore hanno sempre la precedenza: le azioni scelte dal
## Sim per conto suo vengono annullate (anche quella in corso).
func _drop_autonomous() -> void:
	var before := queue.size()
	# il pasto già nel piatto non si butta: si finisce, poi si fa il resto
	queue.assign(queue.filter(func(q): return not q.autonomous or q.adef.get("keep", false)))
	if current and current.autonomous and not current.adef.get("keep", false) and not current.kind in ["collapse", "stunned", "flee", "work", "talk"]:
		_end()
	elif before != queue.size():
		queue_changed.emit()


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
			_drop_chain(current)
			_end()
			return
		i -= 1
	if i >= 0 and i < queue.size():
		_drop_groceries(queue[i])
		queue.remove_at(i)
		queue_changed.emit()


func interrupt() -> void:
	for q in queue:
		_drop_groceries(q)
	queue.clear()
	if current:
		_quick_end = true      # emergenza: niente scenette, si molla tutto
		_end()
		_quick_end = false
	queue_changed.emit()


func is_busy_with_work() -> bool:
	return current != null and current.kind == "work"


## Un altro Sim vuole parlarmi: se sto facendo qualcosa di mia iniziativa la lascio
## e lo aspetto girato verso di lui (se me ne sto andando, no).
func request_talk(from: Sim) -> void:
	if dead or at_work or is_fake or not visible or from == self:
		return
	if current and current.kind == "await_talk" and current.target_sim == from:
		return
	if current:
		if current.kind in ["work", "shopping", "flee", "collapse", "stunned", "talk", "social", "leave"]:
			return
		if not current.autonomous:
			return
		if current.state == "do" and current.pose in ["lie", "shower"]:
			return
	if current:
		_end()
	var w := SimAction.new()
	w.kind = "await_talk"
	w.label = "Aspetta %s" % from.sim_name
	w.target_sim = from
	w.dur = 60.0
	w.pose = "stand"
	w.autonomous = true
	current = w
	_enter_do(w)
	queue_changed.emit()


func available_for_social() -> bool:
	if at_work or not visible:
		return false
	if current == null:
		return true
	if current.kind == "await_talk":
		return true
	if current.kind in ["collapse", "work", "talk", "social"]:
		return false
	return not (current.state == "do" and current.pose in ["lie", "shower"])


# --- simulazione -------------------------------------------------------------

func tick(dm: float) -> void:
	if dm <= 0.0 or dead:
		return
	if npc and not wild:
		_update_action(dm)   # vicini: niente bisogni, niente libero arbitrio
		return
	_decay(dm)
	if at_work:
		if away_until >= 0.0 and Game.minutes >= away_until:
			away_until = -1.0
			at_work = false
			if has_meta("away_doc"):
				remove_meta("away_doc")
				visible = true
				teleport(Lot.STOP_CELL)
				Game.notify("%s è tornato dalla guardia medica." % sim_name)
			else:
				Cucina.shop_return(self)
		return
	_update_action(dm)
	_check_critical()


func _decay(dm: float) -> void:
	if is_fake and not wild:
		return   # i bisogni del sosia non si muovono mai: è un indizio
	if not npc:
		_life(dm)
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
		r *= _pers_decay(id)
		needs[id] = clampf(needs[id] - r * dm, 0.0, 100.0)
	if not at_work:
		needs.ambiente = move_toward(needs.ambiente, lot.ambience_score(), 0.4 * dm)


## Quanto la personalità accelera o rallenta un bisogno (tratto a 5 = come tutti).
func _pers_decay(id: String) -> float:
	if npc:
		return 1.0
	match id:
		"sociale":
			return 0.6 + 0.08 * SimLook.pers(look, "socievole")
		"divertimento":
			return 0.6 + 0.08 * SimLook.pers(look, "giocherellone")
		"igiene":
			return 1.2 - 0.04 * SimLook.pers(look, "ordinato")
		"energia":
			return 1.1 - 0.02 * SimLook.pers(look, "attivo")
	return 1.0


## Sanità mentale, umore temporaneo, desideri: aggiornati col passare del tempo.
func _life(dm: float) -> void:
	var event_on: bool = Game.director != null and Game.director.active != null
	if is_sleeping():
		sanity = minf(100.0, sanity + 0.12 * dm)        # dormire rimette in sesto la mente
	elif not event_on:
		sanity = move_toward(sanity, 100.0, 0.015 * dm)  # da svegli torna piano piano
	if current and current.state == "do" and current.kind in ["social", "talk"] and event_on:
		sanity = minf(100.0, sanity + 0.25 * dm)        # stare vicini aiuta a non impazzire
	if sanity > 60.0:
		_sanity_warn = 100.0
	if not mood_mods.is_empty():
		mood_mods = mood_mods.filter(func(mm): return Game.minutes < float(mm[1]))
	_life_t += dm
	if _life_t >= 30.0 and not npc:
		_life_t = 0.0
		var hh := Game.hour_f()
		if is_sleeping() and sanity < 40.0 and (hh >= 23.5 or hh < 4.5) and not is_fake and randf() < 0.08 \
				and Game.minutes - float(get_meta("sleepwalk_at", -9999.0)) > 600.0:
			sleepwalk()   # al massimo una volta per notte
		if wishes.size() < 3:
			SimLife.refresh(self)
		SimLife.check(self)


## Seduto che passa a un'altra azione sullo stesso posto (divano -> TV): resta
## seduto, senza alzarsi per un fotogramma.
var _seat_hold: Dictionary = {}


func _release_seat_hold() -> void:
	if _seat_hold.is_empty():
		return
	var c: Vector2i = _seat_hold.cell
	_seat_hold = {}
	teleport(c)
	body.set_pose("stand")


func _update_action(dm: float) -> void:
	if current == null:
		if not _seat_hold.is_empty() and not queue.is_empty():
			var nx: SimAction = queue[0]
			if nx.kind == "use" and nx.adef.get("use", "near") == "on" and nx.furniture == _seat_hold.f \
					and is_instance_valid(nx.furniture) and nx.furniture.is_free_for(self, nx.adef.get("whole", false)):
				cell = _seat_hold.cell
				_seat_hold = {}
				current = queue.pop_front()
				queue_changed.emit()
				_arrive()
				return
		_release_seat_hold()
		if queue.is_empty() and visible and not dead and _idle > 1.0 and _crowded():
			# fermo addosso a un altro Sim: fa un passo di lato
			var free := lot.free_neighbors(cell).filter(func(c): return not Game.sims.any(func(o): return o != self and is_instance_valid(o) and o.visible and o.cell == c))
			if not free.is_empty():
				var step := SimAction.goto(free[randi() % free.size()])
				step.autonomous = true
				enqueue(step)
				return
		if queue.is_empty():
			_idle += dm
			if (Game.free_will or wild) and _idle > 12.0 and (not npc or wild):
				_idle = 0.0
				Autonomy.choose(self)
			return
		current = queue.pop_front()
		queue_changed.emit()
		_begin(current)
		return
	_idle = 0.0
	if _seq != null:
		_seq.tick(dm * scene_scale())
		return
	if current.state == "do" and current.pose == "lie" and is_instance_valid(current.furniture) and current.furniture.has_blanket() and visible:
		current.furniture.set_sleeper_roll(current.furniture.to_local(global_position).x, body.sleep_roll)
	match current.state:
		"walk":
			_walk(dm)
		"do":
			_do(dm)


func _begin(a: SimAction) -> void:
	_release_seat_hold()
	# l'obiettivo è su un altro piano: prima le scale
	if Game.piani and a.kind != "stairs":
		var tl := _target_lot(a)
		if tl != null and tl != lot:
			var legs: Array = Game.piani.route(lot, tl)
			if legs.is_empty():
				_fail("%s non trova delle scale per arrivarci." % sim_name, a)
				return
			queue.push_front(a)
			for i in range(legs.size() - 1, -1, -1):
				queue.push_front(SimAction.stairs(legs[i][0], legs[i][1], a.autonomous))
			current = null
			queue_changed.emit()
			return
	var goals: Array = []
	match a.kind:
		"stairs":
			var sf: Furniture = a.furniture
			if not is_instance_valid(sf) or Piani.lot_of(sf) == null:
				_end()
				return
			var lower := Piani.lot_of(sf)
			if (a.extra_cell.x > 0 and lot.level == lower.level + 1) or (a.extra_cell.x < 0 and lot == lower):
				_end()   # è già lì
				return
			if a.extra_cell.x > 0:
				if lot != lower:
					_fail("%s non è al piano giusto per quelle scale." % sim_name, a)
					return
				goals = [Piani.stairs_bottom(sf)]
			else:
				if lot.level != lower.level + 1:
					_fail("%s non è al piano giusto per quelle scale." % sim_name, a)
					return
				goals = [Piani.stairs_top(sf)]
		"use":
			if not is_instance_valid(a.furniture) or not lot.furniture.has(a.furniture):
				_end()
				return
			if a.adef.get("book", false) and not a.has_meta("book_in_hand"):
				# il libro lasciato a terra l'ultima volta: prima si va a raccoglierlo
				var old := lot.book_of(sim_name)
				if old:
					var bg: Array = _prefer_free(lot.plate_goals(old))
					a.set_meta("book_in_hand", true)
					if not bg.is_empty() and _plan(bg):
						a.set_meta("fetch_book", old)
						a.state = "walk"
						body.set_pose("walk")
						return
					lot.remove_book(old)   # irraggiungibile: il libro "riappare" in mano
			if not a.furniture.is_free_for(self, a.adef.get("whole", false)):
				_fail("%s è già occupato." % a.furniture.def.name, a)
				return
			goals = _use_goals(a)
			if a.furniture.def.get("needs_chair", false):
				# al computer ci si siede: si va alla sedia che ha davanti
				var ch: Furniture = lot.pc_chair(a.furniture)
				if ch == null:
					_fail("Per usare il computer serve una sedia davanti, rivolta verso di lui.", a)
					return
				if not ch.is_free_for(self):
					_fail("La sedia del computer è occupata.", a)
					return
				a.set_meta("chair", ch)
				goals = lot.access_cells_for(ch)
		"book":
			if a.plate == null or not is_instance_valid(a.plate) or not lot.books.has(a.plate):
				_end()
				return
			goals = lot.plate_goals(a.plate)
		"goto":
			goals = [a.target_cell]
		"wash":
			if a.plate == null or not is_instance_valid(a.plate) or not (lot.plates.has(a.plate) or a.plate.has_meta("left")):
				_end()
				return
			if a.adef.get("resume_eat", false) and not bool(a.plate.get_meta("rot", false)):
				# il piatto a metà sul tavolo: ci si siede davanti e lo si finisce lì
				var r := Interazioni.resume_at_table(lot, self, a.plate)
				if r:
					r.autonomous = a.autonomous
					_end()
					queue.push_front(r)
					queue_changed.emit()
					return
			goals = lot.plate_goals(a.plate)
		"paper":
			if a.plate == null or not is_instance_valid(a.plate) or not lot.papers.has(a.plate):
				_fail("Il giornale non c'è più.", a)
				return
			goals = lot.plate_goals(a.plate)
		"clean":
			if not lot.puddles.has(a.target_cell):
				_end()
				return
			goals = lot.free_neighbors(a.target_cell)
			if goals.is_empty():
				goals.append(a.target_cell)
		"social":
			var t: Sim = a.target_sim
			if not is_instance_valid(t) or not t.available_for_social():
				_fail("%s adesso non può." % (t.sim_name if is_instance_valid(t) else "L'altro Sim"), a)
				return
			t.request_talk(self)
			goals = lot.free_neighbors(t.cell)
		"work", "shopping":
			goals = [Lot.STOP_CELL]
		"flee":
			goals = [a.target_cell]
		"rescue", "banish", "let_in", "kill", "fight_thief":
			var t: Sim = a.target_sim
			if not is_instance_valid(t) or t.dead:
				_end()
				return
			goals = lot.free_neighbors(t.cell)
			goals.append(t.cell)
		"stare":
			goals = [a.target_cell]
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
	if a.adef.has("carry"):
		body.set_prop(str(a.adef.carry))   # porta qualcosa in mano mentre cammina


## C'è un altro Sim fermo praticamente nello stesso punto?
func _crowded() -> bool:
	for o in Game.sims:
		if o != self and is_instance_valid(o) and o.visible and not o.dead and o.lot == lot and (o.current == null or o.current.state != "walk"):
			if Vector2(o.position.x - position.x, o.position.z - position.z).length() < 0.3 and get_instance_id() > o.get_instance_id():
				return true
	return false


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
	_drop_chain(a)
	_end()


func _plan(goals: Array) -> bool:
	if not invited and (npc or is_fake):
		# ospiti e sconosciuti restano fuori finché qualcuno non li fa entrare
		goals = goals.filter(func(c): return not lot.is_indoor(c))
		if goals.is_empty():
			return false
	var p = lot.find_path(cell, goals)
	if p == null:
		return false
	_path = p
	_goals = goals
	_dest = Lot.cell_at(p[p.size() - 1]) if not p.is_empty() else cell
	_path_version = lot.version
	return true


## Dove mettersi per usare un oggetto. La TV in piedi si guarda da davanti, a un paio
## di passi, nella stessa stanza: così lo schermo si vede davvero.
func _use_goals(a: SimAction) -> Array:
	var f := a.furniture
	if a.adef.get("tv_front", false):
		var out: Array = []
		var room := lot.room_of(f.anchor)
		for dist in [2, 3, 1]:
			for side in [0, -1, 1]:
				var w := f.center() + f.rotate_local(Vector2(side, dist))
				var c := Vector2i(floori(w.x), floori(w.y))
				if Lot.in_bounds(c) and lot.is_walkable(c) and lot.room_of(c) == room and not out.has(c):
					out.append(c)
		if not out.is_empty():
			return out
	return lot.access_cells_for(f)


func _walk(dm: float) -> void:
	if lot.version != _path_version:
		# il lotto è cambiato: ricalcola, aggiornando anche gli obiettivi
		if current.kind == "use" and is_instance_valid(current.furniture):
			_goals = _use_goals(current)
		if current.kind == "social" and is_instance_valid(current.target_sim):
			_goals = lot.free_neighbors(current.target_sim.cell)
		if _goals.is_empty() or not _plan(_goals):
			_fail("%s non riesce più ad arrivarci." % sim_name, current)
			return
	body.gait = "run" if current.kind == "flee" else ("sleep" if current.sleepwalk else ("sneak" if has_meta("sneak") else ("slow" if sick or body.prop_name == "sacco" else "walk")))
	var heavy := body.prop_name == "sacco"
	var dist := WALK_SPEED * dm * (1.9 if current.kind == "flee" else (0.55 if current.sleepwalk else (0.4 if has_meta("sneak") else 1.0))) * (0.6 if sick else 1.0) * (0.7 if heavy else 1.0)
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
	var prev_cell := cell
	cell = Lot.cell_at(position)
	if cell != prev_cell and visible and (cell - prev_cell).length_squared() == 1:
		var e := Lot.edge_between(prev_cell, cell)
		if lot.walls.has(e) and lot.walls[e].type == "door":
			# la porta si apre e si chiude dietro di lui
			Audio.sfx_at(self, global_position + Vector3(0, 1.0, 0), "porta_passa", -6.0, randf_range(0.92, 1.06))
	if _path.is_empty():
		_arrive()


func _arrive() -> void:
	var a := current
	position = Lot.cell_center(cell)
	if a.kind == "stairs":
		a.state = "do"
		a.elapsed = 0.0
		a.owner = self
		body.stair = a.furniture
		body.stair_up = a.extra_cell.x > 0
		body.set_pose("stairs", 0.45, 0.0, false, 0.25)
		if a.extra_cell.x < 0:
			# si scende: si passa al piano di sotto, in cima ai gradini
			var sf: Furniture = a.furniture
			change_lot(Piani.lot_of(sf), Piani.stairs_bottom(sf))
			position = sf.world_point(Vector3(0, Lot.LEVEL_H, -1.6))
		return
	if a.kind == "use" and a.has_meta("fetch_book"):
		# raccolto il libro da terra: si cerca una seduta, altrimenti si legge lì in piedi
		var old: Node3D = a.get_meta("fetch_book")
		a.remove_meta("fetch_book")
		_pickup_then(a, old, "libro", func():
			if is_instance_valid(old):
				lot.remove_book(old)
			if not _read_seated(a):
				_read_standing(a))
		return
	match a.kind:
		"goto", "flee":
			_end()
		"rescue", "banish", "let_in", "kill", "fight_thief":
			var target: Sim = a.target_sim
			_end()
			if a.kind == "fight_thief":
				if is_instance_valid(target):
					Visite.fight_thief(self, target)
				return
			if is_instance_valid(target) and Game.director:
				if a.kind == "rescue":
					Game.director.on_rescue(self, target)
				elif a.kind == "let_in":
					if Game.director.active is EventDoppelganger:
						Game.director.active.let_in(self)
				elif a.kind == "kill":
					if Game.director.active is EventDoppelganger:
						Game.director.active.try_kill(self)
				else:
					Game.director.on_banish(self, target)
		"shopping":
			if visible and not dead and (Game.society() < 0.5 or Game.money >= Cucina.SHOP_PRICE):
				# s'incammina lungo il marciapiede finché non esce dalla vista
				a.state = "enter"
				a.owner = self
				a.set_meta("abort_cell", cell)
				var away := Vector3(-3.0, position.y, position.z)
				_seq = Sequenza.new(self, [{"pose": "walk", "pos": away, "yaw": -PI * 0.5,
					"dur": clampf(position.distance_to(away) / 1.25, 1.0, 12.0)}], func():
					_seq = null
					if current == a:
						_end_now()
						leave_for_shopping())
				_seq.start()
				return
			_end()
			leave_for_shopping()
		"stare":
			_face(Lot.cell_center(a.extra_cell))
			_enter_do(a)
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
			if a.has_meta("chair"):
				var ch: Furniture = a.get_meta("chair")
				if not is_instance_valid(ch) or ch.claim(self) < 0:
					f.release(self)
					_fail("La sedia del computer è occupata.", a)
					return
			_stand_cell = cell
			# prima la scenetta d'entrata (aprire la porta, sedersi, accendere...), poi l'azione
			var steps: Array = Transizioni.enter(self, a, seat) if visible and not dead else []
			if not steps.is_empty():
				a.state = "enter"
				a.owner = self
				_seq = Sequenza.new(self, steps, func():
					_seq = null
					if current == a:
						_place_and_do(a, seat))
				_seq.start()
				return
			_place_and_do(a, seat)
		"clean":
			_face(Lot.cell_center(a.target_cell))
			_enter_do(a)
		"wash":
			_wash_step(a)
		"paper":
			var trash: bool = a.adef.get("special", "") == "trash" or bool(a.plate.get_meta("rot", false)) if is_instance_valid(a.plate) else false
			_pickup_then(a, a.plate, "giornale_rotolo" if trash else "giornale", func():
				lot.remove_paper(a.plate)
				if trash:
					# lo porta davvero al cestino (o al cassonetto fuori)
					_end()
					var tr := Cucina.paper_trash_action(self)
					if tr:
						tr.autonomous = a.autonomous
						queue.push_front(tr)
						queue_changed.emit()
					return
				# il giornale si legge seduti, se c'è una sedia libera; altrimenti in piedi
				if not _read_seated(a):
					_enter_do(a))
		"book":
			# libro trovato per terra: lo si raccoglie e lo si riporta alla libreria
			_pickup_then(a, a.plate, "libro", func():
				var shelf := lot.nearest_shelf(position)
				lot.remove_book(a.plate)
				_end()
				if shelf:
					_push_book_return(shelf, a.autonomous))
		"social":
			_social_start(a)


## Comincia un'interazione con un altro Sim (dopo il passo di avvicinamento).
func _social_start(a: SimAction) -> void:
		var t: Sim = a.target_sim
		if not is_instance_valid(t) or not t.available_for_social():
			_fail("%s adesso non può." % sim_name, a)
			return
		var close := float(a.adef.get("close", 0.0))
		if close > 0.0 and not a.has_meta("stepped"):
			# abbraccio, cinque, schiaffo: chi comincia fa un passo verso l'altro
			var dir := (t.position - position)
			dir.y = 0.0
			dir = dir.normalized() if dir.length() > 0.01 else Vector3.FORWARD
			var goal := t.position - dir * close
			goal.y = position.y
			a.set_meta("stepped", true)
			if visible and goal.distance_to(position) > 0.04:
				a.state = "enter"
				a.owner = self
				_seq = Sequenza.new(self, [{"pose": "walk", "pos": goal, "yaw": atan2(dir.x, dir.z),
					"dur": clampf(goal.distance_to(position) / 1.1, 0.25, 0.9), "blend": 0.2}], func():
					_seq = null
					if current == a:
						_social_start(a))
				_seq.start()
				return
			position = goal
		_face(t.position)
		t._face(position)
		if t.current and t.current.kind == "await_talk":
			t.current.dur = maxf(t.current.elapsed + a.dur + 2.0, t.current.dur)
			t.body.set_pose("talk")
		a.extra_cell = Vector2i(1 if Socialita.accepts(self, t, a.adef) else 0, 0)
		if a.extra_cell.x == 0:
			# rifiutato: l'altro si tira indietro
			a.dur = 3.0
			a.fx = {}
			a.adef = a.adef.merged({"anim": ["talk", "reject"], "rejected": true}, true)
			if a.adef.has("close"):
				t.position += (t.position - position).normalized() * 0.25
		var anims: Array = a.adef.get("anim", [])
		if not anims.is_empty():
			a.pose = anims[0]
		t.receive_social(self, a)
		if a.extra_cell.x == 1 and close > 0.0:
			body.partner = t.body
			t.body.partner = body
		_enter_do(a)


## Cucina: quando comincia un passo. Il tagliere compare sul piano mentre si taglia;
## la padella va sul fornello (con il cibo del tagliere, o quella lasciata a metà).
func _kitchen_start(a: SimAction) -> void:
	var f := a.furniture
	if not is_instance_valid(f):
		return
	var id: String = a.adef.get("id", "")
	if id == "taglia":
		CucinaStato.set_board(f, str(a.adef.get("chain", "cucina")), float(a.adef.get("meal", 1.5)), a.dur)
	elif a.adef.get("special", "") == "meal" and (f.def_id == "fornello" or f.def_id == "barbecue"):
		if f.has_meta("padella"):
			var pd: Dictionary = f.get_meta("padella")
			a.dur = float(pd.rem)
			a.adef = a.adef.merged({"meal": float(pd.meal)}, true)
		else:
			# gli ingredienti tagliati passano dal tagliere alla padella
			var counter: Furniture = null
			var bd := INF
			for c in lot.furniture:
				if CucinaStato.board_ok(c) and c.position.distance_to(f.position) < bd:
					bd = c.position.distance_to(f.position)
					counter = c
			if counter:
				var b := CucinaStato.take_board(counter)
				a.adef = a.adef.merged({"meal": float(b.get("meal", a.adef.get("meal", 1.5)))}, true)
		a.set_meta("pan_total", a.dur)
		CucinaStato.set_pan(f, float(a.adef.get("meal", 1.5)), a.dur, true)


## Cucina: un passo finito o interrotto. Il tagliere resta con quel che c'è da
## tagliare; la padella resta sul fuoco (acceso o spento, come l'ha lasciato).
func _kitchen_end(a: SimAction) -> void:
	var f := a.furniture
	if not is_instance_valid(f) or a.kind != "use":
		return
	var id: String = a.adef.get("id", "")
	if id == "taglia" and f.has_meta("tagliere") and a.state in ["do", "exit"]:
		var b: Dictionary = f.get_meta("tagliere")
		b.rem = maxf(0.0, float(b.rem) - a.elapsed) if a.state == "do" else 0.0
		b.t = Game.minutes
		f.set_meta("tagliere", b)
	elif f.has_meta("padella") and a.has_meta("pan_total"):
		var pd: Dictionary = f.get_meta("padella")
		pd.rem = maxf(1.0, float(a.get_meta("pan_total")) - a.elapsed)
		pd.t = Game.minutes
		var on := f.is_active()
		pd.on = on
		f.set_meta("padella", pd)
		f.set_active.call_deferred(on)


## Si china a raccogliere da terra (giornale, libro), poi continua.
func _pickup_then(a: SimAction, n: Node3D, prop: String, cont: Callable) -> void:
	if not visible or dead or n == null or not is_instance_valid(n):
		cont.call()
		return
	a.state = "enter"
	a.owner = self
	a.set_meta("abort_cell", cell)
	_seq = Sequenza.new(self, Transizioni.pickup(self, n, prop), func():
		_seq = null
		if current == a:
			cont.call())
	_seq.start()


## Mette il Sim al suo posto per l'azione e la comincia.
func _place_and_do(a: SimAction, seat: int) -> void:
	var f := a.furniture
	if not is_instance_valid(f):
		_end()
		return
	if a.adef.get("use", "near") == "on":
		a.on_object = true
		var up: Vector3 = a.adef.get("use_pos", Vector3.ZERO)
		if f.seat_count() > 0 and not a.adef.get("whole", false):
			up = f.seat_pos(seat)
		position = f.world_point(up)
		rotation.y = f.rotation.y + float(a.adef.get("use_yaw", 0.0))
		if f.def.has("seat_yaw") and seat >= 0:
			rotation.y = f.rotation.y + float(f.def.seat_yaw[seat])
		if a.has_meta("tv_yaw"):
			rotation.y = float(a.get_meta("tv_yaw"))      # girato sulla sedia verso la TV
		if a.adef.get("chess", false):
			# a scacchi: seduto se da quel lato c'è una sedia rivolta verso il tavolino,
			# altrimenti in piedi a bordo tavolo
			var side := 1.0 if up.z > 0.0 else -1.0
			var w := f.center() + f.rotate_local(Vector2(0, side))
			var ch: Furniture = lot.occupied.get(Vector2i(floori(w.x), floori(w.y)))
			var sitting := ch != null and ch.has_part("sedia") and Interazioni.facing(lot, ch) == f
			if sitting:
				position = ch.world_point(Vector3(0, 0, 0.05))
				a.pose = "sit"
			else:
				position = f.world_point(Vector3(0, 0, side * 0.62))
				a.pose = "stand"
				a.on_object = false
	elif f.is_wall_item():
		# davanti all'oggetto appeso, rivolto verso il muro
		position = f.world_point(Vector3(0, 0, 0.12))
		rotation.y = f.rotation.y + PI
	else:
		_face(Vector3(f.center().x, 0, f.center().y))
		var lean := float(a.adef.get("lean", 0.0))
		if lean > 0.0:
			# si avvicina al mobile (fornello, piano di lavoro): non lavora a un braccio di distanza
			position += Vector3(sin(rotation.y), 0, cos(rotation.y)) * lean
	_enter_do(a)


## Quanti secondi di scenetta per minuto di gioco: come le animazioni del corpo
## (a velocità alte le scenette non vanno oltre 2,5×).
static func scene_scale() -> float:
	var sp: float = Game.SPEEDS[Game.speed]
	return 1.0 if sp <= 0.0 else minf(1.0, 4.5 / sp)   # le scenette seguono la velocità del tempo, fino a un limite


func _enter_do(a: SimAction) -> void:
	_release_seat_hold()
	if a.kind == "use":
		body.lie_curl = a.pose == "lie" and bool(a.adef.get("curl", false))
		_kitchen_start(a)
	if a.kind == "use" and a.adef.get("book", false) and not a.has_meta("book_from"):
		# preso il libro dallo scaffale: ci si siede a leggerlo (se c'è dove)
		a.set_meta("book_from", a.furniture)
		if _read_seated(a):
			return
		a.pose = "read"
	# telefonate: prima bisogna che qualcuno risponda
	var sp: String = a.adef.get("special", "")
	var cost := int(a.adef.get("food_cost", 0))
	if cost > 0:
		if Cucina.fresh_units() < cost:
			_fail("Nel frigo non c'è più niente da mangiare." if not Cucina.has_spoiled() else "Nel frigo c'è solo roba andata a male.", a)
			return
		Cucina.take(cost)
	if sp == "call_friend" or sp == "invite_friend":
		if not _phone_call(a):
			_end()
			return
	a.owner = self
	a.state = "do"
	a.elapsed = 0.0
	if a.adef.has("work"):
		body.work = a.adef.work
		if is_instance_valid(a.furniture) and not a.has_meta("wc_lid"):
			_face(a.furniture.global_position)
	body.set_pose(a.pose, float(a.adef.get("seat", 0.45)), float(a.adef.get("lie_h", 0.0)))
	# se la scenetta ha già messo in mano qualcosa (pennello, martello...), resta
	if a.adef.has("prop") or not a.has_meta("scene_prop"):
		body.set_prop(str(a.adef.get("prop", "")))
	if a.adef.has("undress"):
		set_outfit(str(a.adef.undress))
	if a.adef.get("piano", false) and is_instance_valid(a.furniture):
		_piano = Pianista.new()
		a.furniture.add_child(_piano)
		_piano.position = Vector3(0, 0.9, 0)
		_piano.setup(self, str(a.adef.get("genre", "classica")))
	if a.adef.has("table_plate"):
		var reuse = a.get_meta("reuse_plate") if a.has_meta("reuse_plate") else null
		if reuse is Node3D and is_instance_valid(reuse):
			# il piatto lasciato a metà resta dov'è: torna "in uso"
			a.plate = reuse
			reuse.remove_meta("left")
			reuse.set_meta("eating", true)
			for c in reuse.get_children():
				if c is StaticBody3D:
					c.collision_layer = 0
		else:
			a.plate = lot.add_plate(a.adef.table_plate, true, str(a.adef.get("style", "piatto")))
		lot.set_plate_amount(a.plate, float(a.adef.get("amount", 1.0)))
	if a.adef.get("radio", false) and is_instance_valid(a.furniture):
		Audio.sfx_at(a.furniture, a.furniture.global_position + Vector3(0, 0.6, 0), "radio_fruscio", -6.0)
	if a.furniture and is_instance_valid(a.furniture):
		a.furniture.set_active(true)
		if a.pose == "lie" and a.furniture.has_blanket():
			a.furniture.set_covered(true, a.furniture.to_local(global_position).x)
	if a.extra and is_instance_valid(a.extra):
		a.extra.set_active(true)


## Su e giù per le scale: il Sim segue i gradini, poi cambia piano.
func _climb(a: SimAction, dm: float) -> void:
	var f: Furniture = a.furniture
	if not is_instance_valid(f):
		_end()
		return
	a.elapsed += dm
	var t := clampf(a.elapsed / a.dur, 0.0, 1.0)
	var bottom := f.world_point(Vector3(0, 0, 1.6))
	var top := f.world_point(Vector3(0, Lot.LEVEL_H, -1.6))
	var up := a.extra_cell.x > 0
	var from := bottom if up else top
	var to := top if up else bottom
	# lungo la rampa a velocità costante; l'altezza segue i gradini
	var lz := lerpf(1.6, -1.6, t) if up else lerpf(-1.6, 1.6, t)
	position = f.world_point(Vector3(0.0, SimPoses.stair_root_h(lz), lz))
	_face(Vector3(to.x, position.y, to.z) if Vector2(to.x - position.x, to.z - position.z).length() > 0.05 else position + (to - from))
	if t >= 1.0:
		body.stair = null
		if up:
			var upper: Lot = Game.piani.lot(Piani.lot_of(f).level + 1)
			change_lot(upper, Piani.stairs_top(f))
		else:
			teleport(Piani.stairs_bottom(f))
		_end()


## Il piano su cui sta l'obiettivo di un'azione (null = qui, o non importa).
func _target_lot(a: SimAction) -> Lot:
	match a.kind:
		"use":
			return Piani.lot_of(a.furniture) if is_instance_valid(a.furniture) else null
		"wash", "paper", "book":
			return Piani.lot_of(a.plate) if a.plate != null and is_instance_valid(a.plate) else null
		"social", "rescue", "banish", "let_in", "kill", "fight_thief":
			return a.target_sim.lot if is_instance_valid(a.target_sim) else null
		"goto", "stare":
			if a.dest_lot == null and Game.piani and lot.level != 0 and not lot.is_walkable(a.target_cell):
				return Game.piani.lot(0)   # porte, strada, giardino: sono tutti al piano terra
			return a.dest_lot
		"clean":
			return a.dest_lot
		"work", "shopping":
			return Game.piani.lot(0)
	return null


## Passa a un altro piano (dopo le scale, o al caricamento).
func change_lot(nl: Lot, c: Vector2i) -> void:
	if nl == null:
		return
	if nl != lot:
		lot = nl
		reparent(nl, false)
		_path.clear()
		Lot.set_pickable(self, Game.piani == null or nl == Game.piani.active_lot())
	teleport(c)
	if Game.piani and Game.selected_sim == self and Game.mode == "live" and Game.piani.view != nl.level:
		Game.piani.set_view(nl.level)   # la vista segue il Sim selezionato


## Prima di leggere (giornale, libro, diario) si cerca una seduta libera vicina:
## l'azione diventa "siediti e leggi" su quella seduta. false se non ce n'è.
func _read_seated(a: SimAction) -> bool:
	var seat := _free_seat()
	if seat == null:
		return false
	var sit := _sit_def(seat)
	var ad: Dictionary = a.adef.duplicate()
	for k in ["use", "seat", "use_pos", "use_yaw"]:
		if sit.has(k):
			ad[k] = sit[k]
	ad.erase("book")
	ad.erase("whole")
	ad.label = a.label
	ad.dur = a.dur
	ad.fx = a.fx
	ad.pose = "sit_read"
	ad.carry = str(a.adef.get("prop", "giornale" if a.kind == "paper" else "libro"))
	ad.prop = ad.carry
	var r := SimAction.use(seat, ad, a.autonomous)
	var shelf = a.get_meta("book_from") if a.has_meta("book_from") else (a.furniture if a.adef.get("book", false) else null)
	if shelf != null:
		r.set_meta("book_from", shelf)
	queue.push_front(r)
	a.set_meta("handoff", true)
	_end()
	body.set_prop(str(ad.prop))
	return true


## Nessuna seduta: si legge in piedi lì dove si è, col libro in mano.
func _read_standing(a: SimAction) -> void:
	var shelf = a.get_meta("book_from") if a.has_meta("book_from") else a.furniture
	var ad: Dictionary = a.adef.duplicate()
	ad.erase("book")
	ad.use = "near"
	var r := SimAction.new()
	r.kind = "eat_here"
	r.label = a.label
	r.adef = ad
	r.dur = a.dur
	r.fx = a.fx
	r.pose = "read"
	r.autonomous = a.autonomous
	if shelf != null:
		r.set_meta("book_from", shelf)
	queue.push_front(r)
	a.set_meta("handoff", true)
	_end()


func _free_seat(max_d: float = 9.0) -> Furniture:
	var best: Furniture = null
	var bd := max_d
	var inside := lot.is_indoor(cell)
	for f in lot.furniture:
		if _sit_def(f).is_empty() or not f.is_free_for(self, false):
			continue
		if lot.is_indoor(f.anchor) != inside:
			continue
		var d := position.distance_to(f.global_position)
		if d < bd and not lot.access_cells_for(f).is_empty():
			bd = d
			best = f
	return best


static func _sit_def(f: Furniture) -> Dictionary:
	for ad in f.def.actions:
		if ad.get("id", "") == "siedi":
			return ad
	return {}


## Rimettere il libro nella libreria (azione breve, col libro in mano mentre si cammina).
func _push_book_return(shelf: Furniture, auto: bool) -> void:
	var ad := {"id": "rimetti_libro", "label": "Rimetti a posto il libro", "dur": 2.0, "fx": {}, "use": "near", "pose": "use", "carry": "libro", "prop": ""}
	var r := SimAction.use(shelf, ad, auto)
	r.set_meta("book_from", shelf)
	queue.push_front(r)
	body.set_prop("libro")
	queue_changed.emit()


## Lavare un piatto: prima lo si raccoglie, poi lo si porta al lavandino.
func _wash_step(a: SimAction) -> void:
	if a.stage == 0 and not a.has_meta("picked") and is_instance_valid(a.plate):
		# prima lo raggiunge davvero (anche di sbieco o scostando la sedia)
		a.set_meta("picked", true)
		var carry := int(a.get_meta("carry", 0))
		var prop := "piatto" if a.adef.get("resume_eat", false) else "piatto_sporco"
		if carry > 0:
			body.plate_count = carry + maxi(1, lot.plate_stack(a.plate).size())
			body.prop_name = ""
			prop = "pila_piatti"
		_pickup_then(a, a.plate, prop, func(): _wash_step(a))
		return
	if a.stage == 0 and a.adef.get("resume_eat", false):
		# il piatto lasciato a metà: lo si finisce (seduti, se c'è posto)
		var left := 0.5
		var rate := 1.5
		var style := "piatto"
		if is_instance_valid(a.plate):
			left = float(a.plate.get_meta("left", 0.5))
			rate = float(a.plate.get_meta("meal", 1.5))
			style = str(a.plate.get_meta("style", "piatto"))
			if bool(a.plate.get_meta("rot", false)) and randf() < 0.65:
				Servizi.make_ill(self, "un'intossicazione da cibo andato a male")
			a.plate.remove_meta("left")
			lot.remove_plate(a.plate)
		_end()
		var e := Interazioni.eat_action(lot, self, rate, style, left)
		e.label = "Finisce di mangiare"
		queue.push_front(e)
		queue_changed.emit()
		return
	if a.stage == 0:
		var count := 1
		if is_instance_valid(a.plate):
			_face(a.plate.position)
			var stack := lot.plate_stack(a.plate)
			count = maxi(1, stack.size())
			for p in stack:
				lot.remove_plate(p)
			if lot.plates.has(a.plate):
				lot.remove_plate(a.plate)
		a.plate = null
		count += int(a.get_meta("carry", 0))
		a.set_meta("carry", count)
		# già che ci siamo: raccoglie anche gli altri piatti sporchi in giro per casa
		var next: Node3D = null
		var nd := INF
		if count < 12:
			for p in lot.plates:
				if not is_instance_valid(p):
					continue
				var goals_p := lot.plate_goals(p)
				if goals_p.is_empty():
					continue
				var d := position.distance_to(p.position)
				if d < nd:
					nd = d
					next = p
		if next:
			a.plate = next
			a.remove_meta("picked")
			body.plate_count = count
			body.prop_name = ""
			body.set_prop("pila_piatti")
			if not _plan(lot.plate_goals(next)):
				a.plate = null
			else:
				a.state = "walk"
				body.set_pose("walk")
				return
		a.extra_cell = Vector2i(count, 0)
		body.plate_count = count
		body.prop_name = ""
		body.set_prop("pila_piatti" if count > 1 else "piatto_sporco")
		var sinks := lot.furniture.filter(func(f): return f.kind() == "lavandino" and f.is_free_for(self))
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
	a.dur = 8.0 + 5.0 * maxi(0, a.extra_cell.x - 1)     # una pila richiede più tempo
	a.pose = "wash"
	# si accosta al lavandino col piatto in mano, poi apre l'acqua
	if visible and not dead:
		var spot := f.world_point(Vector3(0.0, 0.0, Transizioni.SINK_D))
		a.state = "enter"
		a.owner = self
		_seq = Sequenza.new(self, [Transizioni.walk_step(position, spot, Transizioni.yaw_of(f, PI)), {"pose": "stand", "dur": 0.2}], func():
			_seq = null
			if current == a:
				_enter_do(a))
		_seq.start()
		return
	_enter_do(a)


## Lato passivo di un'interazione: interrompe ciò che sta facendo e partecipa.
func receive_social(from: Sim, a: SimAction) -> void:
	var t := SimAction.new()
	t.kind = "talk"
	t.label = "%s con %s" % [a.adef.label, from.sim_name]
	t.adef = a.adef
	t.dur = a.dur
	t.fx = a.fx
	var anims: Array = a.adef.get("anim", [])
	t.pose = anims[1] if anims.size() > 1 else "talk"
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
	if a.kind == "stairs":
		_climb(a, dm)
		return
	if a.kind == "await_talk":
		var f: Sim = a.target_sim
		a.elapsed += dm
		var coming: bool = is_instance_valid(f) and not f.dead and f.current != null and f.current.kind == "social" and f.current.target_sim == self
		if not coming or a.elapsed >= a.dur or not queue.is_empty():
			_end()
			return
		_face(f.position)
		return
	if sick:
		dm *= 0.65     # malato: ogni azione dura di più
	var pcf := Servizi.pc_factor(a)     # computer coi virus: lento e diverte meno
	dm *= pcf.x
	if a.adef.get("hook", false) and Game.director:
		Game.director.on_action_tick(self, a, dm)
	a.elapsed += dm
	if a.adef.has("table_plate") and is_instance_valid(a.plate) and a.adef.get("id", "") == "mangia":
		lot.set_plate_amount(a.plate, float(a.adef.get("amount", 1.0)) * (1.0 - a.elapsed / maxf(1.0, a.dur)))
	for k in a.fx:
		needs[k] = clampf(needs[k] + float(a.fx[k]) * dm * (pcf.y if k == "divertimento" else 1.0), 0.0, 100.0)
	if a.adef.get("paint", false) and is_instance_valid(a.furniture):
		# il quadro avanza a ogni sessione; più creatività = più veloce
		var f: Furniture = a.furniture
		var step: float = dm / PAINT_TIME * (1.0 + float(skills.get("creativita", 0.0)) * 0.1)
		var qm = Game.director.module("quadro") if Game.director else null
		if a.adef.get("nameless", false) and qm:
			qm.paint_step(f, step)       # il quadro senza nome (0.9.5)
		else:
			f.add_painting_progress(step)
		if f.painting_done():
			if f.painting.get("nameless", false) and qm:
				qm.on_finished(self, f)
			else:
				_painting_finished(f)
			_finish()
			return
	if a.adef.get("deepweb", false):
		_deepweb_tick(a, dm)
		if current != a:
			return
	if a.adef.get("radio", false) and a.elapsed >= float(a.stage) * 15.0:
		a.stage += 1
		var line: String = Inquietudini.radio_line()
		if line == "":
			Game.notify("Radio: solo fruscio, e sotto il fruscio qualcuno che respira.")
		else:
			Game.notify("Radio: «%s»" % Lang.t(line))
	if a.adef.get("mirror_talk", false):
		mirror_talk += dm
		lose_sanity(0.06 * dm, "è impazzito parlando per ore con il proprio riflesso.")
		if dead:
			return
		if Game.director:
			Game.director.provoke_quiet("doppelganger", 5.0 / 60.0 * dm)   # il riflesso impara la voce
		if mirror_talk >= 40.0 and Game.director and Game.director.active == null and Game.director.phase("doppelganger") >= 3 \
				and Game.director.episode_ready("doppelganger"):
			mirror_talk = 0.0
			Game.director.skinwalker_from_mirror(self, a.furniture)
			_end()
			return
	var sk: String = a.adef.get("skill", "")
	if sk != "":
		SimLife.train(self, sk, float(a.adef.get("skill_rate", 0.01)) * dm)
	elif a.kind in ["social", "talk"]:
		SimLife.train(self, "carisma", 0.003 * dm)
	elif a.kind in ["wash", "clean"] or a.adef.get("id", "") == "lava":
		SimLife.train(self, "pulizia", 0.012 * dm)
	var full := false
	var stop_need: String = a.adef.get("stop_when", "")
	if stop_need != "":
		full = needs[stop_need] >= 99.5
	elif not a.fx.is_empty():
		full = true
		for k in a.fx:
			if a.fx[k] > 0 and needs[k] < 99.5:
				full = false
	if (a.elapsed >= a.dur or full) and _keep_going(a):
		if a.elapsed >= a.dur:
			a.elapsed = 0.0   # ricomincia: va avanti finché non arriva un altro ordine
		return
	if a.elapsed >= a.dur or full:
		_finish()


const DEEP_FINDS := [
	"Una diretta da una cantina. Nessuno parla. Una lampadina oscilla. Il contatore dice 1 spettatore.",
	"Un forum dove tutti scrivono il tuo indirizzo, ma con la grafia sbagliata.",
	"Una mappa del quartiere con delle croci rosse sopra alcune case. Una è la tua.",
	"Un video di qualcuno che dorme. La stanza somiglia molto alla tua.",
	"Un annuncio: «Compro facce. Pago bene.»",
	"Una chat in cui qualcuno scrive solo il nome di un vicino, all'infinito.",
]


## Deep web: ogni mezz'ora collegati qualcuno, dall'altra parte, si accorge di te
## (la maledizione dell'hacker sale; i furti li fa lui, vedi Hacker).
func _deepweb_tick(a: SimAction, dm: float) -> void:
	a.dur = maxf(a.dur, a.elapsed + 30.0)
	var before := int((a.elapsed - dm) / 30.0)
	var now := int(a.elapsed / 30.0)
	if now == before:
		return
	if Game.director:
		Game.director.on_special(self, str(a.adef.get("special", "")))   # restare collegati attira cose
	Servizi.deepweb_tick(self)
	if randf() < 0.3:
		Game.notify("%s, nel deep web: %s" % [sim_name, Lang.t(DEEP_FINDS.pick_random())])
		lose_sanity(1.5, "")


## Attività "continue" (TV, computer, libri, radio, pianoforte, scacchi, acquario, sonno):
## arrivate al massimo vanno avanti se non c'è altro in coda e nessun bisogno è urgente.
func _keep_going(a: SimAction) -> bool:
	if not a.adef.get("continuous", false) or not queue.is_empty() or npc or at_work:
		return false
	if a.adef.get("paint", false) and is_instance_valid(a.furniture) and a.furniture.painting.is_empty():
		return false
	for k in needs:
		if k != "ambiente" and not a.fx.has(k) and float(needs[k]) < 25.0:
			return false
	if a.pose == "lie" and Game.hour_f() >= 6.5 and Game.hour_f() < 9.0 and job.size() > 0 and Game.is_weekday():
		return false   # giorno di lavoro: ci si sveglia
	return true


func _finish() -> void:
	var a := current
	if a.has_meta("book_from"):
		a.set_meta("book_done", true)
		var shelf = a.get_meta("book_from")
		if shelf is Furniture and is_instance_valid(shelf) and shelf != a.furniture and lot.furniture.has(shelf):
			a.set_meta("book_return", shelf)
	if a.kind == "social" and is_instance_valid(a.target_sim) and a.adef.has("cat"):
		Socialita.resolve(self, a.target_sim, a.adef, a.extra_cell.x == 1)
	if a.adef.has("trash_after") and not dead:
		# il sacchetto vuoto dello spuntino: si butta nel cestino (o nel cassonetto)
		var tr := Cucina.paper_trash_action(self, "Butta il sacchetto vuoto", str(a.adef.trash_after))
		if tr:
			tr.autonomous = a.autonomous
			queue.push_front(tr)
			queue_changed.emit()
	var special: String = a.adef.get("special", "")
	if special == "job":
		offer_job()
	elif special == "meal":
		if is_instance_valid(a.furniture):
			if a.furniture.def_id == "fornello" or a.furniture.def_id == "barbecue":
				CucinaStato.take_pan(a.furniture)
			elif a.furniture.has_meta("tagliere"):
				CucinaStato.take_board(a.furniture)
		if a.adef.get("no_counter", false):
			Game.notify("Senza un piano di lavoro %s ha cucinato alla meglio: il pasto sazia meno." % sim_name)
		Cucina.bin_add(lot, self, 1)
		_end()
		queue.push_front(Interazioni.eat_action(lot, self, float(a.adef.get("meal", 1.5))))
		queue_changed.emit()
		return
	elif special == "breakfast":
		# una ciotola di cereali col latte, presa dal frigo e mangiata a tavola
		_end()
		queue.push_front(Interazioni.eat_action(lot, self, 1.3, "ciotola"))
		queue_changed.emit()
		return
	elif special == "mail":
		Interazioni.check_mail(self)
	elif special == "sell_painting" and is_instance_valid(a.furniture) and a.furniture.painting_done():
		var gain := int(a.furniture.painting.get("value", 50))
		var t: String = a.furniture.painting_title()
		Game.earn(gain)
		a.furniture.clear_painting()
		Game.notify("%s ha venduto «%s» per %s. Il compratore non ha voluto guardarlo." % [sim_name, t, Game.format_money(gain)])
	elif special == "repair":
		var gain := 10 + int(skills.get("manualita", 0.0) * 20.0)
		Game.earn(gain)
		Game.notify("%s ha aggiustato una vecchia radio e l'ha rivenduta: %s." % [sim_name, Game.format_money(gain)])
	elif special == "stop_clock":
		if Game.director and Game.director.active is EventMezzanotte:
			Game.director.active.stop_clock(self)
	elif special == "medicine":
		_take_medicine()
	elif special in ["water", "replant", "harvest", "harvest_sell"] and is_instance_valid(a.furniture):
		var n := Giardino.on_special(self, a.furniture, special)
		if n > 0:
			var kind: String = Giardino.info(a.furniture).produce
			var fridge: Furniture = null
			for f in lot.furniture:
				if f.def_id == "frigorifero" and not lot.access_cells_for(f).is_empty():
					fridge = f
			if fridge == null:
				Cucina.add(kind, n)
				Game.notify("%s ha raccolto %d porzioni (senza frigo, le tiene in dispensa)." % [sim_name, n])
			else:
				var store := {"id": "riponi", "label": "Metti il raccolto in frigo", "dur": 4.0, "fx": {}, "use": "near", "pose": "use",
					"prop": "cesto", "carry": "cesto", "special": "store_harvest", "units": n, "produce": kind}
				_end()
				queue.push_front(SimAction.use(fridge, store, a.autonomous))
				queue_changed.emit()
				return
	elif special == "store_harvest":
		a.set_meta("stored", true)
		Cucina.add(str(a.adef.produce), int(a.adef.units))
		if str(a.adef.produce) == "spesa":
			Game.notify("%s ha messo la spesa in frigo (%d porzioni)." % [sim_name, int(a.adef.units)])
		else:
			Game.notify("%s ha messo in frigo %d porzioni dell'orto." % [sim_name, int(a.adef.units)])
	elif special == "carry_groceries" and is_instance_valid(a.furniture):
		var units := int(a.furniture.get_meta("units", 0))
		var kind := str(a.furniture.get_meta("kind", "spesa"))
		lot.remove_furniture(a.furniture)
		_end()
		queue.push_front(Cucina.store_action(self, units, kind))
		queue_changed.emit()
		return
	elif special == "family_photo":
		var gone := Game.family.filter(func(m): return Game.departed.has(m.name))
		if gone.is_empty():
			add_mood(6.0, 240.0)
		else:
			var m: Dictionary = gone.pick_random()
			Game.notify("Nella foto, la faccia di %s è graffiata via. Nessuno in casa ricorda di averlo fatto." % m.name)
			lose_sanity(3.0, "")
	elif special == "answer_debt":
		if Game.quartiere:
			Game.quartiere.answer_debt(self)
	elif special == "phone_chat":
		var who := str(a.adef.get("caller", ""))
		for e in Game.neighbors:
			if e.name == who:
				e.friend = minf(100.0, float(e.friend) + 6.0)
		SimLife.remember(self, "Una lunga telefonata con %s." % who, true)
	elif special == "answer_ghost":
		if Game.inquietudini:
			Game.inquietudini.answer(self)
	elif special == "pantry":
		Game.pantry_requested.emit()
	elif special == "take_rotten":
		var n := Cucina.throw_spoiled()
		if n > 0:
			SimLife.deed(self, "use", "spazzatura")
		Cucina.refresh_stink(lot)
		_end()
		if not queue.is_empty() and queue[0].chain_id == a.chain_id and a.chain_id != 0:
			body.set_prop("sacchetto")
		return
	elif special == "bin_out":
		if is_instance_valid(a.furniture):
			a.furniture.set_meta("fill", 0)
		Cucina.refresh_stink(lot)
	elif special == "drop_trash":
		if is_instance_valid(a.furniture) and a.furniture.def_id == "cestino":
			Cucina.bin_add(lot, self, 1, a.furniture)
	elif special == "order_food":
		Cucina.order(self)
	elif special == "toss_board" and is_instance_valid(a.furniture):
		CucinaStato.take_board(a.furniture)
		Cucina.bin_add(lot, self, 1)
		Game.notify("%s butta gli ingredienti andati a male." % sim_name)
	elif special == "toss_pan" and is_instance_valid(a.furniture):
		CucinaStato.take_pan(a.furniture)
		a.furniture.set_active(false)
		Cucina.bin_add(lot, self, 1)
	elif special == "pan_off" and is_instance_valid(a.furniture) and a.furniture.has_meta("padella"):
		var pd: Dictionary = a.furniture.get_meta("padella")
		pd.on = false
		pd.t = Game.minutes
		a.furniture.set_meta("padella", pd)
		a.furniture.set_active(false)
	elif special == "make_bed" and is_instance_valid(a.furniture):
		a.furniture.set_blanket_fold(0.0)
	elif special == "tinker_stove" and is_instance_valid(a.furniture):
		CucinaStato.tinker(self, a.furniture)
	elif special == "pay_bills":
		Interazioni.pay_bills(self)
	elif special == "newspaper":
		SimLife.bump(self, "giornali")
		SimLife.deed(self, "use", "giornale")
		speak("news", 5.0)
		if not a.autonomous:
			Game.newspaper_read.emit(self)
	elif Servizi.handle(self, special):
		pass
	elif special != "" and Game.director:
		Game.director.on_special(self, special)
	if a.kind == "use" and Game.director and is_instance_valid(a.furniture):
		Game.director.on_used(self, a.furniture, a.adef)
	if a.kind == "clean":
		lot.remove_puddle(a.target_cell)
	if a.kind == "use" and not (a.adef.get("paint", false) and is_instance_valid(a.furniture) and not a.furniture.painting_done()):
		SimLife.deed(self, "use", a.adef.get("id", ""))
		if a.adef.get("id", "") == "cucina":
			SimLife.bump(self, "pasti")
	elif a.kind == "social" and is_instance_valid(a.target_sim):
		SimLife.deed(self, "social", "vicino" if a.target_sim.npc else a.target_sim.sim_name)
	_end()


## Fine di un'azione. Se ha una scenetta d'uscita (aprire la porta della
## doccia, scostare la coperta, spegnere la TV) la recita prima; nelle
## emergenze (interrupt) no.
func _end() -> void:
	var a := current
	if a == null:
		return
	if _seq != null:
		# scena in corso interrotta: porte chiuse, e se stava entrando torna dov'era
		_seq.abort()
		_seq = null
		if a.state == "enter" and a.kind == "use":
			teleport(_stand_cell)
		elif a.has_meta("abort_cell"):
			teleport(a.get_meta("abort_cell"))   # pulmino, marciapiede: mai lasciarlo a mezz'aria
		_end_now()
		return
	if a.state == "do" and not _quick_end and visible and not dead:
		var steps: Array = Transizioni.exit(self, a)
		if not steps.is_empty():
			a.state = "exit"
			_seq = Sequenza.new(self, steps, func():
				_seq = null
				if current == a:
					_end_now())
			_seq.start()
			return
	_end_now()


func _end_now() -> void:
	var a := current
	if a == null:
		return
	current = null
	body.look_point = null
	body.partner = null
	body.lie_curl = false
	body.stair = null
	_drop_groceries(a)
	if a.has_meta("book_from") and not a.has_meta("handoff"):
		if not a.has_meta("book_done"):
			# lettura interrotta: il libro resta per terra, lì dove si era
			var bp := Lot.cell_center(_stand_cell) if a.on_object else global_position + Vector3(sin(rotation.y), 0, cos(rotation.y)) * 0.35
			lot.add_book(bp, sim_name, Color("#3a2e22") if a.adef.get("prop", "") == "diario" else Color("#7a2a2a"))
		elif a.has_meta("book_return"):
			var shelf: Furniture = a.get_meta("book_return")
			if is_instance_valid(shelf):
				_push_book_return(shelf, a.autonomous)
	var half: bool = a.adef.get("leave_plate", false) and a.state in ["do", "exit"] and a.elapsed > 2.0 \
		and a.elapsed < a.dur * 0.8 and float(needs.get("fame", 100.0)) < 90.0 and not dead
	var meal_left := float(a.adef.get("amount", 1.0)) * (1.0 - a.elapsed / maxf(1.0, a.dur))
	var meal_rate := float(a.fx.get("fame", 1.5)) * Interazioni.EAT_TIME / 30.0 / (1.0 + float(skills.get("cucina", 0.0)) * 0.08)
	if a.adef.has("table_plate") and is_instance_valid(a.plate):
		if half:
			CucinaStato.leave_half(lot, a.plate, meal_rate, meal_left)   # piatto a metà: si potrà finire
		elif a.elapsed > 2.0:
			lot.set_plate_food(a.plate, false)   # resta il piatto sporco sul tavolo
		elif a.has_meta("reuse_plate"):
			CucinaStato.leave_half(lot, a.plate, meal_rate, float(a.adef.get("amount", 0.5)))
		else:
			lot.remove_plate(a.plate)
	elif a.adef.get("leave_plate", false) and a.state in ["do", "exit"] and a.elapsed > 2.0:
		var pn := lot.add_plate(lot.plate_spot(global_position + Vector3(sin(rotation.y), 0, cos(rotation.y)) * 0.5), half, str(a.adef.get("style", "piatto")))
		if half:
			CucinaStato.leave_half(lot, pn, meal_rate, meal_left)
	_kitchen_end(a)
	if a.has_meta("chair"):
		var ch: Furniture = a.get_meta("chair")
		if is_instance_valid(ch) and ch.occupants().has(self):
			ch.release(self)
			if ch.occupants().is_empty():
				ch.close_parts()
	if a.furniture and is_instance_valid(a.furniture) and a.furniture.occupants().has(self):
		a.furniture.release(self)
		if a.pose == "lie" and not a.has_meta("uncovered"):
			a.furniture.set_covered(false, a.furniture.to_local(global_position).x)
		if a.furniture.occupants().is_empty():
			a.furniture.set_active(false)
			a.furniture.close_parts()
	if a.extra and is_instance_valid(a.extra):
		var others := Game.sims.filter(func(s): return s != self and s.current and s.current.extra == a.extra)
		if others.is_empty() and a.extra.user == null:
			a.extra.set_active(false)
	body.set_prop("")
	if a.adef.has("undress"):
		set_outfit(base_outfit)
	if _piano and is_instance_valid(_piano):
		_piano.queue_free()
	_piano = null
	if a.adef.get("mirror_talk", false):
		mirror_talk = 0.0
	if a.adef.has("voice") or a.kind in ["social", "talk"]:
		# chiamata o chiacchierata interrotta: smette subito di parlare
		if _voice:
			_voice.stop()
		_shout_until = 0.0
	var hold := a.on_object and a.pose in ["sit", "sit_tv", "sit_eat", "doze", "sit_read"] and is_instance_valid(a.furniture) and not dead and not a.has_meta("exited")
	if a.on_object and not hold:
		teleport(_stand_cell)
	elif hold:
		_seat_hold = {"f": a.furniture, "cell": _stand_cell}
	if a.partner:
		var p := a.partner
		a.partner = null
		p.partner = null
		var other = p.owner
		if other and is_instance_valid(other) and other.current == p:
			other._end()
	_path.clear()
	if not hold:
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

## Come sul giornale del primo The Sims: un annuncio alla volta, da accettare o no.
func offer_job() -> void:
	var c := randi() % Catalog.JOBS.size()
	if not job.is_empty() and Catalog.JOBS.size() > 1:
		while c == int(job.career):
			c = randi() % Catalog.JOBS.size()
	var jd: Dictionary = Catalog.JOBS[c]
	var txt := "Cercasi %s (%s). Paga: %s al giorno, dal lunedì al venerdì, dalle 9 alle 17. Si fa carriera con l'abilità %s." % [str(jd.levels[0]).to_lower(), jd.career, Game.format_money(int(jd.pay[0])), SimLife.skill_label(str(jd.skill))]
	if not job.is_empty():
		txt += "\n\nAccettando, %s lascia il lavoro di %s." % [sim_name, job_title()]
	ChoiceUi.ask("Offerte di lavoro", txt, [
		{"label": "Accetta", "fn": func(): find_job(c)},
		{"label": "Rifiuta", "fn": func(): Game.notify("%s mette via l'annuncio. Domani ce ne sarà un altro." % sim_name)}], 0)


func find_job(career: int = -1) -> void:
	var c := career if career >= 0 else randi() % Catalog.JOBS.size()
	job = {"career": c, "level": 0, "good": 0, "bad": 0}
	Game.notify("%s è stato assunto come %s: %s al giorno. Il pulmino passa alle 8:00, dal lunedì al venerdì." % [sim_name, job_title(), Game.format_money(job_pay())])
	SimLife.remember(self, "Assunto come %s." % job_title(), true)
	SimLife.deed(self, "job")
	if not npc:
		Consigli.show("lavoro")


func go_to_work() -> void:
	if job.is_empty() or at_work:
		return
	interrupt()
	speak("work_leave", 10.0)
	queue.append(SimAction.work())
	queue_changed.emit()


func is_waiting_for_car() -> bool:
	return current != null and current.kind == "work" and current.state == "wait"


## Sale sul pulmino: va al portellone, sale il gradino ed entra.
func board_car_scene(car: CarPool, idx: int) -> void:
	var a := current
	if not visible or dead or a == null:
		board_car()
		return
	car.boarding(self, true)
	a.set_meta("abort_cell", Lot.STOP_CELL)
	a.state = "enter"
	a.owner = self
	var out := car.door_out() + Vector3(float(idx) * 0.45, 0, 0)
	out.y = position.y
	var sill := car.door_sill()
	var inside := car.door_in()
	var yaw_car := atan2(inside.x - out.x, inside.z - out.z)
	var steps: Array = []
	if idx > 0:
		steps.append({"pose": "stand", "dur": 0.9 * idx})
	steps.append({"pose": "walk", "pos": out, "yaw": atan2(out.x - position.x, out.z - position.z) if out.distance_to(position) > 0.1 else yaw_car,
		"dur": clampf(out.distance_to(position) / 1.2, 0.2, 3.0)})
	if idx > 0:
		var out0 := car.door_out()
		out0.y = position.y
		steps.append({"pose": "walk", "pos": out0, "dur": 0.4})
	steps.append({"pose": "stand", "yaw": yaw_car, "dur": 0.3})
	steps.append({"foot": {"side": 1, "from": car.door_out() + Vector3(0, position.y, 0), "to": sill, "lift": 0.1}, "dur": 0.45})
	steps.append({"pose": "walk", "pos": inside, "dur": 0.55, "blend": 0.3})
	_seq = Sequenza.new(self, steps, func():
		_seq = null
		car.boarding(self, false)
		if current == a:
			board_car())
	_seq.start()


func board_car() -> void:
	_seq = null
	leave_mood = mood()
	current = null
	queue.clear()
	at_work = true
	visible = false
	queue_changed.emit()


## Esce per un po' (guardia medica): sparisce e torna alla fermata.
func leave_for(mins: float) -> void:
	interrupt()
	queue.clear()
	set_meta("away_doc", true)
	at_work = true
	visible = false
	away_until = Game.minutes + mins
	queue_changed.emit()


## Esce a piedi a fare la spesa: sparisce per circa un'ora.
func leave_for_shopping() -> void:
	if Game.society() >= 0.5 and not Game.spend(Cucina.SHOP_PRICE):
		return
	speak("shop", 6.0)
	queue.clear()
	at_work = true
	visible = false
	away_until = Game.minutes + Cucina.SHOP_TIME * randf_range(0.85, 1.3)
	queue_changed.emit()


func come_home(car: CarPool = null, idx: int = 0) -> void:
	at_work = false
	visible = true
	teleport(Lot.STOP_CELL)
	if car != null and not dead:
		# scende dal pulmino: esce dal portellone, il gradino, poi alla fermata
		var stop := position
		var inside := car.door_in()
		var out := car.door_out()
		out.y = stop.y
		position = inside
		rotation.y = atan2(out.x - inside.x, out.z - inside.z)
		body.set_pose("stand", 0.45, 0.0, true)
		var a := SimAction.goto(Lot.STOP_CELL)
		a.label = "Torna dal lavoro"
		a.set_meta("abort_cell", Lot.STOP_CELL)
		a.state = "enter"
		a.owner = self
		current = a
		var steps: Array = []
		if idx > 0:
			steps.append({"pose": "stand", "dur": 1.1 * idx})
		steps.append({"pose": "walk", "pos": car.door_sill(), "dur": 0.45})
		steps.append({"foot": {"side": 0, "from": car.door_sill(), "to": out, "lift": 0.06}, "pos": out, "dur": 0.5})
		steps.append({"pose": "walk", "pos": stop, "yaw": atan2(stop.x - out.x, stop.z - out.z), "dur": clampf(out.distance_to(stop) / 1.2, 0.3, 3.0)})
		steps.append({"pose": "stand", "dur": 0.2})
		_seq = Sequenza.new(self, steps, func():
			_seq = null
			if current == a:
				_end_now())
		_seq.start()
		queue_changed.emit()
	speak("home", 8.0)
	if job.is_empty():
		return    # tornato senza un lavoro (licenziato nel frattempo): niente stipendio
	var pay := job_pay()
	var title := job_title()
	SimLife.bump(self, "lavoro")
	if leave_mood >= -20.0:
		Game.earn(pay)
		job.good += 1
		Game.notify("%s è tornato dal lavoro: %s guadagnati." % [sim_name, Game.format_money(pay)])
		if job.good >= 4 and job.level < Catalog.JOBS[job.career].levels.size() - 1:
			var need := promotion_skill_needed()
			var sk: String = Catalog.JOBS[job.career].skill
			if skills.get(sk, 0.0) < need:
				if job.good == 4:
					Game.notify("%s merita una promozione, ma prima deve arrivare al livello %d di %s." % [sim_name, need, SimLife.skill_label(sk)])
			else:
				job.level += 1
				job.good = 0
				Game.notify("Promozione! %s ora è %s (%s al giorno)." % [sim_name, job_title(), Game.format_money(job_pay())])
				SimLife.remember(self, "Promosso a %s." % job_title(), true)
				Servizi.letter("Lettera dalla direzione", "«Caro %s, la sua promozione a %s è meritatissima. In allegato un piccolo premio.»" % [sim_name, job_title()], job_pay())
				SimLife.deed(self, "promotion")
	else:
		@warning_ignore("integer_division")
		var half := pay / 2
		Game.earn(half)
		job.bad += 1
		Game.notify("%s è andato al lavoro di cattivo umore come %s: solo %s." % [sim_name, title, Game.format_money(half)])
		_check_fired()
	queue_changed.emit()
	# imprevisti e quiz del lavoro (al massimo uno al giorno per famiglia)
	if not npc and not is_fake and not job.is_empty() and Game.mode == "live" and not Game.game_over \
			and int(Game.get_meta("job_event_day", -1)) != Game.day() and not Game.has_meta("no_popups"):
		var ev := LavoroEventi.roll(self)
		if not ev.is_empty():
			Game.set_meta("job_event_day", Game.day())
			JobEventUi.show_for(self, ev)


## Livello di abilità necessario per la prossima promozione (come in The Sims).
const PAINT_TIME := 600.0     # minuti di pittura per un quadro (a creatività 0)


func _painting_finished(f: Furniture) -> void:
	var v: float = 50.0 + skills.get("creativita", 0.0) * 60.0 + skills.get("manualita", 0.0) * 30.0
	f.painting.value = int(v * randf_range(0.9, 1.1))
	SimLife.remember(self, "Ha finito il quadro «%s»." % f.painting_title(), true)
	Game.notify("%s ha finito il quadro «%s». Vale %s: puoi venderlo dal cavalletto." % [sim_name, f.painting_title(), Game.format_money(f.painting.value)])


## Chiama un vicino (a.adef.friend). Restituisce false se la telefonata non parte.
func _phone_call(a: SimAction) -> bool:
	var n: String = a.adef.get("friend", "")
	var e := Game.neighbor(n)
	if e.is_empty():
		var friends := Game.neighbors.filter(func(x): return x.get("phone", false))
		if friends.is_empty():
			Game.notify("%s non ha nessun numero in rubrica. Basta parlare una volta con un vicino per averlo." % sim_name)
			return false
		e = friends.pick_random()
		n = e.name
	var invite: bool = a.adef.get("special", "") == "invite_friend"
	if float(e.friend) < 0.0:
		Game.notify("%s riconosce la voce di %s e riattacca senza dire niente." % [n, sim_name])
		needs.sociale = maxf(0.0, needs.sociale - 2.0)
		return false
	if invite:
		var why := Quartiere.invite_block(e)
		if why != "":
			Game.notify(why)
			return false
	match Quartiere.phone_answer(e, invite):
		"squilla":
			needs.sociale = maxf(0.0, needs.sociale - 3.0)
			Game.notify("Il telefono di %s squilla a vuoto." % n if Game.society() > 0.3 else "Il telefono di %s squilla a vuoto. Poi cade la linea." % n)
			return false
		"rifiuta":
			Game.notify("%s risponde, ma dice che non se la sente di uscire di casa. «Non di questi tempi», dice." % n)
			Game.add_friendship(n, 1.0)
			a.dur = 8.0
			return true
	Game.add_friendship(n, 5.0)
	if invite:
		Game.notify("%s arriva tra poco!" % n)
		a.dur = 6.0
		if Game.quartiere:
			Game.quartiere.invite(e)
	SimLife.deed(self, "social", "vicino")
	return true


## Un po' di medicine: la mente si calma, il corpo paga. Troppe, troppo vicine, uccidono.
var med_log: Array = []


func _take_medicine() -> void:
	med_log = med_log.filter(func(t): return Game.minutes - float(t) < 12.0 * 60.0)
	med_log.append(Game.minutes)
	sanity = minf(100.0, sanity + 25.0)
	needs.fame = maxf(0.0, needs.fame - 15.0)
	needs.energia = maxf(0.0, needs.energia - 20.0)
	needs.sociale = maxf(0.0, needs.sociale - 15.0)
	var n := med_log.size()
	if n == 2:
		Game.notify("%s ha già preso i medicinali poco fa. Meglio non esagerare." % sim_name)
	elif n >= 3:
		if randf() < 0.35 + (n - 3) * 0.25:
			die("ha preso troppi medicinali tutti insieme. Il cuore si è fermato.")
			return
		needs.energia = maxf(0.0, needs.energia - 40.0)
		needs.vescica = maxf(0.0, needs.vescica - 40.0)
		Game.notify("%s ha preso troppi medicinali e sta malissimo. Un'altra dose potrebbe ucciderlo." % sim_name)
	else:
		Game.notify("%s prende i medicinali. La testa si fa più leggera, il resto più pesante." % sim_name)


func promotion_skill_needed() -> int:
	if job.is_empty():
		return 0
	return [1, 3, 5, 7][mini(int(job.level), 3)]


func register_missed_work() -> void:
	if job.is_empty():
		return
	job.bad += 1
	Game.notify("%s ha perso il pulmino: giornata di lavoro persa." % sim_name)
	_check_fired()


func _check_fired() -> void:
	if job.bad >= 3:
		Game.notify("%s è stato licenziato. Può cercare un nuovo lavoro al computer o sul giornale." % sim_name)
		fire("Licenziato.")


func check_fired() -> void:
	_check_fired()


func fire(memory: String) -> void:
	SimLife.remember(self, memory, false)
	SimLife.deed(self, "fired")
	job = {}
	queue_changed.emit()


# --- paura e morte -----------------------------------------------------------

## Parla in Popolese: fumetto con la frase (e la traduzione) e voce.
## Il sosia parla al contrario.
func speak(key: String, minutes: float = 6.0, imitate: bool = false) -> void:
	var ph := Lingua.phrase(key)
	if ph.is_empty():
		return
	var rev := is_fake and not imitate     # quando imita una voce, il sosia parla "giusto"
	_shout_text = Lingua.display(ph, rev)
	_shout_sub = "" if rev else "(%s)" % Lang.t(ph.get("ita", ""))
	_shout_until = Game.minutes + minutes
	if _voice and visible:
		_voice.stream = Lingua.stream_for(ph, rev, Lingua.is_female(look))
		_voice.bus = Lingua.voice_bus(sim_name)
		_voice.pitch_scale = _pitch * randf_range(0.97, 1.03)
		if sanity < 35.0 and randf() < 0.25:
			_voice.pitch_scale *= randf_range(0.78, 0.88)   # la voce si incrina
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
	SimLife.bump(self, "spaventi")
	if shout in ["ghost", "shadow"]:
		SimLife.deed(self, shout)
	# lo spavento costa sanità mentale (di più se l'umore è già a pezzi)
	lose_sanity((10.0 + maxf(0.0, -mood()) * 0.08) * strength / SimLook.trait_fear(look), "è morto di paura: il cuore non ha retto.")
	if dead:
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
	# se il pericolo è fuori (le ombre, gli alieni) si scappa DENTRO casa, nella
	# stanza più riparata; se è dentro, ci si allontana e basta
	var outside_threat := not lot.is_indoor(Lot.cell_at(src))
	var best := cell
	var best_score := -INF
	var tries: Array = []
	if outside_threat:
		for c in lot.indoor_cells():
			tries.append(c)
		tries.shuffle()
		tries = tries.slice(0, 40)
	for i in 40:
		tries.append(cell + Vector2i(randi_range(-7, 7), randi_range(-7, 7)))
	for c in tries:
		if not lot.is_walkable(c):
			continue
		var d := Vector2(src.x, src.z).distance_to(Vector2(c.x + 0.5, c.y + 0.5))
		var score := d
		if outside_threat:
			if not lot.is_indoor(c):
				continue
			# più è lontana da porte e finestre, meglio è
			score = d * 0.3 + _shelter(c) * 4.0
		if score > best_score and lot.find_path(cell, [c]) != null:
			best_score = score
			best = c
	return best


## Quanto è riparata una cella: celle interne intorno, niente aperture vicine.
func _shelter(c: Vector2i) -> float:
	var n := 0.0
	for dx in range(-2, 3):
		for dy in range(-2, 3):
			if lot.is_indoor(c + Vector2i(dx, dy)):
				n += 1.0
	for e in lot.walls:
		if lot.walls[e].type in ["door", "window"] and Vector2(e.x, e.y).distance_to(Vector2(c.x, c.y)) < 2.5:
			n -= 4.0
	return n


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


func is_sleeping() -> bool:
	return current != null and current.state == "do" and current.fx.has("energia") and current.pose in ["lie", "doze"]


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
	_mark_departed()
	Game.notify("%s %s" % [sim_name, cause])
	Game.sim_died.emit(sim_name, cause)
	lot.place_gravestone(cell, sim_name)
	for o in Game.sims:
		if o != self and not o.is_fake and not o.npc:
			SimLife.remember(o, "%s %s" % [sim_name, cause], false)
			SimLife.deed(o, "death")
			o.lose_sanity(15.0, "")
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
	_mark_departed()
	if with_grave:
		lot.place_gravestone(cell, sim_name)
	var tw := create_tween()
	tw.tween_property(self, "scale", Vector3(0.05, 1.6, 0.05), 0.6)
	tw.tween_callback(queue_free)
	Game.sim_removed.emit(self)


## Sonnambulo (mente fragile, di notte): vaga per casa, a volte si ferma a
## fissare la porta d'ingresso, poi torna a letto come se niente fosse.
func sleepwalk() -> void:
	if current == null or not is_instance_valid(current.furniture):
		return
	var bed: Furniture = current.furniture
	var bed_ad: Dictionary = current.adef
	set_meta("sleepwalk_at", Game.minutes)
	_end()
	queue.clear()
	var cells: Array = lot.floors.keys().filter(func(c): return lot.is_walkable(c))
	var cid := randi()
	var plan: Array = []
	for i in randi_range(2, 4):
		if cells.is_empty():
			break
		var g := SimAction.goto(cells.pick_random())
		g.label = "Cammina nel sonno"
		plan.append(g)
	if randf() < 0.55:
		var door: Array = lot.front_door()
		var st := SimAction.new()
		st.kind = "stare"
		st.label = "Fissa la porta d'ingresso"
		st.target_cell = door[1]
		st.extra_cell = door[0]
		st.dur = randf_range(15.0, 30.0)
		st.pose = "stand"
		plan.append(st)
	plan.append(SimAction.use(bed, bed_ad))
	for a in plan:
		a.chain_id = cid
		a.sleepwalk = true
		queue.append(a)
	speak("sleepwalk", 8.0)
	queue_changed.emit()
	SimLife.remember(self, "Si è svegliato con i piedi sporchi. Non ricorda di essersi alzato.", false)


## Vestiti: "" normali, "nudo" (doccia, bagno), "gambe" (water), "mutande" (pignoramento).
var outfit: String = ""
var base_outfit: String = ""        # "mutande" finché non trova qualcosa nell'armadio
var _censor: MeshInstance3D
var _piano: Pianista


func set_outfit(mode: String) -> void:
	if mode == outfit:
		return
	outfit = mode
	var lk: Dictionary = look.duplicate()
	var skin: Color = SimLook.normalized(look).skin
	match mode:
		"nudo":
			lk.top = "canottiera"
			lk.top_color = skin
			lk.bottom = "pantaloni"
			lk.bottom_color = skin
			lk.no_belt = true
			lk.barefoot = true
		"gambe":
			lk.bottom = "pantaloni"
			lk.bottom_color = skin
			lk.no_belt = true
		"pigiama":
			# pigiama a maniche lunghe, sempre dello stesso colore per lo stesso Sim
			var pal := [Color("#9cc3e6"), Color("#e6a9b8"), Color("#b5d6a7"), Color("#d9c99a"), Color("#b9a7d9"), Color("#e8e4da")]
			var pc: Color = pal[absi(hash(sim_name)) % pal.size()]
			lk.top = "camicia"
			lk.top_color = pc
			lk.bottom = "pantaloni"
			lk.bottom_color = pc.darkened(0.12)
			lk.no_belt = true
			lk.barefoot = true
		"mutande":
			lk.top = "canottiera"
			lk.top_color = skin
			lk.bottom = "pantaloncini"
			lk.bottom_color = Color("#f2f2ee")
			lk.no_belt = true
	var pose := body.pose
	var prop := body.prop_name
	var sh := body.seat_h
	var lh := body.lie_h
	body.build(lk)
	body.set_pose(pose, sh, lh)
	body.set_prop(prop)
	# censura: tutto il corpo nudo, solo le gambe sul water
	if _censor:
		_censor.queue_free()
		_censor = null
	if mode in ["nudo", "gambe"]:
		_censor = MeshInstance3D.new()
		var q := QuadMesh.new()
		q.size = Vector2(0.55, 0.8) if mode == "nudo" else Vector2(0.5, 0.42)
		_censor.mesh = q
		var m := ShaderMaterial.new()
		m.shader = preload("res://shaders/censura.gdshader")
		_censor.material_override = m
		_censor.position = Vector3(0, 0.22, 0.05) if mode == "nudo" else Vector3(0, -0.05, 0.15)
		_censor.layers = MirrorView.SIM_LAYER
		body._hips.add_child(_censor)


## Simbolo sopra la testa dopo un'interazione: + verde, − rosso (doppio se conta molto).
func show_reaction(sign: int, big: bool = false) -> void:
	if not visible:
		return
	var l := Label3D.new()
	l.text = ("++" if big else "+") if sign > 0 else ("−−" if big else "−")
	l.modulate = Color("#46e05a") if sign > 0 else Color("#ff4a3a")
	l.outline_modulate = Color(0, 0, 0, 0.8)
	l.font_size = 96
	l.outline_size = 18
	l.pixel_size = 0.004
	l.billboard = BaseMaterial3D.BILLBOARD_ENABLED
	l.no_depth_test = true
	l.position = Vector3(0, 2.45, 0)
	l.layers = MirrorView.SIM_LAYER
	add_child(l)
	var tw := l.create_tween()
	tw.set_parallel(true)
	tw.tween_property(l, "position:y", 3.0, 2.2)
	tw.tween_property(l, "modulate:a", 0.0, 2.2).set_delay(0.6)
	tw.chain().tween_callback(l.queue_free)


## Nome da mostrare: lo skinwalker è «l'altro Enzo» / «l'altra Maria».
func display_name() -> String:
	if is_fake:
		return Sim.other_name(sim_name, look)
	return sim_name


static func other_name(n: String, lk: Dictionary, capital: bool = false) -> String:
	var female: bool = lk.get("sex", "uomo") != "uomo"
	var s := ("l'altra %s" if female else "l'altro %s") % n
	return s.substr(0, 1).to_upper() + s.substr(1) if capital else s


## Spesa interrotta mentre la si porta: le buste restano a terra lì dove si è.
func _drop_groceries(a: SimAction) -> void:
	if a == null or a.adef.get("special", "") != "store_harvest" or a.has_meta("stored") or a.has_meta("dropped"):
		return
	a.set_meta("dropped", true)
	var c := cell
	if not lot.is_walkable(c):
		var fn := lot.free_neighbors(c)
		if not fn.is_empty():
			c = fn[0]
	lot.drop_groceries(c, int(a.adef.units), str(a.adef.get("produce", "spesa")))
	if visible:
		Game.notify("%s posa a terra le buste della spesa." % sim_name)


func _mark_departed() -> void:
	if npc or is_fake or Game.departed.has(sim_name):
		return
	Game.departed.append(sim_name)
	Game.departed_day[sim_name] = Game.day()
	Game.family_changed.emit()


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
		"job": job.duplicate(), "illness": illness.duplicate(), "at_work": at_work, "away_until": away_until, "base_outfit": base_outfit, "leave_mood": leave_mood, "is_fake": is_fake,
		"sanity": sanity, "skills": skills.duplicate(), "wishes": wishes.duplicate(true), "fears": fears.duplicate(true),
		"memories": memories.duplicate(true), "stats": stats.duplicate(), "mood_mods": mood_mods.duplicate(true),
		"med_log": med_log.duplicate(), "livello": lot.level if lot else 0}


static func decode_look(d: Dictionary) -> Dictionary:
	return SimLook.from_save(d)


func apply_saved(d: Dictionary) -> void:
	for k in d.get("needs", {}):
		needs[k] = float(d.needs[k])
	var j: Dictionary = d.get("job", {})
	if not j.is_empty():
		job = {"career": int(j.career), "level": int(j.level), "good": int(j.good), "bad": int(j.bad)}
	at_work = d.get("at_work", false)
	away_until = float(d.get("away_until", -1.0))
	illness = d.get("illness", {})
	if not illness.is_empty():
		sick = true
	base_outfit = str(d.get("base_outfit", ""))
	if base_outfit != "":
		set_outfit.call_deferred(base_outfit)
	sanity = float(d.get("sanity", 100.0))
	for k in d.get("skills", {}):
		skills[k] = float(d.skills[k])
	wishes = d.get("wishes", [])
	fears = d.get("fears", [])
	memories = d.get("memories", [])
	stats = d.get("stats", {})
	mood_mods = d.get("mood_mods", [])
	med_log = d.get("med_log", [])
	leave_mood = float(d.get("leave_mood", 0.0))
	if d.get("is_fake", false):
		make_fake()
	visible = not at_work
	var c: Array = d.get("cell", [Lot.STOP_CELL.x, Lot.STOP_CELL.y])
	var lv := int(d.get("livello", 0))
	if lv != 0 and Game.piani:
		change_lot(Game.piani.lot(lv), Vector2i(int(c[0]), int(c[1])))
	else:
		teleport(Vector2i(int(c[0]), int(c[1])))
