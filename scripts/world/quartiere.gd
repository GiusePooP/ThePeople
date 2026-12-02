class_name Quartiere
extends Node3D
## La vita del quartiere, fuori dagli eventi: il postino del lunedì con le
## bollette, il ragazzo dei giornali nei giorni feriali, i vicini che passano a
## salutare e le macchine sulla strada.

const ROAD_Z := Lot.SIZE.y + 3.0
const LANES := [Lot.SIZE.y + 2.4, Lot.SIZE.y + 4.6]
const NEIGHBOR_NAMES := ["Ornella", "Pasquale", "Rita", "Tonino", "Graziella", "Vito", "Assunta", "Cosimo", "Lucia D.", "Ninetto"]
const BILL_DAYS_LATE := 5

var lot: Lot
var director
var _walkers: Array = []          # [{"sim", "role", "stage", "until"}]
var _cars: Array = []             # [{"node", "speed"}]
var _next_car := 6.0
var _rt := 0.0
var _visit_day := -1


func setup(l: Lot, d) -> void:
	lot = l
	director = d


func reset() -> void:
	for w in _walkers:
		if is_instance_valid(w.sim):
			w.sim.queue_free()
	_walkers.clear()
	for c in _cars:
		if is_instance_valid(c.node):
			c.node.queue_free()
	_cars.clear()
	_visit_day = -1


func _busy() -> bool:
	return director != null and director.active != null


# --- orari -------------------------------------------------------------------

func on_hour(day: int, hour: int) -> void:
	var dow := day % 7
	if hour == 0:
		_check_late_bills()
	if _busy() or Game.sims.is_empty():
		return
	if dow == 0 and hour == 10:
		_postman()
	if dow < 5 and hour == 7:
		_paper_boy()
	if hour >= 10 and hour <= 17 and _visit_day != day and randf() < 0.1:
		_visit_day = day
		_neighbor()


func tick(dm: float) -> void:
	for w in _walkers.duplicate():
		var s: Sim = w.sim
		if not is_instance_valid(s) or s.dead:
			_walkers.erase(w)
			continue
		s.tick(dm)
		_step(w)
	# se parte un evento, i vicini se ne vanno di corsa
	if _busy():
		for w in _walkers:
			if w.role == "vicino" and w.stage != "leave":
				_send_away(w)


func _step(w: Dictionary) -> void:
	var s: Sim = w.sim
	if s.current != null or not s.queue.is_empty():
		return
	match w.role:
		"postino":
			if w.stage == "go":
				w.stage = "drop"
				s.rotation.y = PI
				s.speak("mailman", 4.0)
				Game.mail_waiting = true
				var amount := _bill_amount()
				Game.bills.append({"amount": amount, "day": Game.day()})
				Game.notify("È passato il postino: c'è posta nella cassetta (bollette comprese).")
				_send_away(w)
			elif w.stage == "leave":
				_remove(w)
		"giornali":
			if w.stage == "go":
				w.stage = "throw"
				s.speak("paper_boy", 3.0)
				var door: Array = lot.front_door()
				var c: Vector2i = door[0] + Vector2i(randi_range(-1, 1), randi_range(-2, 0))
				if not Lot.in_bounds(c):
					c = door[0]
				var p := Lot.cell_center(c) + Vector3(randf_range(-0.3, 0.3), 0, randf_range(-0.3, 0.3))
				lot.add_paper(p)
				while lot.papers.size() > 4:
					lot.remove_paper(lot.papers[0])
				_send_away(w)
			elif w.stage == "leave":
				_remove(w)
		"vicino":
			if w.stage == "go":
				w.stage = "visit"
				w.until = Game.minutes + randf_range(60.0, 120.0)
				s.speak("neighbor", 6.0)
				Game.notify("%s, una vicina di casa, è passata a salutare." % s.sim_name if s.look.get("sex", "") == "donna" else "%s, un vicino di casa, è passato a salutare." % s.sim_name)
			elif w.stage == "visit":
				if Game.minutes >= w.until:
					s.speak("neighbor_bye", 5.0)
					_send_away(w)
					return
				# chiacchiera con chi è libero, altrimenti gironzola in giardino
				var free := Game.sims.filter(func(o): return not o.dead and not o.npc and o.available_for_social() and o.current == null)
				if not free.is_empty() and randf() < 0.5:
					var ad: Dictionary = Catalog.SOCIAL_ACTIONS[randi() % 2]
					s.enqueue(SimAction.social(free.pick_random(), ad))
				else:
					var c := s.cell + Vector2i(randi_range(-3, 3), randi_range(-3, 3))
					if lot.is_walkable(c) and not lot.is_indoor(c):
						s.enqueue(SimAction.goto(c))
			elif w.stage == "leave":
				_remove(w)


# --- personaggi --------------------------------------------------------------

func _spawn(role: String, n: String, look: Dictionary, from_left: bool) -> Dictionary:
	var start := Vector2i(0 if from_left else Lot.SIZE.x - 1, Lot.STOP_CELL.y)
	var s: Sim = director.spawn_npc(n, look, start)
	var w := {"sim": s, "role": role, "stage": "go", "until": 0.0, "left": from_left}
	_walkers.append(w)
	return w


func _postman() -> void:
	if lot.furniture.filter(func(f): return f.def_id == "cassetta_posta").is_empty():
		return
	var look := SimLook.random("uomo")
	look.top_color = Color("#2a4a8a")
	look.bottom = "pantaloni"
	look.bottom_color = Color("#24324f")
	var w := _spawn("postino", "Postino", look, true)
	var goal := Lot.MAILBOX_CELL + Vector2i(-1, 0)
	w.sim.enqueue(SimAction.goto(goal if lot.is_walkable(goal) else Lot.STOP_CELL))


func _paper_boy() -> void:
	var look := SimLook.random("uomo")
	look.top_color = Color("#c9472d")
	look.beard = "nessuna"
	look.build = "magra"
	var w := _spawn("giornali", "Ragazzo dei giornali", look, randf() < 0.5)
	var door: Array = lot.front_door()
	var goal := Vector2i(door[0].x, Lot.STOP_CELL.y)
	w.sim.enqueue(SimAction.goto(goal))


func _neighbor() -> void:
	var look := SimLook.random()
	var w := _spawn("vicino", NEIGHBOR_NAMES.pick_random(), look, randf() < 0.5)
	var door: Array = lot.front_door()
	var goals: Array = lot.free_neighbors(door[0])
	goals = goals.filter(func(c): return not lot.is_indoor(c))
	w.sim.enqueue(SimAction.goto(goals.pick_random() if not goals.is_empty() else door[0]))


func _send_away(w: Dictionary) -> void:
	w.stage = "leave"
	var s: Sim = w.sim
	s.interrupt()
	var exit_cell := Vector2i(Lot.SIZE.x - 1 if w.left else 0, Lot.STOP_CELL.y)
	s.enqueue(SimAction.goto(exit_cell))


func _remove(w: Dictionary) -> void:
	_walkers.erase(w)
	if is_instance_valid(w.sim):
		w.sim.queue_free()


# --- bollette ----------------------------------------------------------------

## Come in The Sims: le bollette crescono col valore della casa.
func _bill_amount() -> int:
	return 40 + int(lot.furniture_value() * 0.02) + lot.floors.size()


func _check_late_bills() -> void:
	var late := Game.bills.filter(func(b): return Game.day() - int(b.day) >= BILL_DAYS_LATE)
	if late.is_empty():
		return
	var tot := 0
	for b in late:
		tot += int(b.amount)
		Game.bills.erase(b)
	var fee := int(tot * 1.5)
	Game.money -= fee
	Game.money_changed.emit(Game.money)
	Game.notify("Bollette non pagate da giorni: l'ufficiale giudiziario ha prelevato %s (con la mora)." % Game.format_money(fee))
	for s in Game.sims:
		SimLife.deed(s, "bills")


# --- macchine (tempo reale, solo scenografia) --------------------------------

func _process(delta: float) -> void:
	if Game.speed == 0 or Game.mode != "live" or Game.sims.is_empty():
		return
	_rt += delta
	if _rt >= _next_car and not (director and director.forced_night):
		_next_car = _rt + randf_range(9.0, 28.0)
		_spawn_car()
	for c in _cars.duplicate():
		var n: Node3D = c.node
		n.position.x += c.speed * delta
		if absf(n.position.x - Lot.SIZE.x * 0.5) > 45.0:
			n.queue_free()
			_cars.erase(c)


func _spawn_car() -> void:
	var left := randf() < 0.5
	var car := Node3D.new()
	var col: Color = [Color("#b3261e"), Color("#2f5d8a"), Color("#e8e4dc"), Color("#3c3c3c"), Color("#5c8a3a"), Color("#d9a33a")].pick_random()
	_box(car, Vector3(3.6, 0.7, 1.7), Vector3(0, 0.6, 0), col)
	_box(car, Vector3(2.0, 0.55, 1.6), Vector3(-0.2, 1.2, 0), col.darkened(0.1))
	_box(car, Vector3(1.9, 0.4, 1.62), Vector3(-0.2, 1.22, 0), Color("#22303f"))
	for x in [-1.15, 1.15]:
		for z in [-0.8, 0.8]:
			_box(car, Vector3(0.6, 0.6, 0.25), Vector3(x, 0.3, z), Color("#151515"))
	var h := Game.hour_f()
	if h >= 19.0 or h < 6.5:
		var lamp := SpotLight3D.new()
		lamp.light_color = Color("#fff1c9")
		lamp.light_energy = 4.0
		lamp.spot_range = 14.0
		lamp.spot_angle = 28.0
		lamp.position = Vector3(1.9, 0.7, 0)
		lamp.rotation = Vector3(0, -PI * 0.5, 0)
		car.add_child(lamp)
	add_child(car)
	car.position = Vector3(-40.0 if left else Lot.SIZE.x + 40.0, 0, LANES[1] if left else LANES[0])
	car.rotation.y = 0.0 if left else PI
	_cars.append({"node": car, "speed": randf_range(9.0, 14.0) * (1.0 if left else -1.0)})


func _box(parent: Node3D, size: Vector3, pos: Vector3, color: Color) -> void:
	var mi := MeshInstance3D.new()
	mi.mesh = MeshUtil.box(size)
	mi.material_override = Ps1.mat(color)
	mi.position = pos
	parent.add_child(mi)
