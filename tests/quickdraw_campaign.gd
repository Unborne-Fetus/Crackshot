extends SceneTree
## Exercise real menu clicks, campaign wins, saves, drill and survival.
var game
var failures := 0

func _initialize() -> void:
	run.call_deferred()

func check(ok: bool, label: String) -> void:
	if not ok:
		printerr("CAMPAIGN FAIL: ",label)
		failures+=1

func frames(n: int) -> void:
	for i in n:
		await physics_frame

func press(id: String) -> void:
	await frames(3)
	for button in game.hud.buttons:
		if button.id!=id:
			continue
		var event := InputEventScreenTouch.new()
		event.position = button.rect.get_center()
		event.pressed = true
		root.push_input(event,true)
		await frames(2)
		event = event.duplicate()
		event.pressed = false
		root.push_input(event,true)
		await frames(2)
		return
	check(false,"missing "+id+" on "+game.screen)

func hit() -> void:
	game.delay = 0.
	await frames(4)
	aim_chest()
	var fire: Vector2 = game.touch._regions[&"fire"][0]
	game.touch.button_touch(1,fire,true)
	await frames(2)
	game.touch.button_touch(1,fire,false)
	await frames(2)
	check(game.won_round and game.round_shots==1,"live trigger scores one hit")
	game.elapsed = 2.2
	await frames(3)

func run() -> void:
	root.size = Vector2i(1152,648)
	game = load(ProjectSettings.get_setting("application/run/main_scene")).instantiate()
	root.add_child(game)
	game.ledger.file = "user://test-trail-%s.ini"%Time.get_ticks_usec()
	game.ledger.can_save = true
	await press("trail")
	check(game.ledger.unlocked()==0 and game.hud.buttons.size()==2,"only the first bounty is open")
	await press("stage_0")
	await press("play")
	for i in 5:
		check(game.selected==i and game.phase==game.Phase.WAIT,"next bounty %d"%i)
		for j in 3:
			await hit()
		check(game.phase==game.Phase.MATCH and game.medals==3,"bounty completed")
		if i<4:
			await press("next")
	await press("home")
	await press("options")
	await press("set_motion")
	await press("set_reticle")
	await press("back")
	var saved = game.Ledger.new()
	saved.file = game.ledger.file
	saved.load_profile()
	check(saved.settings.motion==1 and saved.settings.reticle==2,"settings survive reload")
	check(saved.medal_count()==15 and saved.stats.wins==5 and saved.stats.hits==15,"career persists")
	await press("drill")
	await press("play")
	for i in 5:
		await hit()
	check(game.ledger.stats.drill>0 and game.ledger.stats.hits==15,"practice keeps separate times")
	await press("home")
	await press("streak")
	await press("play")
	await hit()
	check(game.selected==1 and game.ledger.stats.streak==1,"survival advances")
	game._finish(false,"TOO SOON")
	game.elapsed = 2.2
	await frames(3)
	check(game.phase==game.Phase.MATCH,"single loss ends survival")
	await press("home")
	await press("quick")
	await press("rival")
	await press("play")
	game._pause()
	await press("options")
	var options := []
	for row in game.hud.buttons:
		options.append(row.id)
	check(not options.has("set_difficulty"),"difficulty locked during match")
	check(not options.has("update"),"updates cannot interrupt a match")
	await press("wipe_save")
	check(game.hud.current_action()=="back","cancel selected by default")
	await press("back")
	check(game.screen=="options","cancel returns to paused Options")
	await press("back")
	await press("home")
	check(game.phase==game.Phase.TITLE and not paused,"return from paused game")
	root.size = Vector2i(648,1152)
	await press("records")
	await press("back")
	await press("how")
	await press("back")
	check(game.screen=="home","portrait menus")
	DirAccess.remove_absolute(ProjectSettings.globalize_path(saved.file))
	game.queue_free()
	await frames(3)
	if not failures:
		print("CRACKSHOT CAMPAIGN PASS")
	quit(int(failures!=0))

func aim_chest() -> void:
	var player = game.player
	var point: Vector3 = game.marshal.position+Vector3.UP*1.12
	var dir: Vector3 = player.camera.global_position.direction_to(point)
	player._apply_look_angles(Vector2(atan2(dir.x,-dir.z),player._pitch-asin(dir.y)))
