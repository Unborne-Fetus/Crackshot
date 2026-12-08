extends SceneTree
const World := preload("res://scripts/open_world.gd")
const ORIGIN_AT := Vector3(1266.24,2.78,-5942.50)
var failures := 0

class TracedWorld extends World:
	var stage_horizon := true
	var baking_after_reveal := false
	var staged_cells := 0
	var reveal_bakes := 0
	var staging_by_frame: Dictionary[int,Vector2i] = {}
	func _prepare_atlas_horizon(center: Vector2i, keep_going: Callable) -> bool:
		return await super(center,keep_going) if stage_horizon else keep_going.call()
	func _bake_coarse_cell(tile: Vector2i, start: Vector2, mask: int, bake_cache: Dictionary) -> Array:
		var begun := Time.get_ticks_usec()
		var result := super(tile,start,mask,bake_cache)
		if bake_cache.has(COARSE_ATLAS_OWNERSHIP):
			staged_cells += 1
			var frame := Engine.get_process_frames()
			staging_by_frame[frame] = staging_by_frame.get(frame,Vector2i.ZERO)+Vector2i(1,Time.get_ticks_usec()-begun)
		if baking_after_reveal:
			reveal_bakes += 1
		return result

func _initialize() -> void:
	call_deferred("_run")

func check(ok: bool, label: String) -> void:
	if not ok:
		failures+=1
		printerr("CRACKSHOT ATLAS TERRAIN HANDOFF FAIL: ",label)

func _fixture() -> TracedWorld:
	var world := TracedWorld.new()
	world.expansion_mode = 1
	world._frontier_patrol_seed = 117
	root.add_child(world)
	world.set_graphics_horizon(World.WINDOWS_COARSE_RADIUS)
	world.update_view(ORIGIN_AT,false,true)
	var center: Vector2i = world._cell(world._map(ORIGIN_AT))
	var group: Vector2i = world._coarse_key(center)
	# Both old batches survive at the original maximum horizon distance
	# when the destination is equipped; their near cutouts must stay filled.
	for y in range(-World.VIEW_RADIUS,World.VIEW_RADIUS+1):
		for x in range(-World.VIEW_RADIUS,World.VIEW_RADIUS+1):
			world._ensure_chunk(center+Vector2i(x,y))
	world._build_coarse(group)
	world._build_coarse(group+Vector2i.LEFT)
	return world

func _destination(world: TracedWorld) -> Vector3:
	var p: Vector2 = world.site_map(0)+Vector2(0,-93)
	return world._world(p,world._rendered_height(p)+.08)

func _surfaces(world: TracedWorld) -> Dictionary:
	var result := {}
	for key: Vector2i in world._coarse:
		var node: MeshInstance3D = world._coarse[key]
		var road := node.get_node_or_null("HorizonRoadways") as MeshInstance3D
		result[key] = [node.mesh.surface_get_arrays(0) if node.mesh!=null else [],
			road.mesh.surface_get_arrays(0) if road!=null else []]
	return result

func _run() -> void:
	var exact: Dictionary = {}
	var ordered := PackedInt32Array()
	var timings := PackedInt32Array()
	for warm in [false,true]:
		var world := _fixture()
		world.stage_horizon = warm
		var dest := _destination(world)
		var origin_surfaces := _surfaces(world)
		var unique := world._focus
		var ready := await world.prepare_travel_ground(dest,func() -> bool: return true,true)
		check(ready and _surfaces(world)==origin_surfaces and world._focus==unique,
			"atlas prewarm does not publish new geometry or move the origin view")
		var target := world._cell(world._map(dest))
		for dy in range(-World.WALK_RADIUS,World.WALK_RADIUS+1):
			for dx in range(-World.WALK_RADIUS,World.WALK_RADIUS+1):
				check(world.colliders.has(target+Vector2i(dx,dy)),
					"destination ring still owns complete physical footing before reveal")
		if warm:
			check(world.staged_cells>0 and world._coarse_alternate.size()<=World.COARSE_ALTERNATE_CAP
				and world._coarse_alternate_bytes<=World.COARSE_ALTERNATE_BYTES,
				"covered staging warms real variants within the existing caps")
			var peak_us := 0
			for elapsed: Vector2i in world.staging_by_frame.values():
				check(elapsed.x<=World.COARSE_BAKE_CELLS_PER_STEP,"one rendered frame never exceeds the existing coarse cell count")
				peak_us = maxi(peak_us,elapsed.y)
			for cells: Dictionary in world._coarse_cell_cache.values():
				check(cells.size()<=World.COARSE_GROUP_SIZE*World.COARSE_GROUP_SIZE,"retained group never adds a second cell bank")
			print("ATLAS COVERED HORIZON: %d cells, %d slices, peak cell bake total %d us" % [
				world.staged_cells,world.staging_by_frame.size(),peak_us])
		world.baking_after_reveal = true
		var begin := Time.get_ticks_usec()
		world.update_view(dest,false,true)
		timings.append(Time.get_ticks_usec()-begin)
		ordered.append(world.reveal_bakes)
		var final := _surfaces(world)
		if warm:
			check(not exact.is_empty() and final==exact and ordered[1]<ordered[0],
				"identical horizon meshes with fewer synchronous cell bakes")
		else:
			exact = final
		world.free()
		await process_frame
	var cancelled := _fixture()
	var before := _surfaces(cancelled)
	var valid := await cancelled.prepare_travel_ground(_destination(cancelled),func() -> bool: return cancelled.staged_cells==0,true)
	check(not valid and cancelled.staged_cells>0 and _surfaces(cancelled)==before,
		"cancelling during covered horizon baking leaves the origin meshes displayed")
	cancelled.free()
	print("ATLAS TERRAIN HANDOFF: synchronous cell bakes %d -> %d; reveal %d -> %d us" % [ordered[0],ordered[1],timings[0],timings[1]])
	if failures==0:
		print("CRACKSHOT ATLAS TERRAIN HANDOFF PASS: identical meshes, bounded staging, solid destination, cancellable")
	quit(int(failures>0))
