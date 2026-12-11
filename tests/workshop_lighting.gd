extends SceneTree
## Prevent the underground gallery camera from using Basin height fog
## after campaign zone synchronization, including the actual Pause path.
const Game := preload("res://main.tscn")
const FieldAudio := preload("res://scripts/field_audio.gd")
var _failed := false

func _initialize() -> void:
	call_deferred("_run")

func _check(ok: bool, what: String) -> void:
	if not ok:
		_failed = true
		printerr("WORKSHOP LIGHTING FAIL: ",what)

func _pose(game: Node3D, at: Vector3, yaw: float) -> void:
	game.player.relocate_player(at)
	game.player.rotation.y = yaw
	game.player._pitch = 0.0
	game.player._head.rotation.x = 0.0
	game.player._reset_view_samples()

func _capture(suffix: String) -> void:
	var dir := OS.get_environment("CRACKSHOT_WORKSHOP_CAPTURE")
	if dir.is_empty() or DisplayServer.get_name()=="headless":
		return
	for frame in 3:
		await process_frame
	await RenderingServer.frame_post_draw
	root.get_texture().get_image().save_png(dir.path_join(suffix+".png"))

func _wait_ride(game: Node3D, expected_direction: int) -> void:
	var heard := false
	for frame in 480:
		if not game._workshop_transit:
			_check(heard, "normal route started directional cabin drive")
			for cabin: Node3D in [game._workshop_top_lift,game._workshop_lower_lift]:
				if is_instance_valid(cabin):
					var drive := cabin.get_node_or_null("CabinTravelDrive") as AudioStreamPlayer3D
					_check(drive==null or not drive.playing,"arrival leaves no active cabin motor")
			return
		var riding: Node3D = game._workshop_ride_station
		if is_instance_valid(riding):
			var drive := riding.get_node_or_null("CabinTravelDrive") as AudioStreamPlayer3D
			if is_instance_valid(drive) and drive.playing:
				heard = true
				_check((drive.pitch_scale-1.)*expected_direction>0.
					and not riding.doors_fully_open(),"live drive matches ride direction while doors are closed")
		await physics_frame
	_check(false,"Workshop transfer finished")

func _press_escape(game: Node3D) -> void:
	var event := InputEventKey.new()
	event.physical_keycode = KEY_ESCAPE
	event.keycode = KEY_ESCAPE
	event.pressed = true
	game._input(event)

func _run() -> void:
	var game: Node3D = Game.instantiate()
	game.campaign_save_path="user://qa_workshop_lighting_%s.cfg"%OS.get_process_id()
	game.reward_save_path=game.campaign_save_path+".rewards"
	root.add_child(game)
	await process_frame
	for frame in 1000:
		if is_instance_valid(game._workshop_button):
			break
		await process_frame
	FieldAudio.allow_headless_preview = true
	game._workshop_button.pressed.emit()
	await _wait_ride(game,-1)
	var workshop: Node3D = game._surface_workshop
	_check(is_instance_valid(workshop) and game.playing,"actual title button opens the underground galleries")
	if not is_instance_valid(workshop):
		quit(1)
		return
	game._apply_capture_state(1.,true)
	var lighting: Environment = game.arena._atmosphere
	var mode_before: int = game.current_range
	_check(not lighting.fog_enabled and is_zero_approx(lighting.fog_height_density),"no Basin fog on entry")
	var models_at := workshop.to_global(Vector3(-minf(18.0,workshop._wing_depths[3]-2.0),.14,0.))
	_pose(game,models_at,-PI*.5)
	_check(game.arena.zone_at(models_at)==game.arena.RangeId.WORLD,"regression witness: underground gallery overlaps geographic WORLD")
	await _capture("models-before")
	for material: bool in [false,true]:
		var gallery: String = "materials" if material else "models"
		if material:
			_pose(game,workshop.materials_gallery.entry_position(),workshop.materials_gallery.global_rotation.y)
			game._tick_surface_workshop()
			_check(game._materials_workshop(),"physical Materials gallery entered")
		_press_escape(game)
		_check(not game.playing and is_instance_valid(game._surface_workshop),"Pause retains "+gallery)
		_check(not lighting.fog_enabled and is_zero_approx(lighting.fog_height_density),"Pause cannot apply below-terrain fog to "+gallery)
		_check(game.current_range==mode_before,"Workshop Pause does not overwrite campaign zone")
		game.play_button.pressed.emit()
		game._apply_capture_state(1.,true)
		await process_frame
		_check(game.playing and not lighting.fog_enabled and is_zero_approx(lighting.fog_height_density),"Resume stays clear in "+gallery)
		await _capture(gallery+"-resumed")
	_press_escape(game)
	game.main_menu_button.pressed.emit()
	await _wait_ride(game,1)
	FieldAudio.allow_headless_preview = false
	_check(not is_instance_valid(game._surface_workshop),"normal Leave Workshop restores campaign rendering")
	var at: Vector3 = game.arena.open_world.base._new_hub.to_global(Vector3(0,95,0))
	game._sync_zone_view(at,game.arena.RangeId.WORLD)
	_check(lighting.fog_enabled and lighting.fog_height_density>0.0,"real-world Basin fog is restored after leaving Workshop")
	if not _failed:
		print("CRACKSHOT WORKSHOP LIGHTING PASS: actual title elevator directional drive, Models and Materials Pause/Resume, Basin fog restored")
	game.free()
	quit(int(_failed))
