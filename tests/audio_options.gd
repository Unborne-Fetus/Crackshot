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
	_expect(game.menu_card.visible and not game.options_card.visible,"starts at main menu")
	game.options_button.pressed.emit()
	_expect(game.options_card.visible and not game.menu_card.visible and not game.playing and game.volume_slider.has_focus(),"Options opens from main menu and focuses slider")
	game.volume_slider.value = 40
	_expect(game.volume_value.text=="40%" and is_equal_approx(AudioServer.get_bus_volume_db(master),linear_to_db(0.4)) and not AudioServer.is_bus_mute(master),"40% changes real Master audio gain and label")
	game.volume_slider.value = 0
	_expect(AudioServer.is_bus_mute(master),"0% mutes the actual audio bus")
	game.volume_slider.value = 73
	game.options_card.get_node("OptionsBack").pressed.emit()
	_expect(not game.options_card.visible and game.menu_card.visible and game.options_button.has_focus(),"Back returns to the menu without deploying")
	game._start(false)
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
	_expect(game.volume_slider.value==73 and game.volume_value.text=="73%" and is_equal_approx(AudioServer.get_bus_volume_db(master),linear_to_db(0.73)),"slider, display and gain restore on reload")
	game.free()
	AudioServer.set_bus_mute(master,original_mute)
	AudioServer.set_bus_volume_db(master,original_gain)
	DirAccess.remove_absolute(TEST_CONFIG)
	if failures==0:
		print("CRACKSHOT AUDIO OPTIONS PASS: main and pause, master gain and mute, Back/Escape, saved reload")
	quit(0 if failures==0 else 1)
