extends Node
## Test automatico di fumo: avvia il gioco, simula alcuni giorni e verifica
## i sistemi principali. Si lancia con:
##   godot --headless --path . res://tests/smoke_test.tscn

var main: Node3D
var failures := 0


func _ready() -> void:
	main = load("res://scenes/main.tscn").instantiate()
	add_child(main)
	main._close_create_family()
	await get_tree().process_frame
	main.new_game()
	await get_tree().process_frame
	_run()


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
		for s in Game.sims:
			s.tick(step)
		left -= step


func _run() -> void:
	var lot: Lot = main.lot
	var gino: Sim = Game.sims[0]
	var lucia: Sim = Game.sims[1]
	print("== Casa di partenza")
	check(lot.walls.size() > 30, "muri costruiti (%d)" % lot.walls.size())
	check(lot.furniture.size() == 12, "oggetti piazzati (%d)" % lot.furniture.size())
	check(Game.sims.size() == 2, "due Sim in famiglia")

	print("== Navigazione")
	var p = lot.find_path(Vector2i(10, 9), [Vector2i(10, 14)])
	check(p != null, "si esce dalla porta d'ingresso")
	var bath = lot.find_path(Vector2i(10, 9), [Vector2i(13, 5)])
	check(bath != null, "si entra in bagno dalla porta interna")
	var through = lot.find_path(Vector2i(5, 5), [Vector2i(7, 5)])
	check(through != null and through.size() > 4, "i muri obbligano a fare il giro")

	print("== Azioni")
	var fridge: Furniture = lot.furniture.filter(func(f): return f.def_id == "frigorifero")[0]
	gino.needs.fame = 20.0
	Game.free_will = false
	gino.enqueue(SimAction.use(fridge, fridge.def.actions[0]))
	sim_minutes(40.0)
	check(gino.needs.fame > 40.0, "Gino ha mangiato (fame %.0f)" % gino.needs.fame)

	var wc: Furniture = lot.furniture.filter(func(f): return f.def_id == "wc")[0]
	gino.needs.vescica = 10.0
	gino.enqueue(SimAction.use(wc, wc.def.actions[0]))
	sim_minutes(30.0)
	check(gino.needs.vescica > 90.0, "Gino ha usato il bagno (vescica %.0f)" % gino.needs.vescica)
	check(wc.user == null, "il water è di nuovo libero")

	print("== Interazione sociale")
	gino.needs.sociale = 20.0
	lucia.needs.sociale = 20.0
	gino.enqueue(SimAction.social(lucia, Catalog.SOCIAL_ACTIONS[0]))
	sim_minutes(45.0)
	check(gino.needs.sociale > 50.0 and lucia.needs.sociale > 50.0, "chiacchierata reciproca (%.0f / %.0f)" % [gino.needs.sociale, lucia.needs.sociale])

	print("== Libero arbitrio")
	Game.free_will = true
	lucia.needs.igiene = 5.0
	sim_minutes(60.0)
	check(lucia.needs.igiene > 30.0, "Lucia si è lavata da sola (igiene %.0f)" % lucia.needs.igiene)

	print("== Compra")
	var money := Game.money
	var err := lot.placement_error("computer", Vector2i(7, 9), 0)
	check(err == "", "posto libero per il computer (%s)" % err)
	Game.spend(1000)
	var pc := lot.place_furniture("computer", Vector2i(7, 9), 0)
	check(Game.money == money - 1000, "computer pagato")
	check(lot.placement_error("sedia", Vector2i(7, 9), 0) != "", "non si piazza sopra un altro oggetto")
	check(lot.placement_error("letto", Vector2i(5, 4), 1) != "", "un oggetto non può attraversare un muro")

	print("== Lavoro")
	Game.free_will = false
	gino.interrupt()
	gino.enqueue(SimAction.use(pc, pc.def.actions.filter(func(a): return a.id == "lavoro")[0]))
	sim_minutes(80.0)
	check(not gino.job.is_empty(), "Gino ha trovato lavoro: %s" % gino.job_title())
	# porta il tempo alle 7:55 del giorno dopo (feriale)
	var target := (Game.day() + 1) * 1440.0 + 7.0 * 60.0 + 55.0
	gino.needs.merge({"fame": 90.0, "energia": 90.0, "vescica": 90.0, "igiene": 90.0, "comfort": 90.0, "divertimento": 90.0, "sociale": 90.0}, true)
	Game.minutes = target - 1.0
	sim_minutes(80.0)
	check(gino.at_work, "Gino è salito sul pulmino")
	var before := Game.money
	Game.minutes = Game.day() * 1440.0 + 16.0 * 60.0 + 59.0
	sim_minutes(30.0)
	check(not gino.at_work, "Gino è tornato alle 17")
	check(Game.money > before, "stipendio incassato (%s)" % Game.format_money(Game.money - before))

	print("== Costruisci")
	var edges := Lot.edges_on_line(Vector2i(18, 2), Vector2i(22, 2))
	check(edges.size() == 4, "4 spigoli sulla linea")
	lot.set_walls_batch(edges, "wall", 2)
	check(lot.walls.has(Vector3i(19, 2, 0)), "muro costruito")
	lot.set_wall(Vector3i(19, 2, 0), "door")
	check(not lot.wall_blocks(Vector2i(19, 1), Vector2i(19, 2)), "la porta lascia passare")
	check(lot.wall_blocks(Vector2i(20, 1), Vector2i(20, 2)), "il muro blocca")
	lot.remove_walls(edges)
	check(not lot.walls.has(Vector3i(20, 2, 0)), "muri abbattuti")
	lot.set_floors([Vector2i(20, 15), Vector2i(21, 15)], 4)
	check(lot.floors.get(Vector2i(20, 15)) == 4, "pavimento in marmo steso")

	print("== Incidente")
	lucia.interrupt()
	lucia.needs.vescica = 0.0
	sim_minutes(1.0)
	check(not lot.puddles.is_empty(), "pozzanghera creata")
	var pud: Vector2i = lot.puddles.keys()[0]
	lucia.enqueue(SimAction.clean(pud))
	sim_minutes(30.0)
	check(lot.puddles.is_empty(), "pozzanghera pulita")

	print("== Salvataggio")
	main.save_game()
	var walls_n := lot.walls.size()
	var furn_n := lot.furniture.size()
	var m := Game.money
	main.load_game()
	await get_tree().process_frame
	check(main.lot.walls.size() == walls_n, "muri ricaricati")
	check(main.lot.furniture.size() == furn_n, "oggetti ricaricati")
	check(Game.money == m, "soldi ricaricati")
	check(not Game.sims[0].job.is_empty(), "lavoro ricaricato")

	print("== Crea la tua famiglia")
	main.open_create_family(true)
	await get_tree().process_frame
	check(main._cas != null, "la schermata si apre")
	var cas: CreateFamily = main._cas
	cas._add_member()
	cas._apply("hair_style", "ricci")
	cas._apply("trait", "fifone")
	cas.members[cas.current].name = "Ottavina"
	cas._finish()
	await get_tree().process_frame
	check(main._cas == null and Game.sims.size() == 3, "famiglia di 3 creata (%d)" % Game.sims.size())
	var w: Sim = Game.sims.filter(func(s): return s.sim_name == "Ottavina")[0]
	check(w.look.hair_style == "ricci" and w.look.trait == "fifone", "aspetto e carattere applicati")
	main.save_game()
	main.load_game()
	await get_tree().process_frame
	w = Game.sims.filter(func(s): return s.sim_name == "Ottavina")[0]
	check(w.look.hair_style == "ricci" and w.look.skin is Color, "aspetto ricaricato dal salvataggio")
	check(SimLook.trait_fear(w.look) > 1.0, "il fifone ha più paura")

	print("== Popolese")
	var missing: Array = []
	for key in Lingua.data().frasi:
		for ph in Lingua.data().frasi[key]:
			for tok in str(ph.pop).split(" ", false):
				var word := tok.replace("!", "").replace("?", "").replace(".", "").replace(",", "")
				if not Lingua.data().parole.has(word):
					missing.append(word)
	check(missing.is_empty(), "ogni parola delle frasi è nel vocabolario %s" % str(missing))
	var no_audio: Array = []
	for voc in Lingua.data().parole.values():
		for syl in voc.sillabe:
			for tone in ["f", "r", "d"]:
				if not ResourceLoader.exists(Lingua.VOICE_DIR % [syl, tone]):
					no_audio.append(syl)
	check(no_audio.is_empty(), "ogni sillaba ha la sua voce %s" % str(no_audio))
	var st := Lingua.stream_for({"pop": "sula! kome ti?", "ita": "Ciao! Come stai?"})
	check(st.data.size() > 22050, "la frase \"sula! kome ti?\" dura %.2f s" % (st.data.size() / 44100.0))
	var rv := Lingua.stream_for({"pop": "sula!"}, true)
	var fw := Lingua.stream_for({"pop": "sula!"})
	check(rv.data.size() == fw.data.size(), "il sosia parla al contrario")
	check(Lingua.display({"pop": "mi... ti."}, true) == ".it ...im", "testo al contrario (%s)" % Lingua.display({"pop": "mi... ti."}, true))
	w.speak("chat")
	check(w._shout_text != "" and w._shout_sub.begins_with("("), "fumetto in Popolese con traduzione (%s %s)" % [w._shout_text, w._shout_sub])

	print("== Simulazione lunga (3 giorni, libero arbitrio)")
	Game.free_will = true
	sim_minutes(3 * 1440.0)
	var avg := 0.0
	for s in Game.sims:
		avg += s.mood()
	check(true, "nessun crash dopo 3 giorni, umore medio %.0f" % (avg / Game.sims.size()))

	DirAccess.remove_absolute(ProjectSettings.globalize_path(Game.SAVE_PATH))
	print("\nRisultato: %s" % ("TUTTO OK" if failures == 0 else "%d test falliti" % failures))
	get_tree().quit(1 if failures > 0 else 0)
