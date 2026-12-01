class_name CameraRig
extends Node3D
## Telecamera in stile simulatore di vita: orbita attorno a un punto sul terreno.
##  - WASD / frecce: sposta
##  - Q / E: ruota di 45°
##  - rotella: zoom
##  - tasto centrale trascinato: ruota e inclina; con Maiusc: sposta

var cam: Camera3D
var target := Vector3(11, 0, 8)
var yaw := deg_to_rad(35.0)
var elev := deg_to_rad(48.0)
var dist := 17.0

var _yaw_t := yaw
var _elev_t := elev
var _dist_t := dist
var _target_t := target
var _dragging := false

const MIN_DIST := 5.0
const MAX_DIST := 42.0
const BOUNDS_MIN := Vector3(-6, 0, -6)
const BOUNDS_MAX := Vector3(30, 0, 28)


func _ready() -> void:
	cam = Camera3D.new()
	cam.fov = 42.0
	cam.near = 0.1
	cam.far = 300.0
	add_child(cam)
	cam.current = true
	_apply()


func _process(delta: float) -> void:
	var mv := Input.get_vector("cam_left", "cam_right", "cam_forward", "cam_back")
	if mv != Vector2.ZERO and not _text_focus():
		var fwd := Vector3(-sin(_yaw_t), 0, -cos(_yaw_t))
		var right := Vector3(cos(_yaw_t), 0, -sin(_yaw_t))
		_target_t += (right * mv.x - fwd * mv.y) * delta * (6.0 + _dist_t * 0.6)
		_target_t = _target_t.clamp(BOUNDS_MIN, BOUNDS_MAX)
	var k := 1.0 - exp(-10.0 * delta)
	yaw = lerp_angle(yaw, _yaw_t, k)
	elev = lerpf(elev, _elev_t, k)
	dist = lerpf(dist, _dist_t, k)
	target = target.lerp(_target_t, k)
	_apply()


func _apply() -> void:
	var off := Vector3(sin(yaw) * cos(elev), sin(elev), cos(yaw) * cos(elev)) * dist
	cam.position = target + off
	cam.look_at(target, Vector3.UP)


func _unhandled_input(event: InputEvent) -> void:
	if event.is_action_pressed("cam_rotate_left"):
		_yaw_t -= PI * 0.25
	elif event.is_action_pressed("cam_rotate_right"):
		_yaw_t += PI * 0.25
	elif event is InputEventMouseButton:
		var mb := event as InputEventMouseButton
		if mb.button_index == MOUSE_BUTTON_WHEEL_UP and mb.pressed:
			_zoom(0.88)
		elif mb.button_index == MOUSE_BUTTON_WHEEL_DOWN and mb.pressed:
			_zoom(1.13)
		elif mb.button_index == MOUSE_BUTTON_MIDDLE:
			_dragging = mb.pressed
	elif event is InputEventMouseMotion and _dragging:
		var mm := event as InputEventMouseMotion
		if mm.shift_pressed:
			var fwd := Vector3(-sin(_yaw_t), 0, -cos(_yaw_t))
			var right := Vector3(cos(_yaw_t), 0, -sin(_yaw_t))
			_target_t += (-right * mm.relative.x + fwd * mm.relative.y) * 0.002 * _dist_t
			_target_t = _target_t.clamp(BOUNDS_MIN, BOUNDS_MAX)
		else:
			_yaw_t -= mm.relative.x * 0.006
			_elev_t = clampf(_elev_t + mm.relative.y * 0.004, deg_to_rad(18.0), deg_to_rad(80.0))


func _zoom(f: float) -> void:
	_dist_t = clampf(_dist_t * f, MIN_DIST, MAX_DIST)


func focus_on(p: Vector3) -> void:
	_target_t = Vector3(p.x, 0, p.z).clamp(BOUNDS_MIN, BOUNDS_MAX)


func _text_focus() -> bool:
	var f := get_viewport().gui_get_focus_owner()
	return f is LineEdit or f is TextEdit


## Punto del terreno (y = 0) sotto una posizione dello schermo.
func ground_point(screen: Vector2) -> Variant:
	var o := cam.project_ray_origin(screen)
	var d := cam.project_ray_normal(screen)
	return Plane(Vector3.UP, 0.0).intersects_ray(o, d)


## Primo oggetto fisico colpito dal raggio sotto il mouse (maschera di layer).
func pick(screen: Vector2, mask: int) -> Dictionary:
	var o := cam.project_ray_origin(screen)
	var d := cam.project_ray_normal(screen)
	var q := PhysicsRayQueryParameters3D.create(o, o + d * 250.0, mask)
	q.collide_with_areas = true
	q.collide_with_bodies = true
	return get_world_3d().direct_space_state.intersect_ray(q)
