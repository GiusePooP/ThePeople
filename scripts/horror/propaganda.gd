class_name Propaganda
extends Node
## Il canale notturno: un canale che c'è solo tra le 23 e le 4, una voce calma, un
## simbolo che gira. Chi lo guarda troppo cambia: il contatore è per ogni Sim.
##   1-2 comportamenti strani (fissa la TV spenta, mormora slogan)
##   3   ogni tanto si rifiuta di obbedire e fa «no» con la testa, guardandoti
##   4-5 se ne va per qualche giorno, come al lavoro, e torna sfinito
## Finisce da solo: il giorno dopo il giornale racconta un fatto grave fatto da
## «un uomo» o «una donna» senza nome, e il canale sparisce per qualche giorno.
## Il canale d'emergenza: nelle fasi finali di un evento globale la TV ha solo quello.

const FEED := 8.0              # all'ora di canale notturno
const AWAY_DAYS := Vector2(2.0, 3.5)
const OFF_DAYS := 4.0
const SLOGANS := ["«Obbedire è riposare.»", "«Il buio è ordine.»", "«Chi guarda, vede.»", "«Domani sarà già successo.»", "«Noi siamo la voce che senti.»"]
const DEEDS := {
	"uomo": [["UN UOMO SENZA NOME INCENDIA IL MUNICIPIO", "Nessuno l'ha visto in faccia. Prima di sparire ha salutato le telecamere con un gesto lento, come in televisione."],
		["COLPO ALLA BANCA CENTRALE: «È STATO UN UOMO SOLO»", "Ha aperto il caveau senza chiavi e senza fretta. Non ha preso niente. Ha lasciato sul tavolo un biglietto con un simbolo."],
		["ASSESSORE AGGREDITO IN PIENO GIORNO", "L'aggressore, un uomo con le scarpe sporche di fango, si è allontanato a piedi. Ripeteva una frase: «Il buio è ordine.»"]],
	"donna": [["UNA DONNA SENZA NOME BLOCCA LA CENTRALE ELETTRICA", "Mezza città al buio per sei ore. Le telecamere la mostrano mentre spegne gli interruttori uno a uno, sorridendo."],
		["SPARITI I REGISTRI DELL'ANAGRAFE", "Una donna è entrata di notte e ne è uscita all'alba con tre scatoloni. Nessuno sa chi sia. Il custode dice che «parlava come la TV»."],
		["DONNA SCONOSCIUTA SUL PONTE DELLA STATALE", "Ha fermato il traffico per un'ora, immobile in mezzo alla strada. Poi se n'è andata. Sull'asfalto ha lasciato disegnato un simbolo."]],
}
const EMERGENCY := [
	"C'è un solo canale: il segnale d'emergenza. Una scritta fissa: RESTATE IN CASA. NON APRITE A NESSUNO.",
	"Il canale d'emergenza ripete un elenco di nomi. Alcuni sono dei vostri vicini.",
	"Canale d'emergenza: «Le autorità invitano la popolazione a non guardare il cielo.»",
	"Sul canale d'emergenza, un tono continuo. Poi una voce: «Se sentite bussare, non è chi dice di essere.»",
]

var director = null
var key := "propaganda"
var curse := ""
var levels: Dictionary = {}    # nome -> contatore
var fed_at: Dictionary = {}    # nome -> minuto
var away: Dictionary = {}      # nome -> minuto del ritorno
var channel_off_until := 0.0


func reset() -> void:
	levels.clear()
	fed_at.clear()
	away.clear()
	channel_off_until = 0.0
	if Game.has_meta("prima_pagina"):
		Game.remove_meta("prima_pagina")


func phase_of(s: Sim) -> int:
	return Maledizioni.phase_of(float(levels.get(s.sim_name, 0.0)))


static func emergency() -> bool:
	return Game.society() < 0.65


func channel_on() -> bool:
	var h := Game.hour_f()
	return (h >= 23.0 or h < 4.0) and Game.minutes >= channel_off_until and not emergency()


func on_action_tick(sim: Sim, a: SimAction, dm: float) -> void:
	if not a.adef.get("propaganda", false) or sim.npc or sim.is_fake:
		return
	if not channel_on():
		sim.interrupt()
		Game.notify("Il canale notturno è finito. Sullo schermo resta il simbolo, poi la neve.")
		return
	levels[sim.sim_name] = minf(100.0, float(levels.get(sim.sim_name, 0.0)) + FEED / 60.0 * dm)
	fed_at[sim.sim_name] = Game.minutes


func action_ok(f: Furniture, ad: Dictionary) -> bool:
	if f.def_id == "tv" and ad.get("id", "") == "canale_notturno":
		return channel_on()
	return true


func action_label(f: Furniture, ad: Dictionary, label: String) -> String:
	if emergency() and (f.def_id == "tv" and ad.get("id", "") == "guarda" or ad.get("id", "") == "tv_seduto"):
		return label + " " + Lang.t("(solo il canale d'emergenza)")
	return label


func on_used(sim: Sim, _f: Furniture, ad: Dictionary) -> void:
	if emergency() and ad.get("id", "") in ["guarda", "tv_seduto"]:
		sim.lose_sanity(3.0, "")
		Game.notify(EMERGENCY.pick_random())


## Fase 3: ogni tanto si rifiuta e fa «no» con la testa, guardando la telecamera.
func refuses(sim: Sim, _a: SimAction) -> bool:
	var p := phase_of(sim)
	if p < 3 or sim.npc:
		return false
	if randf() < 0.15 + 0.1 * (p - 3):
		var cam := sim.get_viewport().get_camera_3d() if sim.is_inside_tree() else null
		if cam:
			var to := cam.global_position - sim.global_position
			sim.rotation.y = atan2(to.x, to.z)
		Game.notify("%s non si muove. Si gira verso di te e scuote la testa, piano. No." % sim.sim_name)
		return true
	return false


func away_label(s: Sim) -> String:
	return "via" if away.has(s.sim_name) else ""


func _sim(n: String) -> Sim:
	for s in Game.sims:
		if s.sim_name == n and not s.dead:
			return s
	return null


func on_hour(_day: int, hour: int) -> void:
	for n in away.keys():
		var s := _sim(n)
		if s == null:
			away.erase(n)
		elif Game.minutes >= float(away[n]):
			_come_back(s)
	for s in Game.sims:
		if s.dead or s.npc or s.is_fake or away.has(s.sim_name):
			continue
		var n: String = s.sim_name
		var p := phase_of(s)
		if hour == 0 and p >= 1 and p <= 3 and Game.minutes - float(fed_at.get(n, 0.0)) > 2.0 * 1440.0:
			levels[n] = maxf(0.0, float(levels[n]) - 6.0)
		if p == 0 or s.at_work:
			continue
		if p <= 2 and randf() < 0.08 and director.someone_home():
			var line: String = ["%s fissa la TV spenta da mezz'ora." % n, "%s mormora qualcosa tra sé: %s" % [n, Lang.t(SLOGANS.pick_random())], "%s ha disegnato un simbolo sul vetro appannato. Non ricorda di averlo fatto." % n].pick_random()
			director._note(line)
		if p >= 4:
			_leave(s)


func _leave(s: Sim) -> void:
	away[s.sim_name] = Game.minutes + randf_range(AWAY_DAYS.x, AWAY_DAYS.y) * 1440.0
	s.interrupt()
	s.queue.clear()
	s.at_work = true
	s.visible = false
	s.away_until = 1.0e12
	s.queue_changed.emit()
	var others: Array = Game.sims.filter(func(x): return x != s and not x.dead and not x.npc and not x.at_work)
	if Game.selected_sim == s and not others.is_empty():
		Game.select_sim(others[0])
	Game.notify("%s esce di casa senza dire niente, con la giacca abbottonata fino al collo. Non risponde quando lo chiamano." % s.sim_name)
	for o in others:
		SimLife.remember(o, "%s se n'è andato di notte, senza dire niente." % s.sim_name, false)
	Game.family_changed.emit()


func _come_back(s: Sim) -> void:
	away.erase(s.sim_name)
	levels.erase(s.sim_name)
	fed_at.erase(s.sim_name)
	s.at_work = false
	s.away_until = -1.0
	s.visible = true
	if s.lot != director.lot:
		s.change_lot(director.lot, Lot.STOP_CELL)
	s.teleport(Lot.STOP_CELL)
	s.needs.energia = 5.0
	s.needs.fame = 10.0
	s.needs.igiene = 5.0
	s.lose_sanity(15.0, "")
	SimLife.remember(s, "È tornato dopo giorni. Non ricorda niente.", false)
	s.queue_changed.emit()
	Game.notify("%s è tornato. È sfinito, ha le scarpe sporche di fango e non ricorda niente di questi giorni." % s.sim_name)
	var news: Array = DEEDS[str(s.look.get("sex", "uomo"))].pick_random()
	Game.set_meta("prima_pagina", {"day": Game.day() + 1, "t": news[0], "b": news[1]})
	channel_off_until = Game.minutes + OFF_DAYS * 1440.0
	Game.family_changed.emit()


func serialize() -> Dictionary:
	return {"lv": levels.duplicate(), "fed": fed_at.duplicate(), "away": away.duplicate(), "off": channel_off_until,
		"news": Game.get_meta("prima_pagina") if Game.has_meta("prima_pagina") else {}}


func deserialize(d: Dictionary) -> void:
	reset()
	for k in d.get("lv", {}):
		levels[str(k)] = float(d.lv[k])
	for k in d.get("fed", {}):
		fed_at[str(k)] = float(d.fed[k])
	for k in d.get("away", {}):
		away[str(k)] = float(d.away[k])
	channel_off_until = float(d.get("off", 0.0))
	var news: Dictionary = d.get("news", {})
	if not news.is_empty():
		Game.set_meta("prima_pagina", news)
	elif Game.has_meta("prima_pagina"):
		Game.remove_meta("prima_pagina")
	for n in away:
		var s := _sim(n)
		if s:
			s.at_work = true
			s.visible = false
			s.away_until = 1.0e12
