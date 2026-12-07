class_name Acquario
extends Node
## I pesci dell'acquario vanno nutriti: dopo tre giorni senza cibo muoiono e
## galleggiano a pancia in su. Si ricomprano ("Compra pesci nuovi"), e ogni tanto
## tra quelli nuovi ce n'è uno sbagliato: più grosso, verdastro, coi denti.
## Per ora è solo da guardare.

const STARVE := 3.0 * 1440.0
const PRICE := 60
const WRONG_CHANCE := 0.2

var director = null
var key := "acquario"
var curse := ""


func reset() -> void:
	pass


func _tanks() -> Array:
	return (Game.piani.all_furniture() if Game.piani else director.lot.furniture).filter(func(f): return f.def_id == "acquario")


static func state(f: Furniture) -> String:
	return str(f.get_meta("pesci", "vivi"))


func on_hour(_day: int, hour: int) -> void:
	for f in _tanks():
		if not f.has_meta("fed_at"):
			f.set_meta("fed_at", Game.minutes)     # appena comprato: hanno mangiato in negozio
		if state(f) == "morti":
			continue
		var hungry := Game.minutes - float(f.get_meta("fed_at"))
		if hungry >= STARVE:
			f.set_meta("pesci", "morti")
			f.set_fish("morti")
			director._note("I pesci dell'acquario sono morti. Galleggiano a pancia in su.")
			for s in Game.sims:
				if not s.dead and not s.npc:
					s.add_mood(-5.0, 300.0)
		elif hour == 18 and hungry >= STARVE - 1440.0:
			director._note("I pesci dell'acquario boccheggiano in superficie. Hanno fame.")


func on_used(_sim: Sim, f: Furniture, ad: Dictionary) -> void:
	if f.def_id == "acquario" and ad.get("feed_fish", false):
		f.set_meta("fed_at", Game.minutes)


func action_ok(f: Furniture, ad: Dictionary) -> bool:
	if f.def_id != "acquario":
		return true
	var dead := state(f) == "morti"
	match ad.get("id", ""):
		"compra_pesci":
			return dead
		"pesci", "nutri":
			return not dead
	return true


func on_special(sim: Sim, special: String) -> bool:
	if special != "buy_fish":
		return false
	var f: Furniture = sim.current.furniture if sim.current and is_instance_valid(sim.current.furniture) else null
	if f == null:
		return true
	if not Game.spend(PRICE):
		Game.notify("I pesci nuovi costano %s." % Game.format_money(PRICE))
		return true
	var mode := "strano" if randf() < WRONG_CHANCE else "vivi"
	f.set_meta("pesci", mode)
	f.set_meta("fed_at", Game.minutes)
	f.set_fish(mode)
	if mode == "strano":
		Game.notify("Pesci nuovi nell'acquario. Uno non somiglia a nessuno del catalogo: è più grosso, verdastro, e quando %s si avvicina al vetro gli mostra i denti." % sim.sim_name)
	else:
		Game.notify("%s ha messo dei pesci nuovi nell'acquario." % sim.sim_name)
	return true


func serialize() -> Dictionary:
	return {}


func deserialize(_d: Dictionary) -> void:
	pass
