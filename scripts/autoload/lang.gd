extends Node
## Lingua del gioco (italiano o inglese).
##
## Il gioco è scritto in italiano; data/lingue/en.json contiene le traduzioni
## (frase italiana -> frase inglese, anche con i segnaposto %s/%d).
## - Le scritte fisse di menù e interfaccia si traducono da sole (traduzione
##   automatica dei Control di Godot).
## - I testi composti (notifiche, menù a torta, code d'azione, giornale...)
##   passano da t(), che riconosce anche le frasi con dentro nomi e numeri.

signal changed(lang: String)

const LANGS := ["it", "en"]
const LABELS := {"it": "Italiano", "en": "English"}

var current := "it"
var _exact: Dictionary = {}          # frase senza segnaposto -> traduzione
var _templates: Array = []           # [regex, traduzione, [tipi dei segnaposto]]
var _pieces: Array = []              # frasi lunghe da sostituire anche dentro testi più grandi
var _cache: Dictionary = {}
var _translation: Translation


func _ready() -> void:
	_load("en")
	var cfg := ConfigFile.new()
	if cfg.load("user://impostazioni.cfg") == OK:
		current = str(cfg.get_value("gioco", "lingua", "it"))
	_apply()


func set_language(l: String) -> void:
	if not LANGS.has(l) or l == current:
		return
	current = l
	_cache.clear()
	_apply()
	var cfg := ConfigFile.new()
	cfg.load("user://impostazioni.cfg")
	cfg.set_value("gioco", "lingua", l)
	cfg.save("user://impostazioni.cfg")
	changed.emit(l)


func _apply() -> void:
	TranslationServer.set_locale("en" if current == "en" else "it")


func _load(code: String) -> void:
	var f := FileAccess.open("res://data/lingue/%s.json" % code, FileAccess.READ)
	if f == null:
		return
	var data = JSON.parse_string(f.get_as_text())
	if not data is Dictionary:
		return
	_translation = Translation.new()
	_translation.locale = code
	for it in data:
		var en: String = data[it]
		if it.contains("%"):
			var re := RegEx.new()
			var pat := "^" + _escape(it).replace("%s", "(.+?)").replace("%d", "(-?\\d+)") + "$"
			pat = pat.replace("%%", "%")
			if re.compile(pat) == OK:
				# quanto testo "vero" c'è oltre ai segnaposto: i modelli quasi vuoti
				# (es. "%s con %s") valgono solo per pezzi corti come i nomi
				var lit: int = str(it).replace("%s", "").replace("%d", "").length()
				_templates.append([re, en, lit])
		else:
			_exact[it] = en
			_translation.add_message(it, en)
			if it.length() >= 18:
				_pieces.append([it, en])
	_pieces.sort_custom(func(a, b): return a[0].length() > b[0].length())
	# prima i modelli più lunghi (più specifici)
	_templates.sort_custom(func(a, b): return a[2] > b[2])
	TranslationServer.add_translation(_translation)


static func _escape(s: String) -> String:
	var out := ""
	for ch in s:
		if "\\.^$|?*+()[]{}".contains(ch):
			out += "\\" + ch
		else:
			out += ch
	return out


## Traduce un testo (anche composto) nella lingua attuale.
func t(s: String) -> String:
	if current == "it" or s == "":
		return s
	if _cache.has(s):
		return _cache[s]
	var r := _translate(s, 0)
	if _cache.size() > 4000:
		_cache.clear()
	_cache[s] = r
	return r


func _translate(s: String, depth: int) -> String:
	if _exact.has(s):
		return _exact[s]
	if s.length() > 2 and s.begins_with("(") and s.ends_with(")"):
		return "(" + _translate(s.substr(1, s.length() - 2), depth) + ")"
	# frase con la prima lettera minuscola (es. un desiderio citato a metà frase)
	if s.length() > 1:
		var cap := s[0].to_upper() + s.substr(1)
		if _exact.has(cap):
			var e: String = _exact[cap]
			return e[0].to_lower() + e.substr(1)
	if depth < 2:
		# una frase nota che copre quasi tutto il testo vince sui modelli generici
		for p in _pieces:
			if p[0].length() >= s.length() * 0.6 and s.contains(p[0]):
				return s.replace(p[0], p[1])
		for tp in _templates:
			var m: RegExMatch = tp[0].search(s)
			if m:
				if tp[2] < 10:
					var too_long := false
					for gi in range(1, m.get_group_count() + 1):
						if m.get_string(gi).length() > 28:
							too_long = true
					if too_long:
						continue
				var args: Array = []
				for i in range(1, m.get_group_count() + 1):
					args.append(_translate(m.get_string(i), depth + 1))
				var en: String = tp[1]
				var out := ""
				var k := 0
				var i := 0
				while i < en.length():
					if en[i] == "%" and i + 1 < en.length() and (en[i + 1] == "s" or en[i + 1] == "d"):
						out += str(args[k]) if k < args.size() else ""
						k += 1
						i += 2
					elif en[i] == "%" and i + 1 < en.length() and en[i + 1] == "%":
						out += "%"
						i += 2
					else:
						out += en[i]
						i += 1
				return out
	# testi che contengono frasi note (es. "Gino" + causa della morte)
	var r := s
	for p in _pieces:
		if r.contains(p[0]):
			r = r.replace(p[0], p[1])
	return r
