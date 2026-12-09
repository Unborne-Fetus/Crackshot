extends SceneTree
## Compare the optimized resident lattice against ordinary map sampling
## using actual authored tile grades and all output instance data.
const World := preload("res://scripts/open_world.gd")
const X44 := [Vector2i(44,36),Vector2i(44,37),Vector2i(44,38),Vector2i(44,39),Vector2i(44,40),Vector2i(44,41),Vector2i(44,42)]
var failures := 0

func _initialize() -> void:
	call_deferred("_run")

func _check(ok: bool,label: String) -> void:
	if not ok:
		failures+=1
		printerr("FIELD COVER GRID FAIL: ",label)

func _snapshot(holder: Node3D) -> Dictionary:
	var result: Dictionary = {}
	for child: Node in holder.get_children():
		var item := child as MultiMeshInstance3D
		if item==null:
			continue
		var batch := item.multimesh
		result[item.name]=[batch.buffer,batch.instance_count,batch.visible_instance_count,
			item.visibility_range_end,item.extra_cull_margin]
	return result

func _compare(world: World,key: Vector2i, enhanced: bool) -> void:
	var origin: Vector2 = world._origin(key)
	var extent: Vector2 = world._cell_extent(key)
	var reference := Node3D.new()
	var candidate := Node3D.new()
	var clock := Time.get_ticks_usec()
	world._field_cover(reference,key,origin,extent,enhanced,false)
	var baseline := Time.get_ticks_usec()-clock
	clock = Time.get_ticks_usec()
	world._field_cover(candidate,key,origin,extent,enhanced)
	var elapsed := Time.get_ticks_usec()-clock
	var count := int(reference.get_meta(&"flora_supplement_count",0))
	_check(_snapshot(reference)==_snapshot(candidate) and count==int(candidate.get_meta(&"flora_supplement_count",0)),
		"case %s has identical instance buffers (poses and colors), counts and ranges"%key)
	if world._terrain_samples.has(key):
		_check(count>0,"real terrain case generated field cover")
		print("FIELD COVER GRID ",key," ",count," instances; ordinary ",baseline," us, tile-local ",elapsed," us")
	reference.free()
	candidate.free()

func _check_unobstructed_cover(world: World) -> void:
	# Native expanded-map cells on the archived hitch route. Use the same
	# resident lattice on both runs to isolate the exclusion fast path.
	for key: Vector2i in [Vector2i(36,46),Vector2i(41,47),Vector2i(40,48)]:
		world._ensure_chunk(key)
		var origin: Vector2 = world._origin(key)
		var extent: Vector2 = world._cell_extent(key)
		var holder: Node3D = world.chunks[key]
		var fast := world._prepare_field_cover(holder,key,origin,extent,true,true)
		var slow := world._prepare_field_cover(holder,key,origin,extent,true,true)
		_check(not fast.check_clearance,"unobstructed authored tile can skip per-plant exclusions: %s" % key)
		slow.check_clearance=true
		world._sample_field_cover(fast,-1)
		world._sample_field_cover(slow,-1)
		_check(fast.kept>800 and fast.kept==slow.kept and fast.positions==slow.positions and fast.tones==slow.tones,
			"skipping impossible exclusions preserves every pose and color on %s" % key)
	var port: Vector2i = world._cell(world.HUB_MAP)
	_check(world._field_cover_tile_has_exclusions(port,world._origin(port),world._cell_extent(port)),
		"Meridian terrain retains the clearance check")
	var outer := Vector2i(80,39)
	_check(not world._core_key(outer) and world._field_cover_tile_has_exclusions(outer,world._origin(outer),world._cell_extent(outer)),
		"outer settlements and waypoints retain foundation clearance")

func _check_busy_road_cover(world: World) -> void:
	# Both real cells have broad road bins at the south Providence exit.
	# Retain the one-by-one original test as oracle for every draw and trial.
	for key: Vector2i in [Vector2i(39,41),Vector2i(40,41)]:
		world._ensure_chunk(key)
		var origin: Vector2 = world._origin(key)
		var extent: Vector2 = world._cell_extent(key)
		var holder: Node3D = world.chunks[key]
		var reference := world._prepare_field_cover(holder,key,origin,extent,true,true)
		var indexed := world._prepare_field_cover(holder,key,origin,extent,true,true)
		_check(indexed.check_clearance and indexed.trail_buckets!=null,
			"real Providence road tile uses per-sample trail buckets: %s" % key)
		reference.trail_buckets = null
		world._sample_field_cover(reference,-1)
		world._sample_field_cover(indexed,-1)
		_check(reference.kept>500 and indexed.kept==reference.kept and indexed.cursor==reference.cursor
			and indexed.scatter.state==reference.scatter.state and indexed.positions==reference.positions
			and indexed.tones==reference.tones,
			"road buckets preserve all seeded positions, colors, and rejection decisions on %s" % key)

func _check_background_handoff(world: World) -> void:
	# Use real terrain outside the undergrowth fade distance. Prefer the
	# authored travel route's nonvisual queue work, not a mocked renderer.
	var anchor := Vector3(859.39,8.67,-6187.29)
	world.update_view(anchor,false,true)
	var at: Vector2 = world._map(anchor)
	var selected := Vector2i(-99,-99)
	for key: Vector2i in world._stream_queue:
		if not world.chunks.has(key) and world._field_cover_distance_squared(at,key)>World.FIELD_COVER_STAGE_DISTANCE*World.FIELD_COVER_STAGE_DISTANCE:
			selected = key
			break
	_check(world._valid_cell(selected),"a real background terrain tile is available beyond the fade distance")
	if not world._valid_cell(selected):
		return
	world._stream_queue.erase(selected)
	world._stream_queue.push_front(selected)
	await process_frame
	await physics_frame
	world.update_view(anchor,false)
	var holder: Node3D = world.chunks.get(selected)
	_check(is_instance_valid(holder) and not holder.has_meta(&"flora_supplement_count") and world._field_cover_job.get("key")==selected,
		"distant real terrain is present while its purely visual field cover is pending")
	if not is_instance_valid(holder):
		return
	await process_frame
	await physics_frame
	world.update_view(anchor,false)
	var origin: Vector2 = world._origin(selected)
	var extent: Vector2 = world._cell_extent(selected)
	var focus := origin+extent*.5
	var landing: Vector3 = world._world(focus,world._rendered_height(focus))
	world.update_view(landing,false,true)
	_check(world._field_cover_job.is_empty() and holder.has_meta(&"flora_supplement_count") and world.colliders.has(selected),
		"normal landing completes cover and has solid terrain immediately")
	var reference := Node3D.new()
	world._field_cover(reference,selected,origin,extent,true)
	var streamed := _snapshot(holder)
	var expected := _snapshot(reference)
	var result := {}
	for name in streamed:
		if str(name).begins_with(World.FIELD_COVER_PREFIX):
			result[name] = streamed[name]
	_check(expected==result and reference.get_meta(&"flora_supplement_count")==holder.get_meta(&"flora_supplement_count"),
		"partially staged and completed cover matches every original placement, color, and draw range")
	reference.free()

func _run() -> void:
	var world := World.new()
	world.expansion_mode=1
	root.add_child(world)
	await world.initialize(false)
	var keys: Array[Vector2i] = [Vector2i(41,39),Vector2i(79,39),Vector2i(80,39)]
	for key: Vector2i in X44:
		keys.append(key)
	for key in keys:
		_check(world._valid_cell(key),"actual terrain coordinate in selected Windows topology")
		world._ensure_chunk(key)
		_compare(world,key,true)
	var seam := Vector2i(79,39)
	var origin: Vector2 = world._origin(seam)
	var extent: Vector2 = world._cell_extent(seam)
	var edge := origin+extent
	var step := extent/World.SUBDIVISIONS
	var grid: PackedFloat32Array = world._terrain_samples[seam]
	for x: float in [origin.x-.003,origin.x,origin.x+step.x*.37,edge.x-.003,edge.x,edge.x+.003]:
		for y: float in [origin.y-.003,origin.y,origin.y+step.y*.61,edge.y-.003,edge.y,edge.y+.003]:
			var p := Vector2(x,y)
			_check(world._cover_height(p,origin,edge,step,grid)==world._rendered_height(p),
				"both sides of the variable-width tile seam retain the map sampler at %s"%p)
	# Deliberately remove the real resident grid without deleting the
	# holder. Both branches must still agree through the procedural path.
	world._terrain_samples.erase(seam)
	_compare(world,seam,false)
	_check(world._cover_height(origin+step*.2,origin,edge,step,PackedFloat32Array())==
		world._rendered_height(origin+step*.2),"nonresident procedural fallback is preserved")
	_check_unobstructed_cover(world)
	_check_busy_road_cover(world)
	await _check_background_handoff(world)
	world.queue_free()
	await process_frame
	var compact := World.new()
	compact.expansion_mode=0
	root.add_child(compact)
	await compact.initialize(false)
	await _check_background_handoff(compact)
	compact.queue_free()
	await process_frame
	if failures==0:
		print("CRACKSHOT FIELD COVER GRID PASS: exact foliage, independent real sites, seam taps and procedural fallback")
	quit(int(failures>0))
