class_name Thumbnails
extends SubViewport
## Fotografa ogni oggetto del catalogo in un mondo 3D separato e produce le
## icone per la modalità Compra.

signal ready_icon(id: String, tex: Texture2D)

var _cam: Camera3D
var _holder: Node3D


func _init() -> void:
	size = Vector2i(128, 128)
	own_world_3d = true
	transparent_bg = true
	render_target_update_mode = SubViewport.UPDATE_ALWAYS


func _ready() -> void:
	var env := WorldEnvironment.new()
	var e := Environment.new()
	e.background_mode = Environment.BG_CLEAR_COLOR
	e.ambient_light_source = Environment.AMBIENT_SOURCE_COLOR
	e.ambient_light_color = Color(0.75, 0.78, 0.9)
	e.ambient_light_energy = 0.7
	env.environment = e
	add_child(env)
	var sun := DirectionalLight3D.new()
	sun.rotation_degrees = Vector3(-50, 35, 0)
	sun.light_energy = 1.2
	add_child(sun)
	_cam = Camera3D.new()
	_cam.projection = Camera3D.PROJECTION_ORTHOGONAL
	add_child(_cam)
	_holder = Node3D.new()
	add_child(_holder)


func render_all() -> void:
	if DisplayServer.get_name() == "headless":
		return
	for id in Catalog.DEFS:
		var f := Furniture.new()
		_holder.add_child(f)
		f.setup(id, Vector2i.ZERO, 0, false)
		f.position = Vector3.ZERO
		var d: Dictionary = Catalog.DEFS[id]
		if d.has("garden"):
			# nell'icona la pianta è già cresciuta, non un germoglio
			f.plant = Giardino.new_state()
			f.plant["age"] = Giardino.GROW_DAYS * 1440.0
			Giardino.refresh_visual(f)
		var s: Vector2i = d.size
		var extent := maxf(maxf(s.x, s.y), float(d.height)) * 1.25
		_cam.size = extent
		var look := Vector3(0, float(d.height) * 0.45, 0)
		_cam.position = look + Vector3(1.0, 0.8, 1.2).normalized() * 10.0
		_cam.look_at(look, Vector3.UP)
		await RenderingServer.frame_post_draw
		await RenderingServer.frame_post_draw
		var img := get_texture().get_image()
		if img:
			ready_icon.emit(id, ImageTexture.create_from_image(img))
		f.queue_free()
		await get_tree().process_frame
