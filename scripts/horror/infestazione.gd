class_name Infestazione
extends Node3D
## L'infestazione: troppi piatti sporchi lasciati in giro dalla famiglia (6 o più per
## più di un giorno) attirano animali, uno nuovo per fase:
##   1 mosche · 2 formiche · 3 scarafaggi · 4 topi · 5 ratti a sciami
## Mangiano il cibo del frigo. Dalla fase 4 portano una malattia che si attacca a
## tutta la famiglia: si va più lenti. Per uscirne servono tutte e tre le cose:
## la casa pulita, la disinfestazione (dal telefono) e le medicine dall'armadietto
## ogni giorno per 7 giorni. Un giorno saltato fa ricominciare; al culmine, senza
## medicine per tre giorni, si muore.

const THRESHOLD := 6
const ANIMALS := ["mosche", "formiche", "scarafaggi", "topi", "ratti"]
const COUNT := [0, 5, 9, 6, 4, 9]          # quanti animali nuovi per fase
const PEST_PRICE := 300
const CURE_DAYS := 7

var director = null
var key := "infestazione"
var curse := "infestazione"
var dirty_hours := 0
var disinfested := false
var sick: Dictionary = {}      # nome -> {"streak": int, "untreated": int, "med": minuto ultima medicina}
var _critters: Array = []      # [{"node", "kind", "to", "speed"}]
var _cells: Array = []
var _cells_ver := -1


func reset() -> void:
	dirty_hours = 0
	disinfested = false
	for n in sick:
		var s := _sim(n)
		if s:
			s.sick = false
	sick.clear()
	_clear_critters()


func ph() -> int:
	return director.mal.phase(curse) if director else 0


func _sim(n: String) -> Sim:
	for s in Game.sims:
		if s.sim_name == n and not s.dead:
			return s
	return null


func _lots() -> Array:
	return Game.piani.levels.values() if Game.piani else [director.lot]


## I piatti sporchi lasciati dalla famiglia (non quelli degli eventi).
func count_plates() -> int:
	var n := 0
	for l in _lots():
		for p in l.plates:
			if is_instance_valid(p) and not p.has_meta("no_count"):
				n += 1
	return n


func on_hour(day: int, hour: int) -> void:
	var n := count_plates()
	dirty_hours = dirty_hours + 1 if n >= THRESHOLD else 0
	if dirty_hours > 24 and not director.mal.frozen(curse):
		director.provoke_quiet(curse, 1.0 + (n - THRESHOLD) * 0.25)
		if disinfested and dirty_hours == 25:
			disinfested = false    # tornano
	var p := ph()
	_sync_critters(p)
	if p == 0:
		return
	var home: bool = director.someone_home()
	# mangiano il cibo del frigo
	if p >= 2 and not disinfested and randf() < 0.12 * p and Cucina.fresh_units() > 0:
		var eaten := Cucina.take(randi_range(1, p))
		if eaten > 0 and home:
			director._note("Nel frigo qualcosa ha rosicchiato %d porzioni. Restano briciole e piccole impronte." % eaten)
	# vederli in giro fa schifo
	if p >= 3 and not disinfested and home:
		for s in Game.sims:
			if not s.dead and not s.npc and not s.at_work and s.visible:
				s.add_mood(-2.0 * p, 90.0)
	if hour == 9:
		_daily(day, p)


func _daily(_day: int, p: int) -> void:
	# la malattia: dalla fase 4 si attacca a tutta la famiglia
	if p >= 4 and not disinfested:
		var fam: Array = Game.sims.filter(func(s): return not s.dead and not s.npc and not s.is_fake)
		var healthy: Array = fam.filter(func(s): return not sick.has(s.sim_name))
		if sick.is_empty() and not healthy.is_empty():
			make_sick(healthy.pick_random())
		elif not sick.is_empty():
			for s in healthy:
				if randf() < 0.6:
					make_sick(s)
	for n in sick.keys():
		var s := _sim(n)
		if s == null:
			sick.erase(n)
			continue
		var d: Dictionary = sick[n]
		if Game.minutes - float(d.med) < 24.0 * 60.0:
			d.streak = int(d.streak) + 1
			d.untreated = 0
			if int(d.streak) >= CURE_DAYS:
				heal(s)
		else:
			d.streak = 0
			d.untreated = int(d.untreated) + 1
			s.lose_sanity(3.0, "")
			if p >= 5 and int(d.untreated) >= 3:
				sick.erase(n)
				s.sick = false
				s.die("è morto della malattia portata dai ratti.")
	check_resolution()


func make_sick(s: Sim) -> void:
	if sick.has(s.sim_name):
		return
	sick[s.sim_name] = {"streak": 0, "untreated": 0, "med": -99999.0}
	s.sick = true
	SimLife.remember(s, "Si è ammalato. Febbre, e un morso sulla caviglia.", false)
	director._note("%s si è ammalato: febbre alta e un piccolo morso sulla caviglia. Si muove a fatica. (Medicine dall'armadietto, ogni giorno, per %d giorni.)" % [s.sim_name, CURE_DAYS])


func heal(s: Sim) -> void:
	sick.erase(s.sim_name)
	s.sick = false
	s.add_mood(10.0, 600.0)
	Game.notify("%s è guarito. La febbre è passata." % s.sim_name)


func on_used(sim: Sim, f: Furniture, ad: Dictionary) -> void:
	if f.def_id == "medicinali" and ad.get("special", "") == "medicine" and sick.has(sim.sim_name):
		sick[sim.sim_name].med = Game.minutes


func action_ok(_f: Furniture, ad: Dictionary) -> bool:
	if ad.get("id", "") == "disinfestazione":
		return ph() >= 1 and not disinfested
	return true


func on_special(sim: Sim, special: String) -> bool:
	if special != "pest_control":
		return false
	if not Game.spend(PEST_PRICE):
		Game.notify("La disinfestazione costa %s. Non ci sono abbastanza soldi." % Game.format_money(PEST_PRICE))
		return true
	_clear_critters()
	var p := ph()
	if p <= 3:
		director.mal.step_down(curse)
		director.mal.step_down(curse)
		director._sync_phases()
		Game.notify("Arriva la disinfestazione: tute bianche, maschere, un odore che pizzica. Per un po' di animali non se ne vedono. Ma se i piatti restano lì, torneranno.")
	else:
		disinfested = true
		Game.notify("La disinfestazione passa casa per casa, stanza per stanza. Gli animali sono spariti. Ora la casa va tenuta pulita, e chi è malato deve curarsi.")
	SimLife.remember(sim, "Ha chiamato la disinfestazione.", true)
	check_resolution()
	return true


## Casa pulita + disinfestazione + nessun malato: è finita.
func check_resolution() -> void:
	if ph() < 4 or not disinfested or not sick.is_empty() or count_plates() > 0:
		return
	director.resolve(curse, "La casa è pulita, gli animali non ci sono più e nessuno è malato. L'infestazione è finita.")


func on_phase(old: int, p: int) -> void:
	if p < old and p == 0:
		_clear_critters()


func on_resolved() -> void:
	disinfested = false
	dirty_hours = 0
	for n in sick:
		var s := _sim(n)
		if s:
			s.sick = false
	sick.clear()
	_clear_critters()


# --- gli animali (solo scenografia) -------------------------------------------

func _floor_cells() -> Array:
	var l: Lot = director.lot
	if _cells_ver != l.version:
		_cells_ver = l.version
		_cells = []
		for c in l.floors:
			if l.is_indoor(c) and l.is_walkable(c):
				_cells.append(c)
	return _cells


func _sync_critters(p: int) -> void:
	var want := 0
	if not disinfested:
		for i in range(1, p + 1):
			want += COUNT[i]
	if _critters.size() == want:
		return
	if _critters.size() > want:
		_clear_critters()
	var cells := _floor_cells()
	if cells.is_empty():
		return
	for i in range(1, p + 1):
		for k in COUNT[i]:
			if _critters.size() >= want:
				return
			_spawn(ANIMALS[i - 1], cells.pick_random())


func _spawn(kind: String, c: Vector2i) -> void:
	var n := Node3D.new()
	var mi := MeshInstance3D.new()
	var col := Color("#151515")
	var y := 0.02
	match kind:
		"mosche":
			mi.mesh = HorrorEntity.sphere(0.025)
			y = randf_range(0.8, 1.5)
		"formiche":
			mi.mesh = HorrorEntity.sphere(0.018)
			col = Color("#2a1208")
		"scarafaggi":
			mi.mesh = HorrorEntity.sphere(0.05, 0.03)
			col = Color("#4a2a12")
			mi.scale = Vector3(1.0, 0.6, 1.6)
		"topi":
			mi.mesh = HorrorEntity.sphere(0.08)
			col = Color("#6a6a6a")
			mi.scale = Vector3(1.0, 0.8, 1.5)
			y = 0.06
		"ratti":
			mi.mesh = HorrorEntity.sphere(0.12)
			col = Color("#2e2a26")
			mi.scale = Vector3(1.0, 0.75, 1.7)
			y = 0.09
	mi.material_override = director.lot.pulled_mat(col)
	mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	n.add_child(mi)
	add_child(n)
	n.position = Lot.cell_center(c) + Vector3(randf_range(-0.4, 0.4), y, randf_range(-0.4, 0.4))
	var spd := {"mosche": 1.2, "formiche": 0.15, "scarafaggi": 0.6, "topi": 1.4, "ratti": 1.1}
	_critters.append({"node": n, "kind": kind, "to": n.position, "speed": float(spd[kind]), "y": y})


func _clear_critters() -> void:
	for c in _critters:
		if is_instance_valid(c.node):
			c.node.queue_free()
	_critters.clear()


func _process(delta: float) -> void:
	if _critters.is_empty() or Game.speed == 0:
		return
	var cells := _floor_cells()
	if cells.is_empty():
		return
	for c in _critters:
		var n: Node3D = c.node
		if not is_instance_valid(n):
			continue
		var to: Vector3 = c.to
		var d := to - n.position
		d.y = 0.0
		if d.length() < 0.05:
			# un altro punto vicino (le mosche ronzano attorno, i ratti corrono lontano)
			var reach := 2.5 if c.kind in ["topi", "ratti"] else 0.8
			var cc: Vector2i = cells.pick_random() if randf() < 0.3 else Vector2i(floori(n.position.x), floori(n.position.z))
			var tgt := Lot.cell_center(cc) + Vector3(randf_range(-reach, reach) * 0.3, 0, randf_range(-reach, reach) * 0.3)
			tgt.y = float(c.y) + (randf_range(-0.3, 0.3) if c.kind == "mosche" else 0.0)
			c.to = tgt
			continue
		var step := minf(d.length(), float(c.speed) * delta * Game.speed)
		n.position += d.normalized() * step
		if c.kind == "mosche":
			n.position.y = lerpf(n.position.y, float(c.to.y), 0.1) + sin(Time.get_ticks_msec() * 0.03 + n.position.x) * 0.01
		n.rotation.y = atan2(d.x, d.z)


# --- salvataggio ---------------------------------------------------------------

func serialize() -> Dictionary:
	return {"dirty": dirty_hours, "dis": disinfested, "sick": sick.duplicate(true)}


func deserialize(d: Dictionary) -> void:
	reset()
	dirty_hours = int(d.get("dirty", 0))
	disinfested = bool(d.get("dis", false))
	var sk: Dictionary = d.get("sick", {})
	for n in sk:
		var s := _sim(str(n))
		if s:
			sick[str(n)] = {"streak": int(sk[n].get("streak", 0)), "untreated": int(sk[n].get("untreated", 0)), "med": float(sk[n].get("med", -99999.0))}
			s.sick = true
