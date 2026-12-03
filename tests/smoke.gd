extends SceneTree

var failures: int = 0

func _initialize() -> void:
	call_deferred("_run")

func _expect(condition: bool, description: String) -> void:
	if not condition:
		failures += 1
		printerr("CRACKSHOT FAIL: ", description)

func _run() -> void:
	var packed: PackedScene = load("res://main.tscn")
	if packed == null:
		quit(1)
		return
	var game = packed.instantiate()
	root.add_child(game)
	await process_frame
	_expect(is_instance_valid(game.player.camera), "first-person camera exists")
	_expect(game.arena.get_child_count() > 5, "built arena has visible geometry")
	_expect(is_equal_approx(game.player.health, 100.0), "starting health")
	game._start()
	await create_timer(0.25).timeout
	game.arena.set_ai_active(false)
	var a = game.arsenal
	var names: Dictionary = {}
	for i in range(5):
		a.select_weapon(i)
		var s: Dictionary = a.get_status()
		names[s.get("weapon", "")] = true
	_expect(names.size() == 5, "all five weapon roles are selectable")

	a.select_weapon(0)
	a.tick_timers(0.20)
	var initial: Dictionary = a.get_status()
	var capacity := int(initial.get("capacity", 0))
	_expect(capacity > 0, "shotgun magazine exists")
	await physics_frame
	a.fire_weapon()
	_expect(int(a.get_status().get("magazine", -1)) == capacity - 1, "ordinary fire consumes a magazine round")
	a.tick_timers(2.0)
	a.reload_weapon()
	a.tick_timers(3.0)
	_expect(int(a.get_status().get("magazine", -1)) == capacity, "reload restores full magazine without reserve limit")

	_expect(a.activate_super(), "timed super is attainable without charge or pickups")
	var full := float(a.get_status().get("super_remaining", 0.0))
	_expect(full > 0.0, "special has a running clock")
	a.tick_timers(1.25)
	var partial := float(a.get_status().get("super_remaining", 0.0))
	_expect(partial < full and partial > 0.0, "special spends time independent of firing")
	var previous_name := str(a.get_status().get("super_name", ""))
	a.select_weapon(4)
	_expect(is_equal_approx(float(a.get_status().get("super_remaining", 0.0)), partial), "weapon swap preserves time remaining")
	_expect(previous_name != str(a.get_status().get("super_name", "")), "each weapon has its own special")
	_expect(not a.activate_super(), "pressing Q during the special does not refill the clock")
	a.tick_timers(0.15)
	var old_magazine := int(a.get_status().get("magazine", -1))
	_expect(a.fire_weapon(), "super fires after a mid-window swap")
	_expect(int(a.get_status().get("magazine", -1)) == old_magazine, "super firing does not consume the ordinary magazine")
	a.tick_timers(8.0)
	_expect(float(a.get_status().get("super_remaining", 1.0)) <= 0.0, "special expires")
	_expect(a.activate_super(), "special is on-demand again after expiry")
	a.reset_arsenal()

	_expect(a.throw_grenade(), "grenade can be thrown")
	_expect(float(a.get_status().get("grenade_remaining", 0.0)) > 0.0, "grenade timer starts")
	game.player.take_damage(20.0)
	_expect(is_equal_approx(game.player.health, 80.0), "player can take enemy damage")
	game._reset()
	_expect(is_equal_approx(game.player.health, 100.0), "range reset restores player")
	game.queue_free()
	await process_frame
	if failures == 0:
		print("CRACKSHOT SMOKE PASS: 5 roles, unlimited reserve reload, shared super timer, grenade, reset")
	quit(0 if failures == 0 else 1)
