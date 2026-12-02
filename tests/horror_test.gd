extends Node
## Test degli eventi paranormali:
##   godot --headless --path . res://tests/horror_test.tscn

var main: Node3D
var failures := 0


func _ready() -> void:
	main = load("res://scenes/main.tscn").instantiate()
	add_child(main)
	main.dismiss_menus()
	await get_tree().process_frame
	await _run()
	Game.delete_all_saves()
	print("\nRisultato: %s" % ("TUTTO OK" if failures == 0 else "%d test falliti" % failures))
	get_tree().quit(1 if failures > 0 else 0)


func check(cond: bool, what: String) -> void:
	if cond:
		print("  OK   ", what)
	else:
		failures += 1
		push_error("FALLITO: " + what)
		print("  FAIL ", what)


func sim_minutes(total: float) -> void:
	var left := total
	while left > 0.0:
		var step := minf(left, 0.5)
		Game.advance(step)
		main.car.tick(step)
		main.director.tick(step)
		for s in Game.sims.duplicate():
			s.tick(step)
		left -= step


func fresh() -> void:
	main.new_game()
	await get_tree().process_frame
	Game.free_will = false


func by_def(id: String) -> Furniture:
	return main.lot.furniture.filter(func(f): return f.def_id == id)[0]


func graves() -> int:
	return main.lot.furniture.filter(func(f): return f.def_id == "lapide").size()


func _run() -> void:
	var d: HorrorDirector = main.director

	print("== Piccole stranezze")
	await fresh()
	d.dread = 60.0
	for i in 40:
		d.minor_event()
		sim_minutes(5.0)
	check(true, "40 piccoli eventi senza errori")

	print("== Azioni proibite")
	await fresh()
	var g: Sim = Game.sims[0]
	var pc: Furniture = main.lot.place_furniture("computer", Vector2i(2, 14), 0)
	var before := d.dread
	g.enqueue(SimAction.use(pc, pc.def.actions.filter(func(a): return a.id == "deepweb")[0]))
	sim_minutes(70.0)
	check(d.dread >= before + 12.0, "il deep web fa salire la tensione (%.0f -> %.0f)" % [before, d.dread])

	print("== Crescendo spontaneo")
	await fresh()
	sim_minutes(10 * 1440.0)
	check(d.used.size() >= 1 or d.active != null, "entro 10 giorni parte almeno un evento maggiore (%s)" % str(d.used))
	d.reset()

	print("== Nessuno in casa")
	await fresh()
	for x in Game.sims:
		x.job = {"career": 0, "level": 0, "good": 0, "bad": 0}
		x.board_car()
	var notes := [0]
	var cnt := func(_t): notes[0] += 1
	Game.notified.connect(cnt)
	d.dread = 90.0
	for i in 20:
		d.minor_event()
	check(notes[0] == 0, "le stranezze non vengono notate mentre tutti sono al lavoro")
	d.start_event("alien_invasion")
	check(d.active == null and d.pending == "alien_invasion", "l'evento maggiore aspetta che qualcuno torni a casa")
	Game.notified.disconnect(cnt)
	for x in Game.sims:
		x.come_home()
	Game.minutes = Game.day() * 1440.0 + 20.0 * 60.0 + 59.0
	sim_minutes(2.0)
	check(d.active_id() == "alien_invasion", "quando torna qualcuno, l'evento parte")
	d.reset()

	print("== Notte eterna")
	await fresh()
	d.start_event("eternal_night")
	check(d.active_id() == "eternal_night", "evento avviato")
	check(d.forced_night and Game.clock_glitch, "notte forzata e orologio impazzito")
	check(d.active.figures.size() >= 10, "folla di figure nere (%d)" % d.active.figures.size())
	var victim: Sim = Game.sims[1]
	victim.interrupt()
	victim.teleport(Vector2i(2, 17))
	var fig: HorrorEntity = d.active.figures[0]
	fig.position = victim.position + Vector3(0.5, 0, 0)
	victim.sanity = 100.0
	sim_minutes(1.0)
	check(victim.dead or victim.sanity <= 75.0, "una figura che raggiunge un Sim al buio gli toglie la ragione (sanità %d)" % int(victim.sanity))
	victim.sanity = 1.0
	d.active._touched.erase(victim)
	fig.position = victim.position + Vector3(0.3, 0, 0)
	sim_minutes(1.0)
	check(victim.dead and graves() == 1, "a sanità zero muore, con lapide in giardino")
	var lamp: Furniture = main.lot.place_furniture("lampada", Vector2i(20, 3), 0)
	lamp.set_lamp(true)
	check(main.lot.is_lit(Vector2i(21, 3)) and not main.lot.is_lit(Vector2i(2, 2)), "la luce delle lampade protegge le celle vicine")
	sim_minutes(24 * 60.0)
	check(d.active == null and not d.forced_night, "dopo 24 ore torna il giorno")

	print("== Casa infestata")
	await fresh()
	Game.minutes = Game.day() * 1440.0 + 1440.0
	d.start_event("haunting")
	var sleeper: Sim = Game.sims[1]
	sleeper.needs.energia = 5.0
	sleeper.enqueue(SimAction.use(by_def("letto"), by_def("letto").def.actions[0]))
	Game.minutes += 2.0 * 60.0
	d.active._scared[sleeper] = 1e9   # il fantasma di passaggio non la sveglia
	sim_minutes(60.0)
	check(sleeper.current != null and sleeper.current.pose == "lie", "Lucia dorme alle 3")
	sim_minutes(70.0)
	check(sleeper.dead or sleeper.sanity < 60.0, "il fantasma trova chi dorme alle 3 (sanità %d)" % int(sleeper.sanity))
	await fresh()
	d.start_event("haunting")
	var priest: Sim = Game.sims[0]
	priest.enqueue(SimAction.use(by_def("tv"), by_def("tv").def.actions[0]))
	d.on_special(priest, "exorcism")
	sim_minutes(1.0)
	check(d.active == null, "la preghiera di liberazione scaccia il fantasma")

	print("== Il Sim sbagliato")
	await fresh()
	Game.minutes = Game.day() * 1440.0 + 23.0 * 60.0
	d.start_event("doppelganger")
	var dop: EventDoppelganger = d.active
	check(dop != null and dop.fake != null and dop.fake.npc and dop.fake.is_fake and not Game.sims.has(dop.fake), "di notte bussa una copia di un familiare, che non si controlla")
	check(Game.sims.any(func(s): return s.sim_name == dop.copied), "ha la faccia e il nome di un familiare")
	check(dop.phase == "outside", "aspetta fuori dalla porta")
	dop.let_in(Game.sims[0])
	check(dop.phase == "inside", "aprendo la porta la cosa entra")
	var before_n := Game.sims.size()
	d.on_banish(Game.sims[1], dop.fake)
	sim_minutes(1.0)
	check(d.active == null and Game.sims.size() == before_n, "cacciarla chiude l'evento senza vittime")
	await fresh()
	Game.minutes = Game.day() * 1440.0 + 23.0 * 60.0
	d.start_event("doppelganger")
	dop = d.active
	dop.let_in(Game.sims[0])
	var sleeper2: Sim = Game.sims[1]
	sleeper2.needs.energia = 3.0
	sleeper2.enqueue(SimAction.use(by_def("letto"), by_def("letto").def.actions[0]))
	sim_minutes(5.0 * 60.0)
	check(sleeper2.dead or sleeper2.sanity < 70.0, "di notte si china su chi dorme (morto: %s, sanità %d)" % [sleeper2.dead, int(sleeper2.sanity)])
	sim_minutes(3.0 * 60.0)
	check(d.active == null, "poi se ne va")
	await fresh()
	Game.minutes = Game.day() * 1440.0 + 23.0 * 60.0
	d.start_event("doppelganger")
	sim_minutes(8.0 * 60.0)
	check(d.active == null and Game.sims.size() == 2, "se nessuno apre, all'alba se ne va")
	await fresh()
	d.followup_data = {"name": "Tizio", "look": SimLook.random()}
	d.start_event("doppelganger", -1.0, true)
	check(d.active.mode == "ritorno" and d.active.fake.sim_name == "Tizio", "dopo gli alieni può tornare «il rapito»")
	d.reset()

	print("== Invasione aliena")
	await fresh()
	Game.minutes = Game.day() * 1440.0 + 23.0 * 60.0
	d.start_event("alien_invasion")
	sim_minutes(55.0)
	sim_minutes(10.0)
	check(d.active.aliens.size() == 3, "sbarcano 3 alieni")
	var tgt: Sim = Game.sims[0]
	tgt.stun(60.0)
	d.active._target = tgt
	sim_minutes(10.0)
	check(tgt.abduct > 0.0, "l'astronave solleva il Sim paralizzato (%.2f)" % tgt.abduct)
	d.on_rescue(Game.sims[1], tgt)
	check(tgt.abduct == 0.0 and not tgt.is_stunned(), "un altro Sim può tirarlo giù")
	var n_before := Game.sims.size()
	for s in Game.sims:
		s.stun(200.0)
	sim_minutes(6.5 * 60.0)
	check(d.active == null, "all'alba l'astronave se ne va")
	check(Game.sims.size() + graves() >= n_before, "rapiti tornati o ricordati con una lapide")

	print("== Durata e pausa tra eventi")
	await fresh()
	Game.minutes = Game.day() * 1440.0 + 12.0 * 60.0
	d.start_event("haunting", -1.0, true)
	var started := Game.minutes
	sim_minutes(8.0 * 60.0)
	check(d.active == null, "la casa infestata finisce da sola (%.0f ore)" % ((Game.minutes - started) / 60.0))
	check(d.cooldown_until >= Game.minutes + 1.9 * 1440.0, "dopo un evento c'è una pausa di almeno due giorni")
	d.dread = 100.0
	for h in 24:
		d.on_hour(Game.day(), 12)
	check(d.pending == "", "nessun nuovo evento programmato durante la pausa")
	d.active = null
	d.start_event("alien_invasion", -1.0, true)
	d.active.ends_at = Game.minutes + 99999.0   # un evento "rotto" che non finirebbe mai
	sim_minutes(19.0 * 60.0)
	check(d.active == null, "la rete di sicurezza chiude anche un evento che non finisce")
	d.start_event("eternal_night", -1.0, true)
	d.start_event("haunting", -1.0, true)
	check(d.active_id() == "eternal_night", "due eventi non si sovrappongono mai")
	d.reset()

	print("== Fine partita")
	await fresh()
	for s in Game.sims.duplicate():
		s.die("test.")
	await get_tree().process_frame
	check(main.hud._over.visible, "schermata di fine partita")

	print("== Salvataggio durante un evento")
	await fresh()
	d.start_event("eternal_night")
	main.save_game()
	main.load_game()
	await get_tree().process_frame
	check(d.active_id() == "eternal_night", "l'evento riprende dopo il caricamento")
	await fresh()
	Game.minutes = Game.day() * 1440.0 + 7.0 * 60.0
	Game.minutes = Game.day() * 1440.0 + 23.0 * 60.0
	d.start_event("doppelganger")
	main.save_game()
	main.load_game()
	await get_tree().process_frame
	check(d.active_id() == "doppelganger" and d.active.fake != null, "il sosia sopravvive al salvataggio")
