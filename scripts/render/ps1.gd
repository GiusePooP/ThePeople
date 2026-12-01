class_name Ps1
extends RefCounted
## Materiali in stile PlayStation 1 condivisi da tutto il gioco.
## enabled = false torna alla grafica "liscia" (jitter spento).

static var enabled: bool = true
static var _shader: Shader
static var _grain: ImageTexture
static var _cache: Dictionary = {}
static var _all: Array[ShaderMaterial] = []


static func shader() -> Shader:
	if _shader == null:
		_shader = load("res://shaders/ps1.gdshader")
	return _shader


## Materiale a tinta unita, con una grana leggera che imita le texture a bassa risoluzione.
static func mat(color: Color, grain: bool = true, emission: float = 0.0) -> ShaderMaterial:
	var key := "%s|%s|%s" % [color.to_html(), grain, emission]
	if _cache.has(key):
		return _cache[key]
	var m := _new()
	m.set_shader_parameter("albedo", color)
	if grain:
		m.set_shader_parameter("tex", grain_texture())
		m.set_shader_parameter("use_tex", true)
	m.set_shader_parameter("emission", emission)
	_cache[key] = m
	return m


static func textured(tex: Texture2D, tint: Color = Color.WHITE) -> ShaderMaterial:
	var m := _new()
	m.set_shader_parameter("albedo", tint)
	m.set_shader_parameter("tex", tex)
	m.set_shader_parameter("use_tex", true)
	return m


static func vertex_colored() -> ShaderMaterial:
	var m := _new()
	m.set_shader_parameter("use_vertex_color", true)
	m.set_shader_parameter("tex", grain_texture())
	m.set_shader_parameter("use_tex", true)
	m.set_shader_parameter("uv_scale", Vector2(1.0, 1.0))
	return m


static func _new() -> ShaderMaterial:
	var m := ShaderMaterial.new()
	m.shader = shader()
	m.set_shader_parameter("jitter", 1.0 if enabled else 0.0)
	_all.append(m)
	return m


static func set_enabled(on: bool) -> void:
	enabled = on
	for m in _all:
		if is_instance_valid(m):
			m.set_shader_parameter("jitter", 1.0 if on else 0.0)


## Texture di grana 16x16 in scala di grigi chiari, senza filtro.
static func grain_texture() -> ImageTexture:
	if _grain == null:
		var img := Image.create(16, 16, false, Image.FORMAT_RGBA8)
		var rng := RandomNumberGenerator.new()
		rng.seed = 616
		for y in 16:
			for x in 16:
				var v := 0.9 + rng.randf() * 0.1
				img.set_pixel(x, y, Color(v, v, v))
		_grain = ImageTexture.create_from_image(img)
	return _grain
