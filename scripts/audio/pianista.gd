class_name Pianista
extends Node3D
## Il Sim al pianoforte suona davvero: brani di pubblico dominio, scelti in base
## alla Creatività. Con poca abilità sbaglia note e va fuori tempo; con la mente
## fragile ogni tanto esce una nota che non dovrebbe esserci.

## Brani: [nome, livello minimo, battiti al minuto, note [midi, durata in battiti]] (0 = pausa)
const SONGS := [
	["Fra Martino", 0, 110, [[60, 1], [62, 1], [64, 1], [60, 1], [60, 1], [62, 1], [64, 1], [60, 1],
		[64, 1], [65, 1], [67, 2], [64, 1], [65, 1], [67, 2],
		[67, 0.5], [69, 0.5], [67, 0.5], [65, 0.5], [64, 1], [60, 1], [67, 0.5], [69, 0.5], [67, 0.5], [65, 0.5], [64, 1], [60, 1],
		[60, 1], [55, 1], [60, 2], [60, 1], [55, 1], [60, 2]]],
	["Ah vous dirai-je maman", 0, 100, [[60, 1], [60, 1], [67, 1], [67, 1], [69, 1], [69, 1], [67, 2],
		[65, 1], [65, 1], [64, 1], [64, 1], [62, 1], [62, 1], [60, 2],
		[67, 1], [67, 1], [65, 1], [65, 1], [64, 1], [64, 1], [62, 2],
		[67, 1], [67, 1], [65, 1], [65, 1], [64, 1], [64, 1], [62, 2],
		[60, 1], [60, 1], [67, 1], [67, 1], [69, 1], [69, 1], [67, 2],
		[65, 1], [65, 1], [64, 1], [64, 1], [62, 1], [62, 1], [60, 2]]],
	["Inno alla gioia", 3, 104, [[64, 1], [64, 1], [65, 1], [67, 1], [67, 1], [65, 1], [64, 1], [62, 1],
		[60, 1], [60, 1], [62, 1], [64, 1], [64, 1.5], [62, 0.5], [62, 2],
		[64, 1], [64, 1], [65, 1], [67, 1], [67, 1], [65, 1], [64, 1], [62, 1],
		[60, 1], [60, 1], [62, 1], [64, 1], [62, 1.5], [60, 0.5], [60, 2]]],
	["Per Elisa", 7, 132, [[76, 0.5], [75, 0.5], [76, 0.5], [75, 0.5], [76, 0.5], [71, 0.5], [74, 0.5], [72, 0.5], [69, 1.5],
		[60, 0.5], [64, 0.5], [69, 0.5], [71, 1.5], [64, 0.5], [68, 0.5], [71, 0.5], [72, 1.5],
		[64, 0.5], [76, 0.5], [75, 0.5], [76, 0.5], [75, 0.5], [76, 0.5], [71, 0.5], [74, 0.5], [72, 0.5], [69, 1.5],
		[60, 0.5], [64, 0.5], [69, 0.5], [71, 1.5], [64, 0.5], [72, 0.5], [71, 0.5], [69, 2]]],
]

var sim: Sim
var _song: Array = []
var _i := 0
var _wait := 0.0
var _players: Array = []
var _next_p := 0


func setup(s: Sim) -> void:
	sim = s
	for i in 4:
		var p := AudioStreamPlayer3D.new()
		p.bus = "Effetti"
		p.unit_size = 10.0
		p.volume_db = -2.0
		add_child(p)
		_players.append(p)
	_pick()


func _skill() -> float:
	return float(sim.skills.get("creativita", 0.0))


func _pick() -> void:
	var lvl := _skill()
	var ok := SONGS.filter(func(x): return lvl >= float(x[1]))
	# con più abilità preferisce i brani più difficili
	ok.sort_custom(func(a, b): return int(a[1]) > int(b[1]))
	_song = ok[0] if randf() < 0.6 else ok.pick_random()
	_i = 0
	_wait = 0.6


func song_name() -> String:
	return str(_song[0]) if not _song.is_empty() else ""


func _process(delta: float) -> void:
	if sim == null or not is_instance_valid(sim) or Game.speed == 0:
		return
	_wait -= delta
	if _wait > 0.0:
		return
	var notes: Array = _song[3]
	if _i >= notes.size():
		_pick()
		_wait = 1.5
		return
	var n: Array = notes[_i]
	_i += 1
	var lvl := _skill()
	var beat := 60.0 / float(_song[2])
	# poca abilità: tempo incerto
	_wait = float(n[1]) * beat * (1.0 + randf_range(-1.0, 1.0) * maxf(0.0, 0.25 - lvl * 0.025))
	var midi: int = int(n[0])
	if midi <= 0:
		return
	if randf() < maxf(0.0, 0.18 - lvl * 0.02):
		midi += [-2, -1, 1, 2].pick_random()          # nota sbagliata
	if sim.sanity < 35.0 and randf() < 0.06:
		midi += [-6, 6, 11, -13].pick_random()        # una nota che non dovrebbe esserci
	_note(midi)


func _note(midi: int) -> void:
	var base := 48 if midi < 54 else (60 if midi < 66 else 72)
	var p: AudioStreamPlayer3D = _players[_next_p]
	_next_p = (_next_p + 1) % _players.size()
	p.stream = load("res://assets/audio/sfx/piano_%s.wav" % {48: "c3", 60: "c4", 72: "c5"}[base])
	p.pitch_scale = pow(2.0, (midi - base) / 12.0)
	p.play()
