extends SceneTree
## Checks the real terrain mesh buffers, not a separate palette swatch.
const World := preload("res://scripts/open_world.gd")

var _failures := 0

func _initialize() -> void:
	call_deferred("_run")

func _expect(ok: bool, label: String) -> void:
	if not ok:
		_failures += 1
		printerr("BLISTERED SEA ALLUVIUM FAIL: ",label)

func _observe(colors: PackedColorArray, stats: PackedFloat32Array) -> void:
	for c: Color in colors:
		if c.b-c.r>.010 and c.g>c.r:
			stats[0] += 1.0
		if c.r-c.b>.17 and c.g-c.b>.075:
			stats[1] += 1.0
		stats[2] = minf(stats[2],c.b-c.r)
		stats[3] = maxf(stats[3],c.b-c.r)

func _run() -> void:
	var world := World.new()
	world.expansion_mode = int("--standard" not in OS.get_cmdline_user_args())
	root.add_child(world)
	var west := Vector2(1450,7270)
	var south := Vector2(2175,7868)
	var names: Array[Vector2] = [west, south, Vector2(1510,7380), Vector2(2050,8030)]
	var seen := {}
	var fine_stats := PackedFloat32Array([0.0, 0.0, INF, -INF])
	var coarse_stats := PackedFloat32Array([0.0, 0.0, INF, -INF])
	var geometry := HashingContext.new()
	geometry.start(HashingContext.HASH_SHA256)
	var controls := HashingContext.new()
	controls.start(HashingContext.HASH_SHA256)
	for at: Vector2 in names:
		var key: Vector2i = world._cell(at)
		if seen.has(key):
			continue
		seen[key] = true
		world._ensure_chunk(key)
		var holder: Node3D = world.chunks[key]
		var terrain := holder.get_node("Terrain") as MeshInstance3D
		var data: Array = terrain.mesh.surface_get_arrays(0)
		_expect(terrain.material_override == world._terrain_mat,"alluvial tint stays on the shared gameplay terrain")
		_observe(data[Mesh.ARRAY_COLOR],fine_stats)
		for i: int in [Mesh.ARRAY_VERTEX,Mesh.ARRAY_INDEX,Mesh.ARRAY_TEX_UV2]:
			geometry.update(var_to_bytes(data[i]))
		for c: Color in data[Mesh.ARRAY_COLOR]:
			geometry.update(var_to_bytes(c.a))

		var coarse: Array = world._bake_coarse_cell(key,world._origin(key),0,{})[1]
		_observe(coarse[Mesh.ARRAY_COLOR],coarse_stats)
		for i: int in [Mesh.ARRAY_VERTEX,Mesh.ARRAY_INDEX]:
			geometry.update(var_to_bytes(coarse[i]))
		for c: Color in coarse[Mesh.ARRAY_COLOR]:
			geometry.update(var_to_bytes(c.a))
	world._set_collision(world._cell(west),true)
	await physics_frame
	var height: float = world._rendered_height(west)
	var foot: Vector3 = world._world(west,height)
	var result: Dictionary = world.get_world_3d().direct_space_state.intersect_ray(
		PhysicsRayQueryParameters3D.create(foot+Vector3.UP,foot-Vector3.UP,1))
	_expect(result.get("collider")==world.colliders.get(world._cell(west)) and result.has("position")
		and absf(float(result.get("position",Vector3.INF).y)-height)<.01,
		"real collision stays on the traversable terrain")
	geometry.update(var_to_bytes(result.get("position",Vector3.INF)))
	for at: Vector2 in [Vector2(-1640,7710),Vector2(1960,7300),Vector2(3310,7950)]:
		var outside_key: Vector2i = world._cell(at)
		var h: float = world._height_sample(at,outside_key)
		controls.update(var_to_bytes(world._ground_color(at,h,outside_key)))
	var geometry_hash := geometry.finish().hex_encode()
	var control_hash := controls.finish().hex_encode()
	print("BLISTERED SEA MESH WITNESS: tiles=",seen.size()," fine=",fine_stats,
		" horizon=",coarse_stats," geometry=",geometry_hash," controls=",control_hash)
	_expect(seen.size()==4,"all four traversable witness cells loaded")
	_expect(fine_stats[0]>20 and fine_stats[1]>20,"both cool runoff and warm fan tint visible in gameplay mesh")
	_expect(coarse_stats[0]>2 and coarse_stats[1]>2,"both minerals survive distant terrain LOD")
	if _failures==0:
		print("CRACKSHOT BLISTERED SEA ALLUVIUM PASS")
	await process_frame
	world.free()
	quit(0 if _failures==0 else 1)
