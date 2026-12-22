extends SceneTree
## Bell-only clicks, input lock and deliberate aim, on all five opponents.
var game
var failures := 0
var blind := 0
var aimed := 0

func _initialize() -> void:
	run.call_deferred()

func check(ok: bool, label: String) -> void:
	if not ok:
		printerr("OPENING FAIL: ",label)
		failures += 1

func frames(n: int) -> void:
	for i in n:
		await physics_frame

func run() -> void:
	seed(32018)
	root.size = Vector2i(1152,648)
	game = load("res://quickdraw.tscn").instantiate()
	root.add_child(game)
	await frames(2)
	game._action("quick")
	for difficulty in 3:
		game.ledger.settings.difficulty = difficulty
		for rival in 5:
			game._cast(rival)
			game._start()
			await frames(3)
			var p = game.player
			var initial: Basis = p.camera.global_basis
			game.touch.button_touch(5,Vector2(601,311),true)
			game.touch.drag_touch(5,Vector2(640,261),Vector2(39,-50))
			game.touch.button_touch(5,Vector2(640,261),false)
			check(p.camera.global_basis.is_equal_approx(initial),"pre-aim locked")
			game.delay = 0.
			await frames(2)
			var start: Vector3 = game.marshal.position
			check(game.gun.fire_weapon(),"immediate shot allowed")
			blind += game.wins
			check(game.gun.get_status().magazine==5,"blind shot spends cartridge")
			await frames(17)
			check(start.distance_to(game.marshal.position)>.33,"opponent breaks on draw")
			var dir: Vector3 = p.camera.global_position.direction_to(game.marshal.position+Vector3.UP*1.12)
			var correction := Vector2(atan2(dir.x,-dir.z)+p.rotation.y,p._pitch-asin(dir.y))
			var event := InputEventMouseMotion.new()
			event.screen_relative = correction/p.look_sensitivity
			p._apply_mouse_motion(event)
			check(game.gun.fire_weapon(),"follow-up shot")
			aimed += game.wins
			check(game.wins==1 and game.result=="FOLLOW-UP","acquire target after a miss")
	check(blind==0 and aimed==15,"bell alone never lands a hit")
	print("Bell-only hits: %d/15. Aimed follow-ups: %d/15."%[blind,aimed])
	game.queue_free()
	await frames(2)
	if failures==0:
		print("CRACKSHOT OPENING PASS")
	quit(int(failures>0))
