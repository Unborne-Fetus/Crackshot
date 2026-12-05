extends SceneTree

const GAME := preload("res://main.tscn")
const RADIO := preload("res://scripts/field_radio.gd")
var failures := 0
var settings_path := "user://qa-preferences-%d.cfg" % Time.get_ticks_usec()

func _initialize() -> void:
	call_deferred("_run")

func check(ok: bool, description: String) -> void:
	if not ok:
		failures += 1
		printerr("PLAYER PREFERENCES FAIL: ", description)

func fixture() -> Node:
	var game := GAME.instantiate()
	game.audio_settings_path = settings_path
	game.graphics_settings_path = settings_path+".graphics"
	game.campaign_save_path = settings_path+".campaign"
	game.reward_save_path = settings_path+".rewards"
	root.add_child(game)
	return game

func _run() -> void:
	var legacy := ConfigFile.new()
	legacy.set_value("audio","master",75)
	check(legacy.save(settings_path)==OK,"legacy preferences fixture")
	var game := fixture()
	var wear: RefCounted = game._surface_age
	var levels: Dictionary = game._volume_levels
	check(wear.enabled and levels=={&"Master":75,&"Music":100,&"SFX":100},"legacy installs retain original behavior")
	var seen: Array[float] = []
	wear.hub_wear_changed.connect(func(value: float): seen.append(value))
	wear.restore(1350,900)
	game.options_button.pressed.emit()
	var card: Panel = game.options_card
	var master := card.get_node("MasterVolume") as HSlider
	var music := card.get_node("MusicVolume") as HSlider
	var effects := card.get_node("EffectsVolume") as HSlider
	var toggle := card.get_node("SurfaceWear") as CheckButton
	check(card.visible and master.has_focus() and toggle.button_pressed,"default-on wear switch and three volume controls in options")
	check(effects.position.y+effects.size.y<toggle.position.y and toggle.position.y+toggle.size.y<card.get_node("OptionsBack").position.y,"wear control is not clipped or overlapped")
	toggle.button_pressed = false
	wear.advance(.25,true)
	check(wear.factor()==0.0 and wear.hub_visual_factor()==0.0 and seen.back()==0.0,"switch immediately clears visual wear including live glass")
	check(is_equal_approx(wear.seconds,1350.0) and is_equal_approx(wear.hub_seconds,900.0),"option pauses rather than deletes existing wear")
	var m := AudioServer.get_bus_index(&"Master")
	var mus := AudioServer.get_bus_index(&"Music")
	var sfx := AudioServer.get_bus_index(&"SFX")
	check(m>=0 and mus>=0 and sfx>=0,"project registers all mixer buses")
	if mus>=0 and sfx>=0:
		music.value = 0
		effects.value = 40
		check(AudioServer.is_bus_mute(mus) and not AudioServer.is_bus_mute(sfx) and not AudioServer.is_bus_mute(m),"muting music preserves sound effects and master")
		check(is_equal_approx(AudioServer.get_bus_volume_db(sfx),linear_to_db(.4)),"effects use independent gain")
		check(AudioServer.get_bus_send(sfx)==&"Master" and AudioServer.get_bus_send(mus)==&"Master","master affects both channels")
		game.arsenal._build_audio(true)
		check(game.player._step_audio.bus==&"SFX" and game.arsenal._sound.bus==&"SFX","real movement and weapons use effects bus")
		var radio := RADIO.new()
		root.add_child(radio)
		check(AudioServer.get_bus_send(AudioServer.get_bus_index(radio.bus))==&"Music","working radio filter routes through music control")
		radio.queue_free()
	game.queue_free()
	await process_frame
	game = fixture()
	wear = game._surface_age
	check(not wear.enabled and not game.surface_wear_check.button_pressed and game._volume_levels=={&"Master":75,&"Music":0,&"SFX":40},"toggle and both mixer levels persist independently")
	wear.restore(1350,900)
	game.surface_wear_check.button_pressed = true
	check(is_equal_approx(wear.factor(),.5) and is_equal_approx(wear.hub_visual_factor(),1.0/3.0),"reenabling restores accrued cosmetic wear")
	game.queue_free()
	await process_frame
	for suffix in ["",".graphics",".campaign",".rewards"]:
		DirAccess.remove_absolute(settings_path+suffix)
	if failures==0:
		print("CRACKSHOT PLAYER PREFERENCES OK")
	quit(failures)
