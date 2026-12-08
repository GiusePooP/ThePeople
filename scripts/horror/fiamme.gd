class_name Fiamme
extends Node3D
## Fiamme a pixel sopra un oggetto che brucia: tre lingue di fuoco che tremano e
## una luce arancione che sfarfalla.

var _tongues: Array = []
var _light: OmniLight3D
var _t := 0.0


func _ready() -> void:
	for i in 4:
		var mi := MeshInstance3D.new()
		var m := CylinderMesh.new()
		m.top_radius = 0.0
		m.bottom_radius = randf_range(0.12, 0.2)
		m.height = randf_range(0.45, 0.8)
		m.radial_segments = 5
		mi.mesh = m
		var mat := StandardMaterial3D.new()
		var col := Color("#ff7a1a") if i % 2 == 0 else Color("#ffd23a")
		mat.albedo_color = col
		mat.emission_enabled = true
		mat.emission = col
		mat.emission_energy_multiplier = 3.0
		mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
		mi.material_override = mat
		mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		mi.position = Vector3(randf_range(-0.25, 0.25), m.height * 0.5, randf_range(-0.25, 0.25))
		add_child(mi)
		_tongues.append(mi)
	_light = OmniLight3D.new()
	_light.light_color = Color("#ff8a2a")
	_light.light_energy = 2.5
	_light.omni_range = 5.0
	_light.position.y = 0.6
	add_child(_light)


func _process(delta: float) -> void:
	_t += delta
	for i in _tongues.size():
		var mi: MeshInstance3D = _tongues[i]
		mi.scale = Vector3(1.0, 0.75 + absf(sin(_t * (7.0 + i * 1.7) + i)) * 0.5, 1.0)
		mi.rotation.y = _t * (1.5 + i * 0.4)
	_light.light_energy = 2.0 + sin(_t * 13.0) * 0.4 + randf() * 0.6
