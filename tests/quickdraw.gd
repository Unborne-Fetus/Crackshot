extends SceneTree
## Run with --fixed-fps 60 --script res://tests/quickdraw.gd -- --touch
var game
var failures := 0

func _initialize() -> void:
	_run.call_deferred()

func check(condition: bool, label: String) -> void:
	if not condition:
		failures += 1
		printerr("QUICKDRAW FAIL: ",label)

func frames(count: int) -> void:
	for i in count:
		await physics_frame

func click() -> void:
	var event := InputEventMouseButton.new()
	if not game.hud.buttons.is_empty():
		event.position = game.hud.buttons[0].rect.get_center()
	event.button_index = MOUSE_BUTTON_LEFT
	event.pressed = true
	Input.parse_input_event(event)
	await frames(2)
	event = event.duplicate()
	event.pressed = false
	Input.parse_input_event(event)
	await frames(2)

func next_round() -> void:
	game.elapsed = 2.1
	await frames(2)

func _run() -> void:
	game = load(ProjectSettings.get_setting("application/run/main_scene")).instantiate()
	root.size = Vector2i(1152,648)
	root.add_child(game)
	await frames(3)
	check(game.phase==game.Phase.TITLE,"launch scene")
	await click()
	check(game.phase==game.Phase.WAIT and game.gun.holstered,"start click is safe")
	for key in [&"cycle_weapon",&"grenade",&"special",&"melee",&"atlas",&"reward_use"]:
		check(not game.touch._region_allowed(key),"no "+key)
	game._pause()
	var frozen: float = game.elapsed
	await frames(5)
	check(paused and game.elapsed==frozen,"pause freezes clock")
	await click()
	check(not paused and game.phase==game.Phase.WAIT,"resume click is safe")
	await click()
	check(game.losses==1 and game.result=="TOO SOON","early fire")
	await next_round()
	game.delay = .01
	await frames(3)
	var gun = game.gun
	check(game.phase==game.Phase.LIVE and not gun.holstered,"draw cue")
	gun.cycle_weapon(1)
	gun.select_weapon(0)
	gun.set_commander_reward(&"rocket")
	gun.super_charge = 100
	check(gun.slot==2 and gun.get_status().weapon=="Blondie's Gun","pistol only")
	check(not gun.activate_super() and not gun.melee_attack() and not gun.throw_grenade(),"no other attacks")
	check(gun._models.count(null)==3,"only one viewmodel")
	game.player._apply_look_angles(Vector2(.6,0))
	await click()
	check(gun.get_status().magazine==5 and game.wins==0,"miss consumes a round")
	# Move after the Marshal commits and let a real reload complete.
	game.shot_at = game.elapsed+.16
	Input.action_press("move_right")
	await frames(12)
	Input.action_release("move_right")
	check(game.shots==1 and game.player.health==100 and game.player.position.x>.35,"dodge a committed shot")
	game.shot_at = game.elapsed+1.9
	check(gun.reload_weapon(),"reload begins")
	await frames(95)
	check(gun.get_status().magazine==6,"reload completes")
	await frames(29)
	check(game.losses==2 and game.result.begins_with("OUTDRAWN"),"rival pistol hits stationary player")
	await next_round()
	await click()
	await next_round()
	check(game.phase==game.Phase.MATCH and game.losses==3,"lost match")
	await click()
	check(game.wins==0 and game.losses==0,"rematch resets score")
	for i in 3:
		check(gun.get_status().magazine==6 and game.player.health==100,"fresh cylinder and health")
		game.delay = .01
		await frames(4)
		aim_chest()
		var button: Vector2 = game.touch._regions[&"fire"][0]
		game.touch.button_touch(1,button,true)
		await frames(2)
		game.touch.button_touch(1,button,false)
		await frames(2)
		check(game.wins==i+1 and game.phase==game.Phase.RESULT,"pistol hit %d"%i)
		await next_round()
	check(game.phase==game.Phase.MATCH and game.wins==3,"won match")
	game.queue_free()
	await frames(3)
	if not failures:
		print("CRACKSHOT QUICKDRAW PASS")
	quit(1 if failures else 0)

func aim_chest() -> void:
	var player = game.player
	var point: Vector3 = game.marshal.position+Vector3.UP*1.12
	var dir: Vector3 = player.camera.global_position.direction_to(point)
	player._apply_look_angles(Vector2(atan2(dir.x,-dir.z),player._pitch-asin(dir.y)))
