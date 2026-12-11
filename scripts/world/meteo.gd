class_name Meteo
extends Node
## Stagioni e tempo atmosferico, più i suoni d'ambiente.
## Ogni stagione dura una settimana e il gioco comincia sempre in estate.
## Le ore di luce cambiano con la stagione. Il tempo cambia ogni qualche ora:
## sereno, nuvoloso, pioggia, temporale, nebbia, neve (solo d'inverno).
## Suoni: vento, pioggia, tuoni, uccelli (sempre più rari col declino, poi
## spariscono), grilli e cicale d'estate, gufi di notte, un cane lontano,
## le campane la domenica mattina (finché c'è qualcuno a suonarle).

const SEASONS := ["Estate", "Autunno", "Inverno", "Primavera"]
## alba, tramonto per stagione
const SUN := {"Estate": [5.5, 21.0], "Autunno": [7.0, 18.5], "Inverno": [7.5, 17.0], "Primavera": [6.5, 19.5]}
const WEATHERS := {
	"Estate": {"sereno": 6, "nuvoloso": 2, "temporale": 1, "pioggia": 1},
	"Autunno": {"sereno": 2, "nuvoloso": 3, "pioggia": 3, "temporale": 1, "nebbia": 2},
	"Inverno": {"sereno": 2, "nuvoloso": 3, "pioggia": 1, "nebbia": 2, "neve": 3},
	"Primavera": {"sereno": 4, "nuvoloso": 2, "pioggia": 2, "temporale": 1},
}
const LABELS := {"sereno": "sereno", "nuvoloso": "nuvoloso", "pioggia": "pioggia", "temporale": "temporale", "nebbia": "nebbia", "neve": "neve"}

var state := "sereno"
var next_change := 0.0
var _players: Dictionary = {}       # nome -> AudioStreamPlayer (loop)
var _rain: GPUParticles3D
var _rt := 0.0
var _thunder_at := 0.0
var flash := 0.0                    # lampo del temporale (0..1), letto da main per la luce


static func season() -> String:
	return SEASONS[int(Game.day() / 7.0) % 4]


static func sun_times() -> Array:
	return SUN[season()]


static func is_raining() -> bool:
	return Game.weather != null and Game.weather.state in ["pioggia", "temporale"]


## Riga per il giornale: previsioni del giorno.
static func forecast_text() -> String:
	var st: String = Game.weather.state if Game.weather else "sereno"
	var lines := {
		"sereno": "Sereno. Nessuna anomalia prevista. Per ora.",
		"nuvoloso": "Nuvoloso, con schiarite. Possibili cali di corrente in serata.",
		"pioggia": "Pioggia per tutta la giornata. Tenete chiuse le finestre.",
		"temporale": "Temporali in arrivo. State lontani dalle finestre durante i lampi.",
		"nebbia": "Nebbia fitta al mattino: contate i vostri familiari prima di uscire.",
		"neve": "Neve. Le strade sono bianche e silenziose. Troppo silenziose.",
	}
	return "%s. %s" % [Lang.t(season()), Lang.t(lines.get(st, ""))]


func setup(world: Node3D) -> void:
	for n in ["vento", "pioggia", "uccelli", "grilli", "cicale"]:
		var p := AudioStreamPlayer.new()
		p.bus = "Effetti"
		p.stream = load("res://assets/audio/sfx/%s.wav" % n)
		p.volume_db = -80.0
		p.add_to_group("world_sound")
		add_child(p)
		_players[n] = p
	_rain = _make_rain(2200, Vector3(40, 0.5, 40), 0.22)
	world.add_child(_rain)
	# un secondo velo di pioggia attaccato alla telecamera: visibile anche da vicino
	_rain_near = _make_rain(500, Vector3(7, 0.5, 7), 0.16)
	world.add_child(_rain_near)
	if next_change <= 0.0:
		next_change = Game.minutes + 360.0


var _rain_near: GPUParticles3D


func _make_rain(amount: int, box: Vector3, alpha: float) -> GPUParticles3D:
	var r := GPUParticles3D.new()
	r.amount = amount
	r.lifetime = 0.9
	r.local_coords = false
	r.visibility_aabb = AABB(Vector3(-box.x - 5, -40, -box.z - 5), Vector3(box.x * 2 + 10, 60, box.z * 2 + 10))
	var pm := ParticleProcessMaterial.new()
	pm.emission_shape = ParticleProcessMaterial.EMISSION_SHAPE_BOX
	pm.emission_box_extents = box
	pm.direction = Vector3(0.1, -1, 0)
	pm.spread = 3.0
	pm.initial_velocity_min = 14.0
	pm.initial_velocity_max = 18.0
	pm.gravity = Vector3(0, -9.8, 0)
	r.process_material = pm
	var drop := QuadMesh.new()
	drop.size = Vector2(0.025, 0.4)
	var dm := StandardMaterial3D.new()
	dm.albedo_color = Color(0.72, 0.8, 0.92, alpha)
	dm.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	dm.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	dm.billboard_mode = BaseMaterial3D.BILLBOARD_FIXED_Y
	drop.material = dm
	r.draw_pass_1 = drop
	r.emitting = false
	return r


func reset() -> void:
	state = "sereno"
	next_change = Game.minutes + randf_range(360.0, 720.0)


func serialize() -> Dictionary:
	return {"state": state, "next": next_change}


func deserialize(d: Dictionary) -> void:
	state = str(d.get("state", "sereno"))
	next_change = float(d.get("next", Game.minutes + 360.0))


func _pick() -> String:
	var w: Dictionary = WEATHERS[season()]
	var tot := 0
	for k in w:
		tot += int(w[k])
	var r := randi() % tot
	for k in w:
		r -= int(w[k])
		if r < 0:
			return k
	return "sereno"


func tick(_dm: float) -> void:
	if Game.minutes >= next_change:
		var old := state
		state = _pick()
		next_change = Game.minutes + randf_range(240.0, 720.0)
		if state != old:
			var msgs := {"pioggia": "Ha cominciato a piovere.", "temporale": "Arriva un temporale.", "nebbia": "È scesa la nebbia.",
				"neve": "Nevica.", "sereno": "Il cielo si è rasserenato.", "nuvoloso": "Il cielo si è coperto."}
			if msgs.has(state):
				Game.notify(msgs[state])
	# la pioggia annaffia l'orto (solo all'aperto)
	if is_raining() and Game.quartiere:
		for f in Game.quartiere.lot.furniture:
			if f.def.has("garden") and not f.potted and not f.plant.is_empty():
				f.plant.water = 1.0


## Quanto pesa il tempo sulla luce: 1 = sereno, meno = più buio.
func light_factor() -> float:
	match state:
		"nuvoloso":
			return 0.75
		"pioggia":
			return 0.55
		"temporale":
			return 0.4
		"nebbia":
			return 0.7
		"neve":
			return 0.8
	return 1.0


func fog() -> float:
	match state:
		"nebbia":
			return 0.06
		"pioggia", "temporale":
			return 0.015
		"neve":
			return 0.02
	return 0.0


func _process(delta: float) -> void:
	if _players.is_empty():
		return
	var playing: bool = Game.speed > 0 and Game.mode == "live" and not Game.sims.is_empty()
	var h := Game.hour_f()
	var sun := sun_times()
	var day: bool = h > float(sun[0]) and h < float(sun[1])
	var soc := Game.society()
	var se := season()
	var event_on: bool = Game.director != null and Game.director.active != null
	# volumi desiderati (dB), poi dissolvenza morbida
	var want := {
		"vento": -18.0 if se in ["Autunno", "Inverno"] else -26.0,
		"pioggia": -80.0,
		"uccelli": -80.0,
		"grilli": -80.0,
		"cicale": -80.0,
	}
	if state in ["pioggia", "temporale"]:
		want.pioggia = -10.0 if state == "temporale" else -14.0
		want.vento = -12.0 if state == "temporale" else -18.0
	var birds := clampf((soc - 0.15) / 0.85, 0.0, 1.0)      # sempre più rari, poi spariscono
	if day and state in ["sereno", "nuvoloso"] and se != "Inverno" and birds > 0.0 and not event_on:
		var morning := 1.0 if h < sun[0] + 4.0 else 0.5
		want.uccelli = linear_to_db(0.45 * birds * morning)
	if not day and se in ["Estate", "Primavera"] and state != "pioggia" and state != "temporale":
		want.grilli = -16.0 if soc > 0.3 else -24.0
	if day and se == "Estate" and h > 11.0 and h < 18.0 and state == "sereno":
		want.cicale = -20.0
	var frozen_a: bool = Game.speed == 0 or Game.mode != "live"
	for k in _players:
		var p: AudioStreamPlayer = _players[k]
		# fermo: i suoni restano in sospeso e ripartono da dove erano
		p.stream_paused = frozen_a
		if frozen_a:
			continue
		var target: float = want[k] if not Game.sims.is_empty() else -80.0
		p.volume_db = move_toward(p.volume_db, target, 20.0 * delta)
		if p.volume_db > -70.0 and not p.playing:
			p.play()
		elif p.volume_db <= -79.0 and p.playing:
			p.stop()
	# in pausa (e in Compra/Costruisci) la pioggia resta sospesa a mezz'aria
	# e riparte da dove si era fermata
	var wet: bool = state in ["pioggia", "temporale", "neve"]
	var frozen: bool = Game.speed == 0 or Game.mode != "live"
	var cam: Camera3D = get_viewport().get_camera_3d()
	for r in [_rain, _rain_near]:
		var rr: GPUParticles3D = r
		rr.emitting = wet
		rr.speed_scale = 0.0 if frozen else 1.0
		if not frozen and cam:
			if rr == _rain:
				var tgt: Vector3 = cam.global_position
				var rig := cam.get_parent()
				if rig and "target" in rig:
					tgt = rig.target
				rr.global_position = Vector3(tgt.x, 16.0, tgt.z)
			else:
				rr.global_position = cam.global_position + Vector3(0, 5.0, 0) - cam.global_transform.basis.z * 3.0
		var snow := state == "neve"
		(rr.draw_pass_1 as QuadMesh).size = Vector2(0.06, 0.06) if snow else Vector2(0.025, 0.4)
		(rr.process_material as ParticleProcessMaterial).initial_velocity_min = 1.5 if snow else 14.0
		(rr.process_material as ParticleProcessMaterial).initial_velocity_max = 2.5 if snow else 18.0
		rr.lifetime = 6.0 if snow else (0.9 if rr == _rain else 0.45)
	flash = maxf(0.0, flash - delta * 4.0)
	if not playing:
		return
	_rt += delta
	if state == "temporale" and _rt >= _thunder_at:
		_thunder_at = _rt + randf_range(8.0, 25.0)
		flash = 1.0
		get_tree().create_timer(randf_range(0.4, 2.0)).timeout.connect(func(): Audio.sfx("tuono", -2.0, randf_range(0.85, 1.1)))
	# suoni sparsi (in tempo reale): gufo di notte, cane lontano, campane la domenica
	if int(_rt * 10.0) % 10 == 0 and randf() < 0.08:
		if not day and randf() < (0.08 if se in ["Autunno", "Inverno"] else 0.04):
			Audio.sfx("gufo", -12.0, randf_range(0.9, 1.05))
		elif soc > 0.3 and randf() < 0.02:
			Audio.sfx("cane", -16.0, randf_range(0.9, 1.1))
	if Game.day() % 7 == 6 and h >= 9.0 and h < 9.2 and _bells_day != Game.day() and soc > 0.35:
		_bells_day = Game.day()
		Audio.sfx("campane", -10.0)


var _bells_day := -1
