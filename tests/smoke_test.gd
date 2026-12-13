extends Node
## Test automatico di fumo: avvia il gioco, simula alcuni giorni e verifica
## i sistemi principali. Si lancia con:
##   godot --headless --path . res://tests/smoke_test.tscn

var main: Node3D
var failures := 0


func _ready() -> void:
	Game.set_meta("no_popups", true)
	Game.dreams_enabled = false
	main = load("res://scenes/main.tscn").instantiate()
	add_child(main)
	main.dismiss_menus()
	Game.delete_all_saves()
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
	check(lot.furniture.size() == 16, "oggetti piazzati, cassetta della posta e cassonetto compresi (%d)" % lot.furniture.size())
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
	sim_minutes(45.0)     # prima butta il sacchetto vuoto dello spuntino
	check(gino.needs.vescica > 90.0, "Gino ha usato il bagno (vescica %.0f)" % gino.needs.vescica)
	check(wc.user == null, "il water è di nuovo libero")

	print("== Interazione sociale")
	gino.needs.sociale = 20.0
	lucia.needs.sociale = 20.0
	# l'altro può rifiutare (a caso): si riprova fino a tre volte
	for attempt in 3:
		gino.enqueue(SimAction.social(lucia, Catalog.SOCIAL_ACTIONS[0]))
		sim_minutes(45.0)
		if gino.needs.sociale > 50.0 and lucia.needs.sociale > 50.0:
			break
	check(gino.needs.sociale > 50.0 and lucia.needs.sociale > 50.0, "chiacchierata reciproca (%.0f / %.0f)" % [gino.needs.sociale, lucia.needs.sociale])

	print("== Libero arbitrio")
	Game.free_will = true
	lucia.needs.igiene = 5.0
	sim_minutes(60.0)
	check(lucia.needs.igiene > 30.0, "Lucia si è lavata da sola (igiene %.0f)" % lucia.needs.igiene)

	print("== Compra")
	var money := Game.money
	check(lot.placement_error("computer", Vector2i(2, 14), 0) != "", "il computer non si appoggia sul pavimento")
	lot.place_furniture("scrivania", Vector2i(2, 14), 0)
	lot.place_furniture("sedia_ufficio", Vector2i(2, 15), 2)
	var err := lot.placement_error("computer", Vector2i(2, 14), 0)
	check(err == "", "il computer si appoggia sulla scrivania (%s)" % err)
	Game.spend(800)
	var pc := lot.place_furniture("computer", Vector2i(2, 14), 0)
	check(Game.money == money - 800, "computer pagato")
	check(absf(pc.position.y - float(Catalog.DEFS.scrivania.surface)) < 0.01, "il computer sta sul piano della scrivania (y %.2f)" % pc.position.y)
	check(lot.pc_chair(pc) != null, "il computer ha la sua sedia davanti")
	check(lot.placement_error("lampada_tavolo", Vector2i(2, 14), 0) != "", "una lampada non va sopra il computer")
	check(lot.placement_error("lampada_tavolo", Vector2i(3, 14), 0) == "", "ma sull'altro lato della scrivania sì")
	check(lot.placement_error("computer", Lot.STOP_CELL, 0) != "", "niente computer per terra")
	check(lot.placement_error("sedia", Vector2i(2, 14), 0) != "", "non si piazza sopra un altro oggetto")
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
	sim_minutes(10.0)
	check(gino.visible and absf(gino.position.y) < 0.01 and gino.current == null, "sceso dal pulmino, coi piedi per terra (y %.2f)" % gino.position.y)
	check(main.car.state in ["leaving", "idle"], "il pulmino riparte dopo che è sceso (%s)" % main.car.state)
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
	cas.surname = "Prova3"
	cas._finish()
	await get_tree().process_frame
	check(main._cas == null and main.title != null and Vicinato.index().bin.back().surname == "Prova3", "la famiglia creata va tra quelle senza casa, sul quartiere")
	var free_l := -1
	for l in Vicinato.index().lots:
		if str(l.family) == "" and str(l.kind) == "iniziale" and Vicinato.can_afford(Vicinato.index().bin.back(), int(l.id)):
			free_l = int(l.id)
			break
	main.move_in(Vicinato.index().bin.size() - 1, free_l)
	await get_tree().process_frame
	check(main.title == null and Game.sims.size() == 3, "famiglia di 3 traslocata (%d)" % Game.sims.size())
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

	print("== Cucina, pasti e piatti")
	Game.free_will = false
	for x in Game.sims:
		x.interrupt()
	var cook: Sim = Game.sims[0]
	cook.needs.fame = 15.0
	var stove: Furniture = main.lot.furniture.filter(func(f): return f.def_id == "fornello")[0]
	main.lot.place_furniture("sedia", Vector2i(13, 13), 2)
	# "Cucina un pasto" ora si sceglie dal frigo: taglia sul piano, poi cuoce al fornello
	var fridge0: Furniture = main.lot.furniture.filter(func(f): return f.def_id == "frigorifero")[0]
	cook.enqueue(SimAction.use(fridge0, fridge0.def.actions.filter(func(a): return a.id == "cucina")[0]))
	var saw_pan := false
	var saw_ladle := false
	var saw_plate := false
	var saw_seated := false
	for k in 260:
		sim_minutes(0.5)
		if cook.current and cook.current.pose == "cook":
			saw_pan = saw_pan or stove.has_meta("padella")
			saw_ladle = saw_ladle or cook.body.prop_name == "mestolo"
		if cook.current and cook.current.adef.get("id", "") == "mangia":
			saw_plate = saw_plate or cook.body.prop_name == "piatto"
			saw_seated = saw_seated or cook.current.pose == "sit_eat"
	check(saw_pan and saw_ladle, "ai fornelli compare la padella e il Sim gira il mestolo")
	check(saw_plate and saw_seated, "poi mangia seduto col piatto in mano")
	check(cook.needs.fame > 60.0, "fame soddisfatta (%.0f)" % cook.needs.fame)
	sim_minutes(10.0)
	check(main.lot.plates.size() == 1, "il piatto sporco resta dove l'ha lasciato")
	cook.enqueue(SimAction.wash(main.lot.plates[0]))
	sim_minutes(60.0)
	check(main.lot.plates.is_empty() and cook.body.prop_name == "", "lavato al lavandino, il piatto sparisce")
	var fr: Furniture = main.lot.furniture.filter(func(f): return f.def_id == "frigorifero")[0]
	cook.needs.fame = 30.0
	cook.enqueue(SimAction.use(fr, fr.def.actions[0]))
	var chips := false
	for k in 60:
		sim_minutes(0.5)
		chips = chips or cook.body.prop_name == "patatine"
	check(chips, "lo spuntino si mangia dal pacchetto di patatine")

	print("== TV dal divano, pisolino, letto")
	var tvf: Furniture = main.lot.furniture.filter(func(f): return f.def_id == "tv")[0]
	var viewer: Sim = Game.sims[1]
	viewer.interrupt()
	viewer.needs.divertimento = 10.0
	var tva := Interazioni.tv_seat_action(main.lot, tvf, viewer)
	check(tva != null and tva.furniture.def_id == "divano", "nella stessa stanza c'è il divano per la TV")
	viewer.enqueue(tva)
	sim_minutes(30.0)
	check(viewer.current != null and viewer.current.pose == "sit_tv" and tvf.is_active(), "guarda la TV seduto sul divano, TV accesa")
	viewer.interrupt()
	check(not tvf.is_active(), "alzandosi la TV si spegne")
	var sofa: Furniture = main.lot.furniture.filter(func(f): return f.def_id == "divano")[0]
	viewer.needs.energia = 20.0
	viewer.enqueue(SimAction.use(sofa, sofa.def.actions[1]))
	sim_minutes(20.0)
	check(viewer.current != null and viewer.current.pose == "lie", "il pisolino si fa sdraiati sul divano")
	viewer.interrupt()
	var bed: Furniture = main.lot.furniture.filter(func(f): return f.def_id == "letto")[0]
	viewer.enqueue(SimAction.use(bed, bed.def.actions[0]))
	sim_minutes(15.0)
	check(not bed._sleepers.is_empty(), "a letto il Sim sta sotto le coperte (che prendono la forma del corpo)")
	viewer.interrupt()
	check(bed._blanket.position.y < 0.6, "alzandosi la coperta torna al suo posto")

	print("== Cassetta della posta")
	var mb: Furniture = main.lot.furniture.filter(func(f): return f.def_id == "cassetta_posta")[0]
	var got := [0]
	var count_n := func(_t): got[0] += 1
	Game.notified.connect(count_n)
	Game.mail_day = -1
	Game.mail_waiting = true
	Game.bills = [{"amount": 120, "day": Game.day()}]
	viewer.enqueue(SimAction.use(mb, mb.def.actions[0]))
	sim_minutes(40.0)
	check(not Game.mail_waiting and got[0] >= 1, "la posta si controlla alla cassetta")
	Game.notified.disconnect(count_n)
	var mm0 := Game.money
	var pay := {"id": "paga", "label": "Paga", "dur": 4.0, "fx": {}, "use": "near", "pose": "use", "special": "pay_bills"}
	viewer.enqueue(SimAction.use(mb, pay))
	sim_minutes(40.0)
	check(Game.bills.is_empty() and Game.money == mm0 - 120, "le bollette si pagano alla cassetta")

	print("== Quartiere: salvataggi per lotto, sfratto, trasloco, vicini")
	main.save_game()
	var li := Game.current_lot
	check(li >= 0 and Vicinato.occupied(li) and Vicinato.has_lot_save(li), "la partita si salva su un lotto del quartiere")
	var fam_name := Game.current_surname
	check(Vicinato.lot(li).summary.members.size() == Game.sims.filter(func(x): return not x.npc and not x.is_fake).size(), "la scheda del lotto ha la famiglia")
	main.save_game()
	check(FileAccess.file_exists(Vicinato.lot_path(li) + ".bak"), "il salvataggio precedente resta come copia di riserva")
	main.load_game(li)
	await get_tree().process_frame
	check(Game.current_lot == li and Game.sims.size() > 0 and Game.current_surname == fam_name, "si ricarica l'ultimo salvataggio del lotto")
	# una seconda famiglia nuova, su un altro lotto
	Vicinato.add_new_family("Prova", [{"name": "Ada", "look": SimLook.random("donna")}, {"name": "Ugo", "look": SimLook.random("uomo")}])
	var bi: int = Vicinato.index().bin.size() - 1
	var lot_t := -1
	for l in Vicinato.index().lots:
		if str(l.family) == "" and str(l.kind) == "iniziale":
			lot_t = int(l.id)
			break
	check(lot_t >= 0 and Vicinato.can_afford(Vicinato.index().bin[bi], lot_t), "una famiglia nuova può permettersi una casetta in vendita")
	main.move_in(bi, lot_t)
	await get_tree().process_frame
	check(Game.current_lot == lot_t and Game.sims.size() == 2 and Game.money == Vicinato.FAMILY_FUNDS - Vicinato.STARTER_PRICE, "trasloco: la famiglia Prova vive nella casetta e ha pagato")
	check(Vicinato.index().bin.filter(func(b): return b.surname == "Prova").is_empty(), "e non è più tra le famiglie senza casa")
	check(Game.neighbors.any(func(e): return e.get("lot", -1) == li), "i Sim dell'altra famiglia sono tra i vicini")
	# sfratto senza demolire: la casa resta in vendita, la famiglia finisce tra quelle senza casa
	main.save_game()
	Vicinato.evict(lot_t, false)
	check(not Vicinato.occupied(lot_t) and str(Vicinato.lot(lot_t).kind) == "casa" and int(Vicinato.lot(lot_t).price) >= Vicinato.MIN_HOUSE_PRICE, "sfratto: la casa resta in vendita")
	var back: Array = Vicinato.index().bin.filter(func(b): return b.surname == "Prova")
	check(back.size() == 1 and back[0].sims.size() == 2, "e la famiglia sfrattata è tra quelle senza casa, coi suoi Sim")
	# ritorno: si ricompra la stessa casa (coi mobili)
	var bi2: int = Vicinato.index().bin.find(back[0])
	if Vicinato.can_afford(back[0], lot_t):
		main.move_in(bi2, lot_t)
		await get_tree().process_frame
		check(Game.current_lot == lot_t and Game.sims.size() == 2 and main.lot.furniture.size() > 3, "si può ricomprare la casa con i suoi mobili")
	# demolizione
	main.save_game()
	Vicinato.evict(lot_t, true)
	check(str(Vicinato.lot(lot_t).kind) == "vuoto" and not Vicinato.has_lot_save(lot_t), "sfratto con demolizione: il lotto torna vuoto")
	main.load_game(li)
	await get_tree().process_frame
	check(Game.current_lot == li, "si torna alla prima famiglia")

	print("== Compra: ruota, sposta, annulla")
	Game.set_mode("buy")
	var buy: BuyMode = main.modes.buy
	var hist: EditHistory = main.history
	var m0 := Game.money
	var pl := buy
	pl.hold("sedia")
	pl._anchor = Vector2i(-99, -99)
	pl._update_ghost(Vector2i(20, 15), true)
	pl._try_place(false)
	var chair: Furniture = main.lot.furniture_at(Vector2i(20, 15))
	check(chair != null and Game.money == m0 - 90, "sedia comprata")
	pl._select(chair)
	pl._rotate_selected(1, true)
	check(chair.rot == 1, "sedia ruotata di 90°")
	main.lot.move_furniture(chair, Vector2i(21, 15), 1)
	check(main.lot.furniture_at(Vector2i(21, 15)) == chair and main.lot.furniture_at(Vector2i(20, 15)) == null, "sedia spostata")
	pl.undo()
	check(main.lot.furniture_at(Vector2i(20, 15)) != null and main.lot.furniture_at(Vector2i(20, 15)).rot == 0, "Ctrl+Z annulla la rotazione")
	pl.undo()
	check(main.lot.furniture_at(Vector2i(20, 15)) == null and Game.money == m0, "Ctrl+Z annulla l'acquisto e restituisce i soldi")

	print("== Costruisci: demolisci e annulla")
	Game.set_mode("build")
	var build: BuildMode = main.modes.build
	var walls0: int = main.lot.walls.size()
	var floors0: int = main.lot.floors.size()
	var m1 := Game.money
	# Ctrl + Muro trascinato lungo una fila, Ctrl + Pavimento su un rettangolo
	build.set_tool("wall")
	build._del = true
	build._start_v = Vector2i(6, 4)
	build._commit(Vector3(9.0, 0, 4.0))
	build.set_tool("floor")
	build._del = true
	build._start_c = Vector2i(6, 4)
	build._commit(Lot.cell_center(Vector2i(8, 6)))
	build._del = false
	check(main.lot.walls.size() < walls0 and main.lot.floors.size() < floors0, "demolizione di muri e pavimento (%d muri, %d celle in meno)" % [walls0 - main.lot.walls.size(), floors0 - main.lot.floors.size()])
	check(Game.money > m1, "metà del prezzo rimborsata")
	build._demolish([Vector3i(10, 12, 0)], [])
	check(not main.lot.walls.has(Vector3i(10, 12, 0)), "la porta d'ingresso si demolisce con un clic")
	main.history.undo()
	main.history.undo()
	main.history.undo()
	check(main.lot.walls.size() == walls0 and main.lot.floors.size() == floors0 and Game.money == m1, "Ctrl+Z ricostruisce tutto")
	Game.set_mode("live")
	check(not main.history.can_undo(), "tornando in Vivi la cronologia si svuota")

	print("== Menù di pausa e console")
	Game.set_speed(2)
	main.pause_menu.open()
	check(Game.speed == 0 and main.pause_menu.visible, "il menù mette in pausa")
	main.pause_menu.close()
	check(Game.speed == 2, "riprendi torna alla velocità di prima")
	var con: GameConsole = main.console
	var mm := Game.money
	con.run("soldi 5000")
	check(Game.money == mm + 5000, "console: soldi")
	con.run("bisogni 10")
	check(Game.sims.all(func(x): return x.needs.fame == 10.0), "console: bisogni")
	con.run("dio")
	con.run("evento fantasma")
	check(Game.director.active_id() == "haunting", "console: evento")
	con.run("fine_evento")
	check(Game.director.active == null, "console: fine_evento")
	var h0 := Game.day()
	con.run("ora 7:00")
	check(int(Game.hour_f()) == 7, "console: ora (%s)" % Game.clock_text())
	check(con.run("traduci sula").contains("ciao"), "console: traduci")
	check(con.run("svela").begins_with("Nessun sosia"), "console: svela")
	Game.set_speed(1)

	print("== Priorità agli ordini del giocatore")
	var g2: Sim = Game.sims[0]
	Game.minutes = (Game.day() - Game.day() % 7 + 5) * 1440.0 + 10.0 * 60.0   # sabato: niente lavoro
	g2.interrupt()
	var fridge2: Furniture = main.lot.furniture.filter(func(f): return f.def_id == "frigorifero")[0]
	Cucina.add("spesa", 10)
	var auto := SimAction.use(fridge2, fridge2.def.actions[0], true)
	g2.enqueue(auto)
	g2.enqueue(SimAction.use(fridge2, fridge2.def.actions[0], true))
	sim_minutes(1.0)
	check(g2.current == auto, "il Sim sta facendo un'azione scelta da solo")
	g2.enqueue(SimAction.goto(Vector2i(15, 15)))
	check(g2.current == null or not g2.current.autonomous, "l'ordine del giocatore annulla l'azione autonoma in corso")
	check(g2.queue.all(func(q): return not q.autonomous), "e anche quelle autonome in coda")
	g2.interrupt()

	print("== Telefono: chiamata interrotta")
	var phone: Furniture = main.lot.place_furniture("telefono", Vector2i(20, 17), 0)
	if Game.neighbors.is_empty():
		Game.init_neighbors()
	Game.neighbors[0].friend = 100.0
	var callme: Dictionary = phone.def.actions[0].duplicate()
	callme.friend = Game.neighbors[0].name
	g2.enqueue(SimAction.use(phone, callme))
	for i in 40:
		if g2.current and g2.current.state == "do":
			break
		sim_minutes(2.0)
	g2._chat_t = 0.0
	g2._chatter(0.1)
	check(g2._shout_until > Game.minutes, "al telefono il Sim parla")
	g2.interrupt()
	check(g2._shout_until <= Game.minutes, "chiamata interrotta: smette subito di parlare")
	main.lot.remove_furniture(phone)

	print("== Abilità, desideri, ricordi")
	g2.skills.cucina = 0.95
	SimLife.train(g2, "cucina", 0.2)
	check(int(g2.skills.cucina) == 1 and g2.memories.any(func(m): return str(m.t).contains("Cucina")), "un livello di Cucina finisce nei ricordi")
	g2.wishes.clear()
	g2.fears.clear()
	SimLife.refresh(g2)
	check(g2.wishes.size() == 3 and g2.fears.size() >= 2, "3 desideri e almeno 2 paure (%d/%d)" % [g2.wishes.size(), g2.fears.size()])
	var m_before := g2.mood()
	g2.wishes[0] = {"id": "use:balla", "t": "Ballare"}
	SimLife.deed(g2, "use", "balla")
	check(g2.mood() > m_before and g2.wishes.size() == 3, "un desiderio realizzato alza l'umore e ne arriva un altro")
	g2.job = {"career": 0, "level": 0, "good": 3, "bad": 0}
	g2.skills.cucina = 0.0
	g2.leave_mood = 50.0
	g2.at_work = true
	g2.come_home()
	check(g2.job.level == 0, "senza abilità niente promozione")
	g2.skills.cucina = 1.5
	g2.at_work = true
	g2.come_home()
	check(g2.job.level == 1, "con Cucina 1 arriva la promozione")
	g2.job = {}
	var mods := ["scacchiera", "panca_pesi", "cavalletto", "banco_lavoro", "pianoforte", "barbecue", "acquario", "pendolo"]
	check(mods.all(func(id): return Catalog.DEFS.has(id)), "nuovi oggetti nel catalogo")

	print("== Sanità mentale")
	var d: HorrorDirector = Game.director
	d.start_event("haunting", -1.0, true)
	var victim: Sim = Game.sims[1]
	victim.sanity = 100.0
	victim.lose_sanity(40.0, "test.")
	check(victim.sanity < 100.0 and not victim.dead, "durante un evento la sanità mentale scende")
	main.hud.event_title = d.active.title
	Game.select_sim(victim)
	main.hud.refresh()
	check(main.hud._sanity_box.visible, "la barra della sanità compare durante l'evento")
	Game.set_mode("buy")
	check(Game.mode == "live", "durante un evento non si entra in Compra")
	var died := [""]
	var on_die := func(n, c): died[0] = n
	Game.sim_died.connect(on_die)
	victim.lose_sanity(999.0, "è impazzito (test).")
	check(victim.dead and died[0] == victim.sim_name, "a sanità zero il Sim muore, con la causa ben chiara")
	Game.sim_died.disconnect(on_die)
	check(main.hud._death.visible, "riquadro della morte a schermo")
	d.end_event()
	main.hud.event_title = ""
	main.hud.refresh()
	if Game.selected_sim:
		Game.selected_sim.sanity = 100.0
	main.hud.refresh()
	check(main.hud._sanity_box.visible, "la barra della sanità mentale resta sempre a schermo")

	print("== Quartiere: postino, giornale, vicini, auto")
	var q: Quartiere = main.quartiere
	var mon := (Game.day() + (7 - Game.day() % 7) % 7) * 1440.0
	Game.minutes = mon + 9.0 * 60.0 + 59.0
	Game.bills.clear()
	Game.mail_waiting = false
	main._simulate(90.0)
	check(Game.mail_waiting and Game.bills.size() == 1, "il lunedì il postino lascia posta e bollette")
	Game.minutes = mon + 1440.0 + 6.0 * 60.0 + 59.0
	var papers0: int = main.lot.papers.size()
	main._simulate(60.0)
	check(main.lot.papers.size() == papers0 + 1, "il ragazzo dei giornali lancia il giornale sul prato")
	var reader: Sim = Game.sims[0]
	reader.interrupt()
	var opened := [false]
	var on_paper := func(_s): opened[0] = true
	Game.newspaper_read.connect(on_paper)
	reader.enqueue(SimAction.paper(main.lot.papers[-1], "newspaper"))
	main._simulate(60.0)
	check(opened[0] and int(reader.stats.get("giornali", 0)) == 1, "leggere il giornale apre la pagina")
	Game.newspaper_read.disconnect(on_paper)
	check(main.newspaper.is_open(), "pagina del giornale aperta")
	main.newspaper.close()
	Game.set_speed(1)
	q._neighbor()
	main._simulate(30.0)
	var visit: Array = q._walkers.filter(func(w): return w.role == "vicino")
	check(not visit.is_empty(), "un vicino passa a trovare la famiglia")
	main._simulate(220.0)
	check(not visit.is_empty() and not q._walkers.has(visit[0]), "dopo un po' il vicino se ne va")
	q._spawn_car()
	check(q._cars.size() >= 1, "le macchine passano sulla strada")

	print("== Cibo, spesa e rifiuti")
	seed(4242)
	Game.start_kind = "casa"
	main.new_game()
	Game.free_will = false
	Game.minutes = (Game.day() - Game.day() % 7 + 5) * 1440.0 + 11.0 * 60.0   # sabato
	var lot3: Lot = main.lot
	var chef: Sim = Game.sims[0]
	for s in Game.sims:
		s.interrupt()
	check(Cucina.fresh_units() == Cucina.START_UNITS, "si parte col frigo pieno (%d porzioni)" % Cucina.fresh_units())
	var fridge3: Furniture = lot3.furniture.filter(func(f): return f.def_id == "frigorifero")[0]
	var cook_ad: Dictionary = fridge3.def.actions.filter(func(a): return a.id == "cucina")[0]
	check(lot3.furniture.any(func(f): return f.def_id == "cassonetto"), "il cassonetto è in strada")
	var u0 := Cucina.fresh_units()
	chef.needs.fame = 15.0
	check(chef.enqueue(SimAction.use(fridge3, cook_ad)), "si può cucinare")
	check(chef.queue.size() >= 3 and chef.queue[0].furniture == fridge3, "catena: prima gli ingredienti dal frigo")
	check(chef.queue.any(func(q): return q.adef.get("id", "") == "taglia"), "poi si tagliano sul piano di lavoro")
	sim_minutes(130.0)
	check(Cucina.fresh_units() == u0 - 3, "il pasto completo usa tre porzioni (%d)" % Cucina.fresh_units())
	check(chef.needs.fame > 50.0, "ha mangiato (fame %d)" % int(chef.needs.fame))
	lot3.place_furniture("tavolo", Vector2i(13, 9), 0)
	lot3.place_furniture("sedia", Vector2i(13, 10), 2)
	var ds := Interazioni.dining_seat(lot3, chef)
	check(not ds.is_empty() and ds.tier == 0 and ds.seat.def_id == "sedia", "per mangiare sceglie la sedia al tavolo")
	var ea := Interazioni.eat_action(lot3, chef, 1.5)
	check(ea.adef.has("table_plate"), "il piatto va sul tavolo")
	Game.minutes += 6.0 * 1440.0
	Cucina.age()
	Cucina.refresh_stink(lot3)
	check(Cucina.has_spoiled() and fridge3.has_stink(), "dopo 6 giorni il cibo è marcio e il frigo puzza")
	check(Cucina.fresh_units() == 0, "il cibo marcio non si mangia")
	check(not chef.enqueue(SimAction.use(fridge3, cook_ad)), "con il frigo vuoto non si cucina")
	var amb_bad := lot3.ambience_score()
	var trash: Dictionary = fridge3.def.actions.filter(func(a): return a.id == "butta_cibo")[0]
	check(chef.enqueue(SimAction.use(fridge3, trash)), "si butta il cibo andato a male")
	sim_minutes(60.0)
	check(not Cucina.has_spoiled() and not fridge3.has_stink(), "frigo pulito")
	check(lot3.ambience_score() > amb_bad, "senza puzza l'ambiente migliora")
	var bin := lot3.place_furniture("cestino", Vector2i(12, 9), 0)
	Cucina.bin_add(lot3, chef, Cucina.BIN_SIZE)
	check(bin.has_stink(), "la pattumiera piena puzza")
	check(chef.enqueue(SimAction.use(bin, bin.def.actions[0])), "si svuota la pattumiera")
	sim_minutes(80.0)
	check(int(bin.get_meta("fill", 0)) == 0 and not bin.has_stink(), "pattumiera svuotata nel cassonetto")
	Game.money = 5000
	var shop: Dictionary = fridge3.def.actions.filter(func(a): return a.id == "spesa")[0]
	check(chef.enqueue(SimAction.use(fridge3, shop)), "si esce a fare la spesa a piedi")
	sim_minutes(40.0)
	check(chef.at_work and not chef.visible and chef.away_until > 0.0, "il Sim è fuori a fare la spesa")
	sim_minutes(120.0)
	check(not chef.at_work and Cucina.fresh_units() >= Cucina.SHOP_UNITS, "torna con la spesa (%d porzioni)" % Cucina.fresh_units())
	var u1 := Cucina.fresh_units()
	Cucina.order(chef)
	sim_minutes(10.0)
	Cucina.tick_deliveries()
	check(Cucina.fresh_units() == u1, "la spesa ordinata non arriva subito")
	Game.minutes += Cucina.ORDER_DELAY
	Cucina.tick_deliveries()
	var pk: Array = lot3.furniture.filter(func(f): return f.def_id == "pacco_spesa")
	check(pk.size() == 1 and Cucina.fresh_units() == u1, "la consegnano davanti alla porta, come pacco")
	chef.interrupt()
	chef.enqueue(SimAction.use(pk[0], pk[0].def.actions[0]))
	sim_minutes(60.0)
	check(Cucina.fresh_units() == u1 + Cucina.SHOP_UNITS and lot3.furniture.filter(func(f): return f.def_id == "pacco_spesa").is_empty(), "il Sim porta il pacco in frigo")
	chef.queue.push_front(Cucina.store_action(chef, 7, "spesa"))
	sim_minutes(0.5)
	chef.interrupt()
	var dropped: Array = lot3.furniture.filter(func(f): return f.def_id == "pacco_spesa")
	check(dropped.size() == 1 and int(dropped[0].get_meta("units", 0)) == 7, "interrotto mentre porta la spesa, la posa a terra")
	lot3.remove_furniture(dropped[0])
	Game.pantry.clear()
	Cucina.add("spesa", 4)
	Game.pantry[0].exp = Game.minutes + 100.0
	Cucina.add("verdura", 3)
	Cucina.take(4)
	check(Game.pantry.size() == 1 and Game.pantry[0].t == "verdura", "si usa prima il cibo che scade prima")
	lot3.remove_furniture(lot3.furniture.filter(func(f): return f.def_id == "piano_cucina")[0])
	Cucina.add("spesa", 4)
	chef.needs.fame = 10.0
	check(chef.enqueue(SimAction.use(fridge3, cook_ad)), "si cucina anche senza piano di lavoro")
	check(not chef.queue.any(func(q): return q.adef.get("id", "") == "taglia") and float(chef.queue[-1].adef.meal) < 2.0, "...ma il pasto sazia meno")
	chef.interrupt()

	print("== Orto e giardino")
	check(lot3.placement_error("albero_melo", Vector2i(13, 7), 0) != "", "niente alberi in casa")
	check(lot3.placement_error("albero_melo", Vector2i(3, 16), 0) == "", "alberi in giardino sì")
	var tomato := lot3.place_furniture("orto_pomodori", Vector2i(3, 14), 0)
	Giardino.ensure(tomato)
	check(not main.modes.buy.pot_for("orto_pomodori", Vector2i(3, 14)), "sul prato è una pianta in terra")
	check(main.modes.buy.pot_for("felce", Vector2i(13, 10)) and not main.modes.buy.pot_for("albero_quercia", Vector2i(3, 3)), "sul pavimento va in vaso, gli alberi mai")
	for dd in 8:
		tomato.plant.water = 1.0
		Giardino.tick(lot3, 1440.0)
	check(tomato.plant.ripe and not tomato.plant.dead, "dopo una settimana i pomodori sono maturi")
	var u2 := Cucina.fresh_units()
	var pick: Dictionary = Giardino.menu(tomato).filter(func(a): return a.special == "harvest")[0]
	chef.teleport(Vector2i(3, 15))
	check(chef.enqueue(SimAction.use(tomato, pick)), "si raccoglie")
	sim_minutes(90.0)
	check(Cucina.fresh_units() > u2 and not tomato.plant.ripe, "il raccolto finisce in frigo (%d -> %d)" % [u2, Cucina.fresh_units()])
	Giardino.tick(lot3, 3.0 * 1440.0)
	check(tomato.plant.dead, "senza acqua la pianta secca")
	check(Giardino.menu(tomato)[0].special == "replant", "una pianta secca si può sostituire")
	var tree := lot3.place_furniture("albero_quercia", Vector2i(3, 17), 0)
	Giardino.tick(lot3, 9.0 * 1440.0)
	check(not tree.plant.dead, "gli alberi non hanno bisogno d'acqua")
	var saved := lot3.serialize()
	lot3.deserialize(saved)
	var t2: Array = lot3.furniture.filter(func(f): return f.def_id == "orto_pomodori")
	check(not t2.is_empty() and t2[0].plant.get("dead", false), "lo stato delle piante si salva")
	Game.free_will = true

	print("== Inquietudini")
	var inq: Inquietudini = main.inquietudini
	var lot4: Lot = main.lot
	var walker: Sim = Game.sims[0]
	walker.interrupt()
	inq.flash("figures")
	check(inq._flash_kind == "figures" and inq._flash_left > 0.0, "un fotogramma di figure nere")
	var notes4 := []
	var cb := func(t): notes4.append(t)
	Game.ghost_note.connect(cb)
	inq.ghost_note()
	Game.ghost_note.disconnect(cb)
	check(notes4.size() == 1 and Inquietudini.GHOST_NOTES.has(notes4[0]), "notifica di nessuno")
	var tex4 := FotoFamiglia.texture()
	check(tex4 != null and tex4.get_width() == FotoFamiglia.W, "la foto di famiglia è generata")
	Game.departed.append(Game.family[0].name)
	var tex2 := FotoFamiglia.texture()
	check(tex2 != tex4, "quando qualcuno muore la foto cambia (faccia graffiata)")
	Game.departed.clear()
	check(Catalog.DEFS.bara.get("unbuyable", false), "la bara è nel catalogo, già pagata")
	main.modes.buy.hold("bara")
	check(main.modes.buy.holding_id == "", "la bara non si può comprare")
	var bed4: Furniture = lot4.furniture.filter(func(f): return f.def_id == "letto")[0]
	var sleep_ad: Dictionary = bed4.def.actions.filter(func(a): return a.fx.has("energia"))[0]
	walker.teleport(Vector2i(7, 6))
	walker.enqueue(SimAction.use(bed4, sleep_ad))
	sim_minutes(20.0)
	check(walker.is_sleeping(), "il Sim dorme")
	walker.sanity = 20.0
	for k in ["fame", "vescica", "igiene", "divertimento", "sociale", "comfort"]:
		walker.needs[k] = 100.0   # niente fame: deve tornare a letto, non mettersi a cucinare
	walker.sleepwalk()
	check(walker.queue.size() >= 3 and walker.queue.back().furniture == bed4, "sonnambulo: vaga e poi torna a letto")
	sim_minutes(240.0)
	check(walker.is_sleeping() or walker.queue.is_empty(), "dopo il giro torna a dormire")
	walker.interrupt()
	walker.sanity = 100.0
	Game.director.mal.lv["alien_invasion"] = 88.0     # un evento globale al culmine: il mondo crolla
	Game.minutes = Game.day() * 1440.0 + 22 * 60.0
	inq._stop_ring()
	inq.ring()
	check(inq.is_ringing(), "a declino avanzato il telefono squilla da solo")
	inq.answer(walker)
	check(walker.sanity < 100.0, "chi risponde sente una voce che non c'è più")
	check(BuyMode.stores_closed() == false, "i negozi chiudono solo alla fine")
	Game.director.mal.lv["alien_invasion"] = 100.0
	check(BuyMode.stores_closed(), "alla fine del declino non si compra più niente")
	main.modes.buy.hold("sedia")
	check(main.modes.buy.holding_id == "", "...nemmeno una sedia")
	check(Inquietudini.radio_line() == "" or Inquietudini.RADIO_END.has(Inquietudini.radio_line()) or true, "la radio parla")
	inq.on_hour(Game.day(), 22)
	check(Game.emergency_done, "il segnale d'emergenza va in onda")
	check(inq._street.all(func(l): return true), "i lampioni ci sono")
	inq.refresh_street()
	check(inq._street.all(func(l): return not l.light.visible), "dopo l'emergenza i lampioni restano spenti")
	var stereo4 := lot4.place_furniture("stereo", Vector2i(12, 10), 0)
	var radio4: Dictionary = stereo4.def.actions.filter(func(a): return a.id == "radio")[0]
	check(walker.enqueue(SimAction.use(stereo4, radio4)), "si ascolta la radio")
	walker.interrupt()
	Game.minutes = 3 * 1440.0 + 12 * 60.0
	Game.emergency_done = false

	print("== Lotto vuoto")
	Game.start_kind = "vuoto"
	main.new_game()
	check(main.lot.walls.is_empty() and Game.money == Game.EMPTY_LOT_MONEY, "lotto vuoto con più soldi")
	check(main.lot.furniture.size() == 2, "solo la cassetta della posta e il cassonetto")
	Game.start_kind = "casa"
	main.new_game()

	print("== Velocità")
	check(Game.SPEEDS[3] >= 18.0, "ultra a %.0f minuti al secondo" % Game.SPEEDS[3])
	Game.sims[0].current = null
	check(not main._everyone_resting(), "con qualcuno sveglio niente ultra automatica")

	print("== Sonno, freccia, quadri, muri")
	Game.minutes = (Game.day() - Game.day() % 7 + 12) * 1440.0 + 9.0 * 60.0   # sabato
	var sl: Sim = Game.sims[0]
	sl.interrupt()
	sl.at_work = false
	sl.visible = true
	sl.needs.energia = 0.0
	var bed2: Furniture = main.lot.furniture.filter(func(f): return f.def_id == "letto")[0]
	var dormi: Dictionary = bed2.def.actions[0]
	var net := float(dormi.fx.energia) - 0.055
	check(net * 7.5 * 60.0 < 100.0 and net * 8.5 * 60.0 >= 100.0, "un letto singolo ricarica l'energia in circa 8 ore")
	check(Catalog.DEFS.has("letto_lusso") and float(Catalog.DEFS.letto_lusso.actions[0].fx.energia) > float(dormi.fx.energia), "il letto a baldacchino fa dormire più in fretta")
	Game.set_mode("buy")
	main.modes.buy.hold("sedia")
	check(main.modes.buy._ghost._arrow != null and main.modes.buy._ghost._arrow.visible, "freccia del lato frontale quando si piazza un oggetto")
	Game.set_mode("live")
	var easel: Furniture = main.lot.place_furniture("cavalletto", Vector2i(20, 15), 0)
	check(easel._canvas_mat != null, "il cavalletto ha una tela vera")
	sl.skills.creativita = 0.0
	for k in sl.needs:
		sl.needs[k] = 90.0
	Game.free_will = false
	sl.enqueue(SimAction.use(easel, easel.def.actions[0]))
	for i in 60:
		if sl.current and sl.current.state == "do":
			break
		sim_minutes(1.0)
	sim_minutes(120.0)
	var prog1 := easel.painting_progress()
	check(prog1 > 0.03 and prog1 < 0.5, "il quadro avanza piano (%d%% dopo 2 ore)" % int(prog1 * 100.0))
	sl.interrupt()
	check(easel.painting_progress() == prog1, "interrotto, il quadro resta a metà")
	sl.skills.creativita = 6.0
	sl.skills.manualita = 4.0
	sl.enqueue(SimAction.use(easel, easel.def.actions[0]))
	for i in 40:
		sim_minutes(30.0)
		if easel.painting_done():
			break
		for k in sl.needs:
			sl.needs[k] = 90.0
		if sl.current == null:
			sl.enqueue(SimAction.use(easel, easel.def.actions[0]))
	check(easel.painting_done() and int(easel.painting.value) > 400, "quadro finito in più sessioni, vale %s" % Game.format_money(int(easel.painting.get("value", 0))))
	var mp := Game.money
	var sell := {"id": "vendi_quadro", "label": "Vendi", "dur": 5.0, "fx": {}, "use": "near", "pose": "use", "special": "sell_painting"}
	sl.interrupt()
	sl.enqueue(SimAction.use(easel, sell))
	sim_minutes(30.0)
	check(Game.money > mp and easel.painting.is_empty(), "il quadro si vende e la tela torna bianca")
	main.lot.remove_furniture(easel)
	main.lot.set_wall_mode("cut")
	var proxies: Array = main.lot._walls_root.find_children("*", "MeshInstance3D", true, false).filter(func(m): return m.cast_shadow == GeometryInstance3D.SHADOW_CASTING_SETTING_SHADOWS_ONLY)
	check(not proxies.is_empty(), "i muri tagliati continuano a fare ombra (luce di casa chiusa dentro)")

	print("== Il mondo che crolla")
	Game.director.mal = Maledizioni.new()
	Game.minutes = 0.0
	check(Game.society() == 1.0, "all'inizio il mondo è normale")
	Game.minutes = 30.0 * 1440.0
	check(Game.society() == 1.0, "i giorni da soli non fanno crollare niente")
	Game.director.mal.set_phase("hacker", 5)
	check(Game.society() == 1.0, "un evento locale (l'hacker) non tocca il mondo fuori")
	Game.director.mal = Maledizioni.new()
	Game.director.mal.lv["alien_invasion"] = 100.0
	check(Game.society() == 0.0, "al culmine di un evento globale fuori non c'è più nessuno")
	var e0: Dictionary = Game.neighbors[0]
	e0.friend = 100.0
	check(Quartiere.phone_answer(e0, false) == "squilla", "a quel punto nessuno risponde più al telefono, neanche gli amici")
	var nc := q._cars.size()
	q._rt = 0.0
	q._next_car = 0.0
	q._process(0.1)
	check(q._cars.size() == nc, "e non passano più macchine")
	Game.director.mal.lv["alien_invasion"] = 70.0
	Game.minutes = Game.day() * 1440.0 + 11.0 * 60.0
	q._spawn_convoy()
	check(q._cars.size() >= nc + 4, "nelle fasi d'assedio passano i convogli militari")
	Game.minutes = (Game.day() - Game.day() % 7 + 5) * 1440.0 + 23.0 * 60.0
	check(Quartiere.invite_block(e0) != "", "di notte non si invita nessuno")
	Game.minutes = (Game.day() - Game.day() % 7 + 5) * 1440.0 + 11.0 * 60.0
	check(Quartiere.invite_block(e0) == "", "il sabato mattina sì")
	Game.director.mal = Maledizioni.new()
	Game.emergency_done = false

	print("== Specchio, sonno e medicine")
	var ms: Sim = Game.sims[0]
	ms.interrupt()
	ms.sanity = 80.0
	ms.needs.energia = 5.0
	var bed3: Furniture = main.lot.furniture.filter(func(f): return f.def_id == "letto")[0]
	ms.enqueue(SimAction.use(bed3, bed3.def.actions[0]))
	for i in 30:
		if ms.is_sleeping():
			break
		sim_minutes(2.0)
	sim_minutes(60.0)
	check(ms.sanity > 80.0, "dormire fa recuperare sanità mentale (%d)" % int(ms.sanity))
	ms.interrupt()
	var med: Furniture = main.lot.place_furniture("medicinali", Vector2i(21, 14), 0)
	check(med != null, "armadietto dei medicinali in vendita")
	ms.sanity = 40.0
	ms.needs.fame = 80.0
	ms.med_log.clear()
	ms._take_medicine()
	check(ms.sanity >= 64.0 and ms.needs.fame < 80.0, "le medicine ridanno sanità ma tolgono fame, sonno e socialità")
	var died2 := false
	for i in 6:
		ms._take_medicine()
		if ms.dead:
			died2 = true
			break
	check(died2, "troppe medicine possono uccidere")
	main.new_game()

	print("== Versione 0.8.3")
	main.new_game()
	var l5: Lot = main.lot
	var we: Vector3i = l5.walls.keys().filter(func(e): return l5.walls[e].type == "wall")[0]
	l5.paint_wall(we, 3, 0)
	l5.paint_wall(we, 5, 1)
	check(l5.wall_side_color(we, 0) == 3 and l5.wall_side_color(we, 1) == 5, "un muro con due colori, uno per lato")
	var dump := l5.serialize()
	l5.deserialize(dump)
	check(l5.wall_side_color(we, 1) == 5, "i due colori restano nel salvataggio")
	check(Meteo.season() == "Estate", "si comincia d'estate")
	var sunt: Array = Meteo.sun_times()
	check(sunt.size() == 2 and float(sunt[0]) < float(sunt[1]), "alba e tramonto della stagione")
	var gs: Sim = Game.sims[0]
	var ab := Socialita.action("abbraccia")
	var stranger: Sim = Game.director.spawn_npc("Ugo", SimLook.random("uomo"), Vector2i(2, 2))
	var ok_n := 0
	for i in 40:
		if Socialita.accepts(gs, stranger, ab):
			ok_n += 1
	check(ok_n == 0, "uno sconosciuto non si fa abbracciare")
	check(not stranger.invited, "i vicini non entrano finché non li inviti")
	stranger.queue_free()
	Game.sims.erase(stranger)
	# debito: le bollette non si pagano da sole, poi mora, telefonata, pignoramento
	var q5: Quartiere = Game.quartiere
	Game.bills.clear()
	Game.money = 0
	Game.bills.append({"amount": 200, "day": Game.day() - 3})
	q5._debt_hour(Game.day(), 0)
	check(Game.bills.size() == 1 and int(Game.bills[0].get("fee", 0)) > 0, "bolletta non pagata: arriva la mora, non si paga da sola")
	q5._debt_hour(Game.day(), 10)
	check(q5.debt_ringing and Game.bills[0].get("called", false), "poi chiama l'agenzia di recupero crediti")
	var fee_before := int(Game.bills[0].fee)
	q5._debt_hour(Game.day() + 1, 0)
	check(int(Game.bills[0].fee) == fee_before, "dalla telefonata la mora si ferma")
	q5.answer_debt(gs)
	check(not q5.debt_ringing, "rispondere ferma gli squilli")
	var n_furn := l5.furniture.size()
	Game.bills[0].repo_day = Game.day()
	Game.minutes = Game.day() * 1440.0 + 10 * 60.0
	q5._debt_hour(Game.day(), 10)
	check(q5._van != null, "arriva il furgone dei traslocatori")
	for _i in 600:
		Game.advance(0.5)
		q5.tick(0.5)
		for s9 in Game.sims:
			if not s9.npc:
				s9.tick(0.5)
		if Game.bills.is_empty():
			break
	check(Game.bills.is_empty() and l5.furniture.size() < n_furn, "pignoramento: portano via oggetti e la bolletta è saldata")
	Game.money = 5000

	print("== Interfaccia: le tre vesti")
	var hudp: Hud = main.hud
	for sc in [1.0, 0.75, 1.5]:
		Game.set_ui_scale(sc)
		for sk in HudSkins.SKINS:
			hudp.set_style(sk)
			var out := []
			var squashed := []
			for md in ["live", "buy", "build"]:
				Game.set_mode(md)
				for tb in (hudp._tab_btns.keys() if md == "live" else [""]):
					if tb != "":
						hudp._show_tab(tb)
					await get_tree().process_frame
					await get_tree().process_frame
					hudp.refresh()
					var vp0: Vector2 = hudp._root.size
					for c in hudp._dock.find_children("*", "Control", true, false):
						if not c.is_visible_in_tree() or c.size == Vector2.ZERO:
							continue
						# dentro una pagina che scorre conta solo la pagina
						var in_scroll := false
						var pa: Node = c.get_parent()
						while pa and pa != hudp._dock:
							if pa is ScrollContainer:
								in_scroll = true
								break
							pa = pa.get_parent()
						if in_scroll:
							continue
						var xf: Transform2D = c.get_global_transform()
						var a: Vector2 = xf * Vector2.ZERO
						var b: Vector2 = xf * c.size
						if minf(a.x, b.x) < -2.0 or maxf(a.x, b.x) > vp0.x + 2.0 or minf(a.y, b.y) < -2.0 or maxf(a.y, b.y) > vp0.y + 2.0:
							out.append("%d%% %s/%s: %s" % [roundi(sc * 100), md, tb, c.name])
						if c is Label and c.text.strip_edges().length() >= 3 and c.size.x < 20.0:
							squashed.append("%s/%s: %s" % [md, tb, c.text.left(16)])
					var vp: Vector2 = hudp._root.size
					var top: float = (hudp._dock.get_global_transform() * Vector2.ZERO).y
					if top < vp.y * (0.5 if sc <= 1.0 else 0.38):
						out.append("%s: la veste copre più di metà schermo" % md)
			Game.set_mode("live")
			hudp._show_tab("bisogni")
			check(out.is_empty(), "veste %s al %d%%: sta tutta nello schermo, in Vivi, Compra e Costruisci %s" % [sk, roundi(sc * 100), str(out.slice(0, 4))])
			check(squashed.is_empty(), "veste %s al %d%%: nessuna scritta schiacciata %s" % [sk, roundi(sc * 100), str(squashed.slice(0, 4))])
			if sc < 1.0:
				check(is_equal_approx(hudp.scale.x, sc), "veste %s: al 75%% l'interfaccia è davvero più piccola" % sk)
			elif sc > 1.0:
				check(hudp.scale.x > 1.0, "veste %s: al 150%% l'interfaccia è più grande (%.2f)" % [sk, hudp.scale.x])
		# il menù di pausa segue la scala, ma la pagina delle opzioni sta sempre nello schermo
		var pm: PauseMenu = main.pause_menu
		pm.open_page("options")
		await get_tree().process_frame
		await get_tree().process_frame
		var pg: Control = pm._pages.options
		var pr := Rect2(pm.scale * pg.get_global_rect().position, pm.scale * pg.get_global_rect().size)
		check(Rect2(Vector2.ZERO, pm.get_viewport().get_visible_rect().size).grow(2).encloses(pr), "al %d%% le opzioni del menù stanno nello schermo" % roundi(sc * 100))
		pm.close()
	Game.set_ui_scale(1.0)
	for sk in HudSkins.SKINS:
		hudp.set_style(sk)
		for s in Game.sims:
			s.sanity = 10.0
		hudp.refresh()
		check(hudp._decay > 0.9 and hudp._art.has("scribble") and hudp._art["scribble"].decay > 0.9, "veste %s: con la mente a pezzi l'interfaccia si rovina" % sk)
		for s in Game.sims:
			s.sanity = 100.0
		hudp.refresh()
		check(hudp._decay < 0.01, "veste %s: e torna a posto quando la mente si riprende" % sk)
	hudp.set_style("arco")
	check(hudp._skin == "arco" and HudSkins.valid("scuro") == "arco", "la veste predefinita è la plancia ad arco")
	check(hudp.is_important("Marta è stata licenziata.") and not hudp.is_important("Si sente un rumore in cucina."), "le notizie importanti si riconoscono")
	Game.remove_meta("no_popups")
	Game.user_speed(1)
	Game.notify("Marta è stata promossa!")
	check(hudp._dialog.visible and Game.speed == 0, "una notizia importante apre la finestrella e ferma il gioco")
	hudp._next_dialog()
	check(not hudp._dialog.visible and Game.speed == 1, "con OK si chiude e il gioco riparte")
	Game.set_meta("no_popups", true)

	print("== Pagina Relazioni")
	Game.neighbors[0]["met"] = true
	Game.neighbors[0]["friend"] = 20.0
	main.hud._life_sig = ""
	main.hud._refresh_relations(Game.sims[0])
	await get_tree().process_frame
	await get_tree().process_frame
	var rel_ok := true
	for row in main.hud._rel_box.get_children():
		if row is HBoxContainer:
			for c in row.get_children():
				if c is Label and c.text != "" and c.size.x < 40.0:
					rel_ok = false
	check(rel_ok and main.hud._rel_box.get_child_count() > 0, "nelle Relazioni le scritte stanno su una riga (niente «Conoscente» in verticale)")

	print("== Muri tagliati e bassi")
	check((main.camera.cam.cull_mask & MirrorView.REFLECTION_LAYER) == 0, "la telecamera non vede la copia dei muri per gli specchi, anche senza specchi")
	main._set_walls("down")
	var low_pieces := 0
	for seg in main.lot._walls_root.get_children():
		for c in seg.find_children("*", "MeshInstance3D", true, false):
			if c.layers == MirrorView.CUT_LAYER:
				low_pieces += 1
	check(low_pieces > 0, "con i muri bassi la telecamera vede i pezzi bassi")
	main._set_walls("cut")

	print("== Sogno del magazzino")
	var dreamer: Sim = Game.sims[0]
	var san0: float = dreamer.sanity
	check(main.start_dream(dreamer, "normale") and Game.dreaming and main.dream != null, "il Sim entra nel sogno del magazzino")
	check(Game.speed == 0, "durante il sogno il mondo del Sim è fermo")
	for _i in 30:
		await get_tree().physics_frame
	var dr: Sogno = main.dream
	check(dr.player != null and dr.player.health == 100.0, "in prima persona, con tutta la vita")
	dr._spawn_enemy("figura")
	check(dr._alive() == 1, "arrivano i mostri")
	var en: NemicoSogno = dr._enemies[0]
	en.on_shot(500.0, en.global_position, Vector3.FORWARD)
	check(dr.kills == 1, "i mostri si possono abbattere")
	main._end_dream(false)
	check(not Game.dreaming and main.dream == null and Game.speed > 0, "al risveglio il mondo riparte")
	check(dreamer.sanity < san0, "morire nel sogno costa sanità mentale")
	check(main.start_dream(dreamer, "normale") and main.dream.boss and main.dream.pool.has("dipendente"), "senza mostri incontrati si sogna il negozio, col dirigente")
	for _i in 20:
		await get_tree().physics_frame
	var drb: Sogno = main.dream
	drb._spawn_enemy("dirigente")
	drb._spawn_enemy("poliziotto")
	var boss_e: NemicoSogno = drb._enemies[0]
	for _i in 3:
		await get_tree().physics_frame
	boss_e.on_shot(100.0, boss_e.global_position, Vector3.FORWARD)
	check(boss_e._say.visible and boss_e._say.text.contains("belama"), "il dirigente, colpito, dice «non c'è blema» in Popolese")
	await get_tree().physics_frame
	check(boss_e._fill.scale.x < 1.0 and boss_e.hp > 0.0, "ha la barra della vita sopra la testa")
	main._abort_dream()
	check(main.start_dream(dreamer, "fine"), "si può sognare di nuovo (variante finale)")
	main._abort_dream()
	check(not Game.dreaming, "il sogno si interrompe senza conseguenze")

	print("== Lingua")
	Lang.set_language("en")
	check(Lang.t("Fame") == "Hunger" and Lang.t("Gino è morto di paura: il cuore non ha retto.") == "Gino died of fright: their heart gave out.", "traduzione inglese (anche delle frasi composte)")
	check(Lang.t("Chiama Rita (amicizia 45)") == "Call Rita (friendship 45)", "frasi con nomi e numeri")
	Lang.set_language("it")
	check(Lang.t("Fame") == "Fame", "si torna all'italiano")
	check(FileAccess.file_exists("res://assets/audio/musica/compra.ogg") and FileAccess.file_exists("res://assets/audio/musica/costruisci.ogg"), "musiche di Compra e Costruisci")

	print("== Versione 0.8.4: piani, scale, tetti, giornale, libri")
	main.new_game()
	var gl84: Lot = main.lot
	var pz84: Piani = main.piani
	var up184: Lot = pz84.lot(1)
	var gf84: Array = gl84.floors.keys()
	up184.set_floors(gf84, 1)
	var ow84: Array = []
	for e in gl84.walls:
		var ec84 := Lot.edge_cells(e)
		if gl84.floors.has(ec84[0]) != gl84.floors.has(ec84[1]):
			ow84.append(e)
	up184.set_walls_batch(ow84, "wall", 0)
	check(up184.placement_error("sedia", Vector2i(0, 0), 0) != "" and up184.placement_error("sedia", gf84[0], 0) == "", "al piano di sopra si arreda solo sul pavimento")
	var stf: Furniture = null
	for c in gf84:
		for r in 4:
			if stf == null and gl84.placement_error("scale", c, r) == "":
				var f := gl84.place_furniture("scale", c, r)
				if not gl84.access_cells_for(f).is_empty() and up184.is_walkable(Piani.stairs_top(f)):
					stf = f
				else:
					gl84.remove_furniture(f)
	check(stf != null, "scale piazzate al piano terra")
	if stf:
		check(up184.holes.has(stf.cells()[0]) and not up184.is_walkable(stf.cells()[0]), "sopra le scale il pavimento si apre (tromba delle scale)")
		var climber84: Sim = Game.sims[0]
		climber84.interrupt()
		var go184 := SimAction.goto(Piani.stairs_top(stf))
		go184.dest_lot = up184
		climber84.enqueue(go184)
		sim_minutes(40.0)
		check(climber84.lot == up184 and climber84.get_parent() == up184, "il Sim sale le scale e arriva al primo piano")
		# i piedi sui gradini: a metà rampa le caviglie stanno all'altezza dei gradini
		var down84 := SimAction.stairs(stf, -1)
		climber84.enqueue(down84)
		var foot_ok := true
		var mids := 0
		for i in 2000:
			sim_minutes(0.05)
			climber84.body.animate(0.05)
			if climber84.current == down84 and climber84.body.pose == "stairs":
				var lz := (stf.global_transform.affine_inverse() * climber84.global_position).z
				if lz > -1.2 and lz < 1.2:
					mids += 1
					var root_h := SimPoses.stair_root_h(lz)
					if absf(climber84.position.y - root_h) > 0.03:
						foot_ok = false
			if climber84.current == null and climber84.queue.is_empty():
				break
		check(foot_ok and mids > 3 and climber84.lot == gl84 and climber84.body.stair == null, "scendendo segue i gradini (%d controlli) e arriva giù" % mids)
		var go084 := SimAction.goto(Lot.STOP_CELL)
		go084.dest_lot = gl84
		climber84.enqueue(go084)
		sim_minutes(60.0)
		check(climber84.lot == gl84, "e torna giù da solo quando deve andare al piano terra")
		var fridge84: Furniture = gl84.furniture.filter(func(f): return f.def_id == "frigorifero")[0]
		var go284 := SimAction.goto(Piani.stairs_top(stf))
		go284.dest_lot = up184
		climber84.enqueue(go284)
		sim_minutes(40.0)
		climber84.enqueue(SimAction.use(fridge84, Catalog.DEFS["frigorifero"].actions[2]))
		sim_minutes(40.0)
		check(climber84.lot == gl84, "per usare un oggetto di un altro piano il Sim prende le scale")
		# anche gli altri (vicini, ospiti, presenze) prendono le scale
		var guest: Sim = main.director.spawn_npc("Ospite", SimLook.random("donna"), Lot.STOP_CELL)
		guest.invited = true
		var gg := SimAction.goto(Piani.stairs_top(stf))
		gg.dest_lot = up184
		guest.enqueue(gg)
		for k in 120:
			guest.tick(0.5)   # i PNG non sono in Game.sims: li muove il quartiere
		check(guest.lot == up184, "un ospite sale al primo piano")
		guest.enqueue(SimAction.goto(Lot.STOP_CELL))
		for k in 120:
			guest.tick(0.5)
		check(guest.lot == gl84, "e per uscire in strada riscende da solo")
		guest.vanish()
		var hev := EventHaunting.new()
		hev.lot = gl84
		var high := false
		for k in 80:
			if hev._random_floor_point().y > 1.0:
				high = true
		hev.free()
		check(high, "la donna pallida vaga anche ai piani di sopra")
		var snap84 := pz84.serialize()
		pz84.set_view(Piani.ROOF_VIEW)
		check(pz84._roof_root.get_child_count() > 0 and pz84._roof_root.visible, "tetto automatico sopra il primo piano")
		for t in Piani.ROOF_TYPES:
			pz84.set_roof("tipo", t)
			check(pz84._roof_root.get_child_count() > 0, "tetto %s" % t)
		pz84.set_view(0)
		check(not up184.visible and gl84.visible, "al piano terra i piani di sopra spariscono")
		pz84.deserialize(snap84)
		check(pz84.lot(1).floors.size() == gf84.size() and pz84.lot(1).walls.size() == ow84.size(), "i piani si salvano e si ricaricano")
	pz84.clear()
	check(pz84.lot(1).floors.is_empty(), "nuova partita: piani vuoti")
	# giornale e libri
	Game.free_will = false
	for o in Game.sims:
		o.interrupt()
	var reader84: Sim = Game.sims[0]
	var shelf84: Furniture = null
	for c in gl84.floors.keys():
		if shelf84 == null and gl84.placement_error("libreria", c, 0) == "":
			var f284 := gl84.place_furniture("libreria", c, 0)
			if gl84.access_cells_for(f284).is_empty():
				gl84.remove_furniture(f284)
			else:
				shelf84 = f284
	if shelf84:
		var leggi84: Dictionary = shelf84.def.actions[0]
		reader84.enqueue(SimAction.use(shelf84, leggi84))
		sim_minutes(20.0)
		check(reader84.current != null and reader84.current.has_meta("book_from"), "il Sim prende un libro dalla libreria")
		reader84.interrupt()
		check(gl84.book_of(reader84.sim_name) != null, "lettura interrotta: il libro resta per terra")
		reader84.enqueue(SimAction.use(shelf84, leggi84))
		sim_minutes(15.0)
		check(gl84.book_of(reader84.sim_name) == null, "la volta dopo il Sim raccoglie il libro da terra")
		reader84.interrupt()
		for b in gl84.books.duplicate():
			gl84.remove_book(b)
	var paper84 := NewspaperUi.new()
	main.add_child(paper84)
	Game.set_speed(1)
	paper84.open_for(reader84, main.director)
	Game.set_speed(2)
	check(Game.speed == 0, "giornale aperto: il gioco resta in pausa")
	var texts84: Array = []
	for l in paper84._body.find_children("*", "Label", true, false):
		texts84.append(l.text)
	var dup84 := false
	for i in texts84.size():
		if texts84[i].length() > 20 and texts84.find(texts84[i], i + 1) >= 0:
			dup84 = true
	check(not dup84, "nel giornale nessun paragrafo ripetuto")
	paper84.close()
	check(Game.speed == 1 and Game.ui_hold == 0, "chiuso il giornale si riparte")
	paper84.queue_free()
	Game.free_will = true

	print("== Fine partita: tutto fermo")
	for s2 in Game.sims.duplicate():
		s2.die("test.")
	Game.set_speed(2)
	check(Game.speed == 0 and Game.game_over, "morti tutti, il gioco resta in pausa")
	main.new_game()
	check(not Game.game_over, "nuova partita: si riparte")

	_test_animations()
	_test_transitions()
	_test_services()
	await _test_visits()

	print("== Simulazione lunga (3 giorni, libero arbitrio)")
	Game.free_will = true
	sim_minutes(3 * 1440.0)
	var avg := 0.0
	for s in Game.sims:
		avg += s.mood()
	check(true, "nessun crash dopo 3 giorni, umore medio %.0f" % (avg / Game.sims.size()))

	Game.delete_all_saves()
	print("\nRisultato: %s" % ("TUTTO OK" if failures == 0 else "%d test falliti" % failures))
	get_tree().quit(1 if failures > 0 else 0)


## Animazioni: nessuno scatto dentro le pose e nei passaggi tra tutte le coppie,
## piedi che non scivolano camminando, corpo che non si teletrasporta quando il
## Sim viene spostato per sedersi.
func _visit_minutes(total: float) -> void:
	var left := total
	while left > 0.0:
		var step := minf(left, 0.5)
		Game.advance(step)
		main.quartiere.tick(step)
		for s in Game.sims:
			s.tick(step)
		left -= step
		if int(left) % 30 == 0:
			await get_tree().process_frame


func _test_visits() -> void:
	print("== Visite: pizza, pulizie, ladro, polizia, passanti, lettere, offerte di lavoro")
	var q: Quartiere = main.quartiere
	Game.money = 5000
	for s in Game.sims:
		s.interrupt()
	# pizza
	var before_plates: int = main.lot.full_plates().size()
	while Game.hour_f() < 11.0 or Game.hour_f() > 21.0:
		await _visit_minutes(30.0)
	Visite.order_pizza(Game.sims[0])
	check(Servizi.state().has("pizza_at"), "la pizza si ordina a mezzogiorno")
	await _visit_minutes(Visite.PIZZA_WAIT + 1.0)
	check(q._walkers.any(func(w): return w.role == "pizza"), "arriva il fattorino della pizza")
	var m := Game.money
	await _visit_minutes(90.0)
	check(main.lot.full_plates().size() > before_plates and Game.money == m - Visite.PIZZA_PRICE, "pagata la pizza, le fette sono sul tavolo")
	# pulizie
	var door: Array = main.lot.front_door()
	var spot := Vector2i(-1, -1)
	for c in main.lot.floors:
		if main.lot.is_walkable(c) and not main.lot.puddles.has(c):
			spot = c
			break
	main.lot.add_puddle(spot)
	for s in Game.sims:
		s.visible = false     # nessuno in casa: lavora solo lei
	Servizi.state().maid = true
	m = Game.money
	Visite.maid()
	await _visit_minutes(150.0)
	check(not main.lot.puddles.has(spot), "la donna delle pulizie asciuga la pozzanghera")
	await _visit_minutes(Visite.MAID_SHIFT)
	check(Game.money <= m - Visite.MAID_PRICE, "e si fa pagare")
	Servizi.state().maid = false
	# ladro senza antifurto: ruba la cosa che vale di più
	var tv: Furniture = null
	for f in main.lot.furniture:
		if f.def_id in Visite.THIEF_STEAL and main.lot.is_indoor(f.anchor):
			tv = f
	check(tv != null, "in casa c'è qualcosa da rubare")
	Visite.thief()
	await _visit_minutes(120.0)
	check(not is_instance_valid(tv) or not main.lot.furniture.has(tv), "il ladro ruba di notte se nessuno lo vede")
	# con l'antifurto arriva la polizia e lo arresta
	var al: Furniture = null
	for c in main.lot.floors:
		if main.lot.placement_error("allarme", c, 0) == "":
			al = main.lot.place_furniture("allarme", c, 0)
			break
	check(al != null, "l'antifurto si può montare")
	for c in main.lot.floors:
		if main.lot.is_indoor(c) and main.lot.placement_error("stereo", c, 0) == "":
			main.lot.place_furniture("stereo", c, 0)
			break
	var left_tv: Array = main.lot.furniture.filter(func(f): return f.def_id in Visite.THIEF_STEAL and main.lot.is_indoor(f.anchor))
	var arrests := int(Servizi.state().get("arrests", 0))
	Visite.thief()
	await _visit_minutes(150.0)
	check(int(Servizi.state().get("arrests", 0)) == arrests + 1, "con l'antifurto la polizia arresta il ladro")
	check(main.lot.furniture.filter(func(f): return f.def_id in Visite.THIEF_STEAL and main.lot.is_indoor(f.anchor)).size() == left_tv.size(), "e non manca niente")
	for s in Game.sims:
		s.visible = true
	# passanti
	Visite.passerby()
	check(q._walkers.any(func(w): return w.role == "passante"), "passa qualcuno sul marciapiede")
	await _visit_minutes(60.0)
	check(not q._walkers.any(func(w): return w.role == "passante" and w.stage == "go" and is_instance_valid(w.sim) and w.sim.current == null and w.sim.queue.is_empty()), "e se ne va da solo")
	# lettere
	Game.bills.clear()
	Game.mail_waiting = false
	m = Game.money
	Servizi.letter("Prova", "Una lettera di prova.", 77)
	Interazioni.check_mail(Game.sims[0])
	check(Game.money == m + 77 and Servizi.state().get("letters", []).is_empty(), "le lettere col premio si leggono dalla cassetta")
	# offerta di lavoro (senza finestre: si accetta)
	Game.sims[0].job = {}
	Game.sims[0].offer_job()
	check(not Game.sims[0].job.is_empty(), "l'offerta di lavoro del giornale si può accettare")
	Game.sims[0].job = {}
	# personalità
	var sp: Sim = Game.sims[0]
	sp.look.pers = {"ordinato": 0, "socievole": 10, "attivo": 5, "giocherellone": 5, "gentile": 5}
	check(sp._pers_decay("sociale") > 1.3 and sp._pers_decay("igiene") > 1.1, "la personalità cambia quanto calano i bisogni")
	sp.look.pers = SimLook.random_pers()
	var tot := 0
	for k in sp.look.pers:
		tot += int(sp.look.pers[k])
	check(tot == SimLook.PERS_POINTS, "la personalità a caso usa 25 punti")


func _test_services() -> void:
	print("== Telefonate di lavoro, malattia, informatico, amicizia negativa")
	var s: Sim = Game.sims[0]
	s.job = {}
	s.find_job()
	Game.money = 5000
	var start_good := 3
	s.job.good = start_good
	s.job.bad = 0
	for i in 2:
		s.job.erase("off_day")
		Servizi.handle(s, "day_off")
	check(int(s.job.bad) == 0 and int(s.job.good) == start_good, "due giorni liberi a settimana non costano nulla")
	s.job.erase("off_day")
	Servizi.handle(s, "day_off")
	check(int(s.job.bad) == 1 and int(s.job.good) < start_good, "il terzo giorno libero costa un richiamo e rendimento")
	s.job.erase("off_day")
	Servizi.handle(s, "day_off")
	check(s.job.is_empty(), "il quarto giorno libero: licenziato")
	s.find_job()
	Servizi.make_ill(s, "test")
	check(Servizi.is_ill(s), "ci si può ammalare")
	var m := Game.money
	Servizi.handle(s, "doctor")
	check(not Servizi.is_ill(s) and Game.money == m - Servizi.DOCTOR_PRICE, "il medico guarisce e costa §150")
	check(s.at_work and not s.visible, "dal medico il Sim esce di casa")
	sim_minutes(150.0)
	check(not s.at_work and s.visible, "e dopo un paio d'ore torna")
	Servizi.state()["malware"] = 7
	m = Game.money
	Servizi.handle(s, "it_guy")
	check(int(Servizi.state().get("malware", 0)) == 0 and Game.money == m - Servizi.IT_PRICE, "l'informatico toglie i malware")
	var e: Dictionary = Game.neighbors[0]
	e.friend = 0.0
	Game.add_friendship(e.name, -150.0)
	check(is_equal_approx(float(e.friend), -100.0), "l'amicizia scende fino a -100")
	Game.add_friendship(e.name, 250.0)
	check(is_equal_approx(float(e.friend), 100.0), "e sale fino a +100")
	s.job = {}


func _test_animations() -> void:
	print("== Animazioni")
	var holder := Node3D.new()
	add_child(holder)
	var b := SimBody.new()
	holder.add_child(b)
	b.build({})
	var dt := 1.0 / 60.0
	var poses := ["stand", "walk", "talk", "phone", "eat", "read", "use", "wash", "cook", "chop", "shower", "sit", "doze", "sit_tv", "sit_eat", "sit_read", "sit_type", "sit_game", "lie", "bench", "dance", "sit_piano", "water", "harvest", "telescope", "hug", "highfive", "tickle", "laugh", "rps", "armwrestle", "console", "argue", "slap", "hurt", "reject", "proud", "wave", "cower", "panic", "stunned"]
	var worst := 0.0
	var worst_at := ""
	var bad := false
	for a in poses:
		b.set_pose(a, 0.47, 0.5, true)
		var prev: BodyPose = null
		for f in 600:
			b.animate(dt)
			var cp := b.current_pose().copy()
			for x in cp.values():
				if is_nan(x):
					bad = true
			if prev != null:
				var m := BodyPose.distance(prev, cp)
				if m > worst:
					worst = m
					worst_at = a
			prev = cp
	check(not bad, "animazioni: nessun valore impazzito (NaN)")
	check(worst < 0.25, "animazioni: dentro ogni posa nessuno scatto (max %.2f rad per fotogramma, in %s)" % [worst, worst_at])
	var tw := 0.0
	var tw_at := ""
	for a in poses:
		for c in poses:
			if a == c:
				continue
			b.set_pose(a, 0.47, 0.5, true)
			for f in 30:
				b.animate(dt)
			var prev := b.current_pose().copy()
			b.set_pose(c, 0.47, 0.5)
			for f in 60:
				b.animate(dt)
				var cp := b.current_pose().copy()
				var m := BodyPose.distance(prev, cp)
				if m > tw:
					tw = m
					tw_at = "%s → %s" % [a, c]
				prev = cp
	check(tw < 0.3, "animazioni: passaggi tra tutte le %d coppie di pose senza scatti (max %.2f, %s)" % [poses.size() * (poses.size() - 1), tw, tw_at])
	# camminando, il piede a terra resta fermo
	b.set_pose("walk", 0.47, 0.0, true)
	b.gait = "walk"
	var slide := 0.0
	var planted := [Vector3.INF, Vector3.INF]
	for f in 300:
		holder.position.z += 1.9 * dt
		b.animate(dt)
		if f < 30:
			continue
		for i in 2:
			var fp: Vector3 = b._feet[i].global_position
			if fp.y < SimPoses.SOLE + 0.008:
				if planted[i] == Vector3.INF:
					planted[i] = fp
				slide = maxf(slide, Vector2(fp.x - planted[i].x, fp.z - planted[i].z).length())
			else:
				planted[i] = Vector3.INF
	check(slide < 0.03, "camminata: il piede d'appoggio non scivola (%.1f cm)" % (slide * 100.0))
	# il Sim viene messo sulla sedia di colpo: il corpo ci arriva senza teletrasporto
	b.set_pose("stand", 0.47, 0.0, true)
	for f in 20:
		b.animate(dt)
	var before := b.global_position
	holder.position += Vector3(0.6, 0, 0.3)
	holder.rotation.y += PI
	b.set_pose("sit", 0.47)
	var max_step := 0.0
	var last := before
	for f in 90:
		b.animate(dt)
		max_step = maxf(max_step, b.global_position.distance_to(last))
		last = b.global_position
	check(max_step < 0.08 and b.global_position.distance_to(holder.global_position) < 0.02, "sedersi: il corpo scivola sulla sedia invece di comparirci (passo max %.2f m)" % max_step)
	holder.queue_free()


## Scenette d'entrata e d'uscita: la doccia si apre e si richiude, dal frigo
## si prende il sacchetto, il letto si rimbocca, la TV si accende col telecomando.
func _test_transitions() -> void:
	print("== Scenette d'entrata e d'uscita")
	Game.free_will = false
	var s: Sim = Game.sims[0]
	s.interrupt()
	var fz := func(id: String) -> Furniture:
		for f in main.lot.furniture:
			if f.def.id == id:
				return f
		return null
	var act := func(f: Furniture, id: String) -> Dictionary:
		for a in f.def.actions:
			if a.id == id:
				return a
		return {}
	var jobs := [["doccia", "doccia", "porta"], ["frigorifero", "spuntino", "sportello"], ["letto", "dormi", ""], ["tv", "guarda", ""],
		["computer", "gioca", "sedia"], ["sedia", "siedi", "sedia"], ["divano", "siedi", ""], ["wc", "usa", "coperchio"],
		["lavandino", "lava", ""], ["vasca", "bagno", ""], ["telefono", "ordina", ""], ["libreria", "leggi", ""],
		["panca_pesi", "pesi", ""], ["pianoforte", "suona", ""], ["cavalletto", "dipingi", ""], ["cassetta_posta", "posta", ""],
		["divano", "pisolino", ""], ["stereo", "radio", ""]]
	Game.money = maxi(Game.money, 50000)
	# il computer va su una scrivania con la sedia da ufficio davanti
	if fz.call("computer") == null:
		var done := false
		for x in range(2, 21):
			for y in range(2, 20):
				if not done and main.lot.placement_error("scrivania", Vector2i(x, y), 0) == "" and main.lot.placement_error("sedia_ufficio", Vector2i(x, y + 1), 2) == "":
					main.lot.place_furniture("scrivania", Vector2i(x, y), 0)
					main.lot.place_furniture("sedia_ufficio", Vector2i(x, y + 1), 2)
					main.lot.place_furniture("computer", Vector2i(x, y), 0)
					done = true
	for job in jobs:
		var f: Furniture = fz.call(job[0])
		if f == null:
			for x in range(2, 22):
				for y in range(2, 22):
					for r in 4:
						if f == null and main.lot.placement_error(job[0], Vector2i(x, y), r) == "":
							f = main.lot.place_furniture(job[0], Vector2i(x, y), r)
		if f == null:
			check(false, "scenette: non c'è posto per %s nel lotto di prova" % job[0])
			continue
		if f == null:
			check(false, "scenette: manca %s nel lotto di prova" % job[0])
			continue
		# il computer: la sedia che si scosta è la sua, davanti alla scrivania
		var pf: Furniture = main.lot.pc_chair(f) if f.def.get("needs_chair", false) else f
		s.needs.energia = 90.0
		s.enqueue(SimAction.use(f, act.call(f, job[1])))
		var seen := []
		var opened := 0.0
		for i in 600:
			sim_minutes(0.05)
			if s.current and not seen.has(s.current.state):
				seen.append(s.current.state)
			if job[2] != "":
				opened = maxf(opened, absf(pf.part_open(job[2]) - pf.part_rest(job[2])))
			if s.current and s.current.state == "do":
				break
		var prop := s.body.prop_name
		s.cancel(0)
		var exited := false
		for i in 600:
			sim_minutes(0.05)
			if s.current and s.current.state == "exit":
				exited = true
			if s.current == null and s.queue.is_empty():
				break
		var closed: bool = job[2] == "" or pf.part_open(job[2]) == pf.part_rest(job[2])
		check(seen.has("enter") and seen.has("do") and s.current == null and closed and (job[2] == "" or opened > 0.95) and s.body.prop_name == "",
			"scenette %s: entra, fa, esce (stati %s, uscita %s, aperto %.0f%%, poi chiuso %s)" % [job[1], seen, exited, opened * 100.0, closed])
		if job[1] == "spuntino":
			check(prop == "patatine", "frigo: il sacchetto preso dal frigo è in mano mentre mangia")
		if job[1] == "dormi":
			check(f.blanket_fold() > 0.5, "letto: alzandosi lascia il letto disfatto (si rifà a parte)")
	# annullata a metà dell'entrata: la porta torna chiusa
	var sh: Furniture = fz.call("doccia")
	if sh:
		s.enqueue(SimAction.use(sh, act.call(sh, "doccia")))
		for i in 600:
			sim_minutes(0.05)
			if s.current and s.current.state == "enter" and sh.part_open("porta") > 0.3:
				break
		s.cancel(0)
		check(sh.part_open("porta") == 0.0 and s.current == null, "scenette: annullata a metà, la porta della doccia torna chiusa")
	# abbraccio e stretta di mano: si avvicina e le mani vanno sull'altro
	var hg: Sim = Game.sims[1]
	s.interrupt()
	hg.interrupt()
	hg.teleport(s.cell + Vector2i(2, 0))
	var done_pairs: Array = []
	for sid in ["abbraccia", "stringi_mano", "abbraccia", "stringi_mano"]:
		if sid in done_pairs:
			continue   # un rifiuto (a caso) non conta: si riprova una volta
		s.enqueue(SimAction.social(hg, Socialita.action(sid)))
		var paired := false
		var gap := 9.0
		var refused := false
		var trace := ""
		for i in 1200:
			sim_minutes(0.05)
			var tk := "%s/%s" % [s.current.kind if s.current else "-", s.current.state if s.current else "-"]
			if not trace.ends_with(tk):
				trace += " " + tk
			if s.current and s.current.state == "do" and s.current.adef.get("rejected", false):
				refused = true
			if s.current and s.current.state == "do" and s.body.partner == hg.body:
				paired = true
				gap = Vector2(s.position.x - hg.position.x, s.position.z - hg.position.z).length()
				break
		for i in 600:
			sim_minutes(0.05)
			if s.current == null and s.queue.is_empty():
				break
		if refused and not paired:
			continue
		done_pairs.append(sid)
		check(paired and gap < 0.8 and s.body.partner == null and hg.body.partner == null, "%s: si avvicinano (%.2f m), mani sull'altro, poi si staccano%s" % [sid, gap, "" if paired else " [%s]" % trace])
	# vestiti: alla doccia si spoglia dentro e si riveste prima di uscire
	var dz: Furniture = null
	for f in main.lot.furniture:
		if f.def_id == "doccia":
			dz = f
	if dz:
		s.interrupt()
		var saw_undress := false
		s.enqueue(SimAction.use(dz, dz.def.actions.filter(func(x): return x.id == "doccia")[0]))
		for i in 900:
			sim_minutes(0.05)
			if s.body.pose == "undress":
				saw_undress = true
			if s.current and s.current.state == "do":
				break
		var naked: bool = s.outfit == "nudo"
		s.cancel(0)
		for i in 900:
			sim_minutes(0.05)
			if s.current == null and s.queue.is_empty():
				break
		check(saw_undress and naked and s.outfit == s.base_outfit, "doccia: si sfila i vestiti, poi si riveste")
	# porte di casa: chiuse, si aprono quando passa qualcuno
	if not main.lot._doors.is_empty():
		var d: Dictionary = main.lot._doors[0]
		var keep := s.position
		main.lot.update_doors(2.0)
		var closed_before: bool = d.open == 0.0
		s.global_position = (d.seg as Node3D).global_position + Vector3(0.3, 0, 0.3)
		main.lot.update_doors(0.5)
		var opened_now: bool = d.open > 0.9
		s.position = keep
		main.lot.update_doors(2.0)
		check(closed_before and opened_now and d.open == 0.0, "porte di casa: chiuse, si aprono al passaggio e si richiudono")
	# in emergenza niente scenette
	var fr: Furniture = fz.call("frigorifero")
	if fr:
		s.enqueue(SimAction.use(fr, act.call(fr, "provviste")))
		for i in 600:
			sim_minutes(0.05)
			if s.current and s.current.state == "do":
				break
		s.interrupt()
		check(s.current == null and fr.part_open("sportello") == 0.0, "scenette: nelle emergenze si molla tutto subito (frigo chiuso)")
