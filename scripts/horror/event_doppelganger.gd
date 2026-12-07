class_name EventDoppelganger
extends HorrorEvent
## Lo skinwalker: una cosa che indossa la faccia di un Sim di famiglia.
## Arriva in tre modi:
##  - "specchio": un Sim con la mente fragile parla troppo a lungo col proprio
##    riflesso... e il riflesso esce dallo specchio, con la sua faccia.
##  - "bussa" (di notte): qualcuno bussa con la voce di un familiare. Se un Sim
##    apre, entra. Se nessuno apre, fissa dalle finestre e all'alba se ne va.
##  - "ritorno" (dopo l'invasione aliena): il rapito "torna". Non è lui.
## Non si controlla, ma vive in casa come un Sim: ha fame, sonno, va in bagno.
## Perseguita (con moderazione) il Sim di cui ha la faccia: lo segue, lo deride
## con la sua stessa voce, sporca la casa. Stare nella stessa stanza con lui
## logora la sanità mentale. Se ne va da solo dopo un paio di giorni.
## Si può provare a ucciderlo: serve molta Forza (Fisico), Creatività, Logica e
## Manualità. Se non basta, si infuria e per un po' diventa peggio.

const STAY_MIN := 40.0 * 60.0
const STAY_MAX := 56.0 * 60.0
const PESTER_EVERY := 55.0
const PESTER_ANGRY := 15.0
const ANGRY_FOR := 4.0 * 60.0
const KILL_NEED := {"fisico": 6, "creativita": 5, "logica": 5, "manualita": 5}
const KNOCK_UNTIL_HOUR := 6.0

var mode := "bussa"
var fake: Sim = null
var copied: String = ""
var victim_name: String = ""
var phase := "outside"           # outside -> inside -> leaving
var _sneaked := false
var _stared: Array = []
var door: Array = []
var angry_until := 0.0
var _rt := 0.0
var _next_knock := 2.0
var _next_window := 0.0
var _next_pester := 0.0

## Dati per il modo "ritorno": {"name", "look"} del rapito.
var returned: Dictionary = {}
## Dati per il modo "specchio": il Sim che ci ha parlato e lo specchio.
var mirror_sim: Sim = null
var mirror: Furniture = null


func start(resume_until: float = -1.0) -> void:
	id = "doppelganger"
	title = "Lo skinwalker"
	door = lot.front_door()
	if not returned.is_empty():
		mode = "ritorno"
	elif mirror_sim != null:
		mode = "specchio"
	elif resume_until > 0.0:
		mode = "specchio"        # ripreso da un salvataggio: è già in casa
	var look: Dictionary
	match mode:
		"ritorno":
			copied = returned.name
			look = returned.look
		"specchio":
			var who: Sim = mirror_sim if mirror_sim else (alive_sims().pick_random() if not alive_sims().is_empty() else null)
			if who == null:
				over = true
				return
			copied = who.sim_name
			look = who.look
		_:
			var fam := alive_sims().filter(func(s): return not s.is_fake)
			if fam.is_empty():
				over = true
				return
			var who: Sim = fam.pick_random()
			copied = who.sim_name
			look = who.look
	victim_name = copied
	for s in alive_sims():
		if s.sim_name == copied:
			SimLife.remember(s, "Ha visto %s per la prima volta. Aveva la sua faccia." % Sim.other_name(copied, look), false)
	var spawn_cell: Vector2i = door[0]
	var spawn_lot: Lot = lot
	if mode == "ritorno":
		spawn_cell = Lot.STOP_CELL
	elif mode == "specchio":
		spawn_cell = mirror_sim.cell if mirror_sim else door[1]
		if mirror_sim:
			spawn_lot = mirror_sim.lot
		if mirror and is_instance_valid(mirror):
			var ml: Lot = Piani.lot_of(mirror) if Piani.lot_of(mirror) else lot
			var fp := mirror.position + mirror.basis.z * 1.0
			var fc := Vector2i(floori(fp.x), floori(fp.z))
			if ml.is_walkable(fc) and fc != spawn_cell:
				spawn_cell = fc
				spawn_lot = ml
	fake = director.spawn_npc(copied, look, spawn_cell)
	if spawn_lot != lot:
		fake.change_lot(spawn_lot, spawn_cell)   # lo specchio è di sopra (o in cantina)
	fake.make_fake()
	fake.wild = true                       # ha i bisogni di un Sim e si arrangia da solo
	for k in fake.needs:
		fake.needs[k] = randf_range(40.0, 80.0)
	fake.set_meta("doppelganger", true)
	fake.invited = mode != "bussa"     # dalla porta entra solo se qualcuno gli apre
	var now := Game.minutes
	if mode == "bussa":
		var dawn := floorf(now / 1440.0) * 1440.0 + KNOCK_UNTIL_HOUR * 60.0
		if dawn <= now + 120.0:
			dawn += 1440.0
		ends_at = resume_until if resume_until > 0.0 else dawn
		_face_house()
		Audio.sfx("bussare", 0.0)
		Game.notify("Bussano alla porta. «Sono io, %s! Fammi entrare!» Ma %s è in casa." % [copied, copied])
	else:
		_enter_house()
		ends_at = resume_until if resume_until > 0.0 else now + randf_range(STAY_MIN, STAY_MAX)
		if mode == "ritorno":
			fake.speak("home", 8.0, true)
			Game.notify("%s è di nuovo qui. È in mezzo al prato, sorride. Non sbatte le palpebre." % other(true))
		else:
			Audio.sfx("sting_1", -2.0, 0.7)
			Audio.sfx("respiro", 2.0)
			Game.notify("Il riflesso di %s ha smesso di muovere la bocca insieme a lui. Poi è uscito dallo specchio. Ora in casa ci sono due %s." % [copied, copied])
			var vm := _victim()
			if vm:
				SimLife.remember(vm, "Il suo riflesso è uscito dallo specchio.", false)


## Come lo chiama il gioco: «l'altro Enzo», «l'altra Maria».
func other(capital: bool = false) -> String:
	var lk: Dictionary = fake.look if fake and is_instance_valid(fake) else {}
	return Sim.other_name(copied, lk, capital)


## Il tetto massimo di durata per il regista: questo evento dura giorni.
func max_minutes() -> float:
	return STAY_MAX + 120.0


func tick(dm: float) -> void:
	if over:
		return
	if fake == null or not is_instance_valid(fake) or fake.dead:
		over = true
		return
	fake.tick(dm)
	if phase == "leaving":
		if fake.current == null and fake.queue.is_empty():
			fake.vanish()
			over = true
		return
	if Game.minutes >= ends_at:
		if phase == "outside":
			# di rado, con la mente fragile, la mattina lo si trova già in casa
			var v := _victim()
			if v and fase >= 3 and (v.sanity < 40.0 or fase >= 4) and randf() < 0.15 + 0.1 * (fase - 3) and not _sneaked:
				_sneaked = true
				fake.change_lot(lot, door[1])
				fake.invited = true
				_enter_house()
				ends_at = Game.minutes + randf_range(STAY_MIN, STAY_MAX)
				Game.notify("La mattina %s è in cucina. Nessuno sa come abbia fatto a entrare." % other())
				for s in alive_sims():
					SimLife.remember(s, "La mattina %s era già in casa. Nessuno gli aveva aperto." % other(), false)
				return
			_leave("All'alba %s non c'è più. Sul vialetto restano impronte di piedi nudi, troppo lunghe." % other())
		else:
			_leave("%s esce dalla porta d'ingresso senza voltarsi. Cammina in mezzo alla strada finché non sparisce. Speriamo per sempre." % other(true))
			for s in alive_sims():
				SimLife.remember(s, "%s non c'è più. Nessuno sa dove sia finito." % other(true), true)
		return
	# la fase segue sempre la posizione vera
	if phase == "outside" and (fake.lot != lot or lot.is_indoor(fake.cell)):
		_enter_house()
	var angry := Game.minutes < angry_until
	# chi è nella stessa stanza perde la ragione
	var fl: Lot = fake.lot
	var room: int = fl.room_of(fake.cell) if fl.is_indoor(fake.cell) else -1
	for s in alive_sims():
		var same: bool = room >= 0 and s.lot == fl and fl.is_indoor(s.cell) and fl.room_of(s.cell) == room
		if same or s.global_position.distance_to(fake.global_position) < 2.0:
			s.lose_sanity((0.16 if angry else 0.08) * dm, "è impazzito: non sopportava più di vivere con %s." % other())
			if same and not _stared.has(s.sim_name) and s.sim_name != copied:
				_stared.append(s.sim_name)
				SimLife.remember(s, "%s lo fissava dalla sua stanza." % other(true), false)
	match phase:
		"outside":
			if Game.minutes >= _next_window:
				_next_window = Game.minutes + randf_range(50.0, 90.0)
				_move_outside()
		"inside":
			if Game.minutes >= _next_pester:
				_next_pester = Game.minutes + (PESTER_ANGRY if angry else PESTER_EVERY) * randf_range(0.7, 1.3)
				_pester(angry)


## Bussa e chiama in tempo reale (resta inquietante anche a velocità alta).
func _process(delta: float) -> void:
	if over or phase != "outside" or Game.speed == 0 or fake == null or not is_instance_valid(fake):
		return
	_rt += delta
	if _rt >= _next_knock:
		_next_knock = _rt + randf_range(7.0, 14.0)
		Audio.sfx_at(self, fake.global_position + Vector3(0, 1.4, 0), "bussare", 4.0, randf_range(0.9, 1.1))
		fake.speak("knock", 4.0, true)


# --- dispetti --------------------------------------------------------------------

func _victim() -> Sim:
	for s in alive_sims():
		if s.sim_name == victim_name:
			return s
	var others := alive_sims()
	return others.pick_random() if not others.is_empty() else null


## Un dispetto: sporca la casa, deride il Sim imitandone la voce, o lo segue e lo fissa.
func _pester(angry: bool) -> void:
	if fake.is_sleeping() and not angry:
		return
	var v := _victim()
	var r := randf()
	# al culmine non gli basta più imitarlo: vuole il suo posto
	if fase >= 5 and v != null and v.sim_name == copied and randf() < 0.06:
		director.scare_player()
		v.die("è stato trovato nell'armadio. L'altro dormiva nel suo letto.")
		return
	if r < 0.4:
		_make_mess(angry)
	elif v != null:
		fake.interrupt()
		# lo segue anche su e giù per le scale
		var goals: Array = v.lot.free_neighbors(v.cell)
		if not goals.is_empty():
			var g := SimAction.goto(goals.pick_random())
			g.dest_lot = v.lot
			fake.enqueue(g)
		if r < 0.75 or angry:
			_mock(v, angry)
		else:
			Game.notify("%s segue %s per casa, a due passi di distanza. Si ferma quando si ferma lui." % [other(true), v.sim_name])
			v.lose_sanity(3.0, "")


func _make_mess(angry: bool) -> void:
	var n := 2 if angry else 1
	for i in n:
		var c := fake.cell + Vector2i(randi_range(-2, 2), randi_range(-2, 2))
		if fake.lot.is_walkable(c) and fake.lot.is_indoor(c) and not fake.lot.puddles.has(c):
			fake.lot.add_puddle(c)
	if randf() < 0.5:
		fake.lot.add_plate(fake.lot.plate_spot(fake.position)).set_meta("no_count", true)   # non è colpa della famiglia
	# mangia dal frigo: ha sempre fame, ma non ingrassa mai
	if Cucina.fresh_units() > 0 and randf() < 0.6:
		var eaten := Cucina.take(randi_range(2, 5) * (2 if angry else 1))
		if eaten > 0:
			Game.notify("Il frigo è aperto. %s ha mangiato %d porzioni con le mani, in piedi, al buio." % [other(true), eaten])
	Game.notify("%s ha rovesciato qualcosa per terra e ha lasciato il piatto sporco in giro. Sorride." % other(true) if not angry else "%s sta mettendo a soqquadro la casa." % other(true))


func _mock(v: Sim, angry: bool) -> void:
	var k := 1.6 if angry else 1.0
	v.needs.sociale = maxf(0.0, v.needs.sociale - 10.0 * k)
	v.needs.divertimento = maxf(0.0, v.needs.divertimento - 8.0 * k)
	v.needs.comfort = maxf(0.0, v.needs.comfort - 8.0 * k)
	v.add_mood(-12.0 * k, 120.0)
	v.lose_sanity(4.0 * k, "è impazzito sentendo la propria voce prenderlo in giro.")
	fake.speak("fake", 4.0)
	Game.notify("%s ripete tutto quello che dice %s, con la sua stessa voce, ma un attimo prima di lui." % [other(true), v.sim_name])


# --- interazioni dei Sim ---------------------------------------------------------

## Un Sim apre la porta: la cosa entra.
func let_in(by: Sim) -> void:
	if phase != "outside":
		return
	Audio.sfx("porta", -2.0, 0.8)
	by.lose_sanity(10.0, "")
	_enter_house()
	ends_at = Game.minutes + randf_range(STAY_MIN, STAY_MAX)
	fake.invited = true
	Game.notify("%s apre la porta. Fuori c'è %s, che entra senza dire niente. Il vero %s è ancora in casa." % [by.sim_name, other(), copied])
	SimLife.remember(by, "Ha aperto la porta a qualcuno che aveva la faccia di %s." % copied, false)


## Prova a uccidere lo skinwalker: servono abilità alte, altrimenti si infuria.
func try_kill(by: Sim) -> void:
	if phase == "leaving" or fake == null:
		return
	var missing: Array = []
	for k in KILL_NEED:
		if by.skills.get(k, 0.0) < KILL_NEED[k]:
			missing.append("%s %d" % [SimLife.skill_label(k), KILL_NEED[k]])
	if missing.is_empty():
		by.lose_sanity(10.0, "è morto di terrore lottando con %s." % other())
		if by.dead:
			return
		SimLife.remember(by, "Ha ucciso %s." % other(), true)
		Audio.sfx("urlo", 0.0, 0.6)
		director.scare_player()
		Game.notify("%s affronta %s. È una lotta lunga e orribile. Alla fine, sul pavimento, resta solo una pelle vuota." % [by.sim_name, other()])
		fake.vanish()
		over = true
		director.resolve("doppelganger")
		return
	angry_until = Game.minutes + ANGRY_FOR
	_next_pester = Game.minutes + 2.0
	by.lose_sanity(12.0, "")
	by.needs.comfort = maxf(0.0, by.needs.comfort - 20.0)
	by.needs.energia = maxf(0.0, by.needs.energia - 15.0)
	by.scare(fake.global_position, 1.0, "no")
	Audio.sfx("urlo", -4.0, 0.8)
	Game.notify("%s prova ad aggredire %s, ma non è abbastanza forte né abbastanza furbo. %s si infuria. (Servono: %s.)" % [by.sim_name, other(), other(true), ", ".join(missing)])
	SimLife.remember(by, "Ha provato ad affrontare %s. Ha perso." % other(), false)


## Compatibilità: "Caccia via" non basta con uno skinwalker.
func banish(by: Sim, target: Sim) -> void:
	if target == fake:
		Game.notify("%s urla a %s di andarsene. Ride, con la voce di %s." % [by.sim_name, other(), copied])
		by.lose_sanity(5.0, "")


# --- movimento -----------------------------------------------------------------

func _enter_house() -> void:
	phase = "inside"
	_next_pester = Game.minutes + 20.0
	fake.enqueue(SimAction.goto(door[1]))


func _leave(msg: String) -> void:
	if phase == "leaving":
		return
	phase = "leaving"
	if msg != "":
		Game.notify(msg)
	fake.interrupt()
	fake.queue.clear()
	fake.wild = false
	fake.enqueue(SimAction.goto(Lot.STOP_CELL))


## Fuori: davanti alla porta o a una finestra, a fissare dentro.
func _move_outside() -> void:
	var spots: Array = [door[0]]
	for e in lot.walls:
		if lot.walls[e].type == "window":
			for c in Lot.edge_cells(e):
				if Lot.in_bounds(c) and not lot.is_indoor(c) and lot.is_walkable(c):
					spots.append(c)
	fake.change_lot(lot, spots.pick_random())
	_face_house()
	Audio.sfx("sting_2", -10.0, 0.7)


func _face_house() -> void:
	var hc := house_center()
	fake.rotation.y = atan2(hc.x - fake.position.x, hc.y - fake.position.z)


func finish() -> void:
	if fake and is_instance_valid(fake) and not fake.dead:
		fake.vanish()
