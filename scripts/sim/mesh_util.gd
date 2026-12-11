class_name MeshUtil
extends RefCounted
## Generazione di mesh low-poly per tornio (superfici di rivoluzione), con UV:
## u gira attorno all'asse Y (0.5 = davanti, +Z), v va dall'alto (0) al basso (1).


## profile: punti Vector2(raggio, y) dal basso verso l'alto.
## a0..a1: arco coperto (−PI..PI = giro completo; il retro è a ±PI).
static func lathe(profile: Array, sides: int = 8, sx: float = 1.0, sz: float = 1.0, a0: float = -PI, a1: float = PI, wobble: float = 0.0, uv_y0: float = NAN, uv_y1: float = NAN) -> ArrayMesh:
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	var rings := profile.size()
	# uv_y0/uv_y1: per un pezzo di un tornio più grande, la texture resta allineata
	var y0: float = profile[0].y if is_nan(uv_y0) else uv_y0
	var y1: float = profile[rings - 1].y if is_nan(uv_y1) else uv_y1
	var span := maxf(y1 - y0, 0.0001)
	var rng := RandomNumberGenerator.new()
	rng.seed = 6161
	var grid: Array = []
	for r in rings:
		var row: Array = []
		var p: Vector2 = profile[r]
		for i in sides + 1:
			var t := float(i) / sides
			var a := a0 + (a1 - a0) * t
			var rad := p.x * (1.0 + (rng.randf_range(-wobble, wobble) if i < sides else 0.0))
			var pos := Vector3(sin(a) * rad * sx, p.y, cos(a) * rad * sz)
			var u := (a + PI) / TAU
			var v := 1.0 - (p.y - y0) / span
			row.append([pos, Vector2(u, v)])
		grid.append(row)
	for r in rings - 1:
		for i in sides:
			var a: Array = grid[r][i]
			var b: Array = grid[r][i + 1]
			var c: Array = grid[r + 1][i + 1]
			var d: Array = grid[r + 1][i]
			for q in [a, b, c, a, c, d]:
				st.set_uv(q[1])
				st.add_vertex(q[0])
	st.index()
	st.generate_normals()
	return st.commit()


static func box(size: Vector3) -> BoxMesh:
	var b := BoxMesh.new()
	b.size = size
	return b
