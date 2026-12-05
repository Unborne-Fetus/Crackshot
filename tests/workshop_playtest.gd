extends SceneTree

const Game = preload("res://main.tscn")
const Stream = preload("res://scripts/playtest_stream.gd")
const Save = preload("res://scripts/campaign_save.gd")
const State := "user://qa_workshop_playtest.cfg"

func _initialize() -> void:
	call_deferred("_run")

func _key(code: Key, down: bool) -> InputEventKey:
	var event := InputEventKey.new()
	event.physical_keycode = code
	event.pressed = down
	return event

func _run() -> void:
	assert(Save.clear([State,State+".rewards"]))
	var game: Node3D = Game.instantiate()
	game.campaign_save_path = State
	game.reward_save_path = State+".rewards"
	root.add_child(game)
	await process_frame
	var origin: Vector3 = game.player.global_position
	var age: int = game._surface_age.checkpoint()
	game._enter_surface_workshop()
	game._apply_capture_state(1.0,true)
	assert(game.capture_confirmed)
	game._input(_key(KEY_N,true))
	assert(not game._playtest.has_recording() and game._playtest_marker_pressed<0)
	game._input(_key(KEY_N,false))
	game._playtest_opt_toggled(true)
	var stream := Stream.new()
	stream.spool_directory = "user://qa-workshop-"+str(OS.get_process_id())
	game.add_child(stream)
	stream.set_process(false)
	assert(stream.configure(true,"",""))
	game._playtest_stream = stream
	game._input(_key(KEY_N,true))
	assert(game._playtest.has_recording())
	game._input(_key(KEY_N,false))
	var material_report: Dictionary = JSON.parse_string(game._playtest.contents("qa").get_string_from_utf8())
	assert(material_report.timeline[-1].zone.begins_with("Surface Workshop / Materials"))
	assert(material_report.important.size()==1 and not material_report.has("important_notes"))
	assert(stream._queued().size()==1)
	game._pause(false)
	assert(game.player.global_position.is_equal_approx(origin))
	assert(not game.playing and not game.started and not FileAccess.file_exists(State))
	assert(game._surface_age.checkpoint()==age)

	# The native uploader is local-only and processing is disabled in this fixture.
	game._playtest_opt_toggled(false)
	game._playtest_opt_toggled(true)
	game._open_workshop_models()
	await process_frame
	game._apply_capture_state(1.0,true)
	var room: Node3D = game._surface_workshop
	assert(is_instance_valid(room) and room.has_method(&"active_title"))
	var wildlife_case := -1
	for i in room._factory.catalog.size():
		if room._factory.catalog[i].id=="fauna_19":
			wildlife_case = i
			break
	assert(wildlife_case>=0)
	game.player.relocate_player(room.to_global(room._positions[wildlife_case]+Vector3(0,.10,1.5)))
	game._apply_capture_state(1.0,true)
	room.update_case(game.player.global_position)
	assert(room.active_title()=="Orchid Siphon")
	game._input(_key(KEY_N,true))
	var marked_at: int = game._playtest_marker_pressed
	assert(marked_at>=0)
	game._tick_playtest_marker_hold(marked_at+game.MARKER_HOLD_MS)
	assert(game._playtest_marker_editor.visible)
	game._input(_key(KEY_N,false))
	assert(not game._playtest_marker_open_key_pending)
	game._playtest_marker_text.text_submitted.emit("The model clip is wrong")
	var model_report: Dictionary = JSON.parse_string(game._playtest.contents("qa").get_string_from_utf8())
	assert(model_report.timeline[-1].zone=="Surface Workshop / Models / Orchid Siphon")
	assert(model_report.timeline[-1].movement=="INSPECT")
	assert(model_report.timeline[-1].position_m==[0.0,0.0,0.0])
	assert(model_report.important_notes[0].description=="The model clip is wrong")
	var files := stream._queued()
	assert(files.size()==2)
	var model_chunks := 0
	for name: String in files:
		var path := stream.spool_directory.path_join(name)
		var chunk: Dictionary = JSON.parse_string(FileAccess.get_file_as_string(path))
		if chunk.timeline[-1].zone.begins_with("Surface Workshop / Models / "):
			assert(chunk.important_notes[0].description=="The model clip is wrong")
			model_chunks += 1
		assert(DirAccess.remove_absolute(path)==OK)
	assert(model_chunks==1)
	assert(not game._playtest_marker_editor.visible and game.playing and game.player.active)
	game._pause(false)
	assert(not is_instance_valid(game._surface_workshop) and not game._playtest_marker_hint.visible)
	assert(game.player.global_position.is_equal_approx(origin))
	assert(not FileAccess.file_exists(State) and game._surface_age.checkpoint()==age)
	game.free()
	assert(Save.clear([State,State+".rewards"]))
	print("CRACKSHOT WORKSHOP PLAYTEST PASS: opt-in, contextual marks, descriptions, no campaign effects")
	quit(0)
