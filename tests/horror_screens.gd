extends Node
## Schermate di controllo degli eventi paranormali.
##   godot --path . res://tests/horror_screens.tscn -- <cartella_uscita>

var main: Node3D
var out_dir := "user://screens"


func _ready() -> void:
	var args := OS.get_cmdline_user_args()
	if args.size() > 0:
		out_dir = args[0]
	DirAccess.make_dir_recursive_absolute(out_dir)
	main = load("res://scenes/main.tscn").instantiate()
	add_child(main)
	main._close_create_family()
	await _frames(5)
	var d: HorrorDirector = main.director

	# notte eterna
	main.new_game()
	Game.free_will = false
	main.camera.focus_on(Vector3(11, 0, 9))
	main.camera._dist_t = 24.0
	d.start_event("eternal_night")
	for i in 20:
		d.active._spawn()
	await _frames(90)
	await _shot("h1_notte_eterna")

	# invasione aliena
	main.new_game()
	Game.free_will = false
	Game.minutes = Game.day() * 1440.0 + 23.0 * 60.0
	d.start_event("alien_invasion")
	_advance(105.0)
	var s: Sim = Game.sims[0]
	s.interrupt()
	s.teleport(Vector2i(10, 15))
	s.stun(60.0)
	d.active._target = s
	_advance(12.0)
	main.camera._dist_t = 26.0
	main.camera._elev_t = deg_to_rad(30)
	await _frames(90)
	await _shot("h2_invasione_aliena")

	# casa infestata
	main.new_game()
	Game.free_will = false
	Game.minutes = Game.day() * 1440.0 + 23.0 * 60.0
	d.start_event("haunting")
	d.active.ghost.position = Vector3(9.5, 0.25, 8.5)
	d.active._goal = Vector3(9.5, 0, 8.5)
	main.camera.focus_on(Vector3(10, 0, 9))
	main.camera._dist_t = 12.0
	main.camera._elev_t = deg_to_rad(38)
	await _frames(90)
	await _shot("h3_casa_infestata")

	# il Sim sbagliato
	main.new_game()
	Game.free_will = false
	Game.minutes = Game.day() * 1440.0 + 9.0 * 60.0
	d.start_event("doppelganger")
	var fake: Sim = Game.sims.filter(func(x): return x.is_fake)[0]
	fake.teleport(Vector2i(8, 8))
	d.active.original.teleport(Vector2i(10, 8))
	main.camera.focus_on(Vector3(9.5, 0, 8.5))
	main.camera._dist_t = 9.0
	main.camera._elev_t = deg_to_rad(30)
	await _frames(120)
	await _shot("h4_sim_sbagliato")

	# fine partita
	for x in Game.sims.duplicate():
		x.die("test.")
	await _frames(60)
	await _shot("h5_fine")
	get_tree().quit()


func _advance(total: float) -> void:
	var left := total
	while left > 0.0:
		var step := minf(left, 0.5)
		Game.advance(step)
		main.director.tick(step)
		for s in Game.sims.duplicate():
			s.tick(step)
		left -= step


func _frames(n: int) -> void:
	for i in n:
		await get_tree().process_frame


func _shot(name: String) -> void:
	await RenderingServer.frame_post_draw
	get_viewport().get_texture().get_image().save_png(out_dir.path_join(name + ".png"))
	print("salvato ", name)
