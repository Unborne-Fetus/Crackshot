extends SceneTree
const Game := preload("res://main.tscn")
const Utility := preload("res://scripts/field_utility.gd")
const FieldRadio := preload("res://scripts/field_radio.gd")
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
	var speaker := AudioServer.get_bus_index(FieldRadio.SPEAKER_BUS)
	check(radio.tuned and radio.is_audible() and radio.stream is AudioStreamOggVorbis and radio.bus==FieldRadio.SPEAKER_BUS
		and radio.volume_db>=-7.0 and radio.volume_db<=-5.0,
		"quick E starts the louder full recording with mixer headroom")
	check(speaker>0 and AudioServer.get_bus_send(speaker)==&"Master" and AudioServer.get_bus_effect_count(speaker)==3
		and AudioServer.get_bus_effect(speaker,0) is AudioEffectHighPassFilter and AudioServer.get_bus_effect(speaker,1) is AudioEffectLowPassFilter
		and AudioServer.get_bus_effect(speaker,2) is AudioEffectEQ6,
		"distinct band-pass and presence lift through Master")
	check(radio.find_children("*","HTTPRequest",true,false).is_empty() and game.radio_status_label.text.contains("Viva Las Vegas") and game.radio_status_label.text.begins_with("J SKIP"),
		"radio never constructs network transport, shows the track playing from the bundle")
	game._master_volume = 0
	game._apply_master_volume()
	check(AudioServer.is_bus_mute(AudioServer.get_bus_index(&"Master")),"Master mute still governs radio")
	game._master_volume = 35
	game._apply_master_volume()
	check(not AudioServer.is_bus_mute(AudioServer.get_bus_index(&"Master")) and is_equal_approx(AudioServer.get_bus_volume_db(0),linear_to_db(.35)),
		"Master slider attenuates the radio speaker bus")
	game._master_volume = 100
	game._apply_master_volume()
	game._pause(false)
	check(radio.tuned and radio.stream_paused and not radio.is_audible(),"game pause suspends playback without forgetting choice")
	game._start(false)
	await frames(18)
	check(radio.playing and not radio.stream_paused,"resume continues the same station")
	radio.stop()
	radio._next_track()
	await frames(2)
	check(radio.playing and radio.track_index==1 and game.radio_status_label.text.contains("Queen"),
		"after one track finishes the next full recording also plays locally")
	key(game, KEY_J)
	check(radio.loading and radio.suppresses_ambient_weather(),"keyboard skip advances and keeps weather suppressed during the handoff")
	var repeat := InputEventKey.new()
	repeat.physical_keycode = KEY_J
	repeat.pressed = true
	repeat.echo = true
	game._input(repeat)
	await frames(2)
	check(radio.track_index==2 and radio.is_audible(),"one real J press advances exactly one song; echo does not")
	radio.track_index = Catalogue.TRACKS.size()-1
	var touch_skip := InputEventAction.new()
	touch_skip.action = &"field_radio_next"
	touch_skip.pressed = true
	game._input(touch_skip)
	await frames(2)
	check(radio.track_index==0 and radio.is_audible(),"touch skip uses the same action and wraps the local catalogue")
	key(game, KEY_E)
	game._update_utility_hold(game._utility_down_at+game.WHEEL_HOLD_MS+2)
	key(game, KEY_J)
	check(radio.track_index==0,"skip is blocked by the utility wheel")
	key(game, KEY_RIGHT)
	key(game, KEY_ESCAPE)
	key(game, KEY_E, false)
	check(radio.is_audible() and game._utility_selected==Utility.RADIO,"cancelled wheel leaves the station playing")
	key(game, KEY_E)
	game._update_utility_hold(game._utility_down_at+game.WHEEL_HOLD_MS+2)
	key(game, KEY_RIGHT)
	key(game, KEY_E, false)
	check(not radio.tuned and not radio.playing and radio.stream==null and game._utility_selected==Utility.BINOCULARS,
		"selecting binoculars cuts playback immediately instead of resuming automatically")
	key(game, KEY_E)
	key(game, KEY_E, false)
	check(game._binoculars_active and not radio.tuned,"binoculars can be used after the station turns off")
	key(game, KEY_E)
	key(game, KEY_E, false)
	var event := InputEventAction.new()
	event.action = &"field_utility"
	event.pressed = true
	game._input(event)
	game._update_utility_hold(game._utility_down_at+game.WHEEL_HOLD_MS+2)
	game._move_gear_wheel(Vector2(0,-52))
	event.pressed = false
	game._input(event)
	check(game._utility_selected==Utility.RADIO and not radio.tuned,"touch hold/drag selects Radio again without restarting it")
	event.pressed = true
	game._input(event)
	event.pressed = false
	game._input(event)
	await frames(2)
	check(radio.is_audible(),"touch tap starts the station")
	event.pressed = true
	game._input(event)
	event.pressed = false
	game._input(event)
	check(not radio.tuned and not radio.playing and radio.stream==null,"second touch tap cuts the station")
	radio.toggle_station()
	radio.toggle_station()
	await frames(2)
	check(not radio.tuned and not radio.playing and radio.stream==null,"queued load cannot restart a station switched off")
	radio.toggle_station()
	await frames(2)
	game._pause(true)
	check(not radio.playing and not radio.tuned and radio.stream==null and not radio.suppresses_ambient_weather(), "on death the station stops and drops weather suppression")
	if bad==0:
		print("CRACKSHOT FIELD RADIO PASS: all 22 complete recordings in the game pack, sequential offline playback, speaker bus through Master, touch, pause, selection cutoff")
	quit(int(bad>0))
