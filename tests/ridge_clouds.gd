extends SceneTree
const GAME := preload("res://main.tscn")
const CLOUDS := preload("res://scripts/ridge_clouds.gd")
const VOLUME := preload("res://shaders/ridge_cloud.gdshader")
var failures := 0

func _initialize() -> void:
	call_deferred("_run")

func _check(ok: bool,reason: String) -> void:
	if not ok:
		failures += 1
		push_error("RIDGE CLOUDS: "+reason)

func _run() -> void:
	OS.unset_environment("CRACKSHOT_LEGACY_FRONTIER_FIXTURE")
	var game := GAME.instantiate()
	game.campaign_save_path = "user://ridge-clouds-isolated-fixture.cfg"
	root.add_child(game)
	for _i in 5:
		await process_frame
	var terrain: Node3D = game.arena.open_world
	var cloud_node := terrain.get_node_or_null("RidgeClouds")
	_check(cloud_node!=null,"normal campaign creates real world-space cloud nodes")
	if cloud_node!=null:
		var mountain := 0
		var fortress := 0
		for bank: MeshInstance3D in cloud_node.banks:
			_check(bank.get_child_count()==0 and bank.mesh is BoxMesh and bank.scale.y<=30.0,
				"thin visual cloud, not a solid collider or skybox")
			_check(bank.visibility_range_end<=CLOUDS.BANK_RANGE and
				terrain._map(bank.global_position).distance_to(terrain.HUB_MAP)>400.0,
				"limited render range; no reachable cloud over the carrier")
			var anchor: Vector3 = bank.get_meta(&"ridge_anchor")
			var from_anchor := (anchor-bank.global_position)/bank.scale
			_check(from_anchor.length_squared()<.8,"deck or summit can physically enter this volume")
			if bank.get_meta(&"cloud_kind")==&"mountain":
				mountain += 1
				_check(bank.global_position.y-bank.scale.y>200.0,
					"ordinary lowlands stay below the mountain clouds")
			elif bank.get_meta(&"cloud_kind")==&"fortress":
				fortress += 1
				_check(anchor in game.main_fortress.rooms and bank.global_position.y-bank.scale.y>130.0,
					"only upper Crown decks intersect clouds")
		_check(mountain>=8 and fortress==2,"mountain banks and two upper fortress banks")
		_check(cloud_node.banks.size()<=30,"bounded transparent proxies")
	_check(VOLUME.code.contains("global uniform float crackshot_basin_motion_seconds") and
		VOLUME.code.count("crackshot_basin_motion_seconds")>=2 and not VOLUME.code.contains("TIME"),
		"world-space drift follows the same paused clock as the surrounding sky")
	game.free()
	if OS.get_environment("CRACKSHOT_CHECK_CLOUD_PIXELS")=="1":
		await _check_render()
	if failures==0:
		print("CRACKSHOT RIDGE CLOUDS PASS: actual campaign heights, two Crown encounters, no colliders")
	quit(0 if failures==0 else 1)

func _sample(viewport: SubViewport) -> Color:
	await process_frame
	await RenderingServer.frame_post_draw
	var image := viewport.get_texture().get_image()
	return image.get_pixel(image.get_width()/2,image.get_height()/2)

func _rgb_distance(a: Color,b: Color) -> float:
	return Vector3(a.r-b.r,a.g-b.g,a.b-b.b).length()

func _check_render() -> void:
	# Controlled silhouettes use the exact shipping material and proxy.
	# A real GL context catches compiler and reversed-depth regressions.
	var view := SubViewport.new()
	view.size = Vector2i(96,72)
	view.world_3d = World3D.new()
	view.render_target_update_mode = SubViewport.UPDATE_ALWAYS
	root.add_child(view)
	var camera := Camera3D.new()
	camera.far = 200.0
	view.add_child(camera)
	camera.make_current()
	var sky := WorldEnvironment.new()
	var environment := Environment.new()
	environment.background_mode = Environment.BG_COLOR
	environment.background_color = Color("#223354")
	sky.environment = environment
	view.add_child(sky)
	var cloud := CLOUDS.new()
	cloud._box = BoxMesh.new()
	cloud._box.size = Vector3.ONE*2.0
	view.add_child(cloud)
	cloud._emit(Vector3(0,0,-28),Vector3(12,5,13),0.37,&"test",Vector3.ZERO)
	var bank: MeshInstance3D = cloud.banks[0]
	bank.hide()
	var clear := await _sample(view)
	bank.show()
	RenderingServer.global_shader_parameter_set(&"crackshot_basin_motion_seconds",0.0)
	var outside := await _sample(view)
	_check(_rgb_distance(outside,clear)>.08,"real pixels contain visible cloud from outside")
	var still := view.get_texture().get_image().get_data()
	for _i in 5:
		await process_frame
	await RenderingServer.frame_post_draw
	_check(still==view.get_texture().get_image().get_data(),"cloud pixels hold with the world clock while render frames advance")
	RenderingServer.global_shader_parameter_set(&"crackshot_basin_motion_seconds",17.0)
	await process_frame
	await RenderingServer.frame_post_draw
	_check(still!=view.get_texture().get_image().get_data(),"cloud drifts again when the world clock advances")
	RenderingServer.global_shader_parameter_set(&"crackshot_basin_motion_seconds",0.0)
	camera.position.z = -24.0
	var inside := await _sample(view)
	_check(_rgb_distance(inside,clear)>.08,"camera inside still sees soft volume")
	camera.position.z = 0.0
	var wall := MeshInstance3D.new()
	var box := BoxMesh.new()
	box.size = Vector3(6,6,.4)
	var surface := StandardMaterial3D.new()
	surface.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	surface.albedo_color = Color("#246657")
	box.material = surface
	wall.mesh = box
	wall.position.z = -4.0
	view.add_child(wall)
	bank.hide()
	var bare_wall := await _sample(view)
	bank.show()
	var blocked := await _sample(view)
	_check(_rgb_distance(blocked,bare_wall)<.025 and _rgb_distance(bare_wall,clear)>.08,
		"foreground opaque geometry clips the cloud by scene depth")
	if failures==0:
		print("CRACKSHOT RIDGE CLOUD PIXELS PASS: outside, inside, depth occlusion and clock hold/resume")
	view.free()
