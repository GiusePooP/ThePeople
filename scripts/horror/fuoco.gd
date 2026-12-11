class_name Fuoco
extends Node
## Il fuoco. Un oggetto che brucia si consuma in una quarantina di minuti e, se il
## fuoco non è sotto controllo, passa agli oggetti vicini. Chi gli sta troppo
## vicino rischia di morire. Si spegne a mano ("Spegni il fuoco": si può restare
## avvolti dalle fiamme) o chiamando i pompieri (chiamarli senza motivo costa una
## multa). Un fuoco appiccato apposta (bruciare il pianoforte infestato) resta lì,
## sotto controllo. Può partire anche per caso: dal fornello, dal barbecue, da un
## cortocircuito quando l'hacker si è preso la casa.

const BURN_TIME := 40.0
const SPREAD_EVERY := 8.0
const SPREAD_DIST := 1.7
const FIREFIGHTERS_AFTER := 20.0
const FINE := 200
const NONFLAMMABLE := ["lapide", "wc", "lavandino", "doccia", "vasca", "scale", "cassetta_posta"]
const EXTINGUISH_AD := {"id": "spegni", "label": "Spegni il fuoco", "dur": 12.0, "fx": {}, "use": "near", "pose": "use", "special": "extinguish"}

var director = null
var key := "fuoco"
var curse := ""
var firefighters_at := -1.0
var _acc := 0.0
var _flames: Dictionary = {}     # Furniture -> Node3D


func reset() -> void:
	for f in _flames.keys():
		_remove_visual(f)
	_flames.clear()
	firefighters_at = -1.0


func burning() -> Array:
	var out: Array = []
	for f in (Game.piani.all_furniture() if Game.piani else director.lot.furniture):
		if f.has_meta("in_fiamme"):
			out.append(f)
	return out


func is_burning(f: Furniture) -> bool:
	return is_instance_valid(f) and f.has_meta("in_fiamme")


## Accende un oggetto. controlled = appiccato apposta: non si allarga.
func ignite(f: Furniture, controlled: bool = false) -> void:
	if not is_instance_valid(f) or f.has_meta("in_fiamme") or NONFLAMMABLE.has(f.def_id):
		return
	f.set_meta("in_fiamme", 0.0)
	if controlled:
		f.set_meta("fuoco_controllato", true)
	for s in f.occupants():
		s.interrupt()
	_add_visual(f)
	if not controlled:
		Audio.sfx("sting_2", -6.0, 0.6)
		director._note("%s ha preso fuoco!" % f.def.name)


func extinguish(f: Furniture) -> void:
	if not is_instance_valid(f):
		return
	f.remove_meta("in_fiamme")
	if f.has_meta("fuoco_controllato"):
		f.remove_meta("fuoco_controllato")
	_remove_visual(f)


func tick(dm: float) -> void:
	if firefighters_at > 0.0 and Game.minutes >= firefighters_at:
		firefighters_at = -1.0
		var n := 0
		for f in burning():
			extinguish(f)
			n += 1
		Game.notify("Arrivano i pompieri a sirene spiegate. In pochi minuti il fuoco è spento (%d oggetti salvati)." % n if n > 0 else "Arrivano i pompieri. Il fuoco è già spento.")
	var fires := burning()
	if fires.is_empty():
		return
	_acc += dm
	var step := _acc >= SPREAD_EVERY
	if step:
		_acc = 0.0
	for f in fires:
		if not _flames.has(f):
			_add_visual(f)
		var t := float(f.get_meta("in_fiamme")) + dm / BURN_TIME
		f.set_meta("in_fiamme", t)
		if t >= 1.0:
			_burn_out(f)
			continue
		if step:
			_danger(f)
			if not f.has_meta("fuoco_controllato"):
				_spread(f)


func _spread(f: Furniture) -> void:
	var l: Lot = Piani.lot_of(f) if Piani.lot_of(f) else director.lot
	for o in l.furniture:
		if o == f or o.has_meta("in_fiamme") or NONFLAMMABLE.has(o.def_id):
			continue
		if o.position.distance_to(f.position) < SPREAD_DIST and randf() < 0.3:
			ignite(o)


func _danger(f: Furniture) -> void:
	var controlled := f.has_meta("fuoco_controllato")
	for s in Game.sims.duplicate():
		if s.dead or s.at_work or not s.visible:
			continue
		var d: float = s.global_position.distance_to(f.global_position)
		if d < 1.1 and not controlled and randf() < 0.15:
			s.die("è morto nell'incendio.")
		elif d < 3.5:
			s.lose_sanity(1.5, "")
			if not controlled and not s.is_sleeping() and randf() < 0.3:
				s.scare(f.global_position, 0.6, "no")
		elif s.is_sleeping() and not controlled and randf() < 0.1:
			s.interrupt()     # l'odore di fumo sveglia


func _burn_out(f: Furniture) -> void:
	var l: Lot = Piani.lot_of(f) if Piani.lot_of(f) else director.lot
	_remove_visual(f)
	var nm: String = f.def.name
	for m in director.modules:
		if m.has_method("on_burned"):
			m.on_burned(f)
	if is_instance_valid(f) and l.furniture.has(f):
		l.remove_furniture(f)
		l.add_puddle(f.anchor, true)      # cenere
	director._note("%s è bruciato del tutto. Resta solo cenere." % nm)


func menu_override(f: Furniture) -> Array:
	return [EXTINGUISH_AD] if f.has_meta("in_fiamme") else []


func on_special(sim: Sim, special: String) -> bool:
	match special:
		"extinguish":
			var f: Furniture = sim.current.furniture if sim.current and is_instance_valid(sim.current.furniture) else null
			if f == null or not f.has_meta("in_fiamme"):
				return true
			var risk := clampf(0.2 - float(sim.skills.get("fisico", 0.0)) * 0.015 - float(sim.skills.get("manualita", 0.0)) * 0.01, 0.03, 0.2)
			if f.has_meta("fuoco_controllato"):
				risk = 0.0
			if randf() < risk:
				extinguish(f)
				sim.die("è stato avvolto dalle fiamme mentre cercava di spegnerle.")
				return true
			extinguish(f)
			if f.def_id in Hacker.BREAKABLE + ["computer", "fornello"]:
				f.set_meta("guasto", true)
			sim.needs.igiene = maxf(0.0, sim.needs.igiene - 20.0)
			Game.notify("%s spegne il fuoco con una coperta bagnata e un secchio d'acqua. Tossisce, è nero di fumo, ma è vivo." % sim.sim_name)
		"firefighters":
			if not burning().is_empty():
				firefighters_at = Game.minutes + FIREFIGHTERS_AFTER
				Game.notify("«Pompieri, arriviamo.» Bisogna resistere una ventina di minuti.")
			else:
				var fine := mini(FINE, Game.money)
				Game.money -= fine
				Game.money_changed.emit(Game.money)
				Game.notify("I pompieri arrivano, girano attorno alla casa e non trovano niente. Multa per falso allarme: %s." % Game.format_money(fine))
		_:
			return false
	return true


## Fuochi per caso: fornello, barbecue.
func on_used(sim: Sim, f: Furniture, ad: Dictionary) -> void:
	if ad.get("special", "") != "meal":
		return
	var p := 0.0
	if f.def_id == "fornello":
		p = 0.01 + maxf(0.0, 0.03 - float(sim.skills.get("cucina", 0.0)) * 0.004)
	elif f.def_id == "barbecue":
		p = 0.03
	if p > 0.0 and randf() < p:
		ignite(f)
		Game.notify("Mentre %s cucinava, l'olio ha preso fuoco: %s è in fiamme!" % [sim.sim_name, f.def.name.to_lower()])


# --- fiamme (scenografia) -------------------------------------------------------

func _add_visual(f: Furniture) -> void:
	if _flames.has(f) and is_instance_valid(_flames[f]):
		return
	var root := Fiamme.new()
	f.add_child(root)
	root.position = Vector3(0, maxf(0.2, float(f.def.get("height", 0.8)) * 0.6), 0)
	_flames[f] = root


func _remove_visual(f: Furniture) -> void:
	if _flames.has(f):
		if is_instance_valid(_flames[f]):
			_flames[f].queue_free()
		_flames.erase(f)


func serialize() -> Dictionary:
	return {"ff": firefighters_at}


func deserialize(d: Dictionary) -> void:
	reset()
	firefighters_at = float(d.get("ff", -1.0))
	for f in burning():
		_add_visual(f)
