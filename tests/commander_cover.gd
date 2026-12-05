extends SceneTree
const Arena = preload("res://scripts/commander_arena.gd")
const Commander = preload("res://scripts/commander.gd")
var failures := 0

class Target extends CharacterBody3D:
	var active := true
	var health := 100000.0
	func take_damage(amount: float) -> void:
		health -= amount

func _initialize() -> void:
	call_deferred("_run")

func _step(frames: int) -> void:
	for _i in frames:
		await physics_frame

func _check(condition: bool, note: String) -> void:
	if not condition:
		failures += 1
		printerr("COMMANDER COVER FAIL: ", note)

func _run() -> void:
	var arena := Arena.new()
	root.add_child(arena)
	arena.build("Cover Test",Color.WHITE)
	var screen := StaticBody3D.new()
	var wall := CollisionShape3D.new()
	var wall_shape := BoxShape3D.new()
	wall_shape.size = Vector3(58,8,.4)
	wall.shape = wall_shape
	screen.add_child(wall)
	screen.position = Vector3(0,4,0)
	arena.add_child(screen)

	var target := Target.new()
	var body := CollisionShape3D.new()
	var capsule := CapsuleShape3D.new()
	capsule.radius = .34
	capsule.height = 1.82
	body.shape = capsule
	body.position.y = .91
	target.add_child(body)
	target.add_to_group(&"player")
	target.position = Vector3(0,.04,23)
	arena.add_child(target)
	var boss := Commander.new()
	boss.configure_commander(0)
	boss.position = Arena.BOSS
	boss.rotation.y = PI
	arena.add_child(boss)
	boss.set_arena_combat(0.0,arena.global_position)

	await _step(10)
	_check(boss.is_pursuing() and boss._duel_target_locked and not boss._sight_cache,
		"entering a sealed duel keeps the boss engaged without granting sight")
	target.position = Vector3(10,.04,23)
	await _step(470)
	_check(boss.is_pursuing() and not boss.has_combat_reaction() and not boss._at_last_sighting,
		"cover longer than normal guard memory doesn't start a boss search")
	_check(boss._last_seen_player.is_equal_approx(target.global_position) and boss.global_position.x>2.0,
		"boss moves toward the player's new position rather than an old sighting")
	_check(not boss._ray_reaches_player(boss._sight_origin(),boss._player_center()),
		"the real wall still blocks vision")
	var hp := target.health
	boss._apply_pattern({"kind":"line","target":boss._player_center(),"start":boss._sight_origin(),"radius":1.0,"damage":77.0})
	_check(target.health==hp,"direct hits cannot pass through the wall")
	screen.position.y = 16
	# Keep boss and player in the center lane for a clear ray after cover moves.
	target.position = Vector3(0,.04,10)
	boss.position = Vector3(0,.04,-2)
	boss.rotation.y = PI
	await _step(3)
	_check(boss._sight_cache and boss.is_pursuing() and boss._ray_reaches_player(boss._sight_origin(),boss._player_center()),
		"stepping out of cover restores physical LOS without reacquisition delay")
	hp = target.health
	boss._apply_pattern({"kind":"line","target":boss._player_center(),"start":boss._sight_origin(),"radius":1.0,"damage":77.0})
	_check(target.health==hp-77.0,"unobstructed direct attacks still hit")
	target.position = Vector3(0,.04,40)
	await _step(2)
	_check(not boss._duel_target_locked and not boss.is_pursuing() and boss._events.is_empty(),
		"leaving the room drops the duel lock and cancels pending attacks")
	target.position = Vector3(0,.04,20)
	await _step(5)
	target.health = 0.0
	await _step(2)
	_check(not boss._duel_target_locked and not boss.is_pursuing(),"player death drops duel awareness")
	if failures==0:
		print("CRACKSHOT COMMANDER COVER PASS")
	quit(failures)
