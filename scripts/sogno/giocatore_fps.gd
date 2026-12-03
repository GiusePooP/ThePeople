class_name GiocatoreFps
extends CharacterBody3D
## Il Sim nel sogno, in prima persona: cammina, corre, salta, spara.

signal died
signal hurt(amount: float)
signal shot(hit_enemy: bool)

const L_WORLD := 1
const L_ENEMY := 2
const L_CIVIL := 4
const L_PLAYER := 8
const L_SHELF := 16
const STREAK_GOAL := 12

const WALK := 4.2
const RUN := 7.0
const JUMP := 4.6
const GRAVITY := 13.0
const EYE := 1.62

var sogno: Node
var cam: Camera3D
var health := 100.0
var dead := false
var owned: Array = ["pistola"]
var weapon := "pistola"
var mag := {"pistola": 12, "fucile": 0, "mitra": 0}
var reserve := {"pistola": -1, "fucile": 0, "mitra": 0}     # -1 = infinite
var sensitivity := 0.0024
var frozen := false
var streak := 0                 # uccisioni di fila senza essere colpiti
var strike_ready := false       # il bombardamento è pronto: si chiama con Q
var _step_t := 0.0
var _was_floor := true
var _shake := 0.0

var _cool := 0.0
var _reload_t := 0.0
var _vm_root: Node3D
var _vm: Node3D
var _flash: OmniLight3D
var _flash_mesh: MeshInstance3D
var _kick := 0.0
var _bob := 0.0
var _swap_t := 0.0
var flashlight: SpotLight3D


func _ready() -> void:
	collision_layer = L_PLAYER
	collision_mask = L_WORLD | L_ENEMY | L_SHELF
	var cs := CollisionShape3D.new()
	var cap := CapsuleShape3D.new()
	cap.radius = 0.32
	cap.height = 1.8
	cs.shape = cap
	cs.position.y = 0.9
	add_child(cs)
	cam = Camera3D.new()
	cam.position.y = EYE
	cam.fov = 70.0
	cam.near = 0.03
	cam.far = 220.0
	cam.current = true
	add_child(cam)
	_vm_root = Node3D.new()
	_vm_root.position = Vector3(0.16, -0.15, -0.32)
	_vm_root.scale = Vector3.ONE * 0.75
	cam.add_child(_vm_root)
	_flash = OmniLight3D.new()
	_flash.light_color = Color(1.0, 0.8, 0.45)
	_flash.omni_range = 7.0
	_flash.light_energy = 0.0
	_flash.position = Vector3(0.2, -0.15, -0.9)
	cam.add_child(_flash)
	_flash_mesh = MeshInstance3D.new()
	var q := QuadMesh.new()
	q.size = Vector2(0.16, 0.16)
	_flash_mesh.mesh = q
	var fm := StandardMaterial3D.new()
	fm.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	fm.albedo_color = Color(1.0, 0.85, 0.4)
	fm.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	fm.billboard_mode = BaseMaterial3D.BILLBOARD_ENABLED
	_flash_mesh.material_override = fm
	_flash_mesh.visible = false
	_vm_root.add_child(_flash_mesh)
	flashlight = SpotLight3D.new()
	flashlight.spot_range = 22.0
	flashlight.spot_angle = 26.0
	flashlight.light_energy = 2.2
	flashlight.light_color = Color(1.0, 0.95, 0.82)
	flashlight.shadow_enabled = false
	flashlight.visible = false
	flashlight.position = Vector3(0.15, -0.1, 0)
	cam.add_child(flashlight)
	_equip("pistola")


func _equip(id: String) -> void:
	if _vm and sogno:
		sogno.sfx_at(global_position + Vector3(0, 1.4, 0), "cambio_arma", -8.0)
	weapon = id
	if _vm:
		_vm.queue_free()
	_vm = ArmiSogno.viewmodel(id)
	_vm_root.add_child(_vm)
	_flash_mesh.position = Vector3(0, 0.02, -0.5 if id == "pistola" else -0.7)
	_reload_t = 0.0
	_swap_t = 0.25


func give_weapon(id: String) -> void:
	if not owned.has(id):
		owned.append(id)
		mag[id] = ArmiSogno.DEFS[id].mag
		reserve[id] = ArmiSogno.BOX_AMMO[id]
		_equip(id)
	else:
		reserve[id] = int(reserve[id]) + ArmiSogno.BOX_AMMO[id] * 2


func give_ammo() -> void:
	for id in owned:
		if int(reserve[id]) >= 0:
			reserve[id] = int(reserve[id]) + ArmiSogno.BOX_AMMO[id]


## Il carrello della pistola scorre, la pompa del fucile va avanti e indietro.
func _animate_action() -> void:
	if _vm == null:
		return
	var part: Node3D = null
	var back := 0.0
	var dur := 0.08
	match weapon:
		"pistola":
			part = _vm.get_node_or_null("carrello")
			back = 0.035
		"fucile":
			part = _vm.get_node_or_null("pompa")
			back = 0.09
			dur = 0.18
		"mitra":
			part = _vm.get_node_or_null("otturatore")
			back = 0.04
			dur = 0.035
	if part == null:
		return
	var tw := create_tween()
	if weapon == "fucile":
		tw.tween_interval(0.25)
	tw.tween_property(part, "position:z", back, dur)
	tw.tween_property(part, "position:z", 0.0, dur)


func shake(amount: float) -> void:
	_shake = maxf(_shake, amount)


func heal(n: float) -> void:
	health = minf(100.0, health + n)


func take_damage(n: float, from: Vector3) -> void:
	if dead or frozen:
		return
	health -= n
	if not strike_ready:
		streak = 0
	hurt.emit(n)
	sogno.sfx_at(global_position + Vector3(0, 1.5, 0), "ferito", -2.0, randf_range(0.9, 1.1))
	var away := global_position - from
	away.y = 0.0
	if away.length() > 0.01:
		velocity += away.normalized() * 3.0
	if health <= 0.0:
		health = 0.0
		dead = true
		died.emit()


func _unhandled_input(event: InputEvent) -> void:
	if frozen or dead:
		return
	if event is InputEventMouseMotion and Input.mouse_mode == Input.MOUSE_MODE_CAPTURED:
		rotation.y -= event.relative.x * sensitivity
		cam.rotation.x = clampf(cam.rotation.x - event.relative.y * sensitivity, -1.45, 1.45)
	elif event is InputEventMouseButton and event.pressed:
		if event.button_index == MOUSE_BUTTON_WHEEL_UP:
			_cycle(-1)
		elif event.button_index == MOUSE_BUTTON_WHEEL_DOWN:
			_cycle(1)
		elif event.button_index == MOUSE_BUTTON_LEFT and Input.mouse_mode != Input.MOUSE_MODE_CAPTURED:
			Input.mouse_mode = Input.MOUSE_MODE_CAPTURED
	elif event is InputEventKey and event.pressed and not event.echo:
		match event.keycode:
			KEY_1:
				_select(0)
			KEY_2:
				_select(1)
			KEY_3:
				_select(2)
			KEY_R:
				_reload()
			KEY_F:
				flashlight.visible = not flashlight.visible
			KEY_Q:
				if strike_ready:
					sogno.call_strike()


func _select(i: int) -> void:
	var id: String = ArmiSogno.ORDER[i]
	if owned.has(id) and id != weapon:
		_equip(id)


func _cycle(d: int) -> void:
	var i := owned.find(weapon)
	_equip(owned[(i + d + owned.size()) % owned.size()])


func _reload() -> void:
	var def: Dictionary = ArmiSogno.DEFS[weapon]
	if _reload_t > 0.0 or int(mag[weapon]) >= int(def.mag) or int(reserve[weapon]) == 0:
		return
	_reload_t = float(def.reload)
	sogno.sfx_at(global_position + Vector3(0, 1.4, 0), "ricarica", -6.0)


func _physics_process(delta: float) -> void:
	if frozen:
		return
	# movimento
	var dir := Vector3.ZERO
	if not dead:
		var iv := Vector2(
			float(Input.is_physical_key_pressed(KEY_D)) - float(Input.is_physical_key_pressed(KEY_A)),
			float(Input.is_physical_key_pressed(KEY_S)) - float(Input.is_physical_key_pressed(KEY_W)))
		dir = (transform.basis * Vector3(iv.x, 0, iv.y))
		dir.y = 0.0
		if dir.length() > 1.0:
			dir = dir.normalized()
	var spd := RUN if Input.is_physical_key_pressed(KEY_SHIFT) else WALK
	var target := dir * spd
	var acc := 12.0 if is_on_floor() else 3.0
	velocity.x = move_toward(velocity.x, target.x, acc * spd * delta)
	velocity.z = move_toward(velocity.z, target.z, acc * spd * delta)
	if is_on_floor():
		if Input.is_physical_key_pressed(KEY_SPACE) and not dead:
			velocity.y = JUMP
			sogno.sfx_at(global_position + Vector3(0, 1.0, 0), "salto", -10.0, randf_range(0.9, 1.1))
	else:
		velocity.y -= GRAVITY * delta
	move_and_slide()
	# passi e atterraggi
	var hsp := Vector2(velocity.x, velocity.z).length()
	if is_on_floor():
		if not _was_floor:
			sogno.sfx_at(global_position, "atterraggio", -6.0, randf_range(0.9, 1.1))
		_step_t -= delta * hsp
		if hsp > 0.5 and _step_t <= 0.0:
			_step_t = 1.7
			sogno.sfx_at(global_position, "passo%d" % (randi() % 3), -12.0 if hsp < 5.0 else -8.0, randf_range(0.9, 1.1))
	_was_floor = is_on_floor()
	# spingere gli scaffali camminandoci contro
	for i in get_slide_collision_count():
		var c := get_slide_collision(i)
		var col := c.get_collider()
		if col is ScaffaleSogno and target.length() > 0.5:
			var push := target * delta
			var into := -c.get_normal()
			into.y = 0.0
			if push.dot(into) > 0.0:
				col.push(into.normalized() * push.dot(into.normalized()), c.get_position())
	# tremolio (esplosioni)
	_shake = move_toward(_shake, 0.0, delta * 1.5)
	cam.h_offset = randf_range(-1, 1) * _shake * 0.08
	cam.v_offset = randf_range(-1, 1) * _shake * 0.08
	# il modellino ondeggia camminando e rincula sparando
	var hs := Vector2(velocity.x, velocity.z).length()
	_bob += delta * hs * 1.6
	_kick = move_toward(_kick, 0.0, delta * 0.6)
	_swap_t = maxf(0.0, _swap_t - delta)
	_vm_root.position = Vector3(0.16 + sin(_bob) * 0.012 * minf(hs, 6.0) / 6.0, -0.15 + absf(cos(_bob)) * 0.01 - _swap_t * 0.6 - (0.12 if _reload_t > 0.0 else 0.0), -0.32 + _kick)
	_vm_root.rotation.x = _kick * 2.5 + (0.5 if _reload_t > 0.0 else 0.0)
	_flash.light_energy = move_toward(_flash.light_energy, 0.0, delta * 40.0)
	_flash_mesh.visible = _flash.light_energy > 0.5
	if dead:
		cam.position.y = move_toward(cam.position.y, 0.35, delta * 2.0)
		cam.rotation.z = move_toward(cam.rotation.z, 0.6, delta)
		return
	# ricarica
	if _reload_t > 0.0:
		_reload_t -= delta
		if _reload_t <= 0.0:
			var def: Dictionary = ArmiSogno.DEFS[weapon]
			var need := int(def.mag) - int(mag[weapon])
			if int(reserve[weapon]) < 0:
				mag[weapon] = int(def.mag)
			else:
				var take := mini(need, int(reserve[weapon]))
				mag[weapon] = int(mag[weapon]) + take
				reserve[weapon] = int(reserve[weapon]) - take
	# fuoco
	_cool -= delta
	var def2: Dictionary = ArmiSogno.DEFS[weapon]
	var trigger := Input.is_mouse_button_pressed(MOUSE_BUTTON_LEFT) and Input.mouse_mode == Input.MOUSE_MODE_CAPTURED
	if trigger and _cool <= 0.0 and _reload_t <= 0.0 and _swap_t <= 0.0:
		if int(mag[weapon]) <= 0:
			if int(reserve[weapon]) != 0:
				_reload()
			else:
				sogno.sfx_at(global_position + Vector3(0, 1.4, 0), "vuoto", -6.0)
				_cool = 0.4
		else:
			_fire(def2)
			_cool = float(def2.rate)
			if not def2.auto:
				_cool = maxf(_cool, 0.12)
	if not def2.auto and not trigger:
		pass


func _fire(def: Dictionary) -> void:
	mag[weapon] = int(mag[weapon]) - 1
	_animate_action()
	sogno.sfx_at(cam.global_position, str(def.sound), -3.0, randf_range(0.95, 1.05))
	_kick = float(def.kick)
	_flash.light_energy = 3.0
	cam.rotation.x = minf(1.45, cam.rotation.x + float(def.kick) * 0.35)
	var space := get_world_3d().direct_space_state
	var any_hit := false
	for i in int(def.pellets):
		var spread := float(def.spread)
		var dirv := -cam.global_transform.basis.z
		dirv = (dirv + cam.global_transform.basis.x * randf_range(-spread, spread) + cam.global_transform.basis.y * randf_range(-spread, spread)).normalized()
		var q := PhysicsRayQueryParameters3D.create(cam.global_position, cam.global_position + dirv * float(def.range), L_WORLD | L_ENEMY | L_CIVIL | L_SHELF)
		q.exclude = [get_rid()]
		var r := space.intersect_ray(q)
		if r.is_empty():
			continue
		var col: Object = r.collider
		if col and col.has_method("on_shot"):
			col.on_shot(float(def.damage), r.position, dirv)
			if col is NemicoSogno:
				any_hit = true
		else:
			sogno.impact(r.position, r.normal)
		sogno.noise(r.position, 7.0)
	sogno.noise(global_position, 15.0)
	shot.emit(any_hit)
	if int(mag[weapon]) <= 0 and int(reserve[weapon]) != 0:
		_reload()
