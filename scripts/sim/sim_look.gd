class_name SimLook
extends RefCounted
## Aspetto e carattere di un Sim: opzioni disponibili, valori casuali,
## conversione da/per il salvataggio.

const SEXES := {"uomo": "Uomo", "donna": "Donna"}
const BUILDS := {"magra": "Magra", "media": "Media", "robusta": "Robusta"}
const HAIR_STYLES := {"corti": "Corti", "lunghi": "Lunghi", "coda": "Coda", "caschetto": "Caschetto", "ricci": "Ricci", "rasati": "Rasati", "calvo": "Calvo"}
const BEARDS := {"nessuna": "Nessuna", "baffi": "Baffi", "barba": "Barba", "incolta": "Incolta"}
const TOPS := {"maglietta": "Maglietta", "camicia": "Camicia", "felpa": "Felpa", "canottiera": "Canottiera"}
const BOTTOMS := {"pantaloni": "Pantaloni", "pantaloncini": "Pantaloncini", "gonna": "Gonna"}
const TRAITS := {"coraggioso": "Coraggioso", "normale": "Normale", "fifone": "Fifone"}
const TRAIT_HINT := {
	"coraggioso": "Si spaventa la metà degli altri.",
	"normale": "Ha paura quanto chiunque.",
	"fifone": "Salta per ogni ombra. Può morire di paura più facilmente.",
}

## La personalità del primo The Sims: cinque tratti da 0 a 10, 25 punti in tutto.
const PERSONALITY := {"ordinato": "Ordinato", "socievole": "Socievole", "attivo": "Attivo", "giocherellone": "Giocherellone", "gentile": "Gentile"}
const PERS_LOW := {"ordinato": "Disordinato", "socievole": "Timido", "attivo": "Pigro", "giocherellone": "Serio", "gentile": "Scontroso"}
const PERS_EFFECT := {
	"ordinato": "si lava e mette in ordine da solo; l'Igiene cala più piano",
	"socievole": "ha bisogno di compagnia più spesso",
	"attivo": "ha più Energia",
	"giocherellone": "si annoia più in fretta",
	"gentile": "le amicizie crescono più in fretta",
}
const PERS_POINTS := 25

const SKINS := ["#f3d2b8", "#e8b993", "#d29a6c", "#a86f45", "#7a4a2c", "#4e2f1d"]
const HAIRS := ["#1d1714", "#3b2417", "#6b4426", "#a8743c", "#d9b46a", "#9a3a1c", "#8a8a8a", "#e8e4dc", "#2c3e8a", "#a12a5a"]
const EYES := ["#3b2a1d", "#5a7a3a", "#3c6ea8", "#7a8a96", "#1a1a1a"]
const CLOTHES := ["#e9e4d6", "#2b2b30", "#8a1c1c", "#c9473f", "#d98c2b", "#e8c26a", "#4d7a3a", "#2f6d5a",
	"#2f9bd0", "#2c4a8a", "#3b4a6b", "#6b3f8a", "#c46a9a", "#7a5a3a", "#8a8a8a", "#45556b"]
const SHOES := ["#1e1b1a", "#5a3a22", "#e9e4d6", "#8a1c1c", "#2c4a8a", "#7a7a7a"]

const NAMES_M := ["Gino", "Marco", "Luca", "Paolo", "Franco", "Enzo", "Bruno", "Dario", "Nino", "Sergio", "Tommaso", "Vito", "Aldo", "Renato"]
const NAMES_F := ["Lucia", "Anna", "Giulia", "Rita", "Carla", "Elena", "Sara", "Teresa", "Marta", "Ida", "Nadia", "Paola", "Irene", "Wanda"]


static func default_look(sex: String = "uomo") -> Dictionary:
	var f := sex == "donna"
	return {
		"sex": sex, "build": "media", "skin": Color(SKINS[1]), "hair_style": "lunghi" if f else "corti",
		"hair": Color(HAIRS[1]), "eyes": Color(EYES[0]), "beard": "nessuna",
		"top": "maglietta", "top_color": Color(CLOTHES[3] if f else CLOTHES[8]),
		"bottom": "gonna" if f else "pantaloni", "bottom_color": Color(CLOTHES[1] if f else CLOTHES[9]),
		"shoes": Color(SHOES[0]), "trait": "normale",
		"pers": {"ordinato": 5, "socievole": 5, "attivo": 5, "giocherellone": 5, "gentile": 5},
	}


static func random(sex: String = "") -> Dictionary:
	var s: String = sex if sex != "" else ["uomo", "donna"].pick_random()
	var f: bool = s == "donna"
	var styles: Array = ["lunghi", "coda", "caschetto", "ricci", "corti"] if f else ["corti", "corti", "rasati", "ricci", "calvo", "lunghi", "coda"]
	return {
		"sex": s,
		"build": ["magra", "media", "media", "robusta"].pick_random(),
		"skin": Color(SKINS.pick_random()),
		"hair_style": styles.pick_random(),
		"hair": Color(HAIRS[randi() % 8]),
		"eyes": Color(EYES.pick_random()),
		"beard": "nessuna" if f else ["nessuna", "nessuna", "baffi", "barba", "incolta"].pick_random(),
		"top": TOPS.keys().pick_random(),
		"top_color": Color(CLOTHES.pick_random()),
		"bottom": (["gonna", "pantaloni", "pantaloncini"] if f else ["pantaloni", "pantaloni", "pantaloncini"]).pick_random(),
		"bottom_color": Color(CLOTHES.pick_random()),
		"shoes": Color(SHOES.pick_random()),
		"trait": ["coraggioso", "normale", "normale", "fifone"].pick_random(),
		"pers": random_pers(),
	}


## 25 punti sparsi a caso sui cinque tratti (ognuno da 0 a 10).
static func random_pers() -> Dictionary:
	var p := {}
	for k in PERSONALITY:
		p[k] = 0
	var left := PERS_POINTS
	while left > 0:
		var k: String = PERSONALITY.keys().pick_random()
		if int(p[k]) < 10:
			p[k] = int(p[k]) + 1
			left -= 1
	return p


## Un tratto della personalità (5 se manca, per i vecchi salvataggi).
static func pers(look: Dictionary, k: String) -> float:
	var p = look.get("pers", {})
	return float(p.get(k, 5)) if p is Dictionary else 5.0


static func random_name(sex: String) -> String:
	return (NAMES_F if sex == "donna" else NAMES_M).pick_random()


## Completa un aspetto (anche di vecchi salvataggi) con i valori mancanti.
static func normalized(look: Dictionary) -> Dictionary:
	var sex: String = look.get("sex", "donna" if look.get("long_hair", false) else "uomo")
	var out := default_look(sex)
	for k in look:
		out[k] = look[k]
	# chiavi della versione 0.1
	if look.has("shirt"):
		out.top_color = look.shirt
	if look.has("pants"):
		out.bottom_color = look.pants
		out.bottom = "pantaloni"
	if look.has("long_hair"):
		out.hair_style = "lunghi" if look.long_hair else "corti"
	for k in ["shirt", "pants", "long_hair"]:
		out.erase(k)
	return out


static func to_save(look: Dictionary) -> Dictionary:
	var out := {}
	for k in look:
		out[k] = "#" + look[k].to_html(false) if look[k] is Color else look[k]
	return out


static func from_save(d: Dictionary) -> Dictionary:
	var out := {}
	for k in d:
		var v = d[k]
		if v is String and (v.begins_with("#") or (v.length() == 8 and v.is_valid_hex_number())):
			out[k] = Color(v)
		else:
			out[k] = v
	return normalized(out)


static func trait_fear(look: Dictionary) -> float:
	match look.get("trait", "normale"):
		"coraggioso":
			return 0.5
		"fifone":
			return 1.6
	return 1.0
