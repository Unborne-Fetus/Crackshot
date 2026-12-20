extends SceneTree
const Report = preload("res://scripts/playtest_report.gd")
const MainScene = preload("res://main.tscn")
var failures := 0

func _initialize() -> void:
	call_deferred(&"_test")

func check(result: bool, message: String) -> void:
	if not result:
		failures += 1
		printerr("PLAYTEST REPORT FAIL: ",message)

func _escape() -> void:
	var escape := InputEventKey.new()
	escape.physical_keycode = KEY_ESCAPE
	escape.pressed = true
	Input.parse_input_event(escape)
	await process_frame
	var up := InputEventKey.new()
	up.physical_keycode = KEY_ESCAPE
	Input.parse_input_event(up)
	await process_frame

func _test() -> void:
	var game := MainScene.instantiate()
	var profile := "user://test-playtest-"+str(OS.get_process_id())+"-"+str(Time.get_ticks_usec())
	game._playtest_folder = profile.path_join("reports")
	game.campaign_save_path = profile.path_join("campaign.cfg")
	if not OS.has_feature("windows"):
		game._install_playtest_stream()
		game._playtest_stream.spool_directory = profile.path_join("stream")
	DirAccess.make_dir_recursive_absolute(profile)
	root.add_child(game)
	await process_frame
	check(not game._playtest.enabled and game._playtest.contents(game.version).is_empty(),"no opt-in or data at startup")
	game._playtest_button.pressed.emit()
	check(game._playtest_card.visible and game._playtest_export.disabled,"real menu opens, no empty export")
	game._playtest_opt_in.button_pressed = true
	check(game._playtest.enabled,"opt-in control enables local recording")
	if not OS.has_feature("windows"):
		game._playtest_stream_open.pressed.emit()
		check(game._playtest_stream_card.visible and not game._playtest_stream.enabled,"continuous upload is explicitly off by default")
		check(game._playtest_stream_url.text==game.PLAYTEST_UPLOAD
			and game.PLAYTEST_PAIR_PAGE.ends_with("/pair"), "the real UI defaults to Project Desk upload and private pairing")
		var stored_token := "synthetic-token-from-old-account-0123456789"
		game._playtest_stream.set_process(false) # Do not contact either real endpoint.
		game._resume_playtest_stream(game.RETIRED_PLAYTEST_UPLOAD,stored_token)
		check(not game._playtest_stream.enabled and game._playtest_stream_url.text==game.PLAYTEST_UPLOAD
			and game._playtest_stream_key.text.is_empty() and game._playtest_stream_status.text.contains("Select Start"),
			"retired preferences never send automatically, and explicitly offer reconnection")
		game._enable_playtest_stream()
		check(game._playtest_stream.current_pairing_token(game.PLAYTEST_UPLOAD)==stored_token
			and game._playtest_reconnect_token.is_empty(), "explicit Start tries the saved token only with the intended new URL")
		game._disable_playtest_stream()
		var custom_url := "https://test.example/v1/chunks"
		game._resume_playtest_stream(custom_url,stored_token)
		check(game._playtest_stream_url.text==custom_url
			and game._playtest_stream.current_pairing_token(custom_url)==stored_token,
			"existing custom destinations resume unchanged")
		game._disable_playtest_stream()
		game._playtest_stream.set_process(true)
		game._playtest_stream_url.text = "http://example.test/data"
		game._enable_playtest_stream()
		check(not game._playtest_stream.enabled and not game._playtest_stream_error.is_empty(),"malformed pairing never enables a request")
		game._playtest_stream_url.clear()
		game._enable_playtest_stream()
		check(game._playtest_stream.enabled,"explicit local-only continuous opt-in")
		var stream: Node = game._playtest_stream
		var spool: String = stream.spool_directory
		DirAccess.make_dir_recursive_absolute(spool)
		var local_copy := spool.path_join("chunk-local-"+"a".repeat(32)+".json")
		var disk := FileAccess.open(local_copy,FileAccess.WRITE)
		disk.store_string("test-only queued report")
		disk.close()
		game._playtest_queue_open.pressed.emit()
		check(game._playtest_queue_view.visible and not game._playtest_stream_card.visible
			and game._playtest_queue_view._reports.item_count==1 and game._playtest_queue_view._retry.disabled,
			"real Windows panel opens the local queue and disables retry for unpaired or unreadable clips")
		await _escape()
		check(not game._playtest_queue_view.visible and game._playtest_stream_card.visible
			and game._playtest_queue_open.has_focus() and FileAccess.file_exists(local_copy),
			"Escape closes the queue without changing consent or files")
		game._playtest_stream_clear_button.pressed.emit()
		check(game._playtest_stream_clear_card.visible and not game._playtest_stream_card.visible
			and game._playtest_stream_clear_summary.text.contains("1 queued report for local-only recording")
			and game._playtest_stream_clear_cancel.has_focus() and FileAccess.file_exists(local_copy),
			"real clear menu shows scope and count and focuses safe cancellation")
		await _escape()
		check(game._playtest_stream_card.visible and not game._playtest_stream_clear_card.visible
			and FileAccess.file_exists(local_copy),"Escape cancels without removing the queued copy")
		game._playtest_stream_clear_button.pressed.emit()
		game._playtest_stream_clear_confirm.pressed.emit()
		check(game._playtest_stream_card.visible and not FileAccess.file_exists(local_copy)
			and stream.enabled and game._playtest_stream_notice.text=="1 local report deleted.",
			"explicit confirmation deletes only the local queued copy while leaving consent active")
		game._playtest_stream_clear_button.pressed.emit()
		check(game._playtest_stream_clear_confirm.disabled,"an empty queue cannot be confirmed destructively")
		game._playtest_stream_clear_cancel.pressed.emit()

		await _escape()
		check(game._playtest_card.visible and not game._playtest_stream_card.visible,"Escape returns to the report menu")
	await _escape()
	check(not game._playtest_card.visible and game._title_screen.visible,"Escape closes the report panel")
	game._start(false)
	for i in 10:
		await process_frame
	check(game._playtest.has_recording(),"live scene records the actual player after entering gameplay")
	var mark := InputEventKey.new()
	mark.physical_keycode = KEY_N
	mark.pressed = true
	var real_image := Image.create_empty(64,48,false,Image.FORMAT_RGB8)
	real_image.fill(Color.CORAL)
	var old_manual := Image.create_empty(64,48,false,Image.FORMAT_RGB8)
	old_manual.fill(Color.SEA_GREEN)
	game._playtest.store_image(old_manual,Time.get_ticks_msec())
	var before_still: PackedByteArray = game._playtest._view.duplicate()
	var stream_before: Node = game._playtest_stream
	var before_spool: Array[String] = stream_before._queued(true) if stream_before!=null else []
	game._input(mark)
	var canceled_ms: int = game._playtest_marker_pressed
	game._playtest.store_image(real_image,canceled_ms,true)
	if stream_before!=null:
		stream_before.store_image(real_image,canceled_ms,true,true)
	game._tick_playtest_marker_hold(canceled_ms+game.MARKER_HOLD_MS)
	game._playtest_marker_text.text = "Discard this draft"
	await _escape()
	var canceled: Dictionary = JSON.parse_string(game._playtest.contents(game.version).get_string_from_utf8())
	check(game.player.active and game.playing and not game._playtest_marker_editor.visible
		and game._playtest_marker_hint.text=="MARK CANCELED" and not canceled.has("important")
		and not canceled.has("important_notes") and game._playtest._view==before_still,
		"Escape cancels only the draft bookmark and still, leaving the prior still and active gameplay")
	if stream_before!=null:
		check(stream_before.enabled and stream_before._queued(true)==before_spool
			and stream_before._pending_frame.is_empty() and stream_before._report.has_recording(),
			"Escape leaves ongoing upload recording and already queued files intact")
	game._input(mark)
	check(game._playtest_marker_hint.visible and game._playtest_marker_hint.text=="IMPORTANT MOMENT MARKED",
		"N marks active gameplay and confirms it")
	var marked_time: int = game._playtest_marker_pressed
	game._tick_playtest_marker_hold(marked_time+game.MARKER_HOLD_MS)
	check(game._playtest_marker_editor.visible and not game.player.active and game.arsenal.input_suspended,
		"holding N opens the editor without moving the rider")
	check(Report.IMPORTANT_DESCRIPTION_LIMIT==16384 and Report.IMPORTANT_DESCRIPTION_WORDS==1000 and game._playtest_marker_text.max_length==0,
		"the local marker editor uses the same word and byte limits without silent truncation")
	var raw_before: Dictionary = JSON.parse_string(game._playtest.contents(game.version).get_string_from_utf8())
	check(not raw_before.has("important") and game._playtest.pending_important(marked_time),"the still-open draft is not exportable")
	var note_prefix := "The ladder is hard to see — west side. "
	var long_note := note_prefix + "guard ".repeat(999-game._playtest.description_word_count(note_prefix))+"END"
	check(game._playtest.description_word_count(long_note)==1000 and long_note.length()>500,"the fixture exercises the full local word limit")
	game._playtest_marker_text.text = long_note+" extra"
	game._playtest_marker_text.text_submitted.emit(game._playtest_marker_text.text)
	check(game._playtest_marker_editor.visible and game._playtest.pending_important(marked_time),"over-limit submission preserves the editable draft and mark")
	game._update_playtest_description_count(long_note)
	check(game._playtest_marker_detail.text.begins_with("1000/1000 words"),"live counter reports the exact word boundary")
	game._playtest_marker_text.text = long_note
	game._playtest_marker_text.text_submitted.emit(game._playtest_marker_text.text)
	check(not game._playtest_marker_editor.visible and game.player.active and not game.arsenal.input_suspended,
		"submitting the note restores gameplay controls")
	var raw_after: Dictionary = JSON.parse_string(game._playtest.contents(game.version).get_string_from_utf8())
	var notes: Array = raw_after.get("important_notes",[])
	check(notes.size()==1 and notes[0].description==long_note
		and raw_after.timeline.any(func(sample: Dictionary): return is_equal_approx(sample.seconds_before_end,notes[0].seconds_before_end)),
		"saved description uses the original mark time, including Unicode")
	if DisplayServer.get_name()!="headless":
		while Time.get_ticks_msec()-game._playtest_marker_editor_closed<205:
			await process_frame
		await RenderingServer.frame_post_draw
	await _escape()
	check(not game.playing and game.menu.visible,"Escape pauses real gameplay before report export")
	var live: Dictionary = JSON.parse_string(game._playtest.contents(game.version).get_string_from_utf8())
	check(live.timeline[0].zone != "" and live.timeline[0].position_m.size()==3,"live report includes current zone and position")
	var points: Array = live.get("important",[])
	check(points.size()==1 and live.timeline.any(func(sample: Dictionary): return is_equal_approx(sample.seconds_before_end,float(points[0]))),
		"important offset anchors to an actual sample without replacing the timeline")
	if DisplayServer.get_name()!="headless":
		check(live.has("frame"),"actual edit run grabs gameplay frame before menu appears")
	game._playtest_button.pressed.emit()
	check(not game._playtest_export.disabled and not DirAccess.dir_exists_absolute(game._playtest_folder),"no report file before user export")
	if DisplayServer.get_name()=="headless":
		game._playtest_export.pressed.emit()
		var files := DirAccess.get_files_at(game._playtest_folder)
		check(files.size()==1 and files[0].ends_with(".json"),"actual export button writes one attachable file")
		for name: String in files:
			DirAccess.remove_absolute(game._playtest_folder.path_join(name))
		DirAccess.remove_absolute(game._playtest_folder)
	if not OS.has_feature("windows"):
		var spool: String = game._playtest_stream.spool_directory
		game._disable_playtest_stream()
		var saved_chunks := DirAccess.get_files_at(spool)
		var found_note := false
		for path: String in saved_chunks:
			var chunk: Dictionary = JSON.parse_string(FileAccess.get_file_as_string(spool.path_join(path)))
			var chunk_notes: Array = chunk.get("important_notes",[])
			found_note = found_note or (chunk_notes.size()==1 and chunk_notes[0].description==long_note)
		check(not game._playtest_stream.enabled and not saved_chunks.is_empty() and found_note,
			"note finishes its original local chunk, disabling preserves it and any resumed gameplay")
		for file: String in saved_chunks:
			DirAccess.remove_absolute(spool.path_join(file))
		DirAccess.remove_absolute(spool)
	game._playtest_opt_in.button_pressed = false
	check(game._playtest.contents(game.version).is_empty() and game._playtest_export.disabled,"disabling clears all evidence")
	var ring := Report.new()
	ring.set_enabled(true)
	for i in 240:
		ring.tick(game.player,"TEST",i*Report.SAMPLE_MS,60)
	var frame := Image.create_empty(1000,720,false,Image.FORMAT_RGB8)
	frame.fill(Color.SKY_BLUE)
	ring.store_image(frame,239*Report.SAMPLE_MS)
	var content := ring.contents(game.version,"test").get_string_from_utf8()
	var report: Dictionary = JSON.parse_string(content)
	check(content.to_utf8_buffer().size()<1024*1024,"single report stays below mobile upload limit")
	check(report.format=="crackshot-playtest-v1" and report.note=="test","versioned portable JSON plus optional user note")
	check(report.timeline.size()==176 and is_equal_approx(float(report.timeline[0].seconds_before_end),35.0),"rolling history bounded to 35 seconds")
	var thumb := Image.new()
	var decoded := Marshalls.base64_to_raw(report.frame.data)
	check(thumb.load_jpg_from_buffer(decoded)==OK and thumb.get_width()==720 and decoded.size()<=Report.MAX_JPEG_BYTES,"single view is decodable and size bounded")
	for suffix: String in ["",".previous",".pending"]:
		var file: String = game.campaign_save_path+suffix
		if FileAccess.file_exists(file):
			DirAccess.remove_absolute(file)
	DirAccess.remove_absolute(profile)
	if failures==0:
		print("CRACKSHOT PLAYTEST REPORT PASS: consent, real menu/trace, local export, 35-second ring, bounded frame")
	quit(0 if failures==0 else 1)
