class_name HorrorDirector
extends Node3D
## Il regista dell'orrore. Tiene il livello di tensione ("dread"), che sale
## ogni giorno e con le azioni proibite (numeri sconosciuti, deep web, il
## vecchio diario, lo specchio alle 3, il telescopio di notte, la frequenza
## vuota). Con la tensione crescono le piccole stranezze; superata una soglia
## programma uno dei quattro eventi maggiori. Ritmo: crescendo lento.

signal event_started(id: String)
signal event_ended(id: String)

const MAJOR: Array[String] = ["eternal_night", "alien_invasion", "haunting", "doppelganger"]
const START_HOUR := {"eternal_night": 21, "alien_invasion": 23, "haunting": 0, "doppelganger": 23}
const EARLIEST_DAY := 2            # nessun evento maggiore spontaneo prima del giorno 3
const DAILY_DREAD := 9.0
const MAJOR_THRESHOLD := 45.0
const MAX_EVENT_MIN := 18.0 * 60.0     # nessun evento dura più di così, qualunque cosa succeda
const GAP_MIN := 2.0 * 1440.0          # pausa minima tra la fine di un evento e il successivo
const GAP_RANDOM := 1.0 * 1440.0       # + fino a un giorno in più, a caso
const QUIET_AFTER := 6.0 * 60.0        # dopo un evento, qualche ora senza stranezze

const WHISPERS := [
	"Senti dei passi in soffitta. Non avete una soffitta.",
	"Qualcuno ha bussato tre volte alla porta. Fuori non c'è nessuno.",
	"Il frigorifero è pieno di terra umida.",
	"%s giura di aver sentito %s chiamare dal giardino. Ma %s era in casa.",
	"Sullo specchio del bagno c'è scritto NON DORMIRE.",
	"Il cane dei vicini abbaia verso la vostra finestra da un'ora. I vicini non hanno un cane.",
	"Nella cassetta della posta c'è una foto di %s che dorme. Scattata da dentro casa.",
	"Il telefono ha squillato una volta sola. Sul display: il vostro numero.",
	"Le tende si muovono. Le finestre sono chiuse.",
]

const SPECIAL_LORE := {
	"haunting": ["Una voce dall'altra parte del telefono ripete il tuo indirizzo, poi ride.", "Il diario dice: \"Lei è ancora qui. Non dormite alle tre.\""],
	"doppelganger": ["Tra le foto di uno sconosciuto online c'è una foto di %s, presa ieri. Di spalle.", "Per un istante, il riflesso ha sorriso un secondo dopo."],
	"alien_invasion": ["Nel telescopio, una stella si è mossa. Poi un'altra. Poi si sono girate verso di te."],
	"eternal_night": ["Dalla radio, tra le scariche, una folla che sussurra il nome della via."],
}

var lot: Lot
var camera: CameraRig
var audio: DroneAudio
var dread: float = 0.0
var pending: String = ""
var used: Array = []
var cooldown_until: float = 0.0
var active: HorrorEvent = null
var active_since: float = 0.0
var last_event: String = ""
var last_event_at: float = -99999.0
var quiet_until: float = 0.0
var forced_night: bool = false
var blackout_until: float = -1.0
var _timed_screens: Array = []       # [Furniture, minuto di spegnimento]
var _watchers: Array = []            # [entità, minuto di sparizione]
var _respawn: Callable                # (name, look, cell) -> Sim, fornita da main
var _postponed := false
var jumpscare: Jumpscare
var followup_data: Dictionary = {}     # per il sosia che "torna" dopo gli alieni
var mirror_data: Dictionary = {}       # per lo skinwalker che esce dallo specchio


func setup(l: Lot, c: CameraRig, respawn: Callable) -> void:
	lot = l
	camera = c
	_respawn = respawn
	audio = DroneAudio.new()
	add_child(audio)
	jumpscare = Jumpscare.new()
	jumpscare.camera = c
	add_child(jumpscare)


func reset() -> void:
	if active:
		active.finish()
		active.queue_free()
		active = null
	dread = 0.0
	pending = ""
	_postponed = false
	used.clear()
	cooldown_until = 0.0
	last_event = ""
	quiet_until = 0.0
	forced_night = false
	blackout_until = -1.0
	Game.clock_glitch = false
	for w in _watchers:
		if is_instance_valid(w[0]):
			w[0].queue_free()
	_watchers.clear()
	_timed_screens.clear()


# --- orologio ----------------------------------------------------------------

func on_hour(day: int, hour: int) -> void:
	if hour == 0:
		_midnight_chime(day)
	if active:
		active.on_hour(day, hour)
		return
	if hour == 0:
		dread += DAILY_DREAD
	# piccole stranezze: più frequenti con la tensione e di notte
	var night := hour >= 21 or hour < 6
	var p := (0.02 + dread / 100.0 * 0.22) * (1.6 if night else 1.0)
	if Inquietudini.late_night():
		p *= 1.8      # alle tre di notte vere succede di più
	if dread >= 8.0 and Game.minutes >= quiet_until and randf() < p:
		minor_event()
	# programmazione di un evento maggiore (mai prima della fine della pausa)
	if pending == "" and hour == 12 and day >= EARLIEST_DAY and Game.minutes >= cooldown_until and dread >= MAJOR_THRESHOLD:
		if randf() < (dread - 30.0) / 60.0:
			pending = _pick_major()
	if pending != "" and Game.minutes >= cooldown_until and (hour == START_HOUR[pending] or _postponed):
		if someone_home():
			_postponed = false
			start_event(pending)
		else:
			_postponed = true   # nessuno in casa: l'evento aspetta che qualcuno torni


func _pick_major() -> String:
	var left := MAJOR.filter(func(m): return not used.has(m))
	if left.is_empty():
		used.clear()
		left = MAJOR.filter(func(m): return m != last_event)   # mai lo stesso due volte di fila
	if Inquietudini.late_night() and left.has("haunting") and randf() < 0.6:
		return "haunting"
	return left.pick_random()


func tick(dm: float) -> void:
	if active:
		active.tick(dm)
		# rete di sicurezza: ogni evento si chiude da solo, anche se qualcosa va storto
		var cap: float = active.max_minutes() if active.has_method("max_minutes") else MAX_EVENT_MIN
		if not active.over and (Game.minutes >= active.ends_at + 30.0 or Game.minutes - active_since >= cap):
			active.over = true
		if active.over:
			end_event()
	for t in _timed_screens.duplicate():
		if Game.minutes >= t[1]:
			if is_instance_valid(t[0]) and t[0].user == null:
				t[0].set_active(false)
			_timed_screens.erase(t)
	for w in _watchers.duplicate():
		if not is_instance_valid(w[0]):
			_watchers.erase(w)
			continue
		var s = _nearest(w[0].position)
		if s:
			w[0].face(s.global_position)
		if Game.minutes >= w[1]:
			w[0].fade_out(0.6)
			_watchers.erase(w)
	audio.intensity = clampf(dread / 100.0 * 0.55 + (0.45 if active else 0.0), 0.0, 1.0)


# --- eventi maggiori ---------------------------------------------------------

## C'è almeno un Sim sul lotto (non al lavoro)?
func someone_home() -> bool:
	for s in Game.sims:
		if not s.dead and not s.at_work:
			return true
	return false


## Le notizie sulle stranezze arrivano solo se qualcuno è in casa a notarle.
func _note(text: String) -> void:
	if someone_home():
		Game.notify(text)


func start_event(id: String, resume_until: float = -1.0, force: bool = false) -> void:
	if active:
		return
	if resume_until < 0.0 and not force and not someone_home():
		pending = id
		_postponed = true
		return
	# il fantasma arriva solo di notte: se è giorno aspetta la mezzanotte
	if id == "haunting" and resume_until < 0.0 and not force:
		var h := Game.hour_f()
		if h >= 2.5 and h < 22.0:
			pending = id
			_postponed = false
			return
	var ev: HorrorEvent
	var returned: Dictionary = followup_data
	followup_data = {}
	match id:
		"eternal_night":
			ev = EventEternalNight.new()
		"alien_invasion":
			ev = EventAlienInvasion.new()
		"haunting":
			ev = EventHaunting.new()
		"doppelganger":
			ev = EventDoppelganger.new()
			(ev as EventDoppelganger).returned = returned
			if not mirror_data.is_empty():
				(ev as EventDoppelganger).mirror_sim = mirror_data.sim
				(ev as EventDoppelganger).mirror = mirror_data.mirror
		"mezzanotte":
			ev = EventMezzanotte.new()
		_:
			return
	pending = ""
	_postponed = false
	add_child(ev)
	ev.setup(self, lot, camera)
	active = ev
	active_since = Game.minutes
	if resume_until > 0.0:
		var cap: float = ev.max_minutes() if ev.has_method("max_minutes") else MAX_EVENT_MIN
		resume_until = minf(resume_until, Game.minutes + cap)
	ev.start(resume_until)
	if not used.has(id):
		used.append(id)
	sting()
	if Game.mode != "live":
		Game.mode = "live"
		Game.mode_changed.emit("live")
	event_started.emit(id)


func end_event() -> void:
	if active == null:
		return
	var id := active.id
	active.finish()
	var follow: String = active.get_meta("followup", "")
	active.queue_free()
	active = null
	_survived(id)
	if follow != "":
		# un evento che ne genera un altro (il rapito che "torna"): niente pausa
		event_ended.emit(id)
		start_event(follow, -1.0, true)
		return
	dread = maxf(10.0, dread - 40.0)
	cooldown_until = Game.minutes + GAP_MIN + randf() * GAP_RANDOM
	quiet_until = Game.minutes + QUIET_AFTER
	last_event = id
	last_event_at = Game.minutes
	pending = ""
	_postponed = false
	blackout_until = -1.0
	event_ended.emit(id)


## A mezzanotte ogni orologio a pendolo batte dodici rintocchi. Raramente,
## all'ultimo, esce il Signor Mezzanotte.
const MEZZANOTTE_CHANCE := 0.07


func _midnight_chime(day: int) -> void:
	var clocks := lot.furniture.filter(func(f): return f.def_id == "pendolo")
	if clocks.is_empty():
		return
	for c in clocks:
		var ch := ClockChime.new()
		add_child(ch)
		ch.global_position = c.global_position + Vector3(0, 1.6, 0)
	if active == null and day >= 2 and Game.minutes >= cooldown_until and randf() < MEZZANOTTE_CHANCE and someone_home():
		start_event("mezzanotte", -1.0, true)


func _survived(id: String) -> void:
	var names := {"eternal_night": "Notte eterna", "alien_invasion": "Invasione aliena", "haunting": "Casa infestata", "doppelganger": "L'altro", "mezzanotte": "Il Signor Mezzanotte"}
	for s in Game.sims:
		if not s.dead and not s.is_fake and not s.npc:
			SimLife.bump(s, "eventi")
			SimLife.remember(s, "È sopravvissuto: %s." % names.get(id, id), true)


func active_id() -> String:
	return active.id if active else ""


# --- azioni dei Sim ----------------------------------------------------------

## Chiamato quando un Sim finisce un'azione con "special".
func on_special(sim: Sim, special: String) -> void:
	if special == "exorcism":
		if active is EventHaunting:
			active.exorcise(sim)
		return
	if not special.begins_with("horror:"):
		return
	var id := special.substr(7)
	var h := Game.hour_f()
	var night := h >= 21.0 or h < 5.0
	var chance := 0.25 + dread / 200.0
	match id:
		"alien_invasion", "eternal_night":
			if not night:
				chance *= 0.3
		"doppelganger":
			if h >= 3.0 and h < 4.0:
				chance = 1.0
	dread += 12.0
	var lore: Array = SPECIAL_LORE.get(id, [])
	if not lore.is_empty():
		var line: String = lore.pick_random()
		Game.notify(line % sim.sim_name if line.contains("%s") else line)
	if active == null and pending == "" and Game.day() >= 1 and randf() < chance:
		pending = id


func on_rescue(by: Sim, target: Sim) -> void:
	if active is EventAlienInvasion:
		active.rescue(target)
	elif target.is_stunned():
		target.interrupt()
	by.speak("hold", 10.0)


## Il riflesso esce dallo specchio: lo skinwalker prende la faccia di chi ci parlava.
func skinwalker_from_mirror(sim: Sim, mirror: Furniture) -> void:
	if active:
		return
	mirror_data = {"sim": sim, "mirror": mirror}
	start_event("doppelganger", -1.0, true)
	mirror_data = {}


func on_banish(by: Sim, target: Sim) -> void:
	if active is EventDoppelganger:
		active.banish(by, target)


# --- piccoli eventi ----------------------------------------------------------

func minor_event() -> void:
	var kinds := ["flicker", "screen", "phone", "moved", "watcher", "whisper", "cold"]
	match kinds.pick_random():
		"flicker":
			blackout(10.0)
			_note("Le luci tremolano per qualche minuto.")
		"screen":
			poltergeist()
		"phone":
			_note("Il telefono squilla alle %s. Dall'altra parte, solo un respiro." % Game.clock_text().substr(4))
		"moved":
			_move_something()
		"watcher":
			_spawn_watcher()
		"whisper":
			_whisper()
		"cold":
			for s in Game.sims:
				if not s.at_work:
					s.needs.comfort = maxf(0.0, s.needs.comfort - 15.0)
			_note("Un'ondata di gelo attraversa la casa.")


func poltergeist() -> void:
	var screens := lot.furniture.filter(func(f): return f.has_screen() and f.user == null and not f.is_active())
	if screens.is_empty():
		_move_something()
		return
	var f: Furniture = screens.pick_random()
	f.set_active(true)
	_timed_screens.append([f, Game.minutes + 40.0])
	_note("%s si è acceso da solo." % f.def.name)


func blackout(minutes: float) -> void:
	blackout_until = Game.minutes + minutes


func is_blackout() -> bool:
	return Game.minutes < blackout_until


func _move_something() -> void:
	var cands := lot.furniture.filter(func(f): return f.user == null and f.def_id != "lapide")
	cands.shuffle()
	for f in cands:
		var r: int = (f.rot + 1 + randi() % 3) % 4
		var id: String = f.def_id
		var a: Vector2i = f.anchor
		if lot.placement_error(id, a, r, f) == "":
			lot.remove_furniture(f)
			lot.place_furniture(id, a, r)
			_note("Qualcuno ha girato %s. Nessuno l'ha toccato." % Catalog.DEFS[id].name.to_lower())
			return


func _spawn_watcher() -> void:
	for i in 60:
		var c := Vector2i(randi() % Lot.SIZE.x, randi() % Lot.SIZE.y)
		if not lot.is_walkable(c) or lot.is_indoor(c):
			continue
		var s = _nearest(Lot.cell_center(c))
		if s and Vector2(c).distance_to(Vector2(s.cell)) < 8.0:
			continue
		var e := HorrorFactory.shadow_figure(lot)
		add_child(e)
		e.position = Lot.cell_center(c)
		_watchers.append([e, Game.minutes + randf_range(15.0, 35.0)])
		if Game.hour_f() >= 20.0 or Game.hour_f() < 6.0:
			_note("C'è qualcuno fermo in giardino. Guarda verso la casa.")
		return


func _whisper() -> void:
	var names: Array = Game.sims.map(func(s): return s.sim_name)
	if names.is_empty():
		return
	names.shuffle()
	var line: String = WHISPERS.pick_random()
	var n := line.count("%s")
	var other: String = names[1 % names.size()]
	var args: Array = [names[0], other, other].slice(0, n)
	_note(line % args if n > 0 else line)


func _nearest(p: Vector3) -> Sim:
	var best: Sim = null
	var bd := INF
	for s in Game.sims:
		if s.dead or not s.visible:
			continue
		var d := p.distance_to(s.position)
		if d < bd:
			bd = d
			best = s
	return best


func sting() -> void:
	audio.sting()


## Spavento a tutto schermo per il giocatore (rispetta l'opzione dei jumpscare).
func scare_player() -> void:
	audio.sting()
	jumpscare.play()


# --- utilità per gli eventi --------------------------------------------------

## Un Sim che non fa parte della famiglia (vicino, sosia): non si controlla.
func spawn_npc(n: String, look: Dictionary, c: Vector2i) -> Sim:
	var s := Sim.new()
	s.name = "PNG_" + n
	s.npc = true
	s.invited = false        # da fuori non entra in casa finché non lo si invita
	get_parent().add_child(s)
	s.setup(n, look, lot, c)
	return s


func respawn_sim(n: String, look: Dictionary, c: Vector2i) -> Sim:
	return _respawn.call(n, look, c)


func memorial(n: String) -> void:
	lot.place_gravestone(Lot.STOP_CELL - Vector2i(0, 2), n)


## Valori per l'atmosfera (nebbia e colori), letti da main.
func fog_density() -> float:
	return dread / 100.0 * 0.02 + (0.025 if active else 0.0)


func saturation() -> float:
	return clampf(1.0 - dread / 100.0 * 0.35 - (0.2 if active else 0.0), 0.35, 1.0)


# --- salvataggio -------------------------------------------------------------

func serialize() -> Dictionary:
	return {"dread": dread, "pending": pending, "used": used, "cooldown_until": cooldown_until,
		"last": last_event, "last_at": last_event_at, "quiet_until": quiet_until,
		"active": active_id(), "active_until": active.ends_at if active else 0.0}


func deserialize(d: Dictionary) -> void:
	reset()
	dread = float(d.get("dread", 0.0))
	pending = str(d.get("pending", ""))
	used = d.get("used", [])
	cooldown_until = float(d.get("cooldown_until", 0.0))
	last_event = str(d.get("last", ""))
	last_event_at = float(d.get("last_at", -99999.0))
	quiet_until = float(d.get("quiet_until", 0.0))
	var act := str(d.get("active", ""))
	if act != "":
		start_event(act, float(d.get("active_until", Game.minutes + 60.0)))
