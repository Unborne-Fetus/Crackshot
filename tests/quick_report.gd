extends SceneTree
const Game := preload("res://main.tscn")
const Reporter := preload("res://scripts/playtest_report.gd")
const Stream := preload("res://scripts/playtest_stream.gd")
var failures := 0
var game: Node

func _initialize() -> void:
	call_deferred("_run")

func check(value: bool, message: String) -> void:
	if not value:
		failures += 1
		printerr("CRACKSHOT QUICK REPORT FAIL: ",message)

func key_event(key: Key, down: bool) -> void:
	var press := InputEventKey.new()
	press.physical_keycode = key
	press.keycode = key
	press.pressed = down
	root.push_input(press)

func shortcut(key: Key = KEY_F8) -> void:
	key_event(key,true)
	key_event(key,false)

func hold_report_screen() -> void:
	key_event(KEY_N,true)
	game._open_held_screen_report(game._screen_report_generation)
	key_event(KEY_N,false)

func ready_overlay() -> void:
	if DisplayServer.get_name()!="headless":
		await RenderingServer.frame_post_draw
		await process_frame

func test_state(context: String, key: Key = KEY_F8, private_screen := false) -> void:
	var was_playing: bool = game.playing
	var prior: Control = root.gui_get_focus_owner()
	var old_mouse := Input.mouse_mode
	if key==KEY_N:
		shortcut(KEY_N)
		check(not game._title_report_card.visible and not paused and game._screen_report_press<0
			and game._screen_report_context==context,context+" tap marks without opening")
		hold_report_screen()
	else:
		shortcut(key)
	await ready_overlay()
	check(game._title_report_card.is_visible_in_tree() and game._report_context==context and paused,
		context+" opens and freezes in place")
	check(game._title_report_note.has_focus() and game.playing==was_playing,context+" preserves the gameplay state and owns focus")
	var should_have_photo := DisplayServer.get_name()!="headless" and not private_screen
	check(game._title_report_screenshot.is_empty()!=should_have_photo,context+" keeps only the permitted game frame")
	shortcut(KEY_ESCAPE)
	check(not paused and not game._title_report_card.visible and game.playing==was_playing and Input.mouse_mode==old_mouse,
		context+" returns to the same state")
	if is_instance_valid(prior):
		check(prior.has_focus(),context+" restores prior focus")

func _run() -> void:
	game = Game.instantiate()
	var suffix := str(Time.get_ticks_usec())
	game.campaign_save_path = "user://quick-report-test-"+suffix+".cfg"
	game.reward_save_path = "user://quick-report-rewards-"+suffix+".cfg"
	game._force_desktop_boot_staging = true
	root.add_child(game)
	current_scene = game
	check(game._boot_report_busy,"real staged loading starts before normal menus")
	await process_frame
	if DisplayServer.get_name()!="headless":
		await RenderingServer.frame_post_draw
	shortcut(KEY_N)
	check(not game._boot_report_requested and game._screen_report_context=="Startup / Loading","startup tap marks but does not open a report")
	hold_report_screen()
	check(game._boot_report_requested,"holding the startup hotkey queues a report without interrupting loading")
	for i in 1200:
		if not game._boot_report_busy:
			break
		await process_frame
	await process_frame
	check(paused and game._title_report_card.visible and game._report_context=="Startup / Loading","startup report opens after real loading")
	shortcut(KEY_ESCAPE)
	check(not paused and game._title_screen.is_visible_in_tree(),"title is usable after closing the startup report")
	shortcut(KEY_N)
	check(not game._title_report_card.visible and game._screen_report_context=="Title Screen","tap N marks the title without opening or pausing")
	key_event(KEY_N,true)
	# Exercise the real hold timer here rather than force the completion callback.
	await create_timer(float(game.MARKER_HOLD_MS)*.001+.1,true,false,true).timeout
	key_event(KEY_N,false)
	await ready_overlay()
	check(game._title_report_card.visible and game._report_context=="Title Screen","holding N opens a report from the title")
	shortcut(KEY_ESCAPE)
	check(game._title_screen.visible,"Escape restores the title")
	game._open_options()
	await test_state("Settings",KEY_N)
	game._close_options()
	game._title_screen.buttons["PlayCampaign"].pressed.emit()
	await test_state("Opening Tutorial",KEY_N)
	game._pause(false)
	game._return_to_title()
	game._start(false)
	for i in 8:
		await process_frame
	game._playtest_opt_toggled(false)
	await test_state(game.meridian_zone_title(game.current_range),KEY_N)
	game._playtest_opt_toggled(true)
	game._apply_capture_state(1.0,true)
	shortcut(KEY_N)
	check(not game._playtest_marker_editor.visible and game._playtest_marker_pressed<0 and not paused,
		"tapping N in recording-backed gameplay only marks the moment")
	# Isolate the hold check from the recorder's existing anti-repeat debounce.
	game._playtest_opt_toggled(false)
	game._playtest_opt_toggled(true)
	key_event(KEY_N,true)
	game._tick_playtest_marker_hold(game._playtest_marker_pressed+game.MARKER_HOLD_MS)
	key_event(KEY_N,false)
	check(game._playtest_marker_editor.visible and game._playtest_marker_text.has_focus(),
		"holding N opens the recording-backed gameplay editor")
	shortcut(KEY_ESCAPE)
	check(not game._playtest_marker_editor.visible and game.player.active,"closing the report restores active gameplay")
	game._playtest_opt_toggled(false)
	game.atlas.show()
	await test_state("Atlas",KEY_N)
	game.atlas.travel_loading = true
	await test_state("Loading / Travel",KEY_N)
	game.atlas.travel_loading = false
	game.atlas.hide()
	game._pause(false)
	await test_state("Pause Menu",KEY_N)
	game.dead = true
	await test_state("Death / Redeploy",KEY_N)
	game.dead = false
	# Explicitly export through the UI; no real submission credentials or endpoints.
	game._playtest_folder = "user://quick-report-export-"+str(Time.get_ticks_usec())
	shortcut(KEY_F8)
	await ready_overlay()
	game._title_report_note.text = "Animation stopped while the pause screen was open."
	game._title_report_card.get_node("ExportTitleReport").pressed.emit()
	var files := DirAccess.get_files_at(game._playtest_folder)
	check(files.size()==1,"non-gameplay reports can be exported")
	if files.size()==1:
		var path: String = game._playtest_folder.path_join(files[0])
		var doc: Dictionary = JSON.parse_string(FileAccess.get_file_as_string(path))
		check(doc.source=="game_screen" and doc.timeline[0].zone=="Pause Menu"
			and not doc.timeline[0].has("position_m")
			and doc.important_notes[0].description==game._title_report_note.text,"export contains the right screen and description, without player telemetry")
		DirAccess.remove_absolute(path)
	DirAccess.remove_absolute(game._playtest_folder)
	var fixture := Image.create_empty(48,36,false,Image.FORMAT_RGB8)
	fixture.fill(Color.CORAL)
	var jpeg := Reporter.encode_title_screenshot(fixture)
	var packet := Stream._title_chunk("fixture",game.version,"Windows","Atlas travel stalled.",Reporter.title_report_frame(jpeg),"Loading / Travel")
	check(packet.timeline[0].zone=="Loading / Travel" and packet.frames.size()==1 and packet.important_notes[0].description=="Atlas travel stalled.",
		"inbox payload carries the actual screen label, text and optional screenshot")
	shortcut(KEY_ESCAPE)
	if failures==0:
		print("CRACKSHOT QUICK REPORT PASS: title, settings, gameplay, pause, death, Atlas, travel, boot draft, export and inbox payload")
	game.queue_free()
	await process_frame
	quit(1 if failures else 0)
