extends SceneTree
# Run: godot --headless --path . --script res://tests/terrain_stream_catchup.gd

const WORLD = preload("res://scripts/open_world.gd")
const MARKED := Vector3(-819.6,5.09,-5608.67)
const MERIDIAN_COLD_HANDOFF := Vector3(158.9,121.95,-5203.548)
var _failures := 0

class CountedWorld extends WORLD:
	var coarse_steps := 0
	var wayfinding_solves := 0
	func _solve_relay_wayfinding_points() -> Array[Vector2]:
		wayfinding_solves += 1
		return super()
	var added: Array[Vector2i] = []
	func _ensure_chunk(key: Vector2i) -> void:
		if not chunks.has(key):
			added.append(key)
		super(key)
	func _step_coarse(center: Vector2i) -> void:
		coarse_steps += 1
		super(center)

func _initialize() -> void:
	call_deferred(&"_test")

func _expect(condition: bool, description: String) -> void:
	if not condition:
		push_error(description)
		_failures += 1

func _check_relay_wayfinding_cache() -> void:
	for mode in [0,1]:
		var world := CountedWorld.new()
		world.expansion_mode = mode
		root.add_child(world)
		var expected := world._solve_relay_wayfinding_points()
		_expect(expected.size()>=4 and expected.size()%2==0,"Real indexed route has authored marker pairs.")
		var keys: Array[Vector2i] = []
		for station in range(0,expected.size(),2):
			var key: Vector2i = world._cell(expected[station])
			if key not in keys:
				keys.append(key)
		var hub: Vector2i = world._cell(world.HUB_MAP)
		for y in range(-3,4):
			for x in range(-3,4):
				var key := hub+Vector2i(x,y)
				if key not in keys and world._valid_cell(key):
					keys.append(key)
		world.wayfinding_solves=0
		for tile in keys:
			world._ensure_chunk(tile)
		_expect(world.wayfinding_solves==1,
			"Cold tiles including actual wayfinding cells share one route survey, not one survey per tile.")
		var points := world.relay_road_wayfinding_points()
		_expect(points==expected,"Public wayfinding returns the exact uncached positions and headings.")
		points.clear()
		_expect(world.relay_road_wayfinding_points()==expected,
			"Callers cannot erase the cached authored points.")
		var count := 0
		for tile in keys:
			var holder: Node3D = world.chunks[tile]
			for child in holder.get_children():
				if String(child.name).begins_with("RelayTrailCairn"):
					var i := String(child.name).trim_prefix("RelayTrailCairn").to_int()
					var visual := child as Node3D
					var mapped: Vector2 = world._map(visual.global_position)
					_expect(i<expected.size() and i%2==0 and mapped.distance_to(expected[i])<.01
						and absf(wrapf(visual.rotation.y-atan2(-expected[i+1].x,expected[i+1].y),-PI,PI))<.0001,
						"Streamed cairn retains its original name, position and heading.")
					count+=1
		_expect(count==expected.size()/2,"All original cairns appear once, with none in unrelated tiles.")
		print("Relay wayfinding mode %d: %d cold tiles, %d route solve (baseline %d), %d identical cairns" % [
			mode,keys.size(),world.wayfinding_solves,keys.size(),count])
		world.free()

func _test() -> void:
	var world := CountedWorld.new()
	root.add_child(world)
	world.update_view(MARKED,false,true)
	var pending: int = world._stream_queue.size()
	_expect(pending>=8,"Fixture must have enough terrain jobs to simulate a full catch-up frame.")
	await physics_frame
	_expect(Engine.is_in_physics_frame(),"Burst must exercise the physics-present-frame throttle.")
	var frame := Engine.get_process_frames()
	var began := Time.get_ticks_usec()
	for i in 8:
		world.update_view(MARKED,false)
	var consumed: int = pending-world._stream_queue.size()
	print("Terrain catch-up: %d fine jobs, %d coarse steps, %.2f ms in eight same-frame calls" % [
		consumed,world.coarse_steps,(Time.get_ticks_usec()-began)*.001])
	_expect(consumed==1,"Eight physics calls in one display frame may advance distant terrain once, not eight times.")
	_expect(world.coarse_steps==1,"Horizon baking must share the same frame budget.")

	# Reaching a new cell in that same catch-up slice still installs safe
	# footing and collision synchronously, even when scenery is throttled.
	var moved := MARKED + Vector3(128.,0.,0.)
	world.update_view(moved,false)
	var cell: Vector2i = world._cell(world._map(moved))
	for z in range(-1,2):
		for x in range(-1,2):
			var near := cell+Vector2i(x,z)
			_expect(world.chunks.has(near) and world.colliders.has(near),
				"Each immediate walk-ring tile must stay solid after crossing a boundary.")
	var remaining: int = world._stream_queue.size()
	while Engine.get_process_frames()==frame:
		await process_frame
	await physics_frame
	world.update_view(moved,false)
	_expect(world._stream_queue.size()==remaining-1,"Distant scenery must resume on the next physics/render cycle.")
	_expect(world.coarse_steps==2,"Horizon baking must resume on the next physics/render cycle.")
	# On a genuinely cold present frame, mandatory ground and existing
	# plant blockers are immediate, but unrelated background work waits.
	await process_frame
	await physics_frame
	var cold_frame := Engine.get_process_frames()
	var coarse_before := world.coarse_steps
	world.added.clear()
	world.update_view(MERIDIAN_COLD_HANDOFF,false)
	var port: Vector2i = world._cell(world._map(MERIDIAN_COLD_HANDOFF))
	_expect(not world.added.is_empty(),"Fixture actually takes a cold walk handoff.")
	for key: Vector2i in world.added:
		var distance: Vector2i = (key-port).abs()
		_expect(maxi(distance.x,distance.y)<=world.WALK_RADIUS,
			"Cold footing must not stack a far fine tile on the same present frame.")
	var plant_tiles := 0
	for z in range(-world.WALK_RADIUS,world.WALK_RADIUS+1):
		for x in range(-world.WALK_RADIUS,world.WALK_RADIUS+1):
			var key := port+Vector2i(x,z)
			_expect(world.chunks.has(key) and world.colliders.has(key),"Cold walk-ring ground stays immediate.")
			var holder := world.chunks[key] as Node3D
			if not (holder.get_meta(&"growth_collision",[]) as Array).is_empty():
				plant_tiles+=1
				var growth := world._flora_collision.get(key) as StaticBody3D
				_expect(growth!=null and growth.collision_layer==1,"Cold walk-ring flora remains solid.")
	_expect(plant_tiles>0,"Fixture exercises fitted foliage as well as ground.")
	var cold_queued: int = world._stream_queue.size()
	_expect(cold_queued>0 and world.coarse_steps==coarse_before,"Cold handoff spends no background budget.")
	world.update_view(MERIDIAN_COLD_HANDOFF,false)
	_expect(world._stream_queue.size()==cold_queued and world.coarse_steps==coarse_before,
		"A catch-up tick after the cold handoff cannot spend the same frame.")
	while Engine.get_process_frames()==cold_frame:
		await process_frame
	await physics_frame
	world.update_view(MERIDIAN_COLD_HANDOFF,false)
	_expect(world._stream_queue.size()==cold_queued-1 and world.coarse_steps==coarse_before+1,
		"Deferred background work resumes on the next present frame.")
	# Archived Windows v566 stalls occurred inside the same cell, not at a
	# cell handoff. Profile the same coordinates in the current terrain
	# implementation. Timings are diagnostic, not hardware-specific gates.
	var spike_start := Vector3(-77.82,11.73,-6492.73)
	var spike_end := Vector3(-63.08,11.79,-6550.89)
	world.update_view(spike_start,false,true)
	var spike_cell: Vector2i = world._cell(world._map(spike_start))
	_expect(world._cell(world._map(spike_end))==spike_cell,"archived stall positions share a terrain cell")
	var same_cell_peak_us := 0
	var same_cell_total_us := 0
	var same_cell_fine := 0
	var same_cell_coarse := 0
	var new_guards := 0
	var peak_guard_additions := 0
	for step in range(8):
		await process_frame
		await physics_frame
		var at := spike_start.lerp(spike_end,float(step)/7.0)
		var fine_before: int = world._stream_queue.size()
		var horizon_before: int = world.coarse_steps
		var guard_roster: Dictionary = world._fort_live.duplicate()
		var started := Time.get_ticks_usec()
		world.update_view(at,false)
		var elapsed := Time.get_ticks_usec()-started
		var fine_delta: int = fine_before-world._stream_queue.size()
		var horizon_delta: int = world.coarse_steps-horizon_before
		same_cell_peak_us = maxi(same_cell_peak_us,elapsed)
		same_cell_total_us += elapsed
		same_cell_fine += fine_delta
		same_cell_coarse += horizon_delta
		var guards_added := 0
		for id: String in world._fort_live.keys():
			guards_added += int(not guard_roster.has(id))
		new_guards += guards_added
		peak_guard_additions = maxi(peak_guard_additions,guards_added)
		_expect(guards_added<=2,"Garrison prewarming adds no more than two actors in one presented frame.")
		_expect(world._focus==spike_cell and fine_delta>=0 and fine_delta<=1 and horizon_delta<=1,
			"same-cell movement preserves the background streaming budget")
	print("Archived same-cell terrain trace: peak %.2f ms / mean %.2f ms / %d fine jobs / %d horizon steps" % [
		same_cell_peak_us*.001,same_cell_total_us*.001/8.0,same_cell_fine,same_cell_coarse])
	_expect(new_guards>0,"Archived trace exercises real garrison prewarming, not an empty queue.")
	print("Archived garrison trace: %d guards warmed, peak %d in one presented frame" % [new_guards,peak_guard_additions])
	# The live cache must contain only the original reserved placements,
	# even when guards are first materialized across several present frames.
	var compared := 0
	for key: Vector2i in world._fort_sockets:
		var site: int = world._fort_cells[key][0]
		var full := world.FortDistrict.garrison_sockets(world._origin(key),world._cell_extent(key),
			world.site_map(site),site,Callable(world,&"_rendered_height"))
		var reserved: int = world._fort_tile_counts[key]
		_expect(world._fort_sockets[key]==full.slice(0,reserved),"Cached live guard sockets match the original sites and floor elevations.")
		compared += 1
	_expect(compared>0,"Archived terrain route exercised a real socket cache.")
	_check_relay_wayfinding_cache()
	if _failures==0:
		print("CRACKSHOT TERRAIN STREAM CATCH-UP PASS")
	quit(_failures)
