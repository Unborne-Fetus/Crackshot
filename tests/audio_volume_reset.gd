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
	var art := game.options_card.get_node("HeldArtPreview") as OptionButton
	check(art.selected==2 and not game.arsenal._held_art_large_sidearm and game.arsenal._held_art_large_sniper,
		"a fresh profile defaults to Farline 1.75x only")
	art.select(1)
	art.item_selected.emit(1)
	check(game.arsenal._held_art_large_sidearm and not game.arsenal._held_art_large_sniper,
		"the live Options control selects only the sidearm presentation")
	art.select(3)
	art.item_selected.emit(3)
	check(game.arsenal._held_art_large_sidearm and game.arsenal._held_art_large_sniper,
		"both large art choices take effect through Options")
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
	check(cfg.get_value("presentation","held_art",0)==3,"audio reset retains held-art preference")
	game._held_art_changed(0)
	check(not game.arsenal._held_art_large_sidearm and not game.arsenal._held_art_large_sniper,
		"returning to Standard restores normal presentation")
	game._load_audio_settings()
	check(game._held_art_preset==0 and not game.arsenal._held_art_large_sidearm and not game.arsenal._held_art_large_sniper,
		"an explicit Standard opt-out survives a reload")
	cfg.save(TEST_CONFIG)
	game._load_audio_settings()
	check(game.arsenal._held_art_large_sidearm and game.arsenal._held_art_large_sniper,"both held-art preferences survive config reload")
	cfg.set_value("presentation","held_art",91)
	cfg.save(TEST_CONFIG)
	game._load_audio_settings()
	check(game._held_art_preset==2 and not game.arsenal._held_art_large_sidearm and game.arsenal._held_art_large_sniper,
		"invalid held-art preference safely restores the Farline default")
	cfg.erase_section_key("presentation","held_art")
	cfg.save(TEST_CONFIG)
	game._load_audio_settings()
	check(game._held_art_preset==2 and not game.arsenal._held_art_large_sidearm and game.arsenal._held_art_large_sniper,
		"an existing profile without a held-art key receives the Farline default")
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
