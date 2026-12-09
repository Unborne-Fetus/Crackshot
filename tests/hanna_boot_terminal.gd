extends SceneTree

const GAME := preload("res://main.tscn")
const TERMINAL := preload("res://scripts/hanna_boot_terminal.gd")
var _failures := 0

func _initialize() -> void:
	call_deferred("_run")

func _check(value: bool, label: String) -> void:
	if not value:
		_failures += 1
		printerr("HANNA BOOT FAIL: ",label)

func _render_status_frames(boot: Control) -> void:
	var output := "res://build/hanna-boot"
	DirAccess.make_dir_recursive_absolute(ProjectSettings.globalize_path(output))
	var original_time: float = boot._elapsed
	boot.set_process(false)
	for i in 4:
		boot._elapsed = TERMINAL.RESULT_CUES[i]+.1
		boot._update_caption()
		boot.queue_redraw()
		await RenderingServer.frame_post_draw
		var frame := root.get_texture().get_image()
		_check(frame!=null and not frame.is_empty(),"the tutorial terminal renders into the real root viewport")
		if frame==null or frame.is_empty():
			continue
		var ink: Color = TERMINAL.RESOLVED if i==0 else TERMINAL.ERROR
		var colored := 0
		for y in range(int(frame.get_height()*.21),int(frame.get_height()*.75),3):
			for x in range(int(frame.get_width()*.24),int(frame.get_width()*.76),3):
				var found := frame.get_pixel(x,y)
				if absf(found.r-ink.r)<.12 and absf(found.g-ink.g)<.12 and absf(found.b-ink.b)<.12:
					colored += 1
		_check(colored>=30,"the expected large status color is visible in the center of the rendered terminal")
		_check(frame.save_png(output.path_join("cue-%d.png" % (i+1)))==OK,"capture the exact tutorial frame")
	boot._elapsed = original_time
	boot._update_caption()
	boot.set_process(true)

func _run() -> void:
	var game := GAME.instantiate()
	var suffix := str(Time.get_ticks_usec())
	var path := "user://hanna-terminal-"+suffix+".cfg"
	game.campaign_save_path = path
	game.reward_save_path = "user://hanna-reward-"+suffix+".cfg"
	game._force_hanna_boot_for_test = true
	root.add_child(game)
	current_scene = game
	await process_frame
	game._title_screen.buttons["PlayCampaign"].pressed.emit()
	_check(is_instance_valid(game._hanna_boot) and is_instance_valid(game._vr_intro),"a real New Game opens the terminal and practice scene")
	if not is_instance_valid(game._hanna_boot):
		quit(1)
		return
	var boot: Control = game._hanna_boot.get_child(0)
	var practice: Node3D = game._vr_intro
	var before: Vector3 = game.player.global_position
	var voice := load(TERMINAL.VOICE_PATH) as AudioStreamOggVorbis
	_check(voice!=null and absf(voice.get_length()-TERMINAL.DURATION)<.04,"authored cue duration matches the actual shipped Vorbis")
	Input.action_press(&"move_forward")
	for i in 14:
		await physics_frame
	Input.action_release(&"move_forward")
	_check(not game.player.active and practice.checkpoint==0 and before.distance_to(game.player.global_position)<.08,"underlying practice cannot move or progress")
	_check(TERMINAL.TEAL.g>TERMINAL.TEAL.r and TERMINAL.RESOLVED.g>TERMINAL.RESOLVED.r and TERMINAL.ERROR.r>TERMINAL.ERROR.g,"teal log, green resolved and red errors stay distinct")
	for i in 4:
		var at: float = TERMINAL.RESULT_CUES[i]
		_check(boot.result_index(at-.03)==-1 and boot.result_index(at+.03)==i and boot.result_index(at+TERMINAL.CUE_WINDOW+.03)==-1,"result %s is tied to its spoken word and does not overlap" % (i+1))
	_check(TERMINAL.LINES[8]=="Helpful Automated Neural Network AI." and TERMINAL.LINES[9]=="I am HANNA.","expanded title precedes the name")
	if DisplayServer.get_name()!="headless":
		await _render_status_frames(boot)
	game._pause(false)
	var paused_at: float = boot._elapsed
	for i in 6:
		await process_frame
	_check(not boot.visible and is_equal_approx(boot._elapsed,paused_at),"Escape/pause hides the screen and freezes the same session")
	game.play_button.pressed.emit()
	_check(game._hanna_boot.get_child(0)==boot and boot.visible,"resume did not replay or replace the terminal")
	game._open_context_report("Opening Tutorial",true,PackedByteArray())
	var report_at: float = boot._elapsed
	for i in 6:
		await process_frame
	_check(paused and is_equal_approx(report_at,boot._elapsed),"report pause preserves the same voice and cue position")
	game._close_title_report()
	_check(not paused and game._hanna_boot.get_child(0)==boot,"closing the report resumes the same intro")
	boot._skip.pressed.emit()
	await physics_frame
	await process_frame
	_check(not is_instance_valid(game._hanna_boot) and game._vr_intro==practice and practice.checkpoint==0 and game.player.active,"Skip Intro unlocks input but does not bypass practice")
	_check(not FileAccess.file_exists(path),"presentation does not create a campaign save")
	game._pause(false)
	game._return_to_title()
	_check(not is_instance_valid(game._hanna_boot) and not is_instance_valid(game._vr_intro),"return to title discards the first-run session")
	# Exercise the first-world handoff separately from HANNA’s skip.
	game._force_world_entry_cover_for_test = true
	game._title_screen.buttons["PlayCampaign"].pressed.emit()
	game._hanna_boot.get_child(0)._skip.pressed.emit()
	for i in 3:
		await physics_frame
		await process_frame
	var pre_pod: Vector3 = game.player.global_position
	game._begin_vr_pod_departure()
	_check(game._world_entry_loading and game.has_node("DesktopWorldEntry") and not game.player.active
		and game.player.global_position.distance_to(pre_pod)<.1,
		"world-entry cover appears before the player leaves practice")
	var covered_meridian := false
	for i in 100:
		if not game._world_entry_loading:
			break
		if game._vr_departure:
			covered_meridian = true
			_check(not root.disable_3d and not game.player.active and game._bunk_entry_phase==4,
				"Meridian is rendered without advancing the first pod exit behind the cover")
		await process_frame
	_check(covered_meridian and not game._world_entry_loading and not is_instance_valid(game._vr_intro)
		and game._vr_departure,"the real first wake departure is available after the cover")
	game.queue_free()
	await process_frame
	for ending in ["",".pending",".previous"]:
		DirAccess.remove_absolute(ProjectSettings.globalize_path(path+ending))
	if _failures==0:
		print("CRACKSHOT HANNA BOOT PASS: title entry, exact voice and ordered status cues, report/pause and skip-to-practice")
	quit(int(_failures>0))
