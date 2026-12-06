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
	# Check the old collision defect at the actual new Foundry, rather than
	# looking up a retired mesh by name and inspecting unrelated triangles.
	await physics_frame
	var foundry: Vector3 = hub.service_anchor(&"TrainingFoundry")
	for z:float in [-6.3,-3.1,0.0,3.1,6.3]:
		for y:float in [1.65,2.6,4.1,5.7]:
			var from := foundry+Vector3(13.0,y,z)*Vector3(.7,1,1)
			var to := foundry+Vector3(3.5,y,z)
			var ray:=PhysicsRayQueryParameters3D.create(from,to,1)
			var hit:=root.world_3d.direct_space_state.intersect_ray(ray)
			_check(hit.is_empty(),"new Foundry overhead travel lane is unobstructed: "+str(hit.get("collider","none"))+" "+str([z,y,hit.get("position")]))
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
