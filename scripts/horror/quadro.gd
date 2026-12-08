class_name QuadroSenzaNome
extends Node
## Il quadro senza nome: il dipinto più lungo del gioco. Più si va avanti, più si
## sveglia Vael-Ghur, Colui che Dorme sotto il Mare. È un evento globale: nebbia che
## sale dal mare, la gente che fa tutta lo stesso sogno, sette sul giornale e, al
## culmine, la fine del mondo.
## Le fasi 1-3 seguono la percentuale del quadro; finito, si salta alla fase 4.
## Non si può vendere. Nelle fasi 1-3 basta distruggerlo. Nelle fasi 4-5 non si
## lascia distruggere: bisogna dipingerci sopra (Creatività alta) o bruciarlo col
## rito scritto nel vecchio diario.

const IMG := 11
const SLOW := 3.0              # tre volte più lungo di un quadro normale
const PAINT_AD := {"id": "dipingi_senza_nome", "label": "Dipingi il quadro senza nome", "dur": 240.0, "fx": {"divertimento": 0.3},
	"use": "near", "pose": "use", "skill": "creativita", "skill_rate": 0.02, "paint": true, "nameless": true, "continuous": true, "no_auto": true}
const DESTROY_AD := {"id": "distruggi_quadro", "label": "Distruggi il quadro", "dur": 10.0, "fx": {}, "use": "near", "pose": "use", "special": "destroy_painting"}
const OVERPAINT_AD := {"id": "ridipingi", "label": "Dipingici sopra (Creatività)", "dur": 120.0, "fx": {}, "use": "near", "pose": "use", "special": "overpaint", "skill": "creativita", "skill_rate": 0.02}
const RITUAL_AD := {"id": "rito", "label": "Brucia il quadro col rito del diario", "dur": 20.0, "fx": {}, "use": "near", "pose": "use", "special": "burn_ritual"}
const DREAMS := [
	"Stanotte %s e %s hanno fatto lo stesso sogno: una città sotto il mare, con gli angoli sbagliati.",
	"%s si sveglia con la bocca piena di sale. Ha sognato di respirare sott'acqua.",
	"Al risveglio, %s ripete una parola che non esiste: «Vael-Ghur». Non sa cosa voglia dire.",
	"%s ha sognato un occhio verticale che si apriva, piano, sotto la superficie.",
]
const CULTS := [
	["SETTA SULLA SCOGLIERA: «LUI SOGNA, NOI ASPETTIAMO»", "Decine di persone vestite di verde passano la notte sugli scogli, rivolte al mare. Non rispondono alle domande. Cantano."],
	["IL MARE SI RITIRA DI CENTO METRI", "Sulla spiaggia, nel fango, restano impronte enormi che vanno verso il largo. Gli esperti non commentano."],
	["TUTTA LA CITTÀ HA FATTO LO STESSO SOGNO", "Al centralino del giornale, centinaia di telefonate: una città sommersa, un occhio che si apre. Il sindaco invita alla calma."],
]

var director = null
var key := "quadro"
var curse := "quadro"
var ritual_known := false


func reset() -> void:
	ritual_known = false


func ph() -> int:
	return director.mal.phase(curse) if director else 0


static func is_nameless(f: Furniture) -> bool:
	return f != null and f.def_id == "cavalletto" and bool(f.painting.get("nameless", false))


func _easels() -> Array:
	return (Game.piani.all_furniture() if Game.piani else director.lot.furniture).filter(func(f): return is_nameless(f))


## Le voci del cavalletto (al posto di quelle normali quando c'è il quadro senza nome).
func easel_menu(f: Furniture) -> Array:
	var out: Array = []
	if f.painting.is_empty():
		out.append(["Dipingi il quadro senza nome", PAINT_AD])
		return out
	if not is_nameless(f):
		return out
	var p := ph()
	if not f.painting_done():
		out.append(["Continua il quadro senza nome (%d%%)" % int(f.painting_progress() * 100.0), PAINT_AD])
	if p <= 3:
		out.append([DESTROY_AD.label, DESTROY_AD])
	else:
		out.append([OVERPAINT_AD.label, OVERPAINT_AD])
		if ritual_known:
			out.append([RITUAL_AD.label, RITUAL_AD])
	return out


## Il pennello avanza: inizia il quadro e lo porta avanti (più lento di un quadro normale).
func paint_step(f: Furniture, amount: float) -> void:
	if f.painting.is_empty():
		f.set_painting({"img": IMG, "progress": 0.0, "value": 0, "nameless": true})
		director._note("Sulla tela, il primo colore è un verde che nessuno ha comprato.")
	f.add_painting_progress(amount / SLOW)
	if not f.painting_done():
		var lv: float = minf(64.0, 10.0 + f.painting_progress() * 54.0)
		if lv > director.mal.level(curse) and not director.mal.frozen(curse):
			director.mal.lv[curse] = lv
			director.mal.fed_at[curse] = Game.minutes
			director._sync_phases()


func on_finished(sim: Sim, f: Furniture) -> void:
	f.painting.value = 0
	if not director.mal.frozen(curse):
		director.mal.set_phase(curse, 4)
		director._sync_phases()
	SimLife.remember(sim, "Ha finito il quadro senza nome. Non ricorda di averlo dipinto.", false)
	sim.lose_sanity(15.0, "")
	Game.notify("%s ha finito il quadro senza nome. Lo guarda, e il quadro guarda lui. Fuori, dal mare, sale la nebbia." % sim.sim_name)


func on_hour(_day: int, hour: int) -> void:
	var p := ph()
	if p == 0:
		return
	# le fasi 1-3 seguono il quadro: finché c'è non cala
	if p <= 3 and not _easels().is_empty():
		director.mal.fed_at[curse] = Game.minutes
	if hour == 7 and randf() < 0.2 * p and director.someone_home():
		var fam: Array = Game.sims.filter(func(s): return not s.dead and not s.npc and not s.at_work)
		if not fam.is_empty():
			fam.shuffle()
			var line: String = DREAMS.pick_random()
			var n := line.count("%s")
			var names: Array = [fam[0].sim_name, fam[mini(1, fam.size() - 1)].sim_name]
			director._note(line % names.slice(0, n))
			for s in fam:
				s.lose_sanity(2.0, "")
	if p >= 3 and hour == 6 and randf() < 0.3:
		var news: Array = CULTS.pick_random()
		Game.set_meta("prima_pagina", {"day": Game.day(), "t": news[0], "b": news[1]})


func on_used(_sim: Sim, _f: Furniture, ad: Dictionary) -> void:
	if ad.get("id", "") == "diario" and ph() >= 4 and not ritual_known:
		ritual_known = true
		Game.notify("Tra le ultime pagine del vecchio diario, una scrittura diversa, tremante: «Se il quadro è finito, non si lascia distruggere. Sale sulla tela, tre parole al contrario, poi il fuoco. Solo così torna a dormire.»")


func on_special(sim: Sim, special: String) -> bool:
	var f: Furniture = sim.current.furniture if sim.current and is_instance_valid(sim.current.furniture) else null
	match special:
		"destroy_painting":
			if not is_nameless(f):
				return true
			if ph() >= 4:
				Game.notify("%s squarcia la tela con un coltello. Il taglio si richiude da solo, come una ferita che guarisce in un attimo." % sim.sim_name)
				sim.lose_sanity(8.0, "")
				return true
			f.clear_painting()
			director.resolve(curse, "%s strappa la tela, la piega, la butta via. Per un attimo, dal mare, arriva un suono lunghissimo, come un respiro che si ferma. Poi la nebbia si dirada." % sim.sim_name)
		"overpaint":
			if not is_nameless(f):
				return true
			if randf() < clampf(0.1 + float(sim.skills.get("creativita", 0.0)) * 0.09, 0.1, 0.95):
				f.clear_painting()
				SimLife.remember(sim, "Ha dipinto sopra il quadro senza nome. Un prato, un cielo azzurro.", true)
				director.resolve(curse, "%s dipinge sopra il quadro senza nome: un prato, una casetta, un cielo azzurro qualunque. Quando l'ultimo verde sparisce, fuori la nebbia si ritira verso il mare. Lui torna a dormire." % sim.sim_name)
			else:
				sim.lose_sanity(10.0, "è impazzito cercando di coprire il quadro senza nome.")
				Game.notify("%s prova a dipingerci sopra, ma il colore scivola via e sotto l'occhio è ancora lì, più aperto di prima. (Serve più Creatività, o il rito.)" % sim.sim_name)
		"burn_ritual":
			if not is_nameless(f) or not ritual_known:
				return true
			var fire = director.module("fuoco")
			if fire:
				fire.ignite(f, true)
			Game.notify("%s sparge il sale sulla tela, dice le tre parole al contrario e accende il fuoco. Il quadro brucia con una fiamma verde. Dal mare, un lamento." % sim.sim_name)
		_:
			return false
	return true


## Il fuoco del rito ha consumato il cavalletto col quadro.
func on_burned(f: Furniture) -> void:
	if is_nameless(f) and ph() >= 1:
		director.resolve(curse, "Del quadro senza nome resta solo cenere verde. Fuori, la nebbia si ritira verso il mare. Lui torna a dormire.")


func serialize() -> Dictionary:
	return {"rito": ritual_known}


func deserialize(d: Dictionary) -> void:
	ritual_known = bool(d.get("rito", false))
