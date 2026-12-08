class_name Maledizioni
extends RefCounted
## Gli eventi non arrivano col calendario: li provoca il giocatore. Ogni evento ha
## un contatore (0..100) che sale facendo la cosa sbagliata (il telescopio di notte,
## il riflesso, l'orologio caricato troppo, il buio, un morto in casa, il deep web)
## e scende se la si smette per qualche giorno. Il contatore dà la fase:
##   0 calma · 1 segnali · 2 presenza · 3 manifestazioni · 4 assedio · 5 culmine
## Dalla fase 4 non si torna indietro: l'evento va avanti finché non lo si risolve,
## e intanto gli altri restano fermi dove sono (uno solo alla volta oltre la fase 3).
## Gli eventi globali (alieni, ombre) fanno crollare il mondo; gli altri restano in casa.

const SOGLIE := [0.0, 10.0, 25.0, 45.0, 65.0, 85.0]   # dove comincia ogni fase
const DECAY_AFTER := 2.0 * 1440.0     # quanti minuti senza provocarlo prima che cali
const DECAY_DAY := 6.0                # quanto cala al giorno (fasi 1-3)
const GROW_DAY := 4.0                 # quanto cresce da solo al giorno (fasi 4-5)
const MIN_DAILY := 2.0                # sotto questa dose al giorno non basta a tenerla sveglia

const ARCS := {
	"alien_invasion": {"nome": "Invasione aliena", "globale": true},
	"eternal_night": {"nome": "Notte eterna", "globale": true},
	"doppelganger": {"nome": "L'altro", "globale": false},
	"mezzanotte": {"nome": "Il Signor Mezzanotte", "globale": false},
	"haunting": {"nome": "Casa infestata", "globale": false},
	"hacker": {"nome": "L'hacker", "globale": false},
	"infestazione": {"nome": "Infestazione", "globale": false},
	"fogna": {"nome": "La fogna", "globale": false},
	"pianoforte": {"nome": "Il pianoforte", "globale": false},
	"morte": {"nome": "La Morte agli scacchi", "globale": false},
	"quadro": {"nome": "Il quadro senza nome", "globale": true},
	"bambola": {"nome": "La bambola", "globale": false},
}

var lv: Dictionary = {}         # id -> contatore
var fed_at: Dictionary = {}     # id -> minuto dell'ultima provocazione
var fed_today: Dictionary = {}  # id -> quanto è stata provocata da ieri
var scar: float = 0.0           # segni che restano sul mondo dopo le fasi finali di un evento globale


func level(id: String) -> float:
	return float(lv.get(id, 0.0))


static func phase_of(v: float) -> int:
	var p := 0
	for i in SOGLIE.size():
		if v >= SOGLIE[i]:
			p = i
	return p


func phase(id: String) -> int:
	return phase_of(level(id))


func max_phase() -> int:
	var m := 0
	for id in ARCS:
		m = maxi(m, phase(id))
	return m


## L'evento oltre la fase 3, se c'è (uno solo alla volta).
func dominant() -> String:
	var best := ""
	for id in ARCS:
		if phase(id) >= 4 and (best == "" or level(id) > level(best)):
			best = id
	return best


func frozen(id: String) -> bool:
	var d := dominant()
	return d != "" and d != id


## Si fa la cosa sbagliata: il contatore sale (non se un altro evento è già oltre la fase 3).
func feed(id: String, amount: float) -> int:
	if not ARCS.has(id) or frozen(id):
		return phase(id)
	var before := phase(id)
	lv[id] = clampf(level(id) + amount, 0.0, 100.0)
	fed_today[id] = float(fed_today.get(id, 0.0)) + amount
	if float(fed_today[id]) >= MIN_DAILY:
		fed_at[id] = Game.minutes
	return phase(id) - before


## Si fa la cosa giusta: nelle fasi 1-3 cala un po' (non sotto lo zero).
func soothe(id: String, amount: float) -> void:
	if phase(id) >= 4 or level(id) <= 0.0:
		return
	lv[id] = maxf(0.0, level(id) - amount)


## Un passo indietro (riscatto pagato, antivirus): torna a metà della fase prima.
func step_down(id: String) -> void:
	var p := phase(id)
	if p <= 0:
		return
	lv[id] = (SOGLIE[p - 1] + SOGLIE[p]) * 0.5 if p - 1 > 0 else 0.0
	fed_at[id] = Game.minutes


func set_phase(id: String, p: int) -> void:
	p = clampi(p, 0, 5)
	lv[id] = SOGLIE[p] + (2.0 if p > 0 else 0.0)
	fed_at[id] = Game.minutes


## Risolto: torna la calma (i segni sul mondo restano).
func resolve(id: String) -> void:
	lv[id] = 0.0
	fed_at.erase(id)


## Una volta al giorno: chi è lasciato in pace cala, chi è oltre la fase 3 cresce da solo.
func daily() -> void:
	for id in ARCS:
		if frozen(id) or level(id) <= 0.0:
			continue
		if phase(id) >= 4:
			lv[id] = minf(100.0, level(id) + GROW_DAY)
		elif Game.minutes - float(fed_at.get(id, 0.0)) > DECAY_AFTER:
			lv[id] = maxf(0.0, level(id) - DECAY_DAY)
	fed_today.clear()
	for id in ARCS:
		if ARCS[id].globale and phase(id) >= 4:
			scar = maxf(scar, (_world(level(id)) - 0.35) * 0.8)


## Quanto è crollato il mondo per un evento globale (0..1): poco nelle prime fasi,
## tutto al culmine.
static func _world(v: float) -> float:
	if v < 45.0:
		return v / 45.0 * 0.15
	if v < 65.0:
		return 0.15 + (v - 45.0) / 20.0 * 0.2
	return 0.35 + (v - 65.0) / 35.0 * 0.65


func world_level() -> float:
	var w := 0.0
	for id in ARCS:
		if ARCS[id].globale:
			w = maxf(w, _world(level(id)))
	return maxf(w, scar)


## Società fuori casa (1 = tutto normale, 0 = non c'è più nessuno).
func society() -> float:
	return clampf(1.0 - world_level(), 0.0, 1.0)


## Tensione complessiva 0..100 (musica, ronzio, stranezze).
func tension() -> float:
	var t := 0.0
	for id in ARCS:
		t = maxf(t, level(id))
	return t


## Gli eventi in corso (fase ≥ 1), dal più avanzato.
func awake() -> Array:
	var out: Array = []
	for id in ARCS:
		if phase(id) >= 1:
			out.append(id)
	out.sort_custom(func(a, b): return level(a) > level(b))
	return out


func serialize() -> Dictionary:
	return {"lv": lv.duplicate(), "fed": fed_at.duplicate(), "scar": scar}


func deserialize(d: Dictionary) -> void:
	lv = {}
	fed_at = {}
	for k in d.get("lv", {}):
		lv[str(k)] = float(d.lv[k])
	for k in d.get("fed", {}):
		fed_at[str(k)] = float(d.fed[k])
	scar = float(d.get("scar", 0.0))
