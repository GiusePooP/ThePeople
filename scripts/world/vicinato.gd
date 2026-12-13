class_name Vicinato
extends RefCounted
## Il quartiere (l'isola): dieci lotti attorno alla strada ad anello, come nel primo
## The Sims. Ogni lotto ha il suo salvataggio (lotto_N.json, con una copia di
## riserva .bak); l'indice quartiere.json dice chi abita dove, quali lotti sono in
## vendita e quali famiglie sono senza casa (sfrattate o appena create).

const DIR := "user://quartiere"
const INDEX := DIR + "/quartiere.json"
const LOTS := 10
const FAMILY_FUNDS := 22000        # soldi di una famiglia nuova
const EMPTY_PRICE := 2000          # lotto vuoto: restano 20.000 per costruire
const STARTER_PRICE := 16000       # casetta arredata: restano 6.000
const MIN_HOUSE_PRICE := 4000
const NAME := "Isola Sant'Elmo"

const SURNAMES := ["Rossi", "Bianchi", "Esposito", "Ferri", "Greco", "Conti", "Moretti", "Russo", "Romano", "Colombo", "Ricci", "Marino", "Gallo", "Costa", "Fontana", "Rizzo", "Lombardi", "Barbieri", "De Luca", "Mancini", "Caruso", "Leone", "Longo", "Sartori"]

static var data: Dictionary = {}
static var starter_data: Dictionary = {}     # la casetta arredata, per vederla sull'isola


# --- indice --------------------------------------------------------------------

static func index() -> Dictionary:
	if data.is_empty():
		_load()
	return data


static func _load() -> void:
	DirAccess.make_dir_recursive_absolute(DIR)
	if FileAccess.file_exists(INDEX):
		var p = JSON.parse_string(FileAccess.get_file_as_string(INDEX))
		if p is Dictionary and p.get("lots", []).size() == LOTS:
			data = p
			_migrate_slots()
			return
	data = _fresh()
	_migrate_slots()
	save_index()


static func _fresh() -> Dictionary:
	var lots: Array = []
	var starters := [0, 2, 3, 5, 7, 8]       # casette arredate in vendita
	for i in LOTS:
		var st := i in starters
		lots.append({"id": i, "family": "", "kind": "iniziale" if st else "vuoto", "price": STARTER_PRICE if st else EMPTY_PRICE,
			"dead": false, "event": false, "seed": randi() % 100000, "summary": {}})
	return {"name": NAME, "lots": lots, "bin": [], "last": -1, "migrated": false}


static func save_index() -> void:
	DirAccess.make_dir_recursive_absolute(DIR)
	var f := FileAccess.open(INDEX, FileAccess.WRITE)
	if f:
		f.store_string(JSON.stringify(data, "\t"))


static func reset_all() -> void:
	## Cancella il quartiere (solo per i test e per "ricomincia da capo").
	if DirAccess.dir_exists_absolute(DIR):
		for fn in DirAccess.get_files_at(DIR):
			DirAccess.remove_absolute(DIR + "/" + fn)
	data = {}


static func lot(i: int) -> Dictionary:
	var lots: Array = index().lots
	return lots[i] if i >= 0 and i < lots.size() else {}


static func lot_path(i: int) -> String:
	return "%s/lotto_%d.json" % [DIR, i]


static func occupied(i: int) -> bool:
	return str(lot(i).get("family", "")) != ""


static func free_lots() -> Array:
	return index().lots.filter(func(l): return str(l.family) == "")


static func random_surname() -> String:
	var used: Array = []
	for l in index().lots:
		used.append(str(l.family))
	for b in index().bin:
		used.append(str(b.surname))
	var pool := SURNAMES.filter(func(s): return not s in used)
	return (pool if not pool.is_empty() else SURNAMES).pick_random()


# --- salvataggi dei lotti ---------------------------------------------------------

## Scrive il salvataggio del lotto (il precedente diventa la copia di riserva) e
## aggiorna la scheda del lotto nell'indice.
static func write_lot(i: int, d: Dictionary, surname: String = "") -> bool:
	DirAccess.make_dir_recursive_absolute(DIR)
	var p := lot_path(i)
	if FileAccess.file_exists(p):
		DirAccess.copy_absolute(p, p + ".bak")
	var f := FileAccess.open(p, FileAccess.WRITE)
	if f == null:
		return false
	f.store_string(JSON.stringify(d, "\t"))
	f = null
	var l := lot(i)
	if surname != "":
		l.family = surname
	var r: Dictionary = d.get("riepilogo", {})
	var members: Array = []
	for sd in d.get("sims", []):
		if bool(sd.get("is_fake", false)) or bool(sd.get("npc", false)):
			continue      # il sosia non è della famiglia
		members.append({"name": str(sd.get("name", "?")), "look": sd.get("look", {}), "job": str(r.get("lavori", {}).get(str(sd.get("name", "")), ""))})
	l.summary = {"members": members, "money": int(d.get("money", 0)), "day": int(r.get("giorno", 1)), "date": str(r.get("data", "")),
		"house": int(r.get("valore_casa", 0)), "furniture": int(r.get("valore_mobili", 0)), "dread": float(r.get("dread", 0.0))}
	l.dead = members.is_empty() and str(l.family) != ""
	l.event = bool(r.get("evento", false))
	l.kind = "casa"
	index().last = i
	save_index()
	return true


## Legge il salvataggio di un lotto (se è rovinato, la copia di riserva).
static func read_lot(i: int) -> Dictionary:
	for p in [lot_path(i), lot_path(i) + ".bak"]:
		if FileAccess.file_exists(p):
			var parsed = JSON.parse_string(FileAccess.get_file_as_string(p))
			if parsed is Dictionary:
				return parsed
	return {}


static func has_lot_save(i: int) -> bool:
	return FileAccess.file_exists(lot_path(i)) or FileAccess.file_exists(lot_path(i) + ".bak")


static func last_playable() -> int:
	var i := int(index().get("last", -1))
	if i >= 0 and occupied(i) and not bool(lot(i).dead) and has_lot_save(i):
		return i
	for l in index().lots:
		if str(l.family) != "" and not bool(l.dead) and has_lot_save(int(l.id)):
			return int(l.id)
	return -1


# --- sfratto e trasloco ------------------------------------------------------------

## Sfratta la famiglia del lotto. demolish: il lotto torna vuoto (la famiglia incassa
## i mobili), altrimenti casa e mobili restano in vendita (incassa il valore della casa).
static func evict(i: int, demolish: bool) -> void:
	var l := lot(i)
	if str(l.family) == "":
		return
	var d := read_lot(i)
	var r: Dictionary = d.get("riepilogo", {})
	var house := maxi(MIN_HOUSE_PRICE, int(r.get("valore_casa", 0)))
	var furn := int(r.get("valore_mobili", 0))
	var sims: Array = d.get("sims", [])
	if not sims.is_empty():
		index().bin.append({"surname": str(l.family), "money": int(d.get("money", 0)) + (furn if demolish else house),
			"sims": sims, "family": d.get("family", []), "new": false})
	if demolish:
		for p in [lot_path(i), lot_path(i) + ".bak"]:
			if FileAccess.file_exists(p):
				DirAccess.remove_absolute(p)
		l.kind = "vuoto"
		l.price = EMPTY_PRICE
		l.seed = randi() % 100000
	else:
		# la casa resta com'è, senza nessuno dentro (e senza eventi a metà)
		d.sims = []
		d.selected = 0
		d.erase("horror")
		var f := FileAccess.open(lot_path(i), FileAccess.WRITE)
		if f:
			f.store_string(JSON.stringify(d, "\t"))
		l.kind = "casa"
		l.price = house
	l.family = ""
	l.dead = false
	l.event = false
	l.summary = {}
	if int(index().last) == i:
		index().last = -1
	save_index()


## Una famiglia appena creata va tra quelle senza casa.
static func add_new_family(surname: String, members: Array) -> void:
	var fam: Array = []
	for m in members:
		fam.append({"name": str(m.name), "look": SimLook.to_save(m.look)})
	index().bin.append({"surname": surname, "money": FAMILY_FUNDS, "sims": [], "family": fam, "new": true})
	save_index()


static func can_afford(b: Dictionary, i: int) -> bool:
	return str(lot(i).family) == "" and int(b.money) >= int(lot(i).price)


# --- vicini: le altre famiglie del quartiere ------------------------------------------

## I Sim delle altre famiglie vive diventano vicini (oltre a quelli di sempre).
static func neighbor_entries(except_lot: int) -> Array:
	var out: Array = []
	for l in index().lots:
		if int(l.id) == except_lot or str(l.family) == "" or bool(l.dead):
			continue
		for m in l.get("summary", {}).get("members", []):
			out.append({"name": str(m.name), "look": m.look, "lot": int(l.id), "surname": str(l.family)})
	return out


# --- vecchi salvataggi ----------------------------------------------------------------

## I 4 slot (e il vecchio salvataggio unico) diventano famiglie su lotti liberi a caso.
## I file originali restano nella loro cartella.
static func _migrate_slots() -> void:
	if bool(data.get("migrated", false)):
		return
	data.migrated = true
	var files: Array = []
	for s in range(1, Game.SLOTS + 1):
		var p := Game.slot_path(s)
		if FileAccess.file_exists(p):
			files.append(p)
	if FileAccess.file_exists(Game.OLD_SAVE):
		files.append(Game.OLD_SAVE)
	for p in files:
		var free := free_lots()
		if free.is_empty():
			break
		var parsed = JSON.parse_string(FileAccess.get_file_as_string(p))
		if not parsed is Dictionary or parsed.get("sims", []).is_empty():
			continue
		var l: Dictionary = free.pick_random()
		var surname := random_surname()
		write_lot(int(l.id), parsed, surname)
	data.last = -1
	save_index()
