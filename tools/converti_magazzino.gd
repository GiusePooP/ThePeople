extends SceneTree
## Converte la mappa del magazzino (FBX esportato da Unreal) in una scena leggera
## per il sogno FPS:
##   godot --headless --path . -s tools/converti_magazzino.gd -- <file.fbx>
## - via cielo, carrelli (300k triangoli l'uno) e landscape (8M): il terreno viene
##   ricostruito a bassa risoluzione, i carrelli rifatti low-poly
## - le mesh UCX_ di Unreal diventano collisioni convesse
## - le mesh pesanti vengono semplificate, poi tutto è unito per materiale

const OUT := "res://assets/sogno/magazzino.scn"
const MAX_TRIS := 400           # sopra questa soglia una superficie viene semplificata
const TERRAIN_CELL := 4.0

var _lod_cache: Dictionary = {}   # mesh -> ArrayMesh semplificata


func _init() -> void:
	var args := OS.get_cmdline_user_args()
	var path: String = args[0] if args.size() > 0 else "/mnt/user-data/uploads/Content/tutto.fbx"
	var doc := FBXDocument.new()
	var st := FBXState.new()
	if doc.append_from_file(path, st) != OK:
		push_error("non riesco a leggere " + path)
		quit(1)
		return
	var src: Node3D = doc.generate_scene(st)
	var by_mat: Dictionary = {}          # nome materiale -> SurfaceTool
	var shapes: Array = []               # [Transform3D, PackedVector3Array]
	var carts: Array = []                # [Transform3D, AABB locale]
	var shelves: Array = []              # [Transform3D, AABB locale]
	var roofs: Dictionary = {}           # falda -> ArrayMesh (coordinate del mondo)
	var land_pts: Array = []             # PackedVector3Array
	var fence := AABB()
	var fence_first := true
	var n_in := 0
	var with_ucx := {}
	for node in src.find_children("UCX_*", "MeshInstance3D", true, false):
		with_ucx[_base(String(node.name).substr(4))] = true
	var trimesh: Array = []              # facce di chi non ha collisioni UCX
	for node in src.find_children("*", "MeshInstance3D", true, false):
		var mi: MeshInstance3D = node
		if mi.mesh == null:
			continue
		var xf := _world(mi, src)
		var nm := String(mi.name)
		n_in += 1
		if nm.contains("SkySphere") or nm.contains("SkyDome"):
			continue
		if nm.begins_with("UCX_"):
			# le UCX di questa mappa sono involucri convessi di oggetti interi
			# (una recinzione a L diventa un blocco pieno): si usano le superfici vere
			continue
		if nm.begins_with("LandscapeStreamingProxy"):
			for s in mi.mesh.get_surface_count():
				var v: PackedVector3Array = mi.mesh.surface_get_arrays(s)[Mesh.ARRAY_VERTEX]
				var w := PackedVector3Array()
				w.resize(v.size())
				for i in v.size():
					w[i] = xf * v[i]
				land_pts.append(w)
			continue
		if nm.begins_with("5_shopping_cart"):
			carts.append([xf, mi.get_aabb()])
			continue
		if nm.begins_with("market_shelf"):
			# 150 componenti separati per scaffale: non si semplifica, si rifà
			shelves.append([xf, mi.get_aabb()])
			continue
		if nm.begins_with("Recinto"):
			var b := xf * mi.get_aabb()
			if fence_first:
				fence = b
				fence_first = false
			else:
				fence = fence.merge(b)
		# le insegne hanno le lettere in geometria: semplificarle le cancella
		var mesh: Mesh = mi.mesh if nm.begins_with("Insegna") else _simplified(mi.mesh)
		if nm.begins_with("TettoHK"):
			# le due falde del tetto restano separate: nel sogno si aprono a portellone
			var am := ArrayMesh.new()
			for s in mesh.get_surface_count():
				var t := SurfaceTool.new()
				t.begin(Mesh.PRIMITIVE_TRIANGLES)
				t.append_from(mesh, s, xf)
				t.commit(am)
				var mat := mesh.surface_get_material(s)
				am.surface_set_name(am.get_surface_count() - 1, mat.resource_name if mat else "senza_nome")
			roofs[nm] = am
			continue
		if true:
			var faces := mesh.get_faces()
			var wf := PackedVector3Array()
			wf.resize(faces.size())
			for i in faces.size():
				wf[i] = xf * faces[i]
			trimesh.append(wf)
		for s in mesh.get_surface_count():
			var mat := mesh.surface_get_material(s)
			var mname: String = mat.resource_name if mat else "senza_nome"
			if mname == "":
				mname = "senza_nome"
			if not by_mat.has(mname):
				var t := SurfaceTool.new()
				t.begin(Mesh.PRIMITIVE_TRIANGLES)
				by_mat[mname] = t
			(by_mat[mname] as SurfaceTool).append_from(mesh, s, xf)
	# scena di uscita
	var root := Node3D.new()
	root.name = "Magazzino"
	var tris := 0
	for mname in by_mat:
		var t: SurfaceTool = by_mat[mname]
		var am := t.commit()
		if am.get_surface_count() == 0:
			continue
		am.surface_set_name(0, mname)
		tris += int(am.surface_get_array_index_len(0) / 3.0) if am.surface_get_array_index_len(0) > 0 else am.surface_get_array_len(0) / 3
		var out := MeshInstance3D.new()
		out.name = "M_" + mname.validate_node_name()
		out.mesh = am
		root.add_child(out)
		out.owner = root
	var roof_root := Node3D.new()
	roof_root.name = "Tetto"
	root.add_child(roof_root)
	roof_root.owner = root
	for k in roofs:
		var rm := MeshInstance3D.new()
		rm.name = k
		rm.mesh = roofs[k]
		roof_root.add_child(rm)
		rm.owner = root
	# collisioni
	var body := StaticBody3D.new()
	body.name = "Collisioni"
	root.add_child(body)
	body.owner = root
	for sh in shapes:
		var cs := CollisionShape3D.new()
		var conv := ConvexPolygonShape3D.new()
		var pts := PackedVector3Array()
		for p in sh[1]:
			pts.append(p)
		conv.points = pts
		cs.shape = conv
		cs.transform = sh[0]
		body.add_child(cs)
		cs.owner = root
	if not trimesh.is_empty():
		var all := PackedVector3Array()
		for f in trimesh:
			all.append_array(f)
		var cs2 := CollisionShape3D.new()
		cs2.name = "Superfici"
		var con := ConcavePolygonShape3D.new()
		con.backface_collision = true
		con.set_faces(all)
		cs2.shape = con
		body.add_child(cs2)
		cs2.owner = root
	# carrelli: segnaposto (il modello low-poly lo costruisce la scena del sogno)
	var cart_root := Node3D.new()
	cart_root.name = "Carrelli"
	root.add_child(cart_root)
	cart_root.owner = root
	for i in carts.size():
		var mk := Marker3D.new()
		mk.name = "Carrello%d" % i
		mk.transform = carts[i][0]
		mk.set_meta("aabb", carts[i][1])
		cart_root.add_child(mk)
		mk.owner = root
	var sh_root := Node3D.new()
	sh_root.name = "Scaffali"
	root.add_child(sh_root)
	sh_root.owner = root
	for i in shelves.size():
		var mk := Marker3D.new()
		mk.name = "Scaffale%d" % i
		mk.transform = shelves[i][0]
		mk.set_meta("aabb", shelves[i][1])
		sh_root.add_child(mk)
		mk.owner = root
	# terreno a bassa risoluzione
	var terr := _terrain(land_pts, fence)
	if terr:
		root.add_child(terr)
		terr.owner = root
		for c in terr.get_children():
			c.owner = root
			for c2 in c.get_children():
				c2.owner = root
		tris += terr.mesh.get_faces().size() / 3
	root.set_meta("recinto", fence)
	var ps := PackedScene.new()
	ps.pack(root)
	DirAccess.make_dir_recursive_absolute(ProjectSettings.globalize_path("res://assets/sogno"))
	var err := ResourceSaver.save(ps, OUT, ResourceSaver.FLAG_COMPRESS)
	print("mesh lette: %d · materiali: %d · triangoli: %d · collisioni: %d · carrelli: %d · scaffali: %d · recinto: %s · salvato: %s" % [n_in, by_mat.size(), tris, shapes.size(), carts.size(), shelves.size(), fence, err == OK])
	quit()


## Nome dell'oggetto senza il numero finale (ColonneHK18 -> ColonneHK, UCX_ColonneHK_03 -> ColonneHK).
func _base(n: String) -> String:
	var r := n
	while r.length() > 0 and (r[-1] in "0123456789_."):
		r = r.substr(0, r.length() - 1)
	return r


## Trasformazione rispetto alla radice (la scena non è nell'albero: si sale a mano).
func _world(n: Node3D, top: Node3D) -> Transform3D:
	var xf := n.transform
	var p := n.get_parent()
	while p and p != top and p is Node3D:
		xf = (p as Node3D).transform * xf
		p = p.get_parent()
	return xf


func _simplified(mesh: Mesh) -> Mesh:
	if _lod_cache.has(mesh):
		return _lod_cache[mesh]
	var out := ArrayMesh.new()
	for s in mesh.get_surface_count():
		var arrays: Array = mesh.surface_get_arrays(s)
		var idx: PackedInt32Array = arrays[Mesh.ARRAY_INDEX] if arrays[Mesh.ARRAY_INDEX] else PackedInt32Array()
		var n_tris: int = (idx.size() if idx.size() > 0 else arrays[Mesh.ARRAY_VERTEX].size()) / 3
		var clean := []
		clean.resize(Mesh.ARRAY_MAX)
		clean[Mesh.ARRAY_VERTEX] = arrays[Mesh.ARRAY_VERTEX]
		clean[Mesh.ARRAY_NORMAL] = arrays[Mesh.ARRAY_NORMAL]
		clean[Mesh.ARRAY_TEX_UV] = arrays[Mesh.ARRAY_TEX_UV]
		clean[Mesh.ARRAY_INDEX] = arrays[Mesh.ARRAY_INDEX]
		if n_tris > MAX_TRIS:
			# le texture del sogno sono in coordinate del mondo: UV e normali non
			# servono, e senza le loro cuciture la semplificazione funziona molto meglio
			var bare := []
			bare.resize(Mesh.ARRAY_MAX)
			bare[Mesh.ARRAY_VERTEX] = arrays[Mesh.ARRAY_VERTEX]
			bare[Mesh.ARRAY_INDEX] = arrays[Mesh.ARRAY_INDEX]
			var t := SurfaceTool.new()
			t.create_from_arrays(bare)
			t.index()
			var target := maxi(MAX_TRIS / 2, int(n_tris * 0.2))
			target = mini(target, 3000) * 3
			var lod := t.generate_lod(180.0, target)
			var a2: Array = t.commit_to_arrays()
			if lod.size() >= 3:
				a2[Mesh.ARRAY_INDEX] = lod
			var t2 := SurfaceTool.new()
			t2.create_from_arrays(a2)
			t2.deindex()
			t2.generate_normals()
			clean = t2.commit_to_arrays()
		out.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, clean)
		out.surface_set_material(out.get_surface_count() - 1, mesh.surface_get_material(s))
	_lod_cache[mesh] = out
	return out


## Il landscape di Unreal (milioni di triangoli) diventa una griglia di celle da 3 m.
func _terrain(sets: Array, area: AABB) -> MeshInstance3D:
	if sets.is_empty():
		return null
	# solo intorno alla zona recintata (+60 m): oltre c'è un piano semplice
	var mn := Vector2(area.position.x - 60.0, area.position.z - 60.0)
	var mx := Vector2(area.end.x + 60.0, area.end.z + 60.0)
	var nx := int(ceil((mx.x - mn.x) / TERRAIN_CELL)) + 1
	var nz := int(ceil((mx.y - mn.y) / TERRAIN_CELL)) + 1
	var hsum := PackedFloat32Array()
	var hcnt := PackedInt32Array()
	hsum.resize(nx * nz)
	hcnt.resize(nx * nz)
	for v in sets:
		for p in v:
			var ix := int(round((p.x - mn.x) / TERRAIN_CELL))
			var iz := int(round((p.z - mn.y) / TERRAIN_CELL))
			if ix < 0 or iz < 0 or ix >= nx or iz >= nz:
				continue
			var k := iz * nx + ix
			hsum[k] += p.y
			hcnt[k] += 1
	var h := PackedFloat32Array()
	h.resize(nx * nz)
	var avg := 0.0
	var na := 0
	for k in h.size():
		if hcnt[k] > 0:
			h[k] = hsum[k] / hcnt[k]
			avg += h[k]
			na += 1
	avg /= maxi(na, 1)
	for k in h.size():
		if hcnt[k] == 0:
			h[k] = avg
	var t := SurfaceTool.new()
	t.begin(Mesh.PRIMITIVE_TRIANGLES)
	for iz in nz - 1:
		for ix in nx - 1:
			var p00 := Vector3(mn.x + ix * TERRAIN_CELL, h[iz * nx + ix], mn.y + iz * TERRAIN_CELL)
			var p10 := Vector3(p00.x + TERRAIN_CELL, h[iz * nx + ix + 1], p00.z)
			var p01 := Vector3(p00.x, h[(iz + 1) * nx + ix], p00.z + TERRAIN_CELL)
			var p11 := Vector3(p00.x + TERRAIN_CELL, h[(iz + 1) * nx + ix + 1], p00.z + TERRAIN_CELL)
			for p in [p00, p10, p11, p00, p11, p01]:
				t.set_uv(Vector2(p.x, p.z) * 0.25)
				t.add_vertex(p)
	t.generate_normals()
	var am := t.commit()
	am.surface_set_name(0, "terreno")
	var mi := MeshInstance3D.new()
	mi.name = "Terreno"
	mi.mesh = am
	var sb := StaticBody3D.new()
	sb.name = "TerrenoCollisione"
	var cs := CollisionShape3D.new()
	var sh := ConcavePolygonShape3D.new()
	sh.set_faces(am.get_faces())
	cs.shape = sh
	sb.add_child(cs)
	mi.add_child(sb)
	return mi
