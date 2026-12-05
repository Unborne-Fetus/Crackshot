extends SceneTree
const Game := preload("res://main.tscn")
const Utility := preload("res://scripts/field_utility.gd")
const Catalogue := preload("res://scripts/field_radio_catalog.gd")
var bad := 0

func _initialize() -> void:
	call_deferred("_run")

func check(ok: bool,note: String) -> void:
	if not ok:
		bad += 1
		push_error("FIELD RADIO: "+note)

func key(game: Node,code: Key,down: bool = true) -> void:
	var event := InputEventKey.new()
	event.physical_keycode = code
	event.pressed = down
	game._input(event)

func frames(count: int) -> void:
	for i in count:
		await process_frame

func _run() -> void:
	var game := Game.instantiate()
	game.campaign_save_path = "user://field_radio_campaign.cfg"
	game.reward_save_path = "user://field_radio_rewards.cfg"
	game.audio_settings_path = "user://field_radio_audio.cfg"
	root.add_child(game)
	await frames(3)
	var radio: AudioStreamPlayer = game._utility_radio
	check(not radio.playing and not radio.tuned and not radio.autoplay and radio.stream==null,"front menu never loads or starts audio")
	check(radio.playback_type==AudioServer.PLAYBACK_TYPE_STREAM,"the compressed master is streamed to the mixer")
	check(Catalogue.TRACKS.size()==22,"the complete Vector Velocity catalogue is exposed")
	for i in Catalogue.TRACKS.size():
		var path := Catalogue.track_path(i)
		var track: AudioStreamOggVorbis
		if ResourceLoader.exists(path,"AudioStreamOggVorbis"):
			track = ResourceLoader.load(path,"AudioStreamOggVorbis",ResourceLoader.CACHE_MODE_IGNORE) as AudioStreamOggVorbis
		check(path.begins_with("res://") and track!=null and track.get_length()>60.0,"full track resides inside the game: "+str(Catalogue.TRACKS[i][0]))
	game._start(false)
	await frames(18)
	check(not radio.playing and radio.stream==null,"new deployment is silent and no track is loaded")
	key(game, KEY_E)
	game._update_utility_hold(game._utility_down_at+game.WHEEL_HOLD_MS+2)
	key(game, KEY_UP)
	key(game, KEY_E, false)
	check(game._utility_selected==Utility.RADIO and not radio.tuned and radio.stream==null,"hold E selects without loading a song")
	key(game, KEY_E)
	key(game, KEY_E, false)
	await frames(3)
	check(radio.tuned and radio.playing and radio.stream is AudioStreamOggVorbis and radio.bus==&"Master" and radio.volume_db<=-19.0,
		"quick E locally starts one full recording quietly")
	check(radio.find_children("*","HTTPRequest",true,false).is_empty() and game.radio_status_label.text.contains("Viva Las Vegas"),
		"radio never constructs network transport, shows the track playing from the bundle")
	game._master_volume = 0
	game._apply_master_volume()
	check(AudioServer.is_bus_mute(AudioServer.get_bus_index(&"Master")),"Master mute still governs radio")
	game._master_volume = 100
	game._apply_master_volume()
	game._pause(false)
	check(radio.tuned and radio.stream_paused,"game pause suspends playback without forgetting choice")
	game._start(false)
	await frames(18)
	check(radio.playing and not radio.stream_paused,"resume continues the same station")
	radio.stop()
	radio._next_track()
	await frames(2)
	check(radio.playing and radio.track_index==1 and game.radio_status_label.text.contains("Queen"),
		"after one track finishes the next full recording also plays locally")
	key(game, KEY_E)
	game._update_utility_hold(game._utility_down_at+game.WHEEL_HOLD_MS+2)
	key(game, KEY_LEFT)
	key(game, KEY_E, false)
	check(radio.tuned and game._utility_selected==Utility.FLASHLIGHT,"radio remains on when selecting a different tool")
	var event := InputEventAction.new()
	event.action = &"field_utility"
	event.pressed = true
	game._input(event)
	game._update_utility_hold(game._utility_down_at+game.WHEEL_HOLD_MS+2)
	game._move_gear_wheel(Vector2(0,-52))
	event.pressed = false
	game._input(event)
	check(game._utility_selected==Utility.RADIO and radio.tuned,"touch hold/drag still selects Radio")
	event.pressed = true
	game._input(event)
	event.pressed = false
	game._input(event)
	check(not radio.tuned and not radio.playing and radio.stream==null,"touch tap cuts the station")
	radio.toggle_station()
	radio.toggle_station()
	await frames(2)
	check(not radio.tuned and not radio.playing and radio.stream==null,"queued load cannot restart a station switched off")
	radio.toggle_station()
	await frames(2)
	game._pause(true)
	check(not radio.playing and not radio.tuned and radio.stream==null,"on death the station stops")
	if bad==0:
		print("CRACKSHOT FIELD RADIO PASS: all 22 complete recordings in the game pack, sequential offline playback, Master, touch, pause, and cutoff")
	quit(int(bad>0))
