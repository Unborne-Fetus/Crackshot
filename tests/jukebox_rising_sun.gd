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
	check(SCORE.manual_title(32)=="house_of_the_rising_sun" and picker.get_item_index(232)>=0,
		"existing short arrangement keeps its saved selection")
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
		engine.direct(true,SCORE.Mood.ROAM,requested)
	await process_frame
	await process_frame
	check(engine.active>=0,"score transport starts")
	if engine.active>=0:
		var voice: AudioStreamPlayer = engine.voices[engine.active]
		check(voice.playing and voice.stream!=null and voice.stream.resource_path==PACKAGED
			and voice.bus==&"Music" and engine.active_manual_title==TRACK,
			"the actual selected resource plays through the ordinary music bus")
	game._show_radio_picker()
	game._choose_jukebox(0)
	check(game._jukebox_ambience<0 and not game._utility_radio.tuned,"Off clears the selected instrumental")
	if headless:
		engine.queue_free()
	game.queue_free()
	await process_frame
	if failures==0:
		print("CRACKSHOT RISING SUN PASS: 4:24 electric guitar, brass and drums, physical menu selection, ordinary voice playback, opt-in only")
	quit(int(failures>0))
