class_name BodyPose
extends RefCounted
## Una posa completa del corpo del Sim: le rotazioni di tutte le articolazioni
## (in radianti, ordine YXZ come i nodi) e gli spostamenti di bacino e radice.
## I lati 0 e 1 sono quello con x negativa e quello con x positiva; il lato 1
## è la mano "buona" che tiene mestolo, coltello e forchetta.
## Le pose si fondono tra loro con mix(): è così che i passaggi non scattano.

var root_pos := Vector3.ZERO      # spostamento di tutto il corpo (metri veri): per sdraiarsi
var root_rot := Vector3.ZERO
var pelvis := Vector3.ZERO        # spostamento del bacino rispetto a quando si sta in piedi
var pelvis_rot := Vector3.ZERO
var spine := Vector3.ZERO         # busto rispetto al bacino (x positiva = in avanti)
var head := Vector3.ZERO
var arm0 := Vector3(0, 0, -0.07)  # x negativa = braccio in avanti, z = apertura
var arm1 := Vector3(0, 0, 0.07)
var elbow0 := -0.1                # negativo = avambraccio piegato in avanti
var elbow1 := -0.1
var wrist0 := Vector3.ZERO
var wrist1 := Vector3.ZERO
var leg0 := Vector3.ZERO          # x negativa = coscia in avanti
var leg1 := Vector3.ZERO
var knee0 := 0.0                  # positivo = ginocchio piegato
var knee1 := 0.0
var ankle0 := 0.0                 # positivo = punta in giù
var ankle1 := 0.0


func copy() -> BodyPose:
	return BodyPose.mix(self, self, 0.0)


static func mix(a: BodyPose, b: BodyPose, t: float) -> BodyPose:
	var p := BodyPose.new()
	p.root_pos = a.root_pos.lerp(b.root_pos, t)
	p.root_rot = _rot(a.root_rot, b.root_rot, t)
	p.pelvis = a.pelvis.lerp(b.pelvis, t)
	p.pelvis_rot = _rot(a.pelvis_rot, b.pelvis_rot, t)
	p.spine = _rot(a.spine, b.spine, t)
	p.head = _rot(a.head, b.head, t)
	p.arm0 = _rot(a.arm0, b.arm0, t)
	p.arm1 = _rot(a.arm1, b.arm1, t)
	p.elbow0 = lerpf(a.elbow0, b.elbow0, t)
	p.elbow1 = lerpf(a.elbow1, b.elbow1, t)
	p.wrist0 = _rot(a.wrist0, b.wrist0, t)
	p.wrist1 = _rot(a.wrist1, b.wrist1, t)
	p.leg0 = _rot(a.leg0, b.leg0, t)
	p.leg1 = _rot(a.leg1, b.leg1, t)
	p.knee0 = lerpf(a.knee0, b.knee0, t)
	p.knee1 = lerpf(a.knee1, b.knee1, t)
	p.ankle0 = lerpf(a.ankle0, b.ankle0, t)
	p.ankle1 = lerpf(a.ankle1, b.ankle1, t)
	return p


## Le articolazioni a sfera si fondono per rotazione vera (non angolo per
## angolo): così due modi diversi di scrivere la stessa posa non fanno giri strani.
static func _rot(a: Vector3, b: Vector3, t: float) -> Vector3:
	if t <= 0.0:
		return a
	if t == 1.0:
		return b
	if a.is_equal_approx(b):
		return a
	if t < 0.0 or t > 1.0:
		return a.lerp(b, t)      # fuori dall'intervallo (curve dei passaggi): angolo per angolo
	var qa := Basis.from_euler(a).get_rotation_quaternion()
	var qb := Basis.from_euler(b).get_rotation_quaternion()
	return Basis(qa.slerp(qb, t)).get_euler()


## Quanto sono lontane due pose: il massimo tra le rotazioni (radianti, per
## rotazione vera) e gli spostamenti (metri ×4). Serve ai test sugli scatti.
static func distance(a: BodyPose, b: BodyPose) -> float:
	var m := 0.0
	for f in ["root_rot", "pelvis_rot", "spine", "head", "arm0", "arm1", "wrist0", "wrist1", "leg0", "leg1"]:
		var qa := Basis.from_euler(a.get(f)).get_rotation_quaternion()
		var qb := Basis.from_euler(b.get(f)).get_rotation_quaternion()
		m = maxf(m, 2.0 * acos(clampf(absf(qa.dot(qb)), 0.0, 1.0)))
	for f in ["root_pos", "pelvis"]:
		m = maxf(m, (a.get(f) as Vector3).distance_to(b.get(f)) * 4.0)
	for f in ["elbow0", "elbow1", "knee0", "knee1", "ankle0", "ankle1"]:
		m = maxf(m, absf(float(a.get(f)) - float(b.get(f))))
	return m


## Curva di Bézier quadratica tra tre pose: passa per "via" a metà strada
## (per sedersi ci si china in avanti senza fermarsi a metà).
static func through(a: BodyPose, via: BodyPose, b: BodyPose, t: float) -> BodyPose:
	# punto di controllo scelto in modo che la curva tocchi "via" a t = 0,5
	var c := BodyPose.mix(BodyPose.mix(a, b, 0.5), via, 2.0)
	return BodyPose.mix(BodyPose.mix(a, c, t), BodyPose.mix(c, b, t), t)


## Tutti i valori in fila: per misurare quanto si muove il corpo da un fotogramma all'altro.
func values() -> PackedFloat32Array:
	var out := PackedFloat32Array()
	for v in [root_rot, pelvis_rot, spine, head, arm0, arm1, wrist0, wrist1, leg0, leg1]:
		out.append_array([v.x, v.y, v.z])
	for v in [root_pos, pelvis]:
		out.append_array([v.x * 4.0, v.y * 4.0, v.z * 4.0])   # i metri pesano come i radianti, ×4
	out.append_array([elbow0, elbow1, knee0, knee1, ankle0, ankle1])
	return out


func set_arm(side: int, v: Vector3) -> void:
	if side == 0:
		arm0 = v
	else:
		arm1 = v


func set_elbow(side: int, v: float) -> void:
	if side == 0:
		elbow0 = v
	else:
		elbow1 = v


func set_wrist(side: int, v: Vector3) -> void:
	if side == 0:
		wrist0 = v
	else:
		wrist1 = v


func set_leg(side: int, v: Vector3) -> void:
	if side == 0:
		leg0 = v
	else:
		leg1 = v


func set_knee(side: int, v: float) -> void:
	if side == 0:
		knee0 = v
	else:
		knee1 = v


func set_ankle(side: int, v: float) -> void:
	if side == 0:
		ankle0 = v
	else:
		ankle1 = v


func arm(side: int) -> Vector3:
	return arm0 if side == 0 else arm1


func elbow(side: int) -> float:
	return elbow0 if side == 0 else elbow1


func leg(side: int) -> Vector3:
	return leg0 if side == 0 else leg1


func knee(side: int) -> float:
	return knee0 if side == 0 else knee1
