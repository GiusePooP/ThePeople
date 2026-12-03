class_name ArmiSogno
extends RefCounted
## Le armi del sogno: dati e modellini in prima persona (blocchi stile PS1).

const DEFS := {
	"pistola": {"name": "Pistola", "damage": 34.0, "rate": 0.28, "mag": 12, "reload": 1.1, "pellets": 1, "spread": 0.006, "auto": false, "sound": "pistola", "kick": 0.05, "range": 80.0},
	"fucile": {"name": "Fucile a pompa", "damage": 16.0, "rate": 0.85, "mag": 6, "reload": 2.2, "pellets": 9, "spread": 0.07, "auto": false, "sound": "fucile", "kick": 0.12, "range": 30.0},
	"mitra": {"name": "Mitra", "damage": 17.0, "rate": 0.085, "mag": 30, "reload": 1.6, "pellets": 1, "spread": 0.022, "auto": true, "sound": "mitra", "kick": 0.025, "range": 60.0},
}
const ORDER := ["pistola", "fucile", "mitra"]
## Munizioni trovate nelle casse, per arma.
const BOX_AMMO := {"pistola": 0, "fucile": 12, "mitra": 60}


static func _box(st: SurfaceTool, size: Vector3, pos: Vector3, col: Color) -> void:
	var h := size * 0.5
	var c := [
		Vector3(-h.x, -h.y, -h.z), Vector3(h.x, -h.y, -h.z), Vector3(h.x, h.y, -h.z), Vector3(-h.x, h.y, -h.z),
		Vector3(-h.x, -h.y, h.z), Vector3(h.x, -h.y, h.z), Vector3(h.x, h.y, h.z), Vector3(-h.x, h.y, h.z)]
	var faces := [[0, 1, 2, 3], [5, 4, 7, 6], [4, 0, 3, 7], [1, 5, 6, 2], [3, 2, 6, 7], [4, 5, 1, 0]]
	var shade := [0.8, 0.8, 0.7, 0.9, 1.0, 0.55]
	for i in faces.size():
		var f: Array = faces[i]
		var cc: Color = col * shade[i]
		cc.a = 1.0
		for k in [0, 1, 2, 0, 2, 3]:
			st.set_color(cc)
			st.add_vertex(c[f[k]] + pos)


## Modellino in prima persona: canna verso -Z.
static func viewmodel(id: String) -> MeshInstance3D:
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	var dark := Color("#2a2c30")
	var steel := Color("#5a5e66")
	var wood := Color("#6b4426")
	match id:
		"pistola":
			_box(st, Vector3(0.05, 0.06, 0.24), Vector3(0, 0.0, -0.1), steel)
			_box(st, Vector3(0.045, 0.13, 0.06), Vector3(0, -0.08, 0.0), dark)
			_box(st, Vector3(0.02, 0.02, 0.03), Vector3(0, 0.04, -0.2), dark)
		"fucile":
			_box(st, Vector3(0.05, 0.05, 0.62), Vector3(0, 0.02, -0.3), steel)
			_box(st, Vector3(0.045, 0.04, 0.55), Vector3(0, -0.03, -0.27), dark)
			_box(st, Vector3(0.07, 0.07, 0.18), Vector3(0, -0.04, -0.34), wood)
			_box(st, Vector3(0.06, 0.12, 0.26), Vector3(0, -0.06, 0.1), wood)
		"mitra":
			_box(st, Vector3(0.06, 0.08, 0.38), Vector3(0, 0.0, -0.18), dark)
			_box(st, Vector3(0.03, 0.03, 0.18), Vector3(0, 0.01, -0.45), steel)
			_box(st, Vector3(0.035, 0.16, 0.05), Vector3(0, -0.11, -0.12), steel)
			_box(st, Vector3(0.045, 0.1, 0.05), Vector3(0, -0.08, 0.02), dark)
			_box(st, Vector3(0.04, 0.05, 0.2), Vector3(0, -0.01, 0.12), dark)
	# le mani del Sim
	var skin := Color("#c99a78")
	_box(st, Vector3(0.07, 0.07, 0.11), Vector3(0.0, -0.09, 0.03), skin)
	if id != "pistola":
		_box(st, Vector3(0.07, 0.06, 0.1), Vector3(0.0, -0.06, -0.3 if id == "fucile" else -0.12), skin)
	var mi := MeshInstance3D.new()
	mi.mesh = st.commit()
	var m := StandardMaterial3D.new()
	m.vertex_color_use_as_albedo = true
	m.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	mi.material_override = m
	mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	return mi


## Cassa a terra con l'arma o le munizioni dentro (raccoglibile).
static func crate_mesh(kind: String) -> MeshInstance3D:
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	match kind:
		"medkit":
			_box(st, Vector3(0.45, 0.26, 0.32), Vector3(0, 0.13, 0), Color("#e8e4dc"))
			_box(st, Vector3(0.08, 0.02, 0.24), Vector3(0, 0.27, 0), Color("#c8282a"))
			_box(st, Vector3(0.24, 0.02, 0.08), Vector3(0, 0.27, 0), Color("#c8282a"))
		"munizioni":
			_box(st, Vector3(0.4, 0.24, 0.26), Vector3(0, 0.12, 0), Color("#4f5a34"))
			_box(st, Vector3(0.42, 0.04, 0.06), Vector3(0, 0.25, 0), Color("#2c3320"))
		_:
			_box(st, Vector3(0.9, 0.3, 0.36), Vector3(0, 0.15, 0), Color("#5c4a2a"))
			_box(st, Vector3(0.92, 0.04, 0.38), Vector3(0, 0.31, 0), Color("#3e311c"))
			var gun := viewmodel(kind)
			var g := gun.mesh as ArrayMesh
			st.append_from(g, 0, Transform3D(Basis(Vector3.UP, PI * 0.5), Vector3(0, 0.42, 0)))
	var mi := MeshInstance3D.new()
	mi.mesh = st.commit()
	var m := StandardMaterial3D.new()
	m.vertex_color_use_as_albedo = true
	m.emission_enabled = true
	m.emission = Color(0.25, 0.22, 0.15)
	mi.material_override = m
	return mi
