extends SceneTree
## Calcola la mesh di navigazione del magazzino (per nemici e civili del sogno):
##   godot --headless --path . -s tools/naviga_magazzino.gd

const OUT := "res://assets/sogno/magazzino_nav.res"


var map: Node3D
var _frames := 0


func _initialize() -> void:
	map = load("res://assets/sogno/magazzino.scn").instantiate()
	root.add_child(map)
	# scaffali e carrelli sono costruiti dal sogno: qui servono solo come ostacoli
	var body := StaticBody3D.new()
	map.add_child(body)
	var list: Array = []
	for mk in map.get_node("Scaffali").get_children():
		list.append([mk.transform, mk.get_meta("aabb")])
	Supermercato.build(map, list, false, false)   # casse, frigo, bancali: ostacoli fissi
	for group in ["Scaffali", "Carrelli"]:
		for mk in map.get_node(group).get_children():
			var a: AABB = mk.get_meta("aabb", AABB(Vector3(-0.4, -0.25, -0.4), Vector3(0.8, 0.5, 0.8)))
			var cs := CollisionShape3D.new()
			var bs := BoxShape3D.new()
			bs.size = a.size
			cs.shape = bs
			cs.transform = mk.transform * Transform3D(Basis(), a.get_center())
			body.add_child(cs)


func _process(_delta: float) -> bool:
	_frames += 1
	if _frames < 2:
		return false
	_bake()
	return true


func _bake() -> void:
	var nm := NavigationMesh.new()
	nm.agent_radius = 0.5
	nm.agent_height = 1.8
	nm.agent_max_climb = 0.4
	nm.agent_max_slope = 40.0
	nm.cell_size = 0.25
	nm.cell_height = 0.2
	nm.region_min_size = 6.0
	nm.geometry_parsed_geometry_type = NavigationMesh.PARSED_GEOMETRY_STATIC_COLLIDERS
	var f: AABB = map.get_meta("recinto")
	nm.filter_baking_aabb = AABB(Vector3(f.position.x, -3.0, f.position.z), Vector3(f.size.x, 6.0, f.size.z))
	var src := NavigationMeshSourceGeometryData3D.new()
	NavigationServer3D.parse_source_geometry_data(nm, src, map)
	var t0 := Time.get_ticks_msec()
	NavigationServer3D.bake_from_source_geometry_data(nm, src)
	var err := ResourceSaver.save(nm, OUT, ResourceSaver.FLAG_COMPRESS)
	print("navigazione: %d poligoni, %d vertici, %d ms, salvata: %s" % [nm.get_polygon_count(), nm.get_vertices().size(), Time.get_ticks_msec() - t0, err == OK])
