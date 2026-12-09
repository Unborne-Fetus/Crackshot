extends SceneTree

const Game := preload("res://main.tscn")
const Mobile := preload("res://scripts/mobile_touch.gd")
const Optics := preload("res://scripts/field_binoculars.gd")
const State := "user://qa_workshop_optics.cfg"

func _initialize() -> void:
	call_deferred("_run")

func _key(code: Key) -> void:
	var event := InputEventKey.new()
	event.keycode = code
	event.physical_keycode = code
	event.pressed = true
	root.push_input(event,true)
	event = event.duplicate()
	event.pressed = false
	root.push_input(event,true)

func _wheel(button: MouseButton) -> void:
	var event := InputEventMouseButton.new()
	event.button_index = button
	event.pressed = true
	root.push_input(event,true)
	event = event.duplicate()
	event.pressed = false
	root.push_input(event,true)

func _touch(pad: CanvasLayer, id: int, action: StringName) -> void:
	var at: Vector2 = pad._regions[action][0]
	var event := InputEventScreenTouch.new()
	event.index = id
	event.position = at
	event.pressed = true
	root.push_input(event,true)
	event = event.duplicate()
	event.pressed = false
	root.push_input(event,true)

func _wait_workshop_transfer(game: Node3D) -> void:
	for _frame in 240:
		if not game._workshop_transit:
			break
		await physics_frame
	assert(not game._workshop_transit,"workshop elevator transfer finishes within four physics seconds")


func _run() -> void:
	var game: Node3D = Game.instantiate()
	game.campaign_save_path = State
	game.reward_save_path = State+".rewards"
	root.add_child(game)
	await process_frame
	var original_pose: Vector3 = game.player.global_position
	var original_tool: int = game._utility_selected
	var original_rifle: int = game.rifle_zoom_index
	var original_slot: int = game.arsenal.slot
	game._binoculars_step = 4
	game._workshop_button.pressed.emit()
	await _wait_workshop_transfer(game)
	game.player.relocate_player(game._surface_workshop.materials_gallery.entry_position())
	game._apply_capture_state(1.,true)
	game._tick_surface_workshop()
	await process_frame
	assert(not game.arsenal.active and not game._binoculars_active and game._can_use_binoculars())
	assert(game.navigation_hint.text.contains("H: OPTICS"))
	_key(KEY_H)
	assert(game._binoculars_active and game.arsenal.observing and not game.arsenal.active)
	assert(is_equal_approx(game.player.aim_fov,Optics.fov(game.player.base_fov,0,true)))
	_key(KEY_Z)
	_wheel(MOUSE_BUTTON_WHEEL_UP)
	assert(game._workshop_optics_step==2 and game._binoculars_step==4)
	for i: int in 8:
		_wheel(MOUSE_BUTTON_WHEEL_UP)
	assert(game._workshop_optics_step==Optics.INSPECTION_STEPS.size()-1)
	var target: float = game.player.aim_fov
	game.player._update_camera(1./60.)
	game.player._process(2.)
	assert(is_equal_approx(game.player.camera.fov,target),"camera actually renders the narrower view")
	assert(is_equal_approx(game.player.camera.far,200.),"inspection leaves the local render budget unchanged")
	_key(KEY_Z)
	assert(game._workshop_optics_step==0)
	_key(KEY_M)
	assert(game._workshop_directory_open() and not game._binoculars_active and not game.arsenal.observing)
	_key(KEY_H)
	_wheel(MOUSE_BUTTON_WHEEL_UP)
	assert(game._workshop_directory_open() and not game._binoculars_active and game._workshop_optics_step==0)
	_key(KEY_2)
	assert(not game._workshop_directory_open() and not game.atlas.visible)
	_key(KEY_H)
	assert(game._binoculars_active)
	var onsite: Vector3 = game.player.global_position
	_key(KEY_ESCAPE)
	assert(not game.playing and not game.player.observation_fov and game.player.aim_fov==0.)
	assert(game.player.global_position.is_equal_approx(onsite))
	_key(KEY_ESCAPE)
	game._apply_capture_state(1.,true)
	assert(game._binoculars_active and game.player.observation_fov)
	_key(KEY_ESCAPE)
	game.main_menu_button.pressed.emit()
	await _wait_workshop_transfer(game)
	assert(game.player.global_position.is_equal_approx(original_pose))

	var touch := Mobile.new()
	game.add_child(touch)
	touch.setup(game.player,func(): game._pause(false),game._touch_map_button,game.arsenal,
		game._move_gear_wheel,game._toggle_binoculars,game._cycle_observation_zoom)
	game.touch_controls = touch
	game.touch_mode = true
	for models: bool in [true,false]:
		game._enter_surface_workshop(models)
		game._apply_capture_state(1.,true)
		game._tick_surface_workshop()
		assert(touch._gameplay and touch._region_allowed(&"binoculars") and not touch._region_allowed(&"cycle_zoom"))
		assert(touch._region_allowed(&"atlas")==not models)
		_touch(touch,5,&"binoculars")
		assert(game._binoculars_active and touch._region_allowed(&"cycle_zoom") and not game.arsenal.active)
		var wide: float = game.player.aim_fov
		_touch(touch,6,&"cycle_zoom")
		assert(game._workshop_optics_step==1 and game.player.aim_fov<wide)
		_touch(touch,5,&"binoculars")
		assert(not game._binoculars_active and not touch._region_allowed(&"cycle_zoom"))
		_touch(touch,5,&"binoculars")
		if not models:
			_touch(touch,7,&"atlas")
			assert(game._workshop_directory_open() and not game._binoculars_active and not touch._gameplay)
			game._workshop_bank_choices[0].pressed.emit()
			game._tick_surface_workshop()
			assert(touch._gameplay and not game._workshop_directory_open())
		_touch(touch,8,&"pause")
		assert(not game.playing and not game._binoculars_active and touch._workshop and not touch._gameplay)
		game.main_menu_button.pressed.emit()
		await _wait_workshop_transfer(game)
		assert(not touch._workshop and game.player.global_position.is_equal_approx(original_pose) and game._workshop_optics_step==0)
		await process_frame
	assert(not game.arsenal.observing and game._utility_selected==original_tool)
	assert(game._binoculars_step==4 and game.rifle_zoom_index==original_rifle and game.arsenal.slot==original_slot)
	assert(not FileAccess.file_exists(State) and not FileAccess.file_exists(State+".rewards"))
	game.free()
	print("CRACKSHOT WORKSHOP OPTICS PASS: real keyboard and touch inspection in both rooms, lens FOV, safe bank routing, no campaign changes")
	quit()
