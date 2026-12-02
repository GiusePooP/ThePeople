extends Node
## Gestione dell'audio: bus (Musica, Effetti, Voci), musica con dissolvenze,
## effetti dell'interfaccia e suoni brevi. Tutti i suoni sono generati da
## tools/genera_audio.py.

const SFX_DIR := "res://assets/audio/sfx/%s.wav"
const BUS_VOLUME := {"Musica": -7.0, "Effetti": -5.0, "Voci": -3.0}

var _music: AudioStreamPlayer
var _music_tween: Tween
var _pool: Array[AudioStreamPlayer] = []
var _cache: Dictionary = {}
var _last_hover := 0


func _ready() -> void:
	process_mode = Node.PROCESS_MODE_ALWAYS
	for b in BUS_VOLUME:
		if AudioServer.get_bus_index(b) == -1:
			AudioServer.add_bus()
			var i := AudioServer.bus_count - 1
			AudioServer.set_bus_name(i, b)
			AudioServer.set_bus_send(i, "Master")
		set_volume(b, Game.volumes.get(b, 0.8), false)
	var vi := AudioServer.get_bus_index("Voci")
	if AudioServer.get_bus_effect_count(vi) == 0:
		var rev := AudioEffectReverb.new()
		rev.room_size = 0.25
		rev.wet = 0.12
		rev.dry = 1.0
		AudioServer.add_bus_effect(vi, rev)
	_music = AudioStreamPlayer.new()
	_music.bus = "Musica"
	add_child(_music)
	for i in 8:
		var p := AudioStreamPlayer.new()
		p.bus = "Effetti"
		add_child(p)
		_pool.append(p)


## Volume di un bus da 0 a 1 (1 = livello di mixaggio previsto).
func set_volume(bus: String, v: float, save: bool = true) -> void:
	var i := AudioServer.get_bus_index(bus)
	if i < 0:
		return
	Game.volumes[bus] = clampf(v, 0.0, 1.0)
	AudioServer.set_bus_volume_db(i, BUS_VOLUME[bus] + linear_to_db(maxf(v, 0.0001) / 0.8))
	AudioServer.set_bus_mute(i, v <= 0.01)
	if save:
		Game.save_setting("audio", bus, v)


func sfx(name: String, volume_db: float = 0.0, pitch: float = 1.0) -> void:
	var s := _stream(SFX_DIR % name)
	if s == null:
		return
	var player: AudioStreamPlayer = null
	for p in _pool:
		if not p.playing:
			player = p
			break
	if player == null:
		player = _pool[0]
	player.stream = s
	player.volume_db = volume_db
	player.pitch_scale = pitch
	player.play()


## Suono posizionale da attaccare a un oggetto 3D (il chiamante lo aggiunge alla scena).
## Si sente più forte quando la telecamera è vicina.
func player_3d(name: String, volume_db: float = 0.0, unit_size: float = 14.0) -> AudioStreamPlayer3D:
	var p := AudioStreamPlayer3D.new()
	p.stream = _stream(SFX_DIR % name)
	p.bus = "Effetti"
	p.volume_db = volume_db
	p.unit_size = unit_size
	p.max_distance = 80.0
	p.attenuation_model = AudioStreamPlayer3D.ATTENUATION_INVERSE_DISTANCE
	return p


## Suona una volta un effetto nel punto indicato del mondo.
func sfx_at(parent: Node, pos: Vector3, name: String, volume_db: float = 0.0, pitch: float = 1.0) -> void:
	if parent == null or not parent.is_inside_tree():
		return
	var p := player_3d(name, volume_db)
	p.pitch_scale = pitch
	parent.add_child(p)
	p.global_position = pos
	p.finished.connect(p.queue_free)
	p.play()


## Suoni dell'interfaccia, con una leggera variazione di intonazione.
func ui(name: String) -> void:
	if name == "ui_hover":
		var now := Time.get_ticks_msec()
		if now - _last_hover < 45:
			return
		_last_hover = now
	sfx(name, 0.0, randf_range(0.96, 1.04))


## Collega i suoni di passaggio e clic a un pulsante.
func hook(b: BaseButton, press_sound: String = "ui_click") -> void:
	b.mouse_entered.connect(func():
		if not b.disabled:
			ui("ui_hover"))
	b.pressed.connect(func(): ui(press_sound))


func play_music(path: String, fade: float = 2.0) -> void:
	var s = load(path)
	if s == null:
		return
	if s is AudioStreamOggVorbis:
		s.loop = true
	if _music.stream == s and _music.playing:
		return
	_music.stream = s
	_music.volume_db = -40.0
	_music.play()
	_fade_to(0.0, fade)


func stop_music(fade: float = 2.0) -> void:
	if not _music.playing:
		return
	_fade_to(-45.0, fade, true)


func _fade_to(db: float, secs: float, stop_after: bool = false) -> void:
	if _music_tween:
		_music_tween.kill()
	_music_tween = create_tween()
	_music_tween.tween_property(_music, "volume_db", db, secs)
	if stop_after:
		_music_tween.tween_callback(_music.stop)


func _stream(path: String) -> AudioStream:
	if not _cache.has(path):
		_cache[path] = load(path) if ResourceLoader.exists(path) else null
	return _cache[path]
