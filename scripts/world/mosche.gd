class_name Mosche
extends Node3D
## Tre mosche che ronzano sopra qualcosa di marcio.

var _flies: Array = []
var _t := randf() * 10.0


func _ready() -> void:
	for i in 3:
		var m := MeshInstance3D.new()
		m.mesh = HorrorEntity.sphere(0.012)
		m.material_override = Ps1.mat(Color("#15151a"))
		m.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		add_child(m)
		_flies.append(m)


func _process(delta: float) -> void:
	if Game.speed == 0:
		return
	_t += delta * minf(Game.SPEEDS[Game.speed], 3.0)
	for i in _flies.size():
		var k := _t * (3.1 + i * 0.7) + i * 2.1
		(_flies[i] as Node3D).position = Vector3(cos(k) * 0.12, 0.12 + sin(k * 1.7) * 0.05, sin(k * 1.3) * 0.12)
