extends SceneTree
## Workshop has an independent early return in the main scene. Test that
## its real entry and Pause/Resume buttons still reach the two-voice mixer.
const GAME := preload("res://main.tscn")
const AMBIENCE := preload("res://scripts/world_ambience.gd")
const SCORE := preload("res://scripts/frontier_score.gd")
var failures := 0

func _initialize() -> void:
	call_deferred("_run")

func check(ok: bool, what: String) -> void:
	if not ok:
		failures += 1
		printerr("WORKSHOP AMBIENCE FAIL: ",what)

func frames(amount: int) -> void:
	for i in amount:
		await process_frame

func _wait_workshop_transfer(game: Node3D) -> void:
	for _frame in 240:
		if not game._workshop_transit:
			break
		await physics_frame
	assert(not game._workshop_transit,"workshop elevator transfer finishes within four physics seconds")


func _run() -> void:
	var game := GAME.instantiate()
	game.campaign_save_path="user://qa_workshop_ambience.cfg"
	game.reward_save_path="user://qa_workshop_ambience.rewards.cfg"
	game.audio_settings_path="user://qa_workshop_ambience.audio.cfg"
	game.graphics_settings_path="user://qa_workshop_ambience.graphics.cfg"
	root.add_child(game)
	await frames(1)
	# Headless game boot normally omits actual audio nodes. Attach the
	# production class; all routing below still runs through the main scene.
	if not is_instance_valid(game.ambience):
		game.ambience=AMBIENCE.new()
		game.add_child(game.ambience)
	var bed: AMBIENCE = game.ambience
	if not is_instance_valid(game.frontier_score):
		game.frontier_score = SCORE.new()
		game.add_child(game.frontier_score)
	var music: SCORE = game.frontier_score
	await frames(32)
	check(music.audible and music.requested_menu,"title retains its original menu cue")
	check(not bed._lanes[0].voice.playing and not bed._lanes[1].voice.playing,
		"the undecided title has no environmental bed")
	game._workshop_button.pressed.emit()
	await _wait_workshop_transfer(game)
	game.player.relocate_player(game._surface_workshop.materials_gallery.entry_position())
	game._apply_capture_state(1.0,true)
	await frames(70)
	check(game.playing and game._materials_workshop() and bed._audible_scene==AMBIENCE.Zone.INTERIOR and bed._wanted,
		"entering the actual Materials Workshop starts its indoor bed")
	check(not music.audible,"entering the gallery does not inherit the automatic campaign score")
	game._jukebox_ambience=100
	game._direct_frontier_score()
	check(music.audible and not music.requested_title.is_empty(),"an explicit jukebox manual selection remains allowed")
	game._jukebox_ambience=-1
	game._pause(false)
	# Judge release against elapsed time, not an unbounded headless frame
	# rate: the galleries can arrive after a real elevator transfer now.
	var fade_deadline := Time.get_ticks_msec()+900
	while Time.get_ticks_msec()<fade_deadline and (bed._lanes[0].voice.playing or bed._lanes[1].voice.playing):
		await process_frame
	check(not bed._lanes[0].voice.playing and not bed._lanes[1].voice.playing and not bed._wanted,
		"pausing inside the Workshop releases its ambient voices")
	game.play_button.pressed.emit()
	game._apply_capture_state(1.0,true)
	await frames(18)
	check(game.playing and bed._wanted and bed._audible_scene==AMBIENCE.Zone.INTERIOR
		and (bed._lanes[0].voice.playing or bed._lanes[1].voice.playing),
		"the normal Resume action restores ambience from the same interior clip")
	game._pause(false)
	game._exit_surface_workshop()
	await frames(2)
	game._workshop_button.pressed.emit()
	await _wait_workshop_transfer(game)
	game._apply_capture_state(1.0,true)
	await frames(38)
	check(game.playing and is_instance_valid(game._surface_workshop) and not game._materials_workshop()
		and bed._wanted and bed._audible_scene==AMBIENCE.Zone.INTERIOR,
		"the Models entrance uses interior routing too")
	check(not music.audible,"the Models gallery also suppresses automatic score")
	game._pause(false)
	await frames(36)
	var settle := Time.get_ticks_msec()+130
	while Time.get_ticks_msec()<settle:
		await process_frame
	game.queue_free()
	await frames(2)
	if failures==0:
		print("CRACKSHOT WORKSHOP AMBIENCE PASS: both actual Workshop entrances, pause silence and ordinary Resume")
	quit(int(failures>0))
