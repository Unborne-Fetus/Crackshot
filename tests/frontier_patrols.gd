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
	for frame in 18:
		world.update_view(spot,true)
		await physics_frame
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
	if failures==0:
		print("CRACKSHOT FRONTIER PATROLS PASS: fixed rosters, sparse session rolls, early placement and campaign-safe identity")
	quit(int(failures>0))
