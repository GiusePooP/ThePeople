extends Node
## Gestione dell'audio: bus (Musica, Effetti, Voci), musica con dissolvenze,
## effetti dell'interfaccia e suoni brevi. Tutti i suoni sono generati da
## tools/genera_audio.py.

const SFX_DIR := "res://assets/audio/sfx/%s.wav"
const BUS_VOLUME := {"Musica": -7.0, "Effetti": -5.0, "Voci": -3.0}

var _music: AudioStreamPlayer          # brano che sta suonando (o sfumando in entrata)
var _music_b: AudioStreamPlayer        # l'altro lettore, per le dissolvenze incrociate
var _tweens: Dictionary = {}
var _pool: Array[AudioStreamPlayer] = []
var _cache: Dictionary = {}
var _last_hover := 0
var _mode_track := false               # sta suonando la musica di Compra/Costruisci
var _decay_t := 0.0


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
	_timbre_buses()
	_music = AudioStreamPlayer.new()
	_music.bus = "Musica"
	add_child(_music)
	_music_b = AudioStreamPlayer.new()
	_music_b.bus = "Musica"
	add_child(_music_b)
	for i in 8:
		var p := AudioStreamPlayer.new()
		p.bus = "Effetti"
		add_child(p)
		_pool.append(p)


## Timbri delle voci: roca (un filo di distorsione, meno acuti), nasale
## (picco sulle frequenze medie), dolce (acuti smussati). Mandano tutti su "Voci".
func _timbre_buses() -> void:
	for spec in [["Voci_roca", "roca"], ["Voci_nasale", "nasale"], ["Voci_dolce", "dolce"]]:
		if AudioServer.get_bus_index(spec[0]) != -1:
			continue
		AudioServer.add_bus()
		var i := AudioServer.bus_count - 1
		AudioServer.set_bus_name(i, spec[0])
		AudioServer.set_bus_send(i, "Voci")
		match spec[1]:
			"roca":
				var d := AudioEffectDistortion.new()
				d.mode = AudioEffectDistortion.MODE_OVERDRIVE
				d.drive = 0.25
				d.post_gain = -3.0
				AudioServer.add_bus_effect(i, d)
				var lp := AudioEffectLowPassFilter.new()
				lp.cutoff_hz = 3200.0
				AudioServer.add_bus_effect(i, lp)
			"nasale":
				var bp := AudioEffectBandPassFilter.new()
				bp.cutoff_hz = 1400.0
				bp.resonance = 0.65
				AudioServer.add_bus_effect(i, bp)
				var amp := AudioEffectAmplify.new()
				amp.volume_db = 4.0
				AudioServer.add_bus_effect(i, amp)
			"dolce":
				var lp2 := AudioEffectLowPassFilter.new()
				lp2.cutoff_hz = 2400.0
				AudioServer.add_bus_effect(i, lp2)


## Col declino del mondo la musica di Compra e Costruisci si guasta: rallenta,
## si stona, salta come un nastro rovinato.
## Gli effetti del mondo seguono il tempo del gioco: in pausa si fermano, più veloce
## va il tempo più vanno veloci e acuti. L'interfaccia e la musica no.
const SPEED_PITCH := [1.0, 1.0, 1.25, 1.5]
var _warp_t := 0.0


func world_pitch() -> float:
	if Game.dreaming:
		return 1.0
	return SPEED_PITCH[clampi(Game.speed, 0, 3)]


func world_paused() -> bool:
	return Game.speed == 0 and not Game.dreaming


func _apply_warp(force: bool = false) -> void:
	var paused := world_paused()
	var pitch := 1.0 if Game.dreaming else world_pitch()
	for p in _pool:
		if p.get_meta("ui", false):
			continue
		_warp_player(p, paused, pitch)
	for p in get_tree().root.find_children("*", "AudioStreamPlayer3D", true, false):
		if not p.get_meta("realtime", false):
			_warp_player(p, paused, pitch)
	for p in get_tree().get_nodes_in_group("world_sound"):
		if p is AudioStreamPlayer:
			_warp_player(p, paused, pitch)


func _warp_player(p: Node, paused: bool, pitch: float) -> void:
	if not p.has_meta("base_pitch"):
		p.set_meta("base_pitch", p.pitch_scale)
	p.pitch_scale = float(p.get_meta("base_pitch")) * pitch
	p.stream_paused = paused


func _process(delta: float) -> void:
	_warp_t += delta
	if _warp_t > 0.2:
		_warp_t = 0.0
		_apply_warp()
	if not _mode_track or not _music.playing:
		return
	var k := Game.distortion()
	if k <= 0.0:
		_music.pitch_scale = 1.0
		return
	var t := Time.get_ticks_msec() / 1000.0
	_music.pitch_scale = maxf(0.5, 1.0 - k * 0.2 + sin(t * 0.9) * k * 0.03 + sin(t * 5.3) * k * k * 0.012)
	_decay_t += delta
	if _decay_t < 0.5:
		return
	_decay_t = 0.0
	# il nastro salta solo quando il mondo è già messo male (prima sembrava un difetto)
	if k > 0.55 and randf() < (k - 0.55) * 0.5:
		var pos := _music.get_playback_position()
		if randf() < 0.7:
			_music.seek(maxf(0.0, pos - randf_range(0.08, 0.35)))   # il nastro salta indietro
		else:
			_music.seek(pos + randf_range(0.2, 0.8))                # o in avanti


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
	player.set_meta("ui", name.begins_with("ui_") or _ui_call)
	player.set_meta("base_pitch", pitch)
	player.pitch_scale = pitch if player.get_meta("ui") else pitch * world_pitch()
	player.stream_paused = false
	player.play()


## Zittisce tutti gli effetti in corso (fine partita, ritorno al menù).
func stop_all_sfx() -> void:
	for p in _pool:
		p.stop()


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
	p.set_meta("base_pitch", pitch)
	p.pitch_scale = pitch * world_pitch()
	parent.add_child(p)
	p.global_position = pos
	p.finished.connect(p.queue_free)
	p.play()


## Suoni dell'interfaccia, con una leggera variazione di intonazione.
var _ui_call := false


func ui(name: String) -> void:
	if name == "ui_hover":
		var now := Time.get_ticks_msec()
		if now - _last_hover < 45:
			return
		_last_hover = now
	_ui_call = true
	sfx(name, 0.0, randf_range(0.96, 1.04))
	_ui_call = false


## Collega i suoni di passaggio e clic a un pulsante.
func hook(b: BaseButton, press_sound: String = "ui_click") -> void:
	b.mouse_entered.connect(func():
		if not b.disabled:
			ui("ui_hover"))
	b.pressed.connect(func(): ui(press_sound))


## Cambia brano con una dissolvenza incrociata: il vecchio sfuma mentre il
## nuovo entra. Mai due brani a volume pieno insieme, mai stacchi netti.
func play_music(path: String, fade: float = 2.0) -> void:
	if not path.contains("compra") and not path.contains("costruisci"):
		_mode_track = false
		_music.pitch_scale = 1.0
		_music_b.pitch_scale = 1.0
	var s = load(path)
	if s == null:
		return
	if s is AudioStreamOggVorbis:
		s.loop = true
	if _music.stream == s and _music.playing:
		_fade(_music, 0.0, fade)
		return
	# il brano attuale passa sul secondo lettore e sfuma
	var old := _music
	_music = _music_b
	_music_b = old
	if _music_b.playing:
		_fade(_music_b, -50.0, fade, true)
	_music.stream = s
	_music.volume_db = -40.0
	_music.play()
	_fade(_music, 0.0, fade)


## Musica della modalità di gioco: Compra e Costruisci hanno la loro, in Vivi
## c'è solo il suono del mondo (le musiche sfumano l'una nell'altra).
func mode_music(mode: String, fade: float = 2.0) -> void:
	_mode_track = mode in ["buy", "build"]
	match mode:
		"buy":
			play_music("res://assets/audio/musica/compra.ogg", fade)
		"build":
			play_music("res://assets/audio/musica/costruisci.ogg", fade)
		_:
			stop_music(fade)


func stop_music(fade: float = 2.0) -> void:
	for p in [_music, _music_b]:
		if p.playing:
			_fade(p, -50.0, fade, true)


func _fade(p: AudioStreamPlayer, db: float, secs: float, stop_after: bool = false) -> void:
	if _tweens.has(p) and _tweens[p]:
		_tweens[p].kill()
	var tw := create_tween()
	_tweens[p] = tw
	tw.tween_property(p, "volume_db", db, maxf(0.05, secs))
	if stop_after:
		tw.tween_callback(p.stop)


func _stream(path: String) -> AudioStream:
	if not _cache.has(path):
		_cache[path] = load(path) if ResourceLoader.exists(path) else null
	return _cache[path]
