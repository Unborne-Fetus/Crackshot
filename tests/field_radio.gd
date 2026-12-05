extends SceneTree
const Game := preload("res://main.tscn")
const Utility := preload("res://scripts/field_utility.gd")
const Radio := preload("res://scripts/field_radio.gd")
const Catalogue := preload("res://scripts/field_radio_catalog.gd")

# Deterministic transport spy; authentic audio verifies the byte path when a
# checkout of the pinned Vector Velocity revision is supplied on the CLI.
class FakeTransport extends Radio:
	var downloads: Array[String] = []
	func _download_track() -> void:
		_abandon_request()
		downloads.append(Catalogue.track_url(track_index))
		loading = true
		station_changed.emit()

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

func _run() -> void:
	var args := OS.get_cmdline_user_args()
	var source_dir := args[0] if not args.is_empty() else ""
	var game := Game.instantiate()
	game.campaign_save_path = "user://field_radio_campaign.cfg"
	game.reward_save_path = "user://field_radio_rewards.cfg"
	game.audio_settings_path = "user://field_radio_audio.cfg"
	root.add_child(game)
	for i in 3:
		await process_frame
	var real: AudioStreamPlayer = game._utility_radio
	check(not real.playing and not real.tuned and not real.autoplay,"front menu never starts audio")
	check(real.playback_type==AudioServer.PLAYBACK_TYPE_STREAM,"Web playback avoids decoding the entire recording as a sample")
	var radio := FakeTransport.new()
	game.add_child(radio)
	game._utility_radio = radio
	real.queue_free()
	radio.station_changed.connect(game._update_utility_label)
	check(Catalogue.TRACKS.size()==22,"the entire verified Vector Velocity roster is loaded")
	var tracks := {}
	for i in Catalogue.TRACKS.size():
		var details: Array = Catalogue.TRACKS[i]
		var url := Catalogue.track_url(i)
		check(url.begins_with(Catalogue.SOURCE) and not url.contains(" ") and int(details[3])<Catalogue.MAX_BYTES and not tracks.has(url),
			"pinned bounded track has a unique escaped URL")
		tracks[url] = true
		if not source_dir.is_empty():
			var bytes := FileAccess.get_file_as_bytes(source_dir.path_join(str(details[2])))
			check(Radio._matches_track(i,bytes),"exact original matches pinned SHA256: "+str(details[0]))
			var song := AudioStreamMP3.load_from_buffer(bytes)
			check(song!=null and song.get_length()>60.0,"pinned recording decodes as a complete track")
	game._start(false)
	for i in 18:
		await process_frame
	check(not radio.playing and radio.downloads.is_empty() and game._utility_selected==Utility.FLASHLIGHT,"new deployment is silent and makes no download")

	key(game, KEY_E)
	game._update_utility_hold(game._utility_down_at+game.WHEEL_HOLD_MS+2)
	key(game, KEY_UP)
	key(game, KEY_E, false)
	check(game._utility_selected==Utility.RADIO and not radio.playing and not radio.tuned and radio.downloads.is_empty(),
		"holding E selects radio without starting or fetching")
	key(game, KEY_E)
	key(game, KEY_E, false)
	check(radio.tuned and radio.loading and radio.downloads.size()==1 and radio.bus==&"Master" and radio.volume_db<=-19.0,
		"quick E requests only the first recording, quietly through the existing Master bus")
	game._master_volume = 0
	game._apply_master_volume()
	check(AudioServer.is_bus_mute(AudioServer.get_bus_index(&"Master")),"main options mute the radio and rest of the mix")
	game._master_volume = 100
	game._apply_master_volume()
	var epoch := radio._request_epoch
	radio._on_download(HTTPRequest.RESULT_SUCCESS,200,PackedStringArray(),PackedByteArray([1,2,3]),epoch)
	check(radio.unavailable and not radio.tuned and not radio.playing and game.radio_status_label.text.contains("RETRY"),
		"invalid payload is not played and the status explains retry")
	key(game, KEY_E)
	key(game, KEY_E, false)
	check(not radio.unavailable and radio.loading and radio.downloads.size()==2 and radio.downloads[0]==radio.downloads[1],
		"tap retries the exact failed recording without enabling silent fallback")
	var valid_epoch := radio._request_epoch
	if not source_dir.is_empty():
		var data := FileAccess.get_file_as_bytes(source_dir.path_join(str(Catalogue.TRACKS[0][2])))
		radio._on_download(HTTPRequest.RESULT_SUCCESS,200,PackedStringArray(),data,valid_epoch)
		check(radio.tuned and not radio.loading and radio.playing and radio.stream is AudioStreamMP3
			and game.radio_status_label.text.contains("Viva Las Vegas"),"verified source master starts and displays the recording")
		game._pause(false)
		check(radio.tuned and radio.stream_paused,"game pause suspends audio without losing the choice")
		game._start(false)
		for i in 18:
			await process_frame
		check(radio.playing and not radio.stream_paused,"resume restores only the already-enabled station")
		radio.stop()
		radio._next_track()
		check(radio.track_index==1 and radio.downloads.back()==Catalogue.track_url(1),"playlist requests the next track only after completion")

	key(game, KEY_E)
	game._update_utility_hold(game._utility_down_at+game.WHEEL_HOLD_MS+2)
	key(game, KEY_LEFT)
	key(game, KEY_E, false)
	check(radio.tuned and game._utility_selected==Utility.FLASHLIGHT,"station remains on while another tool is selected")
	var event := InputEventAction.new()
	event.action = &"field_utility"
	event.pressed = true
	game._input(event)
	game._update_utility_hold(game._utility_down_at+game.WHEEL_HOLD_MS+2)
	game._move_gear_wheel(Vector2(0,-52))
	event.pressed = false
	game._input(event)
	check(game._utility_selected==Utility.RADIO and radio.tuned,"touch hold and upwards drag select the station")
	event.pressed = true
	game._input(event)
	event.pressed = false
	game._input(event)
	check(not radio.tuned and not radio.playing and not radio.loading,"touch quick tap stops and cancels the station")
	radio._on_download(HTTPRequest.RESULT_SUCCESS,200,PackedStringArray(),PackedByteArray(),valid_epoch)
	check(not radio.playing and not radio.unavailable,"late download cannot restart or change a disabled station")
	key(game, KEY_E)
	key(game, KEY_E, false)
	game._pause(true)
	check(not radio.playing and not radio.tuned and not radio.loading,"on death radio stops and stays off")
	if bad==0:
		print("CRACKSHOT FIELD RADIO PASS: opt-in exact Vector Velocity station, quiet Master mix, bounded and validated playback, touch, pause and cutoff")
	quit(int(bad>0))
