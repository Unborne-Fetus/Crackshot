extends SceneTree
const GAME := preload("res://main.tscn")
const Utility := preload("res://scripts/field_utility.gd")
const TEST_CONFIG := "user://qa_audio_volume_reset.cfg"
var failures := 0

func _initialize() -> void:
	call_deferred("_run")

func check(ok: bool, detail: String) -> void:
	if not ok:
		failures+=1
		printerr("AUDIO VOLUME RESET FAIL: ",detail)

func _run() -> void:
	DirAccess.remove_absolute(TEST_CONFIG)
	var buses: Array[StringName] = [&"Master",&"Music",&"SFX"]
	var saved := {}
	for bus: StringName in buses:
		var index := AudioServer.get_bus_index(bus)
		if index<0:
			printerr("Missing audio bus ",bus)
			quit(1)
			return
		saved[bus]=[AudioServer.get_bus_volume_db(index),AudioServer.is_bus_mute(index)]
	var game = GAME.instantiate()
	game.audio_settings_path=TEST_CONFIG
	root.add_child(game)
	await process_frame
	game.options_button.pressed.emit()
	game._volume_sliders[&"Master"].value=52
	game._volume_sliders[&"Music"].value=0
	game._volume_sliders[&"SFX"].value=37
	check(AudioServer.is_bus_mute(AudioServer.get_bus_index(&"Music")),"music muted independently")
	check(not AudioServer.is_bus_mute(AudioServer.get_bus_index(&"Master")),"master remains audible")
	check(is_equal_approx(AudioServer.get_bus_volume_db(AudioServer.get_bus_index(&"SFX")),linear_to_db(.37)),"effects keep independent gain")
	game.surface_wear_check.button_pressed=false
	game._utility_selected=Utility.RADIO
	game._save_settings()
	game.options_card.get_node("ResetAudio").pressed.emit()
	var cfg := ConfigFile.new()
	check(cfg.load(TEST_CONFIG)==OK,"reset saved settings")
	for bus: StringName in buses:
		var index := AudioServer.get_bus_index(bus)
		check(game._volume_sliders[bus].value==100 and game._volume_labels[bus].text=="100%","control and label reset: "+String(bus))
		check(not AudioServer.is_bus_mute(index) and absf(AudioServer.get_bus_volume_db(index))<.001,"real bus reset: "+String(bus))
		check(cfg.get_value("audio",String(bus).to_lower(),-1)==100,"persisted reset: "+String(bus))
	check(cfg.get_value("world","surface_wear",true)==false,"unrelated preference preserved")
	check(cfg.get_value("controls","field_utility",-1)==Utility.RADIO,"audio reset preserves equipped utility preference")
	game._utility_selected=Utility.FLASHLIGHT
	game._load_audio_settings()
	check(game._utility_selected==Utility.RADIO,"loading preferences restores radio selection without activating it")
	cfg.set_value("controls","field_utility",99)
	cfg.save(TEST_CONFIG)
	game._load_audio_settings()
	check(game._utility_selected==Utility.FLASHLIGHT,"invalid utility selection falls back to flashlight")
	cfg.erase_section_key("controls","field_utility")
	cfg.save(TEST_CONFIG)
	game._utility_selected=Utility.BINOCULARS
	# Missing preference is the legacy default on a new boot.
	game._utility_selected=Utility.FLASHLIGHT
	game._load_audio_settings()
	check(game._utility_selected==Utility.FLASHLIGHT,"legacy config retains default tool")
	game.free()
	for bus: StringName in buses:
		var index := AudioServer.get_bus_index(bus)
		AudioServer.set_bus_volume_db(index,saved[bus][0])
		AudioServer.set_bus_mute(index,saved[bus][1])
	DirAccess.remove_absolute(TEST_CONFIG)
	if failures==0:
		print("CRACKSHOT AUDIO VOLUME RESET PASS")
	quit(int(failures>0))
