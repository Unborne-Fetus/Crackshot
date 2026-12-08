extends SceneTree

const World := preload("res://scripts/open_world.gd")
var failures := 0

func _initialize() -> void:
	call_deferred("_run")

func _expect(matches: bool, what: String) -> void:
	if not matches:
		failures += 1
		printerr("CRACKSHOT HORIZON STITCH CACHE FAIL: ",what)

func _run() -> void:
	var tested := 0
	var road_triangles := 0
	for profile in [0,1]:
		var world := World.new()
		world.expansion_mode = profile
		root.add_child(world)
		var key := world._cell(World.HUB_MAP+Vector2(134.0,244.0))
		var origin := world._origin(key)
		var step := world._cell_extent(key)/World.COARSE_RESOLUTION
		var start := world._origin(world._coarse_key(key)*World.COARSE_GROUP_SIZE)
		var cache: Dictionary = {}
		for mask in 16:
			var borders := []
			for i in 4:
				borders.append(bool(mask & (1<<i)))
			var layout: Array = World._stitch_layout(borders)
			_expect(is_same(layout,World._stitch_layout(borders)),"the same four edges reuse their bounded topology")
			var surface := SurfaceTool.new()
			surface.begin(Mesh.PRIMITIVE_TRIANGLES)
			var record := []
			# Exercise the same callback as coarse road clipping, without
			# relying on whether this cell contains a particular authored road.
			var count := world._stitch_coarse_cell(surface,origin,start,step,borders,0,cache,
				func(points: PackedVector2Array,levels: Vector3) -> void:
					record.append([points,levels]))
			var mesh := surface.commit_to_arrays()
			var points: PackedVector3Array = mesh[Mesh.ARRAY_VERTEX]
			var normals: PackedVector3Array = mesh[Mesh.ARRAY_NORMAL]
			var indices: PackedInt32Array = mesh[Mesh.ARRAY_INDEX]
			_expect(count==points.size() and points.size()==normals.size() and record.size()*3==indices.size(),
				"same indexed ground vertices and normal count, with one road callback per triangle")
			var border_counts := [0,0,0,0]
			var grid: PackedVector2Array = layout[0]
			for map_point: Vector2 in grid:
				border_counts[0] += int(is_zero_approx(map_point.x))
				border_counts[1] += int(is_equal_approx(map_point.x,float(World.COARSE_RESOLUTION)))
				border_counts[2] += int(is_zero_approx(map_point.y))
				border_counts[3] += int(is_equal_approx(map_point.y,float(World.COARSE_RESOLUTION)))
			for side in 4:
				var edge_count := World.SUBDIVISIONS+1 if borders[side] else World.COARSE_RESOLUTION+1
				_expect(border_counts[side]==edge_count,"no gaps or new vertices at shared or ordinary terrain edges")
			for i in record.size():
				var a := points[indices[i*3]]
				var b := points[indices[i*3+1]]
				var c := points[indices[i*3+2]]
				_expect((b-a).cross(c-a).y<0.0,"each terrain triangle keeps the existing visible winding")
				for corner in 3:
					var vertex := points[indices[i*3+corner]]
					var road_map := Vector2(vertex.x,-vertex.z)+start
					var sampled: Vector2 = record[i][0][corner]
					var level: Vector3 = record[i][1]
					_expect(road_map.distance_to(sampled)<.002 and absf(vertex.y-level[corner])<.0001,
						"road clip receives the same terrain coordinates and heights in the same order")
			tested += 1
			road_triangles += record.size()
		# A cold batch holds only one bounded lattice across budget slices.
		# Drive a real detail handoff partway through, then compare against
		# a fresh sample with the same fine ownership.
		var cold := world._coarse_key(key)+Vector2i(2,0)
		var base_cell := cold*World.COARSE_GROUP_SIZE
		var probe := base_cell+Vector2i.ONE
		var cold_origin := world._origin(base_cell)
		_expect(not world._prepare_coarse(cold) and world._coarse_bake_group==cold and
			bool(world._coarse_bake_samples.get(World.COARSE_ISOLATED_GROUP,false)) and
			world._coarse_bake_samples.size()>1 and world._coarse_bake_samples.size()<=World.COARSE_BAKE_SAMPLE_CAP,
			"a cold horizon has one bounded reusable scratch lattice and is not published before the bake finishes")
		var neighbor_tile := base_cell
		world._ensure_chunk(neighbor_tile)
		_expect(world._coarse_bake_samples.is_empty(),"fine ownership invalidates the partially prepared horizon lattice")
		var complete := false
		for _i in World.COARSE_GROUP_SIZE*World.COARSE_GROUP_SIZE:
			complete = world._prepare_coarse(cold)
			if complete:
				break
		_expect(complete and world._coarse_bake_samples.is_empty(),
			"completed horizon preparation releases its scratch lattice")
		world._coarse_pending_steps.erase(cold)
		world._build_coarse(cold)
		var matching: Array = world._coarse_cell_cache[cold][probe]
		var exact: Array = world._bake_coarse_cell(probe,cold_origin,matching[0],{})
		_expect(matching==exact,"prepared payload is identical to a new bake after fine ownership changes")
		world._forget_chunk(neighbor_tile)
		world._flush_detail_transitions()
		# Crossing out and back uses the real streaming ownership and
		# restores its exact grade data, not just a test-constructed mesh.
		var group := world._coarse_key(key)
		var neighbor := key+Vector2i.RIGHT
		world._build_coarse(group)
		var before: Array = world._coarse_cell_cache[group][neighbor]
		var far: MeshInstance3D = world._coarse[group]
		var baseline := far.mesh.surface_get_arrays(0)
		world._ensure_chunk(key)
		world._set_collision(key,true)
		world._flush_detail_transitions()
		var seam: Array = world._coarse_cell_cache[group][neighbor]
		_expect(not is_same(before,seam) and before[0]!=seam[0] and world.colliders.has(key),
			"cold handoff still creates the correct new seam and real terrain collision")
		world._forget_chunk(key)
		world._flush_detail_transitions()
		_expect(is_same(before,world._coarse_cell_cache[group][neighbor]) and far.mesh.surface_get_arrays(0)==baseline,
			"returning to a prior terrain ownership reuses the same exact indexed geometry")
		world._ensure_chunk(key)
		world._flush_detail_transitions()
		_expect(is_same(seam,world._coarse_cell_cache[group][neighbor]),
			"repeated pop-out restores the cached matching seam rather than rebaking")
		for i in World.COARSE_ALTERNATE_CAP+20:
			world._remember_coarse_alternate(Vector3i(i,80,1),seam)
		_expect(world._coarse_alternate_bytes<=World.COARSE_ALTERNATE_BYTES and
			world._coarse_alternate.size()<=World.COARSE_ALTERNATE_CAP,
			"alternate entries retain strict byte and count limits after prolonged traversal")
		world.free()
		await process_frame
	_expect(World._stitch_layouts.size()==16,"topology cache stays bounded across both map sizes")
	if failures==0:
		print("CRACKSHOT HORIZON STITCH CACHE PASS: ",tested," actual terrain layouts, ",road_triangles," triangle-road matches")
	quit(int(failures>0))
