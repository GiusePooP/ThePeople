class_name ClockChime
extends Node3D
## Dodici rintocchi dell'orologio a pendolo, in tempo reale, poi si elimina.

const TOLLS := 12
const GAP := 1.7

var _player: AudioStreamPlayer3D
var _n := 0
var _t := 0.0


func _ready() -> void:
	_player = Audio.player_3d("rintocco", 6.0, 22.0)
	add_child(_player)
	_toll()


func _process(delta: float) -> void:
	_t += delta
	if _t >= GAP:
		_t = 0.0
		if _n >= TOLLS:
			queue_free()
			return
		_toll()


func _toll() -> void:
	_n += 1
	_player.pitch_scale = 1.0 - _n * 0.006       # ogni colpo un filo più grave
	_player.play()
	if _n == TOLLS:
		Audio.sfx("sting_3", -10.0, 0.6)
