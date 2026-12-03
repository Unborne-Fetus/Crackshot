extends SceneTree

const ARENA = preload("res://scripts/arena.gd")

var failures: int = 0

func _initialize() -> void:
	call_deferred("_run")

func _expect(ok: bool, description: String) -> void:
	if not ok:
		failures += 1
		printerr("CRACKSHOT RANGES FAIL: ", description)

func _settle() -> void:
	await physics_frame
	await physics_frame

func _run() -> void:
	var game = load("res://main.tscn").instantiate()
	root.add_child(game)
	await _settle()

	var plates = game.arena
	_expect(game.current_range == ARENA.RangeId.PLATES and game.menu.visible, "entry opens in the plate-only range")
	_expect(plates.target_count == 12 and plates.enemy_count == 0 and get_nodes_in_group("arena_enemy").is_empty(), "Pressure Hall has twelve plates and absolutely no robots")
	_expect(game.plate_range_button.button_pressed and not game.robot_range_button.button_pressed, "entry selector shows the active range")
	_expect("PLATES 0/12" in game.score_label.text and not "ROBOTS" in game.score_label.text, "plate HUD omits robot status")
	plates.targets[0].take_damage(1500.0)
	plates.barriers[0].damage_at(100.0, plates.barriers[0].global_position)
	_expect(game.target_hits == 1 and game.breached, "plate range score and breach tracked")

	game.robot_range_button.pressed.emit()
	await _settle()
	var robots = game.arena
	_expect(game.current_range == ARENA.RangeId.ROBOTS and not plates.is_inside_tree() and robots.is_inside_tree(), "selector swaps the physical arena and keeps the pause menu open")
	_expect(game.robot_range_button.button_pressed and not game.plate_range_button.button_pressed and game.menu.visible, "robot selector status follows the actual arena")
	_expect(robots != plates and robots.target_count == 0 and robots.enemy_count == 10, "separate Foundry map has ten robots and no plates")
	var strengths: Array[float] = []
	for bot in robots.enemies:
		strengths.append(bot.max_health)
		_expect(bot.health == bot.max_health, "robot spawns at authored health")
	_expect(strengths.count(80.0) == 3 and strengths.count(140.0) == 5 and strengths.count(230.0) == 2, "Foundry mixes scouts, regular sentries, and heavies")
	_expect(get_nodes_in_group("crackshot_target").is_empty() and get_nodes_in_group("arena_enemy").size() == 10, "only the active range registers combat groups")
	_expect("ROBOTS 0/10" in game.score_label.text and game.respawn_range_button.text == "RESPAWN ROBOTS", "live range HUD and respawn action match the Foundry")
	var los := PhysicsRayQueryParameters3D.create(Vector3(-2.79, 1.15, -2.0), Vector3(-2.79, 1.15, -0.50), 1)
	_expect(robots.get_world_3d().direct_space_state.intersect_ray(los).is_empty(), "inactive plates no longer block the Foundry physics world")
	_expect(not robots.enemies[0].active and not game.playing, "robots are idle in the pause menu")
	game._start()
	game._apply_capture_state(0.13, true)
	_expect(robots.enemies[0].active and robots.enemies[9].active, "entering Foundry activates its robot AI")
	for i in 210:
		await physics_frame
	_expect(game.player.health < 100.0 and game.player.health > 0.0, "Foundry robots attack a live player without instant elimination")
	game._pause(false)
	_expect(not robots.enemies[0].active and not robots.enemies[9].active, "pausing suspends all robot AI")
	robots.enemies[0].take_damage(1500.0)
	robots.enemies[1].take_damage(1500.0)
	robots.barriers[0].damage_at(100.0, robots.barriers[0].global_position)
	_expect(game.robot_hits == 2 and "ROBOTS 2/10" in game.score_label.text, "multiple robots count on the live HUD")

	game.plate_range_button.pressed.emit()
	await _settle()
	_expect(game.arena == plates and game.target_hits == 1 and game.breached and not robots.is_inside_tree(), "returning preserves the plate and breach state without offstage robots")
	_expect(get_nodes_in_group("arena_enemy").is_empty(), "no robot in first range after switching back")
	game._respawn_targets()
	_expect(not plates.targets[0].gone and plates.barriers[0].broken_cell_count > 0, "plate respawn restores plates only, not the breach")
	_expect(not robots.enemies[0].enabled and robots.barriers[0].broken_cell_count > 0, "plate respawn cannot affect offstage robots or their breach")

	game.robot_range_button.pressed.emit()
	await _settle()
	_expect(game.arena == robots and game.robot_hits == 2 and game.breached, "Foundry resumes its own score and breach")
	game.arsenal.select_weapon(3)
	var previous_slot: int = game.arsenal.slot
	var previous_position: Vector3 = game.player.global_position
	game._range_respawn_pressed()
	_expect(game.robot_hits == 0 and robots.enemies[0].enabled and robots.enemies[1].enabled and robots.enemies[9].enabled, "robot respawn restores all sentries")
	_expect(robots.barriers[0].broken_cell_count > 0 and game.arsenal.slot == previous_slot and game.player.global_position == previous_position, "robot respawn preserves loadout, player location, and own breach")
	robots.enemies[9].take_damage(1500.0)
	game._reset()
	_expect(robots.enemies[9].enabled and robots.barriers[0].broken_cell_count == 0 and plates.barriers[0].broken_cell_count > 0, "full restart repairs only the current range")
	game.queue_free()
	await process_frame
	if failures == 0:
		print("CRACKSHOT RANGES PASS: separate maps, no plate-range enemies, ten active Foundry sentries, independent progress and resets")
	quit(1 if failures > 0 else 0)
