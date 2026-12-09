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
		# normale verso l'esterno, calcolata dal centro della faccia (non dal verso dei vertici)
		var n: Vector3 = ((c[f[0]] + c[f[2]]) * 0.5).normalized()
		var cc: Color = col * shade[i]
		cc.a = 1.0
		for k in [0, 1, 2, 0, 2, 3]:
			st.set_color(cc)
			st.set_normal(n)
			st.add_vertex(c[f[k]] + pos)


## Prisma a n lati lungo Z (canne, tubi, caricatori tondi).
static func _tube(st: SurfaceTool, r: float, z0: float, z1: float, c: Vector3, col: Color, sides: int = 8) -> void:
	for i in sides:
		var a0 := TAU * i / sides
		var a1 := TAU * (i + 1) / sides
		var p0 := c + Vector3(cos(a0) * r, sin(a0) * r, 0)
		var p1 := c + Vector3(cos(a1) * r, sin(a1) * r, 0)
		var shade := 0.65 + 0.35 * maxf(0.0, sin((a0 + a1) * 0.5))
		var cc := Color(col.r * shade, col.g * shade, col.b * shade)
		var n := Vector3(cos((a0 + a1) * 0.5), sin((a0 + a1) * 0.5), 0)
		for v in [p0 + Vector3(0, 0, z0), p1 + Vector3(0, 0, z0), p1 + Vector3(0, 0, z1), p0 + Vector3(0, 0, z0), p1 + Vector3(0, 0, z1), p0 + Vector3(0, 0, z1)]:
			st.set_color(cc)
			st.set_normal(n)
			st.add_vertex(v)
		# tappi
		for zz in [z0, z1]:
			for v in [c + Vector3(0, 0, zz), p0 + Vector3(0, 0, zz), p1 + Vector3(0, 0, zz)]:
				st.set_color(col * 0.5)
				st.set_normal(Vector3(0, 0, signf(zz - (z0 + z1) * 0.5)))
				st.add_vertex(v)


static func _part(parent: Node3D, name: String, build: Callable) -> MeshInstance3D:
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	build.call(st)
	var mi := MeshInstance3D.new()
	mi.name = name
	mi.mesh = st.commit()
	var m := StandardMaterial3D.new()
	m.vertex_color_use_as_albedo = true
	m.roughness = 0.45
	m.metallic = 0.35
	m.emission_enabled = true
	m.emission = Color(0.12, 0.12, 0.12)   # non sparisce del tutto al buio
	m.cull_mode = BaseMaterial3D.CULL_DISABLED
	mi.material_override = m
	mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	parent.add_child(mi)
	return mi


## Modellino in prima persona (canna verso -Z). Parti mobili: "carrello" della pistola,
## "pompa" del fucile, "otturatore" del mitra.
static func viewmodel(id: String) -> Node3D:
	var root := Node3D.new()
	var dark := Color("#24262b")
	var steel := Color("#6a707a")
	var black := Color("#141416")
	var wood := Color("#7a4a26")
	var grip := Color("#3a3028")
	var skin := Color("#c99a78")
	var sleeve := Color("#3a4a62")
	match id:
		"pistola":
			_part(root, "telaio", func(st):
				_box(st, Vector3(0.042, 0.03, 0.2), Vector3(0, -0.012, -0.09), dark)          # telaio
				_box(st, Vector3(0.04, 0.12, 0.055), Vector3(0, -0.085, 0.0), grip)           # impugnatura
				_box(st, Vector3(0.044, 0.1, 0.012), Vector3(0, -0.08, 0.03), black)          # dorso
				_box(st, Vector3(0.008, 0.035, 0.05), Vector3(0, -0.04, -0.045), black)       # ponticello
				_box(st, Vector3(0.006, 0.02, 0.006), Vector3(0, -0.03, -0.04), steel)        # grilletto
				_box(st, Vector3(0.036, 0.02, 0.05), Vector3(0, -0.15, 0.0), black))          # fondello caricatore
			_part(root, "carrello", func(st):
				_box(st, Vector3(0.046, 0.034, 0.22), Vector3(0, 0.02, -0.1), steel)
				for k in 5:
					_box(st, Vector3(0.048, 0.026, 0.004), Vector3(0, 0.02, 0.0 - k * 0.008), dark)   # zigrinatura
				_box(st, Vector3(0.012, 0.012, 0.012), Vector3(0, 0.043, -0.2), black)      # mirino
				_box(st, Vector3(0.03, 0.012, 0.01), Vector3(0, 0.043, 0.0), black)          # tacca
				_tube(st, 0.008, -0.212, -0.205, Vector3(0, 0.02, 0), black))                # volata
			_part(root, "mani", func(st):
				_box(st, Vector3(0.07, 0.075, 0.1), Vector3(0, -0.09, 0.035), skin)
				_box(st, Vector3(0.03, 0.03, 0.07), Vector3(-0.03, -0.045, -0.03), skin)     # indice
				_box(st, Vector3(0.065, 0.06, 0.09), Vector3(-0.03, -0.11, 0.02), skin)      # mano sinistra
				_box(st, Vector3(0.09, 0.09, 0.2), Vector3(0.0, -0.13, 0.17), sleeve))
		"fucile":
			_part(root, "fucile", func(st):
				_tube(st, 0.016, -0.68, -0.05, Vector3(0, 0.03, 0), steel)                   # canna
				_tube(st, 0.014, -0.58, -0.08, Vector3(0, -0.005, 0), dark)                  # serbatoio tubolare
				_box(st, Vector3(0.05, 0.07, 0.2), Vector3(0, 0.005, 0.02), dark)            # castello
				_box(st, Vector3(0.052, 0.02, 0.06), Vector3(0, 0.0, 0.0), steel)            # finestra di espulsione
				_box(st, Vector3(0.01, 0.04, 0.06), Vector3(0, -0.05, 0.06), black)          # ponticello
				_box(st, Vector3(0.045, 0.09, 0.14), Vector3(0, -0.05, 0.16), wood)          # impugnatura
				_box(st, Vector3(0.05, 0.08, 0.2), Vector3(0, -0.03, 0.3), wood)             # calcio
				_box(st, Vector3(0.052, 0.09, 0.02), Vector3(0, -0.035, 0.41), black)        # calciolo
				_box(st, Vector3(0.008, 0.012, 0.01), Vector3(0, 0.052, -0.66), Color("#d8d0b0")))   # mirino a perla
			_part(root, "pompa", func(st):
				_box(st, Vector3(0.06, 0.05, 0.17), Vector3(0, -0.01, -0.36), wood)
				for k in 6:
					_box(st, Vector3(0.062, 0.052, 0.006), Vector3(0, -0.01, -0.3 - k * 0.022), wood.darkened(0.25))
				_box(st, Vector3(0.07, 0.06, 0.1), Vector3(0, -0.05, -0.36), skin))     # mano sinistra sulla pompa
			_part(root, "mani", func(st):
				_box(st, Vector3(0.07, 0.075, 0.1), Vector3(0, -0.07, 0.15), skin)
				_box(st, Vector3(0.09, 0.09, 0.22), Vector3(0.0, -0.1, 0.3), sleeve))
		"mitra":
			_part(root, "mitra", func(st):
				_box(st, Vector3(0.055, 0.07, 0.3), Vector3(0, 0.0, -0.1), dark)             # castello
				_box(st, Vector3(0.05, 0.02, 0.28), Vector3(0, 0.044, -0.1), black)          # slitta
				_box(st, Vector3(0.03, 0.03, 0.03), Vector3(0, 0.068, 0.0), black)           # diottra
				_box(st, Vector3(0.012, 0.03, 0.012), Vector3(0, 0.068, -0.23), black)       # mirino
				_tube(st, 0.012, -0.42, -0.24, Vector3(0, 0.005, 0), steel)                  # canna
				_tube(st, 0.02, -0.47, -0.42, Vector3(0, 0.005, 0), black)                   # spegnifiamma
				_box(st, Vector3(0.03, 0.15, 0.045), Vector3(0, -0.11, -0.13), black)        # caricatore
				_box(st, Vector3(0.032, 0.03, 0.05), Vector3(0, -0.19, -0.14), black)
				_box(st, Vector3(0.04, 0.1, 0.05), Vector3(0, -0.08, 0.02), grip)            # impugnatura
				_box(st, Vector3(0.035, 0.08, 0.04), Vector3(0, -0.07, -0.25), grip)         # impugnatura anteriore
				_box(st, Vector3(0.012, 0.03, 0.2), Vector3(0.0, -0.01, 0.15), steel)        # calcio a filo
				_box(st, Vector3(0.04, 0.08, 0.02), Vector3(0, -0.04, 0.25), black))
			_part(root, "otturatore", func(st):
				_box(st, Vector3(0.02, 0.016, 0.03), Vector3(0.033, 0.01, -0.05), steel))
			_part(root, "mani", func(st):
				_box(st, Vector3(0.07, 0.075, 0.1), Vector3(0, -0.1, 0.05), skin)
				_box(st, Vector3(0.065, 0.07, 0.09), Vector3(0, -0.1, -0.25), skin)
				_box(st, Vector3(0.09, 0.09, 0.22), Vector3(0.0, -0.13, 0.2), sleeve))
	return root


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
			pass
	var mi := MeshInstance3D.new()
	mi.mesh = st.commit()
	var m := StandardMaterial3D.new()
	m.vertex_color_use_as_albedo = true
	m.emission_enabled = true
	m.emission = Color(0.25, 0.22, 0.15)
	m.cull_mode = BaseMaterial3D.CULL_DISABLED
	mi.material_override = m
	if kind in DEFS:
		var gun := viewmodel(kind)
		gun.get_node("mani").free()
		gun.scale = Vector3.ONE * 1.6
		gun.rotation.y = PI * 0.5
		gun.position.y = 0.42
		mi.add_child(gun)
	return mi
