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
	var tutorial_mark := (Vector3(25.18,96.95,-5281.01)+Vector3.UP*RAMP_BASE.FLIGHT_RISE)
	var origin: Vector3 = arena._deck_origin
	var checkpoints: Array[Array] = [
		[tutorial_mark,Arena.RangeId.ATRIUM],
		[(Vector3(26.77,96.95,-5280.94)+Vector3.UP*RAMP_BASE.FLIGHT_RISE),Arena.RangeId.TUTORIAL],
		[origin+Vector3(45,0,Arena.PORT_TRAINING_DEPTH),Arena.RangeId.PLATES],
		[origin+Vector3(120,0,Arena.PORT_TRAINING_DEPTH),Arena.RangeId.ROBOTS],
		[origin+Vector3(0,0,33),Arena.RangeId.STEALTH],
		[tutorial_mark,Arena.RangeId.ATRIUM],
	]
	# Windows v138 marker: from just past the gate, the external skin
	# crossed these upward sightlines inside the Sentry Foundry ceiling.
	var hull: MeshInstance3D = world.base.get_node("MeridianCarrierHull/CarrierSkin")
	var foundry_at: Vector3 = world.base.to_global(Vector3(-101.54,10.69,-Arena.PORT_TRAINING_DEPTH+1.17))
	var rays: Array[Vector3] = []
	for z: float in [-18.0,-9.0,0.0,9.0,18.0]:
		for y: float in [11.0,15.0,18.0,21.8]:
			rays.append(world.base.to_global(Vector3(-150.0,y,-Arena.PORT_TRAINING_DEPTH+z)))
	for surface in hull.mesh.get_surface_count():
		var vertices: PackedVector3Array = hull.mesh.surface_get_arrays(surface)[Mesh.ARRAY_VERTEX]
		var ray_origin := hull.to_local(foundry_at)
		for endpoint: Vector3 in rays:
			var delta: Vector3 = hull.to_local(endpoint)-ray_origin
			for i in range(0,vertices.size(),3):
				var hit: Variant = Geometry3D.ray_intersects_triangle(ray_origin,delta.normalized(),vertices[i],vertices[i+1],vertices[i+2])
				_check(hit==null or ray_origin.distance_to(hit)>delta.length()+.02,"carrier skin stays clear through the marked Foundry sightline")
	for distance in range(4):
		g._graphics[&"distance"] = distance
		g._apply_graphics()
		var clip := Graphics.outdoor_clip(distance,native)
		var budget := Graphics.horizon_radius(distance,native)
		for station in checkpoints:
			g.player.relocate_player(arena.to_global(station[0]))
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
		print("CRACKSHOT TRAINING HORIZON PASS: marked threshold, four training rooms, presets, in-room lighting and workshop")
	quit(int(misses>0))
