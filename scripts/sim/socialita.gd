class_name Socialita
extends RefCounted
## Interazioni tra Sim, a categorie come in The Sims. Ogni interazione ha una
## soglia di amicizia (e d'umore): chi non ti conosce bene rifiuta le cose troppo
## confidenziali. L'esito si vede sopra le teste (+ verde, − rosso) e cambia
## l'amicizia con i vicini (in famiglia cambia solo l'umore).

const TOPICS := {"tempo": "il tempo", "lavoro": "il lavoro", "hobby": "gli hobby", "famiglia": "la famiglia",
	"quartiere": "il quartiere", "giornale": "il giornale di oggi", "strano": "una notizia strana"}
const DECLINE_TOPICS := {"sirene": "le sirene di stanotte", "spariti": "chi è sparito"}

## id, categoria, etichetta, durata, fx, amicizia minima, variazione d'amicizia, animazioni (chi fa / chi riceve), voce
const ACTIONS := [
	{"id": "chiacchiera", "cat": "Parla di…", "label": "Chiacchiera", "dur": 30.0, "fx": {"sociale": 1.6, "divertimento": 0.3}, "min": 0, "delta": 3.0, "voice": "chat"},
	{"id": "giornata", "cat": "Chiedi di…", "label": "Chiedi com'è andata la giornata", "dur": 15.0, "fx": {"sociale": 1.4}, "min": 0, "delta": 2.5, "voice": "chat"},
	{"id": "chiedi_lavoro", "cat": "Chiedi di…", "label": "Chiedi che lavoro fa", "dur": 12.0, "fx": {"sociale": 1.2}, "min": 0, "delta": 2.0, "voice": "chat"},
	{"id": "chiedi_strano", "cat": "Chiedi di…", "label": "Chiedi se ha visto qualcosa di strano", "dur": 15.0, "fx": {"sociale": 1.0}, "min": 10, "delta": 2.0, "voice": "chat", "special": "strano"},
	{"id": "consiglio", "cat": "Chiedi di…", "label": "Chiedi un consiglio", "dur": 20.0, "fx": {"sociale": 1.2}, "min": 25, "delta": 2.0, "voice": "chat", "special": "consiglio"},
	{"id": "prestito", "cat": "Chiedi di…", "label": "Chiedi un prestito", "dur": 10.0, "fx": {"sociale": 0.6}, "min": 60, "delta": -4.0, "voice": "chat", "special": "prestito", "neighbor_only": true},
	{"id": "numero", "cat": "Chiedi di…", "label": "Chiedi il numero di telefono", "dur": 6.0, "fx": {"sociale": 0.6}, "min": 5, "delta": 1.0, "voice": "chat", "special": "numero", "neighbor_only": true},
	{"id": "chiedi_famiglia", "cat": "Chiedi di…", "label": "Chiedi della sua famiglia", "dur": 15.0, "fx": {"sociale": 1.4}, "min": 20, "delta": 3.0, "voice": "chat"},
	{"id": "solletico", "cat": "Gioca", "label": "Fai il solletico", "dur": 6.0, "fx": {"divertimento": 2.0, "sociale": 1.0}, "min": 55, "delta": 4.0, "anim": ["tickle", "laugh"], "voice": "joke"},
	{"id": "morra", "cat": "Gioca", "label": "Sasso, carta, forbice", "dur": 8.0, "fx": {"divertimento": 1.6, "sociale": 0.8}, "min": 15, "delta": 3.0, "anim": ["rps", "rps"], "voice": "joke"},
	{"id": "acchiapparella", "cat": "Gioca", "label": "Gioca ad acchiapparella", "dur": 12.0, "fx": {"divertimento": 2.2, "energia": -0.5}, "min": 35, "delta": 4.0, "anim": ["dance", "dance"], "voice": "joke", "outdoor": true},
	{"id": "braccio", "cat": "Gioca", "label": "Sfida a braccio di ferro", "dur": 8.0, "fx": {"divertimento": 1.2, "sociale": 0.6}, "min": 25, "delta": 2.0, "anim": ["armwrestle", "armwrestle"], "special": "braccio", "close": 0.55},
	{"id": "complimento", "cat": "Gentilezze", "label": "Fai un complimento", "dur": 6.0, "fx": {"sociale": 1.6}, "min": 10, "delta": 4.0, "voice": "chat"},
	{"id": "abbraccia", "cat": "Gentilezze", "label": "Abbraccia", "dur": 6.0, "fx": {"sociale": 3.0, "comfort": 0.6}, "min": 45, "delta": 6.0, "anim": ["hug", "hug"], "voice": "hug", "close": 0.42},
	{"id": "stringi_mano", "cat": "Gentilezze", "label": "Stringi la mano", "dur": 3.0, "fx": {"sociale": 1.0}, "min": 0, "delta": 1.5, "anim": ["handshake", "handshake"], "voice": "chat", "close": 0.66},
	{"id": "cinque", "cat": "Gentilezze", "label": "Batti il cinque", "dur": 3.0, "fx": {"sociale": 1.4, "divertimento": 0.6}, "min": 20, "delta": 2.5, "anim": ["highfive", "highfive"], "close": 0.6},
	{"id": "scuse", "cat": "Gentilezze", "label": "Chiedi scusa", "dur": 10.0, "fx": {"sociale": 0.8}, "min": -100, "max": 0, "delta": 9.0, "anim": ["talk", "talk"], "voice": "chat", "neighbor_only": true},
	{"id": "consola", "cat": "Gentilezze", "label": "Consola", "dur": 15.0, "fx": {"sociale": 1.8, "comfort": 0.6}, "min": 30, "delta": 6.0, "anim": ["console", "talk"], "voice": "chat", "special": "consola", "close": 0.6},
	{"id": "scherza", "cat": "Scherzi e litigi", "label": "Racconta una barzelletta", "dur": 15.0, "fx": {"sociale": 1.0, "divertimento": 1.2}, "min": 5, "delta": 3.0, "voice": "joke", "skill": "carisma"},
	{"id": "scherzo", "cat": "Scherzi e litigi", "label": "Fai uno scherzo", "dur": 8.0, "fx": {"divertimento": 1.8}, "min": 30, "delta": 2.0, "anim": ["laugh", "hurt"], "voice": "joke", "risky": 0.4},
	{"id": "prendi_in_giro", "cat": "Scherzi e litigi", "label": "Prendi in giro", "dur": 8.0, "fx": {"divertimento": 0.8}, "min": 0, "delta": -6.0, "anim": ["laugh", "hurt"], "voice": "joke", "mean": true},
	{"id": "discuti", "cat": "Scherzi e litigi", "label": "Discuti", "dur": 12.0, "fx": {"sociale": 0.4}, "min": 0, "delta": -8.0, "anim": ["argue", "argue"], "voice": "chat", "mean": true},
	{"id": "schiaffo", "cat": "Scherzi e litigi", "label": "Dai uno schiaffo", "dur": 3.0, "fx": {}, "min": 0, "delta": -18.0, "anim": ["slap", "hurt"], "mean": true, "close": 0.6},
]


static func action(id: String) -> Dictionary:
	for a in ACTIONS:
		if a.id == id:
			return a
	return {}


## Amicizia tra due Sim (-100..100). I vicini hanno la loro scheda, in famiglia ci si vuole bene.
static func friendship(a: Sim, b: Sim) -> float:
	var other: Sim = b if not b.npc or a.npc else a
	if a.npc == b.npc and not a.npc:
		return 75.0
	var e := Game.neighbor(other.sim_name)
	if e.is_empty():
		return 15.0
	return float(e.friend)


static func _entry(a: Sim, b: Sim) -> Dictionary:
	if b.npc:
		return Game.neighbor(b.sim_name)
	if a.npc:
		return Game.neighbor(a.sim_name)
	return {}


## Interessi del vicino: due argomenti preferiti e uno che lo annoia, sempre gli stessi.
static func interests(name: String) -> Dictionary:
	var rng := RandomNumberGenerator.new()
	rng.seed = hash(name + "interessi")
	var keys := TOPICS.keys()
	var like: Array = []
	while like.size() < 2:
		var k: String = keys[rng.randi() % keys.size()]
		if not like.has(k):
			like.append(k)
	var hate: String = keys[rng.randi() % keys.size()]
	while like.has(hate):
		hate = keys[rng.randi() % keys.size()]
	return {"like": like, "hate": hate}


## Voci per il menù: [{label, adef}] di una categoria, già con i motivi se non si può.
static func menu(from: Sim, to: Sim, cat: String) -> Array:
	var out: Array = []
	var f := friendship(from, to)
	if cat == "Parla di…":
		var topics := TOPICS.duplicate()
		if Game.society() < 0.6:
			topics.merge(DECLINE_TOPICS)
		for k in topics:
			var ad: Dictionary = action("chiacchiera").duplicate()
			ad.id = "parla_" + k
			ad.topic = k
			ad.label = "Parla di %s" % topics[k]
			ad.short = topics[k]          # nella torta basta l'argomento
			out.append(ad)
		return out
	for a in ACTIONS:
		if a.cat != cat:
			continue
		var ad: Dictionary = a.duplicate()
		if a.get("neighbor_only", false) and not to.npc:
			continue
		if a.has("max") and f >= float(a.max):
			continue      # fare pace serve solo con chi ti è antipatico
		if a.id == "numero" and _entry(from, to).get("phone", false):
			continue
		var why := ""
		var need := float(a.min)
		if not to.npc and not from.npc:
			need = minf(need, 30.0)      # in famiglia quasi tutto è permesso
		if f < need:
			why = "serve più amicizia"
		elif a.id == "consola" and to.mood() > 55.0 and to.sanity > 60.0:
			why = "serve che sia giù di morale"
		elif a.id == "braccio" and false:
			why = ""
		if why != "":
			ad.label = "%s (%s)" % [Lang.t(a.label), Lang.t(why)]
			ad.blocked = why
		out.append(ad)
	return out


const CATS := ["Parla di…", "Chiedi di…", "Gioca", "Gentilezze", "Scherzi e litigi"]


## L'altro accetta? Conta l'amicizia rispetto alla soglia e il suo umore.
static func accepts(from: Sim, to: Sim, ad: Dictionary) -> bool:
	if ad.get("mean", false):
		return true      # una cattiveria si subisce
	if to.is_fake:
		return randf() < 0.8
	var f := friendship(from, to)
	var need := float(ad.get("min", 0))
	if not to.npc and not from.npc:
		need = minf(need, 30.0)
	if f < need - 10.0:
		return false
	var p := 0.55 + (f - need) / 40.0 + (to.mood() - 50.0) / 200.0
	if ad.get("risky", 0.0) > 0.0:
		p -= float(ad.risky) * (1.0 - f / 100.0)
	return randf() < clampf(p, 0.05, 0.97)


## Fine dell'interazione: amicizia, abilità, effetti speciali e simbolo sopra le teste.
static func resolve(from: Sim, to: Sim, ad: Dictionary, ok: bool) -> void:
	if not is_instance_valid(to):
		return
	var e := _entry(from, to)
	var before := float(e.get("friend", 0.0))
	var d := float(ad.get("delta", 2.0))
	if d > 0.0 and not from.npc:
		d *= 0.7 + 0.06 * SimLook.pers(from.look, "gentile")    # i gentili fanno amicizia prima
	if not ok:
		d = -3.0
	elif ad.has("topic"):
		var it := interests(to.sim_name if to.npc else from.sim_name)
		if it.like.has(ad.topic):
			d = 6.0
		elif it.hate == ad.topic:
			d = -2.0
		if not e.is_empty():
			var known: Array = e.get("topics", [])
			if not known.has(ad.topic):
				known.append(ad.topic)
				e.topics = known
		if DECLINE_TOPICS.has(ad.topic):
			d = 7.0
			from.lose_sanity(2.0, "")
			to.lose_sanity(2.0, "")
	if ok and ad.has("skill"):
		d += float(from.skills.get(ad.skill, 0.0)) * 0.4
	if ok:
		_special(from, to, ad, e)
	if not e.is_empty():
		Game.add_friendship(e.name, d)
		e.met = true
		if not e.get("phone", false) and float(e.friend) >= 5.0 and ok:
			e.phone = true
			Game.notify("%s ora ha il numero di %s." % [from.sim_name if from.npc == false else to.sim_name, e.name])
	elif not ok:
		to.add_mood(-3.0, 120.0)
	var big := (not e.is_empty() and ((before < 50.0 and float(e.friend) >= 50.0) or absf(d) >= 10.0))
	var sign := 1 if d > 0.0 else -1
	from.show_reaction(sign, big)
	to.show_reaction(sign, big)


static func _special(from: Sim, to: Sim, ad: Dictionary, e: Dictionary) -> void:
	match ad.get("special", ""):
		"consiglio":
			var best := "carisma"
			for k in to.skills:
				if float(to.skills[k]) > float(to.skills.get(best, 0.0)):
					best = k
			SimLife.train(from, best, 1.2)
			Game.notify("%s dà a %s un buon consiglio su %s." % [to.sim_name, from.sim_name, SimLife.skill_label(best).to_lower()])
		"prestito":
			if Game.day() - int(e.get("loan_day", -99)) < 7:
				Game.notify("%s: «Ti ho già prestato qualcosa questa settimana.»" % to.sim_name)
				return
			var amt := randi_range(100, 300)
			e.loan_day = Game.day()
			e.loan = int(e.get("loan", 0)) + amt
			Game.earn(amt)
			Game.notify("%s presta %s a %s. «Me li ridai, eh.»" % [to.sim_name, Game.format_money(amt), from.sim_name])
		"numero":
			e.phone = true
		"consola":
			to.add_mood(12.0, 360.0)
			to.sanity = minf(100.0, to.sanity + 6.0)
		"strano":
			if Game.society() < 0.8 or randf() < 0.4:
				var lines := ["«Di notte qualcuno cammina sul tetto.»", "«Il cane del vicino non abbaia più. Non c'è più nemmeno il cane.»",
					"«Ho visto una luce sopra il bosco. Ferma. Poi non c'era più.»", "«Mia moglie non è mia moglie. Lo so e basta.»"]
				Game.notify("%s: %s" % [to.sim_name, Lang.t(lines.pick_random())])
				from.lose_sanity(1.5, "")
		"braccio":
			var a := float(from.skills.get("fisico", 0.0)) + randf_range(0.0, 3.0)
			var b := float(to.skills.get("fisico", 0.0)) + randf_range(0.0, 3.0)
			Game.notify("%s vince a braccio di ferro." % (from.sim_name if a >= b else to.sim_name))
			SimLife.train(from, "fisico", 0.3)
