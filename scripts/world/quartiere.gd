class_name Quartiere
extends Node3D
## La vita del quartiere, fuori dagli eventi: il postino del lunedì con le
## bollette, il ragazzo dei giornali nei giorni feriali, i vicini che passano a
## salutare e le macchine sulla strada.
##
## Col passare dei giorni il mondo fuori crolla (Game.society() scende da 1 a 0):
## sirene, allarmi, incidenti e urla in lontananza sempre più spessi, per qualche
## giorno passano convogli militari, le macchine sfrecciano sempre più veloci e
## sempre più rare, i vicini rispondono sempre meno al telefono... poi più nessuno.

const ROAD_Z := Lot.SIZE.y + 3.0
const LANES := [Lot.SIZE.y + 2.4, Lot.SIZE.y + 4.6]
const FAR_SOUNDS := ["sirena_lontana", "allarme_lontano", "incidente_lontano", "urla_lontane", "sirena_lontana"]
const CONVOY_FROM := Game.DECLINE_START + 3     # i convogli passano per qualche giorno...
const CONVOY_TO := Game.DECLINE_START + 9        # ...poi mai più
const BILL_DAYS_LATE := 5

var lot: Lot
var director
var _walkers: Array = []          # [{"sim", "role", "stage", "until"}]
var _cars: Array = []             # [{"node", "speed"}]
var _next_car := 6.0
var _rt := 0.0
var _visit_day := -1
var _next_far := 30.0
var _next_convoy := 40.0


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
		if Game.society() > 0.15:
			_paper_boy()
		elif Game.society() > 0.0 and randf() < 0.3:
			Game.notify("Il ragazzo dei giornali non è passato. Di nuovo.")
	if hour >= 10 and hour <= 17 and _visit_day != day and randf() < 0.1 * Game.society():
		_visit_day = day
		_neighbor()


func tick(dm: float) -> void:
	for w in _walkers.duplicate():
		var s: Sim = w.sim
		if not is_instance_valid(s) or s.dead:
			_walkers.erase(w)
			continue
		s.tick(dm)
		if w.role == "vicino":
			_friendship(w, dm)
		# niente vicini "incastrati": se la visita sfora, se ne vanno comunque
		if w.role == "vicino" and w.stage == "visit" and Game.minutes >= w.until + 20.0:
			s.speak("neighbor_bye", 4.0)
			_send_away(w)
		elif w.stage == "leave" and Game.minutes >= float(w.get("left_at", Game.minutes)) + 60.0:
			_remove(w)
			continue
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


func _neighbor(entry: Dictionary = {}) -> void:
	if entry.is_empty():
		if Game.neighbors.is_empty():
			Game.init_neighbors()
		var free := Game.neighbors.filter(func(e): return not _walkers.any(func(w): return w.get("entry", {}).get("name", "") == e.name))
		if free.is_empty():
			return
		entry = free.pick_random()
	var look := Game.neighbor_look(entry)
	var w := _spawn("vicino", entry.name, look, randf() < 0.5)
	w.entry = entry
	entry.met = true
	var door: Array = lot.front_door()
	var goals: Array = lot.free_neighbors(door[0])
	goals = goals.filter(func(c): return not lot.is_indoor(c))
	w.sim.enqueue(SimAction.goto(goals.pick_random() if not goals.is_empty() else door[0]))


## Chiacchierare con un vicino (in un verso o nell'altro) fa crescere l'amicizia.
func _friendship(w: Dictionary, dm: float) -> void:
	var npc: Sim = w.sim
	var talking := npc.current != null and npc.current.state == "do" and npc.current.kind in ["social", "talk"]
	if not talking:
		for f in Game.sims:
			if f.current and f.current.state == "do" and f.current.kind in ["social", "talk"] and f.current.target_sim == npc:
				talking = true
				break
	if talking:
		Game.add_friendship(npc.sim_name, 0.25 * dm)


# --- telefono ----------------------------------------------------------------

## Il vicino risponde? "si", "squilla" (non risponde) o "rifiuta" (per gli inviti).
## Col declino rispondono sempre meno, a prescindere dall'amicizia.
static func phone_answer(e: Dictionary, invite: bool) -> String:
	var soc := Game.society()
	var p := clampf((soc - 0.12) / 0.88, 0.0, 1.0) * (0.55 + float(e.friend) / 220.0)
	if randf() > p:
		return "squilla"
	if invite:
		var refuse := (1.0 - soc) * 0.7 + (0.25 if float(e.friend) < 30.0 else 0.0)
		if randf() < refuse:
			return "rifiuta"
	return "si"


## Un vicino può venire adesso? Restituisce il motivo se no ("" = sì).
static func invite_block(e: Dictionary) -> String:
	var h := Game.hour_f()
	if Game.director and Game.director.active:
		return "Non è proprio il momento di invitare qualcuno."
	if h >= 21.0 or h < 8.0:
		return "È troppo tardi per invitare %s." % e.name
	if e.works and Game.day() % 7 < 5 and h >= 9.0 and h < 17.0:
		return "%s a quest'ora è al lavoro." % e.name
	return ""


func invite(e: Dictionary) -> void:
	_neighbor(e)


func _send_away(w: Dictionary) -> void:
	w.stage = "leave"
	w.left_at = Game.minutes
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
	var soc := Game.society()
	if _rt >= _next_car and not (director and director.forced_night):
		_next_car = _rt + randf_range(9.0, 28.0) / maxf(0.15, soc)
		if soc > 0.02:
			_spawn_car()
	# rumori lontani: un mondo che va in pezzi, sempre più spesso
	if soc < 1.0 and _rt >= _next_far:
		var k := 1.0 - soc
		_next_far = _rt + randf_range(25.0, 60.0) / (0.35 + k)
		Audio.sfx(FAR_SOUNDS.pick_random(), -26.0 + k * 8.0, randf_range(0.9, 1.08))
	var day := Game.day()
	if day >= CONVOY_FROM and day < CONVOY_TO and _rt >= _next_convoy:
		_next_convoy = _rt + randf_range(80.0, 200.0)
		if randf() < 0.6:
			_spawn_convoy()
	for c in _cars.duplicate():
		var n: Node3D = c.node
		n.position.x += c.speed * delta
		if (c.speed > 0.0 and n.position.x > Lot.SIZE.x + 50.0) or (c.speed < 0.0 and n.position.x < -50.0):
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
	# più il mondo crolla, più chi passa scappa a tutta velocità
	var fast := 1.0 + (1.0 - Game.society()) * 2.8
	_cars.append({"node": car, "speed": randf_range(9.0, 14.0) * fast * (1.0 if left else -1.0)})


## Convoglio militare: una jeep e qualche camion telonato, lenti, col motore che rimbomba.
func _spawn_convoy() -> void:
	var left := randf() < 0.5
	var n := randi_range(3, 5)
	var olive := Color("#4a5230")
	var spd := 6.0 * (1.0 if left else -1.0)
	for i in n + 1:
		var v := Node3D.new()
		if i == 0:
			_box(v, Vector3(3.0, 0.9, 1.7), Vector3(0, 0.75, 0), olive)
			_box(v, Vector3(1.0, 0.6, 1.6), Vector3(-0.3, 1.45, 0), olive.darkened(0.2))
		else:
			_box(v, Vector3(2.0, 1.6, 2.3), Vector3(2.0, 1.2, 0), olive)
			_box(v, Vector3(1.0, 0.7, 2.24), Vector3(2.6, 1.55, 0), Color("#22303f"))
			_box(v, Vector3(4.2, 0.4, 2.4), Vector3(-1.0, 0.75, 0), olive.darkened(0.15))
			_box(v, Vector3(4.2, 1.9, 2.4), Vector3(-1.0, 1.9, 0), Color("#5d6340"))
			for x in [-2.5, -0.6, 2.0]:
				for z in [-1.1, 1.1]:
					_box(v, Vector3(0.9, 0.9, 0.3), Vector3(x, 0.45, z), Color("#151515"))
		var h := Game.hour_f()
		if h >= 19.0 or h < 6.5:
			var lamp := SpotLight3D.new()
			lamp.light_color = Color("#fff1c9")
			lamp.light_energy = 3.0
			lamp.spot_range = 12.0
			lamp.spot_angle = 26.0
			lamp.position = Vector3(3.2, 0.9, 0)
			lamp.rotation = Vector3(0, -PI * 0.5, 0)
			v.add_child(lamp)
		if i == 1:
			var eng := Audio.player_3d("convoglio", 6.0, 20.0)
			eng.position.y = 1.0
			v.add_child(eng)
			eng.play()
		add_child(v)
		var gap := 9.5 * i
		v.position = Vector3((-40.0 - gap) if left else (Lot.SIZE.x + 40.0 + gap), 0, LANES[1] if left else LANES[0])
		v.rotation.y = 0.0 if left else PI
		_cars.append({"node": v, "speed": spd})
	if Game.day() == CONVOY_FROM:
		Game.notify("Sulla strada passa un convoglio militare. Nessuno sa dove sia diretto.")


func _box(parent: Node3D, size: Vector3, pos: Vector3, color: Color) -> void:
	var mi := MeshInstance3D.new()
	mi.mesh = MeshUtil.box(size)
	mi.material_override = Ps1.mat(color)
	mi.position = pos
	parent.add_child(mi)
