class_name SimPoses
extends RefCounted
## Il catalogo delle pose del Sim. Ogni posa è una funzione del tempo che
## restituisce una BodyPose; il corpo poi le fonde tra loro, quindi qui non
## serve preoccuparsi dei passaggi. Le mani si mettono nel punto voluto con la
## cinematica inversa (spalla-gomito-mano), i piedi restano piantati a terra.
## Tutte le misure sono "del manichino": un uomo alto 1 (si scala con l'altezza).

const HIP_Y := 0.92        # altezza delle anche in piedi
const SPINE_Y := 0.12      # la schiena si piega 12 cm sopra le anche
const SHOULDER_Y := 0.38   # spalle rispetto alla schiena
const HEAD_Y := 0.48       # collo rispetto alla schiena
const UPPER := 0.29        # braccio
const FORE := 0.33         # avambraccio fino al centro della mano
const THIGH := 0.44
const SHIN := 0.42
const SOLE := 0.062        # caviglia sopra il pavimento

## Andature: passo (metri), oscillazioni di gambe e braccia, piegamento del busto...
const GAITS := {
	"walk": {"step": 0.68, "duty": 0.5, "low": 0.0, "lift": 0.085, "bob": 0.045, "drop": 0.008, "arm": 0.32, "elbow": -0.22, "lean": 0.05, "head": 0.0, "yaw": 0.07, "sway": 0.016, "width": 0.1},
	"run": {"step": 0.98, "duty": 0.38, "low": 0.19, "lift": 0.16, "bob": 0.06, "drop": 0.02, "arm": 0.5, "elbow": -1.35, "lean": 0.2, "head": -0.1, "yaw": 0.1, "sway": 0.012, "width": 0.11},
	"slow": {"step": 0.46, "duty": 0.55, "low": 0.0, "lift": 0.045, "bob": 0.02, "drop": 0.035, "arm": 0.1, "elbow": -0.1, "lean": 0.24, "head": 0.32, "yaw": 0.03, "sway": 0.024, "width": 0.11},
	# il ladro: accucciato, passi corti in punta di piedi, braccia su davanti al petto
	"sneak": {"step": 0.34, "duty": 0.62, "low": 0.0, "lift": 0.07, "bob": 0.012, "drop": 0.17, "arm": 0.05, "elbow": -1.5, "lean": 0.42, "head": -0.28, "yaw": 0.12, "sway": 0.03, "width": 0.14},
	"sleep": {"step": 0.4, "duty": 0.55, "low": 0.0, "lift": 0.035, "bob": 0.015, "drop": 0.01, "arm": 0.0, "elbow": -0.04, "lean": -0.05, "head": 0.12, "yaw": 0.02, "sway": 0.02, "width": 0.1},
}

const SEATED := ["bench_sit", "sit", "doze", "sit_eat", "sit_type", "sit_game", "sit_tv", "sit_piano", "sit_read", "bed_sit", "remote"]
const LYING := ["lie", "bench"]


# --- passaggi tra le pose --------------------------------------------------------

## Quanto dura il passaggio dalla posa a alla posa b (secondi di gioco).
static func transition(a: String, b: String) -> float:
	var la := a in LYING
	var lb := b in LYING
	if la != lb:
		return 1.7
	if (a in SEATED) != (b in SEATED):
		return 0.75
	if a == "walk" or b == "walk":
		return 0.3
	return 0.25


## Per sedersi, alzarsi, sdraiarsi e rialzarsi non basta fondere le due pose:
## a metà strada ci si china in avanti (o si tirano su le ginocchia per entrare
## nel letto). w va da 0 a 1 e torna a 0 durante il passaggio.
static func add_via(p: BodyPose, a: String, b: String, w: float) -> void:
	if (a in LYING) != (b in LYING):
		return     # coricarsi passa per bed_sit (vedi SimBody)
	if (a in SEATED) != (b in SEATED):
		# il peso va in avanti sopra i piedi, le braccia avanti per bilanciare
		p.spine = pitch(p.spine, 0.5 * w)
		p.head = pitch(p.head, -0.25 * w)
		p.arm0 = pitch(p.arm0, -0.35 * w)
		p.arm1 = pitch(p.arm1, -0.35 * w)
		p.elbow0 -= 0.25 * w
		p.elbow1 -= 0.25 * w
		p.pelvis.z += 0.04 * w


## Ruota un'articolazione in avanti/indietro attorno all'asse del genitore
## (vale anche quando gli angoli sono vicini al punto in cui si "incastrano").
static func pitch(v: Vector3, dx: float) -> Vector3:
	if dx == 0.0:
		return v
	return (Basis(Vector3.RIGHT, dx) * Basis.from_euler(v)).get_euler()


static func needs_via(a: String, b: String) -> bool:
	return (a in LYING) != (b in LYING) or (a in SEATED) != (b in SEATED)


# --- il catalogo ----------------------------------------------------------------

static func eval(b: SimBody, name: String, t: float) -> BodyPose:
	var p := BodyPose.new()
	match name:
		"stand":
			_stand(b, p, t, true)
		"walk":
			_walk(b, p)
		"talk":
			_talk(b, p, t)
		"phone":
			_phone(b, p, t)
		"eat":
			_eat_standing(b, p, t)
		"read":
			_read(b, p, t, false)
		"use":
			_use(b, p, t)
		"wash":
			_wash(b, p, t)
		"cook":
			_cook(b, p, t)
		"chop":
			_chop(b, p, t)
		"shower":
			_shower(b, p, t)
		"sit":
			_sit(b, p, t, true)
		"doze":
			_doze(b, p, t)
		"sit_tv":
			_sit_tv(b, p, t)
		"sit_eat":
			_sit_eat(b, p, t)
		"sit_read":
			_read(b, p, t, true)
		"sit_type":
			_sit_type(b, p, t)
		"sit_game":
			_sit_game(b, p, t)
		"lie":
			_lie(b, p, t)
		"bed_sit":
			_assign(p, bed_sit(b, t))
		"reach":
			_reach(b, p, t)
		"stairs":
			_stairs(b, p, t)
		"bench":
			_bench(b, p, t)
		"bench_sit":
			_assign(p, bench_sit(b, t))
		"undress", "undress2":
			_undress(b, p, t, name == "undress2")
		"pants":
			_pants(b, p, t)
		"remote":
			_remote(b, p, t)
		"step":
			_step(b, p, t)
		"kneel":
			# in ginocchio (un ginocchio a terra), testa bassa, una mano sul viso
			p.pelvis = Vector3(0.0, -0.42, 0.0)
			p.spine.x = 0.25 + 0.03 * sin(t * 1.2)
			p.head.x = 0.45
			plant_feet(b, p, Vector3(-0.1, SOLE, 0.35), Vector3(0.1, 0.12, -0.32))
			arm_ik(b, p, 1, head_point(p, Vector3(0.03, 0.12, 0.14)), Vector3(1.0, -1.0, 0.2))
			arm_ik_rig(b, p, 0, Vector3(-0.12, 0.62, 0.38), Vector3(-1.0, -0.6, -0.3))
		"dry":
			# si scrolla le mani bagnate
			_stand_base(b, p, t)
			for sd in 2:
				var sg := -1.0 if sd == 0 else 1.0
				arm_ik(b, p, sd, Vector3(sg * 0.16, 0.05 + 0.03 * sin(t * 22.0 + sd), 0.28), Vector3(sg, -1.0, -0.3))
				orient_hand(b, p, sd, Vector3(sg * 0.2, -0.9 + 0.3 * sin(t * 22.0), 0.3), Vector3(0, 0, 1))
		"scrub":
			_scrub(b, p, t)
		"plunge":
			_plunge(b, p, t)
		"mop":
			_mop(b, p, t)
		"stretch":
			_stand_base(b, p, t)
			_gesture(b, p, "stiracchia", clampf(t * 1.6, 0.0, 2.8))
		_:
			_legacy(b, p, name, t)
	if name in PAIR_POSES and b.partner != null and is_instance_valid(b.partner):
		_pair(b, p, name, t)
	return p


## Pose a coppia: le mani vanno davvero sull'altro Sim (schiena, mano, guancia,
## spalla), seguendolo anche se è più basso o più alto.
const PAIR_POSES := ["hug", "highfive", "handshake", "slap", "console", "tickle"]


static func _pair(b: SimBody, p: BodyPose, name: String, t: float) -> void:
	var o: SimBody = b.partner
	var my := b.rig_world(Vector3(0, HIP_Y + SPINE_Y, 0))
	var his := o.rig_world(Vector3(0, HIP_Y + SPINE_Y, 0))
	if Vector2(my.x - his.x, my.z - his.z).length() > 1.1:
		return
	var hs := minf(b.height_scale(), o.height_scale())
	var mid := (my + his) * 0.5
	# guarda l'altro in faccia
	var face := b.rig_local(o.rig_world(Vector3(0, HIP_Y + SPINE_Y + HEAD_Y + 0.1, 0)))
	var loc := chest_point(p, face)
	p.head.y = clampf(atan2(loc.x, maxf(loc.z, 0.05)), -0.8, 0.8)
	p.head.x = clampf(-atan2(loc.y - HEAD_Y - 0.1, maxf(loc.z, 0.1)), -0.5, 0.5)
	match name:
		"hug":
			var k := smoothstep(0.0, 0.7, t)
			p.spine.x = 0.12 * k
			p.head.y = 0.45 * k
			p.head.x = 0.05
			p.pelvis_rot.y = sin(t * 1.5) * 0.06 * k
			# una mano sopra la spalla, l'altra in vita, tutte e due sulla schiena
			var hi := b.rig_local(o.rig_world(Vector3(0.09, 1.3, -0.13)))
			var lo := b.rig_local(o.rig_world(Vector3(-0.09, 1.08, -0.13)))
			for s in 2:
				var sg := -1.0 if s == 0 else 1.0
				var tg: Vector3 = hi if (hi.x < 0.0) == (s == 0) else lo
				var rest := Vector3(sg * 0.25, 1.05, 0.15)
				arm_ik_rig(b, p, s, rest.lerp(tg, k), Vector3(sg * 1.0, -0.3, 0.2))
		"highfive":
			var m := mid + Vector3(0, 1.85 * hs - mid.y, 0)
			var tg := b.rig_local(m)
			var k := smoothstep(0.0, 0.5, t) - 0.25 * smoothstep(0.5, 0.6, t) * (1.0 - smoothstep(0.6, 0.9, t))
			var up := Vector3(0.28, 1.7, 0.12)
			arm_ik_rig(b, p, 1, up.lerp(tg + Vector3(0, 0, -0.04), clampf(k, 0.0, 1.0)), Vector3(1.0, -0.4, -0.2))
			orient_hand(b, p, 1, Vector3(0, 0.3, 1).normalized(), Vector3(0, 1, 0))
		"handshake":
			var pump := sin(t * 11.0) * 0.035 * (1.0 - smoothstep(1.6, 2.2, t))
			var m := mid + Vector3(0, 1.0 * hs - mid.y + pump, 0)
			var k := smoothstep(0.0, 0.45, t)
			var tg := b.rig_local(m)
			arm_ik_rig(b, p, 1, Vector3(0.22, 0.9, 0.2).lerp(tg, k), Vector3(1.0, -1.0, -0.2))
			orient_hand(b, p, 1, Vector3(-0.3, 0, 1).normalized(), Vector3(-1, 0, 0))
		"slap":
			var cheek := b.rig_local(o.rig_world(Vector3(-0.1, HIP_Y + SPINE_Y + HEAD_Y + 0.08, 0.04)))
			var wind := Vector3(0.55, 1.55, 0.05)
			var k := smoothstep(0.15, 0.32, t) * (1.0 - smoothstep(0.9, 1.4, t))
			arm_ik_rig(b, p, 1, wind.lerp(cheek, k), Vector3(1.0, 0.2, -0.4))
			p.spine.y = 0.2 - 0.45 * k
		"console":
			var sh := b.rig_local(o.rig_world(Vector3(0.18, 1.4, 0.0)))
			var sh2 := b.rig_local(o.rig_world(Vector3(-0.18, 1.4, 0.0)))
			var tg := sh if sh.x < sh2.x else sh2
			var k := smoothstep(0.0, 0.6, t)
			arm_ik_rig(b, p, 0, Vector3(-0.25, 1.0, 0.1).lerp(tg + Vector3(0, 0.03, 0), k), Vector3(-1.0, -0.6, 0.0))
			p.head.z = 0.18
		"tickle":
			var j := sin(t * 14.0) * 0.04
			for s in 2:
				var sg := -1.0 if s == 0 else 1.0
				var tg := b.rig_local(o.rig_world(Vector3(-sg * 0.17, 1.12 + j * sg, 0.0)))
				arm_ik_rig(b, p, s, tg, Vector3(sg * 1.0, -0.6, -0.2))
			p.spine.x = 0.15


# --- in piedi ---------------------------------------------------------------------

## In piedi a riposo: respira, sposta il peso da una gamba all'altra, si guarda
## intorno; ogni tanto un piccolo gesto (mani sui fianchi, braccia conserte,
## guarda l'orologio, si stiracchia, si gratta la testa).
static func _stand(b: SimBody, p: BodyPose, t: float, fidgets: bool) -> void:
	_stand_base(b, p, t)
	_look(b, p, t, 1.0)
	if fidgets:
		_fidget(b, p, t)


static func _stand_base(b: SimBody, p: BodyPose, t: float, legs: bool = true) -> void:
	var sh := sin(t * 0.55 + b.rseed * 7.0) * 0.85 + sin(t * 0.21 + b.rseed) * 0.15    # peso su una gamba
	var br := sin(t * 1.9 + b.rseed)                                              # respiro
	p.pelvis = Vector3(0.024 * sh, -0.01 - 0.008 * absf(sh), 0.0)
	p.pelvis_rot = Vector3(0.0, 0.03 * sin(t * 0.37 + b.rseed), -0.035 * sh)
	p.spine = Vector3(0.03 + 0.012 * br, 0.0, 0.045 * sh)
	p.arm0 = Vector3(0.02 * sin(t * 1.9 + 0.6), 0.0, -0.075 - 0.008 * br + 0.02 * sh)
	p.arm1 = Vector3(0.02 * sin(t * 1.9 + 0.9), 0.0, 0.075 + 0.008 * br + 0.02 * sh)
	p.elbow0 = -0.12 - 0.02 * br
	p.elbow1 = -0.12 - 0.02 * br
	if legs:
		plant_feet(b, p, Vector3(-0.1, SOLE, 0.02), Vector3(0.1, SOLE, 0.03))


## Sguardo che va da un punto all'altro e si ferma, come una persona vera.
static func _look(b: SimBody, p: BodyPose, t: float, amt: float) -> void:
	var seg_len := 3.3
	var tt := t + b.rseed * 11.0
	var seg := int(floor(tt / seg_len))
	var u := smoothstep(0.0, 0.75, fposmod(tt, seg_len))
	var y0 := (rnd(seg - 1, 1.0) - 0.5) * 1.1
	var y1 := (rnd(seg, 1.0) - 0.5) * 1.1
	var x0 := (rnd(seg - 1, 2.0) - 0.4) * 0.22
	var x1 := (rnd(seg, 2.0) - 0.4) * 0.22
	var yaw := lerpf(y0, y1, u) * amt
	p.head.y += yaw * 0.8
	p.spine.y += yaw * 0.2
	p.head.x += lerpf(x0, x1, u) * amt


## Un gesto ogni tanto, con entrata e uscita morbide.
static func _fidget(b: SimBody, p: BodyPose, t: float) -> void:
	var seg_len := 9.0
	var tt := t + b.rseed * 5.0
	var seg := int(floor(tt / seg_len))
	if t < 2.5 or rnd(seg, 3.0) > 0.6:
		return
	var kinds := ["fianchi", "conserte", "orologio", "stiracchia", "gratta", "fianchi", "conserte"]
	var kind: String = kinds[int(rnd(seg, 4.0) * kinds.size()) % kinds.size()]
	var dur: float = {"fianchi": 4.5, "conserte": 5.0, "orologio": 2.4, "stiracchia": 2.8, "gratta": 2.4}[kind]
	var lt := fposmod(tt, seg_len) - 1.8
	if lt <= 0.0 or lt >= dur:
		return
	var w := smoothstep(0.0, 0.5, lt) * (1.0 - smoothstep(dur - 0.5, dur, lt))
	var f := p.copy()
	_gesture(b, f, kind, lt)
	var m := BodyPose.mix(p, f, w)
	_assign(p, m)


static func _gesture(b: SimBody, p: BodyPose, kind: String, lt: float) -> void:
	match kind:
		"fianchi":
			for s in 2:
				var sg := -1.0 if s == 0 else 1.0
				arm_ik_rig(b, p, s, pelvis_point(p, Vector3(sg * 0.2, 0.09, 0.0)), Vector3(sg, -0.2, -0.5))
				orient_hand(b, p, s, Vector3(-sg * 0.3, -0.9, 0.3), Vector3(-sg, 0, 0))
			p.spine.x -= 0.04
		"conserte":
			arm_ik(b, p, 0, Vector3(0.11, 0.2, 0.17), Vector3(-0.7, -1.0, 0.1))
			arm_ik(b, p, 1, Vector3(-0.1, 0.24, 0.19), Vector3(0.7, -1.0, 0.1))
			orient_hand(b, p, 0, Vector3(1, 0.1, 0), Vector3(0, 0, -1))
			orient_hand(b, p, 1, Vector3(-1, 0.1, 0), Vector3(0, 0, -1))
		"orologio":
			var up := smoothstep(0.0, 0.5, lt)
			arm_ik(b, p, 0, Vector3(-0.04, 0.2 + 0.05 * up, 0.28), Vector3(-0.8, -1.0, -0.2))
			orient_hand(b, p, 0, Vector3(0.8, 0.1, 0.4), Vector3(0, 1, 0))
			p.head.x += 0.38
			p.head.y = -0.22
		"stiracchia":
			var k := sin(clampf(lt / 2.8, 0.0, 1.0) * PI)
			for s in 2:
				var sg := -1.0 if s == 0 else 1.0
				arm_ik(b, p, s, Vector3(sg * (0.16 + 0.06 * k), 0.62 + 0.32 * k, 0.02), Vector3(sg, 0.0, -0.4))
				orient_hand(b, p, s, Vector3(0, 1, 0), Vector3(-sg, 0, 0))
			p.spine.x -= 0.12 * k
			p.head.x -= 0.22 * k
		"gratta":
			var sc := sin(lt * 15.0) * 0.015
			var hp := head_point(p, Vector3(0.06, 0.2, -0.04))
			arm_ik(b, p, 1, hp + Vector3(sc, 0.03, 0.0), Vector3(1.0, 0.2, 0.2))
			orient_hand(b, p, 1, Vector3(-0.4, 0.3, -0.3), Vector3(-1, 0, 0))
			p.head.z += 0.12
			p.head.x += 0.06


## Parla gesticolando: ogni frase un gesto diverso, che sfuma nel successivo.
static func _talk(b: SimBody, p: BodyPose, t: float) -> void:
	_stand_base(b, p, t)
	p.head.x += 0.04 * sin(t * 3.1) + 0.03 * sin(t * 5.3)
	p.head.y += 0.12 * sin(t * 0.9 + b.rseed)
	var seg_len := 1.8
	var tt := t + b.rseed * 3.0
	var seg := int(floor(tt / seg_len))
	var g0 := p.copy()
	var g1 := p.copy()
	_talk_gesture(b, g0, int(rnd(seg - 1, 6.0) * 5.0), tt)
	_talk_gesture(b, g1, int(rnd(seg, 6.0) * 5.0), tt)
	var u := smoothstep(0.0, 0.5, fposmod(tt, seg_len))
	_assign(p, BodyPose.mix(g0, g1, u))


static func _talk_gesture(b: SimBody, p: BodyPose, g: int, t: float) -> void:
	match g:
		0:   # mani aperte davanti, che vanno su e giù con le parole
			for s in 2:
				var sg := -1.0 if s == 0 else 1.0
				arm_ik(b, p, s, Vector3(sg * (0.2 + 0.03 * sin(t * 2.3)), 0.06 + 0.04 * sin(t * 4.1 + s), 0.3), Vector3(sg, -1.0, -0.3))
				orient_hand(b, p, s, Vector3(sg * 0.3, 0.2, 1.0), Vector3(-sg * 0.3, 1.0, 0.0))
		1:   # una mano che spiega, l'altra a riposo
			arm_ik(b, p, 1, Vector3(0.17 + 0.04 * sin(t * 3.0), 0.12 + 0.07 * absf(sin(t * 4.4)), 0.32), Vector3(0.9, -1.0, -0.3))
			orient_hand(b, p, 1, Vector3(0.1, 0.4, 1.0), Vector3(-0.6, 0.8, 0.0))
		2:   # mani unite davanti al petto
			arm_ik(b, p, 0, Vector3(-0.03, 0.12 + 0.02 * sin(t * 2.0), 0.26), Vector3(-0.8, -1.0, -0.2))
			arm_ik(b, p, 1, Vector3(0.03, 0.12 + 0.02 * sin(t * 2.0), 0.26), Vector3(0.8, -1.0, -0.2))
		3:   # una mano sul fianco, l'altra gesticola
			arm_ik_rig(b, p, 0, pelvis_point(p, Vector3(-0.2, 0.09, 0.0)), Vector3(-1, -0.2, -0.5))
			arm_ik(b, p, 1, Vector3(0.22, 0.1 + 0.05 * sin(t * 3.7), 0.28 + 0.03 * sin(t * 2.2)), Vector3(1.0, -1.0, -0.2))
			orient_hand(b, p, 1, Vector3(0.3, 0.3, 1.0), Vector3(-0.3, 1.0, 0.0))
		_:   # braccia a riposo, parla solo con la testa
			pass


## Al telefono: la cornetta all'orecchio, l'altra mano che accompagna le parole.
static func _phone(b: SimBody, p: BodyPose, t: float) -> void:
	_stand_base(b, p, t)
	p.head.z = -0.14
	p.head.y = 0.15 * sin(t * 0.6 + b.rseed)
	p.head.x = 0.06 + 0.04 * sin(t * 1.3)
	var ear := head_point(p, Vector3(-0.12, 0.11, 0.05))
	arm_ik(b, p, 0, ear, Vector3(-0.3, -0.5, 1.0))
	orient_hand(b, p, 0, Vector3(0.15, -0.75, 0.6), Vector3(1.0, 0.0, 0.0))
	var g := absf(sin(t * 1.1)) * smoothstep(-0.2, 0.6, sin(t * 0.5 + b.rseed))
	var rest := p.copy()
	arm_ik(b, rest, 1, Vector3(0.2 + 0.05 * sin(t * 2.6), 0.08 + 0.06 * sin(t * 3.4), 0.28), Vector3(1.0, -1.0, -0.2))
	orient_hand(b, rest, 1, Vector3(0.2, 0.3, 1.0), Vector3(-0.4, 0.9, 0.0))
	p.arm1 = p.arm1.lerp(rest.arm1, g)
	p.elbow1 = lerpf(p.elbow1, rest.elbow1, g)
	p.wrist1 = p.wrist1.lerp(rest.wrist1, g)


## Mangia in piedi dal sacchetto: pesca, porta alla bocca, mastica.
static func _eat_standing(b: SimBody, p: BodyPose, t: float) -> void:
	_stand_base(b, p, t)
	var bag := Vector3(-0.06, 0.08, 0.28)
	arm_ik(b, p, 0, bag, Vector3(-0.8, -1.0, -0.3))
	orient_hand(b, p, 0, Vector3(0.2, -1.0, 0.2), Vector3(0.0, 0.0, 1.0))
	var cyc := fposmod(t, 4.2)
	var mouth := head_point(p, Vector3(0.0, 0.07, 0.15))
	var dip := bag + Vector3(0.05, 0.12, 0.02)
	var rest := Vector3(0.14, 0.04, 0.24)
	var hand: Vector3 = kf(cyc, [0.0, 0.6, 1.0, 1.6, 2.1, 2.7, 4.2], [rest, dip, dip + Vector3(0, -0.03, 0), mouth, mouth, rest, rest])
	arm_ik(b, p, 1, hand, Vector3(0.9, -1.0, -0.2))
	orient_hand(b, p, 1, Vector3(-0.3, 0.6, 0.6), Vector3(0.0, 0.6, -0.6))
	var look_bag := smoothstep(0.2, 0.6, cyc) * (1.0 - smoothstep(1.0, 1.5, cyc))
	p.head.x += 0.3 * look_bag - 0.04
	if cyc > 2.0:
		p.head.x += 0.025 * sin(cyc * 14.0) * (1.0 - smoothstep(3.6, 4.2, cyc))   # mastica


## Legge (in piedi o seduto): libro tra le mani, testa giù, ogni tanto gira pagina.
static func _read(b: SimBody, p: BodyPose, t: float, seated: bool) -> void:
	if seated:
		_sit(b, p, t, false)
	else:
		_stand_base(b, p, t)
	p.head.x += 0.42 + 0.04 * sin(t * 0.7)
	p.head.y += 0.04 * sin(t * 0.33)
	p.spine.x += 0.06
	var cyc := fposmod(t + b.rseed * 4.0, 7.5)
	var turn := smoothstep(6.2, 6.7, cyc) * (1.0 - smoothstep(6.9, 7.4, cyc))
	arm_ik(b, p, 0, Vector3(-0.09, 0.13, 0.3), Vector3(-0.8, -1.0, -0.3))
	arm_ik(b, p, 1, Vector3(0.12 - 0.18 * turn, 0.13 + 0.04 * turn, 0.31), Vector3(0.8, -1.0, -0.3))
	orient_hand(b, p, 0, Vector3(0.0, 0.37, 0.93), Vector3(0.0, 0.93, -0.37))
	orient_hand(b, p, 1, Vector3(0.0, 0.37, 0.93), Vector3(0.0, 0.93, -0.37))


## Usa un oggetto davanti a sé (le mani lavorano, una alla volta).
static func _use(b: SimBody, p: BodyPose, t: float) -> void:
	_stand_base(b, p, t)
	p.spine.x += 0.1
	p.head.x += 0.3 + 0.03 * sin(t * 0.8)
	var seg_len := 1.3
	var tt := t + b.rseed
	var seg := int(floor(tt / seg_len))
	var u := smoothstep(0.0, 0.45, fposmod(tt, seg_len))
	for s in 2:
		var sg := -1.0 if s == 0 else 1.0
		var a := Vector3(sg * (0.1 + 0.1 * rnd(seg - 1, 10.0 + s)), 0.0 + 0.1 * rnd(seg - 1, 20.0 + s), 0.33 + 0.06 * rnd(seg - 1, 30.0 + s))
		var c := Vector3(sg * (0.1 + 0.1 * rnd(seg, 10.0 + s)), 0.0 + 0.1 * rnd(seg, 20.0 + s), 0.33 + 0.06 * rnd(seg, 30.0 + s))
		arm_ik(b, p, s, a.lerp(c, u), Vector3(sg, -1.0, -0.3))
		orient_hand(b, p, s, Vector3(0.0, -0.4, 1.0), Vector3(0.0, 1.0, 0.4))


## Piegamento per arrivare a un'altezza: più è in basso, più si china e piega le ginocchia.
static func _bend_to(b: SimBody, p: BodyPose, t: float, h: float) -> void:
	_stand_base(b, p, t, false)
	var low := clampf((0.85 - h) / 0.45, 0.0, 1.0)
	var high := clampf((h - 1.15) / 0.4, 0.0, 1.0)
	p.pelvis.y -= 0.2 * low
	p.pelvis.z -= 0.06 * low
	p.spine.x += 0.18 + 0.42 * low - 0.2 * high
	p.head.x += 0.3 + 0.15 * low - 0.35 * high
	plant_feet(b, p, Vector3(-0.11, SOLE, 0.02), Vector3(0.11, SOLE, 0.06))


## Pulisce un sanitario o un piano: la mano con spugna, straccio o scopino strofina
## in tondo il punto di lavoro (orizzontale o verticale), l'altra si appoggia.
static func _scrub(b: SimBody, p: BodyPose, t: float) -> void:
	var h: float = float(b.work.get("h", 0.9))
	var d: float = float(b.work.get("d", 0.45))
	var vert: bool = b.work.get("v", false)
	_bend_to(b, p, t, h)
	var a := t * 6.5
	# ogni tanto sposta la zona su cui strofina
	var zone := Vector3(0.12 * sin(t * 0.37 + b.rseed), 0.0, 0.0)
	var c := rig_point(b, h, d) + zone
	var circ := Vector3(0.06 * cos(a), 0.05 * sin(a), 0.0) if vert else Vector3(0.06 * cos(a), 0.0, 0.04 * sin(a))
	if b.prop_name == "scopino":
		# lo scopino va giù nella tazza: la mano sta sopra il bordo
		c = rig_point(b, h + 0.3, d - 0.05) + zone * 0.4
		circ = Vector3(0.05 * cos(a), 0.03 * sin(a * 2.0), 0.04 * sin(a))
	arm_ik_rig(b, p, 1, c + circ, Vector3(1.0, -1.0, -0.3))
	if b.prop_name == "scopino":
		orient_hand(b, p, 1, Vector3(0.0, -1.0, 0.25), Vector3(-1.0, 0.0, 0.0))
	elif vert:
		orient_hand(b, p, 1, Vector3(0.0, 1.0, 0.3), Vector3(0.0, 0.0, 1.0))
	else:
		orient_hand(b, p, 1, Vector3(0.0, -0.3, 1.0), Vector3(0.0, -1.0, 0.2))
	# l'altra mano: appoggiata al bordo se il piano è basso, altrimenti sul fianco
	if h < 1.1 and not vert:
		arm_ik_rig(b, p, 0, rig_point(b, h + 0.02, d - 0.08) + Vector3(-0.22, 0.0, 0.0), Vector3(-1.0, -1.0, -0.3))
		orient_hand(b, p, 0, Vector3(0.0, -0.2, 1.0), Vector3(0.0, -1.0, 0.0))
	else:
		# la mano libera sul fianco
		arm_ik_rig(b, p, 0, pelvis_point(p, Vector3(-0.17, 0.02, 0.06)), Vector3(-1.0, 0.0, -1.0))


## Stura con la ventosa: tutte e due le mani sul manico, pompa su e giù.
static func _plunge(b: SimBody, p: BodyPose, t: float) -> void:
	var h: float = float(b.work.get("h", 0.42))
	var d: float = float(b.work.get("d", 0.45))
	_bend_to(b, p, t, h + 0.25)
	var k := pow(absf(sin(t * 4.2)), 0.7)
	var cup := rig_point(b, h - 0.04, d)
	var grip := cup + Vector3(0.0, (0.45 + 0.07 * k) / b.height_scale(), -0.04)
	p.pelvis.y -= 0.03 * k
	p.spine.x += 0.06 * k
	arm_ik_rig(b, p, 0, grip + Vector3(0, 0.03, 0), Vector3(-1.0, -1.0, -0.3))
	orient_hand(b, p, 0, Vector3(0.0, -1.0, 0.1), Vector3(1.0, 0.0, 0.0))
	arm_ik_rig(b, p, 1, grip + Vector3(0, 0.1, 0), Vector3(1.0, -1.0, -0.3))
	orient_hand(b, p, 1, Vector3(0.0, -1.0, 0.1), Vector3(-1.0, 0.0, 0.0))


## Passa il mocio: la sinistra in alto sul manico, la destra più in basso, la testa
## del mocio va avanti e indietro sul pavimento.
static func _mop(b: SimBody, p: BodyPose, t: float) -> void:
	_stand_base(b, p, t, false)
	var sw := sin(t * 2.6)
	p.spine.x += 0.22
	p.spine.y = 0.12 * sw
	p.head.x += 0.35
	plant_feet(b, p, Vector3(-0.13, SOLE, -0.02), Vector3(0.12, SOLE, 0.12))
	var head := rig_point(b, 0.0, 0.78 + 0.16 * sw) + Vector3(0.18 * cos(t * 1.3), 0.0, 0.0)
	var top := rig_point(b, 1.02, 0.3 + 0.06 * sw) + Vector3(-0.03, 0.0, 0.0)
	var dir := (head - top).normalized()
	top = head - dir * (1.13 / b.height_scale())
	arm_ik_rig(b, p, 0, top, Vector3(-1.0, -1.0, -0.3))
	var cb := chest_xf(p).basis.inverse()
	orient_hand(b, p, 0, cb * dir, cb * Vector3(1.0, 0.0, 0.0))
	arm_ik_rig(b, p, 1, top + dir * 0.4, Vector3(1.0, -1.0, -0.3))
	orient_hand(b, p, 1, cb * dir, cb * Vector3(-1.0, 0.0, 0.0))


## Lava al lavandino: chino, le mani si strofinano in tondo.
static func _wash(b: SimBody, p: BodyPose, t: float) -> void:
	_stand_base(b, p, t)
	p.spine.x += 0.3
	p.head.x += 0.35
	for s in 2:
		var sg := -1.0 if s == 0 else 1.0
		var a := t * 7.0 + float(s) * PI
		arm_ik(b, p, s, Vector3(sg * 0.07 + 0.035 * cos(a), -0.12 + 0.025 * sin(a), 0.38), Vector3(sg, -1.0, -0.3))
		orient_hand(b, p, s, Vector3(-sg * 0.4, -0.6, 0.7), Vector3(0.0, 0.7, 0.5))


## Ai fornelli: gira il mestolo nella padella e tiene il manico con l'altra mano.
static func _cook(b: SimBody, p: BodyPose, t: float) -> void:
	_stand_base(b, p, t)
	p.spine.x += 0.22
	p.head.x += 0.38
	var a := t * 3.6
	var pan := rig_point(b, 0.97, 0.44)
	arm_ik_rig(b, p, 1, pan + Vector3(0.1 + 0.06 * cos(a), 0.0, 0.05 * sin(a)), Vector3(1.0, -1.0, -0.3))
	orient_hand(b, p, 1, Vector3(0.0, 0.0, 1.0), Vector3(0.0, 1.0, 0.0))
	arm_ik_rig(b, p, 0, pan + Vector3(-0.2, 0.0, -0.06 + 0.01 * sin(t * 1.3)), Vector3(-1.0, -1.0, -0.3))
	orient_hand(b, p, 0, Vector3(0.5, 0.0, 1.0), Vector3(0.0, 1.0, 0.0))


## Taglia sul tagliere: il coltello batte a ritmo, l'altra mano tiene fermo.
static func _chop(b: SimBody, p: BodyPose, t: float) -> void:
	_stand_base(b, p, t)
	p.spine.x += 0.26
	p.head.x += 0.42
	var board := rig_point(b, 0.95, 0.42)
	var k := absf(sin(t * 7.5))
	var slide := 0.03 * sin(t * 0.8)
	arm_ik_rig(b, p, 1, board + Vector3(0.08 + slide, 0.02 + 0.07 * k, 0.0), Vector3(1.0, -1.0, -0.4))
	orient_hand(b, p, 1, Vector3(0.0, 0.0, 1.0), Vector3(0.0, 1.0, 0.0))
	arm_ik_rig(b, p, 0, board + Vector3(-0.09, 0.0, 0.02), Vector3(-1.0, -1.0, -0.3))
	orient_hand(b, p, 0, Vector3(0.5, -0.4, 0.8), Vector3(0.0, 0.8, 0.4))


## Doccia, in versione cartone: si strofina la testa ancheggiando, canta nel
## "microfono", si insapona le braccia e la schiena.
static func _shower(b: SimBody, p: BodyPose, t: float) -> void:
	_stand_base(b, p, t)
	var groove := sin(t * 5.2)
	p.pelvis_rot.y = 0.22 * groove
	p.pelvis.x = 0.03 * sin(t * 2.6)
	p.pelvis.y -= 0.03 + 0.02 * absf(sin(t * 5.2))
	p.spine.y = -0.15 * groove
	p.spine.z = 0.06 * sin(t * 2.6)
	plant_feet(b, p, Vector3(-0.12, SOLE, 0.02), Vector3(0.12, SOLE, 0.02))
	var seg_len := 3.6
	var seg := int(floor(t / seg_len))
	var u := smoothstep(0.0, 0.5, fposmod(t, seg_len))
	var a := p.copy()
	var c := p.copy()
	_shower_move(b, a, int(rnd(seg - 1, 40.0) * 4.0), t)
	_shower_move(b, c, int(rnd(seg, 40.0) * 4.0), t)
	_assign(p, BodyPose.mix(a, c, u))


static func _shower_move(b: SimBody, p: BodyPose, m: int, t: float) -> void:
	match m:
		0:   # si strofina la testa con energia
			p.head.x -= 0.25
			for s in 2:
				var sg := -1.0 if s == 0 else 1.0
				var hp := head_point(p, Vector3(sg * 0.08, 0.2, 0.0))
				arm_ik(b, p, s, hp + Vector3(0.03 * sin(t * 13.0 + s * 2.0), 0.03 * cos(t * 13.0 + s * 2.0), 0.0), Vector3(sg, 0.4, -0.2))
				orient_hand(b, p, s, Vector3(-sg * 0.7, 0.4, 0.0), Vector3(-sg * 0.3, -0.8, 0.0))
		1:   # canta nel "microfono" (il pugno), l'altro braccio teatrale
			p.head.x -= 0.32
			p.head.z = 0.18 * sin(t * 2.6)
			var mouth := head_point(p, Vector3(0.0, 0.06, 0.22))
			arm_ik(b, p, 1, mouth, Vector3(1.0, -1.0, 0.0))
			orient_hand(b, p, 1, Vector3(0.0, 1.0, 0.1), Vector3(0, 0, 1))
			arm_ik(b, p, 0, Vector3(-0.55, 0.45 + 0.08 * sin(t * 2.6), 0.25), Vector3(-0.3, -1.0, 0.0))
			orient_hand(b, p, 0, Vector3(-1.0, 0.3, 0.3), Vector3(0, 1, 0))
		2:   # si insapona il braccio
			p.head.x += 0.25
			p.head.y = -0.3
			arm_ik(b, p, 0, Vector3(-0.08, 0.1, 0.26), Vector3(-0.8, -1.0, -0.3))
			var k := sin(t * 10.0)
			arm_ik(b, p, 1, Vector3(-0.15 - 0.06 * k, 0.17 + 0.05 * k, 0.24), Vector3(0.8, -1.0, -0.4))
		_:   # si insapona la pancia e il petto, a cerchi
			p.head.x += 0.2
			for s in 2:
				var sg := -1.0 if s == 0 else 1.0
				var a := t * 8.0 + float(s) * PI
				arm_ik(b, p, s, Vector3(sg * 0.07 + 0.05 * cos(a), 0.02 + 0.05 * sin(a), 0.2), Vector3(sg, -1.0, -0.3))


## Allunga la mano (o le mani) verso un punto del mondo: maniglie, coperte,
## l'interno del frigo. Se il punto è lontano si sporge col busto.
static func _reach(b: SimBody, p: BodyPose, t: float) -> void:
	var base: String = b.reach.get("base", "stand")
	match base:
		"sit":
			_sit(b, p, t, false)
		"phone":
			_phone(b, p, t)
		"bed_sit":
			_assign(p, bed_sit(b, t))
		_:
			_stand_base(b, p, t)
	var tgt := b.rig_local(b.reach.at)
	var side: int = b.reach.get("side", 1)
	# quanto si deve sporgere: la mano arriva a ~0,6 dalla spalla
	var cx := chest_xf(p)
	var sh := cx * Vector3(0.0, SHOULDER_Y, 0.0)
	var far := Vector2(tgt.z - sh.z, tgt.y - sh.y).length()
	if base == "stand":
		p.spine.x += clampf((far - 0.5) * 1.3, 0.0, 0.55) * (1.0 if tgt.y < sh.y + 0.1 else 0.4)
		if tgt.y < 0.7:
			p.pelvis.y -= clampf((0.7 - tgt.y) * 0.3, 0.0, 0.15)    # per arrivare in basso piega le ginocchia
			plant_feet(b, p, Vector3(-0.1, SOLE, 0.02), Vector3(0.1, SOLE, 0.03))
	var loc := chest_point(p, tgt)
	p.head.y += clampf(atan2(loc.x, maxf(loc.z, 0.05)), -0.9, 0.9) * 0.7
	p.head.x += clampf(-atan2(loc.y - HEAD_Y - 0.1, maxf(loc.z, 0.1)), -0.4, 0.7) * 0.6
	var sides: Array = [0, 1] if side == 2 else [side]
	for s in sides:
		var sg := -1.0 if s == 0 else 1.0
		var off := Vector3(sg * 0.1, 0.0, 0.0) if side == 2 else Vector3.ZERO
		arm_ik_rig(b, p, s, tgt + off, Vector3(sg * 0.7, -1.0, -0.3))
		var dir := (loc - Vector3(sg * b.shoulder_w, SHOULDER_Y, 0.0)).normalized()
		orient_hand(b, p, s, dir, Vector3(-sg * 0.6, 0.2, 0.0) if absf(dir.y) < 0.8 else Vector3(0, 0, 1))


## Sulle scale: ogni piede si appoggia su un gradino vero, a gradini alterni
## (sinistro sui pari, destro sui dispari). Tutto dipende da dove si trova il
## Sim lungo la rampa, quindi salire e scendere usano lo stesso conto.
const STAIR_RISE := 0.25
const STAIR_RUN := 0.25
const STAIR_N := 12
const STAIR_FRONT := 1.5


## Altezza del Sim (piedi "medi") in un punto della rampa, coordinate delle scale.
static func stair_root_h(lz: float) -> float:
	var u := (STAIR_FRONT - lz) / STAIR_RUN
	return clampf(STAIR_RISE * (u + 0.5) - 0.125 * (1.0 - smoothstep(11.0, 12.4, u)), 0.0, STAIR_RISE * STAIR_N)


static func _tread(k: int) -> Vector2:
	# z del centro del gradino k e altezza del suo piano (-1 = pavimento sotto, 12 = piano sopra)
	var z := STAIR_FRONT - STAIR_RUN * (float(k) + 0.5)
	return Vector2(z, clampf(STAIR_RISE * float(k + 1), 0.0, STAIR_RISE * STAIR_N))


static func _stairs(b: SimBody, p: BodyPose, t: float) -> void:
	_stand_base(b, p, t, false)
	var f: Node3D = b.stair
	if f == null or not is_instance_valid(f):
		return
	var fx: Transform3D = f.global_transform
	var lz := (fx.affine_inverse() * b.global_position).z
	var u := (STAIR_FRONT - lz) / STAIR_RUN
	var right: Vector3 = b.rig_world(Vector3(1, 0, 0)) - b.rig_world(Vector3.ZERO)
	right = right.normalized() * 0.1
	var going_up := b.stair_up
	p.pelvis.y = -0.07
	p.spine.x = 0.16 if going_up else 0.04
	p.head.x = 0.15 if going_up else 0.3
	for s in 2:
		var sg := -1.0 if s == 0 else 1.0
		# il gradino su cui è appoggiato questo piede e, se è in volo, quello dopo
		var k := s
		while float(k) + 1.5 < u:
			k += 2
		var swing := clampf(u - (float(k) - 1.5), 0.0, 1.0)   # 0 = appena staccato da k-2, 1 = posato su k
		var a := _tread(k - 2)
		var c := _tread(k)
		var e := smoothstep(0.0, 1.0, swing)
		var z := lerpf(a.x, c.x, e)
		var h := lerpf(a.y, c.y, smoothstep(0.0, 0.6, swing))
		h += sin(swing * PI) * 0.09
		var w := fx * Vector3(0.0, h, z) + right * sg
		var ank := b.rig_local(w) + Vector3(0, SOLE, 0)
		leg_ik(b, p, s, ank, Vector3(sg * 0.08, 0.0, 1.0))
		_flat_ankle(p, s, 0.0)
		# braccia in controfase
		var fw := sin((u + float(s)) * PI * 0.5) * 0.28
		p.set_arm(s, Vector3(-fw if s == 0 else fw, 0.0, sg * 0.09))
		p.set_elbow(s, -0.3)
	# una mano sul corrimano, che è a destra delle scale (x +0.43, 0,9 sopra i gradini)
	var hz := lz - (0.25 if going_up else -0.25)
	var rail := fx * Vector3(0.43, stair_root_h(hz) + 0.92, hz)
	var rl := b.rig_local(rail)
	var side := 1 if rl.x > 0.0 else 0
	if absf(rl.x) < 0.75:
		arm_ik_rig(b, p, side, rl, Vector3((1.0 if side == 1 else -1.0), -1.0, -0.3))


## Panca pesi: sdraiato sulla schiena, piedi piantati a terra ai lati della
## panca, il bilanciere sopra il petto tenuto con tutte e due le mani.
static func _bench(b: SimBody, p: BodyPose, t: float) -> void:
	var hs := b.height_scale()
	var py := (b.lie_h + 0.16) / hs
	p.pelvis = Vector3(0.0, py - HIP_Y, 0.0)
	p.pelvis_rot.x = -PI * 0.5
	p.head.x = -0.12
	p.spine.x = 0.0
	var cyc := fposmod(t, 22.0)
	# 18 secondi di spinte, poi riprende fiato a braccia tese: il passaggio è morbido
	var k := (0.5 - 0.5 * cos(cyc * 2.4)) * (1.0 - smoothstep(17.0, 18.0, cyc)) + smoothstep(17.0, 18.0, cyc) * (1.0 - smoothstep(21.0, 22.0, cyc))
	var arms_up := 1.0 - k            # k = 1: bilanciere giù sul petto
	var by := py + 0.2 + 0.42 * arms_up
	for s in 2:
		var sg := -1.0 if s == 0 else 1.0
		leg_ik(b, p, s, Vector3(sg * 0.3, SOLE, 0.45), Vector3(sg * 0.5, 1.0, 0.2))
		_flat_ankle(p, s, 0.0)
		arm_ik_rig(b, p, s, Vector3(sg * 0.3, by, -0.27), Vector3(sg * 1.0, -1.0, 0.0))
	p.head.x = -0.12 - 0.08 * k
	b.bar_hands = true


## Maglia sopra la testa: le mani incrociate prendono l'orlo e salgono (undress),
## poi dalla testa tornano giù lungo i fianchi (undress2).
static func _undress(b: SimBody, p: BodyPose, t: float, down: bool) -> void:
	_stand_base(b, p, t, false)
	var hem := [Vector3(0.12, 1.0, 0.16), Vector3(-0.12, 1.0, 0.16)]   # mani incrociate sull'orlo
	var top := [Vector3(-0.06, 1.95, 0.05), Vector3(0.06, 1.95, 0.05)]
	var hip := [Vector3(-0.2, 0.98, 0.06), Vector3(0.2, 0.98, 0.06)]
	var k: float
	for s in 2:
		var sg := -1.0 if s == 0 else 1.0
		var tg: Vector3
		if not down:
			var k1 := smoothstep(0.0, 0.35, t)
			var k2 := smoothstep(0.35, 0.8, t)
			tg = Vector3(-sg * 0.2, 1.0, 0.1).lerp(hem[s], k1).lerp(top[s], k2)
			k = k2
		else:
			k = 1.0 - smoothstep(0.0, 0.6, t)
			tg = hip[s].lerp(top[s], k)
		arm_ik_rig(b, p, s, tg, Vector3(sg * 1.0, -0.4, -0.2))
	p.head.x = 0.2 * k
	p.spine.x = 0.05 + 0.06 * sin(k * PI)


## Abbassa (o tira su) i pantaloni: si china un po' con le mani ai fianchi.
static func _pants(b: SimBody, p: BodyPose, t: float) -> void:
	_stand_base(b, p, t, false)
	var k := sin(clampf(t / 0.8, 0.0, 1.0) * PI)
	p.spine.x = 0.15 + 0.35 * k
	p.pelvis.y -= 0.08 * k
	p.head.x = 0.25 * k
	plant_feet(b, p, Vector3(-0.1, SOLE, 0.02), Vector3(0.1, SOLE, 0.02))
	for s in 2:
		var sg := -1.0 if s == 0 else 1.0
		arm_ik_rig(b, p, s, Vector3(sg * 0.2, lerpf(0.92, 0.6, k), 0.08), Vector3(sg * 1.0, -0.5, -0.4))


## Scavalca qualcosa (il bordo della vasca): un piede va verso b.reach.at,
## l'altro resta a terra; il busto si sbilancia un po' per tenersi in equilibrio.
static func _step(b: SimBody, p: BodyPose, t: float) -> void:
	_stand_base(b, p, t, false)
	var side: int = b.reach.get("side", 1)
	var sg := -1.0 if side == 0 else 1.0
	var tgt := b.rig_local(b.reach.at)
	var lift := clampf((tgt.y - SOLE) * 0.5, 0.0, 0.2)
	p.pelvis.y -= 0.03 + lift * 0.3
	p.pelvis.x = -sg * 0.03
	p.spine.x += 0.08 + lift * 0.4
	p.spine.z = sg * 0.05
	leg_ik(b, p, 1 - side, Vector3(-sg * 0.1, SOLE, 0.0), Vector3(-sg * 0.08, 0.0, 1.0))
	_flat_ankle(p, 1 - side, 0.0)
	leg_ik(b, p, side, tgt, Vector3(sg * 0.08, 0.0, 1.0))
	_flat_ankle(p, side, 0.0)
	# le braccia si aprono un po' per l'equilibrio
	p.arm0 = Vector3(-0.2, 0.0, -0.3)
	p.arm1 = Vector3(-0.2, 0.0, 0.3)
	p.elbow0 = -0.4
	p.elbow1 = -0.4


## Seduto, punta il telecomando verso la TV e preme il tasto.
static func _remote(b: SimBody, p: BodyPose, t: float) -> void:
	_sit(b, p, t, false)
	p.spine.x -= 0.08
	var tgt := chest_point(p, b.rig_local(b.reach.at))
	var sh := Vector3(b.shoulder_w, SHOULDER_Y, 0.0)
	var dir := (tgt - sh).normalized()
	var press := 0.02 * maxf(0.0, sin(t * 9.0))
	arm_ik(b, p, 1, sh + dir * (0.5 - press), Vector3(1.0, -1.0, -0.3))
	orient_hand(b, p, 1, dir, Vector3(0, 1, 0))
	p.head.y += clampf(atan2(tgt.x, maxf(tgt.z, 0.05)), -0.8, 0.8) * 0.6


# --- seduti -------------------------------------------------------------------------

## Seduto: bacino sulla seduta, piedi a terra, mani sulle cosce.
static func _sit(b: SimBody, p: BodyPose, t: float, look: bool) -> void:
	var seat := b.seat_h / b.height_scale()
	var br := sin(t * 1.8 + b.rseed)
	p.pelvis = Vector3(0.0, seat + 0.05 - HIP_Y, 0.0)
	p.pelvis_rot.x = -0.05
	p.spine = Vector3(0.06 + 0.012 * br, 0.0, 0.0)
	plant_feet(b, p, Vector3(-0.11, SOLE, 0.44), Vector3(0.11, SOLE, 0.46))
	for s in 2:
		var sg := -1.0 if s == 0 else 1.0
		arm_ik_rig(b, p, s, Vector3(sg * 0.13, seat + 0.15, 0.28 + 0.01 * br), Vector3(sg * 0.6, -0.4, -1.0))
		orient_hand(b, p, s, Vector3(0.0, -0.3, 1.0), Vector3(0.0, 1.0, 0.3))
	if look:
		_look(b, p, t, 0.6)


## Sonnecchia seduto: testa che ciondola, ogni tanto si riprende.
static func _doze(b: SimBody, p: BodyPose, t: float) -> void:
	_sit(b, p, t, false)
	var seat := b.seat_h / b.height_scale()
	p.spine.x += 0.12
	var jerk := smoothstep(0.0, 0.15, fposmod(t, 11.0) - 9.0) * (1.0 - smoothstep(0.4, 1.6, fposmod(t, 11.0) - 9.0))
	p.head.x = 0.5 + sin(t * 0.9) * 0.05 - 0.35 * jerk
	p.head.z = 0.12 * sin(t * 0.3)
	for s in 2:
		var sg := -1.0 if s == 0 else 1.0
		arm_ik_rig(b, p, s, Vector3(sg * 0.07, seat + 0.12, 0.2), Vector3(sg * 0.6, -0.4, -1.0))


## Guarda la TV: appoggiato allo schienale, ogni tanto ride.
static func _sit_tv(b: SimBody, p: BodyPose, t: float) -> void:
	_sit(b, p, t, false)
	p.pelvis.z += 0.03
	p.spine.x -= 0.16
	p.head.x += 0.08 + 0.03 * sin(t * 0.5)
	p.head.y += 0.08 * sin(t * 0.21 + b.rseed)
	var cyc := fposmod(t + b.rseed * 9.0, 14.0)
	var laugh := smoothstep(10.0, 10.3, cyc) * (1.0 - smoothstep(11.8, 12.4, cyc))
	if laugh > 0.0 and rnd(int(floor((t + b.rseed * 9.0) / 14.0)), 50.0) > 0.5:
		p.spine.x += laugh * (0.18 + 0.05 * sin(t * 13.0))
		p.head.x -= laugh * (0.25 + 0.06 * sin(t * 13.0))


## Mangia seduto a tavola: forchetta dal piatto alla bocca.
static func _sit_eat(b: SimBody, p: BodyPose, t: float) -> void:
	_sit(b, p, t, false)
	var cyc := fposmod(t + b.rseed, 3.8)
	var lean := smoothstep(0.0, 0.6, cyc) * (1.0 - smoothstep(1.1, 1.6, cyc))
	p.spine.x += 0.1 + 0.12 * lean
	p.head.x += 0.15 + 0.2 * lean
	var plate := chest_point(p, rig_point(b, 0.8, 0.45))
	var mouth := head_point(p, Vector3(0.0, 0.07, 0.17))
	var rest := plate + Vector3(0.08, 0.04, -0.08)
	var hand: Vector3 = kf(cyc, [0.0, 0.6, 0.9, 1.5, 1.9, 2.5, 3.8], [rest, plate + Vector3(0.05, 0.02, 0.0), plate + Vector3(0.05, 0.0, 0.0), mouth, mouth, rest, rest])
	arm_ik(b, p, 1, hand, Vector3(1.0, -1.0, -0.3))
	orient_hand(b, p, 1, Vector3(-0.2, 0.3, 1.0), Vector3(0.0, 1.0, -0.3))
	arm_ik(b, p, 0, plate + Vector3(-0.2, 0.02, -0.06), Vector3(-1.0, -1.0, -0.3))
	orient_hand(b, p, 0, Vector3(0.3, -0.2, 1.0), Vector3(0.0, 1.0, 0.2))
	if cyc > 1.8 and cyc < 3.4:
		p.head.x += 0.02 * sin(cyc * 15.0)


## Lavora al computer: dita sulla tastiera, ogni tanto la mano va al mouse.
static func _sit_type(b: SimBody, p: BodyPose, t: float) -> void:
	_sit(b, p, t, false)
	p.spine.x += 0.06
	p.head.x += 0.04 + 0.02 * sin(t * 0.4)
	p.head.y += 0.05 * sin(t * 0.27 + b.rseed)
	var kb := chest_point(p, rig_point(b, 0.78, 0.4))
	var cyc := fposmod(t + b.rseed * 2.0, 9.0)
	var mouse := smoothstep(5.5, 6.0, cyc) * (1.0 - smoothstep(7.8, 8.3, cyc))
	arm_ik(b, p, 0, kb + Vector3(-0.11, 0.012 * absf(sin(t * 11.0)), 0.0), Vector3(-1.0, -1.0, -0.4))
	var right := (kb + Vector3(0.11, 0.012 * absf(sin(t * 13.0 + 1.0)), 0.0)).lerp(kb + Vector3(0.32 + 0.02 * sin(t * 2.0), 0.0, 0.02 * sin(t * 1.7)), mouse)
	arm_ik(b, p, 1, right, Vector3(1.0, -1.0, -0.4))
	for s in 2:
		orient_hand(b, p, s, Vector3(0.0, -0.25, 1.0), Vector3(0.0, 1.0, 0.25))


## Gioca al computer, in versione cartone: si sporge verso lo schermo, picchia
## sui tasti, esulta a braccia alzate o si mette le mani nei capelli.
static func _sit_game(b: SimBody, p: BodyPose, t: float) -> void:
	_sit(b, p, t, false)
	var beat := sin(t * 7.0)
	p.spine.x += 0.3 + 0.04 * beat
	p.head.x -= 0.15
	p.head.y = 0.06 * sin(t * 3.5)
	var kb := chest_point(p, rig_point(b, 0.78, 0.4))
	var base := p.copy()
	arm_ik(b, base, 0, kb + Vector3(-0.1, 0.03 * absf(sin(t * 17.0)), 0.0), Vector3(-1.0, -1.0, -0.4))
	arm_ik(b, base, 1, kb + Vector3(0.28 + 0.05 * sin(t * 6.0), 0.0, 0.04 * sin(t * 8.3)), Vector3(1.0, -1.0, -0.4))
	for s in 2:
		orient_hand(b, base, s, Vector3(0.0, -0.25, 1.0), Vector3(0.0, 1.0, 0.25))
	# un momento di scena ogni tanto
	var seg_len := 7.0
	var tt := t + b.rseed * 3.0
	var seg := int(floor(tt / seg_len))
	var lt := fposmod(tt, seg_len) - 4.6
	var kind := int(rnd(seg, 60.0) * 4.0)
	if lt > 0.0 and lt < 2.0 and kind < 3:
		var w := smoothstep(0.0, 0.45, lt) * (1.0 - smoothstep(1.55, 2.0, lt))
		var sc := base.copy()
		match kind:
			0:   # vittoria!
				sc.spine.x = 0.0
				sc.head.x = -0.3
				for s in 2:
					var sg := -1.0 if s == 0 else 1.0
					arm_ik(b, sc, s, Vector3(sg * (0.22 + 0.04 * sin(t * 12.0)), 0.95, 0.05), Vector3(sg, 0.0, -0.3))
					orient_hand(b, sc, s, Vector3(0, 1, 0), Vector3(0, 0, 1))
			1:   # mani nei capelli
				sc.spine.x = 0.05
				sc.head.y = 0.25 * sin(t * 9.0)
				sc.head.x = 0.1
				for s in 2:
					var sg := -1.0 if s == 0 else 1.0
					arm_ik(b, sc, s, head_point(sc, Vector3(sg * 0.11, 0.16, 0.0)), Vector3(sg, 0.5, 0.3))
			_:   # si attacca allo schermo
				sc.spine.x = 0.55
				sc.head.x = -0.35
		_assign(base, BodyPose.mix(base, sc, w))
	_assign(p, base)


# --- sdraiati -----------------------------------------------------------------------

## Sdraiato a letto: è il bacino che si corica (non tutto il corpo che ruota
## attorno ai piedi), così coricarsi e alzarsi fanno perno sulle anche.
static func _lie(b: SimBody, p: BodyPose, t: float) -> void:
	var hs := b.height_scale()
	p.pelvis = Vector3(0.0, (b.lie_h + 0.16) / hs - HIP_Y, 0.0)
	p.pelvis_rot.x = -PI * 0.5
	p.arm0 = Vector3(0.0, 0.0, -0.03)
	p.arm1 = Vector3(0.0, 0.0, 0.03)
	p.elbow0 = -0.12
	p.elbow1 = -0.12
	p.spine.x = 0.012 * sin(t * 1.2 + b.rseed)          # respiro lento
	p.head.x = -0.15
	p.leg0.z = -0.03
	p.leg1.z = 0.03
	p.ankle0 = 0.2
	p.ankle1 = 0.2
	# nel sonno ci si gira: supini, su un fianco, di nuovo supini, sull'altro fianco
	var roll := 0.0
	if not b.lie_curl:
		var cyc := fposmod(t + b.rseed * 31.0, 96.0)
		var to_a := smoothstep(26.0, 29.0, cyc) * (1.0 - smoothstep(50.0, 53.0, cyc))
		var to_b := smoothstep(74.0, 77.0, cyc) * (1.0 - smoothstep(92.0, 95.0, cyc))
		roll = 1.25 * to_a - 1.25 * to_b
		# mentre si gira: un piccolo sussulto, le gambe che si sistemano
		var shuffle := sin(clampf((cyc - 26.0) / 3.0, 0.0, 1.0) * PI) + sin(clampf((cyc - 50.0) / 3.0, 0.0, 1.0) * PI) \
			+ sin(clampf((cyc - 74.0) / 3.0, 0.0, 1.0) * PI) + sin(clampf((cyc - 92.0) / 3.0, 0.0, 1.0) * PI)
		var side := absf(roll) / 1.25
		var sg := signf(roll)
		var lying := Basis.from_euler(Vector3(-PI * 0.5, 0.0, 0.0)) * Basis(Vector3.UP, roll)
		p.pelvis_rot = lying.get_euler()
		# su un fianco: gambe un po' raccolte, la mano sotto il cuscino, l'altra davanti
		p.leg0 = Vector3(-0.45 * side - 0.1 * shuffle, 0.0, -0.03 + 0.1 * side * sg)
		p.leg1 = Vector3(-0.6 * side, 0.0, 0.03 + 0.12 * side * sg)
		p.knee0 = 0.06 + 0.75 * side + 0.2 * shuffle
		p.knee1 = 0.06 + 0.95 * side
		p.head.y = 0.12 * (1.0 - side) * sin(t * 0.13 + b.rseed) + 0.25 * shuffle
		p.head.z = -0.2 * sg * side
		var under := 0 if sg > 0.0 else 1
		var over := 1 - under
		p.set_arm(under, Vector3(-1.9 * side, 0.0, (-0.03 if under == 0 else 0.03)))
		p.set_elbow(under, -0.12 - 1.6 * side)
		p.set_arm(over, Vector3(-0.7 * side - 0.15 * shuffle, 0.0, (-0.03 if over == 0 else 0.03)))
		p.set_elbow(over, -0.12 - 0.9 * side)
	b.sleep_roll = roll
	if b.lie_curl:
		# sul divano: testa appoggiata al bracciolo, gambe piegate per starci dentro
		p.head.x = -0.55
		p.spine.x = -0.12
		p.leg0 = Vector3(-0.95, 0.0, -0.05)
		p.leg1 = Vector3(-0.85, 0.0, 0.06)
		p.knee0 = 1.75
		p.knee1 = 1.6
		p.ankle0 = 0.2
		p.ankle1 = 0.2
		# una mano sulla pancia, l'altra lungo il fianco
		p.arm0 = Vector3(-0.35, 0.0, -0.12)
		p.arm1 = Vector3(0.05, 0.0, 0.1)
		p.elbow0 = -1.75
		p.elbow1 = -0.25


## Seduto sul letto a gambe distese: la tappa in mezzo tra in piedi e sdraiato.
static func bed_sit(b: SimBody, t: float) -> BodyPose:
	var p := BodyPose.new()
	var hs := b.height_scale()
	p.pelvis = Vector3(0.0, (b.lie_h + 0.13) / hs - HIP_Y, 0.0)
	p.pelvis_rot.x = -0.12
	p.spine.x = 0.18
	p.head.x = 0.1
	p.leg0 = Vector3(-PI * 0.5 + 0.12, 0.0, -0.03)
	p.leg1 = Vector3(-PI * 0.5 + 0.12, 0.0, 0.03)
	p.knee0 = 0.12
	p.knee1 = 0.12
	p.ankle0 = 0.4
	p.ankle1 = 0.4
	if b.lie_curl:
		p.leg0 = Vector3(-PI * 0.5 + 0.75, 0.0, -0.05)
		p.leg1 = Vector3(-PI * 0.5 + 0.7, 0.0, 0.05)
		p.knee0 = 1.4
		p.knee1 = 1.3
	# mani appoggiate sul materasso, ai lati
	for s in 2:
		var sg := -1.0 if s == 0 else 1.0
		arm_ik_rig(b, p, s, pelvis_point(p, Vector3(sg * 0.27, -0.04, 0.08)) + Vector3(0, 0, 0), Vector3(sg, -0.2, -1.0))
	return p


## A cavalcioni della panca pesi, schiena dritta: una gamba per lato, piedi a
## terra, mani sulle cosce. È il passaggio tra stare seduti e sdraiarsi sulla panca.
static func bench_sit(b: SimBody, t: float) -> BodyPose:
	var p := BodyPose.new()
	var hs := b.height_scale()
	var seat := (b.lie_h + 0.06) / hs
	p.pelvis = Vector3(0.0, seat - HIP_Y, 0.0)
	p.pelvis_rot.x = -0.04
	p.spine.x = 0.05 + 0.01 * sin(t * 1.8)
	for s in 2:
		var sg := -1.0 if s == 0 else 1.0
		leg_ik(b, p, s, Vector3(sg * 0.32, SOLE, 0.36), Vector3(sg * 1.0, 0.4, 1.0))
		_flat_ankle(p, s, 0.0)
		arm_ik_rig(b, p, s, Vector3(sg * 0.24, seat + 0.1, 0.26), Vector3(sg * 0.6, -0.4, -1.0))
	return p


# --- camminata ----------------------------------------------------------------------

## Camminata: i piedi seguono la strada fatta davvero (niente pattinaggio), il
## piede d'appoggio resta fermo a terra, quello in volo si alza e atterra di
## tallone. Il bacino sale e scende e ruota, il busto ruota al contrario, le
## braccia oscillano in opposizione alle gambe, la testa resta ferma.
static func _walk(b: SimBody, p: BodyPose) -> void:
	var g: Dictionary = b.gait_params()
	var hs := b.height_scale()
	var step: float = g.step / hs
	var phi: float = b.walk_phase
	var yaw: float = g.yaw * cos(phi)
	var duty: float = g.duty
	var low: float = g.low
	p.pelvis = Vector3(-g.sway * sin(phi), -g.drop - g.bob * (0.5 + 0.5 * cos(2.0 * (phi - TAU * low))), 0.0)
	p.pelvis_rot = Vector3(0.0, yaw, 0.03 * sin(phi))
	p.spine = Vector3(g.lean + 0.015 * cos(2.0 * phi), -yaw * 0.8, -0.025 * sin(phi))
	p.head = Vector3(g.head - g.lean * 0.5, -yaw * 0.2 + 0.0, 0.01 * sin(phi))
	# quanto scorre il piede a terra: il corpo in un ciclo fa due passi
	var contact := step * 2.0 * duty
	for s in 2:
		var sg := -1.0 if s == 0 else 1.0
		var u := fposmod((phi + float(s) * PI) / TAU, 1.0)
		var z := 0.0
		var y := SOLE
		var extra := 0.0
		if u < duty:
			# appoggio: il piede va indietro (rispetto al corpo) quanto il corpo avanza
			var w := u / duty
			z = contact * (0.5 - w)
			y += 0.02 * (1.0 - smoothstep(0.0, 0.3, w)) + 0.05 * smoothstep(0.6, 1.0, w)
			extra = -0.25 * (1.0 - smoothstep(0.0, 0.24, w)) + 0.45 * smoothstep(0.6, 1.0, w)
		else:
			var v := (u - duty) / (1.0 - duty)
			z = -contact * 0.5 + contact * smoothstep(0.0, 1.0, v)
			y += g.lift * sin(PI * v) + 0.05 * (1.0 - v) * (1.0 - v) + 0.02 * smoothstep(0.7, 1.0, v)
			extra = 0.45 * (1.0 - smoothstep(0.0, 0.35, v)) - 0.25 * smoothstep(0.6, 1.0, v)
		if b.gait == "sneak":
			y += 0.035          # in punta di piedi: il tallone non tocca mai terra
			extra += 0.55
		leg_ik(b, p, s, Vector3(sg * g.width, y, z), Vector3(sg * 0.08, 0.0, 1.0))
		_flat_ankle(p, s, extra)
		# braccio opposto alla gamba
		var fwd := cos(phi + float(s) * PI)
		p.set_arm(s, Vector3(g.arm * fwd, 0.0, sg * 0.085))
		p.set_elbow(s, g.elbow - 0.22 * maxf(0.0, -fwd) * (1.0 if g.arm > 0.2 else 0.3))
	if b.gait == "sneak":
		# le mani alzate davanti, a dita aperte, come nei cartoni
		for s in 2:
			var sg := -1.0 if s == 0 else 1.0
			p.set_arm(s, Vector3(-0.75 + 0.08 * cos(phi + float(s) * PI), 0.0, sg * 0.3))
			p.set_elbow(s, -1.55)
	if b.gait == "sleep":
		for s in 2:
			var sg := -1.0 if s == 0 else 1.0
			p.set_arm(s, Vector3(-1.45, 0.0, sg * 0.12))
			p.set_elbow(s, -0.05)
		p.head.z = 0.12
	var ps := b.prop_side()
	if ps >= 0 and b.prop_name in ["piatto", "piatto_sporco", "patatine", "libro", "diario", "giornale"]:
		# si porta l'oggetto davanti, senza farlo dondolare
		arm_ik(b, p, ps, Vector3((-1.0 if ps == 0 else 1.0) * 0.11, 0.02, 0.32), Vector3(-1.0 if ps == 0 else 1.0, -1.0, -0.3))
		orient_hand(b, p, ps, Vector3(0.0, 0.0, 1.0), Vector3(0.0, 1.0, 0.0))
	if ps >= 0 and b.prop_name == "sacco":
		# il sacco pesa: braccio teso lungo il fianco, il busto si piega dall'altra parte
		var sg := -1.0 if ps == 0 else 1.0
		p.set_arm(ps, Vector3(0.05 * cos(b.walk_phase), 0.0, sg * 0.22))
		p.set_elbow(ps, -0.05)
		p.spine.z = sg * 0.12
		p.head.z = -sg * 0.06


# --- pose rimaste come prima (verranno rifatte) -----------------------------------------

static func _legacy(b: SimBody, p: BodyPose, name: String, t: float) -> void:
	var hs := b.height_scale()
	var legs := [0.0, 0.0]
	var knees := [0.0, 0.0]
	var arms := [0.0, 0.0]
	var arms_z := [-0.06, 0.06]
	var elbows := [-0.08, -0.08]
	match name:
		"bench":
			p.pelvis = Vector3(0.0, (b.lie_h + 0.16) / hs - HIP_Y, 0.0)
			p.pelvis_rot.x = -PI * 0.5
			var cyc := fposmod(t, 22.0)
			# 18 secondi di spinte, poi riprende fiato: il passaggio è morbido
			var k := (0.5 - 0.5 * cos(cyc * 2.4)) * (1.0 - smoothstep(17.0, 18.0, cyc))
			arms = [-1.15 - k * 0.42, -1.15 - k * 0.42]
			arms_z = [-0.42 + k * 0.25, 0.42 - k * 0.25]
			elbows = [-1.25 + k * 1.2, -1.25 + k * 1.2]
			legs = [-1.4, -1.4]
			knees = [1.6, 1.6]
			p.head.x = -0.1
		"dance":
			p.pelvis.y = absf(sin(t * 6.0)) * 0.07 - 0.03
			p.pelvis_rot.y = sin(t * 3.0) * 0.4
			arms = [-2.5 + sin(t * 6.0) * 0.5, -2.5 - sin(t * 6.0) * 0.5]
			arms_z = [-0.3, 0.3]
			elbows = [-0.6, -0.6]
			legs = [sin(t * 6.0) * 0.25, -sin(t * 6.0) * 0.25]
			knees = [0.2, 0.2]
		"sit_piano":
			_sit(b, p, t, false)
			p.arm0 = Vector3(-0.85 + sin(t * 7.0) * 0.05, 0, -0.12 + sin(t * 1.3) * 0.12)
			p.arm1 = Vector3(-0.85 - sin(t * 9.0) * 0.05, 0, 0.12 + sin(t * 1.1) * 0.12)
			p.elbow0 = -0.75
			p.elbow1 = -0.75
			p.wrist0 = Vector3.ZERO
			p.wrist1 = Vector3.ZERO
			p.head.x = 0.12 + sin(t * 0.8) * 0.05
			return
		"water":
			arms = [-0.25, -0.85 + sin(t * 1.6) * 0.12]
			arms_z = [0.0, sin(t * 1.6) * 0.15]
			elbows = [-0.3, -0.35]
			p.head.x = 0.45
		"harvest":
			var k2 := absf(sin(t * 3.0))
			arms = [-0.9 - k2 * 0.2, -0.9 + k2 * 0.2]
			elbows = [-0.4, -0.4]
			p.spine.x = 0.25
			p.head.x = 0.35 + k2 * 0.1
		"telescope":
			p.spine.x = 0.35
			p.head.x = 0.2
			arms = [-1.1, -0.9 + sin(t * 0.7) * 0.05]
			elbows = [-1.2, -1.0]
		"hug":
			arms = [-1.35, -1.35]
			arms_z = [0.35, -0.35]
			elbows = [-1.25, -1.25]
			p.pelvis_rot.y = sin(t * 1.5) * 0.08
			p.head.z = 0.25
			p.head.x = 0.1
		"handshake":
			arms = [-0.1, -0.9]
			elbows = [-0.1, -0.6]
		"highfive":
			var k := smoothstep(0.0, 0.7, t)
			arms = [-0.1, -0.4 - k * 2.4]
			elbows = [-0.1, -0.3 * (1.0 - k)]
			arms_z = [-0.06, 0.15]
		"tickle":
			arms = [-1.1 + sin(t * 14.0) * 0.15, -1.1 - sin(t * 14.0) * 0.15]
			arms_z = [0.25, -0.25]
			elbows = [-0.8, -0.8]
		"laugh":
			p.spine.x = 0.12 + sin(t * 12.0) * 0.06
			arms = [-0.4, -0.4]
			arms_z = [-0.25, 0.25]
			elbows = [-1.4, -1.4]
			p.head.x = -0.3 + sin(t * 12.0) * 0.1
		"rps":
			var shake := absf(sin(t * 6.0))
			arms = [-0.2, -1.1 + shake * 0.4]
			elbows = [-0.2, -0.6]
		"armwrestle":
			arms = [-0.2, -1.2 + sin(t * 2.0) * 0.1]
			arms_z = [-0.06, -0.25]
			elbows = [-0.3, -1.5]
			p.spine.x = 0.25
			p.head.x = 0.2
		"console":
			arms = [-0.9, -0.2]
			arms_z = [0.3, 0.06]
			elbows = [-0.5, -0.2]
			p.head.z = 0.2
			p.head.x = 0.15
		"argue":
			arms = [-0.9 + sin(t * 9.0) * 0.4, -0.9 - sin(t * 9.0) * 0.4]
			elbows = [-1.2, -1.2]
			p.head.x = -0.1 + sin(t * 9.0) * 0.08
		"slap":
			var k3 := smoothstep(0.0, 0.35, t)
			arms = [-0.1, -1.3]
			arms_z = [-0.06, 0.8 - k3 * 1.5]
			elbows = [-0.1, -0.3]
		"hurt":
			p.spine.x = -0.12
			arms = [-1.6, -0.2]
			elbows = [-2.0, -0.2]
			p.head.y = 0.4
			p.head.x = 0.2
		"reject":
			p.spine.x = -0.1
			arms = [-0.1, -1.4]
			elbows = [-0.1, -0.4]
			p.head.y = sin(t * 8.0) * 0.35
		"proud":
			p.spine.x = -0.06
			p.head.x = -0.15
			arms = [-0.25, -0.25]
			arms_z = [-0.55, 0.55]
			elbows = [-1.5, -1.5]
			legs = [0.12, -0.12]
			if t > 1.0:
				var k4 := smoothstep(1.0, 1.35, t)
				arms[1] = lerpf(-0.25, -0.2, k4)
				arms_z[1] = lerpf(0.55, 1.55, k4)
				elbows[1] = lerpf(-1.5, -2.3 + sin(t * 6.0) * 0.12, k4)
				p.head.y = lerpf(0.0, -0.6, k4)
		"wave":
			var k5 := smoothstep(0.0, 0.6, t)
			arms_z = [-0.06, lerpf(0.06, 2.5, k5)]
			elbows = [-0.1, -0.3 + sin(t * 9.0) * 0.45 * k5]
			p.head.z = sin(t * 1.5) * 0.08
			p.pelvis_rot.y = sin(t * 1.2) * 0.05
		"cower":
			p.pelvis = Vector3(sin(t * 33.0) * 0.008, -0.13, 0.0)
			p.pelvis_rot.x = 0.35
			legs = [-0.75, -0.75]
			knees = [1.2, 1.2]
			arms = [-2.1, -2.1]
			arms_z = [-0.25, 0.25]
			elbows = [-2.1, -2.1]
			p.head.x = 0.1
			p.head.y = sin(t * 2.3) * 0.7 * (0.5 + 0.5 * sin(t * 0.9))
		"panic":
			arms = [-2.7 + sin(t * 20.0) * 0.3, -2.7 - sin(t * 20.0) * 0.3]
			arms_z = [-0.5, 0.5]
			elbows = [-1.2, -1.2]
		"stunned":
			p.pelvis.x = sin(t * 40.0) * 0.012
			p.head.x = -0.35
			arms_z = [-0.02, 0.02]
			elbows = [0.0, 0.0]
		"float":
			arms_z = [-1.2, 1.2]
			elbows = [0.0, 0.0]
			legs = [0.3, -0.1]
			knees = [0.5, 0.6]
			p.head.x = -0.6
			p.pelvis_rot.y = t * 1.5
		_:
			_stand(b, p, t, false)
			return
	p.arm0 = Vector3(arms[0], 0, arms_z[0])
	p.arm1 = Vector3(arms[1], 0, arms_z[1])
	p.elbow0 = elbows[0]
	p.elbow1 = elbows[1]
	p.leg0 = Vector3(legs[0], 0, 0)
	p.leg1 = Vector3(legs[1], 0, 0)
	p.knee0 = knees[0]
	p.knee1 = knees[1]
	if not name in ["bench", "float"]:
		_flat_ankle(p, 0, 0.0)
		_flat_ankle(p, 1, 0.0)


# --- strumenti: cinematica inversa e punti del corpo ------------------------------------

static func pelvis_xf(p: BodyPose) -> Transform3D:
	return Transform3D(Basis.from_euler(p.pelvis_rot), Vector3(0, HIP_Y, 0) + p.pelvis)


static func chest_xf(p: BodyPose) -> Transform3D:
	return pelvis_xf(p) * Transform3D(Basis.from_euler(p.spine), Vector3(0, SPINE_Y, 0))


## Punto del corpo (sistema del bacino) → manichino.
static func pelvis_point(p: BodyPose, v: Vector3) -> Vector3:
	return pelvis_xf(p) * v


## Punto del manichino → sistema del busto.
static func chest_point(p: BodyPose, v: Vector3) -> Vector3:
	return chest_xf(p).affine_inverse() * v


## Punto della testa (rispetto al collo) → sistema del busto.
static func head_point(p: BodyPose, v: Vector3) -> Vector3:
	return Transform3D(Basis.from_euler(p.head), Vector3(0, HEAD_Y, 0)) * v


## Un punto davanti al Sim, a un'altezza vera dal pavimento (metri).
static func rig_point(b: SimBody, h: float, fwd: float) -> Vector3:
	return Vector3(0.0, h / b.height_scale(), fwd)


## Mette la mano nel punto voluto (sistema del busto). pole: dove punta il gomito.
static func arm_ik(b: SimBody, p: BodyPose, side: int, target: Vector3, pole: Vector3) -> void:
	var sg := -1.0 if side == 0 else 1.0
	var sh := Vector3(sg * b.shoulder_w, SHOULDER_Y, 0.0)
	var r := two_bone(target - sh, UPPER, FORE, pole, false)
	p.set_arm(side, r[0])
	p.set_elbow(side, -float(r[1]))
	p.set_wrist(side, Vector3.ZERO)


static func arm_ik_rig(b: SimBody, p: BodyPose, side: int, target: Vector3, pole: Vector3) -> void:
	var cx := chest_xf(p)
	arm_ik(b, p, side, cx.affine_inverse() * target, cx.basis.inverse() * pole)


## Mette la caviglia nel punto voluto (manichino); il ginocchio va verso pole.
static func leg_ik(b: SimBody, p: BodyPose, side: int, ankle: Vector3, pole: Vector3) -> void:
	var px := pelvis_xf(p)
	var sg := -1.0 if side == 0 else 1.0
	var hip := Vector3(sg * b.hip_w, 0.0, 0.0)
	var r := two_bone(px.affine_inverse() * ankle - hip, THIGH, SHIN, px.basis.inverse() * pole, true)
	p.set_leg(side, r[0])
	p.set_knee(side, float(r[1]))


static func plant_feet(b: SimBody, p: BodyPose, f0: Vector3, f1: Vector3) -> void:
	leg_ik(b, p, 0, f0, Vector3(-0.08, 0.0, 1.0))
	leg_ik(b, p, 1, f1, Vector3(0.08, 0.0, 1.0))
	_flat_ankle(p, 0, 0.0)
	_flat_ankle(p, 1, 0.0)


## Caviglia che tiene la pianta del piede in piano (più un'inclinazione extra).
static func _flat_ankle(p: BodyPose, side: int, extra: float) -> void:
	var bs := Basis.from_euler(p.pelvis_rot) * Basis.from_euler(p.leg(side)) * Basis(Vector3.RIGHT, p.knee(side))
	p.set_ankle(side, atan2(bs.z.y, bs.y.y) + extra)


## Gira la mano: fingers = dove puntano le dita, palm = dove guarda il palmo
## (entrambi nel sistema del busto). Serve per gli oggetti in mano.
static func orient_hand(_b: SimBody, p: BodyPose, side: int, fingers: Vector3, palm: Vector3) -> void:
	var fore := Basis.from_euler(p.arm(side)) * Basis(Vector3.RIGHT, p.elbow(side))
	var y := -fingers.normalized()
	var z := palm - y * palm.dot(y)
	if z.length() < 0.001:
		return
	z = z.normalized()
	var want := Basis(y.cross(z), y, z)
	p.set_wrist(side, (fore.inverse() * want).get_euler())


## Due ossa (braccio e avambraccio, coscia e stinco): restituisce la rotazione
## dell'osso di sopra e quanto piegare l'articolazione in mezzo.
static func two_bone(d: Vector3, l1: float, l2: float, pole: Vector3, knee: bool) -> Array:
	var dist := clampf(d.length(), absf(l1 - l2) + 0.01, l1 + l2 - 0.002)
	var dn := d.normalized() if d.length() > 0.0001 else Vector3.DOWN
	var bend := PI - acos(clampf((l1 * l1 + l2 * l2 - dist * dist) / (2.0 * l1 * l2), -1.0, 1.0))
	var alpha := acos(clampf((l1 * l1 + dist * dist - l2 * l2) / (2.0 * l1 * dist), -1.0, 1.0))
	var pp := pole - dn * pole.dot(dn)
	if pp.length() < 0.0001:
		pp = Vector3.FORWARD if absf(dn.z) < 0.9 else Vector3.UP
		pp = (pp - dn * pp.dot(dn))
	pp = pp.normalized()
	var u := (dn * cos(alpha) + pp * sin(alpha)).normalized()
	var f := (dn * dist - u * l1).normalized()
	var z := f - u * f.dot(u)
	z = z.normalized() if z.length() > 0.0001 else -pp
	if knee:
		z = -z          # il ginocchio si piega all'indietro
	var y := -u
	var bs := Basis(y.cross(z), y, z)
	return [bs.get_euler(), bend]


# --- piccoli aiuti ------------------------------------------------------------------

## Numero pseudo-casuale stabile in [0, 1): stessa entrata, stesso risultato.
static func rnd(i: int, salt: float = 0.0) -> float:
	return fposmod(sin(float(i) * 12.9898 + salt * 78.233) * 43758.5453, 1.0)


## Fotogrammi chiave con passaggi morbidi; times parte da 0, l'ultimo è il ciclo.
static func kf(t: float, times: Array, vals: Array) -> Variant:
	var x := fposmod(t, float(times[times.size() - 1]))
	for i in times.size() - 1:
		if x <= float(times[i + 1]):
			var u := (x - float(times[i])) / maxf(float(times[i + 1]) - float(times[i]), 0.0001)
			return lerp(vals[i], vals[i + 1], u * u * (3.0 - 2.0 * u))
	return vals[0]


static func _assign(dst: BodyPose, src: BodyPose) -> void:
	dst.root_pos = src.root_pos
	dst.root_rot = src.root_rot
	dst.pelvis = src.pelvis
	dst.pelvis_rot = src.pelvis_rot
	dst.spine = src.spine
	dst.head = src.head
	dst.arm0 = src.arm0
	dst.arm1 = src.arm1
	dst.elbow0 = src.elbow0
	dst.elbow1 = src.elbow1
	dst.wrist0 = src.wrist0
	dst.wrist1 = src.wrist1
	dst.leg0 = src.leg0
	dst.leg1 = src.leg1
	dst.knee0 = src.knee0
	dst.knee1 = src.knee1
	dst.ankle0 = src.ankle0
	dst.ankle1 = src.ankle1
