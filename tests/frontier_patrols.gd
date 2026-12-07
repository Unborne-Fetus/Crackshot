extends SceneTree

const Basin := preload("res://scripts/open_world.gd")
var failures := 0
func _initialize() -> void: call_deferred(&"_run")
func check(value: bool,note: String) -> void:
	if not value:
		failures+=1
		printerr("CRACKSHOT FRONTIER PATROLS FAIL: ",note)

func find_guard(world: Node3D,id: String) -> CharacterBody3D:
	for unit: CharacterBody3D in world.enemies:
		if is_instance_valid(unit) and unit.get_meta(&"encounter_id","")==id:
			return unit
	return null


func _check_bands(world: Node3D, mode: String) -> void:
	var original_seed: int = world._frontier_patrol_seed
	var cells := Basin.FRONTIER_BAND_CELLS.keys()
	check(cells.size()==3,"only three large bands in "+mode)
	for i in cells.size():
		var key: Vector2i = cells[i]
		var record: Array = world._frontier_patrol_for(key)
		check(record.size()==3 and record[2]==&"band" and record[0]==Basin.FRONTIER_BAND_CELLS[key],
			"authored band uses its reserved save ID in "+mode)
		if record.size()!=3 or record[2]!=&"band":
			continue
		var marks: PackedVector2Array = record[1]
		check(marks.size()==15,"full roster at "+str(key)+" in "+mode)
		for j in marks.size():
			check(world._safe_patrol_position(marks[j],key),"safe footing and clearance in "+mode)
			for prior in range(j):
				check(marks[j].distance_to(marks[prior])>=12.0,"separate spawn sockets in "+mode)
		for prior in range(i):
			var spacing: Vector2i = (key-cells[prior]).abs()
			check(maxi(spacing.x,spacing.y)>2*(Basin.VIEW_RADIUS+1),"no overlapping large-band streaming footprints")
		world._frontier_patrol_seed = original_seed+7259
		check(record==world._frontier_patrol_for(key),"large band does not roll with the ordinary encounter seed")
		world._frontier_patrol_seed = original_seed

	var key: Vector2i = cells[0]
	var band: Array = world._frontier_patrol_for(key)
	if band.size()!=3 or band[2]!=&"band":
		return
	var marks: PackedVector2Array = band[1]
	var base := str(band[0])+":"
	var clearing: Vector2 = world._origin(key)+Vector2(64,64)
	var overview: Vector2 = clearing+Vector2(-285,0)
	var distant := Vector3(overview.x,world._rendered_height(overview),Basin.NORTH-overview.y)
	world._ensure_chunk(key)
	var started := Time.get_ticks_usec()
	world._set_collision(key,true)
	var stream_ms := float(Time.get_ticks_usec()-started)/1000.0
	var units: Array = world._encounter_keys.get(key,[])
	check(units.size()==15,"streamed exactly one band in "+mode)
	for unit in units:
		var n := str(unit.get_meta(&"encounter_id","")).get_slice(":",1).to_int()
		check(unit.get_meta(&"encounter_source","")==&"band" and not unit.active,
			"preplaced inactive at distance in "+mode)
		check(world._map(unit.global_position).distance_to(marks[n])<.01 and unit.global_position.distance_to(distant)>143.0,
			"members start at authored sockets, not at player position in "+mode)
	var band_guard := find_guard(world,base+"0")
	if not is_instance_valid(band_guard):
		check(false,"first band member missing in "+mode)
		return
	world._focus = key
	world.update_view(Vector3(clearing.x,world._rendered_height(clearing),Basin.NORTH-clearing.y),true)
	check(band_guard.active and find_guard(world,base+"0")==band_guard,
		"approach activates the same preplaced band member in "+mode)
	band_guard.take_damage(1000000.0)
	world._forget_chunk(key)
	await physics_frame
	world._ensure_chunk(key)
	world._set_collision(key,true)
	check(world._defeated.get(base+"0",false) and find_guard(world,base+"0")==null and world._encounter_keys.get(key,[]).size()==14,
		"defeat persists on revisit without refilling the roster in "+mode)
	print("CRACKSHOT FRONTIER BAND ",mode,": 3 separated sites, 15 members each, example initial stream ",snappedf(stream_ms,.01)," ms")

func _run() -> void:
	var world := Basin.new()
	world._frontier_patrol_seed = 48101
	root.add_child(world)
	var static_count := 0
	var wander_count := 0
	var roster := {}
	for y in range(3,71,2):
		for x in range(10,68,2):
			var key := Vector2i(x,y)
			var record: Array = world._frontier_patrol_for(key)
			if record.is_empty():
				continue
			if record[2]==&"wandering":
				wander_count+=1
				roster[key] = record
				check(record[1].size()==1 and world._safe_patrol_position(record[1][0],key),
					"random patrol is bounded and starts away from roads and hazards")
			else:
				static_count+=1
			check(not world._fort_cells.has(key),"frontier catalogue never supplies garrison")
	check(wander_count>10 and static_count>wander_count,"an occasional random guard and a majority of stable groups coexist")
	world._frontier_patrol_seed = 92453
	var changes := 0
	for key: Vector2i in roster:
		if roster[key]!=world._frontier_patrol_for(key):
			changes+=1
	check(changes>10,"a fresh session rerolls some open-terrain encounters")
	world._frontier_patrol_seed = 48101
	for key: Vector2i in roster:
		check(roster[key]==world._frontier_patrol_for(key),"same session does not reroll on return")

	var pos := Vector2(-465,6425)
	var post_cell: Vector2i = world._cell(pos)
	var post: Array = world._frontier_patrol_for(post_cell)
	check(post[0]==31000 and post[1][0].is_equal_approx(pos) and post[2]==&"posted","authored western post has an exact, persistent ID and position")
	var scouting := pos+Vector2(-245,0)
	var spot := Vector3(scouting.x,world._rendered_height(scouting),Basin.NORTH-scouting.y)
	for frame in 24:
		world.update_view(spot,true)
		await process_frame
	var guard := find_guard(world,"31000:0")
	check(is_instance_valid(guard) and guard.visible and not guard.active and guard.global_position.distance_to(spot)>200.0,
		"real streamed guard exists before its engagement radius, not at the player's feet")
	var closer := pos+Vector2(-55,0)
	world.update_view(Vector3(closer.x,world._rendered_height(closer),Basin.NORTH-closer.y),true)
	await physics_frame
	check(is_instance_valid(guard) and guard.active and find_guard(world,"31000:0")==guard,
		"approach wakes the same placed guard instead of spawning a new one")
	if is_instance_valid(guard):
		guard.take_damage(1000000.0)
	world._forget_chunk(post_cell)
	await physics_frame
	world._ensure_chunk(post_cell)
	world._set_collision(post_cell,true)
	check(world._defeated.get("31000:0",false) and find_guard(world,"31000:0")==null,
		"unloading and revisiting keeps the authored patrol defeat")
	for at: Vector2 in [Vector2(-192.65,6466.34),Vector2(-42.56,6293.76),Vector2(-275,6390.5)]:
		check(world.fort_index_at(at)==16 and world._frontier_patrol_for(world._cell(at)).is_empty(),
			"reported Ghostlight approach gets no extra frontier spawns")
	await _check_bands(world,"legacy")
	world.queue_free()
	await process_frame
	var expanded := Basin.new()
	expanded.expansion_mode = 1
	expanded._frontier_patrol_seed = 48101
	root.add_child(expanded)
	await _check_bands(expanded,"Windows")
	if failures==0:
		print("CRACKSHOT FRONTIER PATROLS PASS: fixed rosters, sparse session rolls, early placement, campaign-safe identity and three large bands")
	quit(int(failures>0))
