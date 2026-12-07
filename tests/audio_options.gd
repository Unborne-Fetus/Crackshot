extends SceneTree

const GAME := preload("res://main.tscn")
const TEST_CONFIG := "user://qa_audio_options.cfg"
var failures := 0

func _initialize() -> void:
	call_deferred("_run")

func _expect(ok: bool,detail: String) -> void:
	if not ok:
		failures += 1
		printerr("AUDIO OPTIONS FAIL: ",detail)

func _game() -> Node:
	var game := GAME.instantiate()
	game.audio_settings_path = TEST_CONFIG
	root.add_child(game)
	return game

func _run() -> void:
	DirAccess.remove_absolute(TEST_CONFIG)
	var master := AudioServer.get_bus_index(&"Master")
	var original_gain := AudioServer.get_bus_volume_db(master)
	var original_mute := AudioServer.is_bus_mute(master)
	var game = _game()
	await process_frame
	_expect(game._title_screen.visible and not game.menu_card.visible and not game.options_card.visible,"starts at main menu")
	game._title_screen.buttons["TitleOptions"].pressed.emit()
	_expect(game.options_card.visible and not game.menu_card.visible and not game.playing and game.volume_slider.has_focus(),"Options opens from main menu and focuses slider")
	game.volume_slider.value = 40
	_expect(game._volume_labels[&"Master"].text=="40%" and is_equal_approx(AudioServer.get_bus_volume_db(master),linear_to_db(0.4)) and not AudioServer.is_bus_mute(master),"40% changes real Master audio gain and label")
	game.volume_slider.value = 0
	_expect(AudioServer.is_bus_mute(master),"0% mutes the actual audio bus")
	game.volume_slider.value = 73
	for action: StringName in [&"crouch",&"sprint",&"aim"]:
		_expect(not game.control_toggle_buttons[action].button_pressed,"default is hold for "+String(action))
		game.control_toggle_buttons[action].button_pressed = true
	_expect(game.player.toggle_crouch_enabled and game.player.toggle_sprint_enabled,"movement modes reach the live player")
	game.options_card.get_node("OptionsBack").pressed.emit()
	_expect(not game.options_card.visible and game._title_screen.visible and game._title_screen.buttons["TitleOptions"].has_focus(),"Back returns to the menu without deploying")
	game._start(false)
	game._apply_capture_state(1.0,true)
	Input.action_press(&"crouch")
	await physics_frame
	await physics_frame
	Input.action_release(&"crouch")
	await physics_frame
	await physics_frame
	_expect(game.player.is_crouched,"toggle crouch stays on after releasing the button")
	Input.action_press(&"crouch")
	await physics_frame
	await physics_frame
	Input.action_release(&"crouch")
	_expect(not game.player.is_crouched,"second crouch press clears the latch")
	Input.action_press(&"move_forward")
	Input.action_press(&"sprint")
	await physics_frame
	await physics_frame
	Input.action_release(&"sprint")
	await physics_frame
	await physics_frame
	_expect(game.player.is_sprinting,"toggle sprint stays on while moving after releasing Shift")
	Input.action_release(&"move_forward")
	var aim_click := InputEventMouseButton.new()
	aim_click.button_index = MOUSE_BUTTON_RIGHT
	aim_click.pressed = true
	game._input(aim_click)
	_expect(game._wants_aim(),"right click enables toggle aim")
	aim_click.pressed = false
	game._input(aim_click)
	_expect(game._wants_aim(),"releasing right click does not unset toggle aim")
	aim_click.pressed = true
	game._input(aim_click)
	_expect(not game._wants_aim(),"second right click clears aim")
	game._pause(false)
	game.options_button.pressed.emit()
	_expect(game.options_card.visible and not game.playing and not game.player.active,"Options also opens from pause without reactivating gameplay")
	var escape := InputEventKey.new()
	escape.physical_keycode = KEY_ESCAPE
	escape.pressed = true
	game._input(escape)
	_expect(not game.options_card.visible and game.menu_card.visible and not game.playing and game.play_button.text=="RESUME","Escape returns to pause without resuming")
	game.free()
	game = _game()
	await process_frame
	_expect(game.volume_slider.value==73 and game._volume_labels[&"Master"].text=="73%" and is_equal_approx(AudioServer.get_bus_volume_db(master),linear_to_db(0.73)),"slider, display and gain restore on reload")
	_expect(game.player.toggle_crouch_enabled and game.player.toggle_sprint_enabled and game.control_toggle_buttons[&"aim"].button_pressed,"all three choices save and reload")
	game.free()
	AudioServer.set_bus_mute(master,original_mute)
	AudioServer.set_bus_volume_db(master,original_gain)
	DirAccess.remove_absolute(TEST_CONFIG)
	if failures==0:
		print("CRACKSHOT AUDIO OPTIONS PASS: master gain and mute, saved hold/toggle controls, Back/Escape")
	quit(0 if failures==0 else 1)
