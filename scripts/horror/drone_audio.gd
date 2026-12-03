class_name DroneAudio
extends AudioStreamPlayer
## Suono d'atmosfera generato al volo: un ronzio grave che pulsa, fruscio
## di fondo che cresce con la tensione e scariche improvvise negli spaventi.

const RATE := 22050.0

var intensity: float = 0.0     # 0..1, impostata dal direttore
var _vol: float = 0.0
var _phase_a := 0.0
var _phase_b := 0.0
var _phase_c := 0.0
var _noise := 0.0
var _sting: float = 0.0
var _sting_noise := 0.0
var _playback: AudioStreamGeneratorPlayback


func _ready() -> void:
	var gen := AudioStreamGenerator.new()
	gen.mix_rate = RATE
	gen.buffer_length = 0.25
	stream = gen
	volume_db = -8.0
	bus = "Effetti"        # segue il volume degli effetti
	play()
	_playback = get_stream_playback() as AudioStreamGeneratorPlayback


func sting() -> void:
	_sting = 1.0


func _process(_delta: float) -> void:
	if _playback == null:
		return
	var frames := _playback.get_frames_available()
	var paused: bool = Game.speed == 0 and Game.mode == "live"
	for i in frames:
		_vol = lerpf(_vol, 0.0 if paused else intensity, 0.0004)
		_phase_a = fmod(_phase_a + 48.0 / RATE, 1.0)
		_phase_b = fmod(_phase_b + 48.7 / RATE, 1.0)
		_phase_c = fmod(_phase_c + 0.13 / RATE, 1.0)
		var pulse := 0.6 + 0.4 * sin(TAU * _phase_c)
		var drone := (sin(TAU * _phase_a) + sin(TAU * _phase_b) * 0.8) * 0.18 * pulse
		_noise = lerpf(_noise, randf_range(-1.0, 1.0), 0.08)
		var hiss := _noise * 0.12 * _vol
		var s := (drone + hiss) * _vol
		if _sting > 0.0:
			# scarica breve: fruscio smorzato e un colpo grave, non più un muro di statica
			_sting_noise = lerpf(_sting_noise, randf_range(-1.0, 1.0), 0.25)
			s += _sting_noise * _sting * _sting * 0.12
			s += sin(TAU * _phase_a * 3.0) * _sting * 0.22
			_sting = maxf(0.0, _sting - 1.0 / (RATE * 0.7))
		s = clampf(s, -1.0, 1.0)
		_playback.push_frame(Vector2(s, s))
