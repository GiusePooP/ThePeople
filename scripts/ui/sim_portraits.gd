class_name SimPortraits
extends SubViewport
## Fotografa il volto dei Sim in un mondo 3D separato, per i ritratti del pannello.
## Le foto si rifanno solo quando cambia l'aspetto (vestiti, capelli, età...).

signal ready_portrait(key: String, tex: Texture2D)

var _cam: Camera3D
var _holder: Node3D
var _cache: Dictionary = {}     # chiave -> Texture2D
var _queue: Array = []          # [chiave, aspetto]
var _busy := false


func _init() -> void:
	size = Vector2i(96, 96)
	own_world_3d = true
	transparent_bg = true
	render_target_update_mode = SubViewport.UPDATE_ALWAYS


func _ready() -> void:
	var env := WorldEnvironment.new()
	var e := Environment.new()
	e.background_mode = Environment.BG_CLEAR_COLOR
	e.ambient_light_source = Environment.AMBIENT_SOURCE_COLOR
	e.ambient_light_color = Color(0.8, 0.8, 0.88)
	e.ambient_light_energy = 0.75
	env.environment = e
	add_child(env)
	var sun := DirectionalLight3D.new()
	sun.rotation_degrees = Vector3(-30, 25, 0)
	sun.light_energy = 1.1
	add_child(sun)
	_cam = Camera3D.new()
	_cam.fov = 28.0
	add_child(_cam)
	_holder = Node3D.new()
	add_child(_holder)


static func key_of(look: Dictionary) -> String:
	return str(hash(var_to_str(look)))


## Il ritratto, se è già pronto; altrimenti lo mette in coda e lo darà col segnale.
func portrait(look: Dictionary) -> Texture2D:
	var k := key_of(look)
	if _cache.has(k):
		return _cache[k]
	if DisplayServer.get_name() == "headless":
		return null
	if not _queue.any(func(q): return q[0] == k):
		_queue.append([k, look.duplicate(true)])
		if not _busy:
			_busy = true          # subito: due richieste nello stesso fotogramma non devono partire insieme
			_shoot.call_deferred()
	return null


func _shoot() -> void:
	_busy = true
	while not _queue.is_empty():
		var job: Array = _queue.pop_front()
		for old in _holder.get_children():
			_holder.remove_child(old)
			old.queue_free()
		var body := SimBody.new()
		_holder.add_child(body)
		body.build(job[1])
		body.set_pose("stand")
		await get_tree().process_frame
		var head: Node3D = body.get("_head")
		var hp: Vector3 = head.global_position + Vector3(0, 0.03, 0) if head else Vector3(0, 1.62, 0)
		_cam.position = hp + Vector3(0.18, 0.02, 0.78)
		_cam.look_at(hp, Vector3.UP)
		await RenderingServer.frame_post_draw
		await RenderingServer.frame_post_draw
		var img := get_texture().get_image()
		_holder.remove_child(body)   # via subito dal set, non a fine fotogramma
		body.queue_free()
		if img:
			var tex := ImageTexture.create_from_image(img)
			_cache[job[0]] = tex
			ready_portrait.emit(job[0], tex)
	_busy = false
