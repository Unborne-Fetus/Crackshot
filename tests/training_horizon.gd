extends SceneTree
const RAMP_BASE := preload("res://scripts/meridian_base.gd")
const Game := preload("res://main.tscn")
const Arena := preload("res://scripts/arena.gd")
const Graphics := preload("res://scripts/graphics_preferences.gd")
var misses := 0

func _initialize() -> void:
	call_deferred("_run")

func _check(ok: bool,note: String) -> void:
	if not ok:
		misses += 1
		printerr("CRACKSHOT TRAINING HORIZON FAIL: ",note)

func _run() -> void:
	var g := Game.instantiate()
	var stub := "user://qa_training_horizon-%d" % Time.get_ticks_usec()
	g.campaign_save_path = stub+".run"
	g.reward_save_path = stub+".rewards"
	g.graphics_settings_path = stub+".graphics"
	root.add_child(g)
	await process_frame
	var arena: Node3D = g.arena
	var world: Node3D = arena.open_world
	var native: bool = g._windows_graphics()
	var hub:Node3D=world.base._new_hub
	var checkpoints: Array[Array] = [
		[hub.service_anchor(&"ArrivalCheckpoint"),Arena.RangeId.ATRIUM],
		[hub.service_anchor(&"TrainingTutorial"),Arena.RangeId.TUTORIAL],
		[hub.service_anchor(&"TrainingPlates"),Arena.RangeId.PLATES],
		[hub.service_anchor(&"TrainingFoundry"),Arena.RangeId.ROBOTS],
		[hub.to_global(Vector3(0,11.05,0)),Arena.RangeId.ATRIUM],
		[hub.service_anchor(&"ArrivalCheckpoint"),Arena.RangeId.ATRIUM],
	]
	# The old Foundry shell is now target practice. Check the original
	# physical collision coordinates, not the former semantic room role.
	await physics_frame
	var foundry: Vector3 = hub.service_anchor(&"TrainingPlates")
	for z:float in [-6.3,-3.1,0.0,3.1,6.3]:
		for y:float in [1.65,2.6,4.1,5.7]:
			var from := foundry+Vector3(13.0,y,z)*Vector3(.7,1,1)
			var to := foundry+Vector3(3.5,y,z)
			var ray:=PhysicsRayQueryParameters3D.create(from,to,1)
			var hit:=root.world_3d.direct_space_state.intersect_ray(ray)
			_check(hit.is_empty(),"target-practice overhead travel lane is unobstructed: "+str(hit.get("collider","none"))+" "+str([z,y,hit.get("position")]))
	_check(absf(hub.to_local(hub.service_anchor(&"TrainingPlates")).z+35.0)<.01,
		"plates occupy the marked former Foundry bay")
	_check(absf(hub.to_local(hub.service_anchor(&"TrainingFoundry")).z-37.0)<.01,
		"live drill occupies the bay adjoining Tutorial")
	_check(arena.targets.size()==15 and arena._pressure_runners.size()==3 and arena.enemies.size()==10
		and arena.tutorial_enemies.size()==5,"room merger preserves the interactive drills")
	var space := root.world_3d.direct_space_state
	# Retain the original Combat Sim report coverage in this active CI suite.
	# Read actual runtime nodes, not just the authored spawn array.
	var room: Node3D = arena.foundry_room
	var spots := PackedVector2Array()
	for dummy: CharacterBody3D in arena.enemies:
		var local := room.to_local(dummy.global_position)
		var spot := Vector2(local.x,local.z)
		_check(arena.zone_at(dummy.global_position)==Arena.RangeId.ROBOTS,"live dummy is inside Combat Sim")
		for previous: Vector2 in spots:
			_check(spot.distance_to(previous)>3.7,"live dummy spacing exceeds 3.7 m")
		spots.append(spot)
	_check(spots.size()==10,"all ten separated live dummies remain")
	var obstacles := 0
	for child: Node in room.get_children():
		if child is StaticBody3D and String(child.name).begins_with("Reinforced cargo cube"):
			obstacles += 1
			var center: Vector3 = child.global_position
			var obstacle_ray := PhysicsRayQueryParameters3D.create(center+Vector3.FORWARD*2.0,
				center+Vector3.BACK*2.0,1,[g.player.get_rid()])
			_check(space.intersect_ray(obstacle_ray).get("collider")==child,"each cargo obstacle has physical collision")
	_check(obstacles==3,"all three original Combat Sim obstacles remain")
	for height: float in [.3,1.65,2.35]:
		var from: Vector3 = hub.to_global(Vector3(-103.5,11.0+height,50.1))
		var to: Vector3 = hub.to_global(Vector3(-103.5,11.0+height,44.9))
		var passage := PhysicsRayQueryParameters3D.create(from,to,1,[g.player.get_rid()])
		_check(space.intersect_ray(passage).is_empty(),"walk through both former side walls at height %.2f" % height)
	for z: float in [45.0,46.25,47.25,47.75,48.8,50.0]:
		var floor_ray := PhysicsRayQueryParameters3D.create(hub.to_global(Vector3(-103.5,11.7,z)),
			hub.to_global(Vector3(-103.5,10.2,z)),1,[g.player.get_rid()])
		var floor_hit := space.intersect_ray(floor_ray)
		_check(not floor_hit.is_empty() and absf(hub.to_local(floor_hit.get("position",Vector3.ZERO)).y-11.0)<.12,
			"joined walk maintains a continuous floor at z=%.2f" % z)
		var zone: int = arena.zone_at(hub.to_global(Vector3(-103.5,11.05,z)))
		_check(zone==(Arena.RangeId.TUTORIAL if z>=47.5 else Arena.RangeId.ROBOTS),
			"merged room retains activation and reset ownership at z=%.2f" % z)
	var cover := PhysicsRayQueryParameters3D.create(hub.to_global(Vector3(-103.5,12.65,47.5)),
		hub.to_global(Vector3(-103.5,12.65,39.6)),1,[g.player.get_rid()])
	var cover_hit := space.intersect_ray(cover)
	_check(not cover_hit.is_empty() and String(cover_hit.collider.name).begins_with("LiveLaneBaffle"),
		"tutorial connection is protected from the direct live lane sightline")
	for distance in range(4):
		g._graphics[&"distance"] = distance
		g._apply_graphics()
		var clip := Graphics.outdoor_clip(distance,native)
		var budget := Graphics.horizon_radius(distance,native)
		for station in checkpoints:
			g.player.relocate_player(station[0])
			g._sync_zone()
			var camera: Camera3D = g.player.camera
			_check(g.current_range==station[1],"probe is actually in room %d" % station[1])
			_check(is_equal_approx(camera.far,clip),"room %d carries graphics clip %s" % [station[1],clip])
			var near: float = g.OUTDOOR_CAMERA_NEAR if station[1]==Arena.RangeId.ATRIUM else g.INDOOR_CAMERA_NEAR
			_check(is_equal_approx(camera.near,near),"room maintains close-model depth clearance")
			_check(arena._atmosphere.sky==arena._basin_sky and is_zero_approx(arena._applied_outdoor_mix),
				"same Basin sky, but indoor illumination profile is not changed")
			_check(world._effective_horizon_radius()==budget,"room does not allocate a larger horizon budget")
	# The model museum intentionally gained a longer camera clip in v191;
	# the smaller material museum retains the original 200 m budget.
	# Check both policies independently, not the implementation's own getter.
	for models: bool in [true,false]:
		g._enter_surface_workshop(models)
		var expected := 1000.0 if models else 200.0
		_check(is_instance_valid(g._surface_workshop),"museum opens for camera probe")
		_check(is_equal_approx(g.player.camera.far,expected),"museum retains its authored preview clip")
		for preset in range(4):
			g._graphics[&"distance"]=preset
			g._apply_graphics()
			_check(is_equal_approx(g.player.camera.far,expected),"outdoor preset does not change museum clip")
			_check(world._effective_horizon_radius()==Graphics.horizon_radius(preset,native),
				"museum does not inflate the outdoor horizon allocation")
		g._exit_surface_workshop()
		g._sync_zone()
		_check(not is_instance_valid(g._surface_workshop),"museum exits cleanly")
		_check(is_equal_approx(g.player.camera.far,Graphics.outdoor_clip(3,native)),
			"returning restores the existing Basin clip")
		await process_frame
	g.free()
	if misses==0:
		print("CRACKSHOT TRAINING HORIZON PASS: port training rooms, bridge, presets, in-room lighting and workshop")
	quit(int(misses>0))
