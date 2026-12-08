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

## Generi (0.9.3): classica (i brani qui sopra), jazz, pop, moderna, antica (generati).
const GENRES := ["classica", "jazz", "pop", "moderna", "antica"]
const BLUES := [60, 63, 65, 66, 67, 70, 72, 75]
const PHRYGIAN := [45, 46, 48, 50, 52, 53, 55, 57, 58, 60]

var sim: Sim
var genre := "classica"
var ghost := false          # suona da solo (il pianoforte infestato): nessun Sim, solo musica antica
var notes_left := -1        # per il fantasma: quante note ancora (-1 = senza fine)
var _song: Array = []
var _i := 0
var _wait := 0.0
var _players: Array = []
var _next_p := 0


func setup(s: Sim, g: String = "classica") -> void:
	sim = s
	genre = g if GENRES.has(g) else "classica"
	if s == null:
		ghost = true
		genre = "antica"
	for i in 4:
		var p := AudioStreamPlayer3D.new()
		p.bus = "Effetti"
		p.unit_size = 10.0
		p.volume_db = -2.0
		add_child(p)
		_players.append(p)
	_pick()


func _skill() -> float:
	if ghost or sim == null:
		return 10.0
	return float(sim.skills.get("creativita", 0.0))


func _pick() -> void:
	if genre != "classica":
		_song = generate(genre)
		_i = 0
		_wait = 0.6
		return
	var lvl := _skill()
	var ok := SONGS.filter(func(x): return lvl >= float(x[1]))
	# con più abilità preferisce i brani più difficili
	ok.sort_custom(func(a, b): return int(a[1]) > int(b[1]))
	_song = ok[0] if randf() < 0.6 else ok.pick_random()
	_i = 0
	_wait = 0.6


func song_name() -> String:
	return str(_song[0]) if not _song.is_empty() else ""


## Un brano inventato sul momento, nello stile del genere.
static func generate(g: String) -> Array:
	var notes: Array = []
	match g:
		"jazz":
			# swing sulla scala blues: lunga-corta, con qualche pausa
			var n: int = BLUES[randi() % 4]
			for i in 32:
				n = BLUES[clampi(BLUES.find(n) + randi_range(-2, 2), 0, BLUES.size() - 1)]
				notes.append([n if randf() > 0.1 else 0, 0.66 if i % 2 == 0 else 0.34])
			return ["Improvvisazione", 0, 120, notes]
		"pop":
			# I-V-vi-IV in arpeggi
			for chord in [[60, 64, 67], [55, 59, 62], [57, 60, 64], [53, 57, 60]]:
				for r in 2:
					for x in chord:
						notes.append([x + 12 * int(r == 1 and x < 60), 0.5])
					notes.append([chord[1] + 12, 1])
			return ["Canzone", 0, 116, notes]
		"moderna":
			# toni interi e grappoli dissonanti
			var base := 54 + randi() % 6
			for i in 24:
				notes.append([base + 2 * randi_range(0, 6) if randf() > 0.15 else 0, [0.25, 0.5, 0.75, 1.5].pick_random()])
			return ["Studio", 0, 90, notes]
		"antica":
			# modo frigio, lentissimo, con il tritono che torna
			for i in 20:
				var x: int = PHRYGIAN.pick_random()
				if randf() < 0.2:
					x = 51         # il tritono
				notes.append([x, [1.5, 2.0, 3.0].pick_random()])
			return ["Senza titolo", 0, 54, notes]
	return ["", 0, 100, [[60, 1]]]


func _process(delta: float) -> void:
	if Game.speed == 0:
		return
	if not ghost and (sim == null or not is_instance_valid(sim)):
		return
	if ghost and notes_left == 0:
		queue_free()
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
	if sim and sim.sanity < 35.0 and randf() < 0.06:
		midi += [-6, 6, 11, -13].pick_random()        # una nota che non dovrebbe esserci
	if ghost and notes_left > 0:
		notes_left -= 1
	_note(midi)


func _note(midi: int) -> void:
	midi = clampi(midi, 36, 84)
	var base := 48 if midi < 54 else (60 if midi < 66 else 72)
	var p: AudioStreamPlayer3D = _players[_next_p]
	_next_p = (_next_p + 1) % _players.size()
	p.stream = load("res://assets/audio/sfx/piano_%s.wav" % {48: "c3", 60: "c4", 72: "c5"}[base])
	p.pitch_scale = pow(2.0, (midi - base) / 12.0)
	p.play()
