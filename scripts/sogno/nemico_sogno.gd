class_name NemicoSogno
extends CharacterBody3D
## Un mostro del sogno: le presenze degli eventi, ma qui si possono abbattere.

const KINDS := {
	"figura": {"hp": 70.0, "speed": 2.6, "damage": 12.0, "reach": 1.4, "rate": 1.1},
	"alieno": {"hp": 55.0, "speed": 2.2, "damage": 9.0, "reach": 1.3, "rate": 1.4, "ranged": 18.0},
	"fantasma": {"hp": 60.0, "speed": 1.8, "damage": 14.0, "reach": 1.3, "rate": 1.5, "ghost": true},
	"skinwalker": {"hp": 260.0, "speed": 4.6, "damage": 22.0, "reach": 1.5, "rate": 0.9},
	"mezzanotte": {"hp": 650.0, "speed": 2.0, "damage": 30.0, "reach": 1.8, "rate": 1.3, "scale": 1.35},
	"volto": {"hp": 90.0, "speed": 3.0, "damage": 14.0, "reach": 1.4, "rate": 1.0},
	# chi non ha mai incontrato mostri sogna le persone del negozio
	"cliente": {"hp": 50.0, "speed": 2.5, "damage": 9.0, "reach": 1.3, "rate": 1.1},
	"dipendente": {"hp": 70.0, "speed": 2.8, "damage": 11.0, "reach": 1.4, "rate": 1.0},
	"poliziotto": {"hp": 85.0, "speed": 2.3, "damage": 8.0, "reach": 1.3, "rate": 1.2, "ranged": 22.0},
	"dirigente": {"hp": 1400.0, "speed": 1.9, "damage": 26.0, "reach": 1.9, "rate": 1.2, "scale": 1.3, "boss": true},
}
const BOSS_NAME := "Il Direttore"

var kind := "figura"
var hp := 70.0
var stats: Dictionary
var sogno: Node
var target: GiocatoreFps
var look: Dictionary = {}          # skinwalker / volto: l'aspetto di un Sim
var dying := false

var _agent: NavigationAgent3D
var _repath := 0.0
var _attack := 0.0
var _model: Node3D
var _body: SimBody
var _t := 0.0
var _hurt_t := 0.0
var _shot_cd := 0.0


func setup(k: String, s: Node, t: GiocatoreFps, appearance: Dictionary = {}) -> void:
	kind = k
	sogno = s
	target = t
	look = appearance
	stats = KINDS[k]
	hp = float(stats.hp)


func _ready() -> void:
	collision_layer = GiocatoreFps.L_ENEMY
	collision_mask = GiocatoreFps.L_PLAYER | (0 if stats.get("ghost", false) else GiocatoreFps.L_WORLD | GiocatoreFps.L_SHELF) | GiocatoreFps.L_ENEMY
	var cs := CollisionShape3D.new()
	var cap := CapsuleShape3D.new()
	cap.radius = 0.35
	cap.height = 1.85 * float(stats.get("scale", 1.0))
	cs.shape = cap
	cs.position.y = cap.height * 0.5
	add_child(cs)
	match kind:
		"figura":
			_model = HorrorFactory.shadow_figure(null)
		"alieno":
			_model = HorrorFactory.alien(null)
			_model.scale = Vector3.ONE * 1.25
		"fantasma":
			_model = HorrorFactory.ghost(null)
		"mezzanotte":
			_model = HorrorFactory.mezzanotte(null)
		_:
			_body = SimBody.new()
			var lk: Dictionary = look if not look.is_empty() else SimLook.random()
			_body.build(lk)
			_body.set_pose("walk")
			_model = Node3D.new()
			_model.add_child(_body)
			if kind == "dirigente":
				_boss_look(_model)
			else:
				_eyes(_model)
	if stats.has("scale"):
		_model.scale *= float(stats.scale)
	add_child(_model)
	if _body == null and kind != "fantasma":
		_rig_limbs()
	if stats.get("boss", false):
		_boss_ui()
	_agent = NavigationAgent3D.new()
	_agent.path_desired_distance = 0.8
	_agent.target_desired_distance = 1.0
	_agent.radius = 0.4
	_agent.height = 1.8
	add_child(_agent)


## Occhi neri e un sorriso troppo largo: lo skinwalker e i volti dei vicini.
func _eyes(n: Node3D) -> void:
	var black := StandardMaterial3D.new()
	black.albedo_color = Color.BLACK
	black.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	for side in [-1.0, 1.0]:
		var e := MeshInstance3D.new()
		var sm := SphereMesh.new()
		sm.radius = 0.035
		sm.height = 0.07
		e.mesh = sm
		e.material_override = black
		e.position = Vector3(side * 0.055, 1.66, 0.12)
		n.add_child(e)
	var mouth := MeshInstance3D.new()
	var bm := BoxMesh.new()
	bm.size = Vector3(0.13, 0.018, 0.02)
	mouth.mesh = bm
	mouth.material_override = black
	mouth.position = Vector3(0, 1.55, 0.13)
	n.add_child(mouth)


var by_player := true


var _limbs: Array = []          # [perno, fase, ampiezza]
var _stuck_t := 0.0
var _growl_t := randf_range(1.0, 6.0)
var _last_pos := Vector3.ZERO


## Gambe e braccia dei modelli degli eventi sono capsule ferme: qui le appendo a un
## perno in cima (anca, spalla) così possono oscillare camminando.
func _rig_limbs() -> void:
	for c in _model.get_children():
		if not c is MeshInstance3D:
			continue
		var mi: MeshInstance3D = c
		var a := mi.get_aabb()
		var h := a.size.y * mi.scale.y
		var px := mi.position.x
		if absf(px) < 0.03 or h < 0.3:
			continue   # tronco, testa, occhi
		var leg := mi.position.y < 0.6
		var pivot := Node3D.new()
		pivot.position = Vector3(mi.position.x, mi.position.y + h * 0.5, mi.position.z)
		_model.add_child(pivot)
		mi.reparent(pivot, false)
		mi.position = Vector3(0, -h * 0.5, 0)
		var side := signf(px)
		var phase := 0.0 if (side > 0.0) == leg else PI
		_limbs.append([pivot, phase, 0.55 if leg else 0.7, pivot.rotation])


func on_shot(dmg: float, at: Vector3, _dir: Vector3, from_player: bool = true) -> void:
	if dying:
		return
	by_player = from_player
	hp -= dmg
	_hurt_t = 0.12
	if stats.get("boss", false):
		_boss_hit()
	sogno.blood(at)
	if randf() < 0.3:
		sogno.sfx_at(at, "mostro_colpito", -4.0, randf_range(0.8, 1.2))
	if hp <= 0.0:
		_die()


func _die() -> void:
	dying = true
	if _bar:
		_bar.visible = false
	collision_layer = 0
	collision_mask = GiocatoreFps.L_WORLD
	sogno.sfx_at(global_position + Vector3(0, 1.2, 0), "mostro_muore", -2.0, randf_range(0.85, 1.15) / float(stats.get("scale", 1.0)))
	sogno.on_enemy_died(self)
	var tw := create_tween()
	tw.tween_property(_model, "rotation:x", -PI * 0.5, 0.45).set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_IN)
	tw.tween_property(_model, "position:y", -1.2, 1.4)
	tw.tween_callback(queue_free)


func _physics_process(delta: float) -> void:
	if dying or target == null or sogno.paused:
		return
	_t += delta
	_attack -= delta
	_growl_t -= delta
	if _growl_t <= 0.0 and kind != "fantasma":
		_growl_t = randf_range(4.0, 9.0)
		var pitch := 0.75 if kind in ["mezzanotte", "skinwalker"] else (1.3 if kind == "alieno" else 1.0)
		sogno.sfx_at(global_position + Vector3(0, 1.6, 0), "mostro_verso%d" % (randi() % 3), -8.0, pitch * randf_range(0.9, 1.1))
	_shot_cd -= delta
	_hurt_t -= delta
	if _body:
		_body.animate(delta)
	if _bar:
		_boss_process(delta)
	# camminata: arti che oscillano e un dondolio storto
	var hs := Vector2(velocity.x, velocity.z).length()
	if not _limbs.is_empty():
		var f := _t * (2.0 + hs * 1.6)
		var amp := clampf(hs / 2.5, 0.0, 1.0)
		for l in _limbs:
			(l[0] as Node3D).rotation = (l[3] as Vector3) + Vector3(sin(f + float(l[1])) * float(l[2]) * amp, 0, 0)
		_model.rotation.z = sin(f * 0.5) * 0.06 * amp
		_model.position.y = absf(sin(f)) * 0.05 * amp
	# il fantasma fluttua, gli altri tremano appena
	if kind == "fantasma":
		_model.position.y = 0.15 + sin(_t * 1.7) * 0.08
	var to := target.global_position - global_position
	to.y = 0.0
	var dist := to.length()
	look_at(global_position + Vector3(to.x, 0, to.z) + Vector3(0.001, 0, 0), Vector3.UP, true)
	if target.dead:
		velocity = Vector3.ZERO
		return
	if dist < float(stats.reach):
		velocity.x = 0.0
		velocity.z = 0.0
		if _attack <= 0.0:
			_attack = float(stats.rate)
			target.take_damage(float(stats.damage), global_position)
			sogno.sfx_at(global_position + Vector3(0, 1.4, 0), "mostro_attacco", -4.0, randf_range(0.85, 1.15))
			_lunge()
	else:
		var spd := float(stats.speed) * (0.35 if _hurt_t > 0.0 else 1.0)
		var next := target.global_position
		if stats.get("ghost", false):
			pass   # passa attraverso i muri
		else:
			_repath -= delta
			if _repath <= 0.0:
				_repath = 0.35
				_agent.target_position = target.global_position
			if not _agent.is_navigation_finished():
				next = _agent.get_next_path_position()
		var d := next - global_position
		d.y = 0.0
		if d.length() > 0.05:
			d = d.normalized() * spd
		velocity.x = d.x
		velocity.z = d.z
		# gli alieni sparano da lontano se lo vedono
		if stats.has("ranged") and dist < float(stats.ranged) and dist > 4.0 and _shot_cd <= 0.0 and sogno.can_see(self, target):
			_shot_cd = randf_range(2.2, 3.6)
			sogno.alien_shot(self, target)
	if stats.get("ghost", false):
		velocity.y = 0.0
		global_position += velocity * delta
	else:
		if not is_on_floor():
			velocity.y -= 13.0 * delta
		else:
			velocity.y = 0.0
			# uno scalino o un ostacolo basso: un saltello
			if is_on_wall() and Vector2(velocity.x, velocity.z).length() > 0.5:
				velocity.y = 4.6
		move_and_slide()
		# bloccato da un po': si ricalcola la strada e si prova di lato
		if global_position.distance_to(_last_pos) < 0.02 and dist > float(stats.reach):
			_stuck_t += delta
			if _stuck_t > 1.2:
				_stuck_t = 0.0
				_repath = 0.0
				velocity.y = 4.6
				global_position += Vector3(randf_range(-0.4, 0.4), 0.05, randf_range(-0.4, 0.4))
		else:
			_stuck_t = 0.0
		_last_pos = global_position


func _lunge() -> void:
	var tw := create_tween()
	tw.tween_property(_model, "position:z", 0.35, 0.08)
	tw.tween_property(_model, "position:z", 0.0, 0.2)


# --- il dirigente del negozio --------------------------------------------------

var _bar: Node3D
var _fill: MeshInstance3D
var _say: Label3D
var _voice: AudioStreamPlayer3D
var _say_t := 0.0
var _say_cd := 0.0


func _flat(col: Color) -> StandardMaterial3D:
	var m := StandardMaterial3D.new()
	m.albedo_color = col
	m.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	return m


## Come i dipendenti, ma con cravatta e cartellino; occhi a mandorla e un sorriso fisso.
func _boss_look(n: Node3D) -> void:
	var black := _flat(Color("#141414"))
	for side in [-1.0, 1.0]:
		var e := MeshInstance3D.new()
		var sm := SphereMesh.new()
		sm.radius = 0.03
		sm.height = 0.06
		e.mesh = sm
		e.material_override = black
		e.scale = Vector3(1.9, 0.55, 0.7)
		e.rotation.z = side * 0.18
		e.position = Vector3(side * 0.058, 1.665, 0.125)
		n.add_child(e)
	var mouth := MeshInstance3D.new()
	var bm := BoxMesh.new()
	bm.size = Vector3(0.11, 0.014, 0.02)
	mouth.mesh = bm
	mouth.material_override = black
	mouth.position = Vector3(0, 1.56, 0.13)
	n.add_child(mouth)
	var tie := MeshInstance3D.new()
	var tm := BoxMesh.new()
	tm.size = Vector3(0.07, 0.36, 0.02)
	tie.mesh = tm
	tie.material_override = _flat(Color("#1d1d24"))
	tie.position = Vector3(0, 1.22, 0.17)
	n.add_child(tie)
	var badge := MeshInstance3D.new()
	var gm := BoxMesh.new()
	gm.size = Vector3(0.1, 0.05, 0.015)
	badge.mesh = gm
	badge.material_override = _flat(Color("#e8e2cc"))
	badge.position = Vector3(0.13, 1.3, 0.17)
	n.add_child(badge)


## Barra della vita sopra la testa, il nome e il fumetto di quello che dice.
func _boss_ui() -> void:
	var top := 1.85 * float(stats.get("scale", 1.0)) + 0.35
	_bar = Node3D.new()
	_bar.position.y = top
	add_child(_bar)
	var bg := MeshInstance3D.new()
	var q := QuadMesh.new()
	q.size = Vector2(1.3, 0.13)
	bg.mesh = q
	var bgm := _flat(Color("#2a0d0d"))
	bgm.cull_mode = BaseMaterial3D.CULL_DISABLED
	bgm.no_depth_test = true
	bgm.render_priority = 1
	bg.material_override = bgm
	_bar.add_child(bg)
	_fill = MeshInstance3D.new()
	var qf := QuadMesh.new()
	qf.size = Vector2(1.26, 0.09)
	_fill.mesh = qf
	var fm := _flat(Color("#d23a2a"))
	fm.cull_mode = BaseMaterial3D.CULL_DISABLED
	fm.no_depth_test = true
	fm.render_priority = 2
	_fill.material_override = fm
	_fill.position.z = 0.002
	_bar.add_child(_fill)
	var name_l := Label3D.new()
	name_l.text = Lang.t(BOSS_NAME)
	name_l.font_size = 40
	name_l.pixel_size = 0.004
	name_l.outline_size = 10
	name_l.billboard = BaseMaterial3D.BILLBOARD_ENABLED
	name_l.no_depth_test = true
	name_l.position.y = 0.16
	_bar.add_child(name_l)
	_say = Label3D.new()
	_say.font_size = 44
	_say.pixel_size = 0.004
	_say.outline_size = 12
	_say.modulate = Color("#fff4c8")
	_say.billboard = BaseMaterial3D.BILLBOARD_ENABLED
	_say.no_depth_test = true
	_say.position.y = 0.5
	_say.visible = false
	_bar.add_child(_say)
	_voice = AudioStreamPlayer3D.new()
	_voice.bus = "Voci"
	_voice.position.y = top - 0.4
	_voice.unit_size = 8.0
	add_child(_voice)


## Ogni volta che lo colpisci: «non c'è blema», in Popolese.
func _boss_hit() -> void:
	if _say_cd > 0.0 or _say == null:
		return
	_say_cd = 1.1
	var ph := Lingua.phrase("dirigente")
	if ph.is_empty():
		return
	_say.text = "%s\n(%s)" % [Lingua.display(ph), Lang.t(str(ph.get("ita", "")))]
	_say.visible = true
	_say_t = 1.4
	_voice.stream = Lingua.stream_for(ph, false, false)
	_voice.pitch_scale = randf_range(0.8, 0.86)
	_voice.play()


func _boss_process(delta: float) -> void:
	_say_cd -= delta
	if _say_t > 0.0:
		_say_t -= delta
		if _say_t <= 0.0:
			_say.visible = false
	var ratio := clampf(hp / float(stats.hp), 0.0, 1.0)
	_fill.scale.x = maxf(0.001, ratio)
	_fill.position.x = -0.63 * (1.0 - ratio)
	var cam := get_viewport().get_camera_3d()
	if cam:
		var p := cam.global_position
		p.y = _bar.global_position.y
		if p.distance_to(_bar.global_position) > 0.01:
			_bar.look_at(p, Vector3.UP, true)
