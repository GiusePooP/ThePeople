class_name Quartiere
extends Node3D
## La vita del quartiere, fuori dagli eventi: il postino del lunedì con le
## bollette, il ragazzo dei giornali nei giorni feriali, i vicini che passano a
## salutare e le macchine sulla strada.
##
## Quando un evento globale avanza (alieni, notte eterna), il mondo fuori crolla
## (Game.society() scende da 1 a 0): sirene, allarmi, incidenti e urla in
## lontananza sempre più spessi, nelle fasi d'assedio passano convogli militari, le macchine sfrecciano sempre più veloci e
## sempre più rare, i vicini rispondono sempre meno al telefono... poi più nessuno.

const ROAD_Z := Lot.SIZE.y + 3.0
const LANES := [Lot.SIZE.y + 2.4, Lot.SIZE.y + 4.6]
const FAR_SOUNDS := ["sirena_lontana", "allarme_lontano", "incidente_lontano", "urla_lontane", "sirena_lontana"]
const CONVOY_SOC := Vector2(0.3, 0.86)         # i convogli passano solo a mondo in crisi (non ancora finito)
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
	Visite.q = self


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
	_debt_hour(day, hour)
	if _busy() or Game.sims.is_empty():
		return
	if dow == 0 and hour == 10:
		_postman()
	if dow < 5 and hour == 7 and not Visite.paper_off():
		if Game.society() > 0.15:
			_paper_boy()
		elif Game.society() > 0.0 and randf() < 0.3:
			Game.notify("Il ragazzo dei giornali non è passato. Di nuovo.")
	if hour >= 10 and hour <= 17 and _visit_day != day and randf() < 0.1 * Game.society():
		_visit_day = day
		_neighbor()
	if hour == 7:
		Visite.morning_news()


## Le visite che non aspettano gli eventi (il ladro, la pizza, le pulizie, i passanti).
func on_hour_visits(day: int, hour: int) -> void:
	Visite.on_hour(day, hour)


func tick(dm: float) -> void:
	Visite.tick()
	for w in _walkers.duplicate():
		var s: Sim = w.sim
		if not is_instance_valid(s) or s.dead:
			_walkers.erase(w)
			continue
		s.tick(dm)
		if w.role == "vicino":
			_friendship(w, dm)
		elif w.role == "passante":
			Visite.wave(w)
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
	if Visite.step(w):
		return
	match w.role:
		"traslocatore":
			if w.stage != "leave" and w.stage != "done":
				_mover_step(w)
			elif w.stage == "leave":
				_remove(w)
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
				# sempre fuori: davanti alla porta, verso il vialetto, mai oltre il muro
				var outward: Vector2i = door[0] - door[1]
				var side := Vector2i(outward.y, outward.x)
				var c: Vector2i = door[0] + outward * randi_range(0, 1) + side * randi_range(-1, 1)
				if not Lot.in_bounds(c) or lot.is_indoor(c):
					c = door[0]
				var p := Lot.cell_center(c) + Vector3(randf_range(-0.3, 0.3), 0, randf_range(-0.3, 0.3))
				lot.add_paper(p)
				Consigli.show("giornale")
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


# --- ospiti -----------------------------------------------------------------

func visitor_of(s: Sim) -> Dictionary:
	for w in _walkers:
		if w.sim == s and w.role == "vicino" and w.stage != "leave":
			return w
	return {}


func invite_in(s: Sim) -> void:
	var w := visitor_of(s)
	if w.is_empty():
		return
	s.invited = true
	w.until = maxf(float(w.until), Game.minutes + 90.0)
	var door: Array = lot.front_door()
	s.interrupt()
	s.enqueue(SimAction.goto(door[1]))
	Game.add_friendship(s.sim_name, 2.0)
	s.show_reaction(1)
	Game.notify("%s entra in casa." % s.sim_name)


## Congedare (gentile) o mandare via (brusco: l'amicizia cala).
func dismiss(s: Sim, rude: bool) -> void:
	var w := visitor_of(s)
	if w.is_empty():
		return
	s.invited = false
	if rude:
		Game.add_friendship(s.sim_name, -6.0)
		s.show_reaction(-1)
		s.speak("neighbor_bye", 4.0)
		Game.notify("%s se ne va offeso." % s.sim_name)
	else:
		s.speak("neighbor_bye", 4.0)
		Game.notify("%s saluta e se ne va." % s.sim_name)
	_send_away(w)


func offer_food(host: Sim, s: Sim) -> void:
	if Cucina.take(1) < 1:
		Game.notify("Nel frigo non c'è niente da offrire.")
		return
	Game.add_friendship(s.sim_name, 5.0)
	s.show_reaction(1)
	host.show_reaction(1)
	Game.notify("%s offre qualcosa da mangiare a %s, che apprezza." % [host.sim_name, s.sim_name])


func show_house(host: Sim, s: Sim) -> void:
	var amb := lot.ambience_score()
	var good := amb >= 55.0
	Game.add_friendship(s.sim_name, 3.0 if good else -1.0)
	s.show_reaction(1 if good else -1)
	Game.notify(("%s mostra la casa a %s: «Che bella casa!»" if good else "%s mostra la casa a %s, che si guarda intorno con una smorfia.") % [host.sim_name, s.sim_name])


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


# --- debiti e pignoramento -----------------------------------------------------
## Lunedì arriva la bolletta (si paga a mano, alla cassetta o al telefono).
## Da mercoledì: mora ogni giorno. Giovedì: invece di una visita, una telefonata,
## e la mora si blocca. Senza risposta richiamano sempre più spesso; chi risponde
## viene avvisato che il pignoramento è imminente. 1-2 giorni dopo (se non c'è un
## altro evento) un furgone si ferma davanti a casa e due traslocatori portano
## via oggetti fino a coprire la bolletta. Se non basta e il Sim è in casa, gli
## portano via i vestiti. Tutto si chiude prima della bolletta del lunedì dopo.

var debt_ringing := false
var _debt_ring_next := 0.0
var _debt_ring_player: AudioStreamPlayer3D
var _van: Node3D
var _repo_take: Array = []
var _repo_short := false


func overdue() -> Array:
	return Game.bills.filter(func(b): return Game.day() - int(b.day) >= 2)


static func bill_due(b: Dictionary) -> int:
	return int(b.amount) + int(b.get("fee", 0))


func _debt_hour(day: int, hour: int) -> void:
	# il mattino dopo il pignoramento si trova qualcosa nell'armadio
	if hour == 7:
		for s in Game.sims:
			if s.base_outfit == "mutande" and day > int(s.get_meta("mutande_day", day)):
				s.base_outfit = ""
				s.set_outfit("")
				Game.notify("%s ha trovato qualcosa da mettersi in fondo all'armadio." % s.sim_name)
	var late := overdue()
	if late.is_empty():
		_stop_debt_ring()
		return
	for b in late:
		var d := day - int(b.day)
		# mora giornaliera fino alla telefonata
		if hour == 0 and not b.get("called", false):
			b.fee = int(b.get("fee", 0)) + maxi(5, int(int(b.amount) * 0.1))
			Game.notify("Bolletta scaduta: altra mora (%s da pagare)." % Game.format_money(bill_due(b)))
		if d >= 3 and not b.get("called", false) and hour >= 9:
			b.called = true
			b.repo_day = mini(int(b.day) + 5, day + randi_range(1, 2))
			debt_ringing = true
			_debt_ring_next = Game.minutes
		if b.get("called", false) and not b.get("done", false) and day >= int(b.get("repo_day", 99)) and hour >= 9 and hour <= 17 and not _busy() and _van == null:
			_start_repo(b)
	# malus finché c'è il debito
	for s in Game.sims:
		if not s.npc and not s.dead and not s.is_fake:
			s.add_mood(-8.0, 70.0)
			s.needs.divertimento = maxf(0.0, s.needs.divertimento - 2.0)
			s.needs.sociale = maxf(0.0, s.needs.sociale - 1.5)
			s.lose_sanity(0.3, "")


## Il telefono dell'agenzia: squilla sempre più spesso finché qualcuno non risponde.
func _debt_ring_tick() -> void:
	if not debt_ringing or Game.minutes < _debt_ring_next:
		return
	var phones := lot.furniture.filter(func(f): return f.def_id == "telefono")
	var unanswered := int(Game.get_meta("debt_rings", 0)) + 1
	Game.set_meta("debt_rings", unanswered)
	_debt_ring_next = Game.minutes + maxf(60.0, 360.0 / unanswered)
	if phones.is_empty():
		return
	if _debt_ring_player == null or not is_instance_valid(_debt_ring_player):
		_debt_ring_player = Audio.player_3d("squillo", 2.0)
		phones[0].add_child(_debt_ring_player)
		_debt_ring_player.position.y = 0.8
	_debt_ring_player.play()
	Game.notify("Il telefono squilla. È l'agenzia di recupero crediti.")


func _stop_debt_ring() -> void:
	debt_ringing = false
	Game.set_meta("debt_rings", 0)
	if _debt_ring_player and is_instance_valid(_debt_ring_player):
		_debt_ring_player.stop()


## Qualcuno risponde all'agenzia.
func answer_debt(sim: Sim) -> void:
	_stop_debt_ring()
	var late := overdue()
	if late.is_empty():
		Game.notify("Nessuno in linea.")
		return
	var tot := 0
	for b in late:
		b.warned = true
		tot += bill_due(b)
	Game.notify("«Buongiorno, agenzia di recupero crediti. Il pignoramento è imminente: avete poco tempo per pagare %s.» Click." % Game.format_money(tot))
	sim.add_mood(-15.0, 360.0)
	sim.lose_sanity(3.0, "")


func _start_repo(b: Dictionary) -> void:
	var home: Array = Game.sims.filter(func(s): return not s.npc and not s.dead and not s.at_work and s.visible and not s.is_fake)
	b.done = false
	var due := bill_due(b)
	# il furgone
	_van = Veicoli.build("furgone", Color("#e8e4dc"), false)
	add_child(_van)
	_van.position = Vector3(Lot.STOP_CELL.x + 0.5, 0, LANES[0])
	_van.rotation.y = PI
	Audio.sfx_at(_van, _van.global_position, "clacson", -2.0, 0.8)
	Game.notify("Un furgone si ferma davanti a casa. Scendono due uomini in tuta da traslocatori.")
	# cosa portano via: dal più costoso, finché basta
	var all_f: Array = Game.piani.all_furniture() if Game.piani else lot.furniture
	var items: Array = all_f.filter(func(f): return int(f.def.price) > 0 and not f.def_id in ["cassetta_posta", "cassonetto", "lapide"] and not f.def.has("garden") and not f.def.get("stairs", false))
	items.sort_custom(func(x, y): return int(x.def.price) > int(y.def.price))
	var take: Array = []
	var got := 0
	for f in items:
		if got >= due:
			break
		take.append(f)
		got += int(f.def.price * 0.6)
	_repo_take = take
	_repo_short = got < due
	for i in 2:
		var look := SimLook.random("uomo")
		look.top_color = Color("#2a4f8a")
		look.bottom = "pantaloni"
		look.bottom_color = Color("#22385f")
		var w := _spawn("traslocatore", "Traslocatore", look, false)
		w.sim.teleport(Lot.STOP_CELL + Vector2i(i, 0))
		w.sim.invited = true
		w.bill = b
		w.carry = null
	for s in home:
		s.add_mood(-25.0, 600.0)
		s.lose_sanity(6.0, "")
		SimLife.remember(s, "Hanno pignorato la casa. Due uomini in tuta portavano via le nostre cose.", false)


## Un passo dei traslocatori: prendono un oggetto, lo portano al furgone, ricominciano.
func _mover_step(w: Dictionary) -> void:
	var s: Sim = w.sim
	var b: Dictionary = w.bill
	if w.stage == "go" or w.stage == "wait":
		var left: Array = _repo_take.filter(func(f): return is_instance_valid(f) and Piani.lot_of(f) != null and Piani.lot_of(f).furniture.has(f) and not f.has_meta("claimed"))
		if left.is_empty():
			# aspetta il collega; quando tutti e due hanno finito, si chiude
			w.stage = "wait"
			for o in _walkers:
				if o.role == "traslocatore" and o.stage != "wait":
					return
			_finish_repo(b)
			return
		var f: Furniture = left[0]
		f.set_meta("claimed", true)
		w.carry = f
		w.stage = "fetch"
		var fl: Lot = Piani.lot_of(f)
		var goals: Array = fl.access_cells_for(f)
		if goals.is_empty():
			goals = [f.anchor]
		var g := SimAction.goto(goals[0])
		g.dest_lot = fl   # anche di sopra o in cantina: prendono le scale
		s.enqueue(g)
	elif w.stage == "fetch":
		var f: Furniture = w.carry
		var fl2: Lot = Piani.lot_of(f) if is_instance_valid(f) else null
		if fl2 and fl2.furniture.has(f):
			var extra := fl2.items_on(f).size()
			fl2.remove_furniture(f)   # si porta via anche quello che c'è sopra (i piatti sporchi non valgono niente)
			if extra > 0:
				Game.notify("Si portano via %s con tutto quello che c'era sopra." % Lang.t(f.def.name).to_lower())
		s.body.set_prop("sacchetto")
		w.stage = "back"
		s.enqueue(SimAction.goto(Lot.STOP_CELL))
	elif w.stage == "back":
		s.body.set_prop("")
		w.stage = "go"


func _finish_repo(b: Dictionary) -> void:
	if b.get("done", false):
		return
	b.done = true
	if _repo_short:
		var home: Array = Game.sims.filter(func(x): return not x.npc and not x.dead and not x.at_work and x.visible and not x.is_fake)
		if home.is_empty():
			# non c'è nessuno: tornano domani, a un'altra ora
			b.done = false
			b.repo_day = Game.day() + 1
			_repo_take = []
			Game.notify("I traslocatori non hanno trovato abbastanza. Torneranno domani.")
			_end_repo(false)
			return
		var victim: Sim = home.pick_random()
		victim.base_outfit = "mutande"
		victim.set_outfit("mutande")
		victim.set_meta("mutande_day", Game.day())
		Game.notify("Non c'era abbastanza da portare via. I traslocatori guardano %s, si guardano tra loro, e si portano via anche i suoi vestiti." % victim.sim_name)
		SimLife.remember(victim, "Gli hanno pignorato anche i vestiti. In mutande davanti a tutti.", false)
		for o in Game.sims:
			if o != victim and not o.npc and not o.dead:
				o.speak("joke", 4.0)
	Game.bills.erase(b)
	Game.notify("Il pignoramento è finito: la bolletta è saldata. Il furgone se ne va.")
	_end_repo(true)


func _end_repo(_ok: bool) -> void:
	for w in _walkers.duplicate():
		if w.role == "traslocatore":
			_send_away(w)
	if _van and is_instance_valid(_van):
		_van.queue_free()
	_van = null
	if overdue().is_empty():
		_stop_debt_ring()


# --- macchine (tempo reale, solo scenografia) --------------------------------

func _process(delta: float) -> void:
	if Game.speed == 0 or Game.mode != "live" or Game.sims.is_empty():
		return
	# anche la strada segue il tempo veloce (fino a 8 volte, oltre le macchine salterebbero)
	var warp := clampf(Game.game_delta(1.0) / Game.SPEEDS[1], 1.0, 8.0)
	_debt_ring_tick()
	delta *= warp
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
	if soc > CONVOY_SOC.x and soc < CONVOY_SOC.y and _rt >= _next_convoy:
		_next_convoy = _rt + randf_range(80.0, 200.0)
		if randf() < 0.6:
			_spawn_convoy()
	for c in _cars.duplicate():
		var n: Node3D = c.node
		var step: float = c.speed * delta
		# in coda: non si attraversa chi sta davanti (il pulmino fermo, un'altra auto)
		var ahead := _gap_ahead(c)
		if ahead < 6.0:
			step = 0.0
			c.wait = float(c.get("wait", 0.0)) + delta
			if c.wait > randf_range(2.5, 4.0) and _rt >= float(c.get("honk", 0.0)):
				c.honk = _rt + randf_range(4.0, 8.0)
				Audio.sfx_at(n, n.global_position + Vector3(0, 0.8, 0), "clacson", 0.0, randf_range(0.95, 1.1))
		elif ahead < 12.0:
			step *= (ahead - 6.0) / 6.0
		else:
			c.wait = 0.0
		n.position.x += step
		Veicoli.spin(n, absf(step))
		if (c.speed > 0.0 and n.position.x > Lot.SIZE.x + 50.0) or (c.speed < 0.0 and n.position.x < -50.0):
			n.queue_free()
			_cars.erase(c)


func _spawn_car() -> void:
	var left := randf() < 0.5
	var col: Color = [Color("#b3261e"), Color("#2f5d8a"), Color("#e8e4dc"), Color("#3c3c3c"), Color("#5c8a3a"), Color("#d9a33a")].pick_random()
	var kind: String = ["utilitaria", "utilitaria", "berlina", "berlina", "furgone"].pick_random()
	var h := Game.hour_f()
	var st: Array = Meteo.sun_times()
	var car := Veicoli.build(kind, col, h >= float(st[1]) - 0.5 or h < float(st[0]) + 0.5)
	add_child(car)
	car.position = Vector3(-40.0 if left else Lot.SIZE.x + 40.0, 0, LANES[1] if left else LANES[0])
	car.rotation.y = 0.0 if left else PI
	Veicoli.engine(car, {"utilitaria": 1.25, "berlina": 1.0, "furgone": 0.8}[kind])
	# più il mondo crolla, più chi passa scappa a tutta velocità
	var fast := 1.0 + (1.0 - Game.society()) * 2.8
	_cars.append({"node": car, "speed": randf_range(9.0, 14.0) * fast * (1.0 if left else -1.0), "wait": 0.0, "honk": 0.0})


## Convoglio militare: una jeep e qualche camion telonato, lenti, col motore che rimbomba.
func _spawn_convoy() -> void:
	var left := randf() < 0.5
	var n := randi_range(3, 5)
	var olive := Color("#4a5230")
	var spd := 6.0 * (1.0 if left else -1.0)
	for i in n + 1:
		var night := Game.hour_f() >= 19.0 or Game.hour_f() < 6.5
		var v: Node3D = Veicoli.build("jeep" if i == 0 else "camion", olive, night)
		add_child(v)     # prima nel mondo, poi il motore: fuori dall'albero non suonerebbe
		if i == 1:
			var eng := Audio.player_3d("convoglio", 6.0, 20.0)
			eng.position.y = 1.0
			v.add_child(eng)
			eng.play()
		var gap := 9.5 * i
		v.position = Vector3((-40.0 - gap) if left else (Lot.SIZE.x + 40.0 + gap), 0, LANES[1] if left else LANES[0])
		v.rotation.y = 0.0 if left else PI
		_cars.append({"node": v, "speed": spd})
	if not Game.has_meta("convoy_seen"):
		Game.set_meta("convoy_seen", true)
		Game.notify("Sulla strada passa un convoglio militare. Nessuno sa dove sia diretto.")


var carpool: CarPool


## Distanza dal mezzo davanti nella stessa corsia e direzione (INF se strada libera).
func _gap_ahead(c: Dictionary) -> float:
	var n: Node3D = c.node
	var dir := signf(c.speed)
	var best := INF
	var obstacles: Array = []
	for o in _cars:
		if o != c and signf(o.speed) == dir and absf(o.node.position.z - n.position.z) < 0.8:
			obstacles.append(o.node.position.x)
	if carpool and carpool.visible and absf(carpool.position.z - n.position.z) < 0.8 and carpool.heading() == dir:
		obstacles.append(carpool.position.x)
	if _van and is_instance_valid(_van) and absf(_van.position.z - n.position.z) < 0.8:
		obstacles.append(_van.position.x)   # il furgone del pignoramento è parcheggiato
	for x in obstacles:
		var d: float = (x - n.position.x) * dir
		if d > 0.0 and d < best:
			best = d
	return best


func _box(parent: Node3D, size: Vector3, pos: Vector3, color: Color) -> void:
	var mi := MeshInstance3D.new()
	mi.mesh = MeshUtil.box(size)
	mi.material_override = Ps1.mat(color)
	mi.position = pos
	parent.add_child(mi)
