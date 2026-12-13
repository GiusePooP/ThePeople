class_name Miniatura
extends RefCounted
## Il plastico di un lotto per l'isola del quartiere: ricostruisce dal salvataggio
## quello che c'è davvero (terreni, pavimenti, muri con porte e finestre, i piani di
## sopra, il tetto e tutti gli oggetti) in coordinate del lotto (0..24 × 0..20).
## Per non pesare, tutto finisce in poche mesh: una superficie per colore.

const SIZE := Lot.SIZE


static func build(data: Dictionary, lived: bool) -> Node3D:
	var root := Node3D.new()
	var surfaces := {}         # chiave colore -> SurfaceTool
	var glows := {}            # chiave colore -> true (emissivi)
	var levels := {0: data.get("lot", {})}
	var piani: Dictionary = data.get("piani", {})
	for l in [1, 2]:
		if piani.has(str(l)):
			levels[l] = piani[str(l)]
	var wall_sets := {}
	var floor_sets := {}
	for l in levels:
		var d: Dictionary = levels[l]
		var walls := {}
		for w in d.get("walls", []):
			walls[Vector3i(int(w[0]), int(w[1]), int(w[2]))] = {"type": str(w[3]), "color": int(w[4])}
		var floors := {}
		for fl in d.get("floors", []):
			floors[Vector2i(int(fl[0]), int(fl[1]))] = int(fl[2])
		wall_sets[l] = walls
		floor_sets[l] = floors
		var y0: float = l * Lot.LEVEL_H
		# terreni (solo al piano terra) e pavimenti
		if l == 0:
			for te in d.get("terrain", []):
				var k := int(te[2])
				if k > 0 and k < Catalog.TERRAINS.size():
					_quad(surfaces, Vector2i(int(te[0]), int(te[1])), y0 + 0.02, Catalog.TERRAINS[k].a)
		for c in floors:
			var f: Dictionary = Catalog.FLOORS[clampi(int(floors[c]), 0, Catalog.FLOORS.size() - 1)]
			var col: Color = f.a if (c.x + c.y) % 2 == 0 else f.b
			if l == 0:
				_quad(surfaces, c, y0 + 0.04, col)
			else:
				_box(surfaces, Vector3(c.x + 0.5, y0 - 0.1, c.y + 0.5), Vector3(1.0, 0.2, 1.0), col)
		# muri, porte e finestre
		for e in walls:
			var w: Dictionary = walls[e]
			var col: Color = Catalog.WALL_COLORS[clampi(int(w.color), 0, Catalog.WALL_COLORS.size() - 1)]
			var horiz: bool = e.z == 0
			var mid := Vector3(e.x + 0.5, 0, e.y) if horiz else Vector3(e.x, 0, e.y + 0.5)
			var size := Vector3(1.0 + Lot.WALL_T, 0, Lot.WALL_T) if horiz else Vector3(Lot.WALL_T, 0, 1.0 + Lot.WALL_T)
			match w.type:
				"door":
					_wall_piece(surfaces, mid, size, y0 + 2.1, y0 + Lot.WALL_H, col)
					var dsize := Vector3(0.9, 2.1, Lot.WALL_T * 0.6) if horiz else Vector3(Lot.WALL_T * 0.6, 2.1, 0.9)
					_box(surfaces, mid + Vector3(0, y0 + 1.05, 0), dsize, Color("#7a4e2a"))
				"window":
					_wall_piece(surfaces, mid, size, y0, y0 + 0.9, col)
					_wall_piece(surfaces, mid, size, y0 + 2.0, y0 + Lot.WALL_H, col)
					var gsize := Vector3(1.0, 1.1, Lot.WALL_T * 0.5) if horiz else Vector3(Lot.WALL_T * 0.5, 1.1, 1.0)
					var lit: bool = lived and (e.x * 7 + e.y * 3 + int(l)) % 3 != 0
					var gcol := Color("#ffcf72") if lit else Color("#6f9fc0")
					_box(surfaces, mid + Vector3(0, y0 + 1.45, 0), gsize, gcol)
					if lit:
						glows[_key(gcol)] = true
				_:
					_wall_piece(surfaces, mid, size, y0, y0 + Lot.WALL_H, col)
	# oggetti: le loro parti vere, trasformate al loro posto
	for l in levels:
		var furn: Array = levels[l].get("furniture", [])
		var surface := {}
		for pass_top in [false, true]:
			for f in furn:
				var id := str(f[0])
				if not Catalog.DEFS.has(id):
					continue
				var def: Dictionary = Catalog.DEFS[id]
				if bool(def.get("top", false)) != pass_top:
					continue
				var a := Vector2i(int(f[1]), int(f[2]))
				var r := posmod(int(f[3]), 4)
				var base_y := 0.0
				if pass_top:
					base_y = float(surface.get(a, 0.0))
				elif def.has("surface"):
					for c in Furniture.footprint(id, a, r):
						surface[c] = float(def.surface)
				var s: Vector2i = def.size
				var rs := s if r % 2 == 0 else Vector2i(s.y, s.x)
				var cen := Vector2(a) + Vector2(rs) * 0.5
				var ft := Transform3D(Basis(Vector3.UP, r * PI * 0.5), Vector3(cen.x, l * Lot.LEVEL_H + base_y, cen.y))
				for p in def.get("parts", []):
					if p.get("photo", false) or p.get("canvas", false):
						continue
					var pb := Basis.from_euler(p.get("rot", Vector3.ZERO))
					if p.get("oval", false) and p.shape != "box":
						pb = pb * Basis.from_scale(Vector3(1, 1, float(p.size.z) / maxf(float(p.size.x), 0.001)))
					var pt := Transform3D(pb, p.pos)
					var col: Color = p.color
					var glow: bool = p.get("glow", false) or (p.get("bulb", false) and lived)
					_append(surfaces, Furniture._mesh_for(p), ft * pt, col)
					if glow:
						glows[_key(col)] = true
	# il tetto, come lo costruisce il gioco
	var roof_data: Dictionary = piani.get("tetto", {})
	var pz := Piani.new()
	for k in roof_data:
		pz.roof[k] = roof_data[k]
	for l in [0, 1, 2]:
		if not floor_sets.has(l):
			continue
		var region := _indoor(floor_sets[l], wall_sets[l])
		if floor_sets.has(l + 1):
			for c in floor_sets[l + 1]:
				region.erase(c)
		if region.is_empty():
			continue
		var fake := Lot.new()
		fake.walls = wall_sets[l]
		var mi := MeshInstance3D.new()
		mi.mesh = pz._roof_mesh(region, fake)
		var rm := StandardMaterial3D.new()
		rm.vertex_color_use_as_albedo = true
		rm.cull_mode = BaseMaterial3D.CULL_DISABLED
		rm.roughness = 0.9
		mi.material_override = rm
		mi.position.y = l * Lot.LEVEL_H + Lot.WALL_H
		root.add_child(mi)
		fake.free()
	pz.free()
	# tutto in una mesh, una superficie per colore
	var mesh := ArrayMesh.new()
	for k in surfaces:
		var st: SurfaceTool = surfaces[k]
		st.commit(mesh)
		var m := StandardMaterial3D.new()
		m.albedo_color = Color(k)
		m.roughness = 0.85
		if glows.has(k):
			m.emission_enabled = true
			m.emission = Color(k)
			m.emission_energy_multiplier = 1.8
		mesh.surface_set_material(mesh.get_surface_count() - 1, m)
	var mi2 := MeshInstance3D.new()
	mi2.mesh = mesh
	root.add_child(mi2)
	return root


static func _key(c: Color) -> String:
	return c.to_html(false)


static func _st(surfaces: Dictionary, col: Color) -> SurfaceTool:
	var k := _key(col)
	if not surfaces.has(k):
		var st := SurfaceTool.new()
		st.begin(Mesh.PRIMITIVE_TRIANGLES)
		surfaces[k] = st
	return surfaces[k]


static func _append(surfaces: Dictionary, mesh: Mesh, t: Transform3D, col: Color) -> void:
	# copia nativa della mesh (veloce): una superficie per colore
	_st(surfaces, col).append_from(mesh, 0, t)


static var _unit_box: BoxMesh

static func _box(surfaces: Dictionary, center: Vector3, size: Vector3, col: Color) -> void:
	if _unit_box == null:
		_unit_box = BoxMesh.new()
	_append(surfaces, _unit_box, Transform3D(Basis.from_scale(size), center), col)


static func _wall_piece(surfaces: Dictionary, mid: Vector3, size: Vector3, y0: float, y1: float, col: Color) -> void:
	_box(surfaces, Vector3(mid.x, (y0 + y1) * 0.5, mid.z), Vector3(size.x, y1 - y0, size.z), col)


static func _quad(surfaces: Dictionary, c: Vector2i, y: float, col: Color) -> void:
	_box(surfaces, Vector3(c.x + 0.5, y, c.y + 0.5), Vector3(1.0, 0.02, 1.0), col)


## I pavimenti al chiuso: quelli che dalla strada non si raggiungono senza passare
## da muri, porte o finestre (i terrazzi e i vialetti restano fuori, senza tetto).
static func _indoor(floors: Dictionary, walls: Dictionary) -> Dictionary:
	var outside := {}
	var todo: Array = [Lot.STOP_CELL]
	outside[Lot.STOP_CELL] = true
	while not todo.is_empty():
		var c: Vector2i = todo.pop_back()
		for d in [Vector2i(1, 0), Vector2i(-1, 0), Vector2i(0, 1), Vector2i(0, -1)]:
			var n: Vector2i = c + d
			if n.x < -1 or n.y < -1 or n.x > SIZE.x or n.y > SIZE.y or outside.has(n):
				continue
			if walls.has(Lot.edge_between(c, n)):
				continue
			outside[n] = true
			todo.append(n)
	var region := {}
	for c in floors:
		if not outside.has(c):
			region[c] = true
	return region
