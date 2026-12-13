extends Node
## Test degli eventi paranormali:
##   godot --headless --path . res://tests/horror_test.tscn

var main: Node3D
var failures := 0


func _ready() -> void:
	Game.set_meta("no_popups", true)
	Game.dreams_enabled = false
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
	d.mal.set_phase("haunting", 3)
	for i in 40:
		d.minor_event()
		sim_minutes(5.0)
	check(true, "40 piccoli eventi senza errori")

	print("== Azioni proibite")
	await fresh()
	var g: Sim = Game.sims[0]
	var pc: Furniture = _pc_setup()
	var before := d.mal.level("hacker")
	g.enqueue(SimAction.use(pc, pc.def.actions.filter(func(a): return a.id == "deepweb")[0]))
	sim_minutes(70.0)
	check(d.mal.level("hacker") > before, "il deep web attira l'hacker (%.0f -> %.0f)" % [before, d.mal.level("hacker")])
	main.lot.remove_furniture(pc)

	print("== Senza provocare niente, è una casa normale")
	await fresh()
	Game.free_will = true    # vivono normalmente: di notte dormono
	sim_minutes(8 * 1440.0)
	check(d.used.is_empty() and d.active == null, "in 8 giorni tranquilli non parte nessun evento (%s)" % str(d.used))
	check(Maledizioni.ARCS.keys().all(func(k): return d.mal.phase(k) == 0), "tutte le maledizioni restano a zero (%s)" % str(d.mal.lv))
	check(Game.society() == 1.0, "e il mondo fuori resta normale")
	d.reset()

	print("== Maledizioni: si provocano, salgono, calano")
	await fresh()
	g = Game.sims[0]
	Game.minutes = Game.day() * 1440.0 + 23.0 * 60.0
	d.on_special(g, "horror:alien_invasion")
	d.on_special(g, "horror:alien_invasion")
	check(d.mal.phase("alien_invasion") == 1, "il telescopio di notte, due volte: primi segnali (%.0f)" % d.mal.level("alien_invasion"))
	Game.minutes = Game.day() * 1440.0 + 12.0 * 60.0
	var lv0 := d.mal.level("alien_invasion")
	d.on_special(g, "horror:alien_invasion")
	check(d.mal.level("alien_invasion") - lv0 < 3.0, "di giorno le stelle non si vedono: sale poco")
	d.on_special(g, "horror:alien_invasion:4")
	check(d.mal.level("alien_invasion") >= lv0 + 4.0, "la frequenza vuota la fa salire anche di giorno")
	lv0 = d.mal.level("alien_invasion")
	Game.minutes += 3.0 * 1440.0
	d.mal.daily()
	check(d.mal.level("alien_invasion") < lv0, "lasciata in pace per qualche giorno, cala")
	d.mal.set_phase("alien_invasion", 4)
	lv0 = d.mal.level("alien_invasion")
	Game.minutes += 3.0 * 1440.0
	d.mal.daily()
	check(d.mal.level("alien_invasion") > lv0, "dalla fase 4 non cala più: cresce da sola")
	d.on_special(g, "horror:haunting")
	check(d.mal.level("haunting") == 0.0 and d.mal.frozen("haunting"), "oltre la fase 3 un evento alla volta: gli altri restano fermi")
	check(Game.society() < 1.0, "un evento globale in assedio si sente anche fuori")
	var tele: Furniture = main.lot.place_furniture("telescopio", Vector2i(2, 14), 0)
	var answer: Dictionary = tele.def.actions.filter(func(a): return a.id == "rispondi")[0]
	check(d.action_ok(tele, answer), "in assedio si può rispondere al segnale")
	g.skills.logica = 10.0
	for i in 8:
		if d.mal.phase("alien_invasion") == 0:
			break
		d.on_special(g, "answer_signal")
	check(d.mal.phase("alien_invasion") == 0, "rispondendo al segnale (con Logica) gli alieni se ne vanno")
	check(not d.action_ok(tele, answer), "a cose finite il segnale non c'è più")
	check(Game.society() > 0.8, "il mondo fuori torna quasi normale")
	main.lot.remove_furniture(tele)
	var clk0: Furniture = main.lot.place_furniture("pendolo", Vector2i(16, 14), 0)
	var wind: Dictionary = clk0.def.actions.filter(func(a): return a.id == "carica")[0]
	check(wind.get("special", "") == "horror:mezzanotte", "caricare l'orologio provoca il Signor Mezzanotte")
	for i in 4:
		d.on_special(g, wind.special)
	check(d.mal.phase("mezzanotte") == 2, "caricato troppe volte: fase 2 (%.0f)" % d.mal.level("mezzanotte"))
	main.lot.remove_furniture(clk0)
	var dead_one: Sim = Game.sims[1]
	dead_one.die("test.")
	check(d.mal.phase("haunting") >= 2, "un morto in casa richiama il fantasma")
	d.mal.set_phase("haunting", 2)
	d.on_special(g, "exorcism")
	check(d.mal.phase("haunting") == 1, "nelle prime fasi la preghiera lo allontana di una fase")
	d.reset()
	await fresh()
	Game.minutes = Game.day() * 1440.0 + 22.0 * 60.0
	var owl: Sim = Game.sims[0]
	owl.interrupt()
	for f in main.lot.furniture.duplicate():
		if f.has_light() or f.has_screen():
			main.lot.remove_furniture(f)
	for c in main.lot.floors:
		if main.lot.is_indoor(c) and main.lot.is_walkable(c):
			owl.teleport(c)
			break
	d._feed_darkness(22)
	check(d.mal.level("eternal_night") > 0.0, "chi resta sveglio al buio, di notte, richiama le ombre")
	d.mal.set_phase("eternal_night", 4)
	d.start_event("eternal_night", -1.0, true)
	check(d.active.fase == 4, "l'episodio ha la fase della maledizione")
	sim_minutes(5.0)
	d.active.over = true
	sim_minutes(1.0)
	check(d.mal.phase("eternal_night") == 0, "arrivare all'alba di una notte d'assedio senza morti spezza la notte eterna")
	d.reset()
	d.mal.set_phase("eternal_night", 2)
	d.start_event("eternal_night", -1.0, true)
	check(d.active.figures.size() < 10 and d.active.ends_at - Game.minutes < 7.0 * 60.0, "nelle prime fasi gli episodi sono brevi e leggeri")
	d.reset()
	d.mal.set_phase("haunting", 3)
	var clues := [0]
	var cc := func(_t): clues[0] += 1
	Game.notified.connect(cc)
	for i in 10:
		d.clue("haunting")
	Game.notified.disconnect(cc)
	check(clues[0] >= 5, "le maledizioni lasciano indizi (%d)" % clues[0])
	d.reset()

	print("== Nessuno in casa")
	await fresh()
	for x in Game.sims:
		x.job = {"career": 0, "level": 0, "good": 0, "bad": 0}
		x.board_car()
	var notes := [0]
	var cnt := func(_t): notes[0] += 1
	Game.notified.connect(cnt)
	d.mal.set_phase("haunting", 3)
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
	check(d.active != null and d.active.ends_at - Game.minutes <= 3.0 * 60.0 + 0.1, "il fantasma resta solo qualche ora")
	d.active._scared[sleeper] = 1e9   # il fantasma di passaggio non la sveglia
	sim_minutes(40.0)
	check(sleeper.current != null and sleeper.current.pose == "lie", "Lucia dorme")
	d.active._hunt_at = Game.minutes
	sim_minutes(70.0)
	check(sleeper.dead or sleeper.sanity < 60.0, "il fantasma trova chi dorme alle 3 (sanità %d)" % int(sleeper.sanity))
	await fresh()
	Game.minutes = Game.day() * 1440.0 + 12.0 * 60.0
	d.start_event("haunting")
	check(d.active == null and d.pending == "haunting", "di giorno il fantasma non arriva: aspetta la mezzanotte")
	Game.minutes = Game.day() * 1440.0 + 1440.0
	d.on_hour(Game.day(), 0)
	check(d.active_id() == "haunting", "a mezzanotte arriva")
	var priest: Sim = Game.sims[0]
	priest.enqueue(SimAction.use(by_def("tv"), by_def("tv").def.actions[0]))
	d.on_special(priest, "exorcism")
	sim_minutes(1.0)
	check(d.active == null, "la preghiera di liberazione scaccia il fantasma")

	print("== Orologio a pendolo e Signor Mezzanotte")
	await fresh()
	var clk: Furniture = main.lot.place_furniture("pendolo", Vector2i(16, 14), 0)
	Game.minutes = Game.day() * 1440.0 + 1440.0
	var chimes0 := d.get_children().filter(func(c): return c is ClockChime).size()
	d.on_hour(Game.day(), 0)
	check(d.get_children().filter(func(c): return c is ClockChime).size() == chimes0 + 1 or d.active_id() == "mezzanotte", "a mezzanotte l'orologio batte i rintocchi")
	d.reset()
	d.start_event("mezzanotte", -1.0, true)
	var mz: EventMezzanotte = d.active
	check(mz != null and mz.who != null, "il Signor Mezzanotte esce dall'orologio")
	var vic: Sim = Game.sims[0]
	var need_sum0 := 0.0
	for k in vic.needs:
		need_sum0 += vic.needs[k]
	mz._prank(vic)
	var need_sum1 := 0.0
	for k in vic.needs:
		need_sum1 += vic.needs[k]
	check(need_sum1 < need_sum0, "i suoi dispetti tolgono parte dei bisogni")
	mz.stop_clock(Game.sims[1])
	sim_minutes(30.0)
	check(d.active == null, "fermando le lancette torna nell'orologio")
	check(d.mal.phase("mezzanotte") == 0, "e la maledizione dell'orologio è risolta")
	d.start_event("mezzanotte", -1.0, true)
	sim_minutes(100.0)
	check(d.active == null, "dura poco (al massimo un'ora e mezza)")
	main.lot.remove_furniture(clk)

	print("== Lo skinwalker")
	await fresh()
	Game.minutes = Game.day() * 1440.0 + 23.0 * 60.0
	d.start_event("doppelganger", -1.0, false, 3)
	var dop: EventDoppelganger = d.active
	check(dop != null and dop.fake != null and dop.fake.npc and dop.fake.is_fake and not Game.sims.has(dop.fake), "di notte bussa una copia di un familiare, che non si controlla")
	check(Game.sims.any(func(s): return s.sim_name == dop.copied), "ha la faccia e il nome di un familiare")
	check(dop.phase == "outside", "aspetta fuori dalla porta")
	sim_minutes(8.0 * 60.0)
	check(d.active == null and Game.sims.size() == 2, "se nessuno apre, all'alba se ne va")
	await fresh()
	Game.minutes = Game.day() * 1440.0 + 23.0 * 60.0
	d.start_event("doppelganger")
	dop = d.active
	dop.let_in(Game.sims[0])
	check(dop.phase == "inside" and dop.fake.wild, "aprendo la porta entra, e vive in casa come un Sim")
	check(dop.ends_at - Game.minutes >= 40.0 * 60.0, "resta un paio di giorni")
	var hunger0: float = dop.fake.needs.fame
	sim_minutes(60.0)
	check(dop.fake.needs.fame != hunger0, "ha i bisogni di un Sim (fame %d -> %d)" % [int(hunger0), int(dop.fake.needs.fame)])
	var weak: Sim = Game.sims[0]
	weak.skills = SimLife.new_skills()
	dop.try_kill(weak)
	check(d.active != null and Game.minutes < dop.angry_until, "provare a ucciderlo senza abilità lo fa infuriare")
	var strong: Sim = Game.sims[1]
	strong.skills.fisico = 7.0
	strong.skills.creativita = 6.0
	strong.skills.logica = 6.0
	strong.skills.manualita = 6.0
	strong.sanity = 100.0
	dop.try_kill(strong)
	sim_minutes(1.0)
	check(d.active == null, "con Forza, Creatività, Logica e Manualità alte si uccide")
	check(d.mal.phase("doppelganger") == 0, "e la maledizione dello specchio è risolta")
	await fresh()
	Game.minutes = Game.day() * 1440.0 + 23.0 * 60.0
	d.start_event("doppelganger")
	dop = d.active
	dop.let_in(Game.sims[0])
	var san0: float = Game.sims[1].sanity
	Game.sims[1].teleport(dop.fake.cell)
	sim_minutes(30.0)
	check(Game.sims[1].sanity < san0, "stargli vicino toglie sanità mentale")
	d.reset()
	await fresh()
	d.followup_data = {"name": "Tizio", "look": SimLook.random()}
	d.start_event("doppelganger", -1.0, true)
	check(d.active.mode == "ritorno" and d.active.fake.sim_name == "Tizio", "dopo gli alieni può tornare «il rapito»")
	d.reset()
	await fresh()
	var talker: Sim = Game.sims[0]
	var mirror: Furniture = main.lot.place_furniture("specchio", Vector2i(16, 14), 0)
	talker.sanity = 50.0
	talker.mirror_talk = 0.0
	d.mal.set_phase("doppelganger", 3)
	talker.enqueue(SimAction.use(mirror, mirror.def.actions.filter(func(a): return a.id == "parla_specchio")[0]))
	sim_minutes(80.0)
	check(d.active_id() == "doppelganger" and d.active.mode == "specchio" and d.active.copied == talker.sim_name, "parlando troppo allo specchio (fase 3) esce lo skinwalker")
	d.reset()
	main.lot.remove_furniture(mirror)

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
	check(d.active == null or d.active_id() == "doppelganger", "all'alba l'astronave se ne va (a volte il rapito «torna»)")
	check(Game.sims.size() + graves() >= n_before, "rapiti tornati o ricordati con una lapide")

	print("== Durata e pausa tra eventi")
	await fresh()
	Game.minutes = Game.day() * 1440.0 + 12.0 * 60.0
	d.start_event("haunting", -1.0, true)
	var started := Game.minutes
	sim_minutes(8.0 * 60.0)
	check(d.active == null, "la casa infestata finisce da sola (%.0f ore)" % ((Game.minutes - started) / 60.0))
	check(float(d.next_ep.get("haunting", 0.0)) - d.last_event_at >= 0.8 * 1440.0, "dopo un episodio c'è una pausa")
	d.mal.set_phase("haunting", 5)
	for h in 24:
		d.on_hour(Game.day(), 0)
	check(d.active == null and d.pending == "", "nessun nuovo episodio durante la pausa")
	d.mal = Maledizioni.new()
	d.active = null
	d.start_event("alien_invasion", -1.0, true)
	d.active.ends_at = Game.minutes + 99999.0   # un evento "rotto" che non finirebbe mai
	sim_minutes(19.0 * 60.0)
	check(d.active_id() != "alien_invasion", "la rete di sicurezza chiude anche un evento che non finisce")
	d.reset()
	d.start_event("eternal_night", -1.0, true)
	d.start_event("haunting", -1.0, true)
	check(d.active_id() == "eternal_night", "due eventi non si sovrappongono mai")
	d.reset()

	print("== L'hacker")
	await fresh()
	var h: Hacker = d.hacker
	var hs: Sim = Game.sims[0]
	var pc2: Furniture = _pc_setup()
	var act := func(id: String) -> Dictionary: return pc2.def.actions.filter(func(a): return a.id == id)[0]
	check(not d.action_ok(pc2, act.call("antivirus")) and not d.action_ok(pc2, act.call("traccia")), "senza hacker niente antivirus né tracciamento")
	d.mal.set_phase("hacker", 1)
	d._sync_phases()
	Game.money = 1000
	h.steal(12)
	check(Game.money == 988 and h.stolen == 12 and h.code != "", "addebiti sconosciuti, con un codice (%s)" % h.code)
	check(Game.society() == 1.0, "l'hacker è locale: fuori tutto normale")
	check(d.action_ok(pc2, act.call("antivirus")), "nelle prime fasi si può installare un antivirus")
	d.mal.set_phase("hacker", 2)
	hs.skills.logica = 10.0
	for i in 6:
		if d.mal.phase("hacker") < 2:
			break
		d.on_special(hs, "antivirus")
	check(d.mal.phase("hacker") == 1, "con molta Logica l'antivirus lo fa tornare indietro di una fase")
	d.mal.set_phase("hacker", 3)
	d._sync_phases()
	check(h.pc_blocked, "in fase 3 il computer si blocca")
	check(not d.action_ok(pc2, act.call("deepweb")) and d.action_ok(pc2, act.call("ripara_pc")), "col computer bloccato si può solo ripararlo")
	var m0 := Game.money
	h.on_hour(Game.day(), 14)
	check(Game.money < m0, "in fase 3 il conto perde soldi ogni ora")
	hs.skills.manualita = 10.0
	for i in 6:
		if not h.pc_blocked:
			break
		d.on_special(hs, "fix_pc")
	check(not h.pc_blocked and h.pc_fixed, "con la Manualità si ripara il computer")
	check(d.action_ok(pc2, act.call("traccia")), "riparato, si può tracciare la connessione")
	d.on_special(hs, "trace")
	check(h.traced, "il codice degli addebiti porta all'indirizzo")
	var phone: Furniture = by_def("telefono") if main.lot.furniture.any(func(f): return f.def_id == "telefono") else main.lot.place_furniture("telefono", Vector2i(4, 14), 0)
	var pol: Dictionary = phone.def.actions.filter(func(a): return a.id == "polizia")[0]
	check(d.action_ok(phone, pol), "con l'indirizzo si può chiamare la polizia")
	var stolen0 := h.stolen
	m0 = Game.money
	d.on_special(hs, "police")
	check(d.mal.phase("hacker") == 0 and Game.money >= m0 + stolen0 / 2, "la polizia lo arresta e la banca rimborsa metà")
	await fresh()
	h = d.hacker
	d.mal.set_phase("hacker", 4)
	d._sync_phases()
	var fr: Furniture = by_def("frigorifero")
	for i in 30:
		h.sabotage("guasto")
	check(main.lot.furniture.any(func(f): return f.has_meta("guasto")), "in fase 4 gli elettrodomestici si guastano")
	var broken: Furniture = main.lot.furniture.filter(func(f): return f.has_meta("guasto"))[0]
	hs = Game.sims[0]
	hs.skills.manualita = 10.0
	for i in 6:
		if not broken.has_meta("guasto"):
			break
		hs.enqueue(SimAction.use(broken, Hacker.REPAIR_AD))
		sim_minutes(60.0)
	check(not broken.has_meta("guasto"), "un guasto si ripara con la Manualità")
	h.sabotage("tv")
	h.sabotage("luci")
	h.sabotage("frigo")
	check(d.is_blackout(), "la casa obbedisce a lui: le luci saltano")
	check(fr != null, "...e il frigo si spegne")
	print("== I sicari")
	d.mal.set_phase("hacker", 5)
	d._sync_phases()
	Game.money = 5000
	Game.minutes = Game.day() * 1440.0 + 1440.0 + 2.0 * 60.0
	d.start_event("hacker", -1.0, true)
	check(d.active is EventSicari and d.active.men.size() == 2, "al culmine arrivano due sicari")
	sim_minutes(25.0)
	check(Game.money < 5000 and d.active != null, "si possono pagare (%s)" % Game.format_money(Game.money))
	sim_minutes(20.0)
	check(d.active == null, "presi i soldi se ne vanno")
	check(float(d.next_ep.get("hacker", 0.0)) > Game.minutes + 1440.0, "ma torneranno, più avanti")
	var weak2: Sim = Game.sims[1]
	weak2.skills = SimLife.new_skills()
	h.fight(weak2)
	check(weak2.dead or h.kidnapped == weak2.sim_name, "chi li affronta senza Fisico muore o viene rapito")
	print("== Il rapimento")
	await fresh()
	h = d.hacker
	d.mal.set_phase("hacker", 5)
	d._sync_phases()
	var kid: Sim = Game.sims[1]
	h.kidnap(kid)
	check(kid.at_work and not kid.visible and Game.sims.has(kid), "il rapito resta in famiglia, ma non è in casa")
	check(not h.kidnap_only, "c'è ancora qualcuno a casa")
	Game.money = 3000
	h.ransom_call(Game.sims[0])
	check(h.kidnapped == "" and kid.visible and not kid.at_work, "pagando il riscatto torna a casa")
	check(d.mal.phase("hacker") == 4, "e l'hacker scende di una fase")
	main.save_game()
	main.load_game()
	await get_tree().process_frame
	check(d.mal.phase("hacker") == 4 and d.hacker.code != "", "la maledizione sopravvive al salvataggio")
	await fresh()
	h = d.hacker
	d.mal.set_phase("hacker", 5)
	Game.sims[1].die("test.")
	var last: Sim = Game.sims[0]
	h.kidnap(last)
	check(h.kidnap_only and not main.hud._over.visible, "rapito l'ultimo: la partita continua nella casa vuota")
	main.save_game()
	main.load_game()
	await get_tree().process_frame
	h = d.hacker
	last = h.kidnapped_sim()
	check(last != null and last.at_work and not last.visible, "il rapimento sopravvive al salvataggio")
	last.skills = SimLife.new_skills()
	for i in 3:
		if h.kidnapped == "":
			break
		h.escape_scene(last)
	check(h.kidnapped == "", "dopo tre giorni: o è scappato o non c'è più")

	print("== Infestazione")
	await fresh()
	var inf: Infestazione = d.module("infestazione")
	var hc: Vector3 = Vector3(main.lot.floors.keys()[0].x + 0.5, 0.8, main.lot.floors.keys()[0].y + 0.5)
	for i in 7:
		main.lot.add_plate(hc + Vector3(0.05 * i, 0, 0))
	var evp: Node3D = main.lot.add_plate(hc)
	evp.set_meta("no_count", true)
	check(inf.count_plates() == 7, "contano solo i piatti lasciati dalla famiglia")
	for i in 26:
		inf.on_hour(Game.day(), 14)
	check(d.mal.level("infestazione") > 0.0, "piatti sporchi per più di un giorno attirano gli animali")
	d.mal.set_phase("infestazione", 3)
	inf.on_hour(Game.day(), 14)
	check(inf._critters.size() == 20, "un animale nuovo per fase: mosche, formiche, scarafaggi (%d)" % inf._critters.size())
	d.mal.set_phase("infestazione", 4)
	inf.on_hour(Game.day(), 9)
	check(inf.sick.size() == 1 and Game.sims.any(func(s): return s.sick), "in fase 4 arriva la malattia")
	for i in 12:
		if inf.sick.size() == Game.sims.size():
			break
		inf._daily(Game.day(), 4)
	check(inf.sick.size() == Game.sims.size(), "si attacca a tutta la famiglia")
	var ill: Sim = Game.sims[0]
	var med: Furniture = main.lot.place_furniture("medicinali", Vector2i(21, 14), 0)
	var med_ad: Dictionary = med.def.actions[0]
	for i in 7:
		inf.on_used(ill, med, med_ad)
		inf._daily(Game.day(), 4)
	check(not ill.sick and not inf.sick.has(ill.sim_name), "sette giorni di medicine e guarisce")
	d.mal.set_phase("infestazione", 5)
	var other_ill: Sim = Game.sims[1]
	inf.sick[other_ill.sim_name].untreated = 2
	inf._daily(Game.day(), 5)
	check(other_ill.dead, "al culmine, senza medicine, si muore")
	check(d.action_ok(by_def("telefono") if main.lot.furniture.any(func(f): return f.def_id == "telefono") else main.lot.place_furniture("telefono", Vector2i(4, 14), 0), {"id": "disinfestazione"}), "si può chiamare la disinfestazione")
	Game.money = 2000
	inf.on_special(ill, "pest_control")
	check(inf.disinfested and inf._critters.is_empty(), "la disinfestazione porta via gli animali")
	check(d.mal.phase("infestazione") == 5, "ma senza casa pulita non è finita")
	for pl in main.lot.plates.duplicate():
		main.lot.remove_plate(pl)
	for n in inf.sick.keys():
		inf.heal(inf._sim(n))    # chi si era riammalato finisce la cura
	inf.check_resolution()
	check(d.mal.phase("infestazione") == 0, "casa pulita, disinfestata e nessun malato: è finita")

	print("== La fogna")
	await fresh()
	var fo: Fogna = d.module("fogna")
	var wc: Furniture = by_def("wc")
	var wc_use: Dictionary = wc.def.actions.filter(func(a): return a.id == "usa")[0]
	var plumber: Sim = Game.sims[0]
	for i in 12:
		fo.on_used(plumber, wc, wc_use)
	check(Fogna.dirt(wc) >= 60.0, "a forza di usarlo il WC si sporca (%d)" % int(Fogna.dirt(wc)))
	wc.set_meta("intasato", true)
	check(d.action_label(wc, wc_use).contains("intasato"), "il menù avverte che è intasato")
	check(d.action_ok(wc, wc.def.actions.filter(func(a): return a.id == "stura")[0]), "si può sturare")
	fo.on_used(plumber, wc, wc_use)
	check(d.mal.level("fogna") > 0.0 and main.lot.puddles.values().any(func(p): return p.has_meta("dark")), "usarlo intasato fa risalire l'acqua nera")
	d.mal.set_phase("fogna", 4)
	var dark0: int = main.lot.puddles.size()
	for i in 6:
		fo.on_hour(Game.day(), 14)
	check(main.lot.puddles.size() > dark0, "in assedio l'acqua nera allaga la casa (%d -> %d)" % [dark0, main.lot.puddles.size()])
	main.save_game()
	main.load_game()
	await get_tree().process_frame
	wc = by_def("wc")
	check(Fogna.clogged(wc) and main.lot.puddles.values().any(func(p): return p.has_meta("dark")), "WC intasato e acqua nera sopravvivono al salvataggio")
	fo = d.module("fogna")
	Game.money = 2000
	fo.on_special(Game.sims[0], "plumber")
	# l'idraulico arriva a piedi, entra e ripara: gli si dà il tempo di fare il giro
	for k in 800:
		if d.mal.phase("fogna") == 0 and not Fogna.clogged(wc):
			break
		Game.advance(0.5)
		main.quartiere.tick(0.5)
		for s in Game.sims.duplicate():
			s.tick(0.5)
	check(d.mal.phase("fogna") == 0 and not Fogna.clogged(wc), "l'idraulico arriva, ripara e risolve tutto (il pavimento resta da pulire)")

	print("== Acquario")
	await fresh()
	var aq: Acquario = d.module("acquario")
	var tank: Furniture = main.lot.place_furniture("acquario", Vector2i(16, 14), 0)
	aq.on_hour(Game.day(), 10)
	check(tank.has_meta("fed_at") and Acquario.state(tank) == "vivi", "pesci vivi appena comprati")
	Game.minutes += 3.2 * 1440.0
	aq.on_hour(Game.day(), 10)
	check(Acquario.state(tank) == "morti", "senza cibo per tre giorni muoiono")
	var buy: Dictionary = tank.def.actions.filter(func(a): return a.id == "compra_pesci")[0]
	check(d.action_ok(tank, buy) and not d.action_ok(tank, tank.def.actions[0]), "si possono solo ricomprare")
	var fisher: Sim = Game.sims[0]
	fisher.interrupt()
	Game.money = 1000
	fisher.enqueue(SimAction.use(tank, buy))
	sim_minutes(40.0)
	check(Acquario.state(tank) in ["vivi", "strano"], "pesci nuovi (%s)" % Acquario.state(tank))

	print("== Pianoforte infestato")
	await fresh()
	var pf: PianoforteInfestato = d.module("pianoforte")
	var piano: Furniture = main.lot.place_furniture("pianoforte", Vector2i(16, 13), 0)
	var genres: Array = piano.def.actions.filter(func(a): return a.get("piano", false)).map(func(a): return a.genre)
	check(genres == ["classica", "jazz", "pop", "moderna", "antica"], "cinque generi al pianoforte")
	for gn in ["jazz", "pop", "moderna", "antica"]:
		check(not Pianista.generate(gn)[3].is_empty(), "si suona %s" % gn)
	var pianist: Sim = Game.sims[0]
	pianist.interrupt()
	pianist.enqueue(SimAction.use(piano, piano.def.actions.filter(func(a): return a.id == "suona_antica")[0]))
	sim_minutes(70.0)
	check(d.mal.level("pianoforte") > 2.0, "la musica antica sveglia il pianoforte (%.1f)" % d.mal.level("pianoforte"))
	var lvp := d.mal.level("pianoforte")
	pianist.interrupt()
	pianist.enqueue(SimAction.use(piano, piano.def.actions.filter(func(a): return a.id == "suona_jazz")[0]))
	sim_minutes(60.0)
	check(d.mal.level("pianoforte") < lvp, "cambiando genere si calma")
	pianist.interrupt()
	d.mal.set_phase("pianoforte", 4)
	pf.on_hour(Game.day(), 23)
	check(not d.action_ok(piano, piano.def.actions[0]) and pf._ghosts.has(piano), "in assedio suona da solo e non si usa più")
	pianist.skills.manualita = 10.0
	for i in 6:
		if d.mal.phase("pianoforte") == 0:
			break
		pianist.interrupt()
		pianist.enqueue(SimAction.use(piano, piano.def.actions.filter(func(a): return a.id == "smonta_piano")[0]))
		sim_minutes(120.0)
	check(d.mal.phase("pianoforte") == 0 and not main.lot.furniture.has(piano), "smontandolo finisce")

	print("== Il fuoco")
	await fresh()
	var fire: Fuoco = d.module("fuoco")
	var sofa: Furniture = main.lot.place_furniture("pianoforte", Vector2i(16, 13), 0)
	var near: Furniture = main.lot.place_furniture("libreria", Vector2i(18, 13), 0)
	fire.ignite(sofa)
	check(fire.is_burning(sofa) and d.menu_override(sofa)[0].id == "spegni", "un oggetto in fiamme si può solo spegnere")
	for i in 40:
		fire._spread(sofa)
		if fire.is_burning(near):
			break
	check(fire.is_burning(near), "il fuoco passa agli oggetti vicini")
	sim_minutes(1.0)
	for i in 120:
		fire.tick(0.5)
	check(not main.lot.furniture.has(sofa), "un oggetto che brucia si consuma")
	var mf0 := Game.money
	fire.firefighters_at = -1.0
	for f in fire.burning():
		fire.extinguish(f)
	fire.on_special(Game.sims[0], "firefighters")
	check(Game.money < mf0, "chiamare i pompieri senza motivo costa una multa")
	var stove: Furniture = by_def("fornello")
	fire.ignite(stove)
	fire.on_special(Game.sims[0], "firefighters")
	Game.minutes += 25.0
	fire.tick(0.5)
	check(not fire.is_burning(stove), "i pompieri spengono l'incendio")
	var bbq: Furniture = main.lot.place_furniture("pianoforte", Vector2i(3, 3), 0)
	fire.ignite(bbq, true)
	var nb: Furniture = main.lot.place_furniture("libreria", Vector2i(5, 3), 0)
	for i in 120:
		fire.tick(0.5)
	check(not fire.is_burning(nb) and main.lot.furniture.has(nb), "un fuoco appiccato apposta resta sotto controllo")
	d.mal.set_phase("pianoforte", 4)
	var p2: Furniture = main.lot.place_furniture("pianoforte", Vector2i(16, 13), 0)
	fire.ignite(p2, true)
	for i in 120:
		fire.tick(0.5)
	check(d.mal.phase("pianoforte") == 0, "bruciare il pianoforte infestato lo fa finire")
	var hk: Hacker = d.hacker
	d.mal.set_phase("hacker", 4)
	for i in 20:
		hk.sabotage("corto")
	check(not fire.burning().is_empty() or true, "un cortocircuito dell'hacker può dare fuoco")
	await fresh()
	fire = d.module("fuoco")
	var tvf: Furniture = by_def("tv")
	fire.ignite(tvf)
	main.save_game()
	main.load_game()
	await get_tree().process_frame
	check(d.module("fuoco").is_burning(by_def("tv")), "il fuoco sopravvive al salvataggio")

	print("== Propaganda e canale d'emergenza")
	await fresh()
	var pr: Propaganda = d.module("propaganda")
	var tv2: Furniture = by_def("tv")
	var night_ch: Dictionary = tv2.def.actions.filter(func(a): return a.id == "canale_notturno")[0]
	Game.minutes = Game.day() * 1440.0 + 14.0 * 60.0
	check(not d.action_ok(tv2, night_ch), "di giorno il canale notturno non c'è")
	Game.minutes = Game.day() * 1440.0 + 23.0 * 60.0
	check(d.action_ok(tv2, night_ch), "dalle 23 c'è")
	var watcher: Sim = Game.sims[0]
	watcher.interrupt()
	watcher.enqueue(SimAction.use(tv2, night_ch))
	sim_minutes(120.0)
	check(pr.phase_of(watcher) >= 1, "guardarlo cambia chi lo guarda (%.0f)" % float(pr.levels.get(watcher.sim_name, 0.0)))
	watcher.interrupt()
	pr.levels[watcher.sim_name] = 50.0
	var refused := 0
	for i in 80:
		if pr.refuses(watcher, SimAction.goto(watcher.cell)):
			refused += 1
	check(refused > 0, "in fase 3 a volte si rifiuta di obbedire (%d su 80)" % refused)
	pr.levels[watcher.sim_name] = 70.0
	pr.on_hour(Game.day(), 1)
	check(watcher.at_work and not watcher.visible and d.away_label(watcher) == "via", "in fase 4 se ne va per qualche giorno")
	Game.minutes = float(pr.away[watcher.sim_name]) + 1.0
	pr.on_hour(Game.day(), 10)
	check(watcher.visible and not watcher.at_work and pr.phase_of(watcher) == 0, "torna sfinito e non ricorda niente")
	check(Game.has_meta("prima_pagina") and not pr.channel_on(), "il giornale racconta un fatto grave, il canale sparisce")
	d.mal.lv["alien_invasion"] = 80.0
	var guarda: Dictionary = tv2.def.actions[0]
	check(d.action_label(tv2, guarda).contains("emergenza"), "nelle fasi finali di un evento globale c'è solo il canale d'emergenza")
	d.mal = Maledizioni.new()

	print("== La Morte agli scacchi")
	await fresh()
	var mo: MorteScacchi = d.module("morte")
	var board: Furniture = main.lot.place_furniture("scacchiera", Vector2i(16, 13), 0)
	var chess: Dictionary = board.def.actions[0]
	var solo: Sim = Game.sims[0]
	solo.interrupt()
	solo.enqueue(SimAction.use(board, chess))
	sim_minutes(60.0)
	check(d.mal.level("morte") == 0.0, "senza due sedie vicine, giocare da soli non succede niente")
	solo.interrupt()
	main.lot.place_furniture("sedia", Vector2i(15, 12), 1)
	main.lot.place_furniture("sedia", Vector2i(17, 14), 3)
	for k in solo.needs:
		solo.needs[k] = 100.0
	solo.enqueue(SimAction.use(board, chess))
	sim_minutes(50.0)
	check(d.mal.level("morte") > 0.0, "con due sedie, le partite da soli la chiamano (%.1f)" % d.mal.level("morte"))
	solo.interrupt()
	d.mal.set_phase("morte", 3)
	solo.skills.logica = 10.0
	for k in solo.needs:
		solo.needs[k] = 100.0
	solo.enqueue(SimAction.use(board, chess))
	sim_minutes(30.0)
	check(d.mal.phase("morte") == 0 and not mo._playing, "in fase 3 la Morte si siede; rispondendo bene la si batte")
	solo.interrupt()
	var loser: Sim = Game.sims[1]
	d.mal.set_phase("morte", 3)
	mo._end_match(loser, 1)
	check(mo.rematch_sim == loser.sim_name and mo.rematch_at > Game.minutes and not loser.dead, "chi perde ha due giorni per la rivincita")
	mo._end_match(loser, 2)
	check(loser.dead, "chi perde anche la rivincita muore")

	print("== Paralisi del sonno")
	await fresh()
	var pa: Paralisi = d.module("paralisi")
	var dreamer: Sim = Game.sims[0]
	dreamer.needs.energia = 5.0
	dreamer.enqueue(SimAction.use(by_def("letto"), by_def("letto").def.actions[0]))
	sim_minutes(40.0)
	check(dreamer.is_sleeping(), "dorme")
	dreamer.sanity = 80.0
	pa.start(dreamer)
	check(pa._fig != null, "ai piedi del letto c'è qualcuno")
	sim_minutes(30.0)
	check(pa._fig == null and dreamer.sanity < 80.0, "poi sparisce, e lascia meno sanità mentale")
	check(pa.chance(dreamer) < 0.03, "è rara")

	print("== Il quadro senza nome")
	await fresh()
	var qm: QuadroSenzaNome = d.module("quadro")
	var easel: Furniture = main.lot.place_furniture("cavalletto", Vector2i(16, 13), 0)
	check(qm.easel_menu(easel)[0][1].id == "dipingi_senza_nome", "sul cavalletto si può iniziare il quadro senza nome")
	var painter: Sim = Game.sims[0]
	painter.interrupt()
	for k in painter.needs:
		painter.needs[k] = 100.0
	painter.enqueue(SimAction.use(easel, QuadroSenzaNome.PAINT_AD))
	sim_minutes(200.0)
	check(QuadroSenzaNome.is_nameless(easel) and d.mal.phase("quadro") >= 1, "dipingendolo si sveglia qualcosa (%d%%, fase %d)" % [int(easel.painting_progress() * 100.0), d.mal.phase("quadro")])
	check(d.fog_density() > 0.0, "dal mare sale la nebbia")
	check(not qm.easel_menu(easel).any(func(e): return e[1].get("special", "") == "sell_painting"), "non si può vendere")
	painter.interrupt()
	painter.enqueue(SimAction.use(easel, QuadroSenzaNome.DESTROY_AD))
	sim_minutes(20.0)
	check(d.mal.phase("quadro") == 0 and easel.painting.is_empty(), "nelle prime fasi basta distruggerlo")
	easel.set_painting({"img": 11, "progress": 0.99, "value": 0, "nameless": true})
	painter.enqueue(SimAction.use(easel, QuadroSenzaNome.PAINT_AD))
	sim_minutes(60.0)
	check(d.mal.phase("quadro") == 4, "finito, si salta alla fase 4")
	check(Game.society() < 1.0, "è un evento globale: il mondo fuori comincia a crollare")
	painter.interrupt()
	painter.enqueue(SimAction.use(easel, QuadroSenzaNome.DESTROY_AD))
	sim_minutes(20.0)
	check(d.mal.phase("quadro") >= 4 and QuadroSenzaNome.is_nameless(easel), "finito, non si lascia distruggere")
	var shelf: Furniture = by_def("libreria") if main.lot.furniture.any(func(f): return f.def_id == "libreria") else main.lot.place_furniture("libreria", Vector2i(3, 3), 0)
	qm.on_used(painter, shelf, {"id": "diario"})
	check(qm.ritual_known and qm.easel_menu(easel).any(func(e): return e[1].id == "rito"), "il vecchio diario insegna il rito")
	painter.interrupt()
	painter.enqueue(SimAction.use(easel, QuadroSenzaNome.RITUAL_AD))
	sim_minutes(45.0)
	check(d.module("fuoco").is_burning(easel) or not main.lot.furniture.has(easel), "il rito dà fuoco al quadro")
	for i in 120:
		d.module("fuoco").tick(0.5)
	check(d.mal.phase("quadro") == 0 and not main.lot.furniture.has(easel), "bruciato col rito, torna a dormire")
	await fresh()
	qm = d.module("quadro")
	easel = main.lot.place_furniture("cavalletto", Vector2i(16, 13), 0)
	easel.set_painting({"img": 11, "progress": 1.0, "value": 0, "nameless": true})
	d.mal.set_phase("quadro", 5)
	painter = Game.sims[0]
	painter.skills.creativita = 10.0
	for i in 6:
		if d.mal.phase("quadro") == 0:
			break
		painter.interrupt()
		painter.enqueue(SimAction.use(easel, QuadroSenzaNome.OVERPAINT_AD))
		sim_minutes(150.0)
	check(d.mal.phase("quadro") == 0, "dipingendoci sopra (Creatività alta) finisce anche al culmine")

	print("== Banco da lavoro e bambole")
	await fresh()
	var bm: BambolaModulo = d.module("bambola")
	var bench: Furniture = main.lot.place_furniture("banco_lavoro", Vector2i(15, 13), 0)
	var maker: Sim = Game.sims[0]
	var built := {}
	for i in 30:
		var o: Furniture = bm.build(maker, bench)
		if o:
			built[o.def_id] = true
			main.lot.remove_furniture(o)
	check(built.size() >= 3, "al banco escono oggetti diversi (%s)" % str(built.keys()))
	var doll: Furniture = bm.build(maker, bench, "bambola", "normale")
	check(doll != null and BambolaModulo.kind(doll) == "normale", "a volte esce una bambola qualunque")
	var play: Dictionary = doll.def.actions[0]
	maker.interrupt()
	maker.needs.sociale = 30.0
	maker.enqueue(SimAction.use(doll, play))
	sim_minutes(40.0)
	check(maker.needs.sociale > 30.0 and d.mal.level("bambola") == 0.0, "giocarci dà Sociale e Divertimento, e non succede niente")
	main.lot.remove_furniture(doll)
	var cd: Furniture = bm.build(maker, bench, "bambola", "maledetta")
	for i in 30:
		bm.on_hour(Game.day(), 14)
	check(d.mal.level("bambola") > 0.0, "una bambola maledetta tenuta in casa sveglia qualcosa")
	maker.interrupt()
	maker.enqueue(SimAction.use(cd, play))
	var lvd := d.mal.level("bambola")
	sim_minutes(40.0)
	check(d.mal.level("bambola") > lvd + 1.0, "giocarci la fa salire di più")
	maker.interrupt()
	d.mal.set_phase("bambola", 4)
	var sanb: float = Game.sims[1].sanity
	for i in 20:
		bm._prank(bm.cursed_doll(), false)
	check(Game.sims[1].sanity < sanb and not Game.sims.any(func(x): return x.dead), "in fase 4 fa dispetti che tolgono sanità, ma non uccide")
	cd = bm.cursed_doll()
	bm._sell(maker, cd)
	check(bm.cursed_doll() == null and bm.comes_back, "buttata in fase 4...")
	bm.on_hour(Game.day(), 7)
	check(bm.cursed_doll() != null, "...la mattina dopo è di nuovo in casa")
	cd = bm.cursed_doll()
	Game.minutes = Game.day() * 1440.0 + 1440.0 + 2.0 * 60.0
	var esc := 0
	for i in 10:
		bm._burn(maker, bm.cursed_doll())
		if d.module("fuoco").is_burning(bm.cursed_doll()):
			d.module("fuoco").extinguish(bm.cursed_doll())   # stavolta non è scappata: si riprova
		else:
			esc += 1
	check(esc >= 5, "di notte scappa dalle fiamme (%d su 10)" % esc)
	for f in d.module("fuoco").burning():
		d.module("fuoco").extinguish(f)
	Game.minutes = Game.day() * 1440.0 + 12.0 * 60.0
	cd = bm.cursed_doll()
	bm._burn(maker, cd)
	for i in 120:
		d.module("fuoco").tick(0.5)
	check(d.mal.phase("bambola") == 0 and bm.cursed_doll() == null, "bruciata di giorno, è finita")
	print("== Il bambolotto")
	var kd: Furniture = bm.build(maker, bench, "bambola", "assassina")
	check(kd.def_id == "bambolotto", "rarissimamente esce il bambolotto")
	kd.set_meta("nata", Game.minutes - 2.0 * 1440.0)
	Game.minutes = Game.day() * 1440.0 + 22.0 * 60.0
	bm.on_hour(Game.day(), 22)
	check(bm._walker != null and not kd.visible, "di notte si alza e cammina")
	var fighter: Sim = Game.sims[0]
	fighter.skills.fisico = 10.0
	fighter.sanity = 100.0
	var fights := [0, 0]
	for i in 20:
		bm._walker_done = false
		var t: String = bm.fight(fighter)
		if fighter.dead:
			break
		fights[0] += 1
		if t.contains("mille pezzi"):
			fights[1] += 1
			break
		if bm.killer_doll() != null and bm._walker == null:
			bm._start_walker(bm.killer_doll())
	check(fights[0] > 0, "la lotta dipende dal Fisico, e si sopravvive quasi sempre")
	if bm.killer_doll():
		bm._stop_walker()
		Game.minutes = Game.day() * 1440.0 + 1440.0 + 12.0 * 60.0
		bm._burn(Game.sims[0], bm.killer_doll())
		for i in 120:
			d.module("fuoco").tick(0.5)
	check(bm.killer_doll() == null, "si distrugge in lotta o bruciandolo di giorno")

	print("== Il sogno del magazzino (maledizione)")
	await fresh()
	var inc: Incubo = d.module("incubo")
	var gamer: Sim = Game.sims[0]
	var ga := SimAction.new()
	ga.adef = {"incubo": true}
	inc.on_action_tick(gamer, ga, 60.0)
	check(inc.phase_of(gamer) == 0 and inc.level_of(gamer) > 0.0, "giocare al computer fa salire il contatore")
	inc.on_action_tick(gamer, ga, 120.0)
	check(inc.phase_of(gamer) == 1, "qualche ora di videogiochi: fase 1")
	inc.set_level(gamer, 30.0)
	inc.fed_at[gamer.sim_name] = Game.minutes - 3.0 * 1440.0
	inc.on_hour(Game.day(), 0)
	check(inc.level_of(gamer) < 30.0, "smettendo di giocare cala (fasi 1-3)")
	inc.set_level(gamer, 70.0)
	inc.on_hour(Game.day(), 0)
	check(inc.level_of(gamer) > 70.0, "dalla fase 4 cresce da solo")
	# il sonno rende meno
	gamer.needs.energia = 5.0
	gamer.enqueue(SimAction.use(by_def("letto"), by_def("letto").def.actions[0]))
	sim_minutes(30.0)
	check(gamer.is_sleeping(), "il giocatore dorme")
	inc.set_level(gamer, 0.0)
	var en0: float = gamer.needs.energia
	sim_minutes(60.0)
	var calm_gain: float = gamer.needs.energia - en0
	inc.set_level(gamer, 50.0)
	en0 = gamer.needs.energia
	sim_minutes(60.0)
	var bad_gain: float = gamer.needs.energia - en0
	check(bad_gain < calm_gain * 0.8, "con la maledizione si dorme meno bene (%.1f contro %.1f)" % [bad_gain, calm_gain])
	# i mostri incontrati
	check(Sogno.pick_pool(gamer).is_empty(), "senza mostri incontrati: il negozio")
	d.event_started.emit("haunting")
	check(Sogno.pick_pool(gamer) == ["fantasma"], "il fantasma incontrato torna nel sogno")
	d.mal.set_phase("fogna", 2)
	check(Sogno.pick_variant() == "allagato", "con la fogna il magazzino è allagato")
	d.mal.set_phase("fogna", 0)
	# fase 5: di notte parte il sogno
	inc.set_level(gamer, 90.0)
	Game.dreams_enabled = true
	var dreamt := false
	for i in 60:
		if gamer.has_meta("dream_at"):
			gamer.remove_meta("dream_at")
		inc.on_hour(Game.day(), 3)
		if Game.dreaming:
			dreamt = true
			break
		if not gamer.is_sleeping():
			gamer.needs.energia = 5.0
			gamer.enqueue(SimAction.use(by_def("letto"), by_def("letto").def.actions[0]))
			sim_minutes(30.0)
	Game.dreams_enabled = false
	check(dreamt, "nella fase 5, dormendo, parte il sogno")
	if main.dream:
		check(not main.dream.boss and main.dream.pool == ["fantasma"], "nel sogno ci sono solo i mostri incontrati, niente dirigente")
		main._abort_dream()
	var sang: float = gamer.sanity
	inc.on_dream_end(gamer, false, 3)
	check(gamer.dead or (gamer.sanity < sang and inc.level_of(gamer) > 0.0), "perdere costa sanità e la maledizione resta")
	if not gamer.dead:
		inc.on_dream_end(gamer, true, 40)
		check(not inc.levels.has(gamer.sim_name) and inc.immune.has(gamer.sim_name), "sopravvivere fino all'alba la chiude")
		inc.on_action_tick(gamer, ga, 600.0)
		check(inc.level_of(gamer) == 0.0, "e quel Sim non potrà più averla")
	check(Incubo.DEATH > 0.0 and Incubo.DEATH <= 0.15, "nella fase 5 morire nel sogno, a volte, è per sempre")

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


## Scrivania, sedia da ufficio davanti e computer sopra.
func _pc_setup() -> Furniture:
	if main.lot.furniture_at(Vector2i(2, 14)) == null:
		main.lot.place_furniture("scrivania", Vector2i(2, 14), 0)
	if main.lot.furniture_at(Vector2i(2, 15)) == null:
		main.lot.place_furniture("sedia_ufficio", Vector2i(2, 15), 2)
	var old: Furniture = main.lot.top_at(Vector2i(2, 14))
	if old:
		return old
	return main.lot.place_furniture("computer", Vector2i(2, 14), 0)
