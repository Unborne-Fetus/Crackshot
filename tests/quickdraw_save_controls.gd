extends SceneTree

var failures := 0

func _initialize() -> void:
	run.call_deferred()

func check(ok: bool,label: String) -> void:
	if not ok:
		failures += 1
		printerr("QUICKDRAW SAVE FAIL: ",label)

func run() -> void:
	var game = load("res://quickdraw.tscn").instantiate()
	root.add_child(game)
	await process_frame
	var ledger = game.ledger
	ledger.file = "user://test-quickdraw-%d.ini"%OS.get_process_id()
	ledger.can_save = true
	ledger.stars[0] = 3
	ledger.splits[0] = 143
	ledger.challenges[0] = 7
	ledger.stats.wins = 12
	ledger.settings.music = 1
	ledger.finish = 1
	ledger.save()
	var before := FileAccess.get_file_as_string(ledger.file)
	check(not before.is_empty(),"fixture was written")
	var mock := Button.new()
	game.add_child(mock)
	mock.hide()
	mock.text = "INSTALL & REOPEN"
	var pushes := [0]
	mock.pressed.connect(func(): pushes[0]+=1)
	game.update_button = mock
	check(game.update_label()==mock.text,"mirrors updater state")
	mock.disabled = true
	game._action("update")
	check(pushes[0]==0,"disabled update cannot activate")
	mock.disabled = false
	game._action("update")
	check(pushes[0]==1,"title update reaches updater")
	game._action("options")
	game._action("confirm_wipe")
	check(ledger.stats.wins==12,"cannot wipe from Options without confirmation")
	game._action("wipe_save")
	check(game.screen=="confirm_wipe" and game.hud.cursor==0,"confirmation opens with first button focused")
	game._action("back")
	check(game.screen=="options" and FileAccess.get_file_as_string(ledger.file)==before,"cancel leaves save untouched")
	game.phase = game.Phase.WAIT
	paused = true
	game._action("update")
	check(pushes[0]==1,"updater cannot interrupt a paused match")
	game._action("wipe_save")
	var path: String = ledger.file
	ledger.file = "user://missing-qd-dir-"+str(OS.get_process_id())+"/save.ini"
	game._action("confirm_wipe")
	check(game.screen=="confirm_wipe" and ledger.stats.wins==12,"failed write leaves progress intact")
	ledger.file = path
	game._action("confirm_wipe")
	check(game.screen=="home" and not paused and game.phase==game.Phase.TITLE,"successful wipe ends paused match and returns to title")
	var reread = ledger.get_script().new()
	reread.file = ledger.file
	reread.load_profile()
	check(reread.stats.wins==0 and reread.medal_count()==0 and reread.splits[0]==0 and reread.challenge_count()==0 and reread.finish==0,"career reset survives reload")
	check(reread.settings.music==1,"preferences survive wipe")
	check(game.selected==0 and game.gunsmith.index==0,"live selection and finish reset")
	check(not FileAccess.file_exists(ledger.file+".wipe-tmp"),"no staged file remains")
	DirAccess.remove_absolute(ProjectSettings.globalize_path(ledger.file))
	print("QUICKDRAW SAVE CONTROLS PASS" if failures==0 else "QUICKDRAW SAVE CONTROLS FAILED")
	quit(0 if failures==0 else 1)
