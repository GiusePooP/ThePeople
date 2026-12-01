class_name EventDoppelganger
extends HorrorEvent
## Il Sim sbagliato: compare un sosia identico a un Sim della famiglia, con lo
## stesso nome. Gli indizi: non ha ombra, i suoi bisogni non cambiano mai e
## quando non fa niente fissa la telecamera. Entro mezzanotte bisogna
## "cacciare di casa" quello giusto: se si sbaglia, l'originale se ne va per
## sempre. Se non si fa nulla, a mezzanotte l'originale muore e il sosia resta.

var original: Sim = null
var fake: Sim = null


func start(resume_until: float = -1.0) -> void:
	id = "doppelganger"
	title = "Il Sim sbagliato"
	var d := Game.day()
	ends_at = resume_until if resume_until > 0.0 else (d + 1) * 1440.0
	if resume_until > 0.0:
		# da un salvataggio: il sosia è già tra i Sim
		for s in Game.sims:
			if s.is_fake:
				fake = s
		for s in Game.sims:
			if fake and s != fake and s.sim_name == fake.sim_name:
				original = s
		if fake == null or original == null:
			over = true
		return
	var candidates := alive_sims().filter(func(s): return not s.is_fake)
	if candidates.is_empty():
		over = true
		return
	original = candidates.pick_random()
	var far := func(c: Vector2i) -> bool:
		return lot.is_walkable(c) and lot.is_indoor(c) and Vector2(c).distance_to(Vector2(original.cell)) > 4.0
	var c = random_cell(far)
	if c == null:
		c = random_cell(func(c: Vector2i) -> bool: return lot.is_walkable(c))
	fake = director.respawn_sim(original.sim_name, original.look, c)
	fake.make_fake()
	fake.needs = original.needs.duplicate()
	fake.job = {}
	# lo mettiamo in un punto a caso dell'elenco: non si capisce chi sia chi
	Game.sims.erase(fake)
	Game.sims.insert(randi() % (Game.sims.size() + 1), fake)
	Game.notify("Hai sentito %s canticchiare in cucina. Ma %s era in bagno. Ora ci sono due %s." % [original.sim_name, original.sim_name, original.sim_name])


func tick(_dm: float) -> void:
	if over:
		return
	if fake == null or not is_instance_valid(fake) or fake.dead:
		over = true
		return
	if original == null or not is_instance_valid(original) or original.dead:
		over = true
		return
	if fake.current == null and randf() < _dm_chance(_dm):
		fake.speak("fake", 8.0)
	if Game.minutes >= ends_at:
		original.die("è stato trovato senza vita nel suo letto. L'altro %s sorride." % original.sim_name)
		director.sting()
		over = true


func _dm_chance(dm: float) -> float:
	return dm * 0.01


func banish(by: Sim, target: Sim) -> void:
	if target == fake:
		Game.notify("%s urla contro l'altro %s. La cosa si scioglie in fumo nero, sorridendo." % [by.sim_name, target.sim_name])
		target.vanish()
	else:
		Game.notify("%s caccia di casa %s... quello vero. Se ne va in lacrime e non tornerà più. L'altro resta a guardare." % [by.sim_name, target.sim_name])
		target.vanish()
	over = true


func finish() -> void:
	if fake and is_instance_valid(fake) and not fake.dead:
		Game.notify("%s sembra tranquillo. Fin troppo." % fake.sim_name)
