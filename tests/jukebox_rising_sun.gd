extends SceneTree
const GAME := preload("res://main.tscn")
const SCORE := preload("res://scripts/frontier_score.gd")
const TRACK := "house_of_the_rising_sun_full_band"
const PACKAGED := "res://audio/jukebox/house_of_the_rising_sun_full_band.ogg"
var failures: int

func _initialize() -> void:
	call_deferred("_run")

func check(ok: bool, detail: String) -> void:
	if not ok:
		failures+=1
		printerr("CRACKSHOT RISING SUN FAIL: ",detail)

func real_wait_ms(duration_ms: int) -> void:
	var until := Time.get_ticks_msec()+duration_ms
	while Time.get_ticks_msec()<until:
		OS.delay_msec(5)
		await process_frame

func _run() -> void:
	var game := GAME.instantiate()
	var stamp := str(Time.get_ticks_usec())
	game.campaign_save_path="user://rising-sun-"+stamp+".cfg"
	game.reward_save_path="user://rising-sun-reward-"+stamp+".cfg"
	root.add_child(game)
	current_scene=game
	await process_frame
	check(game._jukebox_ambience==-1 and TRACK not in SCORE.ROAM_POOL and TRACK not in SCORE.RIDING
		and TRACK not in SCORE.SPECIAL.values(),"track is absent from automatic gameplay playlists and off by default")
	var index := -1
	for i in SCORE.manual_track_count():
		if SCORE.manual_title(i)==TRACK:
			index=i
			break
	var picker: OptionButton=game.jukebox_picker
	var sun_rows := 0
	for i in picker.item_count:
		if picker.get_item_text(i).to_lower().contains("house of the rising sun"):
			sun_rows+=1
	check(sun_rows==1 and not ResourceLoader.exists("res://audio/frontier_score/house_of_the_rising_sun.ogg"),
		"only the electric arrangement is selectable and packaged")
	var row := picker.get_item_index(200+index)
	check(index>=0 and row>=0 and picker.get_item_text(row).contains("House of the Rising Sun (Full Electric Band)"),
		"named full-band arrangement is present in the actual physical cabinet selector")
	var stream := ResourceLoader.load(PACKAGED,"AudioStreamOggVorbis") as AudioStreamOggVorbis
	check(stream!=null and absf(stream.get_length()-263.523)<0.25,"full stereo local Vorbis resource can be loaded")
	if row<0 or stream==null:
		quit(1)
		return
	game._start(false)
	game._apply_capture_state(.3,true)
	var cabinet: Node3D = game._crew_quarters()
	game.player.relocate_player(cabinet.to_global(cabinet.JUKEBOX_SITE+Vector3(0,.10,-1.25)))
	game.current_range=game.ARENA.RangeId.ATRIUM
	check(game._can_use_jukebox(),"the physical jukebox is usable at the cabinet")
	game._open_jukebox()
	check(game._jukebox_card.visible and not game.playing,"real cabinet opens without starting audio")
	picker.item_selected.emit(row)
	var requested := SCORE.manual_title(game._jukebox_ambience-100)
	check(requested==TRACK and picker.get_selected_id()==200+index and not game._utility_radio.tuned,
		"manual choice selects the new score on the existing transport without tuning remote radio")
	game._close_jukebox()
	var engine: Node = game.frontier_score
	var headless := DisplayServer.get_name()=="headless"
	if headless:
		# Headless gameplay intentionally has no music nodes. Exercise the
		# same live mixer transport with the actual cabinet selection.
		engine=SCORE.new()
		root.add_child(engine)
		game.frontier_score=engine
		game._direct_frontier_score()
	await process_frame
	await process_frame
	check(engine.active>=0,"score transport starts")
	if engine.active>=0:
		var voice: AudioStreamPlayer = engine.voices[engine.active]
		check(voice.playing and voice.stream!=null and voice.stream.resource_path==PACKAGED
			and voice.bus==&"Music" and engine.active_manual_title==TRACK,
			"the actual selected resource plays through the ordinary music bus")
		check(is_equal_approx(engine.voice_levels[engine.active],SCORE.LEVEL_DB-10.6),
			"the louder electric master is trimmed to the same stage level")
		voice.seek(47.0)
		await real_wait_ms(150)
		await process_frame
		game._pause(false)
		game._direct_frontier_score()
		engine._process(1.0)
		var frozen := voice.get_playback_position()
		var retained: AudioStream = voice.stream
		check(voice.stream_paused and frozen>40 and retained!=null,
			"the actual pause menu holds a nonzero playhead and does not unload custom score")
		await real_wait_ms(150)
		check(absf(voice.get_playback_position()-frozen)<.12,"a long pause does not advance the recording")
		game.play_button.pressed.emit()
		game._apply_capture_state(.3,true)
		game._direct_frontier_score()
		engine._process(.1)
		await real_wait_ms(150)
		check(not voice.stream_paused and voice.stream==retained and voice.get_playback_position()>40,
			"actual Resume keeps the same recording and playhead")
	# The real cabinet pauses the old stream. A different recording must
	# stay silent until close, then reach a useful level without a four-second ramp.
	engine.set_process(false)
	game._open_jukebox()
	game._direct_frontier_score()
	engine._process(.05)
	var replacement := SCORE.manual_title(0)
	picker.item_selected.emit(picker.get_item_index(200))
	game._direct_frontier_score()
	engine._process(.05)
	check(game._jukebox_card.visible and engine.active<0,"changed recording is silent until the actual cabinet closes")
	game._close_jukebox()
	game._apply_capture_state(.3,true)
	game._direct_frontier_score()
	engine._process(SCORE.CONTEXT_BLEND*.5)
	var new_voice: AudioStreamPlayer = engine.voices[engine.active] if engine.active>=0 else null
	check(new_voice!=null and new_voice.playing and new_voice.stream.resource_path==SCORE.recording_path(replacement)
		and is_equal_approx(engine.gains[engine.active],.5),"cabinet replacement is playing at its mid-fade gain within 0.4 seconds")
	await real_wait_ms(130)
	check(new_voice!=null and new_voice.get_playback_position()>.02,"the replacement decoder advances after the cabinet closes")
	engine._process(SCORE.CONTEXT_BLEND*.5)
	check(new_voice!=null and is_equal_approx(new_voice.volume_db,SCORE.LEVEL_DB),"cabinet replacement reaches the existing authored level within 0.8 seconds")
	game._show_radio_picker()
	game._choose_jukebox(0)
	check(game._jukebox_ambience<0 and not game._utility_radio.tuned,"Off clears the selected track")
	if headless:
		engine.queue_free()
	game.queue_free()
	await process_frame
	if failures==0:
		print("CRACKSHOT RISING SUN PASS: 4:24 electric guitar, brass and drums, physical menu selection, ordinary voice playback, opt-in only")
	quit(int(failures>0))
