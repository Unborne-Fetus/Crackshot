extends SceneTree

const Game := preload("res://main.tscn")
const Arena := preload("res://scripts/arena.gd")
var failures := 0

func _initialize() -> void:
	call_deferred(&"_run")

func check(ok: bool, detail: String) -> void:
	if not ok:
		failures += 1
		printerr("STEALTH TRAINING ATTEMPT FAIL: ",detail)

func frames(count: int) -> void:
	for _i in count:
		await process_frame

func _run() -> void:
	var game := Game.instantiate()
	game.campaign_save_path = "user://stealth_training_attempt.cfg"
	game.reward_save_path = "user://stealth_training_attempt_rewards.cfg"
	root.add_child(game)
	game._start(false)
	game._apply_capture_state(1.0,true)
	await frames(24)
	var player: CharacterBody3D = game.player
	var arena: Node3D = game.arena
	var guard: CharacterBody3D = arena.stealth_enemies[0]
	var course: Node3D = arena.stealth_room
	var atrium: Vector3 = arena.spawn_point
	player.relocate_player(course.to_global(Vector3(-10,0.1,48.5)))
	await frames(3)
	guard.position = Vector3(-10,.06,52)
	guard.rotation.y = 0.0
	guard.clear_pursuit()
	player.relocate_player(course.to_global(Vector3(-10,.1,48.45)))
	await frames(2)
	check(game.current_range==Arena.RangeId.STEALTH and guard.active and not arena.stealth_attempt_failed,
		"standing in the real exercise activates its guards but does not start in failure")
	await frames(4)
	check(guard._suspicion>0.0 and guard._suspicion<1.0 and not arena.stealth_attempt_failed,
		"partial visual suspicion is not failure")
	await frames(30)
	check(arena.stealth_attempt_failed and game.score_label.text.contains("FAILED: SPOTTED") and game.score_label.text.contains("RETRY"),
		"unobstructed guard detection fails the exercise and explains how to retry")
	check(arena.stealth_enemies.all(func(bot): return not bot.active),
		"failed drill stops its guards, not the whole game")
	check(game.playing and player.active and not game.dead, "training failure does not defeat or trap the player")
	var start: Vector3 = course.to_global(Vector3(0,.11,31.5))
	game._tick_stealth_retry(game.STEALTH_RETRY_DELAY)
	check(not arena.stealth_attempt_failed and guard.health==guard.max_health, "automatic retry resets all local targets")
	check(player.global_position.distance_to(start)<.04 and game.current_range==Arena.RangeId.STEALTH,
		"failed attempt relocates to the start of the same room, not the Atrium")
	check(not game.score_label.text.contains("FAILED"), "fresh attempt clears the failure message")
	check(arena.stealth_enemies.all(func(bot): return bot.health==bot.max_health and bot.enabled),
		"every mannequin is restored")
	player.relocate_player(atrium)
	await frames(3)
	guard.player_spotted.emit(guard, player.global_position)
	await frames(3)
	check(not arena.stealth_attempt_failed and not game.score_label.text.contains("FAILED"), "off-course sighting is ignored")
	if failures==0:
		print("CRACKSHOT STEALTH TRAINING ATTEMPT PASS")
	quit(int(failures>0))
