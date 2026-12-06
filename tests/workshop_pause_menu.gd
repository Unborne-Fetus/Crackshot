extends SceneTree
const Game := preload("res://main.tscn")
const Upper := preload("res://scripts/workshop_infrastructure_floor.gd")
const Notes := preload("res://scripts/changelog.gd")

func _initialize() -> void:
	call_deferred(&"_run")

func _action(game: Node,action: StringName) -> void:
	var event := InputEventAction.new()
	event.action = action
	event.pressed = true
	game._input(event)
	event.pressed = false
	game._input(event)

func _escape() -> InputEventKey:
	var key := InputEventKey.new()
	key.keycode = KEY_ESCAPE
	key.physical_keycode = KEY_ESCAPE
	key.pressed = true
	return key

func _start_button() -> InputEventJoypadButton:
	var tap := InputEventJoypadButton.new()
	tap.pressed = true
	tap.button_index = JOY_BUTTON_START
	return tap

func _run() -> void:
	var notes := Notes.parse("## Field Test 2 (v0.2.0)\n- First change. Extra detail.\n## Field Test 2 (v0.2.0)\n- First change. Extra detail.\n- Second change. Full text.\n## Field Test 3 (v0.3.0)\n- Future.", "0.2.0")
	assert(notes.size()==1 and notes[0].lines.size()==2 and notes[0].body.contains("Extra detail.") and not notes[0].summary.contains("Extra detail."))
	var game = Game.instantiate()
	var save_path := "user://workshop-pause-qa-%d.cfg"%OS.get_process_id()
	game.campaign_save_path = save_path
	game.reward_save_path = save_path+".rewards"
	root.add_child(game)
	await process_frame
	var location: Vector3 = game.player.global_position
	var rotation: Vector3 = game.player.rotation
	for models in [false,true]:
		game._enter_surface_workshop(models)
		game._apply_capture_state(1.,true)
		var room = game._surface_workshop
		var radio: AudioStreamPlayer = game._utility_radio
		radio.stop_station()
		var selected: int = game._utility_selected
		_action(game,&"field_utility")
		assert(radio.tuned and not radio.manually_paused and not game.utility_wheel.visible and not game.arsenal.active)
		assert(game._utility_selected==selected,"workshop radio does not change campaign tool selection")
		for i in 4:
			await process_frame
		assert(radio.is_audible(),"workshop starts radio through the existing local transport")
		var first: int = radio.track_index
		_action(game,&"field_radio_next")
		assert(radio.track_index!=first,"workshop skip advances the shuffled station")
		_action(game,&"field_utility")
		assert(radio.manually_paused,"second press pauses radio")
		_action(game,&"field_utility")
		assert(not radio.manually_paused,"third press resumes radio")
		radio.stop_station()
		if models:
			var ladder := room.get_node("InfrastructureLadder") as Marker3D
			game.player.relocate_player(ladder.global_position+Vector3(0,Upper.HEIGHT+.07,-1.74))
		else:
			game.player.relocate_player(room.bank_landing(4))
		game.player.rotation.y = .81
		game.player._pitch = -.2
		game.player._head.rotation.x = -.2
		game._toggle_binoculars()
		game._step_observation_zoom(2)
		var target: Vector3 = game.player.global_position
		var zoom: float = game.player.aim_fov
		var lens_step: int = game._workshop_optics_step
		game._input(_start_button() if models else _escape())
		assert(game._surface_workshop==room and not game.playing and game.menu_card.visible)
		assert(game.main_menu_button.text=="LEAVE WORKSHOP" and not game.save_button.visible and not game.clear_save_button.visible)
		assert(not game._workshop_button.visible and not game._workshop_models_button.visible)
		assert(not game.player.active and not game.arsenal.active and not game.arena.is_physics_processing())
		var age: float = game._autosave_elapsed
		var position: Vector3 = game._last_saveable_spawn
		await physics_frame
		await process_frame
		assert(game._autosave_elapsed==age and game._last_saveable_spawn==position and not FileAccess.file_exists(save_path))
		assert(game.player.global_position.is_equal_approx(target) and is_equal_approx(game.player._pitch,-.2))
		game._changelog_menu_open.pressed.emit()
		assert(game._changelog_card.visible and not game.menu_card.visible)
		var was_full: bool = game._changelog_full
		game._changelog_detail.pressed.emit()
		assert(game._changelog_full!=was_full and game._changelog_card.visible)
		game._changelog_detail.pressed.emit()
		assert(game._changelog_full==was_full)
		game._input(_escape())
		assert(not game._changelog_card.visible and game.menu_card.visible and not game.playing)
		game.options_button.pressed.emit()
		assert(game.options_card.visible and not game.menu_card.visible)
		game.graphics_open.pressed.emit()
		assert(game.graphics_card.visible)
		game._input(_escape())
		assert(game.options_card.visible and not game.graphics_card.visible)
		game._input(_escape())
		assert(game.menu_card.visible and not game.options_card.visible)
		if models:
			game._input(_start_button())
		else:
			game.play_button.pressed.emit()
		game._apply_capture_state(1.,true)
		assert(game.playing and game._surface_workshop==room and game.player.active and not game.arsenal.active)
		assert(game._binoculars_active and game._workshop_optics_step==lens_step and is_equal_approx(game.player.aim_fov,zoom))
		assert(game.player.global_position.is_equal_approx(target) and is_equal_approx(game.player.rotation.y,.81))
		game._input(_escape())
		game.main_menu_button.pressed.emit()
		assert(not is_instance_valid(game._surface_workshop) and not game.started and not game.playing)
		assert(game.player.global_position.is_equal_approx(location) and game.player.rotation.is_equal_approx(rotation))
		assert(game._workshop_optics_step==0 and not game._binoculars_active and not FileAccess.file_exists(save_path))
	game.free()
	print("CRACKSHOT WORKSHOP PAUSE PASS: resume, options, changelog, controller Start, upper-floor return and no save")
	quit()
