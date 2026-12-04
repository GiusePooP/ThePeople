class_name SimBody
extends Node3D
## Corpo del Sim in stile PS1: mesh low-poly a tornio con proporzioni umane,
## articolazioni (spalle, gomiti, anche, ginocchia, collo), volto e vestiti
## in pixel-art. Animazioni procedurali. Il davanti del corpo è +Z.

const HIP_Y := 0.92

var pose: String = "stand"
var seat_h: float = 0.45
var lie_h: float = 0.0
var look: Dictionary = {}

var _t: float = 0.0
var _hips: Node3D
var _head: Node3D
var _thighs: Array[Node3D] = []
var _shins: Array[Node3D] = []
var _arms: Array[Node3D] = []
var _forearms: Array[Node3D] = []
var _height: float = 1.0
var _prop: Node3D
var render_mask: int = 1               # livelli di rendering (i Sim veri non si vedono negli specchi)
var prop_name: String = ""


func build(appearance: Dictionary) -> void:
	look = SimLook.normalized(appearance)
	for c in get_children():
		remove_child(c)
		c.queue_free()
	_thighs.clear()
	_shins.clear()
	_arms.clear()
	_forearms.clear()
	_prop = null
	prop_name = ""

	var female: bool = look.sex == "donna"
	var b: float = {"magra": 0.86, "media": 1.0, "robusta": 1.2}.get(look.build, 1.0)
	_height = 0.95 if female else 1.0
	var skin: Color = look.skin
	var skin_mat := Ps1.mat(skin)
	var tex_face := Ps1.textured(SimTextures.face(look))
	var tex_torso := Ps1.textured(SimTextures.torso(look))
	var hair_mat := Ps1.textured(SimTextures.hair(look.hair, look))
	var shoe_mat := Ps1.textured(SimTextures.shoe(look.shoes, look))

	var root := Node3D.new()
	root.name = "Scheletro"
	root.scale = Vector3.ONE * _height
	add_child(root)
	_hips = Node3D.new()
	_hips.position.y = HIP_Y
	root.add_child(_hips)

	# --- busto (dal cavallo al collo) ---
	var tp: Array
	if female:
		tp = [Vector2(0.0, -0.07), Vector2(0.15, -0.05), Vector2(0.18, 0.04), Vector2(0.135, 0.19),
			Vector2(0.15, 0.31), Vector2(0.165, 0.39), Vector2(0.15, 0.47), Vector2(0.14, 0.52),
			Vector2(0.06, 0.56), Vector2(0.05, 0.62), Vector2(0.0, 0.63)]
	else:
		tp = [Vector2(0.0, -0.07), Vector2(0.15, -0.05), Vector2(0.17, 0.05), Vector2(0.155, 0.19),
			Vector2(0.175, 0.32), Vector2(0.19, 0.43), Vector2(0.175, 0.51), Vector2(0.13, 0.55),
			Vector2(0.065, 0.57), Vector2(0.055, 0.63), Vector2(0.0, 0.64)]
	var tp_b: Array = tp.map(func(p): return Vector2(p.x * (b if p.y < 0.55 else 1.0), p.y))
	_part(_hips, MeshUtil.lathe(tp_b, 10, 1.0, 0.64 if female else 0.6), Vector3.ZERO, tex_torso)
	if look.bottom == "gonna":
		var sk := [Vector2(0.15 * b, 0.07), Vector2(0.19 * b, 0.0), Vector2(0.25 * b, -0.2), Vector2(0.29 * b, -0.4), Vector2(0.0, -0.41)]
		_part(_hips, MeshUtil.lathe(sk, 10, 1.0, 0.8), Vector3.ZERO, Ps1.mat(look.bottom_color))

	# --- testa ---
	_head = Node3D.new()
	_head.position.y = 0.6
	_hips.add_child(_head)
	var hp := [Vector2(0.03, 0.0), Vector2(0.065, 0.015), Vector2(0.088, 0.045), Vector2(0.098, 0.09),
		Vector2(0.104, 0.14), Vector2(0.1, 0.185), Vector2(0.085, 0.22), Vector2(0.05, 0.245), Vector2(0.0, 0.252)]
	var hsz := 1.12
	_part(_head, MeshUtil.lathe(hp, 12, 0.94, hsz), Vector3(0, 0.0, 0.0), tex_face)
	_part(_head, MeshUtil.box(Vector3(0.03, 0.05, 0.04)), Vector3(0, 0.105, 0.102 * hsz), Ps1.mat(skin.darkened(0.05)))
	for side in [-1.0, 1.0]:
		_part(_head, MeshUtil.box(Vector3(0.02, 0.05, 0.035)), Vector3(side * 0.098, 0.125, -0.005), Ps1.mat(skin.darkened(0.08)))
	_build_hair(hp, hsz, hair_mat)

	# --- braccia ---
	var sw: float = (0.18 if female else 0.205) * (1.0 + (b - 1.0) * 0.6)
	var sleeve_up := 0.0
	var sleeve_down := 0.0
	match look.top:
		"maglietta":
			sleeve_up = 0.7
		"camicia", "felpa":
			sleeve_up = 1.0
			sleeve_down = 1.0
	var upper_tex := Ps1.textured(SimTextures.limb(look.top_color, skin, sleeve_up, look, 3))
	var fore_tex := Ps1.textured(SimTextures.limb(look.top_color, skin, sleeve_down * 0.9, look, 4, true))
	var ab: float = 0.92 + (b - 1.0) * 0.8
	for side in [-1.0, 1.0]:
		var arm := Node3D.new()
		arm.position = Vector3(side * sw, 0.5, 0.0)
		_hips.add_child(arm)
		var up := [Vector2(0.0, -0.3), Vector2(0.042 * ab, -0.29), Vector2(0.047 * ab, -0.15), Vector2(0.056 * ab, -0.03), Vector2(0.045 * ab, 0.03), Vector2(0.0, 0.05)]
		_part(arm, MeshUtil.lathe(up, 8, 1.0, 0.9), Vector3.ZERO, upper_tex)
		var fore := Node3D.new()
		fore.position.y = -0.29
		arm.add_child(fore)
		var fp := [Vector2(0.0, -0.27), Vector2(0.033 * ab, -0.26), Vector2(0.04 * ab, -0.12), Vector2(0.044 * ab, -0.01), Vector2(0.0, 0.02)]
		_part(fore, MeshUtil.lathe(fp, 8, 1.0, 0.9), Vector3.ZERO, fore_tex)
		var hand := [Vector2(0.0, -0.1), Vector2(0.03, -0.085), Vector2(0.042, -0.04), Vector2(0.035, 0.0), Vector2(0.0, 0.01)]
		_part(fore, MeshUtil.lathe(hand, 6, 1.0, 0.55), Vector3(0, -0.27, 0), skin_mat)
		_arms.append(arm)
		_forearms.append(fore)

	# --- gambe ---
	var leg_cover := 0.0
	var shin_cover := 0.0
	match look.bottom:
		"pantaloni":
			leg_cover = 1.0
			shin_cover = 1.0
		"pantaloncini":
			leg_cover = 0.7
	var thigh_tex := Ps1.textured(SimTextures.limb(look.bottom_color, skin, leg_cover, look, 5))
	var shin_tex := Ps1.textured(SimTextures.limb(look.bottom_color, skin, shin_cover, look, 6, true))
	var lb: float = 0.9 + (b - 1.0) * 0.9
	for side in [-1.0, 1.0]:
		var thigh := Node3D.new()
		thigh.position = Vector3(side * (0.1 if female else 0.095) * (1.0 + (b - 1.0) * 0.5), 0.0, 0.0)
		_hips.add_child(thigh)
		var tpf := [Vector2(0.0, -0.45), Vector2(0.055 * lb, -0.44), Vector2(0.068 * lb, -0.28), Vector2(0.085 * lb, -0.06), Vector2(0.075 * lb, 0.02), Vector2(0.0, 0.04)]
		_part(thigh, MeshUtil.lathe(tpf, 8, 1.0, 1.0), Vector3.ZERO, thigh_tex)
		var shin := Node3D.new()
		shin.position.y = -0.44
		thigh.add_child(shin)
		var sp := [Vector2(0.0, -0.42), Vector2(0.04 * lb, -0.41), Vector2(0.048 * lb, -0.3), Vector2(0.058 * lb, -0.12), Vector2(0.055 * lb, -0.01), Vector2(0.0, 0.02)]
		_part(shin, MeshUtil.lathe(sp, 8, 1.0, 1.0), Vector3.ZERO, shin_tex)
		# scarpa arrotondata: una cupola schiacciata e allungata, punta tonda
		var shoe_pf := [Vector2(0.0, -0.04), Vector2(0.05, -0.039), Vector2(0.062, -0.025), Vector2(0.058, 0.0), Vector2(0.042, 0.022), Vector2(0.0, 0.034)]
		_part(shin, MeshUtil.lathe(shoe_pf, 10, 0.86, 2.05), Vector3(0, -0.442, 0.05), shoe_mat)
		_thighs.append(thigh)
		_shins.append(shin)
	animate(0.0)
	if render_mask != 1:
		apply_layers(self, render_mask)


func _build_hair(hp: Array, hsz: float, mat: Material) -> void:
	var style: String = look.hair_style
	if style in ["calvo", "rasati"]:
		return
	var grow := 1.09 if style != "ricci" else 1.22
	var cap: Array = []
	for p in hp:
		if p.y >= 0.16:
			cap.append(Vector2(p.x * grow + 0.004, p.y + 0.006))
	cap.append(Vector2(0.0, 0.262 if style != "ricci" else 0.285))
	_part(_head, MeshUtil.lathe(cap, 12, 0.96, hsz, -PI, PI, 0.06 if style == "ricci" else 0.0), Vector3.ZERO, mat)
	match style:
		"corti":
			var back := [Vector2(0.1, 0.06), Vector2(0.11, 0.12), Vector2(0.114, 0.18)]
			_part(_head, MeshUtil.lathe(back, 8, 0.96, hsz, PI * 0.55, PI * 1.45), Vector3.ZERO, mat)
		"lunghi":
			var long := [Vector2(0.13, -0.24), Vector2(0.125, -0.1), Vector2(0.118, 0.04), Vector2(0.115, 0.12), Vector2(0.114, 0.18)]
			_part(_head, MeshUtil.lathe(long, 12, 0.98, hsz, PI * 0.33, PI * 1.67), Vector3.ZERO, mat)
		"caschetto":
			var bob := [Vector2(0.122, 0.0), Vector2(0.12, 0.08), Vector2(0.116, 0.14), Vector2(0.114, 0.18)]
			_part(_head, MeshUtil.lathe(bob, 12, 0.98, hsz, PI * 0.38, PI * 1.62), Vector3.ZERO, mat)
		"coda":
			var back := [Vector2(0.1, 0.07), Vector2(0.11, 0.13), Vector2(0.114, 0.18)]
			_part(_head, MeshUtil.lathe(back, 8, 0.96, hsz, PI * 0.55, PI * 1.45), Vector3.ZERO, mat)
			var tail := Node3D.new()
			tail.position = Vector3(0, 0.15, -0.115 * hsz)
			tail.rotation.x = 0.35
			_head.add_child(tail)
			var tp := [Vector2(0.0, -0.3), Vector2(0.025, -0.27), Vector2(0.042, -0.12), Vector2(0.035, -0.01), Vector2(0.0, 0.01)]
			_part(tail, MeshUtil.lathe(tp, 6, 1.0, 1.0), Vector3.ZERO, mat)
		"ricci":
			var back := [Vector2(0.12, 0.04), Vector2(0.13, 0.1), Vector2(0.128, 0.17)]
			_part(_head, MeshUtil.lathe(back, 9, 1.0, hsz, PI * 0.5, PI * 1.5, 0.08), Vector3.ZERO, mat)


func _part(parent: Node3D, mesh: Mesh, pos: Vector3, mat: Material) -> MeshInstance3D:
	var mi := MeshInstance3D.new()
	mi.mesh = mesh
	mi.position = pos
	mi.material_override = mat
	parent.add_child(mi)
	return mi


func set_pose(p: String, seat: float = 0.45, lie: float = 0.0) -> void:
	pose = p
	seat_h = seat
	lie_h = lie
	_t = 0.0


func animate(dt: float) -> void:
	if _hips == null:
		return
	_t += dt
	rotation = Vector3.ZERO
	position = Vector3.ZERO
	_hips.position = Vector3(0, HIP_Y, 0)
	_hips.rotation = Vector3.ZERO
	_head.rotation = Vector3.ZERO
	var legs := [0.0, 0.0]
	var knees := [0.0, 0.0]
	var arms := [0.0, 0.0]
	var arms_z := [-0.06, 0.06]
	var elbows := [-0.08, -0.08]
	match pose:
		"walk":
			var s := sin(_t * 8.5)
			legs = [s * 0.5, -s * 0.5]
			knees = [maxf(0.0, -s) * 0.8 + 0.05, maxf(0.0, s) * 0.8 + 0.05]
			arms = [-s * 0.4, s * 0.4]
			elbows = [-0.25 - maxf(0.0, s) * 0.3, -0.25 - maxf(0.0, -s) * 0.3]
			_hips.position.y = HIP_Y + absf(cos(_t * 8.5)) * 0.025
			_hips.rotation.y = s * 0.06
		"sit", "doze":
			_hips.position.y = seat_h / _height + 0.03
			legs = [-PI * 0.5, -PI * 0.5]
			knees = [PI * 0.5, PI * 0.5]
			arms = [-0.25, -0.25]
			elbows = [-0.9, -0.9]
			if pose == "doze":
				_head.rotation.x = 0.4 + sin(_t * 1.5) * 0.05
		"lie":
			rotation.x = -PI * 0.5
			position = Vector3(0, lie_h + 0.16, HIP_Y * _height)
			arms_z = [-0.02, 0.02]    # braccia lungo i fianchi, sotto la coperta
			elbows = [-0.1, -0.1]
			_head.rotation.x = -0.15
		"bench":
			# panca: sdraiato sulla schiena, spinge il bilanciere su e giù; ogni tanto riprende fiato
			rotation.x = -PI * 0.5
			position = Vector3(0, lie_h + 0.16, HIP_Y * _height)
			var cyc := fmod(_t, 22.0)
			var k := 0.0 if cyc > 18.0 else (0.5 - 0.5 * cos(cyc * 2.4))
			arms = [-1.15 - k * 0.42, -1.15 - k * 0.42]
			arms_z = [-0.42 + k * 0.25, 0.42 - k * 0.25]
			elbows = [-1.25 + k * 1.2, -1.25 + k * 1.2]
			legs = [-1.4, -1.4]
			knees = [1.6, 1.6]
			_head.rotation.x = -0.1
		"dance":
			_hips.position.y = HIP_Y + absf(sin(_t * 6.0)) * 0.07
			_hips.rotation.y = sin(_t * 3.0) * 0.4
			arms = [-2.5 + sin(_t * 6.0) * 0.5, -2.5 - sin(_t * 6.0) * 0.5]
			arms_z = [-0.3, 0.3]
			elbows = [-0.6, -0.6]
			legs = [sin(_t * 6.0) * 0.25, -sin(_t * 6.0) * 0.25]
			knees = [0.2, 0.2]
		"sit_eat", "sit_type", "sit_tv", "sit_piano", "sit_read":
			_hips.position.y = seat_h / _height + 0.03
			legs = [-PI * 0.5, -PI * 0.5]
			knees = [PI * 0.5, PI * 0.5]
			match pose:
				"sit_eat":
					var k := absf(sin(_t * 2.2))
					arms = [-0.55, -0.35 - 0.5 * k]
					elbows = [-1.3, -0.7 - 1.3 * k]
					_head.rotation.x = 0.2 - 0.15 * k
				"sit_piano":
					# mani sulla tastiera, che si spostano lungo i tasti
					arms = [-0.85 + sin(_t * 7.0) * 0.05, -0.85 - sin(_t * 9.0) * 0.05]
					arms_z = [-0.12 + sin(_t * 1.3) * 0.12, 0.12 + sin(_t * 1.1) * 0.12]
					elbows = [-0.75, -0.75]
					_head.rotation.x = 0.12 + sin(_t * 0.8) * 0.05
				"sit_read":
					arms = [-0.75, -0.75]
					elbows = [-1.3, -1.3]
					_head.rotation.x = 0.42 + sin(_t * 0.7) * 0.05
				"sit_type":
					arms = [-0.7 + sin(_t * 11.0) * 0.04, -0.7 - sin(_t * 13.0) * 0.04]
					elbows = [-0.95, -0.95]
					_head.rotation.x = 0.08
				_:
					arms = [-0.25, -0.25]
					elbows = [-0.9, -0.9]
					_head.rotation.y = sin(_t * 0.5) * 0.05
		"cook":
			# gira il mestolo nella padella
			arms = [-0.6, -0.95 + cos(_t * 4.0) * 0.08]
			arms_z = [-0.05, 0.05 + sin(_t * 4.0) * 0.12]
			elbows = [-0.6, -0.75]
			_head.rotation.x = 0.35
		"chop":
			# taglia sul tagliere: il coltello va su e giù
			var k := absf(sin(_t * 9.0))
			arms = [-0.75, -0.8 + k * 0.18]
			arms_z = [0.12, -0.05]
			elbows = [-0.75, -0.6 - k * 0.25]
			_head.rotation.x = 0.45
		"water":
			# avanti e indietro per bagnare tutta la pianta
			arms = [-0.25, -0.85 + sin(_t * 1.6) * 0.12]
			arms_z = [0.0, sin(_t * 1.6) * 0.15]
			elbows = [-0.3, -0.35]
			_head.rotation.x = 0.45
		"harvest":
			var k2 := absf(sin(_t * 3.0))
			arms = [-0.9 - k2 * 0.2, -0.9 + k2 * 0.2]
			elbows = [-0.4, -0.4]
			_head.rotation.x = 0.35 + k2 * 0.1
		"eat":
			var k := absf(sin(_t * 2.2))
			arms = [-0.55, -0.35 - 0.5 * k]
			elbows = [-1.3, -0.7 - 1.3 * k]
			_head.rotation.x = 0.2 - 0.15 * k
		"read":
			arms = [-0.7, -0.7]
			elbows = [-1.25, -1.25]
			_head.rotation.x = 0.4 + sin(_t * 0.7) * 0.05
		"wash":
			arms = [-0.75 + sin(_t * 9.0) * 0.08, -0.75 - sin(_t * 9.0) * 0.08]
			elbows = [-0.8, -0.8]
			_head.rotation.x = 0.4
		"use":
			arms = [-0.55 + sin(_t * 8.0) * 0.08, -0.55 - sin(_t * 8.0) * 0.08]
			elbows = [-1.0, -1.0]
			_head.rotation.x = 0.15
		"telescope":
			# chino sull'oculare, una mano sulla manopola
			_hips.rotation.x = 0.35
			_head.rotation.x = 0.2
			arms = [-1.1, -0.9 + sin(_t * 0.7) * 0.05]
			elbows = [-1.2, -1.0]
		"phone":
			# la cornetta all'orecchio (mano sinistra), l'altra mano gesticola un po'
			arms = [-2.55, -0.25 + sin(_t * 3.0) * 0.12]
			arms_z = [-0.25, 0.08]
			elbows = [-2.2, -0.5 + sin(_t * 3.0) * 0.15]
			_head.rotation.z = -0.18
			_head.rotation.y = sin(_t * 0.8) * 0.1
		"talk":
			arms = [-0.3 + sin(_t * 4.0) * 0.3, -0.1]
			elbows = [-0.9 + sin(_t * 4.0) * 0.3, -0.2]
			_head.rotation.y = sin(_t * 2.0) * 0.15
		"hug":
			# abbraccio vero: entrambe le braccia attorno alla schiena dell'altro
			arms = [-1.35, -1.35]
			arms_z = [0.35, -0.35]
			elbows = [-1.25, -1.25]
			_hips.rotation.y = sin(_t * 1.5) * 0.08
			_head.rotation.z = 0.25
			_head.rotation.x = 0.1
		"highfive":
			var k := clampf(_t * 1.5, 0.0, 1.0)
			arms = [-0.1, -0.4 - k * 2.4]
			elbows = [-0.1, -0.3 * (1.0 - k)]
			arms_z = [-0.06, 0.15]
		"tickle":
			arms = [-1.1 + sin(_t * 14.0) * 0.15, -1.1 - sin(_t * 14.0) * 0.15]
			arms_z = [0.25, -0.25]
			elbows = [-0.8, -0.8]
		"laugh":
			_hips.rotation.x = 0.12 + sin(_t * 12.0) * 0.06
			arms = [-0.4, -0.4]
			arms_z = [-0.25, 0.25]
			elbows = [-1.4, -1.4]
			_head.rotation.x = -0.3 + sin(_t * 12.0) * 0.1
		"rps":
			var shake := absf(sin(_t * 6.0))
			arms = [-0.2, -1.1 + shake * 0.4]
			elbows = [-0.2, -0.6]
		"armwrestle":
			arms = [-0.2, -1.2 + sin(_t * 2.0) * 0.1]
			arms_z = [-0.06, -0.25]
			elbows = [-0.3, -1.5]
			_hips.rotation.x = 0.25
			_head.rotation.x = 0.2
		"console":
			arms = [-0.9, -0.2]
			arms_z = [0.3, 0.06]
			elbows = [-0.5, -0.2]
			_head.rotation.z = 0.2
			_head.rotation.x = 0.15
		"argue":
			arms = [-0.9 + sin(_t * 9.0) * 0.4, -0.9 - sin(_t * 9.0) * 0.4]
			elbows = [-1.2, -1.2]
			_head.rotation.x = -0.1 + sin(_t * 9.0) * 0.08
		"slap":
			var k2 := clampf(_t * 3.0, 0.0, 1.0)
			arms = [-0.1, -1.3]
			arms_z = [-0.06, 0.8 - k2 * 1.5]
			elbows = [-0.1, -0.3]
		"hurt":
			_hips.rotation.x = -0.12
			arms = [-1.6, -0.2]
			elbows = [-2.0, -0.2]
			_head.rotation.y = 0.4
			_head.rotation.x = 0.2
		"reject":
			# si tira indietro: mano alzata, testa che fa no
			_hips.rotation.x = -0.1
			arms = [-0.1, -1.4]
			elbows = [-0.1, -0.4]
			_head.rotation.y = sin(_t * 8.0) * 0.35
		"shower":
			arms = [-2.6, -2.6]
			arms_z = [-0.5, 0.5]
			elbows = [-1.6 + sin(_t * 7.0) * 0.3, -1.6 - sin(_t * 7.0) * 0.3]
			_head.rotation.x = -0.3
		"proud":
			# coraggioso: petto in fuori, mani sui fianchi, poi mostra il bicipite
			_hips.rotation.x = -0.06
			_head.rotation.x = -0.15
			arms = [-0.25, -0.25]
			arms_z = [-0.55, 0.55]
			elbows = [-1.5, -1.5]
			legs = [0.12, -0.12]
			if _t > 1.0:
				var k := minf((_t - 1.0) * 4.0, 1.0)
				arms[1] = lerpf(-0.25, -0.2, k)
				arms_z[1] = lerpf(0.55, 1.55, k)
				elbows[1] = lerpf(-1.5, -2.3 + sin(_t * 6.0) * 0.12, k)
				_head.rotation.y = lerpf(0.0, -0.6, k)
		"wave":
			# normale: saluta con la mano
			var k := minf(_t * 4.0, 1.0)
			arms_z = [-0.06, lerpf(0.06, 2.5, k)]
			elbows = [-0.1, -0.3 + sin(_t * 9.0) * 0.45]
			_head.rotation.z = sin(_t * 1.5) * 0.08
			_hips.rotation.y = sin(_t * 1.2) * 0.05
		"cower":
			# fifone: rannicchiato, mani sul viso, trema e si guarda intorno
			_hips.position.y = HIP_Y - 0.13
			_hips.position.x = sin(_t * 33.0) * 0.008
			_hips.rotation.x = 0.35
			legs = [-0.75, -0.75]
			knees = [1.2, 1.2]
			arms = [-2.1, -2.1]
			arms_z = [-0.25, 0.25]
			elbows = [-2.1, -2.1]
			_head.rotation.x = 0.1
			_head.rotation.y = sin(_t * 2.3) * 0.7 * (0.5 + 0.5 * sin(_t * 0.9))
		"panic":
			arms = [-2.7 + sin(_t * 20.0) * 0.3, -2.7 - sin(_t * 20.0) * 0.3]
			arms_z = [-0.5, 0.5]
			elbows = [-1.2, -1.2]
		"stunned":
			_hips.position.x = sin(_t * 40.0) * 0.012
			_head.rotation.x = -0.35
			arms_z = [-0.02, 0.02]
			elbows = [0.0, 0.0]
		"float":
			arms_z = [-1.2, 1.2]
			elbows = [0.0, 0.0]
			legs = [0.3, -0.1]
			knees = [0.5, 0.6]
			_head.rotation.x = -0.6
			_hips.rotation.y = _t * 1.5
		_:
			arms = [sin(_t * 1.6) * 0.03, -sin(_t * 1.6) * 0.03]
			_head.rotation.y = sin(_t * 0.4) * 0.12
	for i in 2:
		_thighs[i].rotation = Vector3(legs[i], 0, 0)
		_shins[i].rotation = Vector3(knees[i], 0, 0)
		_arms[i].rotation = Vector3(arms[i], 0, arms_z[i])
		_forearms[i].rotation = Vector3(elbows[i], 0, 0)


## Oggetto in mano: "mestolo" (destra), "piatto", "piatto_sporco", "patatine" (sinistra), "" per nessuno.
func set_prop(name: String) -> void:
	if name == prop_name:
		return
	prop_name = name
	if _prop:
		_prop.queue_free()
		_prop = null
	if name == "" or _forearms.size() < 2:
		return
	_prop = Node3D.new()
	var right := name in ["mestolo", "coltello", "forchetta", "annaffiatoio", "bilanciere"]
	var hand: Node3D = _forearms[1] if right else _forearms[0]
	hand.add_child(_prop)
	_prop.position = Vector3(0, -0.33, 0.02)
	if name == "mestolo":
		# il mestolo scende dritto nella padella, non prosegue il braccio
		_prop.rotation.x = 1.55
	match name:
		"mestolo":
			_part(_prop, MeshUtil.box(Vector3(0.02, 0.34, 0.02)), Vector3(0, -0.12, 0.04), Ps1.mat(Color("#8a5a35")))
			_part(_prop, HorrorEntity.sphere(0.04, 0.05), Vector3(0, -0.3, 0.04), Ps1.mat(Color("#c9c9cf")))
		"piatto", "piatto_sporco":
			var plate := _part(_prop, HorrorEntity.cyl(0.13, 0.11, 0.025, 12), Vector3(0, -0.02, 0.06), Ps1.mat(Color("#f2efe8")))
			plate.rotation.x = PI * 0.5
			var food := Color("#c9472d") if name == "piatto" else Color("#6b5a3a")
			for i in (3 if name == "piatto" else 2):
				var f := _part(_prop, HorrorEntity.sphere(0.035 if name == "piatto" else 0.02), Vector3(-0.04 + i * 0.04, -0.03, 0.08), Ps1.mat(food.lightened(i * 0.15)))
				f.scale = Vector3(1, 1, 0.6)
		"cornetta":
			_part(_prop, MeshUtil.box(Vector3(0.05, 0.24, 0.04)), Vector3(0.0, -0.06, 0.05), Ps1.mat(Color("#c93a34")))
			_part(_prop, MeshUtil.box(Vector3(0.07, 0.05, 0.06)), Vector3(0.0, 0.06, 0.07), Ps1.mat(Color("#b8302c")))
			_part(_prop, MeshUtil.box(Vector3(0.07, 0.05, 0.06)), Vector3(0.0, -0.18, 0.07), Ps1.mat(Color("#b8302c")))
		"giornale":
			var sheet := _part(_prop, MeshUtil.box(Vector3(0.42, 0.3, 0.008)), Vector3(0.17, -0.06, 0.1), Ps1.mat(Color("#ebe5d2")))
			sheet.rotation.x = -0.5
			for i in 4:
				_part(sheet, MeshUtil.box(Vector3(0.16, 0.012, 0.002)), Vector3(-0.1 + (i % 2) * 0.19, 0.09 - int(i / 2.0) * 0.08, 0.006), Ps1.mat(Color("#55524a")))
		"libro", "diario":
			# libro aperto davanti al petto: copertina, due pagine
			var col := Color("#7a2a2a") if name == "libro" else Color("#3a2e22")
			var bk := Node3D.new()
			bk.position = Vector3(0.15, -0.05, 0.1)
			bk.rotation.x = -0.6
			_prop.add_child(bk)
			_part(bk, MeshUtil.box(Vector3(0.34, 0.24, 0.012)), Vector3(0, 0, -0.006), Ps1.mat(col))
			var lp := _part(bk, MeshUtil.box(Vector3(0.16, 0.22, 0.02)), Vector3(-0.082, 0, 0.008), Ps1.mat(Color("#efe8d4") if name == "libro" else Color("#d8cba8")))
			lp.rotation.y = 0.12
			var rp := _part(bk, MeshUtil.box(Vector3(0.16, 0.22, 0.02)), Vector3(0.082, 0, 0.008), Ps1.mat(Color("#efe8d4") if name == "libro" else Color("#d8cba8")))
			rp.rotation.y = -0.12
			for i in 3:
				_part(bk, MeshUtil.box(Vector3(0.12, 0.008, 0.002)), Vector3(-0.085, 0.06 - i * 0.04, 0.02), Ps1.mat(Color("#55524a")))
				_part(bk, MeshUtil.box(Vector3(0.12, 0.008, 0.002)), Vector3(0.085, 0.06 - i * 0.04, 0.02), Ps1.mat(Color("#55524a")))
		"bilanciere":
			# tenuto con entrambe le mani: lungo l'asse delle spalle
			_part(_prop, HorrorEntity.cyl(0.025, 0.025, 1.2, 6), Vector3(-0.22, -0.34, 0.03), Ps1.mat(Color("#c9c9cf"))).rotation.z = PI * 0.5
			_part(_prop, HorrorEntity.cyl(0.15, 0.15, 0.07, 10), Vector3(-0.76, -0.34, 0.03), Ps1.mat(Color("#1e1e22"))).rotation.z = PI * 0.5
			_part(_prop, HorrorEntity.cyl(0.15, 0.15, 0.07, 10), Vector3(0.32, -0.34, 0.03), Ps1.mat(Color("#1e1e22"))).rotation.z = PI * 0.5
		"coltello":
			_prop.rotation.x = 1.2
			_part(_prop, MeshUtil.box(Vector3(0.025, 0.09, 0.03)), Vector3(0, -0.02, 0.04), Ps1.mat(Color("#2b2b2b")))
			_part(_prop, MeshUtil.box(Vector3(0.008, 0.14, 0.04)), Vector3(0, -0.13, 0.045), Ps1.mat(Color("#d9dde2")))
		"forchetta":
			_prop.rotation.x = 1.3
			_part(_prop, MeshUtil.box(Vector3(0.012, 0.16, 0.012)), Vector3(0, -0.07, 0.04), Ps1.mat(Color("#c9c9cf")))
			_part(_prop, MeshUtil.box(Vector3(0.03, 0.04, 0.006)), Vector3(0, -0.16, 0.04), Ps1.mat(Color("#c9c9cf")))
		"sacchetto":
			var bag := _part(_prop, HorrorEntity.sphere(0.13, 0.16), Vector3(0, -0.16, 0.04), Ps1.mat(Color("#2a2a2e")))
			bag.scale = Vector3(1.0, 1.25, 0.9)
			_part(_prop, MeshUtil.box(Vector3(0.05, 0.06, 0.03)), Vector3(0, -0.02, 0.04), Ps1.mat(Color("#2a2a2e")))
		"cesto":
			_part(_prop, MeshUtil.box(Vector3(0.3, 0.14, 0.22)), Vector3(0.0, -0.06, 0.12), Ps1.mat(Color("#a8783f")))
			for i in 4:
				_part(_prop, HorrorEntity.sphere(0.05, 0.05), Vector3(-0.08 + (i % 2) * 0.12, 0.02, 0.08 + int(i / 2.0) * 0.08), Ps1.mat([Color("#d63b2a"), Color("#e8c84a"), Color("#5aa84a"), Color("#d6702a")][i]))
		"annaffiatoio":
			# inclinato in avanti, col beccuccio verso la terra
			_prop.rotation.x = 1.2
			_part(_prop, HorrorEntity.cyl(0.08, 0.08, 0.16, 8), Vector3(0, -0.1, 0.06), Ps1.mat(Color("#3f7fbf")))
			_part(_prop, MeshUtil.box(Vector3(0.02, 0.1, 0.1)), Vector3(0, 0.0, -0.02), Ps1.mat(Color("#2f6aa5")))
			var spout := _part(_prop, MeshUtil.box(Vector3(0.022, 0.24, 0.022)), Vector3(0, -0.13, 0.2), Ps1.mat(Color("#3f7fbf")))
			spout.rotation.x = -1.1
			var drops := CPUParticles3D.new()
			drops.position = Vector3(0, -0.2, 0.31)
			drops.amount = 28
			drops.lifetime = 0.45
			drops.direction = Vector3(0, -1, 0.3)
			drops.spread = 8.0
			drops.initial_velocity_min = 0.4
			drops.initial_velocity_max = 0.8
			drops.gravity = Vector3(0, -9.0, 0)
			drops.local_coords = false
			var dm := SphereMesh.new()
			dm.radius = 0.012
			dm.height = 0.03
			dm.radial_segments = 4
			dm.rings = 2
			drops.mesh = dm
			var wm := StandardMaterial3D.new()
			wm.albedo_color = Color(0.55, 0.8, 1.0, 0.8)
			wm.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
			wm.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
			drops.material_override = wm
			_prop.add_child(drops)
		"patatine":
			_part(_prop, MeshUtil.box(Vector3(0.13, 0.2, 0.05)), Vector3(0, -0.06, 0.05), Ps1.mat(Color("#e8c22a")))
			_part(_prop, MeshUtil.box(Vector3(0.135, 0.05, 0.052)), Vector3(0, -0.04, 0.05), Ps1.mat(Color("#c9302c")))
	if render_mask != 1:
		apply_layers(_prop, render_mask)


## Livelli di rendering di tutte le parti (anche degli oggetti in mano).
func set_layers(mask: int) -> void:
	render_mask = mask
	apply_layers(self, mask)


static func apply_layers(n: Node, mask: int) -> void:
	if n is VisualInstance3D:
		n.layers = mask
	for c in n.get_children():
		apply_layers(c, mask)


func prop_node() -> Node3D:
	return _prop


func set_shadows(on: bool) -> void:
	for mi in find_children("*", "MeshInstance3D", true, false):
		(mi as MeshInstance3D).cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_ON if on else GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
