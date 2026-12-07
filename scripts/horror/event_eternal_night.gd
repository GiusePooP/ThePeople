class_name EventEternalNight
extends HorrorEvent
## Notte eterna: il sole non sorge fino a metà mattina e una folla di figure nere
## circonda la casa. Si muovono solo quando nessuno le guarda (fuori
## dall'inquadratura) e non entrano nella luce di lampade e schermi accesi.
## Se raggiungono un Sim, lo portano via.

const DURATION := 12.0 * 60.0   # dalle 21 alle 9: l'alba arriva in ritardo
const MAX_FIGURES := 45
const KILL_DIST := 1.2
const SCARE_DIST := 4.5

var figures: Array[HorrorEntity] = []
var _spawn_acc: float = 0.0
var _hint_given := false
var _blackout_at: float = 0.0


func start(resume_until: float = -1.0) -> void:
	id = "eternal_night"
	title = "Notte eterna"
	ends_at = resume_until if resume_until > 0.0 else Game.minutes + DURATION
	if resume_until <= 0.0:
		Giardino.wither(lot, 0.3)   # senza sole le piante non durano
	director.forced_night = true
	Game.clock_glitch = true
	_blackout_at = Game.minutes + randf_range(240.0, 420.0)
	for i in 4 + fase * 2:
		_spawn()
	Game.notify("Il sole non è tramontato: si è spento. E là fuori c'è qualcuno. Tanti qualcuno.")


func tick(dm: float) -> void:
	if Game.minutes >= ends_at:
		over = true
		return
	_spawn_acc += dm
	if _spawn_acc >= 25.0 and figures.size() < mini(MAX_FIGURES, fase * 10):
		_spawn_acc = 0.0
		_spawn()
		_spawn()
	if not _hint_given and Game.minutes > ends_at - DURATION + 90.0:
		_hint_given = true
		Game.notify("Le figure non si muovono mentre le guardi. E sembrano evitare la luce.")
	# ogni tanto la luce salta: le difese cadono per qualche minuto
	if Game.minutes >= _blackout_at:
		_blackout_at = Game.minutes + randf_range(300.0, 480.0)
		director.blackout(12.0)
		Game.notify("Le luci tremano e si spengono...")

	var sims := alive_sims()
	var can_enter := func(c: Vector2i) -> bool: return not lot.is_lit(c)
	for f in figures:
		if not is_instance_valid(f):
			continue
		var target := nearest_sim(f.position)
		if target == null:
			continue
		var watched := in_view(f.global_position + Vector3(0, 1.2, 0))
		if watched:
			f.face(target.global_position)
		else:
			f.walk_to(sim_goals(target), dm, 1.0, can_enter)
		for s in sims:
			if s.dead:
				continue
			var d := f.dist_to(s)
			if d < KILL_DIST and not s.lot.is_lit(s.cell):
				_touch(f, s)
			elif d < SCARE_DIST and watched:
				s.scare(f.global_position, 0.8, "shadow")
			if d < SCARE_DIST + 2.0 and not s.lot.is_lit(s.cell):
				s.lose_sanity(0.25 * dm, "è impazzito nel buio, circondato dalle figure.")


## Una figura raggiunge un Sim al buio: di solito è il terrore (sanità mentale),
## raramente lo porta via o lo fa diventare una di loro.
var _touched: Dictionary = {}


func _touch(f: HorrorEntity, s: Sim) -> void:
	if Game.minutes - float(_touched.get(s, -999.0)) < 30.0:
		return
	_touched[s] = Game.minutes
	director.sting()
	var r := randf()
	# nelle prime fasi spaventano soltanto; all'assedio portano via, al culmine di più
	var kill: float = [0.0, 0.0, 0.0, 0.0, 0.1, 0.18][fase]
	if r < kill:
		s.die("è stato trascinato via dalle figure nere. Non si è più trovato.")
	elif r < kill * 1.4:
		var p := s.position
		s.vanish(true)
		Game.notify("%s si è fermato in mezzo al prato. La pelle è diventata nera, poi tutto il resto. Ora è una di loro." % s.sim_name)
		var nf := HorrorFactory.shadow_figure(lot)
		add_child(nf)
		nf.position = p
		figures.append(nf)
	else:
		s.lose_sanity(10.0 + fase * 5.0, "è morto di terrore quando una figura nera gli ha toccato la spalla.")
		if not s.dead:
			s.scare(f.global_position, 1.0, "shadow")
			Game.notify("Una figura nera ha toccato %s. Un gelo che non passa." % s.sim_name)


func _spawn() -> void:
	var hc := house_center()
	var sims := alive_sims()
	var c = random_cell(func(c: Vector2i) -> bool:
		if not lot.is_walkable(c) or lot.is_indoor(c):
			return false
		if Vector2(c).distance_to(hc) < 7.0:
			return false
		for s in sims:
			if Vector2(c).distance_to(Vector2(s.cell)) < 5.0:
				return false
		return true)
	if c == null:
		return
	var f := HorrorFactory.shadow_figure(lot)
	add_child(f)
	f.position = Lot.cell_center(c)
	f.face(Vector3(hc.x, 0, hc.y))
	figures.append(f)


func finish() -> void:
	director.forced_night = false
	Game.clock_glitch = false
	for f in figures:
		if is_instance_valid(f):
			f.fade_out(1.5)
	figures.clear()
	Game.notify("All'improvviso è giorno. Le figure non ci sono più. Restano solo le impronte nell'erba.")
