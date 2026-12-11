class_name SimAction
extends RefCounted
## Un'azione nella coda di un Sim.
##
## Tipi (kind):
##  use      usa un oggetto (adef = azione dal catalogo)
##  goto     cammina verso una cella
##  social   interagisci con un altro Sim (adef = azione sociale)
##  talk     lato passivo di un'interazione sociale
##  clean    pulisci una pozzanghera
##  work     vai alla fermata del pulmino
##  collapse crollo per sfinimento sul pavimento

var kind: String = "use"
var label: String = ""
var furniture: Furniture = null
var adef: Dictionary = {}
var target_sim = null
var target_cell: Vector2i = Vector2i.ZERO
var state: String = "pending"     # pending, walk, wait, do
var elapsed: float = 0.0
var dur: float = 0.0
var fx: Dictionary = {}
var pose: String = "stand"
var autonomous: bool = false
var partner: SimAction = null
var owner = null                  # Sim che sta eseguendo l'azione
var on_object: bool = false
var extra: Furniture = null      # oggetto in più (la TV guardata dal divano)
var plate: Node3D = null         # piatto da lavare
var chain_id: int = 0
var extra_cell: Vector2i = Vector2i.ZERO
var dest_lot = null               # piano di destinazione per "goto" (null = quello dove si è)
var sleepwalk: bool = false        # il Sim sta camminando nel sonno            # azioni collegate (cucinare): se una fallisce cadono tutte
var stage: int = 0


static func use(f: Furniture, ad: Dictionary, auto: bool = false) -> SimAction:
	var a := SimAction.new()
	a.kind = "use"
	a.furniture = f
	a.adef = ad
	a.label = ad.label
	a.dur = ad.dur
	a.fx = ad.fx
	a.pose = ad.get("pose", "use")
	a.autonomous = auto
	return a


## Raccogli il giornale dal prato e: "newspaper" (leggilo), "job" (cerca lavoro), "trash" (buttalo).
static func paper(n: Node3D, what: String) -> SimAction:
	var a := SimAction.new()
	a.kind = "paper"
	a.plate = n
	var labels := {"newspaper": "Leggi il giornale", "job": "Cerca lavoro sul giornale", "trash": "Butta il giornale"}
	a.label = labels.get(what, "Giornale")
	a.adef = {"id": "giornale", "special": what, "prop": "giornale", "skill": "logica", "skill_rate": 0.004}
	a.dur = 20.0 if what == "newspaper" else 12.0
	a.fx = {"divertimento": 0.6} if what == "newspaper" else {}
	a.pose = "read"
	return a


## Salire (dir = 1) o scendere (dir = -1) una rampa di scale.
static func stairs(f: Furniture, dir: int, auto: bool = false) -> SimAction:
	var a := SimAction.new()
	a.kind = "stairs"
	a.furniture = f
	a.extra_cell = Vector2i(dir, 0)
	a.label = "Sale le scale" if dir > 0 else "Scende le scale"
	a.dur = 2.5
	a.pose = "walk"
	a.autonomous = auto
	return a


static func goto(c: Vector2i) -> SimAction:
	var a := SimAction.new()
	a.kind = "goto"
	a.label = "Cammina qui"
	a.target_cell = c
	return a


static func social(other, ad: Dictionary, auto: bool = false) -> SimAction:
	var a := SimAction.new()
	a.kind = "social"
	a.target_sim = other
	a.adef = ad
	a.label = "%s con %s" % [ad.label, other.sim_name]
	a.dur = ad.dur
	a.fx = ad.fx
	a.pose = "talk"
	a.autonomous = auto
	return a


static func clean(c: Vector2i, auto: bool = false) -> SimAction:
	var a := SimAction.new()
	a.kind = "clean"
	a.label = "Pulisci la pozzanghera"
	a.target_cell = c
	a.dur = 10.0
	a.pose = "mop"
	a.adef = {"prop": "mocio"}
	a.autonomous = auto
	return a


static func wash(p: Node3D, auto: bool = false) -> SimAction:
	var a := SimAction.new()
	a.kind = "wash"
	a.label = "Lava il piatto"
	a.plate = p
	a.autonomous = auto
	return a


static func work() -> SimAction:
	var a := SimAction.new()
	a.kind = "work"
	a.label = "Vai al lavoro"
	return a
