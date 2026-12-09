extends SceneTree
const Game := preload("res://main.tscn")
const World := preload("res://scripts/open_world.gd")
const Save := preload("res://scripts/campaign_save.gd")
var bad := 0

func _initialize() -> void:
	call_deferred("_run")

func check(ok: bool,what: String) -> void:
	if not ok:
		bad += 1
		printerr("WINDOWS STAGED STARTUP FAIL: ",what)

func _run() -> void:
	var fixture := "user://desktop-staged-startup-"+str(Time.get_ticks_usec())
	# Start from a real, dry non-hub location in the current native topology.
	var world := World.new()
	world.expansion_mode=1
	root.add_child(world)
	var field := world.site_map(0)+Vector2(0,-93)
	var checkpoint := world._world(field,world._rendered_height(field)+.08)
	world.free()
	check(Save.write(fixture,{"position":checkpoint,"health":79.0}),"fresh isolated checkpoint")
	var game := Game.instantiate()
	game._force_desktop_boot_staging = true
	game._force_world_entry_cover_for_test = true
	game._world_layout_override = 1
	game.campaign_save_path = fixture
	game.reward_save_path = fixture+".rewards"
	game.audio_settings_path = fixture+".audio"
	game.graphics_settings_path = fixture+".graphics"
	var started_at := Time.get_ticks_usec()
	root.add_child(game)
	var initial_usec := Time.get_ticks_usec()-started_at
	check(game.has_node("DesktopStartup") and game.arena==null and not game.is_processing()
		and not game.is_physics_processing(),"the progress cover exists before procedural work or input")
	var stages := {}
	var sample_count := 0
	var survey_frames := 0
	var ship_assembly_frames := 0
	var title_survey_frames := 0
	var title_before_controls: ImageTexture
	for i in 640:
		if not is_instance_valid(game._desktop_boot_layer):
			break
		if is_instance_valid(game._desktop_boot_status):
			var stage: String = game._desktop_boot_status.text
			stages[stage] = true
			if is_instance_valid(game.arena) and is_instance_valid(game.arena.open_world):
				var ship: Node3D = game.arena.open_world.base
				if is_instance_valid(ship) and ship._assembling:
					ship_assembly_frames += 1
					check(not ship._built and game.player==null and not game.arena.open_world.initialized,
						"partial ship is neither registered as finished nor exposed to a player")
			if stage=="Surveying travel waypoints":
				survey_frames += 1
				check(not game.player.active and not game.is_physics_processing(),
					"the atlas is not exposed while the native relay survey is staged")
			if stage=="Preparing the title screen":
				title_survey_frames += 1
				title_before_controls = game.arena.open_world._title_survey
				check(not game.is_processing() and not game.player.active and not is_instance_valid(game._title_screen),
					"the existing cover guards the orbital survey before title controls are created")
		sample_count += 1
		await process_frame
	check(sample_count>=8 and stages.has("Building Providence 3") and stages.has("Streaming the landing area"),
		"native window receives frame boundaries during actual staged loading")
	check(ship_assembly_frames>=12 and game.arena.open_world.base._built
		and game.arena.open_world.base._new_hub._track_dome_body.collision_layer==1,
		"covered ship assembly spans multiple frames and finishes with real track collision")
	check(survey_frames>0 and not game.waypoint_towers.records().is_empty()
		and game.waypoint_towers.is_physics_processing(),
		"native startup stages the relay survey and restores streaming after registration")
	check(not is_instance_valid(game._desktop_boot_layer) and game.is_processing() and game.is_physics_processing()
		and not root.disable_3d,"progress cover removed and normal rendering and input restored")
	var button: Button = game._title_screen.buttons["PlayCampaign"]
	check(not button.disabled and game.play_button.text=="CONTINUE" and not game.playing,
		"normal title becomes interactive only when its saved view is ready")
	var basin: Node3D = game.arena.open_world
	var survey: ImageTexture = game._title_screen.solar.survey
	check(title_survey_frames>=2 and survey!=null and survey.get_size()==Vector2(48,48)
		and survey==title_before_controls
		and survey==basin.title_survey_texture()
		and game._title_screen.solar.bodies[0].material_override.get_shader_parameter(&"basin_survey")==survey,
		"the completed title material reuses the staged and cached exact map without rebaking")
	check(basin.windows_expansion_enabled(),"the real expanded topology is used for cold Continue")
	var center: Vector2i = basin._cell(field)
	var present := 0
	for y in range(-World.WALK_RADIUS,World.WALK_RADIUS+1):
		for x in range(-World.WALK_RADIUS,World.WALK_RADIUS+1):
			var key := center+Vector2i(x,y)
			if basin._valid_cell(key) and basin.chunks.has(key) and basin.colliders.has(key):
				present += 1
	check(present==(2*World.WALK_RADIUS+1)**2,"entire walking ring collides before the title is released")
	button.pressed.emit()
	var entry_cover: CanvasLayer = game.get_node_or_null("DesktopWorldEntry")
	check(game._world_entry_loading and is_instance_valid(entry_cover) and not game.playing
		and not root.disable_3d and game._loading_report_context()=="World Entry / Loading",
		"Continue presents an opaque independent cover before changing the player")
	button.pressed.emit()
	check(game.get_node_or_null("DesktopWorldEntry")==entry_cover,"a second click never creates another entry")
	var entry_frames := 0
	var drew_destination_under_cover := false
	for i in 120:
		if not game._world_entry_loading:
			break
		if game.playing:
			drew_destination_under_cover = true
			check(not game.player.active and not game.capture_confirmed and not root.disable_3d,
				"covered deployment holds player controls but keeps the renderer alive")
		entry_frames += 1
		await process_frame
	check(entry_frames>=5 and drew_destination_under_cover and not game._world_entry_loading
		and not game._boot_report_busy and not is_instance_valid(game._desktop_boot_layer),
		"destination draws under cover and normal reporting and control resume")
	check(game.playing and game.player.global_position.distance_to(checkpoint)<.09 and game.player.health==79.,
		"real Continue restores exact position and health")
	print("WINDOWS STAGED STARTUP: first cover usec=",initial_usec," stages=",stages.keys()," shown frames=",sample_count," colliding tiles=",present," world-entry frames=",entry_frames)
	game.free()
	Save.clear([fixture,fixture+".rewards",fixture+".audio",fixture+".graphics"])
	if bad==0:
		print("CRACKSHOT WINDOWS STAGED STARTUP PASS")
	quit(int(bad>0))
