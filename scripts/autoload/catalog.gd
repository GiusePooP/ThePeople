extends Node
## Dati di gioco: bisogni, carriere, pavimenti, colori dei muri e catalogo degli oggetti.
##
## Ogni oggetto è descritto in modo dichiarativo: il modello 3D è un elenco di
## primitive ("parts") nello spazio locale dell'oggetto, dove l'origine è il centro
## dell'impronta a livello del pavimento e +Z è il lato "frontale".
## Per sostituire un modello con un .glb basterà aggiungere una chiave "scene".

const WALL_PRICE := 12
const DOOR_PRICE := 120
const WINDOW_PRICE := 80

## Bisogni: id, etichetta, calo per minuto di gioco.
var NEEDS: Array = [
	{"id": "fame", "label": "Fame", "decay": 0.09},
	{"id": "comfort", "label": "Comfort", "decay": 0.06},
	{"id": "igiene", "label": "Igiene", "decay": 0.05},
	{"id": "vescica", "label": "Vescica", "decay": 0.11},
	{"id": "energia", "label": "Energia", "decay": 0.055},
	{"id": "divertimento", "label": "Divertimento", "decay": 0.08},
	{"id": "sociale", "label": "Sociale", "decay": 0.045},
	{"id": "ambiente", "label": "Ambiente", "decay": 0.0},
]

## Calo dei bisogni mentre il Sim è al lavoro (negativo = sale).
var AWAY_DECAY: Dictionary = {
	"fame": 0.05, "comfort": 0.03, "igiene": 0.03, "vescica": 0.0,
	"energia": 0.05, "divertimento": 0.05, "sociale": -0.05,
}

## Frase nel fumetto quando un bisogno è critico.
var NEED_HINT: Dictionary = {
	"fame": "Ho fame!", "comfort": "Che scomodità...", "igiene": "Puzzo!",
	"vescica": "Bagno! Subito!", "energia": "Che sonno...", "divertimento": "Che noia...",
	"sociale": "Mi sento solo", "ambiente": "Che posto triste",
}

var JOBS: Array = [
	{"career": "Ristorazione", "levels": ["Lavapiatti", "Cameriere in sagra", "Capo sala", "Responsabile cucina"], "pay": [90, 130, 185, 260], "skill": "cucina"},
	{"career": "Tecnologia", "levels": ["Apprendista", "Installatore casse", "Tecnico senior", "Capo progetto"], "pay": [100, 150, 210, 300], "skill": "logica"},
	{"career": "Commercio", "levels": ["Scaffalista", "Commesso", "Capo reparto", "Direttore"], "pay": [80, 125, 175, 250], "skill": "carisma"},
]

var SOCIAL_ACTIONS: Array = [   # quelle che i Sim scelgono da soli (vedi Socialita per tutte)
	Socialita.action("chiacchiera"), Socialita.action("scherza"), Socialita.action("abbraccia"),
]

## Pavimenti: dipingono i quadranti del terreno (style: 0 parquet, 1 piastrelle, 2 moquette, 3 cotto, 4 marmo).
var FLOORS: Array = [
	{"name": "Parquet", "price": 8, "a": Color("#b07a45"), "b": Color("#a26d3b"), "style": 0},
	{"name": "Piastrelle", "price": 10, "a": Color("#e9eef2"), "b": Color("#cdd7df"), "style": 1},
	{"name": "Moquette", "price": 6, "a": Color("#5d7fb8"), "b": Color("#5878b0"), "style": 2},
	{"name": "Cotto", "price": 9, "a": Color("#c4673a"), "b": Color("#b65d33"), "style": 3},
	{"name": "Marmo", "price": 20, "a": Color("#f2efe8"), "b": Color("#ddd7cc"), "style": 4},
	{"name": "Parquet scuro", "price": 12, "a": Color("#6e4428"), "b": Color("#5e3a22"), "style": 0},
	{"name": "Piastrelle a scacchi", "price": 12, "a": Color("#f2efe8"), "b": Color("#2b2b30"), "style": 1},
]

## Terreni da dipingere fuori (0 = prato, il terreno di partenza).
var TERRAINS: Array = [
	{"name": "Prato", "price": 0, "a": Color("#3f7a2a")},
	{"name": "Terra battuta", "price": 2, "a": Color("#6b4a2a")},
	{"name": "Ghiaia", "price": 3, "a": Color("#8e8b84")},
	{"name": "Sabbia", "price": 2, "a": Color("#c8b07a")},
	{"name": "Lastricato", "price": 6, "a": Color("#7a7874")},
	{"name": "Prato fiorito", "price": 3, "a": Color("#5a9a3a")},
]

var WALL_COLORS: Array = [
	Color("#efe3c8"), Color("#cfe2f3"), Color("#f4d6d6"), Color("#d8ecd2"),
	Color("#ffffff"), Color("#c9b49a"), Color("#8fa7c8"), Color("#e8c26a"),
]

const HOSTS := {"tavolo": "table", "scrivania": "table", "banco_lavoro": "table", "piano_cucina": "counter", "comodino": "low"}

var CATEGORIES: Array = ["Sedute", "Superfici", "Cucina", "Camera", "Bagno", "Elettronica", "Hobby", "Decorazioni", "Illuminazione"]

var DEFS: Dictionary = {}


func _init() -> void:
	_build_defs()
	# i mobili su cui si appoggiano lampade e computer ("table": ci si siede davanti)
	for id in HOSTS:
		DEFS[id]["host"] = HOSTS[id]
	CatalogoExtra.build(self)
	_clear_walls()


func defs_in_category(cat: String) -> Array:
	var out: Array = []
	for id in DEFS:
		if DEFS[id].cat == cat:
			out.append(id)
	# gli oggetti non acquistabili (la bara) in fondo alla lista
	out.sort_custom(func(a, b):
		var ua: bool = DEFS[a].get("unbuyable", false)
		var ub: bool = DEFS[b].get("unbuyable", false)
		if ua != ub:
			return ub
		return DEFS[a].price < DEFS[b].price)
	return out


func need_label(id: String) -> String:
	for n in NEEDS:
		if n.id == id:
			return n.label
	return id


# --- helper di costruzione ---------------------------------------------------

static func _p(shape: String, size: Vector3, pos: Vector3, color: String, extra: Dictionary = {}) -> Dictionary:
	var d := {"shape": shape, "size": size, "pos": pos, "color": Color(color)}
	d.merge(extra, true)
	return d


## I mobili appoggiati al muro non devono entrarci: il muro sporge di mezzo spessore
## nella cella, quindi se il retro di un oggetto arriva fin lì lo si sposta un poco
## in avanti (con cerniere e perni).
func _clear_walls() -> void:
	var limit := 0.07 + 0.006
	for id in DEFS:
		var d: Dictionary = DEFS[id]
		if d.get("wall", false) or d.get("top", false) or d.cat in ["Giardino", "Speciale"]:
			continue
		var back := INF
		for p in d.parts:
			var sz: Vector3 = p.size
			var half := sz.z * 0.5
			if p.has("rot") and (absf(p.rot.x) > 0.2 or absf(p.rot.y) > 0.2):
				half = maxf(maxf(sz.x, sz.y), sz.z) * 0.5
			back = minf(back, float(p.pos.z) - half)
		var edge := -float(d.size.y) * 0.5
		var shift := (edge + limit) - back
		if shift > 0.0 and shift < 0.15:
			for p in d.parts:
				p.pos = p.pos + Vector3(0, 0, shift)
				if p.has("pivot"):
					p.pivot = p.pivot + Vector3(0, 0, shift)


## Parti che scorrono insieme (la sedia che si scosta dal tavolo).
static func _slide(parts: Array, name: String, move: Vector3) -> Array:
	return parts.map(func(p): return (p as Dictionary).merged({"slide": name, "move": move}, true))


## Uso del computer: seduti sulla sedia, rivolti verso lo schermo.
static func _pc(extra: Dictionary = {}) -> Dictionary:
	var d := {"use": "on", "pose": "sit_type", "seat": 0.47, "use_pos": Vector3(-0.45, 0, 0.3), "use_yaw": PI}
	d.merge(extra, true)
	return d


static func _piano_ad(genre: String) -> Dictionary:
	return {"skill": "creativita", "skill_rate": 0.015, "use": "on", "pose": "sit_piano", "seat": 0.47, "use_pos": Vector3(0, 0, 0.62), "use_yaw": PI,
		"piano": true, "continuous": true, "genre": genre, "hook": genre != "antica"}


static func _a(id: String, label: String, dur: float, fx: Dictionary, extra: Dictionary = {}) -> Dictionary:
	var d := {"id": id, "label": label, "dur": dur, "fx": fx, "use": "near", "pose": "use"}
	d.merge(extra, true)
	return d


func _def(id: String, name: String, price: int, cat: String, size: Vector2i, parts: Array, actions: Array, access: Array, extra: Dictionary = {}) -> void:
	var d := {"id": id, "name": name, "price": price, "cat": cat, "size": size, "parts": parts,
		"actions": actions, "access": access, "decor": 0.0, "light": false}
	d.merge(extra, true)
	var top := 0.0
	for p in parts:
		top = maxf(top, p.pos.y + p.size.y * 0.5)
	d["height"] = top
	# il piano d'appoggio: la cima delle parti più larghe (non il vaso di fiori sopra)
	if not d.has("surface"):
		var big := 0.0
		for p in parts:
			if p.get("shape", "box") == "box" and not p.has("hinge") and not p.has("slide"):
				big = maxf(big, p.size.x * p.size.z)
		var surf := 0.0
		for p in parts:
			if p.get("shape", "box") == "box" and not p.has("hinge") and not p.has("slide") and p.size.x * p.size.z >= big * 0.6:
				surf = maxf(surf, p.pos.y + p.size.y * 0.5)
		d["surface"] = surf if surf > 0.0 else top
	DEFS[id] = d


func _build_defs() -> void:
	var front := [Vector2(0, 1)]
	var around := [Vector2(0, 1), Vector2(1, 0), Vector2(-1, 0), Vector2(0, -1)]

	# --- Cucina ---
	_def("cestino", "Pattumiera da cucina", 45, "Cucina", Vector2i(1, 1), [
		_p("cyl", Vector3(0.38, 0.6, 0.38), Vector3(0, 0.3, 0), "#9aa3ab", {"top": 0.9}),
		_p("cyl", Vector3(0.4, 0.04, 0.4), Vector3(0, 0.62, 0), "#6f7880"),
		_p("box", Vector3(0.14, 0.04, 0.06), Vector3(0, 0.03, 0.2), "#3a3f44"),
	], [
		_a("svuota", "Svuota il cestino", 3, {}, {"expand": "empty_bin"}),
	], around, {"decor": -0.2})

	_def("frigorifero", "Frigorifero", 600, "Cucina", Vector2i(1, 1), [
		# corpo, freezer sopra e frigo sotto con fessura, maniglie, piedini, calamite
		# corpo cavo: freezer chiuso sopra, sotto il vano frigo con ripiani e la spesa
		_p("box", Vector3(0.8, 0.53, 0.66), Vector3(0, 1.655, -0.12), "#eef3f6"),
		_p("box", Vector3(0.8, 0.06, 0.66), Vector3(0, 1.36, -0.12), "#e4ebf0"),
		_p("box", Vector3(0.8, 0.14, 0.66), Vector3(0, 0.13, -0.12), "#eef3f6"),
		_p("box", Vector3(0.04, 1.13, 0.66), Vector3(-0.38, 0.765, -0.12), "#eef3f6"),
		_p("box", Vector3(0.04, 1.13, 0.66), Vector3(0.38, 0.765, -0.12), "#eef3f6"),
		_p("box", Vector3(0.72, 1.13, 0.04), Vector3(0, 0.765, -0.43), "#e8eef2"),
		_p("box", Vector3(0.05, 0.03, 0.02), Vector3(0, 1.31, -0.4), "#fff6c9"),
		_p("box", Vector3(0.72, 0.012, 0.6), Vector3(0, 0.5, -0.13), "#cfe6f0", {"glass": true}),
		_p("box", Vector3(0.72, 0.012, 0.6), Vector3(0, 0.8, -0.13), "#cfe6f0", {"glass": true}),
		_p("box", Vector3(0.72, 0.012, 0.6), Vector3(0, 1.06, -0.13), "#cfe6f0", {"glass": true}),
		_p("box", Vector3(0.7, 0.26, 0.56), Vector3(0, 0.34, -0.14), "#dbe7ee"),
		_p("box", Vector3(0.2, 0.025, 0.02), Vector3(0, 0.42, 0.145), "#b9c6cf"),
		# la spesa sui ripiani
		_p("box", Vector3(0.08, 0.2, 0.08), Vector3(-0.22, 0.91, -0.12), "#f4f4f0"),
		_p("box", Vector3(0.082, 0.07, 0.082), Vector3(-0.22, 0.95, -0.12), "#3a7ad8"),
		_p("cyl", Vector3(0.07, 0.24, 0.07), Vector3(-0.1, 0.93, -0.2), "#5aa84a", {"top": 0.5}),
		_p("cyl", Vector3(0.16, 0.06, 0.16), Vector3(0.15, 0.84, -0.1), "#f2d36b"),
		_p("box", Vector3(0.2, 0.06, 0.12), Vector3(0.12, 1.1, -0.15), "#f0e8d8"),
		_p("sph", Vector3(0.05, 0.06, 0.05), Vector3(0.06, 1.14, -0.15), "#f7f1e3"),
		_p("sph", Vector3(0.05, 0.06, 0.05), Vector3(0.12, 1.14, -0.15), "#f7f1e3"),
		_p("sph", Vector3(0.05, 0.06, 0.05), Vector3(0.18, 1.14, -0.15), "#f7f1e3"),
		_p("cyl", Vector3(0.1, 0.12, 0.1), Vector3(-0.18, 1.12, -0.18), "#c9472d"),
		_p("box", Vector3(0.18, 0.08, 0.14), Vector3(0.2, 0.55, -0.12), "#e7b98a"),
		_p("cyl", Vector3(0.1, 0.1, 0.1), Vector3(-0.15, 0.56, -0.08), "#f4f0e6"),
		_p("sph", Vector3(0.08, 0.08, 0.08), Vector3(-0.12, 0.25, 0.0), "#d84a3a"),
		_p("sph", Vector3(0.08, 0.08, 0.08), Vector3(0.0, 0.25, 0.02), "#7ab84a"),
		_p("sph", Vector3(0.08, 0.08, 0.08), Vector3(0.12, 0.25, -0.02), "#e8c84a"),
		_p("box", Vector3(0.78, 0.52, 0.05), Vector3(0, 1.64, 0.22), "#f6f9fb"),
		# i balconcini sul retro dello sportello, con le bottiglie: si aprono con lui
		_p("box", Vector3(0.66, 0.06, 0.08), Vector3(0, 0.35, 0.155), "#e2eaf0", {"hinge": "sportello", "pivot": Vector3(-0.39, 0.72, 0.22), "angle": -1.95}),
		_p("box", Vector3(0.66, 0.06, 0.08), Vector3(0, 0.75, 0.155), "#e2eaf0", {"hinge": "sportello", "pivot": Vector3(-0.39, 0.72, 0.22), "angle": -1.95}),
		_p("box", Vector3(0.66, 0.06, 0.08), Vector3(0, 1.1, 0.155), "#e2eaf0", {"hinge": "sportello", "pivot": Vector3(-0.39, 0.72, 0.22), "angle": -1.95}),
		_p("cyl", Vector3(0.06, 0.24, 0.06), Vector3(-0.2, 0.48, 0.155), "#3f8a4a", {"top": 0.55, "hinge": "sportello", "pivot": Vector3(-0.39, 0.72, 0.22), "angle": -1.95}),
		_p("cyl", Vector3(0.06, 0.24, 0.06), Vector3(-0.1, 0.48, 0.155), "#a83a2a", {"top": 0.55, "hinge": "sportello", "pivot": Vector3(-0.39, 0.72, 0.22), "angle": -1.95}),
		_p("box", Vector3(0.08, 0.18, 0.06), Vector3(0.15, 0.87, 0.155), "#f4f4f0", {"hinge": "sportello", "pivot": Vector3(-0.39, 0.72, 0.22), "angle": -1.95}),
		_p("cyl", Vector3(0.05, 0.1, 0.05), Vector3(0.0, 1.18, 0.155), "#e8c84a", {"hinge": "sportello", "pivot": Vector3(-0.39, 0.72, 0.22), "angle": -1.95}),
		_p("box", Vector3(0.78, 1.22, 0.05), Vector3(0, 0.72, 0.22), "#f6f9fb", {"hinge": "sportello", "pivot": Vector3(-0.39, 0.72, 0.22), "angle": -1.95}),
		_p("box", Vector3(0.8, 0.02, 0.06), Vector3(0, 1.36, 0.22), "#9aa5b1"),
		_p("box", Vector3(0.04, 0.3, 0.05), Vector3(0.32, 1.6, 0.27), "#8d98a3"),
		_p("box", Vector3(0.04, 0.5, 0.05), Vector3(0.32, 1.0, 0.27), "#8d98a3", {"hinge": "sportello", "pivot": Vector3(-0.39, 0.72, 0.22), "angle": -1.95}),
		_p("box", Vector3(0.74, 0.06, 0.6), Vector3(0, 0.03, -0.12), "#4a4f55"),
		_p("box", Vector3(0.6, 0.06, 0.02), Vector3(0, 0.12, 0.25), "#3a3f44"),
		_p("box", Vector3(0.12, 0.16, 0.012), Vector3(-0.15, 1.05, 0.25), "#f2e08a", {"hinge": "sportello", "pivot": Vector3(-0.39, 0.72, 0.22), "angle": -1.95}),
		_p("box", Vector3(0.1, 0.12, 0.012), Vector3(0.05, 0.85, 0.25), "#e8a0a0", {"hinge": "sportello", "pivot": Vector3(-0.39, 0.72, 0.22), "angle": -1.95}),
		_p("cyl", Vector3(0.05, 0.012, 0.05), Vector3(-0.25, 1.65, 0.25), "#d84a3a", {"rot": Vector3(PI * 0.5, 0, 0)}),
	], [
		_a("spuntino", "Fai uno spuntino", 20, {"fame": 1.3}, {"pose": "eat", "prop": "patatine", "food_cost": 1, "trash_after": "patatine"}),
		_a("colazione", "Fai colazione (cereali e latte)", 3, {}, {"pose": "use", "use": "near", "special": "breakfast", "food_cost": 1, "score_fx": {"fame": 1.5}, "hours": [5.0, 11.0]}),
		_a("pasto", "Prepara un pasto veloce", 15, {"fame": 0.1}, {"expand": "meal", "chain": "pasto", "meal": 1.5, "score_fx": {"fame": 1.6}}),
		_a("cucina", "Cucina un pasto", 35, {"divertimento": 0.15}, {"expand": "meal", "chain": "cucina", "meal": 2.0, "score_fx": {"fame": 2.0}, "skill": "cucina"}),
		_a("provviste", "Controlla le provviste", 2, {}, {"special": "pantry"}),
		_a("butta_cibo", "Butta il cibo andato a male", 3, {}, {"expand": "trash_food"}),
		_a("spesa", "Comprare provviste (a piedi)", 60, {}, {"expand": "shop"}),
	], front)

	_def("fornello", "Cucina a gas", 450, "Cucina", Vector2i(1, 1), [
		_p("box", Vector3(0.95, 0.86, 0.9), Vector3(0, 0.43, -0.05), "#f4f4f4"),
		_p("box", Vector3(0.96, 0.04, 0.92), Vector3(0, 0.88, -0.04), "#2b2b2b"),
		_p("cyl", Vector3(0.22, 0.02, 0.22), Vector3(-0.22, 0.91, -0.2), "#555555"),
		_p("cyl", Vector3(0.22, 0.02, 0.22), Vector3(0.22, 0.91, -0.2), "#555555"),
		_p("cyl", Vector3(0.22, 0.02, 0.22), Vector3(-0.22, 0.91, 0.15), "#555555"),
		_p("cyl", Vector3(0.22, 0.02, 0.22), Vector3(0.22, 0.91, 0.15), "#555555"),
		_p("box", Vector3(0.7, 0.45, 0.02), Vector3(0, 0.4, 0.41), "#333333"),
		_p("cyl", Vector3(0.2, 0.02, 0.2), Vector3(-0.22, 0.925, 0.15), "#ff8a2a", {"active_only": true, "glow": true}),
		# la padella (resta sul fornello anche spento, col cibo dentro)
		_p("cyl", Vector3(0.3, 0.06, 0.3), Vector3(-0.22, 0.96, 0.15), "#3a3a3e", {"when_meta": "padella"}),
		_p("cyl", Vector3(0.25, 0.02, 0.25), Vector3(-0.22, 0.985, 0.15), "#d9a441", {"when_meta": "padella"}),
		_p("box", Vector3(0.28, 0.025, 0.04), Vector3(0.0, 0.965, 0.15), "#2b2b30", {"when_meta": "padella"}),
		# manopole sul frontale
		_p("cyl", Vector3(0.05, 0.03, 0.05), Vector3(-0.3, 0.75, 0.41), "#2b2b2b", {"rot": Vector3(PI * 0.5, 0, 0)}),
		_p("cyl", Vector3(0.05, 0.03, 0.05), Vector3(-0.1, 0.75, 0.41), "#2b2b2b", {"rot": Vector3(PI * 0.5, 0, 0)}),
		_p("cyl", Vector3(0.05, 0.03, 0.05), Vector3(0.1, 0.75, 0.41), "#2b2b2b", {"rot": Vector3(PI * 0.5, 0, 0)}),
		_p("cyl", Vector3(0.05, 0.03, 0.05), Vector3(0.3, 0.75, 0.41), "#2b2b2b", {"rot": Vector3(PI * 0.5, 0, 0)}),
	], [
		_a("pulisci_fornello", "Pulisci", 15, {}, {"special": "clean_fixture", "skill": "manualita", "skill_rate": 0.005, "pose": "scrub", "prop": "straccio", "work": {"h": 0.93, "d": 0.5, "v": false}}),
		_a("smanetta", "Smanetta", 30, {"divertimento": 0.25}, {"special": "tinker_stove", "skill": "manualita", "skill_rate": 0.03, "min_skill": {"manualita": 5}}),
	], front)

	_def("piano_cucina", "Piano di lavoro", 150, "Superfici", Vector2i(1, 1), [
		# mobile base con zoccolo, due ante e cassetto con maniglie, piano in granito col bordo,
		# alzatina piastrellata, barattoli e portamestoli
		_p("box", Vector3(0.9, 0.08, 0.76), Vector3(0, 0.04, -0.1), "#3a3028"),
		_p("box", Vector3(0.94, 0.78, 0.82), Vector3(0, 0.47, -0.07), "#d9c4a3"),
		_p("box", Vector3(0.45, 0.6, 0.02), Vector3(-0.235, 0.41, 0.345), "#e2cfae"),
		_p("box", Vector3(0.45, 0.6, 0.02), Vector3(0.235, 0.41, 0.345), "#e2cfae"),
		_p("box", Vector3(0.39, 0.54, 0.01), Vector3(-0.235, 0.41, 0.358), "#d4be9b"),
		_p("box", Vector3(0.39, 0.54, 0.01), Vector3(0.235, 0.41, 0.358), "#d4be9b"),
		_p("box", Vector3(0.92, 0.13, 0.02), Vector3(0, 0.79, 0.345), "#e2cfae"),
		_p("box", Vector3(0.02, 0.16, 0.025), Vector3(-0.05, 0.52, 0.37), "#8a8f96"),
		_p("box", Vector3(0.02, 0.16, 0.025), Vector3(0.05, 0.52, 0.37), "#8a8f96"),
		_p("box", Vector3(0.24, 0.02, 0.025), Vector3(0, 0.79, 0.37), "#8a8f96"),
		_p("box", Vector3(0.98, 0.05, 0.9), Vector3(0, 0.885, -0.04), "#5f5a56"),
		_p("box", Vector3(0.98, 0.012, 0.9), Vector3(0, 0.912, -0.04), "#76706a"),
		_p("box", Vector3(0.98, 0.3, 0.02), Vector3(0, 1.06, -0.415), "#f2f0ea"),
		_p("box", Vector3(0.98, 0.006, 0.006), Vector3(0, 1.01, -0.403), "#c9c4b8"),
		_p("box", Vector3(0.98, 0.006, 0.006), Vector3(0, 1.11, -0.403), "#c9c4b8"),
		_p("box", Vector3(0.006, 0.3, 0.006), Vector3(-0.16, 1.06, -0.403), "#c9c4b8"),
		_p("box", Vector3(0.006, 0.3, 0.006), Vector3(0.16, 1.06, -0.403), "#c9c4b8"),
		_p("cyl", Vector3(0.1, 0.14, 0.1), Vector3(-0.34, 0.98, -0.3), "#c8ccd4"),
		_p("cyl", Vector3(0.012, 0.22, 0.012), Vector3(-0.36, 1.08, -0.3), "#8a5a32", {"rot": Vector3(0, 0, 0.15)}),
		_p("cyl", Vector3(0.012, 0.22, 0.012), Vector3(-0.32, 1.08, -0.31), "#2b2b30", {"rot": Vector3(0.1, 0, -0.12)}),
		_p("box", Vector3(0.05, 0.07, 0.01), Vector3(-0.38, 1.19, -0.3), "#8a5a32", {"rot": Vector3(0, 0, 0.15)}),
		_p("cyl", Vector3(0.09, 0.14, 0.09), Vector3(0.16, 0.98, -0.32), "#f0e6d0"),
		_p("cyl", Vector3(0.095, 0.03, 0.095), Vector3(0.16, 1.065, -0.32), "#b8322e"),
		_p("cyl", Vector3(0.08, 0.11, 0.08), Vector3(0.28, 0.965, -0.32), "#f0e6d0"),
		_p("cyl", Vector3(0.085, 0.03, 0.085), Vector3(0.28, 1.035, -0.32), "#3a6fc8"),
		_p("cyl", Vector3(0.07, 0.09, 0.07), Vector3(0.38, 0.955, -0.32), "#f0e6d0"),
		_p("cyl", Vector3(0.075, 0.03, 0.075), Vector3(0.38, 1.015, -0.32), "#4caf6a"),
		_p("box", Vector3(0.42, 0.03, 0.3), Vector3(0, 0.925, 0.1), "#b98b55", {"when_meta": "tagliere"}),
		_p("box", Vector3(0.08, 0.04, 0.05), Vector3(-0.08, 0.955, 0.12), "#d64a3a", {"when_meta": "tagliere"}),
		_p("box", Vector3(0.06, 0.04, 0.06), Vector3(0.06, 0.955, 0.06), "#e8c84a", {"when_meta": "tagliere"}),
		_p("sph", Vector3(0.09, 0.07, 0.09), Vector3(0.1, 0.96, 0.16), "#5aa84a", {"active_only": true}),
	], [], front, {"decor": 0.5})

	# --- Superfici ---
	var legs := []
	for sx in [-0.85, 0.85]:
		for sz in [-0.38, 0.38]:
			legs.append(_p("cyl", Vector3(0.07, 0.72, 0.07), Vector3(sx, 0.36, sz), "#8a5a35"))
	_def("tavolo", "Tavolo da pranzo", 220, "Superfici", Vector2i(2, 1),
		[_p("box", Vector3(1.9, 0.06, 0.95), Vector3(0, 0.74, 0), "#a8734a"),
		_p("box", Vector3(1.94, 0.03, 0.99), Vector3(0, 0.705, 0), "#8a5a35"),
		_p("box", Vector3(1.7, 0.08, 0.04), Vector3(0, 0.66, 0.42), "#8a5a35"),
		_p("box", Vector3(1.7, 0.08, 0.04), Vector3(0, 0.66, -0.42), "#8a5a35"),
		# tovaglia a quadretti e un vasetto di fiori al centro
		_p("box", Vector3(0.9, 0.005, 0.9), Vector3(0, 0.773, 0), "#d84a3a"),
		_p("box", Vector3(0.6, 0.006, 0.6), Vector3(0, 0.775, 0), "#f2efe8"),
		_p("cyl", Vector3(0.08, 0.14, 0.08), Vector3(0, 0.84, 0), "#8fc4d8"),
		_p("sph", Vector3(0.14, 0.1, 0.14), Vector3(0, 0.95, 0), "#e8c84a")] + legs,
		[], around, {"decor": 0.8})

	# --- Sedute ---
	var chair_legs := []
	for sx in [-0.2, 0.2]:
		for sz in [-0.2, 0.2]:
			chair_legs.append(_p("cyl", Vector3(0.04, 0.44, 0.04), Vector3(sx, 0.22, sz), "#8a5a35"))
	_def("sedia", "Sedia di legno", 90, "Sedute", Vector2i(1, 1), _slide([
		_p("box", Vector3(0.48, 0.06, 0.48), Vector3(0, 0.45, 0.02), "#a8734a"),
		_p("box", Vector3(0.48, 0.5, 0.05), Vector3(0, 0.72, -0.21), "#a8734a"),
	] + chair_legs, "sedia", Vector3(0, 0, -0.3)), [
		_a("siedi", "Siediti", 45, {"comfort": 1.2}, {"use": "on", "pose": "sit", "seat": 0.47, "use_pos": Vector3(0, 0, 0.05)}),
	], [Vector2(0, 1), Vector2(1, 0), Vector2(-1, 0)])

	_def("sedia_ufficio", "Sedia da ufficio", 140, "Sedute", Vector2i(1, 1), _slide([
		# base a cinque razze con le rotelle SOTTO, pistone col soffietto, seduta imbottita,
		# schienale sagomato con il supporto lombare e i braccioli
		_p("cyl", Vector3(0.12, 0.04, 0.12), Vector3(0, 0.1, 0.02), "#2b2b30"),
		_p("box", Vector3(0.3, 0.035, 0.05), Vector3(0.15, 0.1, 0.02), "#2b2b30", {"rot": Vector3(0, 0.0, 0)}),
		_p("box", Vector3(0.3, 0.035, 0.05), Vector3(0.046, 0.1, 0.163), "#2b2b30", {"rot": Vector3(0, -1.2566, 0)}),
		_p("box", Vector3(0.3, 0.035, 0.05), Vector3(-0.121, 0.1, 0.108), "#2b2b30", {"rot": Vector3(0, -2.5133, 0)}),
		_p("box", Vector3(0.3, 0.035, 0.05), Vector3(-0.121, 0.1, -0.068), "#2b2b30", {"rot": Vector3(0, 2.5133, 0)}),
		_p("box", Vector3(0.3, 0.035, 0.05), Vector3(0.046, 0.1, -0.123), "#2b2b30", {"rot": Vector3(0, 1.2566, 0)}),
		_p("cyl", Vector3(0.06, 0.04, 0.06), Vector3(0.28, 0.03, 0.02), "#1a1a1e", {"rot": Vector3(PI * 0.5, 0, 0)}),
		_p("cyl", Vector3(0.06, 0.04, 0.06), Vector3(0.087, 0.03, 0.286), "#1a1a1e", {"rot": Vector3(PI * 0.5, 0, 0)}),
		_p("cyl", Vector3(0.06, 0.04, 0.06), Vector3(-0.227, 0.03, 0.185), "#1a1a1e", {"rot": Vector3(PI * 0.5, 0, 0)}),
		_p("cyl", Vector3(0.06, 0.04, 0.06), Vector3(-0.227, 0.03, -0.145), "#1a1a1e", {"rot": Vector3(PI * 0.5, 0, 0)}),
		_p("cyl", Vector3(0.06, 0.04, 0.06), Vector3(0.087, 0.03, -0.246), "#1a1a1e", {"rot": Vector3(PI * 0.5, 0, 0)}),
		_p("cyl", Vector3(0.05, 0.3, 0.05), Vector3(0, 0.27, 0.02), "#9a9aa2"),
		_p("cyl", Vector3(0.07, 0.1, 0.07), Vector3(0, 0.16, 0.02), "#2b2b30"),
		_p("box", Vector3(0.3, 0.04, 0.3), Vector3(0, 0.41, 0.02), "#3a3a40"),
		_p("box", Vector3(0.48, 0.08, 0.46), Vector3(0, 0.46, 0.03), "#24262c"),
		_p("box", Vector3(0.44, 0.03, 0.42), Vector3(0, 0.505, 0.03), "#2e3038"),
		_p("box", Vector3(0.06, 0.3, 0.04), Vector3(0, 0.58, -0.22), "#3a3a40", {"rot": Vector3(-0.1, 0, 0)}),
		_p("box", Vector3(0.44, 0.52, 0.07), Vector3(0, 0.95, -0.27), "#24262c", {"rot": Vector3(-0.12, 0, 0)}),
		_p("box", Vector3(0.38, 0.14, 0.04), Vector3(0, 0.78, -0.22), "#2e3038", {"rot": Vector3(-0.12, 0, 0)}),
		_p("box", Vector3(0.4, 0.08, 0.07), Vector3(0, 1.22, -0.3), "#2e3038", {"rot": Vector3(-0.12, 0, 0)}),
		_p("box", Vector3(0.03, 0.2, 0.03), Vector3(-0.23, 0.6, -0.04), "#3a3a40"),
		_p("box", Vector3(0.03, 0.2, 0.03), Vector3(0.23, 0.6, -0.04), "#3a3a40"),
		_p("box", Vector3(0.06, 0.03, 0.26), Vector3(-0.23, 0.71, 0.0), "#24262c"),
		_p("box", Vector3(0.06, 0.03, 0.26), Vector3(0.23, 0.71, 0.0), "#24262c"),
	], "sedia", Vector3(0, 0, -0.3)), [
		_a("siedi", "Siediti", 45, {"comfort": 1.3}, {"use": "on", "pose": "sit", "seat": 0.48, "use_pos": Vector3(0, 0, 0.05)}),
	], [Vector2(0, 1), Vector2(1, 0), Vector2(-1, 0)])

	_def("poltrona", "Poltrona imbottita", 250, "Sedute", Vector2i(1, 1), [
		_p("box", Vector3(0.85, 0.4, 0.8), Vector3(0, 0.2, 0), "#6c8a4a"),
		_p("box", Vector3(0.85, 0.55, 0.2), Vector3(0, 0.6, -0.3), "#5e7a40"),
		_p("box", Vector3(0.15, 0.25, 0.8), Vector3(-0.35, 0.5, 0), "#5e7a40"),
		_p("box", Vector3(0.15, 0.25, 0.8), Vector3(0.35, 0.5, 0), "#5e7a40"),
		_p("box", Vector3(0.55, 0.12, 0.55), Vector3(0, 0.46, 0.08), "#7a9a56"),
	], [
		_a("siedi", "Siediti", 60, {"comfort": 1.5}, {"use": "on", "pose": "sit", "seat": 0.52, "use_pos": Vector3(0, 0, 0.08)}),
		_a("pisolino", "Fai un pisolino", 90, {"energia": 0.2, "comfort": 0.6}, {"score_fx": {"energia": 0.6, "comfort": 0.35}, "use": "on", "pose": "doze", "seat": 0.52, "use_pos": Vector3(0, 0, 0.08), "stop_when": "energia", "continuous": true}),
	], front)

	_def("divano", "Divano a due posti", 450, "Sedute", Vector2i(2, 1), [
		_p("box", Vector3(1.9, 0.42, 0.85), Vector3(0, 0.21, 0), "#b33f38"),
		_p("box", Vector3(1.9, 0.5, 0.22), Vector3(0, 0.65, -0.31), "#9e352f"),
		_p("box", Vector3(0.18, 0.28, 0.85), Vector3(-0.86, 0.55, 0), "#9e352f"),
		_p("box", Vector3(0.18, 0.28, 0.85), Vector3(0.86, 0.55, 0), "#9e352f"),
		_p("box", Vector3(0.76, 0.12, 0.6), Vector3(-0.4, 0.48, 0.08), "#c9473f"),
		_p("box", Vector3(0.76, 0.12, 0.6), Vector3(0.4, 0.48, 0.08), "#c9473f"),
	], [
		_a("siedi", "Siediti", 60, {"comfort": 1.4}, {"use": "on", "pose": "sit", "seat": 0.5, "use_pos": Vector3(-0.4, 0, 0.1)}),
		_a("pisolino", "Sdraiati per un pisolino", 120, {"energia": 0.2, "comfort": 0.7}, {"score_fx": {"energia": 0.7, "comfort": 0.4}, "use": "on", "pose": "lie", "lie_h": 0.5, "curl": true, "use_pos": Vector3(0.05, 0, 0.1), "use_yaw": PI * 0.5, "whole": true, "stop_when": "energia", "continuous": true}),
	], [Vector2(-0.5, 1), Vector2(0.5, 1)], {"seats": [Vector3(-0.42, 0, 0.1), Vector3(0.42, 0, 0.1)]})

	# --- Camera ---
	_def("letto", "Letto singolo", 350, "Camera", Vector2i(1, 2), [
		_p("box", Vector3(1.0, 0.9, 0.08), Vector3(0, 0.45, -0.96), "#6e4428"),
		_p("box", Vector3(1.0, 0.35, 2.0), Vector3(0, 0.17, 0), "#8a5a3a"),
		_p("box", Vector3(0.92, 0.18, 1.88), Vector3(0, 0.44, 0.03), "#f4f1ea"),
		_p("box", Vector3(0.6, 0.1, 0.3), Vector3(0, 0.58, -0.74), "#ffffff"),
		_p("box", Vector3(0.96, 0.08, 1.52), Vector3(0, 0.575, 0.235), "#3d6fd6", {"blanket": true}),
	], [
		_a("dormi", "Dormi", 600, {"energia": 0.263, "comfort": 0.1}, {"use": "on", "pose": "lie", "undress": "pigiama", "score_fx": {"energia": 2.0, "comfort": 0.1}, "lie_h": 0.53, "stop_when": "energia", "continuous": true}),
		_a("rifai", "Rifai il letto", 3, {}, {"special": "make_bed", "skill": "manualita", "skill_rate": 0.002, "score_fx": {"ambiente": 0.5}}),
	], [Vector2(1, 0.5), Vector2(-1, 0.5), Vector2(1, -0.5), Vector2(-1, -0.5)])

	_def("letto_doppio", "Letto matrimoniale", 900, "Camera", Vector2i(2, 2), [
		_p("box", Vector3(2.0, 1.0, 0.08), Vector3(0, 0.5, -0.96), "#5a3520"),
		_p("box", Vector3(2.0, 0.35, 2.0), Vector3(0, 0.17, 0), "#7a4a2e"),
		_p("box", Vector3(1.9, 0.2, 1.88), Vector3(0, 0.45, 0.03), "#f4f1ea"),
		_p("box", Vector3(0.6, 0.1, 0.3), Vector3(-0.45, 0.6, -0.74), "#ffffff"),
		_p("box", Vector3(0.6, 0.1, 0.3), Vector3(0.45, 0.6, -0.74), "#ffffff"),
		_p("box", Vector3(1.96, 0.08, 1.52), Vector3(0, 0.595, 0.235), "#7a3fa0", {"blanket": true}),
	], [
		_a("dormi", "Dormi", 600, {"energia": 0.293, "comfort": 0.15}, {"use": "on", "pose": "lie", "undress": "pigiama", "score_fx": {"energia": 2.0, "comfort": 0.1}, "lie_h": 0.56, "use_pos": Vector3(-0.45, 0, 0), "stop_when": "energia", "continuous": true}),
		_a("rifai", "Rifai il letto", 3, {}, {"special": "make_bed", "skill": "manualita", "skill_rate": 0.002, "score_fx": {"ambiente": 0.5}}),
	], [Vector2(1.5, 0.5), Vector2(-1.5, 0.5), Vector2(1.5, -0.5), Vector2(-1.5, -0.5)])

	_def("letto_lusso", "Letto a baldacchino", 2600, "Camera", Vector2i(2, 2), [
		_p("box", Vector3(2.0, 1.2, 0.1), Vector3(0, 0.6, -0.96), "#3a1f14"),
		_p("box", Vector3(2.0, 0.4, 2.0), Vector3(0, 0.2, 0), "#4a2a1a"),
		_p("box", Vector3(1.92, 0.24, 1.9), Vector3(0, 0.5, 0.02), "#f6f2ea"),
		_p("box", Vector3(0.62, 0.12, 0.32), Vector3(-0.45, 0.68, -0.72), "#fffaf0"),
		_p("box", Vector3(0.62, 0.12, 0.32), Vector3(0.45, 0.68, -0.72), "#fffaf0"),
		_p("box", Vector3(1.98, 0.08, 1.52), Vector3(0, 0.665, 0.23), "#8a1c2a", {"blanket": true}),
		_p("box", Vector3(0.08, 2.2, 0.08), Vector3(-0.96, 1.1, -0.96), "#3a1f14"),
		_p("box", Vector3(0.08, 2.2, 0.08), Vector3(0.96, 1.1, -0.96), "#3a1f14"),
		_p("box", Vector3(0.08, 2.2, 0.08), Vector3(-0.96, 1.1, 0.96), "#3a1f14"),
		_p("box", Vector3(0.08, 2.2, 0.08), Vector3(0.96, 1.1, 0.96), "#3a1f14"),
		_p("box", Vector3(2.0, 0.1, 2.0), Vector3(0, 2.2, 0), "#5a1420"),
		_p("box", Vector3(0.04, 1.2, 2.0), Vector3(-0.98, 1.6, 0), "#7a1c2a"),
		_p("box", Vector3(0.04, 1.2, 2.0), Vector3(0.98, 1.6, 0), "#7a1c2a"),
	], [
		_a("dormi", "Dormi", 600, {"energia": 0.333, "comfort": 0.25}, {"use": "on", "pose": "lie", "undress": "pigiama", "score_fx": {"energia": 2.0, "comfort": 0.1}, "lie_h": 0.62, "use_pos": Vector3(-0.45, 0, 0), "stop_when": "energia", "continuous": true}),
		_a("rifai", "Rifai il letto", 3, {}, {"special": "make_bed", "skill": "manualita", "skill_rate": 0.002, "score_fx": {"ambiente": 0.5}}),
	], [Vector2(1.5, 0.5), Vector2(-1.5, 0.5), Vector2(1.5, -0.5), Vector2(-1.5, -0.5)], {"decor": 3.0})

	# libreria: tanti libri di altezze e spessori diversi, alcuni inclinati, qualche
	# soprammobile (vasetto, scatola, cornice) sugli scaffali
	var books := []
	var bc := ["#d94f3d", "#3f7fd9", "#e8b83a", "#4caf6a", "#8a3a8a", "#e8e2d0", "#2b4a6b", "#a8582a", "#3a3a40"]
	var rng := RandomNumberGenerator.new()
	rng.seed = 42
	for r in 4:
		var y0 := 0.14 + r * 0.46
		var x := -0.38
		var k := 0
		while x < 0.36:
			var w := rng.randf_range(0.035, 0.07)
			var h := rng.randf_range(0.24, 0.34)
			if k == 6 and r % 2 == 0:
				# un soprammobile al posto di qualche libro
				if r == 0:
					books.append(_p("cyl", Vector3(0.1, 0.16, 0.1), Vector3(x + 0.07, y0 + 0.08, -0.25), "#5aa0b8", {"top": 0.6}))
					books.append(_p("sph", Vector3(0.08, 0.08, 0.08), Vector3(x + 0.07, y0 + 0.2, -0.25), "#e84a5f"))
				else:
					books.append(_p("box", Vector3(0.14, 0.18, 0.02), Vector3(x + 0.07, y0 + 0.09, -0.32), "#c9a441", {"rot": Vector3(-0.15, 0, 0)}))
					books.append(_p("box", Vector3(0.11, 0.14, 0.01), Vector3(x + 0.07, y0 + 0.09, -0.31), "#a8c8d8", {"rot": Vector3(-0.15, 0, 0)}))
				x += 0.16
				k += 1
				continue
			var lean := 0.0
			if k == 9 and x < 0.2:
				lean = 0.3
			books.append(_p("box", Vector3(w, h, rng.randf_range(0.2, 0.27)), Vector3(x + w * 0.5 + (h * 0.15 if lean > 0.0 else 0.0), y0 + h * 0.5 - (0.015 if lean > 0.0 else 0.0), -0.24), bc[rng.randi() % bc.size()], {"rot": Vector3(0, 0, -lean)}))
			if rng.randf() < 0.5:
				books.append(_p("box", Vector3(w + 0.002, 0.02, 0.005), Vector3(x + w * 0.5, y0 + h * 0.7, -0.105), "#e8d48a"))
			x += w + 0.004
			k += 1
	for r in 5:
		books.append(_p("box", Vector3(0.86, 0.03, 0.34), Vector3(0, 0.125 + r * 0.46, -0.24), "#8a5a32"))
	_def("libreria", "Libreria", 300, "Hobby", Vector2i(1, 1),
		[_p("box", Vector3(0.9, 2.0, 0.03), Vector3(0, 1.02, -0.41), "#6a4224"),
		_p("box", Vector3(0.05, 2.04, 0.38), Vector3(-0.45, 1.02, -0.24), "#7a4f2c"),
		_p("box", Vector3(0.05, 2.04, 0.38), Vector3(0.45, 1.02, -0.24), "#7a4f2c"),
		_p("box", Vector3(0.96, 0.1, 0.4), Vector3(0, 0.05, -0.23), "#5a3a22"),
		_p("box", Vector3(1.0, 0.08, 0.44), Vector3(0, 2.07, -0.22), "#5a3a22"),
		_p("box", Vector3(0.96, 0.03, 0.02), Vector3(0, 2.0, -0.04), "#8a5a32")] + books,
		[_a("leggi", "Leggi un libro", 60, {"divertimento": 0.55, "comfort": 0.15}, {"continuous": true, "book": true, "prop": "libro"}),
		_a("studia_cucina", "Studia cucina", 60, {"divertimento": 0.1}, {"skill": "cucina", "skill_rate": 0.02, "book": true, "prop": "libro"}),
		_a("studia_meccanica", "Studia manualità", 60, {"divertimento": 0.1}, {"skill": "manualita", "skill_rate": 0.02, "book": true, "prop": "libro"}),
		_a("diario", "Leggi il vecchio diario", 30, {"divertimento": 0.4}, {"special": "horror:haunting", "book": true, "prop": "diario"}),
		_a("preghiera", "Recita una preghiera di liberazione", 60, {}, {"special": "exorcism", "requires_curse": "haunting"})],
		front, {"decor": 0.5})

	# --- Bagno ---
	_def("wc", "WC", 300, "Bagno", Vector2i(1, 1), [
		# piede e tazza ovali, sedile e coperchio in legno che seguono la tazza, cassetta con il pulsante
		_p("cyl", Vector3(0.26, 0.3, 0.34), Vector3(0, 0.15, 0.02), "#ffffff", {"oval": true}),
		_p("cyl", Vector3(0.4, 0.14, 0.5), Vector3(0, 0.34, 0.06), "#f6f6f2", {"top": 0.92, "oval": true}),
		_p("ring", Vector3(0.41, 0.03, 0.51), Vector3(0, 0.425, 0.06), "#c08e58", {"oval": true, "inner": 0.58}),
		_p("cyl", Vector3(0.24, 0.012, 0.32), Vector3(0, 0.415, 0.07), "#9fc8de", {"oval": true}),
		_p("cyl", Vector3(0.41, 0.025, 0.51), Vector3(0, 0.7, -0.2), "#c99a62", {"oval": true, "rot": Vector3(-PI * 0.5 - 0.15, 0, 0), "hinge": "coperchio", "pivot": Vector3(0, 0.44, -0.17), "axis": Vector3.RIGHT, "angle": 1.705, "rest": 1.0}),
		_p("box", Vector3(0.46, 0.42, 0.18), Vector3(0, 0.66, -0.36), "#f6f6f6"),
		_p("box", Vector3(0.48, 0.04, 0.2), Vector3(0, 0.88, -0.36), "#ffffff"),
		_p("cyl", Vector3(0.07, 0.015, 0.07), Vector3(0, 0.905, -0.36), "#c8ccd4"),
		# il tubo che porta l'acqua dalla cassetta alla tazza
		_p("cyl", Vector3(0.07, 0.13, 0.07), Vector3(0, 0.45, -0.22), "#f6f6f2", {"rot": Vector3(PI * 0.5, 0, 0)}),
		_p("cyl", Vector3(0.09, 0.03, 0.09), Vector3(0, 0.45, -0.275), "#e8e8e4", {"rot": Vector3(PI * 0.5, 0, 0)}),
		# rotolo di carta igienica
		_p("cyl", Vector3(0.1, 0.1, 0.1), Vector3(0.36, 0.65, -0.4), "#f4f2ea", {"rot": Vector3(0, 0, PI * 0.5)}),
		_p("box", Vector3(0.14, 0.02, 0.02), Vector3(0.36, 0.71, -0.45), "#c8ccd4"),
	], [
		_a("usa", "Usa il WC", 12, {"vescica": 8.5}, {"use": "on", "pose": "sit", "seat": 0.44, "use_pos": Vector3(0, 0, 0.05), "undress": "gambe"}),
		_a("pulisci_sanitario", "Pulisci", 20, {}, {"special": "clean_fixture", "skill": "manualita", "skill_rate": 0.005, "pose": "scrub", "prop": "scopino", "work": {"h": 0.42, "d": 0.6, "v": false}}),
		_a("stura", "Sturalo", 30, {}, {"special": "unclog", "skill": "manualita", "skill_rate": 0.015, "pose": "plunge", "prop": "sturalavandini", "work": {"h": 0.38, "d": 0.71}}),
	], front)

	_def("lavandino", "Lavandino", 180, "Bagno", Vector2i(1, 1), [
		# lavabo a colonna: piede, colonna rastremata, catino ovale col bordo, alzatina,
		# rubinetto a collo di cigno con le manopole, porta sapone
		_p("cyl", Vector3(0.3, 0.04, 0.24), Vector3(0, 0.02, -0.22), "#f4f4f0", {"oval": true}),
		_p("cyl", Vector3(0.2, 0.74, 0.16), Vector3(0, 0.39, -0.22), "#ffffff", {"oval": true, "top": 0.82}),
		# catino cavo: si vede il fondo con lo scarico
		_p("tub", Vector3(0.6, 0.16, 0.46), Vector3(0, 0.84, -0.15), "#ffffff", {"oval": true, "top": 1.12, "inner": 0.03}),
		_p("ring", Vector3(0.68, 0.04, 0.52), Vector3(0, 0.925, -0.15), "#fbfbf8", {"oval": true, "inner": 0.86}),
		_p("cyl", Vector3(0.05, 0.008, 0.05), Vector3(0, 0.79, -0.14), "#7a8088"),
		_p("box", Vector3(0.05, 0.015, 0.012), Vector3(0, 0.89, 0.06), "#9aa3ad"),
		_p("box", Vector3(0.66, 0.14, 0.04), Vector3(0, 1.0, -0.405), "#f6f6f2"),
		_p("cyl", Vector3(0.07, 0.03, 0.07), Vector3(0, 0.955, -0.33), "#c8ccd4"),
		_p("cyl", Vector3(0.03, 0.16, 0.03), Vector3(0, 1.04, -0.33), "#c8ccd4"),
		_p("sph", Vector3(0.045, 0.045, 0.045), Vector3(0, 1.12, -0.32), "#c8ccd4"),
		_p("cyl", Vector3(0.028, 0.13, 0.028), Vector3(0, 1.12, -0.26), "#c8ccd4", {"rot": Vector3(PI * 0.5, 0, 0)}),
		_p("cyl", Vector3(0.034, 0.03, 0.034), Vector3(0, 1.1, -0.2), "#b6bec8"),
		_p("cyl", Vector3(0.018, 0.17, 0.018), Vector3(0, 1.0, -0.2), "#bfe6ff", {"glass": true, "active_only": true}),
		_p("cyl", Vector3(0.05, 0.05, 0.05), Vector3(-0.13, 0.985, -0.33), "#c8ccd4"),
		_p("cyl", Vector3(0.05, 0.05, 0.05), Vector3(0.13, 0.985, -0.33), "#c8ccd4"),
		_p("sph", Vector3(0.035, 0.03, 0.035), Vector3(-0.13, 1.02, -0.33), "#d84a3a"),
		_p("sph", Vector3(0.035, 0.03, 0.035), Vector3(0.13, 1.02, -0.33), "#3a7ad8"),
		_p("box", Vector3(0.12, 0.015, 0.08), Vector3(0.22, 0.96, -0.3), "#c8ccd4"),
		_p("box", Vector3(0.08, 0.03, 0.05), Vector3(0.22, 0.98, -0.3), "#f2a7c0"),
	], [
		_a("lava", "Lavati le mani", 8, {"igiene": 1.6}, {"pose": "wash"}),
		_a("pulisci_sanitario", "Pulisci", 20, {}, {"special": "clean_fixture", "skill": "manualita", "skill_rate": 0.005, "pose": "scrub", "prop": "spugna", "work": {"h": 0.92, "d": 0.5, "v": false}}),
		_a("stura", "Sturalo", 30, {}, {"special": "unclog", "skill": "manualita", "skill_rate": 0.015, "pose": "plunge", "prop": "sturalavandini", "work": {"h": 0.9, "d": 0.5}}),
	], front)

	_def("specchio_bagno", "Specchio da bagno con mensola", 120, "Bagno", Vector2i(1, 1), [
		_p("box", Vector3(0.54, 0.64, 0.015), Vector3(0, 1.55, -0.422), "#c8ccd4"),
		_p("box", Vector3(0.5, 0.6, 0.02), Vector3(0, 1.55, -0.41), "#cfe6ff", {"mirror": true}),
		_p("box", Vector3(0.5, 0.03, 0.1), Vector3(0, 1.2, -0.38), "#ffffff"),
		_p("cyl", Vector3(0.05, 0.12, 0.05), Vector3(-0.15, 1.27, -0.38), "#5ab88a"),
		_p("cyl", Vector3(0.04, 0.1, 0.04), Vector3(0.12, 1.26, -0.38), "#e8a0c0"),
		_p("cyl", Vector3(0.03, 0.11, 0.03), Vector3(0.02, 1.27, -0.38), "#4a8ad8"),
	], [
		_a("guardati", "Guardati allo specchio", 6, {"comfort": 0.4}, {"special": "horror:doppelganger"}),
		_a("parla", "Esercitati a parlare", 30, {"divertimento": 0.15}, {"skill": "carisma", "skill_rate": 0.022, "voice": "chat", "voice_rate": 0.6}),
		_a("parla_specchio", "Parla con il tuo riflesso", 60, {"sociale": 0.9, "divertimento": 0.1}, {"voice": "chat", "voice_rate": 0.8, "mirror_talk": true, "special": "mirror"}),
	], [Vector2(0, 0)], {"decor": 1.0, "wall": true})

	_def("doccia", "Doccia", 650, "Bagno", Vector2i(1, 1), [
		# tutto dentro la cella al netto dei muri (spessi 0.07 per lato): niente compenetrazioni
		_p("box", Vector3(0.84, 0.1, 0.84), Vector3(0, 0.05, 0), "#f4f8fc"),
		_p("box", Vector3(0.84, 2.1, 0.03), Vector3(0, 1.15, -0.405), "#dfe9f2"),
		_p("box", Vector3(0.03, 2.0, 0.78), Vector3(-0.405, 1.1, 0.0), "#a9dcff", {"glass": true}),
		_p("box", Vector3(0.03, 2.0, 0.78), Vector3(0.405, 1.1, 0.0), "#a9dcff", {"glass": true}),
		_p("box", Vector3(0.78, 2.0, 0.03), Vector3(0, 1.1, 0.405), "#a9dcff", {"glass": true, "hinge": "porta", "pivot": Vector3(-0.39, 1.1, 0.405), "angle": -1.75}),
		_p("box", Vector3(0.03, 0.22, 0.04), Vector3(0.32, 1.05, 0.43), "#c9c9cf", {"hinge": "porta", "pivot": Vector3(-0.39, 1.1, 0.405), "angle": -1.75}),
		# miscelatore, colonna che sale dal miscelatore, braccio dal muro e soffione inclinato verso il basso
		_p("box", Vector3(0.16, 0.08, 0.05), Vector3(0, 1.1, -0.375), "#c8ccd4"),
		_p("cyl", Vector3(0.04, 0.03, 0.04), Vector3(-0.05, 1.1, -0.34), "#e8e8ec", {"rot": Vector3(PI * 0.5, 0, 0)}),
		_p("cyl", Vector3(0.04, 0.03, 0.04), Vector3(0.05, 1.1, -0.34), "#e8e8ec", {"rot": Vector3(PI * 0.5, 0, 0)}),
		_p("cyl", Vector3(0.026, 0.86, 0.026), Vector3(0, 1.57, -0.37), "#b6bec8"),
		_p("sph", Vector3(0.045, 0.045, 0.045), Vector3(0, 2.0, -0.37), "#b6bec8"),
		_p("cyl", Vector3(0.026, 0.26, 0.026), Vector3(0, 2.0, -0.24), "#b6bec8", {"rot": Vector3(PI * 0.5, 0, 0)}),
		_p("cyl", Vector3(0.05, 0.06, 0.05), Vector3(0, 1.97, -0.11), "#b6bec8"),
		_p("cyl", Vector3(0.2, 0.03, 0.2), Vector3(0, 1.93, -0.1), "#c8ccd4", {"rot": Vector3(0.2, 0, 0)}),
		_p("cyl", Vector3(0.17, 0.008, 0.17), Vector3(0, 1.915, -0.098), "#7a828c", {"rot": Vector3(0.2, 0, 0)}),
	], [
		_a("doccia", "Fai la doccia", 30, {"igiene": 3.5}, {"use": "on", "pose": "shower", "use_pos": Vector3(0, 0.1, 0), "undress": "nudo"}),
		_a("pulisci_sanitario", "Pulisci", 20, {}, {"special": "clean_fixture", "skill": "manualita", "skill_rate": 0.005, "pose": "scrub", "prop": "spugna", "work": {"h": 1.25, "d": 0.42, "v": true}}),
		_a("stura", "Sturalo", 30, {}, {"special": "unclog", "skill": "manualita", "skill_rate": 0.015, "pose": "plunge", "prop": "sturalavandini", "work": {"h": 0.12, "d": 0.6}}),
	], front)

	_def("vasca", "Vasca da bagno", 850, "Bagno", Vector2i(1, 2), [
		# vasca con i piedi a zampa di leone: guscio arrotondato con il bordo, interno smaltato,
		# acqua (solo quando è in uso), testata con miscelatore, doccetta e tappo con catenella
		# guscio cavo: dentro c'è davvero la conca dove sdraiarsi
		_p("tub", Vector3(0.84, 0.46, 1.86), Vector3(0, 0.38, 0), "#f6f6f2", {"oval": true, "top": 1.06, "inner": 0.05}),
		_p("ring", Vector3(0.88, 0.05, 1.94), Vector3(0, 0.61, 0), "#ffffff", {"oval": true, "inner": 0.9}),
		_p("cyl", Vector3(0.62, 0.012, 1.5), Vector3(0, 0.205, 0.02), "#e4ecf2", {"oval": true}),
		_p("cyl", Vector3(0.78, 0.02, 1.76), Vector3(0, 0.5, 0.0), "#8fd3ff", {"glass": true, "oval": true, "active_only": true}),
		# zampe di leone sotto il guscio: gamba svasata, piede tondo con tre artigli
		_p("cyl", Vector3(0.07, 0.12, 0.07), Vector3(-0.250, 0.11, -0.600), "#c9a441", {"top": 1.5, "rot": Vector3(0.25, 0, -0.25)}),
		_p("sph", Vector3(0.11, 0.06, 0.12), Vector3(-0.270, 0.03, -0.620), "#c9a441"),
		_p("sph", Vector3(0.035, 0.03, 0.045), Vector3(-0.295, 0.018, -0.685), "#b8932f"),
		_p("sph", Vector3(0.035, 0.03, 0.045), Vector3(-0.295, 0.018, -0.650), "#b8932f"),
		_p("sph", Vector3(0.035, 0.03, 0.045), Vector3(-0.295, 0.018, -0.615), "#b8932f"),
		_p("cyl", Vector3(0.07, 0.12, 0.07), Vector3(-0.250, 0.11, 0.600), "#c9a441", {"top": 1.5, "rot": Vector3(-0.25, 0, -0.25)}),
		_p("sph", Vector3(0.11, 0.06, 0.12), Vector3(-0.270, 0.03, 0.620), "#c9a441"),
		_p("sph", Vector3(0.035, 0.03, 0.045), Vector3(-0.295, 0.018, 0.615), "#b8932f"),
		_p("sph", Vector3(0.035, 0.03, 0.045), Vector3(-0.295, 0.018, 0.650), "#b8932f"),
		_p("sph", Vector3(0.035, 0.03, 0.045), Vector3(-0.295, 0.018, 0.685), "#b8932f"),
		_p("cyl", Vector3(0.07, 0.12, 0.07), Vector3(0.250, 0.11, -0.600), "#c9a441", {"top": 1.5, "rot": Vector3(0.25, 0, 0.25)}),
		_p("sph", Vector3(0.11, 0.06, 0.12), Vector3(0.270, 0.03, -0.620), "#c9a441"),
		_p("sph", Vector3(0.035, 0.03, 0.045), Vector3(0.295, 0.018, -0.685), "#b8932f"),
		_p("sph", Vector3(0.035, 0.03, 0.045), Vector3(0.295, 0.018, -0.650), "#b8932f"),
		_p("sph", Vector3(0.035, 0.03, 0.045), Vector3(0.295, 0.018, -0.615), "#b8932f"),
		_p("cyl", Vector3(0.07, 0.12, 0.07), Vector3(0.250, 0.11, 0.600), "#c9a441", {"top": 1.5, "rot": Vector3(-0.25, 0, 0.25)}),
		_p("sph", Vector3(0.11, 0.06, 0.12), Vector3(0.270, 0.03, 0.620), "#c9a441"),
		_p("sph", Vector3(0.035, 0.03, 0.045), Vector3(0.295, 0.018, 0.615), "#b8932f"),
		_p("sph", Vector3(0.035, 0.03, 0.045), Vector3(0.295, 0.018, 0.650), "#b8932f"),
		_p("sph", Vector3(0.035, 0.03, 0.045), Vector3(0.295, 0.018, 0.685), "#b8932f"),
		_p("cyl", Vector3(0.04, 0.3, 0.04), Vector3(0, 0.79, -0.9), "#c9a441"),
		_p("box", Vector3(0.24, 0.05, 0.06), Vector3(0, 0.92, -0.9), "#c9a441"),
		_p("cyl", Vector3(0.035, 0.18, 0.035), Vector3(0, 0.98, -0.83), "#c9a441", {"rot": Vector3(PI * 0.5, 0, 0)}),
		_p("cyl", Vector3(0.05, 0.03, 0.05), Vector3(0, 0.96, -0.74), "#c9a441"),
		_p("cyl", Vector3(0.05, 0.06, 0.05), Vector3(-0.12, 0.97, -0.9), "#f4f0e6"),
		_p("cyl", Vector3(0.05, 0.06, 0.05), Vector3(0.12, 0.97, -0.9), "#f4f0e6"),
		_p("cyl", Vector3(0.04, 0.015, 0.04), Vector3(0, 0.215, 0.55), "#c9a441"),
		_p("box", Vector3(0.005, 0.005, 0.3), Vector3(0, 0.222, 0.4), "#c9a441"),
		# tappetino, asciugamano sul bordo e paperella
		_p("box", Vector3(0.5, 0.01, 0.35), Vector3(0.0, 0.005, 1.2), "#7ab8d8"),
		_p("box", Vector3(0.2, 0.04, 0.4), Vector3(0.38, 0.62, -0.35), "#f2d0a8", {"rot": Vector3(0, 0, -0.2)}),
		_p("sph", Vector3(0.08, 0.07, 0.09), Vector3(-0.3, 0.66, 0.5), "#f4c542"),
		_p("sph", Vector3(0.05, 0.05, 0.05), Vector3(-0.3, 0.71, 0.54), "#f4c542"),
	], [
		# seduto verso la testata (schiena al cuscino), le gambe verso il rubinetto
		_a("bagno", "Fai un bagno rilassante", 45, {"igiene": 2.4, "comfort": 0.8}, {"use": "on", "pose": "sit", "seat": 0.35, "use_pos": Vector3(0, 0, 0.55), "use_yaw": PI, "undress": "nudo"}),
		_a("pulisci_sanitario", "Pulisci", 20, {}, {"special": "clean_fixture", "skill": "manualita", "skill_rate": 0.005, "pose": "scrub", "prop": "spugna", "work": {"h": 0.5, "d": 0.5, "v": false}}),
		_a("stura", "Sturalo", 30, {}, {"special": "unclog", "skill": "manualita", "skill_rate": 0.015, "pose": "plunge", "prop": "sturalavandini", "work": {"h": 0.46, "d": 0.5}}),
	], [Vector2(1, 0.5), Vector2(-1, 0.5), Vector2(1, -0.5), Vector2(-1, -0.5)])

	# --- Elettronica ---
	_def("tv", "Televisore", 500, "Elettronica", Vector2i(1, 1), [
		# mobiletto con ante e videoregistratore, tv a tubo con cornice, manopole, antenna
		_p("box", Vector3(0.95, 0.5, 0.5), Vector3(0, 0.25, 0), "#5a3e2b"),
		_p("box", Vector3(0.43, 0.36, 0.02), Vector3(-0.22, 0.24, 0.255), "#6b4a32"),
		_p("box", Vector3(0.43, 0.36, 0.02), Vector3(0.22, 0.24, 0.255), "#6b4a32"),
		_p("box", Vector3(0.5, 0.08, 0.3), Vector3(0, 0.54, 0.02), "#2b2b30"),
		_p("box", Vector3(0.16, 0.012, 0.01), Vector3(-0.05, 0.55, 0.175), "#111111"),
		_p("box", Vector3(0.8, 0.55, 0.32), Vector3(0, 0.86, 0.0), "#23252c"),
		_p("box", Vector3(0.62, 0.42, 0.25), Vector3(0, 0.86, -0.21), "#1e2026"),
		_p("box", Vector3(0.7, 0.46, 0.012), Vector3(0, 0.86, 0.162), "#3a3c44"),
		_p("box", Vector3(0.6, 0.4, 0.02), Vector3(-0.04, 0.86, 0.165), "#2f3a48", {"screen": true}),
		_p("cyl", Vector3(0.04, 0.02, 0.04), Vector3(0.33, 0.95, 0.17), "#8a8a95", {"rot": Vector3(PI * 0.5, 0, 0)}),
		_p("cyl", Vector3(0.04, 0.02, 0.04), Vector3(0.33, 0.85, 0.17), "#8a8a95", {"rot": Vector3(PI * 0.5, 0, 0)}),
		_p("cyl", Vector3(0.012, 0.45, 0.012), Vector3(-0.12, 1.33, -0.05), "#aab0bb", {"rot": Vector3(0, 0, 0.45)}),
		_p("cyl", Vector3(0.012, 0.45, 0.012), Vector3(0.12, 1.33, -0.05), "#aab0bb", {"rot": Vector3(0, 0, -0.45)}),
	], [
		_a("guarda", "Guarda la TV", 120, {"divertimento": 0.8}, {"pose": "stand", "voice": "tv", "voice_rate": 0.3, "continuous": true, "tv_front": true}),
		_a("canale_notturno", "Guarda il canale notturno", 60, {"divertimento": 0.5, "comfort": 0.3}, {"pose": "stand", "voice": "tv", "voice_rate": 0.1, "continuous": true, "propaganda": true, "hook": true, "no_auto": true, "tv_front": true}),
	], [Vector2(0, 2), Vector2(-1, 2), Vector2(1, 2), Vector2(0, 3), Vector2(-1, 3), Vector2(1, 3)])

	_def("stereo", "Stereo", 280, "Elettronica", Vector2i(1, 1), [
		# mobiletto, impianto a moduli con piatto del giradischi, casse con i coni
		_p("box", Vector3(0.6, 0.42, 0.4), Vector3(0, 0.21, -0.1), "#4a3a2e"),
		_p("box", Vector3(0.5, 0.12, 0.34), Vector3(0, 0.48, -0.1), "#2b2b30"),
		_p("box", Vector3(0.5, 0.1, 0.34), Vector3(0, 0.59, -0.1), "#34343a"),
		_p("box", Vector3(0.3, 0.025, 0.006), Vector3(-0.05, 0.6, 0.072), "#7ad87a"),
		_p("cyl", Vector3(0.05, 0.02, 0.05), Vector3(0.17, 0.48, 0.075), "#aab0bb", {"rot": Vector3(PI * 0.5, 0, 0)}),
		_p("box", Vector3(0.5, 0.04, 0.34), Vector3(0, 0.66, -0.1), "#1e1e22"),
		_p("cyl", Vector3(0.28, 0.012, 0.28), Vector3(-0.05, 0.685, -0.1), "#111111"),
		_p("cyl", Vector3(0.08, 0.014, 0.08), Vector3(-0.05, 0.69, -0.1), "#c93a34"),
		_p("box", Vector3(0.02, 0.02, 0.18), Vector3(0.17, 0.7, -0.12), "#aab0bb", {"rot": Vector3(0, 0.4, 0)}),
		_p("box", Vector3(0.18, 0.55, 0.18), Vector3(-0.38, 0.7, -0.12), "#1e1e22"),
		_p("box", Vector3(0.18, 0.55, 0.18), Vector3(0.38, 0.7, -0.12), "#1e1e22"),
		_p("cyl", Vector3(0.12, 0.02, 0.12), Vector3(-0.38, 0.62, -0.025), "#3a3a40", {"rot": Vector3(PI * 0.5, 0, 0)}),
		_p("cyl", Vector3(0.06, 0.02, 0.06), Vector3(-0.38, 0.85, -0.025), "#3a3a40", {"rot": Vector3(PI * 0.5, 0, 0)}),
		_p("cyl", Vector3(0.12, 0.02, 0.12), Vector3(0.38, 0.62, -0.025), "#3a3a40", {"rot": Vector3(PI * 0.5, 0, 0)}),
		_p("cyl", Vector3(0.06, 0.02, 0.06), Vector3(0.38, 0.85, -0.025), "#3a3a40", {"rot": Vector3(PI * 0.5, 0, 0)}),
	], [
		_a("balla", "Balla", 45, {"divertimento": 1.1, "energia": -0.05}, {"pose": "dance", "voice": "dance"}),
		_a("radio", "Ascolta la radio", 60, {"divertimento": 0.6, "comfort": 0.2}, {"radio": true, "continuous": true}),
		_a("frequenza", "Sintonizza una frequenza vuota", 20, {"divertimento": 0.2}, {"special": "horror:alien_invasion:4"}),
	], [Vector2(0, 1), Vector2(1, 1), Vector2(-1, 1), Vector2(0, 2)])

	# scrivania (fila dietro) con la sua sedia (fila davanti): ci si siede per usarlo
	# il computer si appoggia su un tavolo o una scrivania, e serve una sedia davanti
	_def("computer", "Computer", 800, "Elettronica", Vector2i(1, 1), [
		_p("box", Vector3(0.2, 0.02, 0.15), Vector3(0, 0.01, -0.13), "#cfc9b8"),
		_p("box", Vector3(0.05, 0.14, 0.04), Vector3(0, 0.08, -0.15), "#cfc9b8"),
		_p("box", Vector3(0.52, 0.38, 0.06), Vector3(0, 0.33, -0.15), "#e9e4d6"),
		_p("box", Vector3(0.46, 0.31, 0.01), Vector3(0, 0.335, -0.117), "#2b3c55", {"screen": true}),
		_p("box", Vector3(0.44, 0.025, 0.14), Vector3(-0.02, 0.013, 0.3), "#dddddd"),
		_p("box", Vector3(0.4, 0.008, 0.1), Vector3(-0.02, 0.029, 0.3), "#bdbdb6"),
		_p("box", Vector3(0.05, 0.022, 0.08), Vector3(0.3, 0.011, 0.31), "#e2e2dc"),
		_p("box", Vector3(0.17, 0.4, 0.38), Vector3(0.355, 0.2, -0.1), "#d8d2c0"),
		_p("box", Vector3(0.03, 0.03, 0.01), Vector3(0.355, 0.32, 0.093), "#5a8a5a"),
		_p("box", Vector3(0.12, 0.012, 0.01), Vector3(0.355, 0.24, 0.093), "#8a857a"),
	], [
		_a("gioca", "Gioca al computer", 90, {"divertimento": 1.0}, _pc({"pose": "sit_game", "continuous": true, "hook": true, "incubo": true})),
		_a("deepweb", "Naviga nel deep web", 40, {"divertimento": 0.8, "energia": -0.35}, _pc({"special": "horror:hacker", "deepweb": true, "continuous": true, "skill": "logica", "skill_rate": 0.012})),
		_a("lavoro", "Cerca lavoro", 30, {}, _pc({"special": "job"})),
		_a("spesa_online", "Ordina la spesa online (§120)", 8, {}, _pc({"special": "order_food"})),
		_a("antivirus", "Installa un antivirus", 60, {}, _pc({"special": "antivirus", "requires_curse": "hacker", "curse_min": 1, "curse_max": 2, "skill": "logica", "skill_rate": 0.015})),
		_a("ripara_pc", "Ripara il computer", 60, {}, _pc({"special": "fix_pc", "skill": "manualita", "skill_rate": 0.02})),
		_a("traccia", "Traccia la connessione", 45, {}, _pc({"special": "trace", "skill": "logica", "skill_rate": 0.02})),
	], [Vector2(0, 1)], {"top": true, "top_kind": "table", "needs_chair": true})

	_def("scrivania", "Scrivania", 180, "Superfici", Vector2i(2, 1), [
		_p("box", Vector3(1.9, 0.05, 0.8), Vector3(0, 0.74, -0.02), "#c9a274"),
		_p("box", Vector3(0.06, 0.72, 0.74), Vector3(-0.9, 0.36, -0.02), "#a8834f"),
		_p("box", Vector3(0.06, 0.72, 0.74), Vector3(0.9, 0.36, -0.02), "#a8834f"),
		_p("box", Vector3(1.78, 0.42, 0.03), Vector3(0, 0.48, -0.36), "#a8834f"),
		# cassettiera appesa sotto il piano: guscio, cassetto vero e maniglia
		_p("box", Vector3(0.48, 0.2, 0.7), Vector3(0.62, 0.62, 0.0), "#a8834f"),
		_p("box", Vector3(0.4, 0.12, 0.62), Vector3(0.62, 0.63, 0.04), "#c9a274"),
		_p("box", Vector3(0.42, 0.14, 0.03), Vector3(0.62, 0.64, 0.37), "#b8925e"),
		_p("box", Vector3(0.1, 0.02, 0.02), Vector3(0.62, 0.64, 0.39), "#6a5236"),
	], [], [Vector2(-0.5, 1), Vector2(0.5, 1), Vector2(-1.5, 0), Vector2(1.5, 0)], {"decor": 0.3})

	_def("telefono", "Telefono", 80, "Elettronica", Vector2i(1, 1), [
		# tavolinetto
		_p("box", Vector3(0.46, 0.04, 0.4), Vector3(0, 0.72, -0.05), "#8a5a32"),
		_p("box", Vector3(0.42, 0.12, 0.36), Vector3(0, 0.64, -0.05), "#7a4e2a"),
		_p("box", Vector3(0.04, 0.6, 0.04), Vector3(-0.19, 0.3, -0.21), "#6a4222"),
		_p("box", Vector3(0.04, 0.6, 0.04), Vector3(0.19, 0.3, -0.21), "#6a4222"),
		_p("box", Vector3(0.04, 0.6, 0.04), Vector3(-0.19, 0.3, 0.11), "#6a4222"),
		_p("box", Vector3(0.04, 0.6, 0.04), Vector3(0.19, 0.3, 0.11), "#6a4222"),
		_p("box", Vector3(0.36, 0.02, 0.3), Vector3(0, 0.2, -0.05), "#7a4e2a"),
		# apparecchio: base inclinata, disco con i numeri, cornetta sulla forcella
		_p("box", Vector3(0.24, 0.07, 0.2), Vector3(0, 0.775, -0.05), "#b8302c"),
		_p("box", Vector3(0.22, 0.04, 0.12), Vector3(0, 0.82, -0.02), "#c93a34", {"rot": Vector3(0.35, 0, 0)}),
		_p("cyl", Vector3(0.11, 0.012, 0.11), Vector3(0, 0.843, 0.0), "#e8e4dc", {"rot": Vector3(0.35, 0, 0)}),
		_p("cyl", Vector3(0.03, 0.016, 0.03), Vector3(0, 0.85, 0.0), "#2a2a2a", {"rot": Vector3(0.35, 0, 0)}),
		_p("box", Vector3(0.05, 0.04, 0.04), Vector3(-0.09, 0.83, -0.11), "#9a2622"),
		_p("box", Vector3(0.05, 0.04, 0.04), Vector3(0.09, 0.83, -0.11), "#9a2622"),
		_p("box", Vector3(0.26, 0.035, 0.05), Vector3(0, 0.87, -0.11), "#c93a34", {"idle_only": true}),
		_p("box", Vector3(0.06, 0.05, 0.06), Vector3(-0.12, 0.86, -0.11), "#b8302c", {"idle_only": true}),
		_p("box", Vector3(0.06, 0.05, 0.06), Vector3(0.12, 0.86, -0.11), "#b8302c", {"idle_only": true}),
		# il filo arricciato che scende dal lato
		_p("cyl", Vector3(0.02, 0.12, 0.02), Vector3(0.13, 0.78, -0.02), "#2a2a2a", {"rot": Vector3(0, 0, 0.6)}),
	], [
		_a("chiama", "Chiama un amico", 30, {"sociale": 1.8, "divertimento": 0.2}, {"voice": "phone", "special": "call_friend", "pose": "phone", "prop": "cornetta"}),
		_a("ordina", "Ordina la spesa (§120)", 5, {}, {"voice": "phone", "special": "order_food", "pose": "phone", "prop": "cornetta"}),
		_a("pizza", "Ordina una pizza (§40)", 5, {}, {"voice": "phone", "special": "order_pizza", "pose": "phone", "prop": "cornetta"}),
		_a("domestica", "Donna delle pulizie", 5, {}, {"voice": "phone", "special": "maid", "pose": "phone", "prop": "cornetta"}),
		_a("giornale", "Consegna del giornale", 4, {}, {"voice": "phone", "special": "paper_toggle", "pose": "phone", "prop": "cornetta"}),
		_a("scherzo", "Chiama per scherzo", 10, {"divertimento": 0.6}, {"voice": "phone_unknown", "special": "prank_call", "pose": "phone", "prop": "cornetta"}),
		_a("polizia", "Chiama la polizia", 10, {}, {"voice": "phone", "special": "police", "pose": "phone", "prop": "cornetta"}),
		_a("pompieri", "Chiama i pompieri", 6, {}, {"voice": "phone", "special": "firefighters", "pose": "phone", "prop": "cornetta"}),
		_a("disinfestazione", "Chiama la disinfestazione (§300)", 10, {}, {"voice": "phone", "special": "pest_control", "pose": "phone", "prop": "cornetta"}),
		_a("idraulico", "Chiama l'idraulico (§250)", 10, {}, {"voice": "phone", "special": "plumber", "pose": "phone", "prop": "cornetta"}),
		_a("elettricista", "Chiama l'elettricista (§200)", 10, {}, {"voice": "phone", "special": "electrician", "pose": "phone", "prop": "cornetta"}),
		_a("informatico", "Chiama l'informatico (§180)", 10, {}, {"voice": "phone", "special": "it_guy", "pose": "phone", "prop": "cornetta"}),
		_a("medico", "Chiama il medico (§150)", 8, {}, {"voice": "phone", "special": "doctor", "pose": "phone", "prop": "cornetta"}),
		_a("giorno_libero", "Prendi un giorno libero", 6, {}, {"voice": "phone", "special": "day_off", "pose": "phone", "prop": "cornetta", "needs_job": true}),
		_a("malato", "Datti malato", 6, {}, {"voice": "phone", "special": "call_sick", "pose": "phone", "prop": "cornetta", "needs_job": true}),
		_a("licenziati", "Licenziati", 6, {}, {"voice": "phone", "special": "quit_job", "pose": "phone", "prop": "cornetta", "needs_job": true}),
	], front)

	_def("telescopio", "Telescopio", 650, "Elettronica", Vector2i(1, 1), [
		# treppiede (tre gambe aperte), testa con la manopola, tubo con anelli e paraluce,
		# cercatore, oculare, contrappeso
		_p("cyl", Vector3(0.035, 1.15, 0.035), Vector3(0, 0.55, 0.16), "#3b3b44", {"rot": Vector3(-0.28, 0, 0)}),
		_p("cyl", Vector3(0.035, 1.15, 0.035), Vector3(-0.14, 0.55, -0.08), "#3b3b44", {"rot": Vector3(0.14, 0, -0.24)}),
		_p("cyl", Vector3(0.035, 1.15, 0.035), Vector3(0.14, 0.55, -0.08), "#3b3b44", {"rot": Vector3(0.14, 0, 0.24)}),
		_p("cyl", Vector3(0.22, 0.02, 0.22), Vector3(0, 0.6, 0), "#2b2b30", {"top": 1.0}),
		_p("cyl", Vector3(0.1, 0.1, 0.1), Vector3(0, 1.13, 0), "#2b2b30"),
		_p("box", Vector3(0.08, 0.12, 0.1), Vector3(0, 1.22, 0), "#4a4a52"),
		_p("cyl", Vector3(0.02, 0.12, 0.02), Vector3(0.09, 1.2, 0), "#c8a440", {"rot": Vector3(0, 0, PI * 0.5)}),
		_p("cyl", Vector3(0.16, 0.95, 0.16), Vector3(0, 1.38, -0.05), "#e8e4dc", {"rot": Vector3(-1.05, 0, 0)}),
		_p("cyl", Vector3(0.19, 0.2, 0.19), Vector3(0, 1.6, -0.43), "#2b2b30", {"rot": Vector3(-1.05, 0, 0)}),
		_p("cyl", Vector3(0.175, 0.04, 0.175), Vector3(0, 1.43, -0.13), "#2b2b30", {"rot": Vector3(-1.05, 0, 0)}),
		_p("cyl", Vector3(0.175, 0.04, 0.175), Vector3(0, 1.26, 0.17), "#2b2b30", {"rot": Vector3(-1.05, 0, 0)}),
		_p("cyl", Vector3(0.04, 0.3, 0.04), Vector3(0.1, 1.48, -0.12), "#3b3b44", {"rot": Vector3(-1.05, 0, 0)}),
		_p("cyl", Vector3(0.045, 0.12, 0.045), Vector3(0, 1.2, 0.34), "#1e1e22", {"rot": Vector3(-0.3, 0, 0)}),
		_p("cyl", Vector3(0.012, 0.3, 0.012), Vector3(0, 1.05, -0.03), "#8a8a95", {"rot": Vector3(0.6, 0, 0)}),
		_p("cyl", Vector3(0.09, 0.09, 0.09), Vector3(0, 0.93, 0.08), "#6a6a72"),
	], [
		_a("stelle", "Guarda le stelle", 60, {"divertimento": 0.7}, {"pose": "telescope", "special": "horror:alien_invasion", "skill": "logica", "skill_rate": 0.012}),
		_a("rispondi", "Rispondi al segnale", 30, {}, {"pose": "telescope", "special": "answer_signal", "requires_curse": "alien_invasion", "curse_min": 4, "skill": "logica", "skill_rate": 0.01}),
	], around, {"decor": 1.0})

	# --- Decorazioni ---
	# --- costruiti al banco da lavoro (0.9.6), non in vendita ---
	var doll_acts := [
		_a("gioca_bambola", "Gioca con la bambola", 30, {"sociale": 0.8, "divertimento": 0.8}, {"voice": "chat", "voice_rate": 0.5, "hook": true}),
		_a("pettina", "Pettinala", 15, {"sociale": 0.4, "divertimento": 0.5, "comfort": 0.2}, {"hook": true}),
		_a("vendi_bambola", "Vendi la bambola", 5, {}, {"special": "sell_doll"}),
		_a("brucia_bambola", "Brucia la bambola", 15, {}, {"special": "burn_doll"}),
	]
	_def("bambola", "Bambola di porcellana", 60, "Decorazioni", Vector2i(1, 1), [
		_p("cyl", Vector3(0.24, 0.26, 0.24), Vector3(0, 0.13, 0), "#c97a8a", {"top": 0.45}),
		_p("box", Vector3(0.2, 0.04, 0.03), Vector3(0, 0.22, 0.06), "#f2efe8"),
		_p("sph", Vector3(0.15, 0.16, 0.15), Vector3(0, 0.33, 0), "#efe2d2"),
		_p("sph", Vector3(0.16, 0.1, 0.16), Vector3(0, 0.38, -0.01), "#6b4226"),
		_p("box", Vector3(0.025, 0.025, 0.01), Vector3(-0.03, 0.34, 0.07), "#3a6fb0"),
		_p("box", Vector3(0.025, 0.025, 0.01), Vector3(0.03, 0.34, 0.07), "#1a1a1a"),
		_p("cyl", Vector3(0.04, 0.16, 0.04), Vector3(-0.1, 0.19, 0.02), "#efe2d2", {"rot": Vector3(0, 0, 0.4)}),
		_p("cyl", Vector3(0.04, 0.16, 0.04), Vector3(0.1, 0.19, 0.02), "#efe2d2", {"rot": Vector3(0, 0, -0.4)}),
	], doll_acts, around, {"decor": 0.5, "unbuyable": true})
	# il bambolotto: abito da marinaretto, testa di porcellana crepata, capelli dipinti
	_def("bambolotto", "Bambolotto da marinaio", 60, "Decorazioni", Vector2i(1, 1), [
		_p("box", Vector3(0.07, 0.14, 0.07), Vector3(-0.05, 0.07, 0), "#e8e4dc"),
		_p("box", Vector3(0.07, 0.14, 0.07), Vector3(0.05, 0.07, 0), "#e8e4dc"),
		_p("box", Vector3(0.2, 0.18, 0.12), Vector3(0, 0.23, 0), "#1f2a48"),
		_p("box", Vector3(0.22, 0.05, 0.13), Vector3(0, 0.31, -0.005), "#f2efe8"),
		_p("sph", Vector3(0.17, 0.18, 0.17), Vector3(0, 0.42, 0), "#e6dccb"),
		_p("sph", Vector3(0.175, 0.08, 0.175), Vector3(0, 0.47, -0.01), "#3a2a1a"),
		_p("box", Vector3(0.035, 0.03, 0.01), Vector3(-0.035, 0.43, 0.082), "#111111"),
		_p("box", Vector3(0.035, 0.03, 0.01), Vector3(0.035, 0.43, 0.082), "#111111"),
		_p("box", Vector3(0.005, 0.07, 0.005), Vector3(0.02, 0.4, 0.085), "#5a4a3a", {"rot": Vector3(0, 0, 0.5)}),
		_p("box", Vector3(0.05, 0.14, 0.05), Vector3(-0.13, 0.22, 0), "#1f2a48"),
		_p("box", Vector3(0.05, 0.14, 0.05), Vector3(0.13, 0.22, 0), "#1f2a48"),
	], doll_acts, around, {"decor": 0.5, "unbuyable": true})
	_def("giocattolo", "Cavallino di legno", 40, "Decorazioni", Vector2i(1, 1), [
		_p("box", Vector3(0.36, 0.03, 0.1), Vector3(0, 0.03, 0), "#8a5a32"),
		_p("box", Vector3(0.24, 0.12, 0.1), Vector3(0, 0.2, 0), "#c99a5a"),
		_p("box", Vector3(0.08, 0.16, 0.08), Vector3(0.13, 0.32, 0), "#c99a5a", {"rot": Vector3(0, 0, -0.3)}),
		_p("box", Vector3(0.03, 0.1, 0.03), Vector3(-0.09, 0.09, 0), "#8a5a32"),
		_p("box", Vector3(0.03, 0.1, 0.03), Vector3(0.09, 0.09, 0), "#8a5a32"),
	], [_a("gioca_cavallino", "Gioca col cavallino", 20, {"divertimento": 0.7})], around, {"decor": 0.8, "unbuyable": true})
	_def("casetta_uccelli", "Casetta per uccelli", 50, "Decorazioni", Vector2i(1, 1), [
		_p("cyl", Vector3(0.06, 1.2, 0.06), Vector3(0, 0.6, 0), "#6a4a2a"),
		_p("box", Vector3(0.3, 0.26, 0.26), Vector3(0, 1.32, 0), "#d9b37a"),
		_p("box", Vector3(0.36, 0.03, 0.32), Vector3(-0.08, 1.5, 0), "#a33a2a", {"rot": Vector3(0, 0, 0.5)}),
		_p("box", Vector3(0.36, 0.03, 0.32), Vector3(0.08, 1.5, 0), "#a33a2a", {"rot": Vector3(0, 0, -0.5)}),
		_p("cyl", Vector3(0.08, 0.01, 0.08), Vector3(0, 1.34, 0.131), "#2a1a10", {"rot": Vector3(PI * 0.5, 0, 0)}),
	], [], around, {"decor": 1.2, "unbuyable": true})

	_def("pianta", "Pianta in vaso", 60, "Decorazioni", Vector2i(1, 1), [
		_p("cyl", Vector3(0.35, 0.35, 0.35), Vector3(0, 0.17, 0), "#c4673a"),
		_p("cyl", Vector3(0.3, 0.02, 0.3), Vector3(0, 0.35, 0), "#4a3020"),
		_p("sph", Vector3(0.6, 0.6, 0.6), Vector3(0, 0.72, 0), "#3f9b3a"),
		_p("sph", Vector3(0.4, 0.4, 0.4), Vector3(0.12, 0.98, 0.05), "#4fb046"),
		_p("sph", Vector3(0.35, 0.35, 0.35), Vector3(-0.1, 1.08, -0.08), "#5cc552"),
	], [
		_a("annaffia", "Annaffia", 5, {}),
	], around, {"decor": 2.0})

	_def("foto_famiglia", "Foto di famiglia", 30, "Decorazioni", Vector2i(1, 1), [
		_p("box", Vector3(0.7, 0.56, 0.04), Vector3(0, 1.45, -0.41), "#3a2416"),
		_p("box", Vector3(0.62, 0.48, 0.01), Vector3(0, 1.45, -0.388), "#efe9dc"),
		_p("box", Vector3(0.54, 0.4, 0.01), Vector3(0, 1.45, -0.382), "#ffffff", {"photo": true}),
		_p("box", Vector3(0.54, 0.4, 0.004), Vector3(0, 1.45, -0.376), "#d8e8f4", {"glass": true}),
	], [
		_a("guarda_foto", "Guarda la foto di famiglia", 8, {"sociale": 0.4, "comfort": 0.2}, {"special": "family_photo"}),
	], [Vector2(0, 0)], {"decor": 1.5, "wall": true})

	_def("bara", "Bara", 0, "Decorazioni", Vector2i(1, 2), [
		_p("box", Vector3(0.66, 0.42, 1.85), Vector3(0, 0.21, 0), "#3a2216"),
		_p("box", Vector3(0.7, 0.08, 1.9), Vector3(0, 0.46, 0), "#4a2c1c"),
		_p("box", Vector3(0.06, 0.02, 0.5), Vector3(0, 0.51, -0.3), "#b89a5a"),
		_p("box", Vector3(0.3, 0.02, 0.06), Vector3(0, 0.51, -0.4), "#b89a5a"),
	], [], around, {"unbuyable": true})

	_def("scultura", "Scultura moderna", 400, "Decorazioni", Vector2i(1, 1), [
		_p("box", Vector3(0.5, 0.8, 0.5), Vector3(0, 0.4, 0), "#e8e4dc"),
		_p("sph", Vector3(0.4, 0.4, 0.4), Vector3(0, 1.0, 0), "#d9a441"),
		_p("cyl", Vector3(0.12, 0.5, 0.12), Vector3(0.12, 1.35, 0), "#3f7fd9"),
	], [], around, {"decor": 4.0})

	_def("specchio", "Specchio da terra", 150, "Decorazioni", Vector2i(1, 1), [
		_p("box", Vector3(0.7, 1.8, 0.06), Vector3(0, 0.95, -0.35), "#6e4428"),
		_p("box", Vector3(0.6, 1.65, 0.02), Vector3(0, 0.95, -0.31), "#cfe6ff", {"mirror": true}),
		_p("box", Vector3(0.5, 0.05, 0.3), Vector3(0, 0.03, -0.25), "#6e4428"),
	], [
		_a("guardati", "Guardati allo specchio", 6, {"comfort": 0.4}, {"special": "horror:doppelganger"}),
		_a("parla", "Esercitati a parlare", 30, {"divertimento": 0.15}, {"skill": "carisma", "skill_rate": 0.022, "voice": "chat", "voice_rate": 0.6}),
		_a("parla_specchio", "Parla con il tuo riflesso", 60, {"sociale": 0.9, "divertimento": 0.1}, {"voice": "chat", "voice_rate": 0.8, "mirror_talk": true, "special": "mirror"}),
	], front, {"decor": 1.0})

	_def("medicinali", "Armadietto dei medicinali", 220, "Bagno", Vector2i(1, 1), [
		_p("box", Vector3(0.55, 0.7, 0.18), Vector3(0, 1.45, -0.34), "#e8e4dc"),
		_p("box", Vector3(0.5, 0.64, 0.02), Vector3(0, 1.45, -0.245), "#f4f2ec", {"door_swing": true}),
		_p("box", Vector3(0.2, 0.06, 0.02), Vector3(0, 1.5, -0.23), "#c92f2f"),
		_p("box", Vector3(0.06, 0.2, 0.02), Vector3(0, 1.5, -0.23), "#c92f2f"),
		_p("box", Vector3(0.03, 0.08, 0.03), Vector3(0.2, 1.4, -0.225), "#8d98a3"),
	], [
		_a("medicine", "Prendi i medicinali", 6, {}, {"special": "medicine", "pose": "use"}),
	], [Vector2(0, 0)], {"wall": true})

	# --- Hobby: oggetti che allenano le abilità ---
	# tavolino da scacchi: piede a colonna con la base, piano intarsiato, scacchiera 8x8 con
	# la cornice e i pezzi veri (che si muovono durante la partita). Si gioca in due, uno
	# per lato: seduti se c'è una sedia rivolta verso il tavolino, altrimenti in piedi.
	var chess := [
		_p("cyl", Vector3(0.42, 0.04, 0.42), Vector3(0, 0.02, 0), "#3e2616"),
		_p("cyl", Vector3(0.12, 0.62, 0.12), Vector3(0, 0.35, 0), "#5a3a22", {"top": 0.75}),
		_p("cyl", Vector3(0.2, 0.06, 0.2), Vector3(0, 0.66, 0), "#4a2e1a"),
		_p("box", Vector3(0.72, 0.05, 0.72), Vector3(0, 0.715, 0), "#7a4f2c"),
		_p("box", Vector3(0.56, 0.012, 0.56), Vector3(0, 0.745, 0), "#4a2e1a"),
	]
	for i in 8:
		for j in 8:
			if (i + j) % 2 == 0:
				chess.append(_p("box", Vector3(0.0625, 0.01, 0.0625), Vector3(-0.21875 + i * 0.0625, 0.752, -0.21875 + j * 0.0625), "#efe4c8"))
			else:
				chess.append(_p("box", Vector3(0.0625, 0.01, 0.0625), Vector3(-0.21875 + i * 0.0625, 0.752, -0.21875 + j * 0.0625), "#5a3a22"))
	for side in [-1, 1]:
		var col: String = "#f4efe2" if side > 0 else "#24201c"
		var row_p: float = side * 0.15625        # i pedoni
		var row_b: float = side * 0.21875        # i pezzi grossi
		for i in 8:
			chess.append(_p("cyl", Vector3(0.028, 0.045, 0.028), Vector3(-0.21875 + i * 0.0625, 0.78, row_p), col, {"chess": side, "top": 0.6}))
		var big := [Vector3(0.036, 0.06, 0.036), Vector3(0.034, 0.065, 0.034), Vector3(0.034, 0.07, 0.034), Vector3(0.038, 0.085, 0.038), Vector3(0.038, 0.095, 0.038), Vector3(0.034, 0.07, 0.034), Vector3(0.034, 0.065, 0.034), Vector3(0.036, 0.06, 0.036)]
		for i in 8:
			var sz: Vector3 = big[i]
			chess.append(_p("cyl", sz, Vector3(-0.21875 + i * 0.0625, 0.757 + sz.y * 0.5, row_b), col, {"chess": side, "top": 0.55}))
	# un paio di pezzi già mangiati sul bordo e l'orologio da partita
	chess.append(_p("cyl", Vector3(0.028, 0.045, 0.028), Vector3(0.31, 0.765, 0.2), "#24201c"))
	chess.append(_p("cyl", Vector3(0.028, 0.045, 0.028), Vector3(-0.31, 0.765, -0.2), "#f4efe2"))
	chess.append(_p("box", Vector3(0.14, 0.06, 0.06), Vector3(0.3, 0.77, 0.0), "#5a3a22"))
	chess.append(_p("cyl", Vector3(0.035, 0.01, 0.035), Vector3(0.27, 0.778, 0.031), "#f2efe8", {"rot": Vector3(PI * 0.5, 0, 0)}))
	chess.append(_p("cyl", Vector3(0.035, 0.01, 0.035), Vector3(0.33, 0.778, 0.031), "#f2efe8", {"rot": Vector3(PI * 0.5, 0, 0)}))
	_def("scacchiera", "Tavolino da scacchi", 320, "Hobby", Vector2i(1, 1), chess, [
		_a("scacchi", "Gioca a scacchi", 60, {"divertimento": 0.7}, {"skill": "logica", "skill_rate": 0.022, "continuous": true, "hook": true, "use": "on", "pose": "sit", "seat": 0.47, "chess": true}),
	], around, {"decor": 0.6, "seats": [Vector3(0, 0, 0.85), Vector3(0, 0, -0.85)], "seat_yaw": [PI, 0.0]})

	_def("panca_pesi", "Panca per pesi", 380, "Hobby", Vector2i(1, 2), [
		_p("box", Vector3(0.35, 0.08, 1.4), Vector3(0, 0.45, 0), "#2b2b30"),
		_p("box", Vector3(0.08, 0.42, 0.08), Vector3(0, 0.21, -0.55), "#8d98a3"),
		_p("box", Vector3(0.08, 0.42, 0.08), Vector3(0, 0.21, 0.55), "#8d98a3"),
		_p("box", Vector3(0.06, 1.0, 0.06), Vector3(-0.4, 0.5, -0.5), "#8d98a3"),
		_p("box", Vector3(0.06, 1.0, 0.06), Vector3(0.4, 0.5, -0.5), "#8d98a3"),
		_p("cyl", Vector3(0.04, 1.2, 0.04), Vector3(0, 1.0, -0.5), "#c9c9cf", {"rot": Vector3(0, 0, PI * 0.5), "idle_only": true}),
		_p("cyl", Vector3(0.3, 0.07, 0.3), Vector3(-0.5, 1.0, -0.5), "#1e1e22", {"rot": Vector3(0, 0, PI * 0.5), "idle_only": true}),
		_p("cyl", Vector3(0.3, 0.07, 0.3), Vector3(0.5, 1.0, -0.5), "#1e1e22", {"rot": Vector3(0, 0, PI * 0.5), "idle_only": true}),
	], [
		# sdraiato sulla panca, alza e abbassa il bilanciere: lungo e faticoso
		_a("pesi", "Allenati coi pesi", 120, {"divertimento": 0.08, "igiene": -0.25, "energia": -0.2, "fame": -0.1, "comfort": -0.12},
			{"use": "on", "pose": "bench", "lie_h": 0.49, "use_pos": Vector3(0, 0, 0.2), "prop": "bilanciere", "skill": "fisico", "skill_rate": 0.02,
			"score_fx": {"divertimento": 0.3}, "min_need": {"energia": 45.0}}),
	], [Vector2(1, 0), Vector2(-1, 0), Vector2(1, 1), Vector2(-1, 1)])

	_def("cavalletto", "Cavalletto da pittore", 350, "Hobby", Vector2i(1, 1), [
		# due gambe anteriori che convergono in alto, una posteriore inclinata
		# gambe davanti appena inclinate all'indietro (come la tela), quella dietro corta:
		# resta dentro la sua cella e non entra nel muro
		_p("box", Vector3(0.045, 1.85, 0.045), Vector3(-0.17, 0.9, 0.04), "#9a6a3e", {"rot": Vector3(-0.1, 0, -0.12)}),
		_p("box", Vector3(0.045, 1.85, 0.045), Vector3(0.17, 0.9, 0.04), "#9a6a3e", {"rot": Vector3(-0.1, 0, 0.12)}),
		_p("box", Vector3(0.04, 1.7, 0.04), Vector3(0, 0.82, -0.25), "#8a5a32", {"rot": Vector3(0.22, 0, 0)}),
		_p("box", Vector3(0.42, 0.035, 0.035), Vector3(0, 0.42, 0.06), "#8a5a32"),
		# mensola che regge la tela
		_p("box", Vector3(0.66, 0.035, 0.13), Vector3(0, 0.84, 0.11), "#a8784a"),
		_p("box", Vector3(0.66, 0.05, 0.02), Vector3(0, 0.87, 0.17), "#a8784a"),
		# telaio e tela (la tela mostra il quadro mentre si dipinge)
		_p("box", Vector3(0.64, 0.5, 0.03), Vector3(0, 1.12, 0.07), "#d9cdb0", {"rot": Vector3(-0.1, 0, 0)}),
		_p("box", Vector3(0.6, 0.46, 0.01), Vector3(0, 1.12, 0.088), "#f0ece0", {"rot": Vector3(-0.1, 0, 0), "canvas": true}),
		_p("box", Vector3(0.12, 0.06, 0.08), Vector3(0, 1.39, 0.05), "#8a5a32"),
		# tavolozza e barattolo dei pennelli sulla mensola
		_p("cyl", Vector3(0.2, 0.012, 0.2), Vector3(0.22, 0.865, 0.12), "#c9a274"),
		_p("cyl", Vector3(0.035, 0.014, 0.035), Vector3(0.18, 0.874, 0.09), "#c92f2f"),
		_p("cyl", Vector3(0.035, 0.014, 0.035), Vector3(0.24, 0.874, 0.09), "#2f6fc9"),
		_p("cyl", Vector3(0.035, 0.014, 0.035), Vector3(0.27, 0.874, 0.14), "#e8c22a"),
		_p("cyl", Vector3(0.06, 0.1, 0.06), Vector3(-0.24, 0.91, 0.11), "#6c7a86"),
		_p("box", Vector3(0.01, 0.16, 0.01), Vector3(-0.25, 0.99, 0.11), "#3a2a22", {"rot": Vector3(0, 0, 0.15)}),
		_p("box", Vector3(0.01, 0.16, 0.01), Vector3(-0.23, 0.99, 0.1), "#3a2a22", {"rot": Vector3(0, 0, -0.1)}),
	], [
		_a("dipingi", "Dipingi", 240, {"divertimento": 0.45}, {"skill": "creativita", "skill_rate": 0.02, "paint": true, "continuous": true}),
	], front, {"decor": 1.0})

	_def("banco_lavoro", "Banco da lavoro", 420, "Hobby", Vector2i(2, 1), [
		_p("box", Vector3(1.8, 0.08, 0.7), Vector3(0, 0.88, -0.1), "#9a6b3c"),
		_p("box", Vector3(0.08, 0.86, 0.6), Vector3(-0.82, 0.43, -0.1), "#7a4f2c"),
		_p("box", Vector3(0.08, 0.86, 0.6), Vector3(0.82, 0.43, -0.1), "#7a4f2c"),
		_p("box", Vector3(1.7, 0.04, 0.55), Vector3(0, 0.3, -0.1), "#7a4f2c"),
		_p("box", Vector3(1.8, 0.7, 0.04), Vector3(0, 1.3, -0.44), "#c9a274"),
		_p("box", Vector3(0.05, 0.3, 0.03), Vector3(-0.5, 1.35, -0.4), "#555555"),
		_p("box", Vector3(0.22, 0.05, 0.03), Vector3(-0.5, 1.48, -0.4), "#8d98a3"),
		_p("box", Vector3(0.3, 0.12, 0.18), Vector3(0.4, 0.98, -0.1), "#c9302c"),
		_p("cyl", Vector3(0.12, 0.12, 0.12), Vector3(-0.2, 0.98, 0.0), "#e8c22a"),
	], [
		_a("ripara", "Aggiusta vecchi oggetti", 60, {"divertimento": 0.3}, {"skill": "manualita", "skill_rate": 0.02, "special": "repair"}),
		_a("costruisci", "Costruisci qualcosa", 150, {"divertimento": 0.4}, {"skill": "manualita", "skill_rate": 0.025, "special": "build_random"}),
	], [Vector2(-0.5, 1), Vector2(0.5, 1)])

	_def("pianoforte", "Pianoforte verticale", 1200, "Hobby", Vector2i(2, 1), [
		# cassa, coperchio, leggio con lo spartito, tastiera bianca e nera, gambe e pedali, panchetta
		_p("box", Vector3(1.5, 1.25, 0.5), Vector3(0, 0.63, -0.22), "#1e1a18"),
		_p("box", Vector3(1.54, 0.04, 0.54), Vector3(0, 1.27, -0.22), "#2a2420"),
		_p("box", Vector3(1.36, 0.3, 0.04), Vector3(0, 1.0, 0.04), "#2a2420"),
		_p("box", Vector3(0.36, 0.24, 0.01), Vector3(0, 1.02, 0.065), "#f2efe8", {"rot": Vector3(-0.15, 0, 0)}),
		_p("box", Vector3(1.32, 0.06, 0.25), Vector3(0, 0.75, 0.15), "#1e1a18"),
		_p("box", Vector3(1.22, 0.025, 0.17), Vector3(0, 0.79, 0.16), "#f2efe8"),
		_p("box", Vector3(0.02, 0.022, 0.1), Vector3(-0.5, 0.81, 0.11), "#111111"),
		_p("box", Vector3(0.02, 0.022, 0.1), Vector3(-0.42, 0.81, 0.11), "#111111"),
		_p("box", Vector3(0.02, 0.022, 0.1), Vector3(-0.28, 0.81, 0.11), "#111111"),
		_p("box", Vector3(0.02, 0.022, 0.1), Vector3(-0.2, 0.81, 0.11), "#111111"),
		_p("box", Vector3(0.02, 0.022, 0.1), Vector3(-0.12, 0.81, 0.11), "#111111"),
		_p("box", Vector3(0.02, 0.022, 0.1), Vector3(0.02, 0.81, 0.11), "#111111"),
		_p("box", Vector3(0.02, 0.022, 0.1), Vector3(0.1, 0.81, 0.11), "#111111"),
		_p("box", Vector3(0.02, 0.022, 0.1), Vector3(0.24, 0.81, 0.11), "#111111"),
		_p("box", Vector3(0.02, 0.022, 0.1), Vector3(0.32, 0.81, 0.11), "#111111"),
		_p("box", Vector3(0.02, 0.022, 0.1), Vector3(0.4, 0.81, 0.11), "#111111"),
		_p("box", Vector3(0.06, 0.7, 0.06), Vector3(-0.66, 0.35, 0.18), "#1e1a18"),
		_p("box", Vector3(0.06, 0.7, 0.06), Vector3(0.66, 0.35, 0.18), "#1e1a18"),
		_p("box", Vector3(0.04, 0.02, 0.1), Vector3(-0.08, 0.05, 0.08), "#c8a440"),
		_p("box", Vector3(0.04, 0.02, 0.1), Vector3(0.08, 0.05, 0.08), "#c8a440"),
		_p("box", Vector3(0.6, 0.08, 0.35), Vector3(0, 0.45, 0.6), "#3a2a22"),
		_p("box", Vector3(0.56, 0.04, 0.31), Vector3(0, 0.5, 0.6), "#6a2a2a"),
		_p("box", Vector3(0.05, 0.42, 0.05), Vector3(-0.25, 0.21, 0.47), "#3a2a22"),
		_p("box", Vector3(0.05, 0.42, 0.05), Vector3(0.25, 0.21, 0.47), "#3a2a22"),
		_p("box", Vector3(0.05, 0.42, 0.05), Vector3(-0.25, 0.21, 0.73), "#3a2a22"),
		_p("box", Vector3(0.05, 0.42, 0.05), Vector3(0.25, 0.21, 0.73), "#3a2a22"),
	], [
		_a("suona", "Suona musica classica", 45, {"divertimento": 1.0, "comfort": 0.2}, _piano_ad("classica")),
		_a("suona_jazz", "Suona jazz", 45, {"divertimento": 1.1, "comfort": 0.1}, _piano_ad("jazz")),
		_a("suona_pop", "Suona pop", 45, {"divertimento": 1.1, "comfort": 0.15}, _piano_ad("pop")),
		_a("suona_moderna", "Suona musica moderna", 45, {"divertimento": 0.9, "comfort": 0.1}, _piano_ad("moderna")),
		_a("suona_antica", "Suona musica antica", 45, {"divertimento": 0.9, "comfort": 0.25}, _piano_ad("antica").merged({"no_auto": true, "hook": true}, true)),
		_a("smonta_piano", "Smonta il pianoforte", 90, {}, {"special": "dismantle_piano", "requires_curse": "pianoforte", "skill": "manualita", "skill_rate": 0.02}),
		_a("brucia_piano", "Brucia il pianoforte", 20, {}, {"special": "burn_piano", "requires_curse": "pianoforte"}),
	], [Vector2(0, 1)], {"decor": 2.5})

	_def("barbecue", "Barbecue da giardino", 380, "Cucina", Vector2i(1, 1), [
		# barbecue a carbonella a bollitore: tre gambe con le ruote, ripiano in basso coi sacchi
		# di carbone, braciere sferico, griglia con salsicce, coperchio incernierato, manici,
		# termometro, ripiani laterali con gli attrezzi
		_p("cyl", Vector3(0.04, 0.78, 0.04), Vector3(-0.26, 0.39, -0.15), "#2b2b30", {"rot": Vector3(0.1, 0, 0.18)}),
		_p("cyl", Vector3(0.04, 0.78, 0.04), Vector3(0.26, 0.39, -0.15), "#2b2b30", {"rot": Vector3(0.1, 0, -0.18)}),
		_p("cyl", Vector3(0.04, 0.78, 0.04), Vector3(0, 0.39, 0.28), "#2b2b30", {"rot": Vector3(-0.2, 0, 0)}),
		_p("cyl", Vector3(0.14, 0.05, 0.14), Vector3(-0.33, 0.07, -0.2), "#1a1a1e", {"rot": Vector3(0, 0, PI * 0.5)}),
		_p("cyl", Vector3(0.14, 0.05, 0.14), Vector3(0.33, 0.07, -0.2), "#1a1a1e", {"rot": Vector3(0, 0, PI * 0.5)}),
		_p("cyl", Vector3(0.06, 0.06, 0.06), Vector3(0, 0.03, 0.34), "#2b2b30"),
		_p("cyl", Vector3(0.6, 0.02, 0.6), Vector3(0, 0.28, -0.02), "#5a5a60"),
		_p("box", Vector3(0.24, 0.16, 0.12), Vector3(-0.08, 0.37, -0.05), "#8a6a3a", {"rot": Vector3(0, 0.3, 0)}),
		_p("box", Vector3(0.22, 0.12, 0.1), Vector3(0.14, 0.35, 0.02), "#a8824a", {"rot": Vector3(0, -0.2, 0)}),
		_p("sph", Vector3(0.62, 0.4, 0.62), Vector3(0, 0.82, 0), "#1e1e22"),
		_p("cyl", Vector3(0.63, 0.04, 0.63), Vector3(0, 0.9, 0), "#2b2b30"),
		_p("cyl", Vector3(0.56, 0.015, 0.56), Vector3(0, 0.93, 0), "#3a3a40"),
		_p("cyl", Vector3(0.5, 0.02, 0.5), Vector3(0, 0.945, 0), "#8d98a3", {"inner": 0.9}),
		_p("sph", Vector3(0.48, 0.06, 0.48), Vector3(0, 0.915, 0), "#c8481e", {"glow": true}),
		_p("cyl", Vector3(0.035, 0.2, 0.035), Vector3(-0.1, 0.965, 0.05), "#8a3a22", {"rot": Vector3(0, 0, PI * 0.5)}),
		_p("cyl", Vector3(0.035, 0.2, 0.035), Vector3(0.1, 0.965, -0.05), "#8a3a22", {"rot": Vector3(0, 0, PI * 0.5)}),
		_p("cyl", Vector3(0.035, 0.2, 0.035), Vector3(0.0, 0.965, 0.14), "#9a4a2a", {"rot": Vector3(0, 0, PI * 0.5)}),
		# coperchio aperto, appoggiato indietro sulla cerniera del bordo
		_p("cyl", Vector3(0.62, 0.22, 0.62), Vector3(0, 1.205, -0.473), "#1e1e22", {"top": 0.55, "rot": Vector3(-1.75, 0, 0)}),
		_p("cyl", Vector3(0.36, 0.02, 0.36), Vector3(0, 1.32, -0.53), "#2b2b30", {"rot": Vector3(-1.75, 0, 0)}),
		_p("box", Vector3(0.16, 0.03, 0.04), Vector3(0, 1.182, -0.62), "#c8ccd4", {"rot": Vector3(-1.75, 0, 0)}),
		_p("box", Vector3(0.22, 0.03, 0.03), Vector3(-0.42, 0.9, 0), "#5a3a22"),
		_p("box", Vector3(0.22, 0.03, 0.03), Vector3(0.42, 0.9, 0), "#5a3a22"),
		_p("box", Vector3(0.18, 0.025, 0.34), Vector3(-0.43, 0.86, 0.0), "#8a5a32"),
		_p("box", Vector3(0.18, 0.025, 0.34), Vector3(0.43, 0.86, 0.0), "#8a5a32"),
		_p("box", Vector3(0.02, 0.3, 0.02), Vector3(0.38, 0.76, -0.14), "#c8ccd4"),
		_p("box", Vector3(0.06, 0.01, 0.08), Vector3(0.38, 0.6, -0.14), "#c8ccd4"),
		_p("box", Vector3(0.02, 0.28, 0.02), Vector3(0.46, 0.77, -0.14), "#c8ccd4"),
		_p("box", Vector3(0.04, 0.01, 0.06), Vector3(0.46, 0.62, -0.14), "#c8ccd4"),
	], [
		_a("griglia", "Fai una grigliata", 40, {"divertimento": 0.35, "sociale": 0.1}, {"pose": "cook", "prop": "mestolo", "special": "meal", "expand": "meal", "chain": "griglia", "meal": 2.2, "score_fx": {"fame": 2.1}, "skill": "cucina", "skill_rate": 0.012}),
	], [Vector2(0, 1), Vector2(1, 0), Vector2(-1, 0)])

	_def("acquario", "Acquario", 520, "Decorazioni", Vector2i(1, 1), [
		_p("box", Vector3(0.8, 0.7, 0.45), Vector3(0, 0.35, -0.1), "#3a2a22"),
		_p("box", Vector3(0.8, 0.5, 0.45), Vector3(0, 0.95, -0.1), "#7fc8e8", {"glass": true}),
		_p("box", Vector3(0.1, 0.06, 0.02), Vector3(-0.15, 1.0, 0.0), "#ff8a2a", {"fish": true}),
		_p("box", Vector3(0.08, 0.05, 0.02), Vector3(0.18, 0.85, -0.15), "#e8c22a", {"fish": true}),
		_p("box", Vector3(0.82, 0.05, 0.47), Vector3(0, 1.22, -0.1), "#2b2b30"),
	], [
		_a("pesci", "Guarda i pesci", 20, {"divertimento": 0.5, "comfort": 0.3}, {"continuous": true}),
		_a("nutri", "Dai da mangiare ai pesci", 4, {"divertimento": 0.2}, {"feed_fish": true}),
		_a("compra_pesci", "Compra pesci nuovi (§60)", 10, {}, {"special": "buy_fish"}),
	], front, {"decor": 3.0})

	_def("pendolo", "Orologio a pendolo", 600, "Decorazioni", Vector2i(1, 1), [
		# zoccolo, cassa col vetro e il pendolo DENTRO, pesi con le catenelle, testa col
		# quadrante, lunetta d'ottone e cimasa con i pinnacoli
		_p("box", Vector3(0.58, 0.16, 0.42), Vector3(0, 0.08, -0.21), "#3e2616"),
		_p("box", Vector3(0.5, 0.06, 0.36), Vector3(0, 0.19, -0.22), "#5a3a22"),
		_p("box", Vector3(0.46, 1.12, 0.03), Vector3(0, 0.78, -0.395), "#4a2e1a"),
		_p("box", Vector3(0.04, 1.12, 0.32), Vector3(-0.21, 0.78, -0.24), "#5a3a22"),
		_p("box", Vector3(0.04, 1.12, 0.32), Vector3(0.21, 0.78, -0.24), "#5a3a22"),
		_p("box", Vector3(0.38, 1.08, 0.01), Vector3(0, 0.78, -0.375), "#2a1a12"),
		_p("box", Vector3(0.08, 1.12, 0.03), Vector3(-0.19, 0.78, -0.08), "#6b4528"),
		_p("box", Vector3(0.08, 1.12, 0.03), Vector3(0.19, 0.78, -0.08), "#6b4528"),
		_p("box", Vector3(0.46, 0.1, 0.03), Vector3(0, 0.27, -0.08), "#6b4528"),
		_p("box", Vector3(0.46, 0.1, 0.03), Vector3(0, 1.29, -0.08), "#6b4528"),
		_p("box", Vector3(0.3, 0.92, 0.01), Vector3(0, 0.78, -0.075), "#d8ecf4", {"glass": true}),
		_p("box", Vector3(0.015, 0.62, 0.01), Vector3(0, 0.94, -0.2), "#b08a3a", {"swing": Vector3(0, 1.25, -0.2)}),
		_p("cyl", Vector3(0.14, 0.02, 0.14), Vector3(0, 0.62, -0.2), "#d9a441", {"rot": Vector3(PI * 0.5, 0, 0), "swing": Vector3(0, 1.25, -0.2)}),
		_p("cyl", Vector3(0.005, 0.3, 0.005), Vector3(-0.1, 1.1, -0.29), "#b08a3a"),
		_p("cyl", Vector3(0.005, 0.42, 0.005), Vector3(0.1, 1.04, -0.29), "#b08a3a"),
		_p("cyl", Vector3(0.05, 0.2, 0.05), Vector3(-0.1, 0.86, -0.29), "#c9a441"),
		_p("cyl", Vector3(0.05, 0.2, 0.05), Vector3(0.1, 0.74, -0.29), "#c9a441"),
		_p("box", Vector3(0.54, 0.46, 0.38), Vector3(0, 1.57, -0.22), "#5a3a22"),
		_p("cyl", Vector3(0.38, 0.03, 0.38), Vector3(0, 1.57, -0.025), "#c9a441", {"rot": Vector3(PI * 0.5, 0, 0)}),
		_p("cyl", Vector3(0.33, 0.03, 0.33), Vector3(0, 1.57, -0.018), "#f2efe8", {"rot": Vector3(PI * 0.5, 0, 0)}),
		_p("box", Vector3(0.012, 0.12, 0.01), Vector3(0, 1.61, 0.0), "#1a1010"),
		_p("box", Vector3(0.08, 0.012, 0.01), Vector3(0.035, 1.57, 0.0), "#1a1010"),
		_p("sph", Vector3(0.02, 0.02, 0.02), Vector3(0, 1.57, 0.004), "#c9a441"),
		_p("box", Vector3(0.62, 0.06, 0.44), Vector3(0, 1.83, -0.22), "#3e2616"),
		_p("box", Vector3(0.5, 0.12, 0.05), Vector3(0, 1.92, -0.04), "#5a3a22", {"rot": Vector3(0, 0, 0)}),
		_p("sph", Vector3(0.07, 0.09, 0.07), Vector3(-0.26, 1.91, -0.06), "#c9a441"),
		_p("sph", Vector3(0.07, 0.09, 0.07), Vector3(0.26, 1.91, -0.06), "#c9a441"),
		_p("sph", Vector3(0.08, 0.1, 0.08), Vector3(0, 2.02, -0.06), "#c9a441"),
	], [
		_a("carica", "Carica l'orologio", 5, {"comfort": 0.3}, {"special": "horror:mezzanotte", "skill": "manualita", "skill_rate": 0.01}),
		_a("ferma", "Ferma le lancette", 4, {}, {"special": "stop_clock", "requires_event": "mezzanotte"}),
	], front, {"decor": 3.5})

	# --- Speciali (non in vendita) ---
	_def("cassetta_posta", "Cassetta della posta", 0, "Speciale", Vector2i(1, 1), [
		# palo con la base, cassetta americana col tetto curvo, sportello, bandierina e il numero
		_p("box", Vector3(0.2, 0.06, 0.2), Vector3(0, 0.03, 0), "#4a4a4e"),
		_p("box", Vector3(0.09, 0.98, 0.09), Vector3(0, 0.52, 0), "#6b4a2a"),
		_p("box", Vector3(0.2, 0.06, 0.4), Vector3(0, 1.0, 0), "#6b4a2a"),
		_p("box", Vector3(0.3, 0.2, 0.5), Vector3(0, 1.13, 0), "#2c5fb8"),
		_p("cyl", Vector3(0.3, 0.5, 0.3), Vector3(0, 1.23, 0), "#2c5fb8", {"rot": Vector3(PI * 0.5, 0, 0)}),
		_p("box", Vector3(0.29, 0.28, 0.02), Vector3(0, 1.16, 0.255), "#3a6fc8"),
		_p("cyl", Vector3(0.29, 0.02, 0.29), Vector3(0, 1.23, 0.256), "#3a6fc8", {"rot": Vector3(PI * 0.5, 0, 0)}),
		_p("box", Vector3(0.06, 0.02, 0.03), Vector3(0, 1.25, 0.275), "#c8ccd4"),
		_p("box", Vector3(0.02, 0.24, 0.03), Vector3(0.17, 1.27, -0.1), "#c8ccd4"),
		_p("box", Vector3(0.02, 0.09, 0.14), Vector3(0.17, 1.36, -0.05), "#d63b3b"),
		_p("box", Vector3(0.012, 0.08, 0.16), Vector3(-0.156, 1.15, 0.0), "#f4f0e6"),
	], [
		_a("posta", "Controlla la posta", 4, {}, {"special": "mail"}),
	], around)

	_def("pacco_spesa", "Buste della spesa", 0, "Speciale", Vector2i(1, 1), [
		_p("box", Vector3(0.36, 0.34, 0.24), Vector3(-0.12, 0.17, 0), "#c9a46a"),
		_p("box", Vector3(0.3, 0.3, 0.22), Vector3(0.18, 0.15, 0.06), "#e8e4dc"),
		_p("sph", Vector3(0.1, 0.1, 0.1), Vector3(-0.12, 0.38, 0.03), "#d63b2a"),
		_p("box", Vector3(0.06, 0.12, 0.06), Vector3(0.2, 0.34, 0.02), "#5aa84a"),
	], [
		_a("porta_spesa", "Metti la spesa in frigo", 2, {}, {"special": "carry_groceries"}),
	], around, {"no_block": true})

	_def("cassonetto", "Cassonetto", 0, "Speciale", Vector2i(1, 1), [
		_p("box", Vector3(0.9, 0.95, 0.75), Vector3(0, 0.55, 0), "#2f5e3a"),
		_p("box", Vector3(0.94, 0.06, 0.8), Vector3(0, 1.05, -0.02), "#264c2f", {"rot": Vector3(-0.08, 0, 0)}),
		_p("cyl", Vector3(0.14, 0.14, 0.05), Vector3(-0.3, 0.07, 0.32), "#1d1d1d", {"rot": Vector3(0, 0, PI * 0.5)}),
		_p("cyl", Vector3(0.14, 0.14, 0.05), Vector3(0.3, 0.07, 0.32), "#1d1d1d", {"rot": Vector3(0, 0, PI * 0.5)}),
		_p("box", Vector3(0.5, 0.05, 0.03), Vector3(0, 0.8, 0.39), "#d9d9d9"),
	], [], front)

	_def("lapide", "Lapide", 0, "Speciale", Vector2i(1, 1), [
		_p("box", Vector3(0.6, 0.08, 0.35), Vector3(0, 0.04, 0), "#7d7d80"),
		_p("box", Vector3(0.5, 0.75, 0.14), Vector3(0, 0.45, -0.05), "#9a9aa0"),
		_p("cyl", Vector3(0.5, 0.14, 0.5), Vector3(0, 0.82, -0.05), "#9a9aa0", {"top": 1.0}),
		_p("sph", Vector3(0.12, 0.12, 0.12), Vector3(-0.15, 0.1, 0.12), "#d9534a"),
		_p("sph", Vector3(0.12, 0.12, 0.12), Vector3(0.12, 0.1, 0.14), "#ffe066"),
	], [
		_a("piangi", "Piangi", 20, {"sociale": 0.4}, {"pose": "stand"}),
	], around)

	# --- Illuminazione ---
	# --- Scale (si mettono da Costruisci): salgono verso il retro, si arriva nella cella dietro ---
	var stair_parts := [
		_p("box", Vector3(0.9, 0.250, 0.25), Vector3(0, 0.125, 1.375), "#8a5a35"),
		_p("box", Vector3(0.92, 0.03, 0.27), Vector3(0, 0.255, 1.375), "#a8734a"),
		_p("box", Vector3(0.9, 0.500, 0.25), Vector3(0, 0.250, 1.125), "#7e5230"),
		_p("box", Vector3(0.92, 0.03, 0.27), Vector3(0, 0.505, 1.125), "#a8734a"),
		_p("box", Vector3(0.9, 0.750, 0.25), Vector3(0, 0.375, 0.875), "#8a5a35"),
		_p("box", Vector3(0.92, 0.03, 0.27), Vector3(0, 0.755, 0.875), "#a8734a"),
		_p("box", Vector3(0.9, 1.000, 0.25), Vector3(0, 0.500, 0.625), "#7e5230"),
		_p("box", Vector3(0.92, 0.03, 0.27), Vector3(0, 1.005, 0.625), "#a8734a"),
		_p("box", Vector3(0.9, 1.250, 0.25), Vector3(0, 0.625, 0.375), "#8a5a35"),
		_p("box", Vector3(0.92, 0.03, 0.27), Vector3(0, 1.255, 0.375), "#a8734a"),
		_p("box", Vector3(0.9, 1.500, 0.25), Vector3(0, 0.750, 0.125), "#7e5230"),
		_p("box", Vector3(0.92, 0.03, 0.27), Vector3(0, 1.505, 0.125), "#a8734a"),
		_p("box", Vector3(0.9, 1.750, 0.25), Vector3(0, 0.875, -0.125), "#8a5a35"),
		_p("box", Vector3(0.92, 0.03, 0.27), Vector3(0, 1.755, -0.125), "#a8734a"),
		_p("box", Vector3(0.9, 2.000, 0.25), Vector3(0, 1.000, -0.375), "#7e5230"),
		_p("box", Vector3(0.92, 0.03, 0.27), Vector3(0, 2.005, -0.375), "#a8734a"),
		_p("box", Vector3(0.9, 2.250, 0.25), Vector3(0, 1.125, -0.625), "#8a5a35"),
		_p("box", Vector3(0.92, 0.03, 0.27), Vector3(0, 2.255, -0.625), "#a8734a"),
		_p("box", Vector3(0.9, 2.500, 0.25), Vector3(0, 1.250, -0.875), "#7e5230"),
		_p("box", Vector3(0.92, 0.03, 0.27), Vector3(0, 2.505, -0.875), "#a8734a"),
		_p("box", Vector3(0.9, 2.750, 0.25), Vector3(0, 1.375, -1.125), "#8a5a35"),
		_p("box", Vector3(0.92, 0.03, 0.27), Vector3(0, 2.755, -1.125), "#a8734a"),
		_p("box", Vector3(0.9, 3.000, 0.25), Vector3(0, 1.500, -1.375), "#7e5230"),
		_p("box", Vector3(0.92, 0.03, 0.27), Vector3(0, 3.005, -1.375), "#a8734a"),
		_p("box", Vector3(0.06, 0.32, 4.24), Vector3(-0.47, 1.42, 0.0), "#5a3a22", {"rot": Vector3(0.785, 0, 0)}),
		_p("box", Vector3(0.06, 0.32, 4.24), Vector3(0.47, 1.42, 0.0), "#5a3a22", {"rot": Vector3(0.785, 0, 0)}),
		_p("cyl", Vector3(0.04, 0.9, 0.04), Vector3(0.43, 0.7, 1.35), "#3a2a1a"),
		_p("cyl", Vector3(0.04, 0.9, 0.04), Vector3(0.43, 2.0, 0.0), "#3a2a1a"),
		_p("cyl", Vector3(0.04, 0.9, 0.04), Vector3(0.43, 3.3, -1.35), "#3a2a1a"),
		_p("box", Vector3(0.05, 0.05, 4.1), Vector3(0.43, 2.45, 0.0), "#5a3a22", {"rot": Vector3(0.785, 0, 0)}),
	]
	_def("scale", "Scale", 600, "Scale", Vector2i(1, 3), stair_parts, [
		_a("sali", "Sali al piano di sopra", 1, {}, {"stairs": 1}),
		_a("scendi", "Scendi al piano di sotto", 1, {}, {"stairs": -1}),
	], [Vector2(0, 2)], {"stairs": true, "decor": 0.0})

	# --- Illuminazione: paralumi traslucidi che si accendono con la loro luce e fanno ombra ---
	_def("lampada", "Lampada da terra", 120, "Illuminazione", Vector2i(1, 1), [
		_p("cyl", Vector3(0.36, 0.04, 0.36), Vector3(0, 0.02, 0), "#4b4b55"),
		_p("cyl", Vector3(0.12, 0.06, 0.12), Vector3(0, 0.07, 0), "#5a5a66"),
		_p("cyl", Vector3(0.035, 1.3, 0.035), Vector3(0, 0.72, 0), "#8a8a95"),
		_p("cyl", Vector3(0.06, 0.04, 0.06), Vector3(0, 0.9, 0), "#5a5a66"),
		_p("box", Vector3(0.04, 0.03, 0.02), Vector3(0.03, 0.9, 0.03), "#c8a440"),
		_p("sph", Vector3(0.08, 0.1, 0.08), Vector3(0, 1.42, 0), "#fff1c4", {"bulb": true}),
		_p("cyl", Vector3(0.45, 0.35, 0.45), Vector3(0, 1.5, 0), "#ffd77a", {"top": 0.6, "lampshade": true}),
	], [], around, {"decor": 1.0, "light": true, "light_pos": Vector3(0, 1.45, 0)})

	_def("lampada_arco", "Lampada ad arco", 260, "Illuminazione", Vector2i(1, 1), [
		_p("box", Vector3(0.34, 0.1, 0.26), Vector3(0, 0.05, -0.15), "#e8e4dc"),
		_p("cyl", Vector3(0.035, 1.32, 0.035), Vector3(0, 0.7, -0.22), "#b9b9c2"),
		_p("cyl", Vector3(0.03, 0.227, 0.03), Vector3(0, 1.450, -0.193), "#b9b9c2", {"rot": Vector3(0.262, 0, 0)}),
		_p("cyl", Vector3(0.03, 0.227, 0.03), Vector3(0, 1.623, -0.093), "#b9b9c2", {"rot": Vector3(0.785, 0, 0)}),
		_p("cyl", Vector3(0.03, 0.227, 0.03), Vector3(0, 1.723, 0.080), "#b9b9c2", {"rot": Vector3(1.309, 0, 0)}),
		_p("cyl", Vector3(0.03, 0.227, 0.03), Vector3(0, 1.723, 0.280), "#b9b9c2", {"rot": Vector3(1.833, 0, 0)}),
		_p("cyl", Vector3(0.03, 0.227, 0.03), Vector3(0, 1.623, 0.453), "#b9b9c2", {"rot": Vector3(2.356, 0, 0)}),
		_p("sph", Vector3(0.08, 0.1, 0.08), Vector3(0, 1.510, 0.546), "#fff1c4", {"bulb": true}),
		_p("sph", Vector3(0.42, 0.28, 0.42), Vector3(0, 1.450, 0.556), "#d6d8dc", {"lampshade": true, "shade_opaque": true}),
	], [], around, {"decor": 1.6, "light": true, "light_pos": Vector3(0, 1.470, 0.556), "light_energy": 1.6})

	_def("lampada_carta", "Lanterna di carta", 160, "Illuminazione", Vector2i(1, 1), [
		_p("box", Vector3(0.3, 0.03, 0.3), Vector3(0, 0.015, 0), "#3a2c22"),
		_p("box", Vector3(0.025, 1.3, 0.025), Vector3(-0.13, 0.66, -0.13), "#3a2c22"),
		_p("box", Vector3(0.025, 1.3, 0.025), Vector3(0.13, 0.66, -0.13), "#3a2c22"),
		_p("box", Vector3(0.025, 1.3, 0.025), Vector3(-0.13, 0.66, 0.13), "#3a2c22"),
		_p("box", Vector3(0.025, 1.3, 0.025), Vector3(0.13, 0.66, 0.13), "#3a2c22"),
		_p("sph", Vector3(0.08, 0.1, 0.08), Vector3(0, 0.95, 0), "#fff1c4", {"bulb": true}),
		_p("box", Vector3(0.25, 1.0, 0.25), Vector3(0, 0.8, 0), "#f4ead2", {"lampshade": true}),
	], [], around, {"decor": 1.4, "light": true, "light_pos": Vector3(0, 0.95, 0), "light_energy": 1.4, "light_range": 5.0})

	_def("lampada_tavolo", "Lampada da tavolo", 70, "Illuminazione", Vector2i(1, 1), [
		_p("cyl", Vector3(0.16, 0.03, 0.16), Vector3(0, 0.015, 0), "#7a5a3a"),
		_p("cyl", Vector3(0.11, 0.16, 0.11), Vector3(0, 0.11, 0), "#c86a4a", {"top": 0.7}),
		_p("cyl", Vector3(0.02, 0.14, 0.02), Vector3(0, 0.25, 0), "#c8a440"),
		_p("sph", Vector3(0.06, 0.07, 0.06), Vector3(0, 0.33, 0), "#fff1c4", {"bulb": true}),
		_p("cyl", Vector3(0.28, 0.2, 0.28), Vector3(0, 0.38, 0), "#f2e2b8", {"top": 0.62, "lampshade": true}),
	], [], [Vector2(0, 1)], {"decor": 0.6, "top": true, "light": true, "light_pos": Vector3(0, 0.34, 0), "light_energy": 1.0, "light_range": 4.0})

	_def("abat_jour", "Abat-jour colorata", 110, "Illuminazione", Vector2i(1, 1), [
		_p("cyl", Vector3(0.15, 0.025, 0.15), Vector3(0, 0.013, 0), "#5a4630"),
		_p("cyl", Vector3(0.025, 0.3, 0.025), Vector3(0, 0.17, 0), "#5a4630"),
		_p("sph", Vector3(0.06, 0.07, 0.06), Vector3(0, 0.33, 0), "#fff1c4", {"bulb": true}),
		_p("sph", Vector3(0.34, 0.2, 0.34), Vector3(0, 0.38, 0), "#4f9a7a", {"lampshade": true}),
	], [], [Vector2(0, 1)], {"decor": 1.0, "top": true, "light": true, "light_pos": Vector3(0, 0.34, 0), "light_energy": 0.9, "light_range": 3.6, "light_color": Color("#cfe8c8")})

	_def("lampada_scrivania", "Lampada da scrivania", 60, "Illuminazione", Vector2i(1, 1), [
		_p("cyl", Vector3(0.15, 0.03, 0.15), Vector3(-0.1, 0.015, -0.1), "#2b2b30"),
		_p("cyl", Vector3(0.02, 0.32, 0.02), Vector3(-0.1, 0.17, -0.1), "#2b2b30", {"rot": Vector3(-0.35, 0, 0)}),
		_p("cyl", Vector3(0.02, 0.3, 0.02), Vector3(-0.1, 0.38, 0.02), "#2b2b30", {"rot": Vector3(1.1, 0, 0)}),
		_p("sph", Vector3(0.05, 0.05, 0.05), Vector3(-0.1, 0.31, 0.12), "#fff1c4", {"bulb": true}),
		_p("cyl", Vector3(0.16, 0.12, 0.16), Vector3(-0.1, 0.33, 0.13), "#c93a34", {"top": 0.35, "lampshade": true, "shade_opaque": true}),
	], [], [Vector2(0, 1)], {"decor": 0.3, "top": true, "light": true, "light_pos": Vector3(-0.1, 0.27, 0.13), "light_energy": 0.9, "light_range": 3.0, "light_shadow": false})

	_def("lampadario", "Lampadario a bracci", 450, "Illuminazione", Vector2i(1, 1), [
		_p("cyl", Vector3(0.14, 0.03, 0.14), Vector3(0, 2.685, 0), "#c8a440"),
		_p("cyl", Vector3(0.015, 0.45, 0.015), Vector3(0, 2.45, 0), "#c8a440"),
		_p("sph", Vector3(0.14, 0.18, 0.14), Vector3(0, 2.15, 0), "#c8a440"),
		_p("sph", Vector3(0.06, 0.1, 0.06), Vector3(0, 2.02, 0), "#e8d8a0"),
		_p("box", Vector3(0.3, 0.02, 0.02), Vector3(0.150, 2.12, 0.000), "#c8a440", {"rot": Vector3(0, -0.000, 0)}),
		_p("cyl", Vector3(0.06, 0.03, 0.06), Vector3(0.300, 2.14, 0.000), "#c8a440"),
		_p("cyl", Vector3(0.03, 0.1, 0.03), Vector3(0.300, 2.2, 0.000), "#f4efe2"),
		_p("sph", Vector3(0.05, 0.08, 0.05), Vector3(0.300, 2.29, 0.000), "#ffe7a8", {"bulb": true}),
		_p("box", Vector3(0.3, 0.02, 0.02), Vector3(0.046, 2.12, 0.143), "#c8a440", {"rot": Vector3(0, -1.257, 0)}),
		_p("cyl", Vector3(0.06, 0.03, 0.06), Vector3(0.093, 2.14, 0.285), "#c8a440"),
		_p("cyl", Vector3(0.03, 0.1, 0.03), Vector3(0.093, 2.2, 0.285), "#f4efe2"),
		_p("sph", Vector3(0.05, 0.08, 0.05), Vector3(0.093, 2.29, 0.285), "#ffe7a8", {"bulb": true}),
		_p("box", Vector3(0.3, 0.02, 0.02), Vector3(-0.121, 2.12, 0.088), "#c8a440", {"rot": Vector3(0, -2.513, 0)}),
		_p("cyl", Vector3(0.06, 0.03, 0.06), Vector3(-0.243, 2.14, 0.176), "#c8a440"),
		_p("cyl", Vector3(0.03, 0.1, 0.03), Vector3(-0.243, 2.2, 0.176), "#f4efe2"),
		_p("sph", Vector3(0.05, 0.08, 0.05), Vector3(-0.243, 2.29, 0.176), "#ffe7a8", {"bulb": true}),
		_p("box", Vector3(0.3, 0.02, 0.02), Vector3(-0.121, 2.12, -0.088), "#c8a440", {"rot": Vector3(0, -3.770, 0)}),
		_p("cyl", Vector3(0.06, 0.03, 0.06), Vector3(-0.243, 2.14, -0.176), "#c8a440"),
		_p("cyl", Vector3(0.03, 0.1, 0.03), Vector3(-0.243, 2.2, -0.176), "#f4efe2"),
		_p("sph", Vector3(0.05, 0.08, 0.05), Vector3(-0.243, 2.29, -0.176), "#ffe7a8", {"bulb": true}),
		_p("box", Vector3(0.3, 0.02, 0.02), Vector3(0.046, 2.12, -0.143), "#c8a440", {"rot": Vector3(0, -5.027, 0)}),
		_p("cyl", Vector3(0.06, 0.03, 0.06), Vector3(0.093, 2.14, -0.285), "#c8a440"),
		_p("cyl", Vector3(0.03, 0.1, 0.03), Vector3(0.093, 2.2, -0.285), "#f4efe2"),
		_p("sph", Vector3(0.05, 0.08, 0.05), Vector3(0.093, 2.29, -0.285), "#ffe7a8", {"bulb": true}),
	], [], [], {"decor": 3.0, "ceiling": true, "hang_low": 1.95, "light": true, "light_pos": Vector3(0, 2.1, 0), "light_energy": 2.0, "light_range": 7.5, "light_shadow": false})

	_def("plafoniera", "Plafoniera", 140, "Illuminazione", Vector2i(1, 1), [
		_p("cyl", Vector3(0.44, 0.03, 0.44), Vector3(0, 2.685, 0), "#e8e4dc"),
		_p("sph", Vector3(0.42, 0.14, 0.42), Vector3(0, 2.66, 0), "#fbf6ea", {"bulb": true}),
	], [], [], {"decor": 0.6, "ceiling": true, "hang_low": 2.5, "light": true, "light_pos": Vector3(0, 2.5, 0), "light_energy": 1.8, "light_range": 7.0, "light_shadow": false, "light_color": Color("#fff2dc")})

	_def("applique", "Applique", 90, "Illuminazione", Vector2i(1, 1), [
		_p("box", Vector3(0.1, 0.16, 0.03), Vector3(0, 1.62, -0.415), "#c8a440"),
		_p("cyl", Vector3(0.02, 0.14, 0.02), Vector3(0, 1.62, -0.36), "#c8a440", {"rot": Vector3(PI * 0.5, 0, 0)}),
		_p("sph", Vector3(0.05, 0.06, 0.05), Vector3(0, 1.68, -0.3), "#fff1c4", {"bulb": true}),
		_p("cyl", Vector3(0.2, 0.16, 0.2), Vector3(0, 1.72, -0.3), "#f6e6c0", {"top": 1.5, "lampshade": true}),
	], [], [Vector2(0, 0)], {"decor": 0.8, "wall": true, "light": true, "light_pos": Vector3(0, 1.66, -0.12), "light_energy": 0.55, "light_range": 4.0, "light_shadow": false})

	# antifurto: quando entra un ladro suona e chiama da solo la polizia
	_def("allarme", "Allarme antifurto", 250, "Elettronica", Vector2i(1, 1), [
		_p("box", Vector3(0.2, 0.26, 0.04), Vector3(0, 1.5, -0.42), "#e8e6e0"),
		_p("box", Vector3(0.12, 0.08, 0.02), Vector3(0, 1.46, -0.395), "#22262e"),
		_p("sph", Vector3(0.035, 0.035, 0.03), Vector3(0.06, 1.59, -0.395), "#e0302a"),
		_p("box", Vector3(0.03, 0.03, 0.01), Vector3(-0.05, 1.59, -0.395), "#4fd05a"),
	], [], [Vector2(0, 0)], {"wall": true})

	_def("neon", "Tubo al neon", 110, "Illuminazione", Vector2i(1, 1), [
		_p("box", Vector3(0.9, 0.06, 0.07), Vector3(0, 1.8, -0.4), "#d8dce0"),
		_p("cyl", Vector3(0.035, 0.84, 0.035), Vector3(0, 1.77, -0.36), "#eef8ff", {"rot": Vector3(0, 0, PI * 0.5), "bulb": true}),
	], [], [Vector2(0, 0)], {"decor": 0.0, "wall": true, "light": true, "light_pos": Vector3(0, 1.65, -0.1), "light_energy": 0.9, "light_range": 5.0, "light_shadow": false, "light_color": Color("#e4f2ff")})

	_def("comodino", "Comodino", 90, "Camera", Vector2i(1, 1), [
		_p("box", Vector3(0.5, 0.52, 0.46), Vector3(0, 0.3, 0), "#8a5a35"),
		_p("box", Vector3(0.54, 0.03, 0.5), Vector3(0, 0.575, 0), "#a8734a"),
		_p("box", Vector3(0.44, 0.18, 0.02), Vector3(0, 0.42, 0.235), "#9a6a40"),
		_p("box", Vector3(0.1, 0.02, 0.02), Vector3(0, 0.42, 0.25), "#c8a440"),
		_p("box", Vector3(0.44, 0.18, 0.02), Vector3(0, 0.2, 0.235), "#9a6a40"),
		_p("box", Vector3(0.1, 0.02, 0.02), Vector3(0, 0.2, 0.25), "#c8a440"),
	], [], front, {"decor": 0.4})

	_build_garden(around)


## Orto e giardino (si piantano in modalità Costruisci > Giardino).
## Tag delle parti ("g"): plant = cresce, fruit = frutti maturi, dead = secca,
## pot = vaso (dentro casa), soil = terra smossa (fuori).
func _build_garden(around: Array) -> void:
	var pot := [
		_p("cyl", Vector3(0.46, 0.3, 0.46), Vector3(0, 0.15, 0), "#c4673a", {"g": "pot", "top": 1.0}),
		_p("cyl", Vector3(0.5, 0.05, 0.5), Vector3(0, 0.3, 0), "#b05a30", {"g": "pot"}),
		_p("cyl", Vector3(0.42, 0.02, 0.42), Vector3(0, 0.32, 0), "#4a3020", {"g": "pot"}),
	]
	var soil := [_p("cyl", Vector3(0.8, 0.06, 0.8), Vector3(0, 0.03, 0), "#5a3d24", {"g": "soil", "top": 0.8})]
	var dead := [
		_p("sph", Vector3(0.45, 0.18, 0.45), Vector3(0, 0.1, 0), "#7a6038", {"g": "dead"}),
		_p("box", Vector3(0.03, 0.3, 0.03), Vector3(0.06, 0.18, 0.02), "#5e4a2a", {"g": "dead", "rot": Vector3(0.3, 0, 0.4)}),
		_p("box", Vector3(0.03, 0.25, 0.03), Vector3(-0.07, 0.15, -0.03), "#5e4a2a", {"g": "dead", "rot": Vector3(-0.3, 0, -0.5)}),
	]
	var water := _a("annaffia", "Annaffia", 6, {}, {"special": "water"})
	var pick := _a("raccogli", "Raccogli", 12, {}, {"special": "harvest"})
	var tree_extra := {"decor": 3.0}

	# alberi da frutto
	var melo := [
		_p("cyl", Vector3(0.2, 1.3, 0.2), Vector3(0, 0.65, 0), "#6b4a2b", {"g": "plant", "top": 0.75}),
		_p("sph", Vector3(1.5, 1.2, 1.5), Vector3(0, 1.75, 0), "#3f8a35", {"g": "plant"}),
		_p("sph", Vector3(1.0, 0.9, 1.0), Vector3(0.35, 2.2, 0.2), "#4b9a3e", {"g": "plant"}),
		_p("sph", Vector3(0.9, 0.8, 0.9), Vector3(-0.4, 2.05, -0.15), "#358030", {"g": "plant"}),
	]
	for i in 11:
		var ang := TAU * i / 11.0
		var fy := 1.4 + (i % 3) * 0.22
		var fr := 0.75 * sqrt(maxf(0.0, 1.0 - pow((fy - 1.75) / 0.6, 2.0))) + 0.04
		melo.append(_p("sph", Vector3(0.15, 0.15, 0.15), Vector3(cos(ang) * fr, fy, sin(ang) * fr), "#d63b2a", {"g": "fruit"}))
	_def("albero_melo", "Melo", 220, "Giardino", Vector2i(1, 1), melo, [pick], around,
		tree_extra.merged({"garden": {"kind": "tree_fruit", "produce": "frutta", "yield": 6, "sell": 9, "every": 4.0}}))
	var cil := [
		_p("cyl", Vector3(0.18, 1.2, 0.18), Vector3(0, 0.6, 0), "#5a3a2a", {"g": "plant", "top": 0.75}),
		_p("sph", Vector3(1.4, 1.1, 1.4), Vector3(0, 1.65, 0), "#c97a8a", {"g": "plant"}),
		_p("sph", Vector3(0.9, 0.8, 0.9), Vector3(-0.3, 2.1, 0.25), "#d68e9c", {"g": "plant"}),
	]
	for i in 14:
		var ang := TAU * i / 14.0 + 0.3
		var fy := 1.35 + (i % 3) * 0.2
		var fr := 0.7 * sqrt(maxf(0.0, 1.0 - pow((fy - 1.65) / 0.55, 2.0))) + 0.04
		cil.append(_p("sph", Vector3(0.11, 0.11, 0.11), Vector3(cos(ang) * fr, fy, sin(ang) * fr), "#8a0f22", {"g": "fruit"}))
	_def("albero_ciliegio", "Ciliegio", 260, "Giardino", Vector2i(1, 1), cil, [pick], around,
		tree_extra.merged({"garden": {"kind": "tree_fruit", "produce": "frutta", "yield": 5, "sell": 12, "every": 5.0}}))

	# alberi decorativi
	_def("albero_quercia", "Quercia", 180, "Giardino", Vector2i(1, 1), [
		_p("cyl", Vector3(0.3, 1.5, 0.3), Vector3(0, 0.75, 0), "#5b4128", {"g": "plant", "top": 0.7}),
		_p("sph", Vector3(1.8, 1.4, 1.8), Vector3(0, 2.0, 0), "#2f6b2a", {"g": "plant"}),
		_p("sph", Vector3(1.2, 1.0, 1.2), Vector3(0.5, 2.5, -0.2), "#3a7a32", {"g": "plant"}),
		_p("sph", Vector3(1.1, 0.9, 1.1), Vector3(-0.5, 2.4, 0.3), "#2a6026", {"g": "plant"}),
	], [], around, {"decor": 4.0, "garden": {"kind": "tree"}})
	_def("albero_abete", "Abete", 150, "Giardino", Vector2i(1, 1), [
		_p("cyl", Vector3(0.18, 0.6, 0.18), Vector3(0, 0.3, 0), "#5b4128", {"g": "plant"}),
		_p("cyl", Vector3(1.3, 1.0, 1.3), Vector3(0, 1.0, 0), "#1f4f2e", {"g": "plant", "top": 0.0}),
		_p("cyl", Vector3(1.0, 0.9, 1.0), Vector3(0, 1.6, 0), "#24593a", {"g": "plant", "top": 0.0}),
		_p("cyl", Vector3(0.7, 0.8, 0.7), Vector3(0, 2.15, 0), "#2a6342", {"g": "plant", "top": 0.0}),
	], [], around, {"decor": 3.0, "garden": {"kind": "tree"}})

	# ortaggi
	var pom := soil + pot + dead + [
		_p("box", Vector3(0.03, 0.9, 0.03), Vector3(0.12, 0.45, 0.0), "#a8834f", {"g": "plant"}),
		_p("sph", Vector3(0.45, 0.4, 0.45), Vector3(0, 0.35, 0), "#3f8a35", {"g": "plant"}),
		_p("sph", Vector3(0.35, 0.35, 0.35), Vector3(-0.05, 0.65, 0.05), "#4b9a3e", {"g": "plant"}),
		_p("sph", Vector3(0.12, 0.12, 0.12), Vector3(0.2, 0.34, 0.14), "#e03a25", {"g": "fruit"}),
		_p("sph", Vector3(0.11, 0.11, 0.11), Vector3(-0.2, 0.42, 0.12), "#e03a25", {"g": "fruit"}),
		_p("sph", Vector3(0.11, 0.11, 0.11), Vector3(0.06, 0.62, 0.2), "#d6502a", {"g": "fruit"}),
		_p("sph", Vector3(0.1, 0.1, 0.1), Vector3(-0.1, 0.75, -0.14), "#e03a25", {"g": "fruit"}),
	]
	_def("orto_pomodori", "Piantina di pomodori", 30, "Giardino", Vector2i(1, 1), pom, [water, pick], around,
		{"decor": 0.8, "garden": {"kind": "veg", "produce": "verdura", "yield": 4, "sell": 7, "every": 3.0}})
	var zuc := soil + pot + dead + [
		_p("sph", Vector3(0.65, 0.3, 0.65), Vector3(0, 0.2, 0), "#3a7a32", {"g": "plant"}),
		_p("sph", Vector3(0.18, 0.18, 0.18), Vector3(0.12, 0.38, 0.1), "#e8c84a", {"g": "plant"}),
		_p("box", Vector3(0.11, 0.11, 0.36), Vector3(0.26, 0.07, 0.3), "#2a5a22", {"g": "fruit", "rot": Vector3(0, 0.5, 0)}),
		_p("box", Vector3(0.1, 0.1, 0.32), Vector3(-0.3, 0.07, 0.2), "#336b2a", {"g": "fruit", "rot": Vector3(0, -0.7, 0)}),
	]
	_def("orto_zucchine", "Piantina di zucchine", 28, "Giardino", Vector2i(1, 1), zuc, [water, pick], around,
		{"decor": 0.6, "garden": {"kind": "veg", "produce": "verdura", "yield": 4, "sell": 6, "every": 3.0}})
	var lat := soil + pot + dead + [
		_p("sph", Vector3(0.38, 0.22, 0.38), Vector3(0, 0.13, 0), "#6cbf4a", {"g": "plant"}),
		_p("sph", Vector3(0.28, 0.2, 0.28), Vector3(0, 0.2, 0), "#8fd664", {"g": "plant"}),
		_p("sph", Vector3(0.5, 0.3, 0.5), Vector3(0, 0.17, 0), "#a6e07a", {"g": "fruit"}),
	]
	_def("orto_lattuga", "Cespo di lattuga", 22, "Giardino", Vector2i(1, 1), lat, [water, pick], around,
		{"decor": 0.5, "garden": {"kind": "veg", "produce": "verdura", "yield": 3, "sell": 6, "every": 4.0}})

	# piante e fiori decorativi
	_def("cespuglio", "Cespuglio", 40, "Giardino", Vector2i(1, 1), soil + pot + dead + [
		_p("sph", Vector3(0.75, 0.6, 0.75), Vector3(0, 0.33, 0), "#3a7a32", {"g": "plant"}),
		_p("sph", Vector3(0.5, 0.45, 0.5), Vector3(0.15, 0.58, 0.1), "#4b9a3e", {"g": "plant"}),
	], [water], around, {"decor": 1.6, "garden": {"kind": "plant"}})
	var felce := soil + pot + dead
	for i in 7:
		var ang := TAU * i / 7.0
		felce.append(_p("box", Vector3(0.09, 0.55, 0.03), Vector3(cos(ang) * 0.12, 0.27, sin(ang) * 0.12), "#4f9a42",
			{"g": "plant", "rot": Vector3(sin(ang) * 0.6, -ang, -cos(ang) * 0.6)}))
	_def("felce", "Felce", 35, "Giardino", Vector2i(1, 1), felce, [water], around, {"decor": 1.4, "garden": {"kind": "plant"}})
	for fl in [["fiori_rose", "Rose", "#c81e3a", 26], ["fiori_girasoli", "Girasoli", "#f2c12e", 24], ["fiori_tulipani", "Tulipani", "#e85aa0", 20]]:
		var parts := soil + pot + dead
		for i in 5:
			var x := -0.18 + (i % 3) * 0.18
			var z := -0.1 + int(i / 3.0) * 0.2
			var h := 0.45 + (i % 2) * 0.12 + (0.25 if fl[0] == "fiori_girasoli" else 0.0)
			parts.append(_p("box", Vector3(0.025, h, 0.025), Vector3(x, h * 0.5, z), "#3f8a35", {"g": "flower"}))
			parts.append(_p("sph", Vector3(0.13, 0.1, 0.13) * (1.6 if fl[0] == "fiori_girasoli" else 1.0), Vector3(x, h + 0.03, z), fl[2], {"g": "flower"}))
		_def(fl[0], fl[1], fl[3], "Giardino", Vector2i(1, 1), parts, [water], around, {"decor": 1.8, "garden": {"kind": "flower"}})
