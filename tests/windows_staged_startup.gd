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
	for i in 640:
		if not is_instance_valid(game._desktop_boot_layer):
			break
		if is_instance_valid(game._desktop_boot_status):
			stages[game._desktop_boot_status.text] = true
		sample_count += 1
		await process_frame
	check(sample_count>=8 and stages.has("Building Meridian") and stages.has("Streaming the landing area"),
		"native window receives frame boundaries during actual staged loading")
	check(not is_instance_valid(game._desktop_boot_layer) and game.is_processing() and game.is_physics_processing()
		and not root.disable_3d,"progress cover removed and normal rendering and input restored")
	var button: Button = game._title_screen.buttons["PlayCampaign"]
	check(not button.disabled and game.play_button.text=="CONTINUE" and not game.playing,
		"normal title becomes interactive only when its saved view is ready")
	var basin: Node3D = game.arena.open_world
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
	check(game.playing and game.player.global_position.distance_to(checkpoint)<.09 and game.player.health==79.,
		"real Continue restores exact position and health")
	print("WINDOWS STAGED STARTUP: first cover usec=",initial_usec," stages=",stages.keys()," shown frames=",sample_count," colliding tiles=",present)
	game.free()
	Save.clear([fixture,fixture+".rewards",fixture+".audio",fixture+".graphics"])
	if bad==0:
		print("CRACKSHOT WINDOWS STAGED STARTUP PASS")
	quit(int(bad>0))
