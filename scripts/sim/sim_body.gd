class_name SimBody
extends Node3D
## Corpo del Sim in stile PS1: mesh low-poly a tornio con proporzioni umane,
## articolazioni (bacino, schiena, collo, spalle, gomiti, polsi, anche,
## ginocchia, caviglie), volto e vestiti in pixel-art. Il davanti è +Z.
## Le pose stanno in SimPoses; qui il corpo le fonde tra loro (niente scatti
## tra una posa e l'altra) e ammorbidisce gli spostamenti bruschi del Sim
## (quando si siede, si sdraia o si gira di colpo).

const HIP_Y := SimPoses.HIP_Y
const ONE_SHOT := ["proud", "wave", "highfive", "slap", "handshake"]
const RIGHT_PROPS := ["spugna", "scopino", "straccio", "mestolo", "coltello", "forchetta", "annaffiatoio", "bilanciere", "telecomando", "pennello", "martello", "mangime"]
const BALL := ["root_rot", "pelvis_rot", "spine", "head", "arm0", "arm1", "wrist0", "wrist1", "leg0", "leg1"]

var pose: String = "stand"
var seat_h: float = 0.45
var lie_h: float = 0.0
var look: Dictionary = {}
var gait: String = "walk"           # walk, run, slow, sleep
var walk_phase: float = 0.0
var smooth_follow := true           # il corpo insegue il Sim con morbidezza
## Posa "reach": la mano va verso un punto del mondo. side 0/1, 2 = entrambe;
## base = la posa di partenza ("stand", "sit", "bed_sit").
var reach := {"side": 1, "at": Vector3.ZERO, "base": "stand"}
## L'altro Sim nelle pose a coppia (abbraccio, stretta di mano...).
var partner: SimBody = null
## Le scale su cui sta salendo o scendendo (posa "stairs").
var stair: Node3D = null
var stair_up: bool = true
## Sdraiato rannicchiato (pisolino sul divano).
var lie_curl: bool = false
## Il bilanciere sta tra le due mani (lo mette la posa della panca).
var bar_hands: bool = false
## Quanto è girato su un fianco mentre dorme (−1.25 … 1.25): la coperta lo segue.
var sleep_roll: float = 0.0
## Pulizie: altezza e distanza del punto su cui si lavora, piano orizzontale o verticale.
var work := {"h": 0.9, "d": 0.45, "v": false}
var rseed: float = 0.0
var shoulder_w: float = 0.2
var hip_w: float = 0.095

var _t: float = 0.0
var _rig: Node3D
var _hips: Node3D
var _chest: Node3D
var _head: Node3D
var _thighs: Array[Node3D] = []
var _shins: Array[Node3D] = []
var _feet: Array[Node3D] = []
var _arms: Array[Node3D] = []
var _forearms: Array[Node3D] = []
var _hands: Array[Node3D] = []
var _height: float = 1.0
var _prop: Node3D
var render_mask: int = 1               # livelli di rendering (i Sim veri non si vedono negli specchi)
var prop_name: String = ""

# fusione tra le pose
var _cur: BodyPose
var _from: BodyPose
var _from_pose := ""
var _blend := 1.0
var _blend_dur := 0.0
var _qt := {}        # ultime rotazioni d'arrivo (col segno tenuto coerente)
var _qt2 := {}
# inseguimento morbido del Sim
var _vis_ok := false
var _vis_q := Quaternion.IDENTITY
var _off := Vector3.ZERO
var _last_par := Vector3.ZERO
var _last_vis := Vector3.ZERO
var _step_avg := 0.0
var _moved := 0.0
var _gp: Dictionary = {}


func build(appearance: Dictionary) -> void:
	look = SimLook.normalized(appearance)
	for c in get_children():
		remove_child(c)
		c.queue_free()
	_thighs.clear()
	_shins.clear()
	_feet.clear()
	_arms.clear()
	_forearms.clear()
	_hands.clear()
	_prop = null
	rseed = float(absi(hash(str(appearance))) % 1000) * 0.0137
	prop_name = ""

	var female: bool = look.sex == "donna"
	var b: float = {"magra": 0.86, "media": 1.0, "robusta": 1.2}.get(look.build, 1.0)
	_height = 0.95 if female else 1.0
	var skin: Color = look.skin
	var skin_mat := Ps1.mat(skin)
	var tex_face := Ps1.textured(SimTextures.face(look))
	var tex_torso := Ps1.textured(SimTextures.torso(look))
	var hair_mat := Ps1.textured(SimTextures.hair(look.hair, look))
	var shoe_mat: Material = Ps1.textured(SimTextures.shoe(look.shoes, look))
	if look.get("barefoot", false):
		shoe_mat = skin_mat       # scalzo (doccia, bagno): il piede è pelle

	var root := Node3D.new()
	root.name = "Scheletro"
	root.scale = Vector3.ONE * _height
	add_child(root)
	_rig = root
	_hips = Node3D.new()
	_hips.position.y = HIP_Y
	root.add_child(_hips)
	_chest = Node3D.new()
	_chest.position.y = SimPoses.SPINE_Y
	_hips.add_child(_chest)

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
	# il busto è in due pezzi (bacino e petto) perché la schiena si possa piegare;
	# il pezzo di sotto sale un po' dentro quello di sopra, così non si apre una fessura
	var sy := SimPoses.SPINE_Y
	var uv0: float = tp_b[0].y
	var uv1: float = tp_b[tp_b.size() - 1].y
	var lower: Array = []
	var upper: Array = [Vector2(0.0, 0.0)]
	for k in tp_b.size():
		var q: Vector2 = tp_b[k]
		if q.y < sy:
			lower.append(q)
		else:
			upper.append(Vector2(q.x, q.y - sy))
	var r_at := _radius_at(tp_b, sy)
	upper.insert(1, Vector2(r_at, 0.0))
	lower.append(Vector2(r_at, sy))
	lower.append(Vector2(_radius_at(tp_b, sy + 0.05) * 0.96, sy + 0.05))
	lower.append(Vector2(0.0, sy + 0.05))
	var tsz := 0.64 if female else 0.6
	_part(_hips, MeshUtil.lathe(lower, 10, 1.0, tsz, -PI, PI, 0.0, uv0, uv1), Vector3.ZERO, tex_torso)
	_part(_chest, MeshUtil.lathe(upper, 10, 1.0, tsz, -PI, PI, 0.0, uv0 - sy, uv1 - sy), Vector3.ZERO, tex_torso)
	if look.bottom == "gonna":
		var sk := [Vector2(0.15 * b, 0.07), Vector2(0.19 * b, 0.0), Vector2(0.25 * b, -0.2), Vector2(0.29 * b, -0.4), Vector2(0.0, -0.41)]
		_part(_hips, MeshUtil.lathe(sk, 10, 1.0, 0.8), Vector3.ZERO, Ps1.mat(look.bottom_color))

	# --- testa ---
	_head = Node3D.new()
	_head.position.y = SimPoses.HEAD_Y
	_chest.add_child(_head)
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
	shoulder_w = sw
	for side in [-1.0, 1.0]:
		var arm := Node3D.new()
		arm.position = Vector3(side * sw, SimPoses.SHOULDER_Y, 0.0)
		_chest.add_child(arm)
		var up := [Vector2(0.0, -0.3), Vector2(0.042 * ab, -0.29), Vector2(0.047 * ab, -0.15), Vector2(0.056 * ab, -0.03), Vector2(0.045 * ab, 0.03), Vector2(0.0, 0.05)]
		_part(arm, MeshUtil.lathe(up, 8, 1.0, 0.9), Vector3.ZERO, upper_tex)
		var fore := Node3D.new()
		fore.position.y = -0.29
		arm.add_child(fore)
		var fp := [Vector2(0.0, -0.27), Vector2(0.033 * ab, -0.26), Vector2(0.04 * ab, -0.12), Vector2(0.044 * ab, -0.01), Vector2(0.0, 0.02)]
		_part(fore, MeshUtil.lathe(fp, 8, 1.0, 0.9), Vector3.ZERO, fore_tex)
		var wrist := Node3D.new()
		wrist.position.y = -0.27
		fore.add_child(wrist)
		var hand := [Vector2(0.0, -0.1), Vector2(0.03, -0.085), Vector2(0.042, -0.04), Vector2(0.035, 0.0), Vector2(0.0, 0.01)]
		_part(wrist, MeshUtil.lathe(hand, 6, 1.0, 0.55), Vector3.ZERO, skin_mat)
		_arms.append(arm)
		_forearms.append(fore)
		_hands.append(wrist)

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
	hip_w = (0.1 if female else 0.095) * (1.0 + (b - 1.0) * 0.5)
	for side in [-1.0, 1.0]:
		var thigh := Node3D.new()
		thigh.position = Vector3(side * hip_w, 0.0, 0.0)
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
		var ankle := Node3D.new()
		ankle.position.y = -0.42
		shin.add_child(ankle)
		_part(ankle, MeshUtil.lathe(shoe_pf, 10, 0.86, 2.05), Vector3(0, -0.022, 0.05), shoe_mat)
		_thighs.append(thigh)
		_shins.append(shin)
		_feet.append(ankle)
	_cur = null
	_blend = 1.0
	_blend_dur = 0.0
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


## Cambia posa. Il corpo ci arriva fondendo la posa di adesso con quella nuova
## (con instant salta subito, per esempio nell'anteprima di Crea famiglia).
func set_pose(p: String, seat: float = 0.45, lie: float = 0.0, instant: bool = false, dur: float = -1.0) -> void:
	if p == pose and is_equal_approx(seat, seat_h) and is_equal_approx(lie, lie_h) and not instant:
		if p in ONE_SHOT:
			_t = 0.0
		return
	var old := pose
	pose = p
	seat_h = seat
	lie_h = lie
	_t = 0.0
	if instant or _cur == null:
		_blend = 1.0
		_blend_dur = 0.0
		_from = null
		return
	_from = _cur.copy()
	_from_pose = old
	_blend = 0.0
	# i movimenti grandi durano un po' di più: mai più di ~5 radianti al secondo
	var far := BodyPose.distance(_from, SimPoses.eval(self, p, 0.0))
	_blend_dur = maxf(SimPoses.transition(old, p), far / 5.0) if dur <= 0.0 else dur
	_qt.clear()
	_qt2.clear()


func height_scale() -> float:
	return _height


## Un punto del mondo nelle misure del manichino (per la posa "reach").
func rig_local(world: Vector3) -> Vector3:
	if _rig == null or not _rig.is_inside_tree():
		return Vector3(0, 1.0, 0.4)
	return _rig.global_transform.affine_inverse() * world


## Un punto del manichino nel mondo (l'inverso di rig_local).
func rig_world(local: Vector3) -> Vector3:
	if _rig == null or not _rig.is_inside_tree():
		return global_position + local
	return _rig.global_transform * local


## Il lato della mano che tiene l'oggetto (-1 se non tiene niente).
func prop_side() -> int:
	if prop_name == "":
		return -1
	return 1 if prop_name in RIGHT_PROPS else 0


## Parametri dell'andatura, che passano con dolcezza da una all'altra.
func gait_params() -> Dictionary:
	return _gp


## La posa che il corpo ha adesso (dopo le fusioni).
func current_pose() -> BodyPose:
	return _cur


func animate(dt: float) -> void:
	if _hips == null:
		return
	_t += dt
	_follow(dt)
	_update_gait(dt)
	if pose == "walk":
		walk_phase += clampf(_moved / maxf(float(_gp.step), 0.1) * PI, 0.0, 2.4)
	bar_hands = false
	var target := SimPoses.eval(self, pose, _t)
	var out := target
	if _from != null and _blend < _blend_dur:
		_blend = minf(_blend + dt, _blend_dur)
		var u := smoothstep(0.0, 1.0, _blend / _blend_dur)
		if (_from_pose in SimPoses.LYING) != (pose in SimPoses.LYING) and not "bed_sit" in [_from_pose, pose] and not "bench_sit" in [_from_pose, pose]:
			# a letto ci si siede prima a gambe distese, poi ci si corica (e al contrario);
			# sulla panca pesi invece si sta a cavalcioni, le gambe ai lati
			var bench := "bench" in [_from_pose, pose]
			var mid := SimPoses.bench_sit(self, _t) if bench else SimPoses.bed_sit(self, _t)
			var k := _blend / _blend_dur
			if k < 0.5:
				out = _locked_mix(_from, mid, smoothstep(0.0, 1.0, k * 2.0), _qt)
			else:
				out = _locked_mix(mid, target, smoothstep(0.0, 1.0, k * 2.0 - 1.0), _qt2)
		else:
			out = _locked_mix(_from, target, u, _qt)
		if SimPoses.needs_via(_from_pose, pose):
			SimPoses.add_via(out, _from_pose, pose, sin(u * PI))
	_cur = out
	_apply(out)
	_place_bar()


## Il bilanciere si tiene con due mani: sta a metà tra i polsi, lungo la linea che li unisce.
func _place_bar() -> void:
	if prop_name != "bilanciere" or _prop == null or _hands.size() < 2:
		return
	var a: Vector3 = _hands[0].global_position
	var c: Vector3 = _hands[1].global_position
	var hand: Node3D = _prop.get_parent()
	if hand == null:
		return
	# il bilanciere sta nei palmi, non ai polsi: il centro della mano è poco oltre il polso
	a = _hands[0].global_transform * Vector3(0, -0.055, 0)
	c = _hands[1].global_transform * Vector3(0, -0.055, 0)
	var mid := (a + c) * 0.5
	var x := (c - a)
	if x.length() < 0.05:
		return
	x = x.normalized()
	var up := Vector3.UP if absf(x.dot(Vector3.UP)) < 0.9 else Vector3.FORWARD
	var z := x.cross(up).normalized()
	var y := z.cross(x)
	_prop.global_transform = Transform3D(Basis(x, y, z), mid)


## Fonde a verso b. Le articolazioni a sfera ruotano per la strada scelta al
## primo fotogramma: anche se la posa d'arrivo si muove, non cambiano mai verso
## (altrimenti a mezzo giro farebbero uno scatto dall'altra parte).
func _locked_mix(a: BodyPose, b: BodyPose, u: float, refs: Dictionary) -> BodyPose:
	var out := BodyPose.mix(a, b, u)
	for f in BALL:
		var qa := Basis.from_euler(a.get(f)).get_rotation_quaternion()
		var qb := Basis.from_euler(b.get(f)).get_rotation_quaternion()
		var ref: Quaternion = refs.get(f, qa)
		if qb.dot(ref) < 0.0:
			qb = -qb
		refs[f] = qb
		out.set(f, Basis(qa.slerpni(qb, u)).get_euler())
	return out


## Punto da guardare (la TV): la testa ci si gira, ma solo quanto un collo vero.
var look_point: Variant = null
var _look_k := 0.0


func _apply(p: BodyPose) -> void:
	if look_point != null or _look_k > 0.0:
		_look_k = move_toward(_look_k, 1.0 if look_point != null else 0.0, 0.05)
		if look_point != null:
			var loc := SimPoses.chest_point(p, rig_local(look_point))
			var yaw := clampf(atan2(loc.x, maxf(loc.z, 0.05)), -1.0, 1.0)    # niente teste da gufo
			var pitch := clampf(-atan2(loc.y - SimPoses.HEAD_Y - 0.1, maxf(Vector2(loc.x, loc.z).length(), 0.1)), -0.45, 0.45)
			set_meta("look_hp", Vector2(yaw, pitch))
		var hp: Vector2 = get_meta("look_hp", Vector2.ZERO)
		p.head = Vector3(lerpf(p.head.x, hp.y, _look_k), lerpf(p.head.y, hp.x, _look_k), p.head.z)
	_rig.position = p.root_pos
	_rig.rotation = p.root_rot
	_hips.position = Vector3(0, HIP_Y, 0) + p.pelvis
	_hips.rotation = p.pelvis_rot
	_chest.rotation = p.spine
	_head.rotation = p.head
	_arms[0].rotation = p.arm0
	_arms[1].rotation = p.arm1
	_forearms[0].rotation = Vector3(p.elbow0, 0, 0)
	_forearms[1].rotation = Vector3(p.elbow1, 0, 0)
	_hands[0].rotation = p.wrist0
	_hands[1].rotation = p.wrist1
	_thighs[0].rotation = p.leg0
	_thighs[1].rotation = p.leg1
	_shins[0].rotation = Vector3(p.knee0, 0, 0)
	_shins[1].rotation = Vector3(p.knee1, 0, 0)
	_feet[0].rotation = Vector3(p.ankle0, 0, 0)
	_feet[1].rotation = Vector3(p.ankle1, 0, 0)


func _update_gait(dt: float) -> void:
	var want: Dictionary = SimPoses.GAITS.get(gait, SimPoses.GAITS.walk)
	if _gp.is_empty():
		_gp = want.duplicate()
		return
	var k := 1.0 - exp(-dt * 4.0)
	for key in want:
		_gp[key] = lerpf(float(_gp[key]), float(want[key]), k)


## Il corpo segue il Sim: se il Sim viene spostato o girato di colpo (si siede,
## si sdraia, si mette davanti a un mobile) il corpo ci arriva in un attimo
## invece di teletrasportarsi. Mentre cammina invece lo segue alla lettera.
func _follow(dt: float) -> void:
	var par := get_parent() as Node3D
	if not smooth_follow or par == null or not is_inside_tree():
		transform = Transform3D.IDENTITY
		_vis_ok = false
		_moved = 0.0
		return
	var pg := par.global_transform
	var q_par := pg.basis.get_rotation_quaternion()
	if not _vis_ok or not par.is_visible_in_tree():
		_vis_ok = true
		_off = Vector3.ZERO
		_vis_q = q_par
		_last_par = pg.origin
		_last_vis = pg.origin
		_moved = 0.0
		transform = Transform3D.IDENTITY
		return
	var d := pg.origin - _last_par
	_last_par = pg.origin
	var dl := d.length()
	if dl > 2.5:
		# teletrasporto vero (cambio di piano, uscita di casa): niente inseguimento
		_off = Vector3.ZERO
		_vis_q = q_par
		_last_vis = pg.origin
	elif dl > 0.0:
		if pose == "walk":
			if dl > maxf(0.25, _step_avg * 2.5):
				_off -= d
			_step_avg = lerpf(_step_avg, minf(dl, 1.0), 0.2)
		else:
			_off -= d
	var settle := 0.3 if _blend >= _blend_dur else maxf(_blend_dur, 0.3)
	_off *= exp(-dt * 4.5 / settle)
	if _off.length() < 0.0005:
		_off = Vector3.ZERO
	var kr := 13.0 if pose == "walk" else 4.5 / settle
	_vis_q = _vis_q.slerp(q_par, 1.0 - exp(-dt * kr)).normalized()
	var origin := pg.origin + _off
	global_transform = Transform3D(Basis(_vis_q).scaled(pg.basis.get_scale()), origin)
	_moved = Vector2(origin.x - _last_vis.x, origin.z - _last_vis.z).length()
	_last_vis = origin


static func _radius_at(prof: Array, y: float) -> float:
	for k in prof.size() - 1:
		var a: Vector2 = prof[k]
		var c: Vector2 = prof[k + 1]
		if y >= a.y and y <= c.y:
			return lerpf(a.x, c.x, (y - a.y) / maxf(c.y - a.y, 0.0001))
	return 0.1


var plate_count := 1     # quanti piatti sporchi ci sono nella pila in mano ("pila_piatti")


## Oggetto in mano: "mestolo" (destra), "piatto", "piatto_sporco", "patatine" (sinistra), "" per nessuno.
func set_prop(name: String) -> void:
	if name == prop_name:
		return
	prop_name = name
	if _prop:
		_prop.queue_free()
		_prop = null
	if name == "" or _hands.size() < 2:
		return
	_prop = Node3D.new()
	var right := name in RIGHT_PROPS
	var hand: Node3D = _hands[1] if right else _hands[0]
	hand.add_child(_prop)
	_prop.position = Vector3(0, -0.06, 0.02)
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
		"pila_piatti":
			# la pila dei piatti sporchi raccolti in giro per casa, uno sopra l'altro
			for k in clampi(plate_count, 1, 12):
				var pl := _part(_prop, HorrorEntity.cyl(0.13, 0.11, 0.025, 12), Vector3(0, -0.02, 0.06 + k * 0.028), Ps1.mat(Color("#f2efe8").darkened(0.04 * (k % 2))))
				pl.rotation.x = PI * 0.5
				var cr := _part(_prop, HorrorEntity.sphere(0.02), Vector3(-0.03 + (k % 3) * 0.03, -0.03, 0.073 + k * 0.028), Ps1.mat(Color("#6b5a3a")))
				cr.scale = Vector3(1, 1, 0.5)
		"ciotola", "ciotola_sporca":
			var bowl := _part(_prop, HorrorEntity.cyl(0.085, 0.05, 0.06, 12), Vector3(0, -0.02, 0.07), Ps1.mat(Color("#e9eef2")))
			bowl.rotation.x = PI * 0.5
			if name == "ciotola":
				var milk := _part(_prop, HorrorEntity.cyl(0.078, 0.078, 0.008, 12), Vector3(0, -0.02, 0.098), Ps1.mat(Color("#fbfaf4")))
				milk.rotation.x = PI * 0.5
				for i in 5:
					var c := _part(_prop, MeshUtil.box(Vector3(0.022, 0.022, 0.01)), Vector3(cos(i * 1.3) * 0.045, -0.02 + sin(i * 1.3) * 0.045, 0.104), Ps1.mat(Color("#d9a23f").darkened(0.08 * (i % 2))))
					c.rotation.z = i * 0.7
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
			# tenuto con entrambe le mani: _place_bar lo mette ogni volta tra i polsi
			_part(_prop, HorrorEntity.cyl(0.025, 0.025, 1.2, 6), Vector3.ZERO, Ps1.mat(Color("#c9c9cf"))).rotation.z = PI * 0.5
			_part(_prop, HorrorEntity.cyl(0.15, 0.15, 0.07, 10), Vector3(-0.5, 0, 0), Ps1.mat(Color("#1e1e22"))).rotation.z = PI * 0.5
			_part(_prop, HorrorEntity.cyl(0.15, 0.15, 0.07, 10), Vector3(0.5, 0, 0), Ps1.mat(Color("#1e1e22"))).rotation.z = PI * 0.5
		"coltello":
			_prop.rotation.x = 1.2
			_part(_prop, MeshUtil.box(Vector3(0.025, 0.09, 0.03)), Vector3(0, -0.02, 0.04), Ps1.mat(Color("#2b2b2b")))
			_part(_prop, MeshUtil.box(Vector3(0.008, 0.14, 0.04)), Vector3(0, -0.13, 0.045), Ps1.mat(Color("#d9dde2")))
		"forchetta":
			_prop.rotation.x = 1.3
			_part(_prop, MeshUtil.box(Vector3(0.012, 0.16, 0.012)), Vector3(0, -0.07, 0.04), Ps1.mat(Color("#c9c9cf")))
			_part(_prop, MeshUtil.box(Vector3(0.03, 0.04, 0.006)), Vector3(0, -0.16, 0.04), Ps1.mat(Color("#c9c9cf")))
		"spugna":
			_part(_prop, MeshUtil.box(Vector3(0.09, 0.05, 0.06)), Vector3(0, -0.04, 0.04), Ps1.mat(Color("#f2d24a")))
			_part(_prop, MeshUtil.box(Vector3(0.09, 0.015, 0.06)), Vector3(0, -0.072, 0.04), Ps1.mat(Color("#3f9a52")))
		"straccio":
			var cl := _part(_prop, MeshUtil.box(Vector3(0.12, 0.02, 0.1)), Vector3(0, -0.05, 0.04), Ps1.mat(Color("#d8e4ee")))
			cl.rotation.z = 0.2
		"scopino":
			# lo scopino del WC: manico bianco e setole grigie in fondo
			_part(_prop, HorrorEntity.cyl(0.012, 0.012, 0.34, 6), Vector3(0, -0.15, 0.03), Ps1.mat(Color("#f2f2ee")))
			_part(_prop, HorrorEntity.sphere(0.045, 0.07), Vector3(0, -0.34, 0.03), Ps1.mat(Color("#8f959c")))
		"sturalavandini":
			# manico di legno lungo le dita, ventosa rossa in fondo
			_part(_prop, HorrorEntity.cyl(0.014, 0.014, 0.45, 6), Vector3(0, -0.22, 0.03), Ps1.mat(Color("#9a6a3c")))
			_part(_prop, HorrorEntity.cyl(0.035, 0.07, 0.07, 10), Vector3(0, -0.47, 0.03), Ps1.mat(Color("#b8262a")))
		"mocio":
			# manico lungo (1.15) e frange in fondo, dove arriva il pavimento
			_part(_prop, HorrorEntity.cyl(0.013, 0.013, 1.15, 6), Vector3(0, -0.5, 0.03), Ps1.mat(Color("#3d7fd0")))
			var head := _part(_prop, HorrorEntity.cyl(0.11, 0.07, 0.1, 10), Vector3(0, -1.1, 0.03), Ps1.mat(Color("#ece6d4")))
			head.scale = Vector3(1.0, 1.0, 0.8)
		"sacco":
			# il sacco della spazzatura, grosso e pesante: pende dalla mano fino al ginocchio
			var sack := _part(_prop, HorrorEntity.sphere(0.2, 0.28), Vector3(0, -0.3, 0.02), Ps1.mat(Color("#1d1d22")))
			sack.scale = Vector3(1.0, 1.3, 0.85)
			_part(_prop, MeshUtil.box(Vector3(0.07, 0.1, 0.04)), Vector3(0, -0.05, 0.02), Ps1.mat(Color("#1d1d22")))
			_part(_prop, MeshUtil.box(Vector3(0.05, 0.03, 0.05)), Vector3(0, 0.0, 0.02), Ps1.mat(Color("#e8c84a")))
		"giornale_rotolo":
			var roll := _part(_prop, HorrorEntity.cyl(0.04, 0.04, 0.3, 8), Vector3(0, -0.04, 0.04), Ps1.mat(Color("#e9e2cf")))
			roll.rotation.z = PI * 0.5
			_part(_prop, HorrorEntity.cyl(0.043, 0.043, 0.05, 8), Vector3(0, -0.04, 0.04), Ps1.mat(Color("#b8312a"))).rotation.z = PI * 0.5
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
		"pennello":
			_prop.rotation.x = 1.2
			_part(_prop, MeshUtil.box(Vector3(0.015, 0.22, 0.015)), Vector3(0, -0.06, 0.04), Ps1.mat(Color("#c9a24a")))
			_part(_prop, MeshUtil.box(Vector3(0.022, 0.05, 0.02)), Vector3(0, -0.19, 0.04), Ps1.mat(Color("#c93a34")))
		"martello":
			_prop.rotation.x = 1.3
			_part(_prop, MeshUtil.box(Vector3(0.025, 0.26, 0.025)), Vector3(0, -0.08, 0.04), Ps1.mat(Color("#8a5a35")))
			_part(_prop, MeshUtil.box(Vector3(0.11, 0.045, 0.045)), Vector3(0, -0.2, 0.04), Ps1.mat(Color("#5a5f66")))
		"mangime":
			_part(_prop, HorrorEntity.cyl(0.035, 0.035, 0.09, 8), Vector3(0, -0.04, 0.04), Ps1.mat(Color("#e8a23a")))
		"lettera":
			_part(_prop, MeshUtil.box(Vector3(0.16, 0.1, 0.006)), Vector3(0, -0.05, 0.04), Ps1.mat(Color("#f2efe4")))
		"boccetta":
			_part(_prop, HorrorEntity.cyl(0.025, 0.025, 0.08, 8), Vector3(0, -0.04, 0.04), Ps1.mat(Color("#d8822a")))
			_part(_prop, HorrorEntity.cyl(0.027, 0.027, 0.02, 8), Vector3(0, 0.005, 0.04), Ps1.mat(Color("#f2f2f2")))
		"telecomando":
			_part(_prop, MeshUtil.box(Vector3(0.045, 0.16, 0.025)), Vector3(0, -0.05, 0.03), Ps1.mat(Color("#232326")))
			_part(_prop, MeshUtil.box(Vector3(0.012, 0.012, 0.006)), Vector3(0, -0.11, 0.045), Ps1.mat(Color("#d63b2a")))
		"tazza":
			_part(_prop, HorrorEntity.cyl(0.035, 0.03, 0.06, 10), Vector3(0, -0.04, 0.05), Ps1.mat(Color("#f4f0e6")))
			_part(_prop, HorrorEntity.cyl(0.03, 0.03, 0.005, 10), Vector3(0, -0.012, 0.05), Ps1.mat(Color("#4a2a1a")))
			_part(_prop, MeshUtil.box(Vector3(0.012, 0.03, 0.025)), Vector3(0.04, -0.04, 0.05), Ps1.mat(Color("#f4f0e6")))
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
