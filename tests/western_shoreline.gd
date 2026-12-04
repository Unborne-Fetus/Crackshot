extends SceneTree
const World := preload("res://scripts/open_world.gd")
const Coast := 505.0
var failures := 0

func _initialize() -> void:
	call_deferred("_run")

func expect(ok: bool, label: String) -> void:
	if not ok:
		failures += 1
		printerr("CRACKSHOT WESTERN SHORELINE FAIL: ",label)

func _run() -> void:
	var w := World.new()
	root.add_child(w)
	var edge := -World.HALF
	var inland := Vector2(edge+170.0,Coast)
	var shallows := Vector2(edge+93.0,Coast)
	var deep := Vector2(edge+30.0,Coast)
	var outside := Vector2(edge-.03,Coast)
	var old_report := w._map(Vector3(-5088.35,4.88,-696.67))
	var ocean := w.get_node_or_null("WesternOffshoreWater") as MeshInstance3D
	expect(ocean!=null and ocean.find_child("*",true,false)==null,
		"outer strip remains decorative with no collision")
	if ocean!=null:
		var offshore := ocean.material_override as ShaderMaterial
		expect(offshore!=null and offshore!=w._water_mat
			and offshore.shader==preload("res://shaders/basin_offshore_water.gdshader"),
			"only the decorative ocean uses the horizon plane shader")
		expect(w._water_mat.shader==preload("res://shaders/basin_water.gdshader"),
			"playable water keeps its dedicated inland surface material")
	if ocean!=null:
		var span := ocean.mesh as PlaneMesh
		expect(is_equal_approx(ocean.position.x+span.size.x*.5,edge) and is_equal_approx(ocean.position.y,World.WATER_LEVEL),
			"inner wet tiles and the horizon share a continuous surface")
	expect(not w.contains_position(w._world(outside)) and w.contains_position(w._world(deep)),
		"the original playable dimensions and outside check remain intact")
	expect(w._west_shelf_depth(inland)==0.0 and w._west_shelf_depth(shallows)>0.0
		and w._west_shelf_depth(deep)>w._west_shelf_depth(shallows)+15.0,
		"dry terrain transitions into shallow water and then a deep shelf")
	expect(w._west_shelf_depth(Vector2(edge+1.0,1600.0))==0.0,"terrain change is confined to the marked northwestern coast")
	w.update_view(w._world(deep,w.height_at(deep)),false)
	await physics_frame
	var tile: Node3D = w.chunks.get(w._cell(old_report))
	expect(tile!=null and tile.get_node_or_null("WaterSurface")!=null,
		"the actual marked edge streams visible water before the collision fail-safe")
	var bottom := w._rendered_height(deep)
	expect(bottom<World.WATER_LEVEL-7.0 and w.motorcycle_deep_water_at(w._world(deep,bottom)),
		"existing deep-water cutoff stops the bike before the world edge")
	expect(w.height_at(shallows)>bottom+4.0,"seafloor slopes gently away rather than dropping into a void")
	var routes := 0
	for key: Vector2i in w._roads:
		if key.x>1 or key.y>12:
			continue
		for row: Array in w._roads[key]:
			for t in [0.0,.25,.5,.75,1.0]:
				routes += int(w._west_shelf_depth(Vector2(row[0]).lerp(row[1],t))>0.0)
	expect(routes==0,"local shoreline does not flood an authored road")
	if failures==0:
		print("CRACKSHOT WESTERN SHORELINE PASS: curved coast, visible outside ocean, existing depth guard and unchanged bounds")
	quit(int(failures>0))
