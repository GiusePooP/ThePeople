extends Node
## Scatta alcune schermate di controllo (Vivi, Compra, Costruisci, notte).
##   godot --path . res://tests/screenshot.tscn -- <cartella_uscita>

var main: Node3D
var out_dir := "user://screens"


func _ready() -> void:
	var args := OS.get_cmdline_user_args()
	if args.size() > 0:
		out_dir = args[0]
	DirAccess.make_dir_recursive_absolute(out_dir)
	main = load("res://scenes/main.tscn").instantiate()
	add_child(main)
	await _frames(60)
	if main._cas:
		main._cas._select(1)
		await _frames(30)
		await _shot("0_crea_famiglia")
	main._close_create_family()
	await _frames(5)
	main.new_game()
	Game.free_will = false
	# un po' di vita: Gino guarda la TV, Lucia sul divano
	var tv: Furniture = main.lot.furniture.filter(func(f): return f.def_id == "tv")[0]
	var sofa: Furniture = main.lot.furniture.filter(func(f): return f.def_id == "divano")[0]
	Game.sims[0].needs.divertimento = 10.0
	Game.sims[1].needs.comfort = 5.0
	Game.sims[1].needs.energia = 30.0
	Game.sims[0].enqueue(SimAction.use(tv, tv.def.actions[0]))
	Game.sims[1].enqueue(SimAction.use(sofa, sofa.def.actions[1]))
	Game.set_speed(3)
	await _frames(240)
	Game.set_speed(1)
	await _shot("1_vivi")
	main.camera._dist_t = 9.0
	main.camera._elev_t = deg_to_rad(35)
	main.camera.focus_on(Vector3(10, 0, 9))
	await _frames(90)
	await _shot("2_vicino")
	main.camera._dist_t = 5.0
	main.camera._elev_t = deg_to_rad(22)
	main.camera.focus_on(Game.sims[1].position)
	await _frames(90)
	await _shot("2b_primo_piano")
	main._set_ps1(false)
	await _frames(20)
	await _shot("2c_senza_ps1")
	main._set_ps1(true)
	main.camera._dist_t = 20.0
	main.camera._elev_t = deg_to_rad(55)
	Game.set_mode("buy")
	main.hud.buy_chosen.emit("letto_doppio")
	await _frames(30)
	var vp := get_viewport().get_visible_rect().size
	var ev := InputEventMouseMotion.new()
	ev.position = vp * Vector2(0.62, 0.5)
	Input.parse_input_event(ev)
	await _frames(60)
	await _shot("3_compra")
	Game.set_mode("build")
	await _frames(30)
	await _shot("4_costruisci")
	Game.set_mode("live")
	main._set_walls("down")
	Game.minutes = Game.day() * 1440.0 + 21.5 * 60.0
	await _frames(60)
	await _shot("5_notte_muri_giu")
	get_tree().quit()


func _frames(n: int) -> void:
	for i in n:
		await get_tree().process_frame


func _shot(name: String) -> void:
	await RenderingServer.frame_post_draw
	var img := get_viewport().get_texture().get_image()
	img.save_png(out_dir.path_join(name + ".png"))
	print("salvato ", name)
