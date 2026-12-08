extends SceneTree
const Game := preload("res://main.tscn")
const Utility := preload("res://scripts/field_utility.gd")
const FieldRadio := preload("res://scripts/field_radio.gd")
const Catalogue := preload("res://scripts/field_radio_catalog.gd")
const Levels := preload("res://scripts/field_radio_levels.gd")
const Score := preload("res://scripts/frontier_score.gd")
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

func _check_station_leveling() -> void:
	check(Levels.STAGED_LUFS.size()==Catalogue.TRACKS.size() and Levels.STAGED_PEAK_DBTP.size()==Catalogue.TRACKS.size(),
		"all packed songs have measured playback levels in catalogue order")
	var quiet := INF
	var loud := -INF
	var peak := -INF
	for i in Catalogue.TRACKS.size():
		var trim := Levels.playback_trim_db(i)
		var integrated: float = Levels.STAGED_LUFS[i]+trim
		quiet=minf(quiet,integrated)
		loud=maxf(loud,integrated)
		peak=maxf(peak,Levels.STAGED_PEAK_DBTP[i]+trim)
	check(loud-quiet<.2 and absf(loud-Levels.TARGET_LUFS)<.2 and peak<=Levels.SAFE_PEAK_DBTP,
		"the offline recordings are consistently leveled without exceeding the peak ceiling")

func _check_score_shuffle() -> void:
	var score := Score.new()
	score._score_rng.seed=48105
	var previous := ""
	for cycle in 3:
		var heard := {}
		for i in Score.ROAM_POOL.size():
			var title := score._next_score_title(Score.Mood.ROAM)
			check(title!=previous and title not in heard and title in Score.ROAM_POOL,"ambient shuffle plays every title once without adjacent repeats")
			heard[title]=true
			previous=title
		check(heard.size()==Score.ROAM_POOL.size(),"ambient cycle covers the whole original soundtrack")
	previous=""
	for cycle in 4:
		var heard := {}
		for i in Score.RIDING.size():
			var title := score._next_score_title(Score.Mood.RIDE)
			check(title!=previous and title not in heard and title in Score.RIDING,"riding shuffle covers independent tracks without adjacent repeats")
			heard[title]=true
			previous=title
	score.free()

func _check_score_fade() -> void:
	var score := Score.new()
	root.add_child(score)
	score.set_process(false)
	score.direct(true,Score.Mood.ROAM)
	score._process(Score.BLEND)
	check(score.active>=0,"score begins in an active voice")
	if score.active>=0:
		var voice := score.active
		var playing_title := score.voices[voice].stream.resource_path.get_file().get_basename()
		check(is_equal_approx(score.voices[voice].volume_db,Score.GAMEPLAY_LEVEL_DB) and score.voices[voice].bus==Score._bus_for_title(playing_title),"automatic score leaves additional headroom for foreground effects")
		score.direct(false,Score.Mood.ROAM)
		score._process(Score.FADE_OUT*.25)
		check(is_equal_approx(score.gains[voice],.75),"disabling score fades rather than cutting immediately")
		score._process(Score.FADE_OUT*.75)
		check(score.active==-1 and is_zero_approx(score.gains[voice]) and not score.voices[voice].playing,"fade ends with a silent stopped voice")
		check(score.voices[voice].stream==null,"fully faded score releases its old audio resource")
		var silent_level: float = score.voices[voice].volume_db
		score._process(1.0)
		check(score.voices[voice].stream==null and is_equal_approx(score.voices[voice].volume_db,silent_level),"silent score remains stable")
		score.direct(true,Score.Mood.ROAM)
		score._process(Score.BLEND*.25)
		check(score.active>=0 and score.voices[score.active].stream!=null and is_equal_approx(score.gains[score.active],.25),"resuming music loads a track and fades it in")
		var manual := Score.manual_title(0)
		score.direct(true,Score.Mood.ROAM,manual)
		score._process(Score.BLEND)
		check(score.active_manual_title==manual and score.voices[score.active].stream.resource_path.ends_with(manual+".ogg"),"individual original score selects its exact audio resource")
		check(is_equal_approx(score.voices[score.active].volume_db,Score.LEVEL_DB),"explicit jukebox score keeps its original mix level")
		var manual_voice := score.active
		score.direct(true,Score.Mood.RIDE,manual)
		score._process(.1)
		check(score.active==manual_voice and score.active_manual_title==manual,"manual score survives automatic mood changes")
		score.direct(true,Score.Mood.ROAM,Score.manual_title(1))
		score._process(Score.BLEND)
		check(score.active!=manual_voice and score.active_manual_title==Score.manual_title(1),"changing manual score crossfades to the new title")
		score.direct(true,Score.Mood.ROAM)
		score._process(Score.BLEND)
		check(score.active_manual_title.is_empty(),"automatic score resumes when individual selection clears")
	var titles := {}
	for i in Score.manual_track_count():
		var title := Score.manual_title(i)
		check(not title.is_empty() and title not in titles and ResourceLoader.exists(Score.recording_path(title)),"every individual original score has a distinct packaged resource")
		titles[title]=true
	check(Score.manual_track_count()==34 and Score.manual_title(31)=="red_dust_reckoning" and Score.manual_title(32)==Score.FULL_BAND and Score.manual_title(33)=="a_spur_in_the_dark","all original score cues and only the electric Rising Sun are accessible")
	check(Score.manual_title(-1).is_empty() and Score.manual_title(Score.manual_track_count()).is_empty(),"invalid manual score indices cannot select a track")
	score.free()

func _check_interrupted_score_fade() -> void:
	var score := Score.new()
	root.add_child(score)
	score.set_process(false)
	score.direct(true,Score.Mood.ROAM,Score.manual_title(0))
	score._process(Score.BLEND)
	var outgoing := score.active
	var original:AudioStream=score.voices[outgoing].stream
	score.direct(true,Score.Mood.ROAM,Score.manual_title(1))
	score._process(Score.CONTEXT_BLEND*.25)
	check(score.active!=outgoing and is_equal_approx(score.gains[outgoing],.75),"initial crossfade leaves the outgoing recording audible")
	score.direct(false,Score.Mood.ROAM)
	score._process(Score.FADE_OUT*.25)
	check(score.active==-1 and is_equal_approx(score.gains[outgoing],.50) and score.voices[outgoing].stream==original,"interrupted transition retains the fading recording after the incoming voice stops")
	score.direct(true,Score.Mood.ROAM,Score.manual_title(2))
	score._process(Score.CONTEXT_BLEND*.10)
	check(score.active!=outgoing and score.voices[outgoing].stream==original and is_equal_approx(score.gains[outgoing],.40),"re-enable never replaces an audible outgoing voice")
	check(score.active>=0 and is_equal_approx(score.gains[score.active],.10) and score.voices[score.active].stream.resource_path.ends_with(Score.manual_title(2)+".ogg"),"selected recording fades in from the silent voice")
	score._process(Score.BLEND)
	check(score.voices[outgoing].stream==null and is_zero_approx(score.gains[outgoing]),"old audio is released only after fade completion")
	score.free()

func _check_menu_and_context_score() -> void:
	var score := Score.new()
	root.add_child(score)
	score.set_process(false)
	score.direct(true,Score.Mood.ROAM,"",true)
	score._process(Score.CONTEXT_BLEND)
	check(score.active>=0 and score.active_menu and is_equal_approx(score.gains[score.active],1.0),"menu score fades in promptly")
	if score.active>=0:
		var menu_voice := score.active
		check(score.voices[menu_voice].stream.resource_path==Score.recording_path(Score.MENU_TITLE),"title uses the existing original score recording")
		check(is_equal_approx(score.voices[menu_voice].volume_db,Score.LEVEL_DB),"title keeps the original foreground music gain")
		score.direct(true,Score.Mood.ROAM)
		score._process(Score.CONTEXT_BLEND)
		check(not score.active_menu and score.active!=menu_voice and score.voices[menu_voice].stream==null,"leaving title releases menu audio within the context blend")
		# Initiate the same overlap as a natural track ending, then change mood.
		var outgoing := score.active
		score._start(Score.Mood.ROAM)
		score._process(.2)
		check(score.active!=outgoing and score.gains[outgoing]>.9 and score._blend_seconds==Score.BLEND,"natural track ending retains its long blend")
		var roaming := score.active
		score.direct(true,Score.Mood.FIGHT)
		score._process(Score.CONTEXT_BLEND)
		check(score.voices[outgoing].stream==null and score.current==Score.Mood.ROAM,"queued context accelerates the old lane without cutting the current recording")
		score._process(Score.CONTEXT_BLEND)
		check(score.current==Score.Mood.FIGHT and score.active!=roaming and score.voices[roaming].stream==null,"ambient yields rapidly to combat score")
		score.direct(false,Score.Mood.FIGHT)
		score._process(Score.FADE_OUT)
		check(score.active==-1,"pause/radio/death fade clears the active lane")
		for voice in score.voices:
			check(not voice.playing and voice.stream==null,"short fade releases each score stream")
	score.free()

func _check_recomposed_bank() -> void:
	const WITNESS := "res://audio/frontier_score/recomposition_manifest.json"
	if not FileAccess.file_exists(WITNESS):
		check(OS.get_environment("CRACKSHOT_REQUIRE_RECOMPOSED_SCORE")!="1","export contains the recomposed score manifest")
		return
	var data: Variant = JSON.parse_string(FileAccess.get_file_as_string(WITNESS))
	if not data is Dictionary:
		check(false,"score manifest parses as a dictionary")
		return
	check(data.get("format")==1 and str(data.get("composer_sha256","")).length()==64,"score manifest identifies the authored source")
	var rows: Array = data.get("tracks",[])
	var expected := {}
	for row: Dictionary in rows:
		expected[str(row.get("title",""))] = row
	check(rows.size()==33 and expected.size()==33,"all 33 recomposed source recordings are represented")
	var matched := 0
	for i in Score.manual_track_count():
		var title := Score.manual_title(i)
		if title in Score.MANUAL_ONLY:
			check(not expected.has(title) and ResourceLoader.exists(Score.recording_path(title)),"separate manual-only recording remains accessible: "+title)
			continue
		if not expected.has(title):
			check(false,"score manifest includes "+title)
			continue
		var stream := load("res://audio/frontier_score/%s.ogg"%title) as AudioStreamOggVorbis
		var row: Dictionary = expected[title]
		if stream==null:
			check(false,"recomposed recording loads: "+title)
			continue
		check(str(row.get("sha256","")).length()==64,"staged recording has a source digest: "+title)
		if absf(stream.get_length()-float(row.get("seconds",-1.0)))<.25:
			matched+=1
		else:
			check(false,"recomposed recording duration matches manifest: "+title)
	check(matched==33 and matched+Score.MANUAL_ONLY.size()==Score.manual_track_count(),"all selectable cues match the recomposed durations")
	var full_band := load("res://audio/jukebox/house_of_the_rising_sun_full_band.ogg") as AudioStreamOggVorbis
	check(full_band!=null and absf(full_band.get_length()-263.523)<.25,
		"the complete full-band arrangement is packaged as an offline local recording")
	print("CRACKSHOT ORIGINAL SCORE WITNESS: ",matched," selectable recordings match staged durations")

func _run() -> void:
	_check_recomposed_bank()
	_check_score_shuffle()
	_check_station_leveling()
	_check_score_fade()
	_check_interrupted_score_fade()
	_check_menu_and_context_score()
	var game := Game.instantiate()
	# Source and exported-pack CI runs share one runner home. Isolate each
	# run so the first test's equipped reward cannot seed the second.
	var fixture_key := "user://qa-field-radio-%d-%d" % [OS.get_process_id(), Time.get_ticks_usec()]
	game.campaign_save_path = fixture_key + "-campaign.cfg"
	game.reward_save_path = fixture_key + "-rewards.cfg"
	game.audio_settings_path = fixture_key + "-audio.cfg"
	root.add_child(game)
	await frames(3)
	var radio: AudioStreamPlayer = game._utility_radio
	var weather: Node3D = game._basin_weather
	check(is_zero_approx(weather.natural_intensity(0.)) and weather.natural_intensity(384.)>.6,"natural weather includes clear periods and showers")
	weather.tick(2.,Vector3.ZERO,0.,true,true)
	check(weather.visible and is_equal_approx(weather.intensity,1.) and weather.find_children("*","MeshInstance3D",true,false).size()==1,"radio override starts a single visual rain batch")
	# Rain PCM generation and encoding share a bounded per-tick budget. Wait
	# for observable readiness rather than assuming a fixed waveform length.
	for i in 48:
		if is_instance_valid(weather._rain_voice) and weather._rain_voice.stream!=null:
			break
		weather.tick(.016,Vector3.ZERO,0.,true,true)
	var rain_voice: AudioStreamPlayer = weather._rain_voice
	check(is_instance_valid(rain_voice) and rain_voice.stream is AudioStreamWAV and rain_voice.stream.loop_mode==AudioStreamWAV.LOOP_FORWARD,"rain synthesizes a bounded seamless original loop")
	check(rain_voice.bus==&"SFX" and is_equal_approx(rain_voice.volume_db,weather.RAIN_VOLUME_DB-weather.RAIN_MUSIC_ATTENUATION_DB),"rain uses effects volume and yields to music")
	check(weather.find_children("*","AudioStreamPlayer",true,false).size()==1,"rain reuses one voice")
	check(weather.ground_wetness>0.3 and weather.ground_wetness<1.0,"ground accumulates rain gradually")
	var wet_before: float = weather.ground_wetness
	var before_phase: float = weather.phase
	weather.tick(.5,Vector3.ZERO,0.,true,false,true)
	check(weather.phase==before_phase and weather.intensity==1. and rain_voice.stream_paused and weather.ground_wetness==wet_before,"report editor freezes weather and pauses rain audio")
	weather.tick(2.,Vector3.ZERO,0.,true,false)
	check(not weather.visible and is_zero_approx(weather.intensity) and not rain_voice.playing,"clear weather returns and rain audio stops after track ends")
	check(weather.ground_wetness>0.0 and weather.ground_wetness<wet_before,"ground dries slowly after rainfall stops")
	var damp_before: float = weather.ground_wetness
	weather.tick(2.,Vector3.ZERO,384.,false,true)
	check(weather.ground_wetness==damp_before,"interior transition does not reset exterior dampness")
	check(not weather.visible and not rain_voice.playing,"rain remains excluded indoors")
	weather.tick(2.,Vector3.ZERO,384.,true,false)
	check(weather._rain_voice==rain_voice and is_equal_approx(rain_voice.volume_db,weather.RAIN_VOLUME_DB+linear_to_db(weather.intensity)),"natural shower reuses original audio at weather gain")
	weather.tick(0.,Vector3.ZERO,384.,false,false)
	check(not radio.rain_requested(),"unplayed station cannot trigger rain")
	check(not radio.playing and not radio.tuned and not radio.autoplay and radio.stream==null and radio._crackle==null,"front menu never loads or starts field radio audio")
	check(radio.playback_type==AudioServer.PLAYBACK_TYPE_STREAM,"the compressed master is streamed to the mixer")
	check(Catalogue.TRACKS.size()==22,"the complete Vector Velocity catalogue is exposed")
	for i in Catalogue.TRACKS.size():
		var path := Catalogue.track_path(i)
		var track: AudioStreamOggVorbis
		if ResourceLoader.exists(path,"AudioStreamOggVorbis"):
			track = ResourceLoader.load(path,"AudioStreamOggVorbis",ResourceLoader.CACHE_MODE_IGNORE) as AudioStreamOggVorbis
		check(path.begins_with("res://") and track!=null and track.get_length()>60.0,"full track resides inside the game: "+str(Catalogue.TRACKS[i][0]))
	var bag_probe := FieldRadio.new()
	bag_probe._station_rng.seed = 41902
	var seen_order: Array[int] = []
	for cycle in 2:
		var seen := {}
		for step in Catalogue.TRACKS.size():
			var previous := bag_probe.track_index
			bag_probe._advance_shuffle()
			check(bag_probe.track_index!=previous and not seen.has(bag_probe.track_index),
				"shuffle never immediately repeats and visits each song once per cycle")
			seen[bag_probe.track_index] = true
			seen_order.append(bag_probe.track_index)
		check(seen.size()==Catalogue.TRACKS.size(),"shuffle covers every complete recording")
	check(seen_order.slice(0,Catalogue.TRACKS.size())!=seen_order.slice(Catalogue.TRACKS.size()),
		"each bag reshuffles instead of preserving a fixed order")
	bag_probe.free()
	# Production creates audio nodes on display backends; inject the score in headless CI.
	var title_score := Score.new()
	game.add_child(title_score)
	title_score.set_process(false)
	game.frontier_score=title_score
	game._direct_frontier_score()
	check(title_score.audible and title_score.requested_menu,"actual title state requests menu score")
	title_score._process(Score.CONTEXT_BLEND)
	game._start(false)
	game._direct_frontier_score()
	check(not title_score.requested_menu and not title_score.audible,"deployment stops the title cue before capture")
	title_score._process(Score.FADE_OUT)
	check(title_score.active==-1,"title cue is released before gameplay score starts")
	game.frontier_score=null
	title_score.free()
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
		and is_equal_approx(radio.volume_db,FieldRadio.STATION_DB+Levels.playback_trim_db(radio.track_index)),
		"quick E starts the complete approved recording with the measured mixer headroom")
	check(speaker>0 and AudioServer.get_bus_send(speaker)==&"Music" and AudioServer.get_bus_effect_count(speaker)==3
		and AudioServer.get_bus_effect(speaker,0) is AudioEffectHighPassFilter and AudioServer.get_bus_effect(speaker,1) is AudioEffectLowPassFilter
		and AudioServer.get_bus_effect(speaker,2) is AudioEffectEQ6,
		"distinct band-pass and presence lift through Music and Master")
	check(radio.find_children("*","HTTPRequest",true,false).is_empty() and game.radio_status_label.text.contains(str(Catalogue.TRACKS[radio.track_index][0])) and game.radio_status_label.text.begins_with("J SKIP"),
		"radio never constructs network transport, shows the track playing from the bundle")
	var crackle: AudioStreamPlayer = radio._crackle
	var noise: AudioStreamWAV = crackle.stream
	check(crackle.playing and crackle.bus==FieldRadio.SPEAKER_BUS and AudioServer.get_bus_send(speaker)==&"Music"
		and is_equal_approx(crackle.volume_db,FieldRadio.CRACKLE_DB+Levels.playback_trim_db(radio.track_index)) and crackle.volume_db<radio.volume_db-18.0,
		"quiet crackle plays only as an extra signal through the same speaker bus, Music and Master")
	var max_sample := 0
	var floor_samples := 0
	var noise_bytes := noise.data
	for i in range(0,noise_bytes.size(),2):
		var sample := absi(noise_bytes.decode_s16(i))
		max_sample = maxi(sample,max_sample)
		if sample>400:
			floor_samples += 1
	check(noise.loop_mode==AudioStreamWAV.LOOP_FORWARD and noise.loop_end==FieldRadio.CRACKLE_RATE*FieldRadio.CRACKLE_SECONDS
		and noise_bytes.decode_s16(0)==0 and noise_bytes.decode_s16(noise_bytes.size()-2)==0
		and max_sample>1500 and max_sample<9500 and floor_samples>0 and floor_samples<noise.loop_end/20,
		"crackle is a seamless loop with sparse bounded clicks and no loud pops")
	var paused_track: AudioStream = radio.stream
	var paused_index: int = radio.track_index
	var same_bag: Array[int] = radio._track_bag.duplicate()
	radio.seek(12.0)
	await create_timer(.10).timeout
	check(radio.get_playback_position()>11.9,"test reaches a real position beyond the beginning")
	key(game, KEY_E)
	key(game, KEY_E, false)
	var pause_position := radio.get_playback_position()
	var pause_cue: AudioStreamWAV = radio._transport_cue.stream
	var pause_cue_count: int = radio._cue_count
	check(pause_cue!=null and radio._transport_cue.bus==FieldRadio.SPEAKER_BUS and not pause_cue.data.is_empty(),"manual pause plays a short local receiver cue")
	check(radio.manually_paused and radio.stream_paused and not radio.is_audible() and crackle.stream_paused
		and not radio.suppresses_ambient_weather() and game.radio_status_label.text.begins_with("PAUSED"),
		"keyboard E pauses song and crackle, releases weather ducking, and shows the retained title")
	await create_timer(.10).timeout
	check(absf(radio.get_playback_position()-pause_position)<.05,"playhead stands still during manual pause")
	game._pause(false)
	game._start(false)
	await frames(18)
	check(radio.manually_paused and radio.stream_paused and radio.stream==paused_track and crackle.stream_paused,
		"returning from game pause does not override the user's radio pause")
	check(radio._cue_count==pause_cue_count,"game suspension and return are silent transport state changes")
	key(game, KEY_E)
	key(game, KEY_E, false)
	await create_timer(.10).timeout
	check(radio.is_audible() and crackle.playing and not crackle.stream_paused and radio.stream==paused_track
		and radio.track_index==paused_index and radio._track_bag==same_bag
		and radio.get_playback_position()>=pause_position-.05,"E resumes the same track and position without consuming a shuffled pick")
	check(radio._cue_count==pause_cue_count+1 and radio._transport_cue.stream!=pause_cue,"manual resume plays a distinct receiver cue")
	game.volume_slider.value = 0
	check(AudioServer.is_bus_mute(AudioServer.get_bus_index(&"Master")),"Master mute still governs radio")
	game.volume_slider.value = 35
	check(not AudioServer.is_bus_mute(AudioServer.get_bus_index(&"Master")) and is_equal_approx(AudioServer.get_bus_volume_db(0),linear_to_db(.35)),
		"Master slider attenuates the radio speaker bus")
	game.volume_slider.value = 100
	game._pause(false)
	check(radio.tuned and radio.stream_paused and not radio.is_audible(),"game pause suspends playback without forgetting choice")
	game._start(false)
	await frames(18)
	check(radio.playing and not radio.stream_paused,"resume continues the same station")
	var next_song: int = radio._track_bag.back()
	radio.stop()
	radio.finished.emit()
	await frames(2)
	check(radio.playing and radio.track_index==next_song and game.radio_status_label.text.contains(str(Catalogue.TRACKS[next_song][0])),
		"after one track finishes the next full recording also plays locally")
	next_song = radio._track_bag.back()
	key(game, KEY_J)
	key(game, KEY_J, false)
	check(radio.track_index!=next_song and game._radio_tap_deadline>=0,"single J waits for a possible double tap")
	game._update_radio_hold(game._radio_tap_deadline+1)
	check(radio.loading and radio.suppresses_ambient_weather(),"keyboard skip advances and keeps weather suppressed during the handoff")
	var repeat := InputEventKey.new()
	repeat.physical_keycode = KEY_J
	repeat.pressed = true
	repeat.echo = true
	game._input(repeat)
	await frames(2)
	check(radio.track_index==next_song and radio.is_audible(),"one real J press advances exactly one song; echo does not")
	var restart_bag: Array[int]=radio._track_bag.duplicate()
	var restart_stream:AudioStream=radio.stream
	radio.seek(25.0)
	key(game,KEY_J)
	key(game,KEY_J,false)
	key(game,KEY_J)
	key(game,KEY_J,false)
	await frames(2)
	check(radio.track_index==next_song and radio.stream==restart_stream and radio._track_bag==restart_bag and radio.get_playback_position()<1.0,"double J restarts the same recording without consuming a shuffled pick")
	check(game._radio_tap_deadline<0,"double J leaves no delayed skip")
	next_song = radio._track_bag.back()
	var touch_skip := InputEventAction.new()
	touch_skip.action = &"field_radio_next"
	touch_skip.pressed = true
	game._input(touch_skip)
	await frames(2)
	check(radio.track_index==next_song and radio.is_audible(),"touch skip draws the next shuffled song from the same action")
	key(game, KEY_E)
	game._update_utility_hold(game._utility_down_at+game.WHEEL_HOLD_MS+2)
	key(game, KEY_J)
	key(game, KEY_J, false)
	check(radio.track_index==next_song,"skip is blocked by the utility wheel")
	key(game, KEY_RIGHT)
	key(game, KEY_ESCAPE)
	key(game, KEY_E, false)
	check(radio.is_audible() and game._utility_selected==Utility.RADIO,"cancelled wheel leaves the station playing")
	key(game, KEY_E)
	game._update_utility_hold(game._utility_down_at+game.WHEEL_HOLD_MS+2)
	key(game, KEY_RIGHT)
	key(game, KEY_E, false)
	check(not radio.tuned and not radio.is_audible() and game._utility_selected==Utility.BINOCULARS
		and not game.radio_status_label.visible,"selecting another utility from the same wheel stops the radio")
	var song_before: AudioStream = radio.stream
	key(game, KEY_E)
	key(game, KEY_E, false)
	check(game._binoculars_active and not radio.tuned,"binoculars do not restart the station")
	key(game, KEY_E)
	key(game, KEY_E, false)
	game._utility_selected=Utility.RADIO
	radio.toggle_station()
	await frames(2)
	song_before=radio.stream
	game.commander_rewards = {&"grapple":true}
	game._begin_gear_press(100)
	game._update_gear_hold(350)
	check(game.gear_wheel.visible and radio.is_audible(),"reward gear wheel does not suspend the radio")
	key(game, KEY_RIGHT)
	game._release_gear_press(352)
	check(game.reward_mode==&"grapple" and radio.stream==song_before and radio.is_audible(),
		"equipping an actual reward keeps playing the same recording")
	next_song = radio._track_bag.back()
	key(game, KEY_J)
	key(game, KEY_J, false)
	game._update_radio_hold(game._radio_tap_deadline+1)
	await frames(2)
	check(radio.track_index==next_song and radio.is_audible(),"J still works after a reward gear change")
	key(game, KEY_J)
	game._update_radio_hold(game._radio_down_at+game.WHEEL_HOLD_MS+1)
	check(game._jukebox_card.visible and not game.playing and radio.track_index==next_song,"hold J opens the picker without skipping")
	key(game, KEY_J, false)
	game._close_jukebox()
	await frames(18)
	check(radio.track_index==next_song and radio.is_audible(),"closing portable picker preserves track")
	game.player._set_motorcycle_active(true)
	key(game, KEY_E)
	check(radio.manually_paused,"mounted E pauses portable radio")
	key(game, KEY_E)
	check(not radio.manually_paused,"mounted E resumes portable radio")
	game.player._set_motorcycle_active(false)
	song_before = radio.stream
	var base_pitch := radio.pitch_scale
	var base_time := Engine.time_scale
	game._open_weapon_wheel()
	check(is_equal_approx(radio.pitch_scale,base_pitch*game.WHEEL_TIME_FACTOR)
		and is_equal_approx(Engine.time_scale,base_time*game.WHEEL_TIME_FACTOR)
		and radio.stream==song_before and radio.is_audible(),"weapon wheel slows the existing radio stream without interrupting it")
	game._close_weapon_wheel(false)
	check(is_equal_approx(radio.pitch_scale,base_pitch) and is_equal_approx(Engine.time_scale,base_time)
		and radio.stream==song_before,"closing the wheel restores playback speed without loading a new track")
	game._open_weapon_wheel()
	game._pause(false)
	check(is_equal_approx(radio.pitch_scale,base_pitch) and radio.tuned and radio.stream_paused,
		"pause unwinds slow motion and still suspends the station")
	game._start(false)
	await frames(18)
	check(radio.stream==song_before and radio.is_audible(),"continue resumes playback after pausing from the weapon wheel")
	radio.stop_station()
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
	check(radio.tuned and radio.manually_paused and radio.stream_paused and not radio.is_audible(),"second touch tap pauses the station")
	event.pressed = true
	game._input(event)
	event.pressed = false
	game._input(event)
	check(radio.is_audible(),"third touch tap resumes the station")
	radio.stop_station()
	radio.toggle_station()
	var loading_index: int = radio.track_index
	radio.toggle_station()
	await frames(2)
	check(radio.tuned and radio.manually_paused and not radio.loading and not radio.playing and radio.stream==null,
		"queued load cannot start a station manually paused before load completion")
	radio.toggle_station()
	await frames(2)
	check(radio.is_audible() and radio.track_index==loading_index,"resuming after a cancelled load starts the same selected track")
	radio.stop_station()
	radio.toggle_station()
	radio.stop_station()
	await frames(2)
	check(not radio.tuned and not radio.playing and radio.stream==null and not crackle.playing,
		"queued load cannot restart a cleared station, and no crackle remains")
	var quarters: Node3D = game._crew_quarters()
	var site: Vector3 = quarters.JUKEBOX_SITE
	check(quarters.has_node("MeridianJukebox") and not quarters.can_use_jukebox(quarters.to_global(site+Vector3(0,0,.5))),"physical cabinet is accessible only from front")
	game.player.relocate_player(quarters.to_global(site+Vector3(0,.1,-1.25)))
	game.current_range=game.ARENA.RangeId.ATRIUM
	game._apply_capture_state(1.0,true)
	game._open_jukebox()
	var picker: OptionButton = game.jukebox_picker
	check(game._jukebox_card.is_visible_in_tree() and picker.item_count==Catalogue.TRACKS.size()+8+Score.manual_track_count() and picker.get_item_id(0)==-1,"physical cabinet opens all recordings, ambience presets and individual original scores")
	var wanted := 4
	picker.select(picker.get_item_index(wanted))
	picker.item_selected.emit(picker.selected)
	await frames(3)
	check(radio.tuned and radio.track_index==wanted and not radio.playing and radio.stream==null,"choosing in pause schedules exactly one requested track without audio")
	check(not radio.select_track(-99) and radio.track_index==wanted,"invalid choice cannot disturb the queued recording")
	game._close_jukebox()
	await frames(18)
	check(radio.is_audible() and radio.track_index==wanted,"resume plays the explicitly selected bundled track")
	check(not game.player.motorcycle_radio_boost.call(),"actual player does not boost during an ordinary song")
	var kickstart_index := -1
	for index in Catalogue.TRACKS.size():
		if Catalogue.TRACKS[index][2]=="kickstartmyheart.mp3":
			kickstart_index=index
			break
	game._show_radio_picker()
	game._jukebox_card.get_node("QuickYMCA").pressed.emit()
	check(Catalogue.TRACKS[radio.track_index][0]=="YMCA","quick YMCA choice selects the dedicated show")
	game._jukebox_card.get_node("QuickKickstart").pressed.emit()
	check(radio.track_index==kickstart_index,"quick Kickstart choice selects the dedicated show")
	game._close_jukebox()
	await frames(18)
	check(kickstart_index>=0 and radio.select_track(kickstart_index),"the bundled Kickstart recording can be queued")
	await frames(3)
	check(radio.is_audible() and game.player.motorcycle_radio_boost.call(),"actual player boosts during the selected Kickstart recording")
	check(game.arena._radio_kickstart and not game.arena._radio_party,"Kickstart locks the sky to night without activating YMCA")
	game.arena._advance_basin_sky(30.0)
	var show_hour:float=fposmod(game.arena.BASIN_INITIAL_PHASE+game.arena._basin_clock/game.arena.BASIN_DAY_SECONDS,1.0)*24.0
	check(absf(show_hour-22.0)<.01,"Kickstart reaches the 22:00 night clock")
	for i in 20:
		game.arena.set_radio_environment(false,false,.1,true)
	var red:=Color("#ff2424")
	check(is_zero_approx(game.arena._radio_party_strength) and game.arena._radio_lighting_strength==1.0,"Kickstart uses independent fixture strength without YMCA settlement fireworks")
	check(game.arena.mats["mint"].emission.is_equal_approx(red) and game.arena.mats["window"].albedo_color.is_equal_approx(red) and game.arena.mats["lum"].emission.is_equal_approx(red),"all Arena station light channels use Kickstart red")
	for lamp:Light3D in game.arena._interior_lights:
		check(lamp.light_color.is_equal_approx(red),"interior fixture uses Kickstart red")
	game.arena._sync_basin_sky()
	check(game.arena.mats["mint"].emission.is_equal_approx(red),"night sync preserves Kickstart fixture color")
	var base:Node3D=game.arena.open_world.base
	var low:=INF
	var high:=0.0
	for i in 30:
		game.arena.set_radio_environment(false,false,.05,true)
		var energy:float=game.arena.mats["mint"].emission_energy_multiplier
		low=minf(low,energy)
		high=maxf(high,energy)
		check(is_equal_approx(energy,base._quarters._display_light.emission_energy_multiplier),"route guide and quarters display share one brightness pulse")
	check(high-low>.04 and low>.60,"emissive surfaces pulse continuously without going dark")
	check(base._quarters._display_light.emission.is_equal_approx(red),"quarters display follows red show palette")
	game._tick_bike_view(.1)
	check(game.bike_view._headlamp.light_color.is_equal_approx(red) and game.bike_view._show_engine_mix==1.0,"Kickstart uses red headlamp and full engine mix")
	var sound_bike:=preload("res://scripts/motorcycle_presentation.gd").new()
	root.add_child(sound_bike)
	sound_bike.set_mounted(true,false)
	sound_bike.set_show_engine_mix(1.0)
	sound_bike.update_ride(.1,0.0,0.0,0.0,true,false)
	check(sound_bike._show_growl.playing and sound_bike._show_growl.stream==sound_bike._idle.stream and sound_bike._show_growl.bus==&"SFX","show resonance reuses original cached engine audio on SFX")
	var full_gain:float=sound_bike._show_growl.volume_db
	sound_bike.set_show_engine_mix(.25)
	sound_bike.update_ride(.1,0.0,0.0,0.0,true,false)
	check(sound_bike._show_growl.volume_db<full_gain-10.0 and full_gain<=-22.0,"bounded resonance fades smoothly")
	sound_bike.set_show_engine_mix(0.0)
	sound_bike.update_ride(.1,0.0,0.0,0.0,true,false)
	check(not sound_bike._show_growl.playing and sound_bike._idle.playing,"ordinary music removes only the additional layer")
	sound_bike.set_show_engine_mix(1.0)
	sound_bike.update_ride(.1,0.0,0.0,0.0,true,false)
	sound_bike.update_ride(.1,0.0,0.0,0.0,false,false)
	check(not sound_bike._show_growl.playing,"audio suspension silences resonance")
	sound_bike.update_ride(.1,0.0,0.0,0.0,true,false)
	sound_bike.set_mounted(false,false)
	check(not sound_bike._show_growl.playing,"dismount stops resonance")
	sound_bike.queue_free()
	game.arena.set_rain_overcast(1.0)
	weather.tick(.1,Vector3.ZERO,370.0,true,true,false)
	weather.tick(.1,Vector3.ZERO,370.0,true,true,false,radio.rainbow_requested() or radio.kickstart_show_requested())
	check(not weather.visible and weather.intensity==0.0 and not rain_voice.playing,"Kickstart suppresses natural and active rain")
	check(game.SLOT_LABELS[2]=="BLONDIE'S GUN" and game.arsenal.WEAPONS[2].name=="Blondie's Gun","sidearm name agrees in HUD, wheel and catalogue")
	var hub: Node3D=game.arena.open_world.base._new_hub
	var ymca_index := -1
	for index in Catalogue.TRACKS.size():
		if Catalogue.TRACKS[index][0]=="YMCA":
			ymca_index=index
			break
	# Establish an ordinary-lighting baseline independent of the shuffled radio history.
	for i in 20:
		game.arena.set_radio_environment(false,false,.1)
	var original_window: Color=game.arena.mats["window"].albedo_color
	game.arena.set_rain_overcast(1.0)
	check(ymca_index>=0 and radio.select_track(ymca_index),"rainbow recording can be selected")
	await frames(4)
	check(radio.rainbow_requested() and hub._rainbow_active and hub._rainbow_exhausts.size()==8,"radio activates eight underside outlets")
	check(game.player.motorcycle_party_charge.call(),"YMCA enables the independent bike charge bonus")
	var saved_charge:float=game.player._motorcycle_nitrous
	game.player._motorcycle_nitrous=.25
	check(is_equal_approx(game.player.motorcycle_nitrous_fraction(),1.0),"party meter displays full bonus charge")
	game.player._update_motorcycle_nitrous(.1,false,0.0,0.0)
	check(is_equal_approx(game.player._motorcycle_nitrous,.25),"party does not overwrite ordinary charge")
	game.player._motorcycle_nitrous=saved_charge
	game.bike_view.set_party_headlight(.25,1.0)
	var first_party_color:Color=game.bike_view._headlamp.light_color
	game.bike_view.set_party_headlight(.75,1.0)
	check(first_party_color!=game.bike_view._headlamp.light_color,"headlamp follows rainbow phase")
	game.bike_view.set_party_headlight(.75,0.0)
	check(game.bike_view._headlamp.light_color.is_equal_approx(Color("#fff0ce")),"headlamp restores ordinary warm light")
	game.bike_view.set_show_engine_mix(0.0)
	check(game.bike_view._show_engine_mix==0.0,"normal engine mix returns after show")
	check(hub._rainbow_perimeter.size()==16 and hub._rainbow_lenses.size()>16,"both full hull perimeters and architectural lamps participate")
	check(game.arena._radio_party and not game.arena._radio_storm,"party drives night clock and suppresses storm")
	check(is_zero_approx(game.arena._basin_overcast_target),"party clears stale outdoor overcast even indoors")
	weather.tick(.1,Vector3.ZERO,370.0,true,true,false)
	var damp:float=weather.ground_wetness
	check(weather.visible,"test begins with an active outdoor shower")
	weather.tick(.1,Vector3.ZERO,370.0,true,true,true,true)
	check(not weather.visible and weather.intensity==0.0 and not rain_voice.playing and is_equal_approx(weather.ground_wetness,damp),"YMCA clears rain visuals and audio even when weather would otherwise freeze")
	weather.tick(.1,Vector3.ZERO,370.0,true,false,false,true)
	check(not weather.visible and weather.intensity==0.0,"YMCA blocks natural rain outdoors")
	check(game.arena.mats["window"].albedo_color!=original_window,"window lenses participate in party")
	var target_clock: float=fposmod(22.0/24.0-game.arena.BASIN_INITIAL_PHASE,1.0)*game.arena.BASIN_DAY_SECONDS
	var remaining: float=absf(fposmod(target_clock-game.arena._basin_clock+game.arena.BASIN_DAY_SECONDS*.5,game.arena.BASIN_DAY_SECONDS)-game.arena.BASIN_DAY_SECONDS*.5)
	for i in 400:
		game.arena._advance_basin_sky(.1)
		var next_remaining: float=absf(fposmod(target_clock-game.arena._basin_clock+game.arena.BASIN_DAY_SECONDS*.5,game.arena.BASIN_DAY_SECONDS)-game.arena.BASIN_DAY_SECONDS*.5)
		check(next_remaining<=remaining+.001 or is_equal_approx(next_remaining,game.arena.BASIN_DAY_SECONDS),"party advances monotonically toward night")
		remaining=next_remaining
		if absf(game.arena._basin_clock-target_clock)<.001:
			break
	check(absf(game.arena._basin_clock-target_clock)<.001,"party reaches and holds the night target")
	check(game.arena._meridian_night>.98,"night lighting reaches full darkness")
	var motion_before:float=game.arena._party_sky_offset
	for i in 40:
		game.arena._advance_basin_sky(.1)
	check(absf(game.arena._basin_clock-target_clock)<.001 and game.arena._meridian_night>.98,"night remains locked through repeated sky ticks")
	check(game.arena._party_sky_offset>motion_before,"night sky continues independent celestial and cloud motion")
	game.arena.skip_basin_rest("DAWN")
	check(absf(game.arena._basin_clock-target_clock)<.001,"rest does not override party night")
	check(hub._party_spots.size()==12 and hub._party_beams.size()==11,"twelve ground spotlights and eleven sky beams are present")
	for spot in hub._party_spots:
		check(spot.visible and spot.spot_range>=180.0 and not spot.shadow_enabled,"ground spotlight is visible with bounded shadow-free range")
	# Check the true terrain directly under the two hulls and central bowl,
	# including the middle corridor formerly outside narrow cone coverage.
	var covered:=0
	var surveyed:=0
	for x in range(-110,111,10):
		for z in range(-80,81,10):
			var point:Vector3=hub.to_global(Vector3(x,0,z))
			point.y=game.arena.open_world.height_at(game.arena.open_world._map(point))
			surveyed+=1
			for spot in hub._party_spots:
				var ray:Vector3=point-spot.global_position
				if ray.length()<=spot.spot_range and ray.normalized().dot(-spot.global_basis.z)>=cos(deg_to_rad(spot.spot_angle)):
					covered+=1
					break
	print("PARTY GROUND COVERAGE ",covered,"/",surveyed)
	check(covered>=ceili(surveyed*.90),"wide ground pools reach at least 90 percent of surveyed terrain under the station")
	for i in hub._party_beams.size():
		var beam:MeshInstance3D=hub._party_beams[i]
		var beam_mesh:=beam.mesh as CylinderMesh
		check(beam.visible and is_equal_approx(beam_mesh.height,3480.0),"sky beam triples the previous 1160m length")
		check(beam.material_override is ShaderMaterial,"beam has tapered alpha shader")
		var foot:=beam.position-beam.basis.y*beam_mesh.height*.5
		# Subtracting a 1.74 km float32 half-beam can lose a fraction
		# of a millimeter. Test the rendered foot against the actual head.
		var head:MeshInstance3D=hub._party_beam_heads[i]
		check(foot.distance_to(head.position)<.002 and absf(head.position.y-(hub.DECK_Y+1.20))<.0001,"sweeping beam stays within 2 mm of the actual deck housing")
		var solid:=head.get_node_or_null("SearchlightHeadBody") as StaticBody3D
		check(solid!=null and solid.collision_layer==1 and solid.global_transform.is_equal_approx(head.global_transform),"moving searchlight head retains matching solid transform")
		if solid!=null:
			check(solid.get_child_count()==1 and solid.get_child(0).shape is ConvexPolygonShape3D,"head collider matches tapered visible housing")
		check(beam.find_children("*","CollisionObject3D",true,false).is_empty(),"cosmetic sky beam has no collision")
	var fixture_parent:=hub.get_node("RadioPartyLighting")
	var mounts:=fixture_parent.find_children("SearchlightMount*","MeshInstance3D",false,false)
	var mount_bodies:=fixture_parent.find_children("SearchlightMount*","StaticBody3D",false,false)
	check(mounts.size()==11 and mount_bodies.size()==11,"all eleven permanent mount housings are solid")
	for i in mini(mounts.size(),mount_bodies.size()):
		var mount:=mounts[i] as MeshInstance3D
		var mount_body:=mount_bodies[i] as StaticBody3D
		check(mount_body.position.is_equal_approx(mount.position) and (mount_body.get_child(0).shape as BoxShape3D).size.is_equal_approx((mount.mesh as BoxMesh).size),"fixed mount collision matches geometry")
	hub.set_party_view_distance(1700.0)
	for beam in hub._party_beams:
		check(beam.extra_cull_margin>=30000.0 and is_equal_approx(float((beam.material_override as ShaderMaterial).get_shader_parameter(&"beam_view_far")),1700.0),"distant beam rendering bypasses ordinary mesh culling without changing camera")
	var remote:=preload("res://scripts/party_settlement_beacons.gd").new()
	root.add_child(remote)
	var settlement_points:Array[Vector3]=[Vector3(9000,8,9000),Vector3(-8000,8,-8000)]
	remote.build(settlement_points)
	remote.tick(.2,1.0,.1,1700.0)
	check(remote.beams.size()==4 and remote.spots.size()==4,"two sky and ground fixtures per settlement")
	for i in remote.beams.size():
		check(remote.beams[i].visible and remote.spots[i].visible and (remote.beams[i].position-remote.beams[i].basis.y*1740.0).distance_to(remote.origins[i])<.01,"settlement spotlights remain anchored and active")
	check(remote.celebrations.size()==2 and remote.celebrations[0].visible,"each settlement displays a decorative starburst")
	remote.sweep=remote.CYCLE_SECONDS*.70
	remote.tick(.2,1.0,.001,1700.0)
	var settled:Vector3=remote.celebrations[0].position
	remote.tick(.2,1.0,.1,1700.0)
	check(remote.celebrations[0].visible and remote.celebrations[0].position==settled,"stationary burst retains its settled transform")
	remote.sweep=remote.CYCLE_SECONDS*.98
	remote.tick(.2,1.0,.001,1700.0)
	check(not remote.celebrations[0].visible and remote.celebrations[1].visible,"only the shader's transparent tail skips its draw")
	remote.tick(.2,1.0,.1,1700.0)
	remote.tick(.2,1.0,.1,1700.0)
	check(remote.celebrations[0].visible and remote.celebrations[0].position.y<settled.y,"next volley becomes visible and ascends again")
	remote.tick(.2,0.0,.1,1700.0)
	check(not remote.celebrations[0].visible,"settlement celebrations stop with the song")
	for beam in remote.beams:
		check(not beam.visible,"remote party effects stop with the song")
	remote.queue_free()
	var party_ball:MeshInstance3D=hub._party_ball
	check(hub._party_hatch_open>0.0,"party opens the infield hatch before ball deployment")
	var packed_lift_seen:=false
	var shell_opening_seen:=false
	var staged_pole_seen:=false
	for i in 140:
		hub.set_underside_rainbow(true,.1)
		check(hub._party_ball_low_y>=hub.TRACK_Y-.52-5.65-.002,"the packed lift stays above the storage well floor")
		if party_ball.visible:
			check(hub._party_hatch_open>=.999 and hub._party_ball_high_y>hub.TRACK_Y-.52,"panels emerge only through the open infield hatch")
		if hub._party_pole_sleeves[0].visible and not hub._party_pole_sleeves[1].visible:
			staged_pole_seen=true
		if party_ball.visible and is_zero_approx(hub._party_ball_unfold):
			packed_lift_seen=true
		if hub._party_ball_unfold>0.0 and hub._party_ball_unfold<1.0:
			shell_opening_seen=true
			check(party_ball.position.y>=hub.PARTY_GLOBE_STACK_UP_Y-.002 and hub._party_ball_solid.collision_layer==0,"panels unfold only overhead and have no moving collision")

	var party_world:Node3D=game.arena.open_world
	party_world.update_settlement_party_beacons(.2,1.0,0.0,1760.0)
	party_world._update_party_ship_visibility(8046.72*8046.72)
	hub.set_party_observer_distance(8046.72)
	hub.set_underside_rainbow(true,.1)
	check(party_ball.is_visible_in_tree() and hub._party_beams[0].is_visible_in_tree(),"the actual five-mile party globe and beams are not hidden by ordinary ship streaming")
	check(not hub._party_far_trim.is_empty() and hub._party_far_trim[0].is_visible_in_tree(),"distant hull strobes work without extending terrain")
	hub.set_party_observer_distance(100.0)
	hub.set_underside_rainbow(true,.1)
	check(packed_lift_seen and shell_opening_seen,"the sequence visibly lifts a stack before unfolding")
	check(absf(party_ball.position.y-(hub.TRACK_Y+424.0-hub.PARTY_GLOBE_DOCK_INSET))<.01 and hub._party_ball_low_y>hub.TRACK_Y+103.9,"the giant globe closes more than 100 meters above the track")
	# Read the actual GPU mesh data and mirror the shader's vertex motion.
	# Check the continuous flight path at much finer intervals than the
	# gameplay ticks, including lower plates during both directions.
	var arrays:Array=party_ball.mesh.surface_get_arrays(0)
	var vertices:PackedVector3Array=arrays[Mesh.ARRAY_VERTEX]
	var caps:PackedFloat32Array=arrays[Mesh.ARRAY_CUSTOM0]
	var stacks:PackedFloat32Array=arrays[Mesh.ARRAY_CUSTOM1]
	var low_sweep:=INF
	for tick in range(0,257):
		var unfold:=float(tick)/256.0
		var center_y:=lerpf(hub.PARTY_GLOBE_STACK_UP_Y,hub.PARTY_GLOBE_RAISED_Y-hub.PARTY_GLOBE_DOCK_INSET,hub._party_globe_spread(unfold))
		for v in vertices.size():
			var offset:=v*4
			var tile:=Vector3(caps[offset],caps[offset+1],caps[offset+2])
			var step:=caps[offset+3]
			var packed_y:=stacks[offset+1]
			var progress:=smoothstep(0.0,1.0,clampf((unfold-step*.23)/.77,0.0,1.0))
			var normal:=tile.normalized()
			var raw_axis:=normal.cross(Vector3.UP)
			var axis:=raw_axis.normalized() if raw_axis.length()>.001 else Vector3.RIGHT
			var angle:=acos(clampf(normal.y,-1.0,1.0))*(1.0-progress)
			var piece:Vector3=(vertices[v]-tile).rotated(axis,angle)*lerpf(28.0/320.0,1.0,progress)
			low_sweep=minf(low_sweep,center_y+lerpf(packed_y,tile.y,progress)+piece.y-hub.TRACK_Y)
	print("FIELD RADIO giant globe minimum folding clearance: ",low_sweep,"m above track")
	check(low_sweep>32.0,"all plate vertices stay above the roofline during deployment and reverse stowage")

	check(is_equal_approx(float(hub.PARTY_BALL_RADIUS),320.0) and party_ball.mesh.get_aabb().size.x<640.01,"globe diameter is halved")
	check(hub._rainbow_lens_phases.size()==hub._rainbow_lenses.size() and hub._rainbow_lens_perimeter.size()==hub._rainbow_lenses.size(),"fixed fixture data is prepared before party activation")
	check(not hub._track_dome.visible and hub._track_dome_body.collision_layer==0 and is_equal_approx(float(hub._track_dome_open),1.0),"dome fully opens before deployed globe")
	check(party_ball.mesh.get_meta(&"pentagons",0)==12 and party_ball.mesh.get_meta(&"hexagons",0)==350,"the shell has exactly 362 panels")
	check(float(party_ball.mesh.get_meta(&"packed_radius",100.0))<hub.PARTY_HATCH_RADIUS-.3,"all folded tiles fit within the existing hatch")
	check(party_ball.material_override is ShaderMaterial and bool(party_ball.material_override.get_shader_parameter(&"folding_tiles")),"the real hub uses the animated plate material")
	var globe_body:StaticBody3D=hub._party_ball_solid
	var globe_shape:CollisionShape3D=globe_body.get_child(0)
	check(globe_body.collision_layer==1 and globe_shape.shape is ConvexPolygonShape3D,"the closed globe has one solid faceted hull")
	check(globe_body.transform.is_equal_approx(party_ball.transform),"globe collider follows the actual dock inset and rotation")
	if globe_shape.shape is ConvexPolygonShape3D:
		var hull_points:PackedVector3Array=globe_shape.shape.points
		var hull_bounds:=AABB(hull_points[0],Vector3.ZERO)
		for point:Vector3 in hull_points:
			hull_bounds=hull_bounds.expand(point)
		var visible_bounds:AABB=party_ball.mesh.get_aabb()
		print("FIELD RADIO globe collision envelope: ",hull_bounds," authored mesh: ",visible_bounds)
		check(hull_bounds.position.distance_to(visible_bounds.position)<.1 and hull_bounds.end.distance_to(visible_bounds.end)<.1,"faceted collision matches the visible mesh envelope")
		check(hull_points.size()>12,"collider retains the faceted geometry instead of a coarse proxy")
	check(hub._party_pedestal.visible and hub._party_pedestal_solid.collision_layer==1 and hub._party_pole_height>104.0,"the raised pedestal extends 104 meters from its well lip")
	check(hub._party_pole_stage_length()+hub.PARTY_POLE_OVERLAP<=5.65,"one overlapped section fits into the existing storage depth when the sleeves nest")
	var pole_top:MeshInstance3D=hub._party_pole_sleeves.back()
	check(is_equal_approx(pole_top.position.y+pole_top.scale.y*.5,party_ball.position.y-320.0+hub.PARTY_GLOBE_DOCK_INSET),"the top sleeve connects to the globe without a gap")
	var shell_contact:=INF
	for i in range(0,vertices.size(),3):
		var hit:Variant=Geometry3D.ray_intersects_triangle(Vector3(0,-700,0),Vector3.UP,vertices[i],vertices[i+1],vertices[i+2])
		if hit is Vector3:
			shell_contact=minf(shell_contact,(hit as Vector3).y)
	check(absf(shell_contact+party_ball.position.y-(pole_top.position.y+pole_top.scale.y*.5))<.02,"the collar touches the actual faceted shell")
	check(staged_pole_seen and hub._party_pole_sleeves.size()==20 and hub._party_pedestal_solid.get_child_count()==20,"twenty telescopic sleeves extend in stages, with matching settled collision")
	for i in range(1,hub._party_pole_sleeves.size()):
		var lower:MeshInstance3D=hub._party_pole_sleeves[i-1]
		var upper:MeshInstance3D=hub._party_pole_sleeves[i]
		check(upper.visible and (lower.mesh as CylinderMesh).top_radius>(upper.mesh as CylinderMesh).top_radius,"upper sleeves nest inside the lower sleeves")
		check(upper.position.y-upper.scale.y*.5<lower.position.y+lower.scale.y*.5,"neighboring sleeves overlap without a gap")
	# The real globe must bind the geographic shader, not a plain color.
	# Continent contrast and coastal falloff are rendered in party_optics_render.
	var earth_material := party_ball.material_override as ShaderMaterial
	check(earth_material!=null and earth_material.shader==preload("res://assets/party_mirror_ball.gdshader")
		and bool(earth_material.get_shader_parameter(&"folding_tiles")),"Earth geographic shader is bound to the animated tile mesh")
	check(hub._party_hatch_open==1.0 and hub._party_hatch_panels.size()==2,"two hatch leaves fully open")
	for i in 2:
		check(absf(hub._party_hatch_panels[i].position.x)>9.0 and hub._party_hatch_bodies[i].collision_layer==0,"open leaf retracts beneath the surrounding floor")
	check(hub._party_reflections.size()==12,"twelve bounded reflected light pools")
	check(hub._party_pedestal_base.visible and is_equal_approx(hub._party_pedestal_base.position.y+2.825,hub.TRACK_Y-.52),"pedestal base reaches the track floor")
	check(hub._party_pedestal_base_solid.collision_layer==1 and hub._party_pedestal_base_solid.position.is_equal_approx(hub._party_pedestal_base.position),"visible well support has matching stationary collision")
	check(hub._party_pedestal_base_solid.get_child(0).shape is ConvexPolygonShape3D,"well support collider follows its tapered mesh")
	for spot in hub._party_reflections:
		check(spot.visible and spot.light_energy>10.0 and spot.spot_angle<=6.0 and spot.spot_range==260.0,"reflection projects narrow actual light onto surroundings")
	check(hub._party_beam_heads.size()==11,"all eleven searchlights have physical visual fixtures")
	check(is_equal_approx(hub._party_strength,1.0),"party lighting reaches full strength after fade-in")
	var meridian:Node3D=game.arena.open_world.base
	check(meridian._turrets.size()==2,"two real North Ramp sentries can join the party")
	if meridian._turrets.size()==2:
		var left:Dictionary=meridian._turrets[0]
		var right:Dictionary=meridian._turrets[1]
		var left_arm:Dictionary=left.articulated_arm
		var right_arm:Dictionary=right.articulated_arm
		meridian.update_sentry_party(0.0,0.0)
		var left_home:Vector3=left_arm.elbow.position
		var shoulder_home:Vector3=left_arm.shoulder.position
		var sockets:Array[Basis]=[]
		for name:String in ["shoulder","elbow","wrist"]:
			var joint:Node3D=left_arm[name]
			var bearing:=joint.get_node_or_null("SphericalBearing") as MeshInstance3D
			var cup:=joint.get_node_or_null("SocketRim") as MeshInstance3D
			check(bearing!=null and bearing.mesh is SphereMesh and cup!=null and cup.mesh is TorusMesh,"all three arm points use ball-and-socket visual joints")
			sockets.append(joint.basis)
		var pivot_before:Transform3D=left.pivot.transform
		var casing_before:Transform3D=left.casing.global_transform
		meridian.update_sentry_party(1.0/12.0,1.0)
		check(left.party_model.rotation.y<left.party_pose.y-.25 and right.party_model.rotation.y>right.party_pose.y+.25,"sentries visibly sway in opposite directions on beat")
		check(left_arm.elbow.position.distance_to(left_home)>.1 and left_arm.shoulder.position.is_equal_approx(shoulder_home),"the visible elbow flexes around the anchored shoulder")
		check(left_arm.wrist.position.x<-.15 and right_arm.wrist.position.x>.15,"articulated wrists swing opposite directions")
		for arm:Dictionary in [left_arm,right_arm]:
			check(is_equal_approx(arm.shoulder.position.distance_to(arm.elbow.position),1.31) and is_equal_approx(arm.elbow.position.distance_to(arm.wrist.position),1.11),"both solid arm links keep their length through the dance")
		check(left.pivot.transform.is_equal_approx(pivot_before) and left.casing.global_transform.is_equal_approx(casing_before),"dance leaves the base and its collision untouched")
		meridian.update_sentry_party(0.0,1.0)
		check(left.party_model.rotation.x<left.party_pose.x-.15,"sentries visibly nod on beat")
		meridian.update_sentry_party(2.0/6.0,1.0)
		var dipped:Vector3=left_arm.wrist.position
		check(dipped.y<1.40 and dipped.z<0.0,"the dip motif retracts the wrist and lowers the forearm")
		meridian.update_sentry_party(4.0/6.0,1.0)
		check(left_arm.wrist.position.distance_to(dipped)>.30 and absf(left_arm.wrist.position.x)>.24,"the rolling motif sweeps sideways instead of repeating the dip")
		meridian.update_sentry_party(.9999,1.0)
		var before_wrap:Vector3=left_arm.wrist.position
		meridian.update_sentry_party(.0001,1.0)
		check(left_arm.wrist.position.distance_to(before_wrap)<.003,"dance loop has no jump at the phrase seam")
		var joint_index:=0
		for name:String in ["shoulder","elbow","wrist"]:
			check(left_arm[name].basis.is_equal_approx(sockets[joint_index]),"socket collars do not tilt as the attached links dance")
			joint_index+=1
		meridian.update_sentry_party(0.0,0.0)
		check(left_arm.elbow.position.is_equal_approx(left_home) and left.party_model.position.is_equal_approx(left.party_position),"linked arm and shell both return to their original position")
		check(left.party_model.rotation.is_equal_approx(left.party_pose) and right.party_model.rotation.is_equal_approx(right.party_pose),"both shells return to their ordinary pose")
		var festival_left:MeshInstance3D=left.festival_aurora
		var festival_right:MeshInstance3D=right.festival_aurora
		var ordinary_left:int=left.pulses
		var ordinary_right:int=right.pulses
		check(not festival_left.visible and not festival_right.visible,"festival accents vanish when the show stops")
		meridian.update_sentry_party(3.12/6.0,1.0)
		check(festival_left.visible and festival_right.visible and festival_left.scale.is_equal_approx(festival_right.scale),"paired decorative accents appear together on the shared phrase beat")
		check(festival_left.global_position.y>left.party_model.global_position.y and festival_right.global_position.y>right.party_model.global_position.y,"both accents rise visually above the models")
		meridian.update_sentry_party(3.7/6.0,1.0)
		check(not festival_left.visible and not festival_right.visible,"accents remain intermittent between beats")
		check(left.pulses==ordinary_left and right.pulses==ordinary_right,"festival visuals do not change ordinary pulse state")
		meridian.update_sentry_party(0.0,0.0)
	var cabin_tint:Color=hub._cabin_floor_strip.get_shader_parameter(&"steel_tint")
	var cabin_lantern:Color=hub._cabin_side_finish.get_shader_parameter(&"steel_tint")
	var old_pose:Basis=hub._party_beams[0].basis
	var old_phase:float=hub._rainbow_phase
	hub.set_underside_rainbow(true,.1)
	check(not old_pose.is_equal_approx(hub._party_beams[0].basis),"sky beams sweep")
	check(not cabin_tint.is_equal_approx(hub._cabin_floor_strip.get_shader_parameter(&"steel_tint")) and not cabin_lantern.is_equal_approx(hub._cabin_side_finish.get_shader_parameter(&"steel_tint")),"lift floor strips and cabin lantern join the rainbow palette")
	check(is_equal_approx(fposmod(hub._rainbow_phase-old_phase,1.0),.1*127.0/60.0/6.0),"palette advances one sixth per beat at 127 BPM")
	radio.set_suspended(true)
	check(radio.rainbow_requested() and not radio.is_audible(),"game suspension retains selected party visual state")
	var ball_pose:Transform3D=party_ball.transform
	var phase_before: float=hub._rainbow_phase
	hub.set_underside_rainbow(radio.rainbow_requested(),0.0)
	check(hub._rainbow_active and hub._rainbow_phase==phase_before,"pause freezes rather than removes lights")
	check(party_ball.transform.is_equal_approx(ball_pose) and party_ball.visible,"pause freezes the raised ball")
	radio.set_suspended(false)
	var clock_before: float=game.arena._basin_clock
	game.arena._advance_basin_sky(.1)
	check(game.arena._basin_clock!=clock_before or is_equal_approx(clock_before,fposmod(22.0/24.0-game.arena.BASIN_INITIAL_PHASE,1.0)*game.arena.BASIN_DAY_SECONDS),"party clock advances toward night")
	if hub._rainbow_exhausts.size()==8:
		check(hub._rainbow_exhausts[0].emission!=hub._rainbow_exhausts[4].emission,"different outlets show distinct rainbow colors")
		var before: Color=hub._rainbow_exhausts[0].emission
		for i in 20:
			hub.set_underside_rainbow(true,.1)
		check(hub._rainbow_exhausts[0].emission!=before,"hues change between distinct color bands")
		var left:Color=hub._party_tint(1.0/6.0-.0001)
		var right:Color=hub._party_tint(1.0/6.0+.0001)
		check(Vector3(left.r,left.g,left.b).distance_to(Vector3(right.r,right.g,right.b))<.01,"color remains continuous across beat boundary")
	radio.toggle_station()
	await frames(2)
	check(not radio.rainbow_requested() and hub._rainbow_active and hub._party_strength>0.0,"manual radio pause begins a fade instead of instantly stopping rainbow")
	check(not game.player.motorcycle_party_charge.call(),"song pause removes bonus without changing the ordinary charge")
	var previous_ball_y:float=party_ball.position.y
	hub.set_underside_rainbow(false,.1)
	check(party_ball.visible and party_ball.position.y<previous_ball_y and hub._party_ball_unfold<1.0,"globe begins folding and lowering smoothly")
	for i in 105:
		hub.set_underside_rainbow(false,.1)
		game.arena.set_radio_environment(false,false,.1)
		check(hub._party_ball_low_y>=hub.TRACK_Y-.52-5.65-.002,"retracting stack stays above the well floor")
		if party_ball.position.y<hub.PARTY_GLOBE_STACK_UP_Y-.02:
			check(is_zero_approx(hub._party_ball_unfold),"only the packed stack can descend into the hatch")
		if hub._party_hatch_open<.999:
			check(not party_ball.visible and is_zero_approx(hub._party_ball_rise),"hatch never closes over visible globe")
	check(not hub._rainbow_active and hub._party_strength==0.0,"manual stop completes the fade")
	for head:MeshInstance3D in hub._party_beam_heads:
		var body:=head.get_node("SearchlightHeadBody") as StaticBody3D
		check(body.collision_layer==1 and body.global_transform.is_equal_approx(head.global_transform),"parked spotlight stays physically solid after song exit")
	var cabin_night:float=smoothstep(0.0,1.0,hub._last_cabin_night)
	var normal_strip:=Color("#54a6a0").lerp(Color("#b78753"),cabin_night)
	check(normal_strip.is_equal_approx(hub._cabin_floor_strip.get_shader_parameter(&"steel_tint")),"lift strips restore the normal day/night finish after the song")
	check(not party_ball.visible and hub._party_ball_rise==0.0,"manual stop removes mirror ball and resets rise")
	check(not hub._party_pedestal.visible and not hub._party_pedestal_base.visible and hub._party_ball_solid.collision_layer==0 and hub._party_pedestal_solid.collision_layer==0,"parked ball and pedestal do not obstruct the floor")
	check(hub._party_pedestal_base_solid.collision_layer==0,"hidden well support collision is disabled")
	check(is_zero_approx(hub._party_hatch_open),"hatch closes after retraction")
	check(hub._track_dome.visible and hub._track_dome_body.collision_layer==1 and is_zero_approx(float(hub._track_dome_open)),"dome closes only after globe stows")
	for i in 2:
		check(hub._party_hatch_panels[i].position.is_zero_approx() and hub._party_hatch_bodies[i].collision_layer==1,"closed hatch restores flush floor support")
	for spot in hub._party_reflections:
		check(not spot.visible,"mirror reflections stop after retraction")
	check(not hub._rainbow_active and not game.arena._radio_party,"pause restores fixtures and ordinary clock")
	check(hub._rainbow_lenses.size()>16 and hub._rainbow_lenses.size()==hub._rainbow_lens_materials.size(),"inactive show retains prepared fixture inventory")
	for fixture:MeshInstance3D in hub._rainbow_lenses:
		check(fixture.material_override==hub._colors["light"],"inactive fixture uses ordinary material, not cached show finish")
	check(game.arena.mats["window"].albedo_color.is_equal_approx(original_window),"party restores original diffuse window color")
	for band in hub._rainbow_perimeter:
		check(not band.visible,"party perimeter is hidden when manually paused")
	for spot in hub._party_spots:
		check(not spot.visible,"ground spots stop on manual radio pause")
	for beam in hub._party_beams:
		check(not beam.visible,"sky beams stop on manual radio pause")
	for mat: StandardMaterial3D in hub._rainbow_exhausts:
		check(mat.emission==hub._colors["thruster_glow"].emission,"paused radio restores normal exhaust finish")
	radio.toggle_station()
	await frames(3)
	check(radio.rainbow_requested() and hub._rainbow_active,"resuming the recording restores the effect")
	var storm_index: int=-1
	for index in Catalogue.TRACKS.size():
		if Catalogue.TRACKS[index][0]=="Thunderstruck":
			storm_index=index
			break
	check(storm_index>=0 and radio.select_track(storm_index),"storm recording is selectable")
	await frames(3)
	check(radio.storm_requested() and game.arena._radio_storm and not game.arena._radio_party,"storm replaces party state")
	# Use the same radio predicates that feed the gameplay weather tick.
	weather.tick(2.0,Vector3.ZERO,0.0,true,radio.rain_requested() or radio.storm_requested(),false,radio.rainbow_requested())
	check(weather.visible and is_equal_approx(weather.intensity,1.0),"Thunderstruck forces rain even at a naturally dry clock")
	radio.toggle_station()
	await frames(2)
	check(not radio.storm_requested() and not game.arena._radio_storm,"manual pause cancels the song storm")
	weather.tick(2.0,Vector3.ZERO,0.0,true,radio.rain_requested() or radio.storm_requested(),false,radio.rainbow_requested())
	check(not weather.visible and is_zero_approx(weather.intensity),"paused storm gives way to natural weather")
	radio.toggle_station()
	await frames(2)
	check(radio.storm_requested() and game.arena._radio_storm,"resuming restores song storm")
	game._open_jukebox()
	picker.select(picker.get_item_index(106))
	picker.item_selected.emit(picker.selected)
	check(game._jukebox_ambience==6 and not radio.tuned,"cabinet selects the original western score without loading a radio track")
	for i in Score.manual_track_count():
		var item := picker.get_item_index(200+i)
		check(item>=0 and picker.get_item_text(item).contains(Score.manual_display_title(i)),"every original score is named in the picker")
	picker.select(picker.get_item_index(200+Score.AMBIENT.size()-1))
	picker.item_selected.emit(picker.selected)
	check(game._jukebox_ambience==100+Score.AMBIENT.size()-1 and not radio.tuned,"cabinet queues an exact original score and stops radio")
	game._sync_jukebox_picker()
	check(picker.get_selected_id()==200+Score.AMBIENT.size()-1,"reopening picker retains the selected original score")
	picker.select(0)
	picker.item_selected.emit(0)
	check(not radio.tuned and radio.stream==null,"jukebox off releases selected recording")
	game._close_jukebox()
	await frames(18)
	radio.toggle_station()
	await frames(2)
	var normal_radio_gain: float=radio.volume_db
	var normal_crackle_gain: float=crackle.volume_db
	game._pause(true)
	radio.set_process(false)
	check(radio.playing and not radio.tuned and not radio.suppresses_ambient_weather() and not radio.is_audible(),"game-over releases radio controls immediately but retains a fading stream")
	radio._process(FieldRadio.DEATH_FADE_SECONDS*.5)
	check(radio.playing and radio.volume_db<normal_radio_gain-4.0 and radio.volume_db>normal_radio_gain-12.0 and crackle.volume_db<normal_crackle_gain,"game-over gradually attenuates recording and receiver crackle")
	radio.finished.emit()
	check(radio.track_index==-1 and not radio.loading,"fade cannot advance to another track")
	radio._process(FieldRadio.DEATH_FADE_SECONDS*.5)
	check(not radio.playing and not radio.tuned and radio.stream==null and not crackle.playing and is_equal_approx(radio.volume_db,FieldRadio.STATION_DB),"completed game-over fade releases streams and restores station gain")
	if bad==0:
		print("CRACKSHOT FIELD RADIO PASS: 22 complete offline tracks, shuffled bags, independent gear, wheel slow motion, persistent transport and quiet Master-routed crackle")
	quit(int(bad>0))
