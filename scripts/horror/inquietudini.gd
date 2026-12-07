class_name Inquietudini
extends Node
## Piccoli dettagli inquietanti che non sono "eventi": succedono ai margini,
## di rado, e crescono con i giorni, il declino del mondo e la mente fragile.
##  - alle 3-4 di notte VERE i Sim se ne accorgono, e il fantasma è più probabile
##  - in pausa troppo a lungo, i Sim si girano lentamente verso la telecamera
##  - per un fotogramma: figure nere o il mostro dell'ultimo evento
##  - notifiche di nessuno, che spariscono subito
##  - passi in casa quando tutti sono fermi
##  - a declino avanzato il telefono squilla da solo: un vicino che non risponde più
##  - la radio dello stereo: chiacchiere, poi notizie, poi il segnale d'emergenza;
##    dopo, i lampioni della strada si spengono per sempre
##  - i salvataggi cambiano: ricaricando dopo una morte compare qualcosa in più

const GHOST_NOTES := ["Ti vediamo.", "Siamo in cucina.", "Non sei solo.", "Chi c'è dietro di te?", "Spegni.",
	"Ci manchi.", "Apri.", "Siamo già dentro.", "Non guardare la finestra.", "Ora dormono."]
const RADIO_NORMAL := [
	"Buongiorno e buon ascolto da Radio Sei Sedici: oggi sole su tutta la regione.",
	"Traffico regolare in tangenziale, qualche rallentamento in centro.",
	"E ora un po' di musica, per chi è a casa.",
	"Ricordiamo la sagra del paese questo fine settimana: porchetta e ballo liscio.",
	"Il sindaco inaugura la nuova rotatoria. Applausi.",
]
const RADIO_DECLINE := [
	"Le autorità invitano a non uscire dopo il tramonto. È solo una precauzione.",
	"Si cercano informazioni su alcune persone scomparse nel quartiere nord.",
	"Il servizio di autobus è sospeso fino a nuovo avviso.",
	"Non aprite la porta a chi dice di essere un vostro familiare. Ripeto: non aprite.",
	"I negozi del centro restano chiusi. Razionate le provviste.",
	"Abbiamo perso il contatto con la redazione. Restiamo in onda finché possiamo.",
]
const RADIO_END := [
	"...c'è qualcuno? Se ci sentite, accendete una luce...",
	"...siamo rimasti in due, qui in studio. L'altro non parla più...",
	"...non è il sole quello che sorge...",
]

var main: Node
var _overlay: Control
var _flash_kind := ""
var _flash_left := 0.0
var _rt := 0.0
var _late_hour := -1
var _pause_t := 0.0
var _turned: Dictionary = {}          # Sim -> rotazione originale
var _ring: AudioStreamPlayer3D
var _ring_until := -1.0
var _ring_from := ""
var _street: Array = []               # lampioni: [{"node", "light", "bulb"}]


func setup(m: Node) -> void:
	main = m
	var layer := CanvasLayer.new()
	layer.layer = 30
	add_child(layer)
	_overlay = Control.new()
	_overlay.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_overlay.draw.connect(_draw_flash)
	layer.add_child(_overlay)
	_overlay.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	_build_street_lamps()


## Le 3 di notte, sull'orologio del computer di chi gioca.
static func late_night() -> bool:
	return Time.get_datetime_dict_from_system().hour == 3


func _alive() -> Array:
	return Game.sims.filter(func(s): return not s.dead and not s.npc and not s.is_fake and s.visible)


func _playing() -> bool:
	return main != null and not main.title and not main._cas and not Game.sims.is_empty()


# --- tempo reale ---------------------------------------------------------------

func _process(delta: float) -> void:
	if _flash_left > 0.0:
		_flash_left -= delta
		if _flash_left <= 0.0:
			_flash_kind = ""
			_overlay.queue_redraw()
	if not _playing():
		return
	_pause_stare(delta)
	_pause_flash(delta)
	if Game.speed == 0:
		return
	_rt += delta
	if _rt < 1.0:
		return
	_rt = 0.0
	var dread := _dread()
	# notifiche di nessuno
	if dread > 0.02 and randf() < 0.0003 + dread * 0.0012:
		ghost_note()
	# alle tre di notte (vere)
	var h: int = Time.get_datetime_dict_from_system().hour
	if h == 3 and _late_hour != h:
		_late_hour = h
		var who := _alive()
		if not who.is_empty():
			var s: Sim = who.pick_random()
			s.speak("late", 10.0)
			Game.notify("%s guarda verso di te. «È tardi anche lì, vero?»" % s.sim_name)
	elif h != 3:
		_late_hour = -1
	_ring_tick()


## Quanto è "brutta" la situazione, 0..1: maledizioni, mondo fuori, mente fragile.
func _dread() -> float:
	var t: float = Game.director.dread / 100.0 if Game.director else 0.0
	var d := (1.0 - Game.society()) * 0.5 + t * 0.4
	d += clampf((50.0 - _min_sanity()) / 50.0, 0.0, 1.0) * 0.4
	return clampf(d, 0.0, 1.0)


func _min_sanity() -> float:
	var m := 100.0
	for s in _alive():
		m = minf(m, s.sanity)
	return m


# --- in pausa troppo a lungo ------------------------------------------------------

func _pause_stare(delta: float) -> void:
	var paused: bool = main.pause_menu.visible and not main.pause_menu._from_title
	if paused:
		_pause_t += delta
		if _pause_t > 25.0 and (Game.day() >= 3 or _min_sanity() < 70.0):
			var cam := get_viewport().get_camera_3d()
			if cam == null:
				return
			for s in _alive():
				if not _turned.has(s):
					_turned[s] = s.rotation.y
				var to: Vector3 = cam.global_position - s.global_position
				var want := atan2(to.x, to.z)
				s.rotation.y = rotate_toward(s.rotation.y, want, delta * 0.18)
		return
	_pause_t = 0.0
	if _turned.is_empty():
		return
	# ripresa: tornano lentamente come se niente fosse
	var done := true
	for s in _turned.keys():
		if not is_instance_valid(s):
			continue
		s.rotation.y = rotate_toward(s.rotation.y, float(_turned[s]), delta * 1.1)
		if absf(angle_difference(s.rotation.y, float(_turned[s]))) > 0.01:
			done = false
	if done:
		_turned.clear()


func is_staring() -> bool:
	return not _turned.is_empty()


# --- un fotogramma -----------------------------------------------------------

## Il lampo compare solo col menù di pausa aperto: un fotogramma (o due) di
## un'altra immagine, al posto del menù. Raro all'inizio, più spesso col tempo.
var _pf_t := 0.0


func _pause_flash(delta: float) -> void:
	if not main.pause_menu.visible or main.pause_menu._from_title:
		return
	_pf_t += delta
	if _pf_t < 1.0:
		return
	_pf_t = 0.0
	var event_on: bool = Game.director != null and Game.director.active != null
	var p := 0.004 + Game.day() * 0.0012
	if event_on:
		p *= 3.0
	if _min_sanity() < 35.0:
		p *= 3.0
	if randf() < p:
		flash("", randf_range(0.04, 0.09))


func flash(kind: String = "", secs: float = 0.05) -> void:
	if kind == "":
		var last: String = Game.director.last_event if Game.director else ""
		kind = "figures"
		if last in ["haunting", "alien_invasion", "mezzanotte"] and randf() < 0.55:
			kind = last
	_flash_kind = kind
	_flash_left = secs
	_overlay.queue_redraw()


func _draw_flash() -> void:
	if _flash_kind == "":
		return
	var vs := _overlay.size
	var rng := RandomNumberGenerator.new()
	rng.seed = Time.get_ticks_msec()
	# sfondo diverso: rosso scurissimo, righe di scansione, rumore, vignetta
	_overlay.draw_rect(Rect2(Vector2.ZERO, vs), Color(0.07, 0.0, 0.01, 1.0))
	for y in range(0, int(vs.y), 3):
		_overlay.draw_rect(Rect2(0, y, vs.x, 1), Color(0.25, 0.02, 0.03, 0.35 + rng.randf() * 0.2))
	for i in 260:
		var p := Vector2(rng.randf() * vs.x, rng.randf() * vs.y)
		_overlay.draw_rect(Rect2(p, Vector2(rng.randf_range(2, 9), 2)), Color(0.9, 0.85, 0.8, rng.randf_range(0.05, 0.3)))
	for k in 6:
		_overlay.draw_circle(vs * 0.5, vs.length() * (0.75 - k * 0.04), Color(0, 0, 0, 0.0), false, 40.0)
	match _flash_kind:
		"figures":
			# una folla nera vicinissima, con gli occhi bianchi; una in primo piano
			for i in rng.randi_range(5, 9):
				var x := rng.randf_range(0.03, 0.97) * vs.x
				var h := rng.randf_range(0.45, 0.8) * vs.y
				_figure(Vector2(x, vs.y * 1.02), h, Color(0, 0, 0, 1), false, true)
			_figure(Vector2(vs.x * rng.randf_range(0.4, 0.6), vs.y * 1.35), vs.y * 1.6, Color(0, 0, 0, 1), false, true)
		"haunting":
			var c := Vector2(vs.x * rng.randf_range(0.35, 0.65), vs.y * 0.55)
			var h := vs.y * 1.1
			var pts := PackedVector2Array()
			for i in 24:
				var a := PI + PI * i / 23.0
				pts.append(c + Vector2(cos(a) * h * 0.22, sin(a) * h * 0.25 - h * 0.25))
			for i in 9:
				pts.append(c + Vector2(h * 0.22 - i * h * 0.055, h * 0.45 + (0.05 if i % 2 else -0.03) * h))
			_overlay.draw_colored_polygon(pts, Color(0.78, 0.8, 0.84, 0.92))
			for ex in [-0.07, 0.07]:
				_overlay.draw_colored_polygon(_oval(c + Vector2(ex * h, -h * 0.29), h * 0.03, h * 0.07), Color(0, 0, 0, 0.95))
				_overlay.draw_line(c + Vector2(ex * h, -h * 0.25), c + Vector2(ex * h * 1.1, -h * 0.12), Color(0, 0, 0, 0.8), 3.0)
			_overlay.draw_colored_polygon(_oval(c + Vector2(0, -h * 0.1), h * 0.04, h * 0.12), Color(0.02, 0, 0, 0.95))
		"alien_invasion":
			var c := Vector2(vs.x * rng.randf_range(0.35, 0.65), vs.y * 0.55)
			var h := vs.y * 1.3
			_overlay.draw_rect(Rect2(c.x - h * 0.06, c.y - h * 0.1, h * 0.12, h * 0.55), Color(0.45, 0.47, 0.5, 0.95))
			_overlay.draw_circle(c + Vector2(0, -h * 0.25), h * 0.17, Color(0.55, 0.57, 0.6, 0.96))
			for ex in [-1.0, 1.0]:
				var e := PackedVector2Array()
				for i in 12:
					var a := TAU * i / 12.0
					e.append(c + Vector2(ex * h * 0.075, -h * 0.26) + Vector2(cos(a) * h * 0.06, sin(a) * h * 0.03).rotated(ex * 0.45))
				_overlay.draw_colored_polygon(e, Color(0, 0, 0, 1))
		"mezzanotte":
			var c := Vector2(vs.x * rng.randf_range(0.35, 0.65), vs.y * 1.2)
			var h := vs.y * 1.5
			_figure(c, h, Color(0.02, 0.02, 0.03, 1.0), true, true)
			_overlay.draw_line(c + Vector2(-h * 0.045, -h * 0.78), c + Vector2(h * 0.045, -h * 0.78), Color(0.9, 0.9, 0.85, 1), 4.0)
	# una scritta che non dovrebbe esserci
	if rng.randf() < 0.35:
		var words := ["TI VEDO", "NON SPEGNERE", "RESTA", "SIAMO QUI", "GIRATI"]
		_overlay.draw_string(ThemeDB.fallback_font, Vector2(vs.x * rng.randf_range(0.1, 0.6), vs.y * rng.randf_range(0.2, 0.8)), words.pick_random(), HORIZONTAL_ALIGNMENT_LEFT, -1, 64, Color(0.85, 0.8, 0.75, 0.9))


func _oval(c: Vector2, rx: float, ry: float) -> PackedVector2Array:
	var pts := PackedVector2Array()
	for i in 16:
		var a := TAU * i / 16.0
		pts.append(c + Vector2(cos(a) * rx, sin(a) * ry))
	return pts


## Sagoma nera: testa, spalle, corpo lungo. Col cilindro, se serve.
func _figure(foot: Vector2, h: float, col: Color, hat: bool = false, eyes: bool = false) -> void:
	var w := h * 0.17
	var body := PackedVector2Array([
		foot + Vector2(-w * 0.35, 0), foot + Vector2(-w * 0.5, -h * 0.55), foot + Vector2(-w * 0.62, -h * 0.72),
		foot + Vector2(-w * 0.25, -h * 0.78), foot + Vector2(w * 0.25, -h * 0.78), foot + Vector2(w * 0.62, -h * 0.72),
		foot + Vector2(w * 0.5, -h * 0.55), foot + Vector2(w * 0.35, 0)])
	_overlay.draw_colored_polygon(body, col)
	_overlay.draw_circle(foot + Vector2(0, -h * 0.84), w * 0.36, col)
	if hat:
		_overlay.draw_rect(Rect2(foot.x - w * 0.55, foot.y - h * 0.9, w * 1.1, h * 0.012), col)
		_overlay.draw_rect(Rect2(foot.x - w * 0.3, foot.y - h * 1.03, w * 0.6, h * 0.13), col)
	# braccia troppo lunghe, fino alle ginocchia
	for side in [-1.0, 1.0]:
		_overlay.draw_line(foot + Vector2(side * w * 0.55, -h * 0.72), foot + Vector2(side * w * 0.8, -h * 0.18), col, w * 0.14)
	if eyes:
		for ex in [-0.12, 0.12]:
			_overlay.draw_circle(foot + Vector2(ex * w, -h * 0.85), w * 0.045, Color(1, 1, 1, 1))


# --- notifiche di nessuno ---------------------------------------------------------

func ghost_note(text: String = "") -> void:
	Game.ghost_note.emit(text if text != "" else GHOST_NOTES.pick_random())


# --- ogni ora di gioco --------------------------------------------------------------

func on_hour(day: int, hour: int) -> void:
	if not _playing():
		return
	_update_street(hour)
	var night := hour >= 22 or hour < 5
	var d := _dread()
	# passi in casa mentre tutti sono fermi (anche nel sonno)
	if d > 0.05 and (night or d > 0.4) and randf() < 0.05 + d * 0.25:
		footsteps()
	# il telefono squilla davvero: amici, numeri sbagliati, sondaggi... e, a declino
	# avanzato, chi non dovrebbe più poter chiamare
	if _ring_until < 0.0:
		var friends := Game.neighbors.filter(func(e): return e.get("phone", false) and not e.get("dead", false))
		if Game.society() < 0.35 and (hour >= 20 or hour < 4) and randf() < 0.12:
			ring("morto")
		elif hour >= 9 and hour <= 21 and not friends.is_empty() and randf() < 0.05 * Game.society() + 0.01:
			ring("vicino", friends.pick_random().name)
		elif hour >= 10 and hour <= 20 and randf() < 0.025:
			ring("sondaggio" if randf() < 0.5 and Game.society() > 0.4 else "sbagliato")
	# fine del declino: il segnale d'emergenza, poi il buio
	if Game.society() <= 0.06 and not Game.emergency_done and hour >= 21:
		emergency_broadcast()


func footsteps() -> void:
	var lot: Lot = main.lot
	var still := _alive().filter(func(s): return s.current == null or s.current.state != "walk")
	if still.is_empty():
		return
	var cells: Array = []
	for c in lot.floors:
		if lot.is_indoor(c):
			cells.append(c)
	if cells.is_empty():
		return
	var c: Vector2i = cells.pick_random()
	Audio.sfx_at(lot, Lot.cell_center(c) + Vector3(0, 0.3, 0), "passi", -4.0, randf_range(0.85, 1.0))
	if randf() < 0.5:
		var s: Sim = still.pick_random()
		if not s.is_sleeping():
			s.speak("who_there", 5.0)


var _ring_kind := "morto"


## Fa squillare il telefono di casa. kind: vicino (con chi), sbagliato, sondaggio,
## muto (solo un respiro), morto (qualcuno che non c'è più), modem e riscatto (l'hacker).
func ring(kind: String = "morto", who: String = "") -> void:
	var phones: Array = main.lot.furniture.filter(func(f): return f.def_id == "telefono")
	if phones.is_empty() or _ring_until > 0.0:
		return
	_ring_kind = kind
	if kind == "morto":
		var gone := Game.neighbors.filter(func(e): return float(e.friend) >= 10.0)
		_ring_from = (gone.pick_random() if not gone.is_empty() else Game.neighbors.pick_random()).name if not Game.neighbors.is_empty() else ""
	else:
		_ring_from = who
	_ring_until = Game.minutes + 25.0
	var ph: Furniture = phones[0]
	_ring = Audio.player_3d("squillo", 2.0)
	ph.add_child(_ring)
	_ring.position = Vector3(0, 0.8, 0)
	_ring.finished.connect(func():
		if _ring and is_instance_valid(_ring) and Game.minutes < _ring_until:
			_ring.play())
	_ring.play()
	Game.notify("Il telefono squilla.")


func is_ringing() -> bool:
	return _ring_until > 0.0


func _ring_tick() -> void:
	if _ring_until > 0.0 and Game.minutes >= _ring_until:
		if _ring_kind == "vicino" and _ring_from != "":
			Game.notify("Chiamata persa: %s." % _ring_from)
		_stop_ring()


func _stop_ring() -> void:
	_ring_until = -1.0
	if _ring and is_instance_valid(_ring):
		_ring.queue_free()
	_ring = null


## Qualcuno risponde al telefono che squilla da solo.
func answer(sim: Sim) -> void:
	if _ring_until < 0.0:
		Game.notify("Non c'è nessuno in linea. Solo un fruscio.")
		return
	var who := _ring_from if _ring_from != "" else "qualcuno"
	var kind := _ring_kind
	_stop_ring()
	match kind:
		"vicino":
			# una chiacchierata vera: la cornetta all'orecchio per un po'
			var phones: Array = main.lot.furniture.filter(func(f): return f.def_id == "telefono")
			Game.notify("È %s: ha chiamato per fare due chiacchiere." % who)
			if not phones.is_empty():
				var ad := {"id": "chiacchiera_tel", "label": "Al telefono con %s" % who, "dur": randf_range(15.0, 30.0), "fx": {"sociale": 2.2, "divertimento": 0.4},
					"use": "near", "pose": "phone", "prop": "cornetta", "voice": "phone", "special": "phone_chat", "caller": who}
				sim.queue.push_front(SimAction.use(phones[0], ad))
				sim.queue_changed.emit()
		"sbagliato":
			var lines := ["«Pronto, Gino? ...Ah, scusi, ho sbagliato numero.»", "«È la pizzeria? No? Mi scusi.»", "«Mamma? ...Mi scusi.»"]
			Game.notify(Lang.t(lines.pick_random()))
		"sondaggio":
			Game.notify("Un sondaggio telefonico. Dieci minuti di domande sul detersivo.")
			sim.needs.divertimento = maxf(0.0, sim.needs.divertimento - 8.0)
		"modem":
			# il fischio del modem, poi una voce sintetica legge il codice degli addebiti
			Audio.sfx_at(sim, sim.global_position + Vector3(0, 1.5, 0), "voce_telefono", -8.0, 1.8)
			var h = Game.director.hacker if Game.director else null
			var c: String = h.code if h and h.code != "" else "..."
			Game.notify("Un fischio acuto, come un vecchio modem. Poi una voce sintetica scandisce: «%s». E riattacca." % c)
			sim.lose_sanity(2.0, "")
		"riscatto":
			if Game.director and Game.director.hacker:
				Game.director.hacker.ransom_call(sim)
		"muto":
			Audio.sfx_at(sim, sim.global_position + Vector3(0, 1.5, 0), "voce_telefono", -10.0, 0.6)
			Game.notify("Dall'altra parte nessuno parla. Solo un respiro, lento.")
			sim.lose_sanity(3.0, "")
		_:
			Audio.sfx_at(sim, sim.global_position + Vector3(0, 1.5, 0), "voce_telefono", -2.0)
			var lines2 := ["«Non uscite.»", "«Siete ancora lì?»", "«Ho visto la vostra luce accesa.»", "«Apritemi. Sono qui fuori.»", "«Non sono più io.»"]
			Game.notify("È la voce di %s. Ma %s non risponde al telefono da giorni. Dice solo: %s" % [who, who, Lang.t(lines2.pick_random())])
			sim.lose_sanity(10.0, "è impazzito dopo una telefonata da qualcuno che non c'era più.")
			SimLife.remember(sim, "Una telefonata di %s, nel cuore della notte." % who, false)


# --- radio --------------------------------------------------------------------------

## Una frase della radio dello stereo, a seconda di come va il mondo.
static func radio_line() -> String:
	var soc := Game.society()
	if Game.emergency_done or soc <= 0.06:
		return "" if randf() < 0.6 else RADIO_END.pick_random()
	if soc > 0.8:
		return RADIO_NORMAL.pick_random()
	if randf() < soc:
		return RADIO_NORMAL.pick_random()
	return RADIO_DECLINE.pick_random()


func emergency_broadcast() -> void:
	Game.emergency_done = true
	Audio.sfx("allerta", 0.0)
	Game.notify("SEGNALE DI EMERGENZA. Questo non è un test. Restate in casa. Chiudete porte e finestre. Non rispondete a chi bussa.")
	Game.notify("Fuori, uno alla volta, i lampioni si spengono. Non si riaccenderanno più.")
	var tw := create_tween()
	var order := _street.duplicate()
	# dai più lontani verso casa
	order.sort_custom(func(a, b): return absf(a.node.position.x - Lot.SIZE.x * 0.5) > absf(b.node.position.x - Lot.SIZE.x * 0.5))
	for l in order:
		tw.tween_interval(1.4)
		tw.tween_callback(func(): _set_lamp(l, false))


# --- lampioni ------------------------------------------------------------------

func _build_street_lamps() -> void:
	# pochi lampioni lungo tutta la strada, alternati sui due marciapiedi
	var i := 0
	for x in range(-38, 64, 14):
		var far := i % 2 == 1
		i += 1
		var n := Node3D.new()
		n.position = Vector3(x + 0.5, 0, Lot.SIZE.y + (6.0 if far else 1.0))
		n.rotation.y = PI if far else 0.0
		add_child(n)
		var pole := MeshInstance3D.new()
		pole.mesh = HorrorEntity.cyl(0.05, 0.07, 3.2, 8)
		pole.material_override = Ps1.mat(Color("#3b3f46"))
		pole.position.y = 1.6
		n.add_child(pole)
		var arm := MeshInstance3D.new()
		arm.mesh = MeshUtil.box(Vector3(0.06, 0.06, 0.7))
		arm.material_override = Ps1.mat(Color("#3b3f46"))
		arm.position = Vector3(0, 3.15, 0.3)
		n.add_child(arm)
		var bulb := MeshInstance3D.new()
		bulb.mesh = MeshUtil.box(Vector3(0.3, 0.12, 0.4))
		var bm := StandardMaterial3D.new()
		bm.albedo_color = Color("#ffe3a0")
		bm.emission_enabled = true
		bm.emission = Color("#ffcf73")
		bm.emission_energy_multiplier = 0.0
		bulb.material_override = bm
		bulb.position = Vector3(0, 3.08, 0.6)
		n.add_child(bulb)
		var light := OmniLight3D.new()
		light.position = Vector3(0, 2.9, 0.6)
		light.light_color = Color("#ffd28a")
		light.light_energy = 3.0
		light.omni_range = 9.0
		light.omni_attenuation = 0.7
		light.visible = false
		n.add_child(light)
		_street.append({"node": n, "light": light, "bulb": bm})


func _set_lamp(l: Dictionary, on: bool) -> void:
	l.light.visible = on
	l.bulb.emission_energy_multiplier = 2.2 if on else 0.0
	l.bulb.albedo_color = Color("#ffe3a0") if on else Color("#4a4a44")


func _update_street(hour: int) -> void:
	var st: Array = Meteo.sun_times()
	var on := (hour >= int(st[1]) - 1 or hour < int(st[0])) and not Game.emergency_done
	for l in _street:
		_set_lamp(l, on)


func refresh_street() -> void:
	_update_street(int(Game.hour_f()))


# --- salvataggi che cambiano -------------------------------------------------------

## Ricaricando dopo una morte, a volte c'è un dettaglio in più: la lapide di
## qualcuno che in questo salvataggio è ancora vivo.
func on_load() -> void:
	if Game.departed.is_empty() or randf() > 0.4:
		return
	var alive := _alive().filter(func(s): return not s.is_fake)
	if alive.is_empty():
		return
	var s: Sim = alive.pick_random()
	for f in main.lot.furniture:
		if f.def_id == "lapide" and f.label_text == s.sim_name:
			return
	main.lot.place_gravestone(Lot.STOP_CELL - Vector2i(2, 2), s.sim_name)
