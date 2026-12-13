extends Node3D
## Scena principale: crea il mondo, la famiglia, la telecamera e l'interfaccia,
## smista l'input alla modalità attiva e fa avanzare la simulazione.

const STARTS := [Vector2i(10, 9), Vector2i(12, 9), Vector2i(8, 9), Vector2i(13, 10)]

var lot: Lot
var camera: CameraRig
var hud: Hud
var car: CarPool
var director: HorrorDirector
var history: EditHistory
var sun: DirectionalLight3D
var env: Environment
var sky_mat: ProceduralSkyMaterial
var modes: Dictionary = {}
var _hud_timer := 0.0
var _lamps_on := false
var _lamps_dirty := false
var _cas: CreateFamily = null
var pause_menu: PauseMenu
var console: GameConsole
var updater: Updater
var title: QuartiereMenu
var quartiere: Quartiere
var _food_t: float = 0.0
var inquietudini: Inquietudini
var meteo: Meteo
var newspaper: NewspaperUi
var _picker: SlotPicker
var piani: Piani


func _ready() -> void:
	if OS.get_cmdline_user_args().has("--info-versione"):
		print("VERSIONE %s %s" % [Boot.current_version(), Game.BUILD_NOTE])
		get_tree().quit()
		return
	_build_environment()
	lot = Lot.new()
	lot.name = "Lotto"
	add_child(lot)
	piani = Piani.new()
	piani.name = "Piani"
	add_child(piani)
	piani.setup(lot)
	Game.piani = piani
	car = CarPool.new()
	car.name = "Pulmino"
	add_child(car)
	camera = CameraRig.new()
	camera.name = "Telecamera"
	add_child(camera)
	hud = Hud.new()
	add_child(hud)
	director = HorrorDirector.new()
	director.name = "Regista"
	add_child(director)
	director.setup(lot, camera, _spawn_sim)
	meteo = Meteo.new()
	meteo.name = "Meteo"
	add_child(meteo)
	meteo.setup(self)
	Game.weather = meteo
	inquietudini = Inquietudini.new()
	inquietudini.name = "Inquietudini"
	add_child(inquietudini)
	inquietudini.setup(self)
	Game.inquietudini = inquietudini
	quartiere = Quartiere.new()
	quartiere.name = "Quartiere"
	add_child(quartiere)
	quartiere.setup(lot, director)
	Game.quartiere = quartiere
	quartiere.carpool = car
	Game.director = director
	pause_menu = PauseMenu.new()
	add_child(pause_menu)
	pause_menu.save_requested.connect(func():
		save_game()
		pause_menu.close())
	pause_menu.load_requested.connect(func():
		pause_menu.hide_silently()
		load_game(Game.current_lot))
	pause_menu.title_requested.connect(func(save_first): _leave_game(save_first, show_title))
	pause_menu.back_to_title.connect(func(): pass)
	pause_menu.ps1_changed.connect(_set_ps1)
	pause_menu.ui_style_changed.connect(hud.set_style)
	pause_menu.quit_requested.connect(func(save_first): _leave_game(save_first, func(): get_tree().quit()))
	console = GameConsole.new()
	console.main = self
	add_child(console)
	get_tree().auto_accept_quit = false
	updater = Updater.new()
	add_child(updater)
	updater.before_restart = func():
		if _cas == null and title == null and not Game.sims.is_empty() and Game.current_lot >= 0:
			save_game(-1, true)
	pause_menu.update_requested.connect(func(): updater.check(true))
	if Updater.enabled_at_startup():
		updater.check.call_deferred(false)
	Game.sim_removed.connect(_on_sim_removed)

	history = EditHistory.new(lot)
	var live := LiveMode.new()
	var buy := BuyMode.new()
	var build := BuildMode.new()
	for m in [live, buy, build]:
		add_child(m)
	live.setup(camera, lot, hud)
	buy.setup(camera, lot, hud, history)
	build.setup(camera, lot, hud, history)
	build.buy = buy
	modes = {"live": live, "buy": buy, "build": build}

	hud.mode_requested.connect(Game.set_mode)
	hud.speed_requested.connect(Game.user_speed)
	Game.sim_died.connect(hud.show_death)
	hud.walls_cycle.connect(_cycle_walls)
	hud.floor_step.connect(func(d): piani.step_view(d))
	hud.cam_zoom.connect(camera.zoom_step)
	hud.cam_rotate.connect(camera.rotate_step)
	piani.view_changed.connect(_on_view_changed)
	hud.save_requested.connect(save_game)
	hud.load_requested.connect(load_game)
	hud.load_pick_requested.connect(func(): load_game(Game.current_lot))
	hud.new_requested.connect(func(): show_title())
	hud.title_requested.connect(show_title)
	hud.ps1_toggled.connect(_set_ps1)
	hud.menu_requested.connect(func(): pause_menu.open())
	Game.pantry_requested.connect(hud.show_pantry)
	hud.buy_chosen.connect(buy.hold)
	hud.sell_pressed.connect(buy.sell_selected)
	hud.move_pressed.connect(buy.move_selected)
	hud.tool_chosen.connect(build.set_tool)
	hud.queue_cancel.connect(func(i):
		if Game.selected_sim:
			Game.selected_sim.cancel(i))
	Game.mode_changed.connect(_on_mode_changed)
	Game.hour_passed.connect(_on_hour)
	Game.hour_passed.connect(func(d, h): director.on_hour(d, h))
	Game.hour_passed.connect(func(d, h):
		quartiere.on_hour(d, h)
		quartiere.on_hour_visits(d, h))
	Game.hour_passed.connect(func(d, h): inquietudini.on_hour(d, h))
	newspaper = NewspaperUi.new()
	add_child(newspaper)
	Game.newspaper_read.connect(func(s): newspaper.open_for(s, director))
	Game.selected_sim_changed.connect(func(s):
		if s and s.visible:
			if Game.mode == "live" and s.lot and piani.view != s.lot.level:
				piani.set_view(s.lot.level)
			camera.focus_on(s.global_position))

	var thumbs := Thumbnails.new()
	add_child(thumbs)
	thumbs.ready_icon.connect(hud.set_icon)
	thumbs.render_all.call_deferred()

	lot.changed.connect(func(): lot.set_lamps(_lamps_on))
	show_title()


## Mostra "Crea la tua famiglia". La famiglia creata finisce tra quelle senza casa
## del quartiere, già scelta per il trasloco.
func open_create_family(cancellable: bool) -> void:
	if _cas:
		return
	Game.set_speed(0)
	_close_title()
	_cas = CreateFamily.new()
	_cas.cancellable = cancellable
	_cas.surname = Vicinato.random_surname()
	add_child(_cas)
	_cas.finished.connect(func(family):
		var sn: String = _cas.surname if _cas.surname.strip_edges() != "" else Vicinato.random_surname()
		_close_create_family()
		Vicinato.add_new_family(sn, family)
		show_title(Vicinato.index().bin.size() - 1))
	_cas.cancelled.connect(func():
		_close_create_family()
		show_title())


# --- menù principale e slot ---------------------------------------------------

## Il menù principale: il quartiere sull'isola. bin_sel: famiglia senza casa da
## proporre subito per il trasloco (appena creata).
func show_title(bin_sel: int = -1) -> void:
	_abort_dream()
	_close_create_family()
	pause_menu.hide_silently()
	hud.hide_game_over()
	_clear_sims()
	director.reset()
	quartiere.reset()
	car.reset()
	_silence_world()
	Game.reset()
	Game.current_lot = -1
	Game.current_surname = ""
	Game.set_speed(0)
	lot.build_starter_house()
	Vicinato.starter_data = {"lot": lot.serialize(), "piani": piani.serialize()}
	if title:
		title.queue_free()
	title = QuartiereMenu.new()
	title.open_bin_on_start = bin_sel >= 0
	title.select_bin_on_start = bin_sel
	add_child(title)
	title.play_requested.connect(func(i):
		_close_title()
		load_game(i))
	title.new_family_requested.connect(func(): open_create_family(true))
	title.move_in_requested.connect(func(b, i):
		_close_title()
		move_in(b, i))
	title.options_requested.connect(func(): pause_menu.open_from_title("options"))
	title.quit_requested.connect(func(): get_tree().quit())


## Trasloco: la famiglia senza casa n. b compra il lotto i e ci va a vivere.
func move_in(b: int, i: int) -> void:
	var bin: Array = Vicinato.index().bin
	if b < 0 or b >= bin.size() or not Vicinato.can_afford(bin[b], i):
		show_title()
		return
	var rec: Dictionary = bin[b]
	var l := Vicinato.lot(i)
	_close_title()
	_abort_dream()
	_clear_sims()
	Game.reset()
	car.reset()
	director.reset()
	quartiere.reset()
	hud.hide_game_over()
	Game.current_lot = i
	Game.current_surname = str(rec.surname)
	var kind := str(l.kind)
	var d := Vicinato.read_lot(i) if kind == "casa" else {}
	if not d.is_empty():
		lot.deserialize(d.get("lot", {}))
		piani.deserialize(d.get("piani", {}))
	elif kind == "iniziale":
		lot.build_starter_house()
		Cucina.add("spesa", Cucina.START_UNITS)
	else:
		lot.clear_all()
		lot.ensure_mailbox()
		lot.ensure_dumpster()
	Game.start_kind = "vuoto" if kind == "vuoto" else "casa"
	Game.money = int(rec.money) - int(l.price)
	Game.money_changed.emit(Game.money)
	meteo.reset()
	Game.init_neighbors()
	_add_island_neighbors([])
	var sims: Array = rec.get("sims", [])
	if not sims.is_empty():
		for sd in sims:
			var s := _spawn_sim(str(sd.name), Sim.decode_look(sd.get("look", {})), Lot.STOP_CELL)
			s.apply_saved(sd)
			s.at_work = false
			s.visible = true
			s.teleport(Lot.STOP_CELL + Vector2i(Game.sims.size() - 1, -1))
			SimLife.remember(s, "Ha traslocato in una nuova casa.", true)
	else:
		var fam: Array = rec.get("family", [])
		for k in mini(fam.size(), STARTS.size()):
			var c: Vector2i = STARTS[k] if lot.is_walkable(STARTS[k]) else Lot.STOP_CELL + Vector2i(k, -1)
			var s := _spawn_sim(str(fam[k].name), Sim.decode_look(fam[k].look), c)
			SimLife.remember(s, "Si è trasferito nella nuova casa." if kind != "vuoto" else "Ha comprato un terreno vuoto: tutto da costruire.", true)
			s.call_deferred("_life", 30.0)
	Game.family = Game.sims.map(func(x): return {"name": x.sim_name, "look": SimLook.to_save(x.look)})
	Game.family_changed.emit()
	bin.remove_at(b)
	Vicinato.save_index()
	inquietudini.refresh_street()
	Game.select_sim(Game.sims[0])
	_force_mode("live")
	save_game(i, true)
	Game.set_speed(1)
	Game.notify("La famiglia %s si trasferisce sull'isola: benvenuti! (%s spesi per la casa)" % [Game.current_surname, Game.format_money(int(l.price))])
	if kind == "vuoto":
		Game.notify("Lotto vuoto: costruisci la casa in modalità Costruisci e arredala in Compra (il tempo è fermo mentre costruisci).")
	get_tree().create_timer(1.5).timeout.connect(func(): Consigli.show("inizio"))


func _close_title() -> void:
	if title:
		title.queue_free()
		title = null


## Per i test: chiude menù e creazione famiglia e avvia una partita.
func dismiss_menus() -> void:
	_close_title()
	_close_create_family()
	if Game.sims.is_empty():
		new_game()


## Mostra la scelta dello slot; cb riceve il numero dello slot.
func pick_slot(mode: String, cb: Callable) -> void:
	if _picker:
		_picker.queue_free()
	_picker = SlotPicker.new()
	_picker.mode = mode
	add_child(_picker)
	_picker.chosen.connect(func(slot):
		_picker.queue_free()
		_picker = null
		cb.call(slot))
	_picker.cancelled.connect(func():
		_picker.queue_free()
		_picker = null)


## Esce dalla partita (verso il quartiere o chiudendo il gioco), salvando se richiesto.
func _leave_game(save_first: bool, then: Callable) -> void:
	if save_first and not Game.sims.is_empty():
		save_game(-1, true)
	then.call()


func _close_create_family() -> void:
	if _cas:
		_cas.queue_free()
		_cas = null


static func default_family() -> Array:
	var a := SimLook.default_look("uomo")
	var b := SimLook.default_look("donna")
	b.skin = Color(SimLook.SKINS[2])
	b.hair = Color(SimLook.HAIRS[5])
	return [{"name": "Gino", "look": a}, {"name": "Lucia", "look": b}]


func new_game(family: Array = []) -> void:
	_abort_dream()
	if family.is_empty():
		family = default_family()
	Game.current_slot = 0
	Game.current_lot = -1
	Game.current_surname = ""
	_clear_sims()
	Game.reset()
	car.reset()
	director.reset()
	quartiere.reset()
	hud.hide_game_over()
	Game.init_neighbors()
	piani.clear()
	if Game.start_kind == "vuoto":
		# lotto vuoto: solo la cassetta della posta, e più soldi per costruire
		lot.clear_all()
		lot.ensure_mailbox()
		lot.ensure_dumpster()
		Game.money = Game.EMPTY_LOT_MONEY
		Game.money_changed.emit(Game.money)
	else:
		lot.build_starter_house()
	Cucina.add("spesa", Cucina.START_UNITS)
	meteo.reset()
	for i in mini(family.size(), STARTS.size()):
		var c: Vector2i = STARTS[i] if lot.is_walkable(STARTS[i]) else Lot.STOP_CELL + Vector2i(i, -1)
		var s := _spawn_sim(str(family[i].name), family[i].look, c)
		SimLife.remember(s, "Si è trasferito nella nuova casa." if Game.start_kind == "casa" else "Ha comprato un terreno vuoto: tutto da costruire.", true)
		s.call_deferred("_life", 30.0)
	Game.family = Game.sims.map(func(x): return {"name": x.sim_name, "look": SimLook.to_save(x.look)})
	Game.family_changed.emit()
	inquietudini.refresh_street()
	Game.select_sim(Game.sims[0])
	_force_mode("live")
	if Game.start_kind == "vuoto":
		Game.notify("Lotto vuoto: costruisci la casa in modalità Costruisci e arredala in Compra (il tempo è fermo mentre costruisci).")
	else:
		Game.notify("Benvenuto! Clicca sugli oggetti per dare ordini ai tuoi Sim.")
	get_tree().create_timer(1.5).timeout.connect(func(): Consigli.show("inizio"))


func save_game(lot_i: int = -1, quiet: bool = false) -> void:
	var jobs := {}
	for s in Game.sims:
		if not s.npc and not s.is_fake and not s.job.is_empty():
			jobs[s.sim_name] = s.job_title()
	var data := {
		"money": Game.money, "minutes": Game.minutes, "free_will": Game.free_will,
		"lot": lot.serialize(), "piani": piani.serialize(), "sims": Game.sims.map(func(s): return s.serialize()),
		"selected": maxi(0, Game.sims.find(Game.selected_sim)),
		"horror": director.serialize(),
		"mail": Game.mail_waiting, "bills": Game.bills.duplicate(true), "neighbors": Game.neighbors.filter(func(e): return not e.has("lot")).duplicate(true),
		"pantry": Game.pantry.duplicate(true), "deliveries": Game.deliveries.duplicate(),
		"family": Game.family.duplicate(true), "departed": Game.departed.duplicate(), "departed_day": Game.departed_day.duplicate(), "emergency": Game.emergency_done, "deep_thefts": Game.deep_thefts, "services": Game.services.duplicate(true), "meteo": meteo.serialize(),
		"friends_q": Game.neighbors.filter(func(e): return e.has("lot")).map(func(e): return {"name": e.name, "lot": e.lot, "friend": e.friend, "met": e.get("met", false), "phone": e.get("phone", false)}),
		"riepilogo": {"valore_mobili": lot.furniture_value(), "valore_casa": house_value(), "evento": director.active != null, "dread": director.dread, "lavori": jobs},
	}
	if Game.write_save(data, lot_i) and not quiet:
		Game.notify("Partita salvata.")


## Quanto vale la casa: mobili, muri, porte, finestre, pavimenti e il terreno.
func house_value() -> int:
	var v := Vicinato.EMPTY_PRICE + lot.furniture_value() + lot.floors.size() * 10
	for k in lot.walls:
		match str(lot.walls[k].get("type", "wall")):
			"door":
				v += Catalog.DOOR_PRICE
			"window":
				v += Catalog.WINDOW_PRICE
			_:
				v += Catalog.WALL_PRICE
	return v


func load_game(lot_i: int = -1) -> void:
	var d := Game.read_save(lot_i)
	if d.is_empty():
		Game.notify("Nessun salvataggio trovato.")
		return
	_abort_dream()
	_clear_sims()
	Game.reset()
	car.reset()
	director.reset()
	quartiere.reset()
	hud.hide_game_over()
	Game.money = int(d.get("money", Game.START_MONEY))
	Game.minutes = float(d.get("minutes", Game.START_MINUTES))
	Game.free_will = bool(d.get("free_will", true))
	Game.mail_waiting = bool(d.get("mail", false))
	Game.bills = d.get("bills", [])
	Game.neighbors = d.get("neighbors", [])
	for e in Game.neighbors:
		if e.get("met", false) and float(e.get("friend", 0.0)) >= 5.0:
			e.phone = true   # salvataggi vecchi: chi si conosce è in rubrica
	Game.pantry = d.get("pantry", [])
	Game.deliveries = d.get("deliveries", [])
	Game.family = d.get("family", [])
	Game.departed = d.get("departed", [])
	Game.departed_day = d.get("departed_day", {})
	Game.emergency_done = bool(d.get("emergency", false))
	Game.deep_thefts = int(d.get("deep_thefts", 0))
	Game.services = d.get("services", {})
	meteo.deserialize(d.get("meteo", {}))
	if Game.neighbors.is_empty():
		Game.init_neighbors()
	_add_island_neighbors(d.get("friends_q", []))
	Game.money_changed.emit(Game.money)
	lot.deserialize(d.get("lot", {}))
	piani.deserialize(d.get("piani", {}))
	for sd in d.get("sims", []):
		var s := _spawn_sim(str(sd.name), Sim.decode_look(sd.get("look", {})), Lot.STOP_CELL)
		s.apply_saved(sd)
	if Game.sims.is_empty():
		new_game()
		return
	director.deserialize(d.get("horror", {}))
	if Game.current_lot >= 0 and bool(Vicinato.lot(Game.current_lot).get("dead", false)):
		Vicinato.lot(Game.current_lot).dead = false     # ricaricata prima della fine
		Vicinato.save_index()
	var sel := int(d.get("selected", 0))
	Game.select_sim(Game.sims[clampi(sel, 0, Game.sims.size() - 1)])
	if Game.family.is_empty():
		Game.family = Game.sims.filter(func(x): return not x.npc and not x.is_fake).map(func(x): return {"name": x.sim_name, "look": SimLook.to_save(x.look)})
	Game.family_changed.emit()
	inquietudini.refresh_street()
	inquietudini.on_load()
	if Game.sims.any(func(s): return s.at_work and s.away_until < 0.0):
		var h := Game.hour_f()
		if h >= 17.0 or h < 8.0:
			car.evening()
	_force_mode("live")
	Game.set_speed(1)
	Game.notify("Bentornati a casa %s." % Game.current_surname if Game.current_surname != "" else "Partita caricata.")


## Le altre famiglie dell'isola diventano vicini, con l'amicizia che si era fatta.
func _add_island_neighbors(saved: Array) -> void:
	Game.neighbors = Game.neighbors.filter(func(e): return not e.has("lot"))
	for q in Vicinato.neighbor_entries(Game.current_lot):
		if Game.neighbors.any(func(e): return e.name == q.name):
			continue
		var e := {"name": q.name, "seed": hash(q.name), "friend": 0.0, "works": randf() < 0.5, "met": false, "look": q.look, "lot": q.lot, "surname": q.surname}
		for sv in saved:
			if str(sv.get("name", "")) == q.name and int(sv.get("lot", -1)) == int(q.lot):
				e.friend = float(sv.get("friend", 0.0))
				e.met = bool(sv.get("met", false))
				e.phone = bool(sv.get("phone", false))
		Game.neighbors.append(e)


func _spawn_sim(n: String, look: Dictionary, c: Vector2i) -> Sim:
	var s := Sim.new()
	s.name = n
	lot.add_child(s)   # i Sim stanno nel loro piano (al piano terra, il lotto)
	s.setup(n, look, lot, c)
	Game.sims.append(s)
	return s


func _clear_sims() -> void:
	for s in Game.sims:
		s.queue_free()
	Game.sims.clear()


## Ferma ogni suono del mondo di gioco (voci, eventi, effetti).
func _silence_world() -> void:
	for p in find_children("*", "AudioStreamPlayer3D", true, false):
		(p as AudioStreamPlayer3D).stop()
	Audio.stop_all_sfx()
	director.audio.intensity = 0.0
	if director.active:
		director.active.set_process(false)


func _on_sim_removed(s) -> void:
	if s.npc:
		return
	if Game.selected_sim == s:
		Game.select_sim(Game.sims[0] if not Game.sims.is_empty() else null)
	var real := Game.sims.filter(func(x): return not x.is_fake)
	if real.is_empty():
		Game.set_speed(0)
		# sul quartiere la casa diventa "disabitata" (il salvataggio resta: si può ricaricare)
		if Game.current_lot >= 0:
			var l := Vicinato.lot(Game.current_lot)
			l.dead = true
			l.event = false
			Vicinato.save_index()
		Game.game_over = true
		_silence_world()
		if Game.sims.is_empty():
			hud.show_game_over("La famiglia non c'è più.", "Nella casa vuota, la TV si accende da sola.")
		else:
			hud.show_game_over("Sono rimasti solo loro.", "Hanno le facce giuste. Non hanno l'ombra.")


# --- ciclo di gioco ----------------------------------------------------------

func _process(delta: float) -> void:
	Game.auto_ultra = _everyone_resting()
	if not Game.auto_ultra:
		Game.ultra_off = false   # la prossima volta riparte da sola
	var dm := Game.game_delta(delta)
	if dm > 0.0:
		_simulate(dm)
	if Game.mode == "buy" or (Game.mode == "build" and modes.build.tool in ["plant", "stairs"]):
		modes.buy.process_hold(delta)
	_update_daylight()
	_update_hover(delta)
	var cd := camera.cam.global_position - camera.target
	piani.active_lot().update_cutaway(Vector2(cd.x, cd.z))
	_hud_timer -= delta
	if _hud_timer <= 0.0:
		_hud_timer = 0.12
		hud.event_title = director.active.title if director.active and not director.active.over else ""
		hud.refresh()


# --- il sogno del magazzino ----------------------------------------------------

var dream: Sogno
var _dream_sim: Sim
var _dream_speed := 1


## Il Sim sogna il magazzino: il mondo si ferma e si gioca in prima persona.
func start_dream(s: Sim, variant: String = "") -> bool:
	if dream or s == null or not is_instance_valid(s) or s.dead or title or _cas:
		return false
	_dream_sim = s
	_dream_speed = maxi(Game.speed, 1)
	Game.set_speed(0)
	Game.dreaming = true
	hud.visible = false
	camera.process_mode = Node.PROCESS_MODE_DISABLED
	camera.post.visible = false
	get_viewport().disable_3d = true
	Audio.stop_music(0.5)
	dream = Sogno.new()
	dream.setup(self, s, variant)
	dream.finished.connect(_end_dream)
	add_child(dream)
	return true


func _restore_after_dream() -> void:
	Game.dreaming = false
	hud.visible = true
	camera.process_mode = Node.PROCESS_MODE_INHERIT
	camera.post.visible = Ps1.enabled
	get_viewport().disable_3d = false
	Input.mouse_mode = Input.MOUSE_MODE_VISIBLE


func _end_dream(survived: bool) -> void:
	var s := _dream_sim
	var kills := dream.kills
	dream.queue_free()
	dream = null
	_restore_after_dream()
	Game.set_speed(_dream_speed)
	var inc = Game.director.module("incubo") if Game.director else null
	if inc:
		inc.on_dream_end(s, survived, kills)


func _abort_dream() -> void:
	if dream:
		dream.abort()
		dream = null
		_restore_after_dream()


## Come in The Sims: se tutti dormono o sono fuori casa il tempo corre in ultra.
## Mai durante un evento paranormale.
func _everyone_resting() -> bool:
	if Game.sims.is_empty() or director.active or title or _cas:
		return false
	for s in Game.sims:
		if s.at_work:
			continue
		if not s.is_sleeping():
			return false
	return true


func _set_ps1(on: bool) -> void:
	camera.set_ps1(on)
	hud.set_ps1_button(on)
	Game.save_setting("grafica", "ps1", on)


## Fa avanzare la simulazione a passi piccoli (stabile anche alle velocità alte).
func _simulate(dm: float) -> void:
	var left := dm
	while left > 0.0:
		var step := minf(left, 0.5)
		Game.advance(step)
		car.tick(step)
		director.tick(step)
		quartiere.tick(step)
		_food_t += step
		if _food_t >= 10.0:
			_food_t = 0.0
			if Cucina.age():
				Game.notify("Qualcosa nel frigo è andato a male. Si sente l'odore da qui.")
			Cucina.refresh_stink(lot)
			Cucina.tick_deliveries()
			CucinaStato.tick(lot, 10.0)
			Giardino.tick(lot, 10.0)
			meteo.tick(10.0)
		for s in Game.sims.duplicate():
			s.tick(step)
		left -= step


## Salta avanti nel tempo simulando tutto ciò che succede nel frattempo (console).
func fast_forward(minutes: float) -> void:
	_simulate(minutes)


func _quit(save_first: bool) -> void:
	if save_first and not Game.sims.is_empty():
		save_game()
	get_tree().quit()


func _unhandled_input(event: InputEvent) -> void:
	if _cas or title or _picker:
		return
	if event.is_action_pressed("console"):
		console.toggle()
		get_viewport().set_input_as_handled()
		return
	if console.is_open() or pause_menu.visible:
		return
	if event.is_action_pressed("toggle_ps1"):
		_set_ps1(not Ps1.enabled)
	elif event.is_action_pressed("toggle_pause"):
		Game.user_speed(0 if Game.speed > 0 else 1)
	elif event.is_action_pressed("speed_1"):
		Game.user_speed(1)
	elif event.is_action_pressed("speed_2"):
		Game.user_speed(2)
	elif event.is_action_pressed("speed_3"):
		Game.user_speed(3)
	elif event.is_action_pressed("mode_live"):
		Game.set_mode("live")
	elif event.is_action_pressed("mode_buy"):
		Game.set_mode("buy")
	elif event.is_action_pressed("mode_build"):
		Game.set_mode("build")
	elif event.is_action_pressed("toggle_walls"):
		_cycle_walls()
	elif event is InputEventKey and event.pressed and not event.echo and event.keycode in [KEY_PAGEUP, KEY_PAGEDOWN]:
		piani.step_view(1 if event.keycode == KEY_PAGEUP else -1)
	elif event.is_action_pressed("quick_save"):
		save_game()
	elif event.is_action_pressed("quick_load"):
		load_game(Game.current_lot)
	elif modes.has(Game.mode) and modes[Game.mode].handle_input(event):
		pass
	elif event.is_action_pressed("menu"):
		if hud._pie.visible:
			hud.close_pie()
		else:
			pause_menu.open()
	else:
		return
	get_viewport().set_input_as_handled()


func _notification(what: int) -> void:
	if what == NOTIFICATION_WM_CLOSE_REQUEST:
		if _cas or title or Game.sims.is_empty():
			get_tree().quit()
		else:
			pause_menu.open_page("quit")


func _on_mode_changed(m: String) -> void:
	if m == "live":
		history.clear()
	if title == null and _cas == null:
		Audio.mode_music(m, 1.8)
	for k in modes:
		if k != m:
			modes[k].exit()
	modes[m].enter()


func _force_mode(m: String) -> void:
	Game.mode = m
	Game.mode_changed.emit(m)


const WALL_MODES := ["cut", "up", "down"]


func _cycle_walls() -> void:
	_set_walls(WALL_MODES[(WALL_MODES.find(piani.wall_mode) + 1) % WALL_MODES.size()])


func _set_walls(m: String) -> void:
	piani.wall_mode = m
	piani.active_lot().set_wall_mode(m)
	hud.set_walls_button(m)


## Cambio del piano guardato: telecamera, modalità e interfaccia seguono.
func _on_view_changed(v: int) -> void:
	var act := piani.active_lot()
	camera.set_floor(mini(v, Piani.MAX_LEVEL) * Lot.LEVEL_H)
	if modes.has("buy"):
		modes.buy.cancel()
		modes.buy.lot = act
		modes.live.lot = act
		modes.build.set_lot(act)
		history.lot = act
	hud.set_floor_label(piani.view_label(), v)


func _on_hour(day: int, hour: int) -> void:
	var weekday := day % 7 < 5
	Servizi.on_hour(lot, day, hour)
	if hour == 22:
		Consigli.show("notte")
	if Game.money < 200 and not Game.sims.is_empty():
		Consigli.show("soldi")
	var sel: Sim = Game.selected_sim
	if sel and is_instance_valid(sel) and not sel.dead and sel.needs.values().any(func(v): return float(v) < 20.0):
		Consigli.show("bisogno")
	if hour == 8 and weekday:
		car.morning()
	if hour == 17:
		car.evening()
	if hour == 10 and day % 3 == 2:
		var amount := 50 + int(lot.furniture_value() * 0.015) + lot.walls.size()
		Game.charge(amount)
		Game.notify("Sono arrivate le bollette: %s addebitati." % Game.format_money(amount))


# --- ambiente e luce del giorno ----------------------------------------------

func _build_environment() -> void:
	var we := WorldEnvironment.new()
	env = Environment.new()
	env.background_mode = Environment.BG_SKY
	var sky := Sky.new()
	sky_mat = ProceduralSkyMaterial.new()
	sky.sky_material = sky_mat
	env.sky = sky
	env.ambient_light_source = Environment.AMBIENT_SOURCE_SKY
	env.ambient_light_energy = 0.6
	env.tonemap_mode = Environment.TONE_MAPPER_FILMIC
	env.ssao_enabled = true
	env.ssao_radius = 0.6
	env.tonemap_exposure = 0.95
	env.glow_enabled = false
	env.fog_enabled = true
	env.fog_light_color = Color("#0d1222")
	env.fog_density = 0.0
	env.adjustment_enabled = true
	we.environment = env
	add_child(we)
	sun = DirectionalLight3D.new()
	sun.shadow_enabled = true
	sun.directional_shadow_max_distance = 60.0
	# due sole suddivisioni, sfumate: niente ombre che "saltano" con lo zoom
	sun.directional_shadow_mode = DirectionalLight3D.SHADOW_PARALLEL_2_SPLITS
	sun.directional_shadow_blend_splits = true
	sun.shadow_normal_bias = 1.6
	sun.shadow_bias = 0.06
	add_child(sun)


## Oggetto sotto il mouse: contorno sottile (in Vivi e in Compra).
var _hovered: Furniture
var _hover_t := 0.0


func _update_hover(delta: float) -> void:
	_hover_t += delta
	if _hover_t < 0.05:
		return
	_hover_t = 0.0
	var f: Furniture = null
	if (Game.mode == "live" or (Game.mode == "buy" and modes.buy.holding_id == "")) and not pause_menu.visible:
		var hit := camera.pick(get_viewport().get_mouse_position(), Furniture.LAYER_FURNITURE)
		if not hit.is_empty() and hit.collider.get_parent() is Furniture:
			f = hit.collider.get_parent()
	if f != _hovered:
		if is_instance_valid(_hovered):
			_hovered.set_hover(false)
		_hovered = f
		if f:
			f.set_hover(true)


func _update_daylight() -> void:
	var preview := Game.day_light and Game.mode in ["buy", "build"]
	var h := 13.0 if preview else (0.5 if director.forced_night else Game.hour_f())
	# elevazione del sole: alba e tramonto cambiano con la stagione
	var sun_t: Array = Meteo.sun_times()
	var rise: float = sun_t[0]
	var sett: float = sun_t[1]
	var t := clampf((h - rise) / (sett - rise), 0.0, 1.0)
	var day_amt := sin(t * PI)
	var is_day := h > rise and h < sett
	var wf: float = 1.0 if preview else meteo.light_factor()
	sun.rotation = Vector3(-deg_to_rad(8.0 + 62.0 * day_amt), deg_to_rad(-40.0 + 80.0 * t), 0)
	var warm := Color("#ffb070").lerp(Color("#fff4e0"), clampf(day_amt * 1.6, 0.0, 1.0))
	sun.light_color = warm if is_day else Color("#7088d0")
	sun.light_energy = ((0.2 + 0.85 * day_amt) * wf if is_day else 0.07) + (0.0 if preview else meteo.flash * 2.5)
	var night := 0.0 if is_day else 1.0
	if is_day:
		night = clampf(1.0 - day_amt * 3.0, 0.0, 1.0) * 0.6
	if wf < 1.0:
		night = maxf(night, (1.0 - wf) * 0.6)
	sky_mat.sky_top_color = Color("#3d79c7").lerp(Color("#7d8794"), (1.0 - wf) * 1.5 if is_day else 0.0).lerp(Color("#0b1433"), night)
	sky_mat.sky_horizon_color = Color("#b9d6f0").lerp(Color("#24305a"), night)
	sky_mat.ground_horizon_color = sky_mat.sky_horizon_color
	sky_mat.ground_bottom_color = Color("#3b4a2c").lerp(Color("#0d1220"), night)
	env.ambient_light_energy = lerpf(0.6, 0.18, night)
	var lamps := h >= sett - 1.5 or h < rise + 1.0 or (wf < 0.6 and is_day and h > 16.0)
	if director.is_blackout():
		lot.set_lamps(randf() < 0.25)
		_lamps_dirty = true
	elif lamps != _lamps_on or _lamps_dirty:
		_lamps_on = lamps
		_lamps_dirty = false
		lot.set_lamps(lamps)
	env.fog_density = 0.0 if preview else maxf(director.fog_density(), meteo.fog())
	env.adjustment_saturation = 1.0 if preview else director.saturation()
	if director.forced_night and not preview:
		sky_mat.sky_top_color = Color("#05060c")
		sky_mat.sky_horizon_color = Color("#1a0d14")
		env.ambient_light_energy = 0.22
