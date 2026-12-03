class_name Lingua
extends RefCounted
## Il Popolese, la lingua dei Sim. Vocabolario e frasi stanno in
## data/lingua.json; la voce si costruisce unendo le sillabe registrate
## (sintetizzate da tools/genera_audio.py) con l'intonazione giusta:
## le domande salgono, le esclamazioni scendono.

const DATA_PATH := "res://data/lingua.json"
const VOICE_DIR := "res://assets/audio/voce/%s_%s.wav"
const VOICE_DIR_F := "res://assets/audio/voce_f/%s_%s.wav"
const RATE := 22050

static var _data: Dictionary = {}
static var _pcm: Dictionary = {}


static func data() -> Dictionary:
	if _data.is_empty():
		var txt := FileAccess.get_file_as_string(DATA_PATH)
		var parsed = JSON.parse_string(txt)
		_data = parsed if parsed is Dictionary else {"parole": {}, "frasi": {}}
	return _data


static func has_phrase(key: String) -> bool:
	return data().frasi.has(key)


## Una frase a caso fra le varianti: {"pop": ..., "ita": ...}
static func phrase(key: String) -> Dictionary:
	var arr: Array = data().frasi.get(key, [])
	return arr.pick_random() if not arr.is_empty() else {}


static func meaning(word: String) -> String:
	var w: Dictionary = data().parole.get(word, {})
	return w.get("significato", "")


## Testo da mostrare nel fumetto (al contrario per il sosia).
static func display(ph: Dictionary, reverse: bool = false) -> String:
	var t: String = ph.get("pop", "")
	if not reverse:
		return t
	var words := t.split(" ", false)
	words.reverse()
	var out: Array[String] = []
	for w in words:
		out.append(w.reverse())
	return " ".join(out)


static func stream_for(ph: Dictionary, reverse: bool = false, female: bool = false) -> AudioStreamWAV:
	var bytes := PackedByteArray()
	var tokens: PackedStringArray = str(ph.get("pop", "")).split(" ", false)
	for tok in tokens:
		var word := tok.replace("!", "").replace("?", "").replace(".", "").replace(",", "")
		var tone := ""
		if tok.contains("?"):
			tone = "r"
		elif tok.contains("!") or tok.contains("."):
			tone = "d"
		var w: Dictionary = data().parole.get(word, {})
		var syl: Array = w.get("sillabe", [])
		for i in syl.size():
			var t := "f"
			if i == syl.size() - 1 and tone != "":
				t = tone
			elif syl.size() > 1 and i == 0:
				t = ["f", "r"].pick_random() if randf() < 0.3 else "f"
			bytes.append_array(_syllable(syl[i], t, female))
		var pause := 0.06
		if tok.ends_with("..."):
			pause = 0.32
		elif tok.ends_with(",") or tok.ends_with("!") or tok.ends_with("?"):
			pause = 0.14
		bytes.append_array(_silence(pause))
	if reverse:
		bytes = _reverse16(bytes)
	var s := AudioStreamWAV.new()
	s.format = AudioStreamWAV.FORMAT_16_BITS
	s.mix_rate = RATE
	s.stereo = false
	s.data = bytes
	return s


## Intonazione della voce di un Sim: grave per gli uomini, acuta per le donne,
## più tremula per i fifoni. Stabile per lo stesso nome.
static func voice_pitch(look: Dictionary, name: String) -> float:
	var rng := RandomNumberGenerator.new()
	rng.seed = hash(name)
	# i due banchi (maschile e femminile) hanno già l'altezza giusta: qui solo piccole
	# variazioni, così la velocità del parlato resta la stessa per tutti
	var p := 1.0 + rng.randf_range(-0.06, 0.06)
	match look.get("trait", "normale"):
		"coraggioso":
			p -= 0.04
		"fifone":
			p += 0.05
	return p


static func is_female(look: Dictionary) -> bool:
	return look.get("sex", "uomo") != "uomo"


## Timbro personale stabile: "" normale, "roca", "nasale", "dolce" (bus audio dedicati).
static func voice_bus(name: String) -> String:
	return ["Voci", "Voci_roca", "Voci_nasale", "Voci_dolce"][absi(hash(name + "timbro")) % 4]


static func _syllable(s: String, tone: String, female: bool = false) -> PackedByteArray:
	var key := "%s_%s_%s" % [s, tone, female]
	if not _pcm.has(key):
		var path := (VOICE_DIR_F if female else VOICE_DIR) % [s, tone]
		var st = load(path) if ResourceLoader.exists(path) else null
		_pcm[key] = st.data if st is AudioStreamWAV else PackedByteArray()
	return _pcm[key]


static func _silence(secs: float) -> PackedByteArray:
	var b := PackedByteArray()
	b.resize(int(secs * RATE) * 2)
	b.fill(0)
	return b


static func _reverse16(b: PackedByteArray) -> PackedByteArray:
	var n := b.size() / 2
	var out := PackedByteArray()
	out.resize(n * 2)
	for i in n:
		out.encode_s16(i * 2, b.decode_s16((n - 1 - i) * 2))
	return out
