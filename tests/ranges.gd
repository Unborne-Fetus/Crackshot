extends SceneTree

const ARENA = preload("res://scripts/arena.gd")

var failures: int = 0

func _initialize() -> void:
	call_deferred("_run")

func _expect(ok: bool, description: String) -> void:
	if not ok:
		failures += 1
		printerr("CRACKSHOT RANGES FAIL: ", description)

func _settle(frames: int = 3) -> void:
	for i in frames:
		await physics_frame

func _cast(level, from: Vector3, to: Vector3) -> Dictionary:
	var query := PhysicsRayQueryParameters3D.create(from, to, 1)
	query.exclude = [get_first_node_in_group(&"player").get_rid()]
	return level.get_world_3d().direct_space_state.intersect_ray(query)

func _walk(actor, steps: int, motion: Vector3) -> bool:
	for i in steps:
		var wall: KinematicCollision3D = actor.move_and_collide(motion)
		if wall:
			return false
		await physics_frame
	return true

func _run() -> void:
	var game = load("res://main.tscn").instantiate()
	root.add_child(game)
	await _settle()
	var level = game.arena
	var actor = game.player
	_expect(game.current_range == ARENA.RangeId.PLATES and game.menu.visible, "entry starts in Pressure Hall")
	_expect(level.target_count == 12 and level.enemy_count == 10 and get_nodes_in_group("arena_enemy").size() == 10, "three zones share one physical world")
	_expect("PLATES 0/12" in game.score_label.text and not "ROBOTS" in game.score_label.text, "hall HUD lists only local plates")
	var strengths: Array[float] = []
	for bot in level.enemies:
		strengths.append(bot.max_health)
		_expect(bot.health == bot.max_health and not bot.active and level.zone_at(bot.global_position) == ARENA.RangeId.ROBOTS, "no active or physical robot in Pressure Hall")
	_expect(strengths.count(80.0) == 3 and strengths.count(140.0) == 5 and strengths.count(230.0) == 2, "Foundry mixes scouts, regular sentries, and heavies")
	level.targets[0].take_damage(1500.0)
	var hall_wall = level.zone_barriers(ARENA.RangeId.PLATES)[0]
	var foundry_wall = level.zone_barriers(ARENA.RangeId.ROBOTS)[0]
	var tutorial_wall = level.zone_barriers(ARENA.RangeId.TUTORIAL)[0]
	hall_wall.damage_at(100.0, hall_wall.global_position)
	_expect(game.target_hits == 1 and game.breached, "hall score and breach are tracked")

	_expect(_cast(level, Vector3(0, 1.1, 9.2), Vector3(0, 1.1, 15.8)).get("collider") == level.foundry_door, "rear garage starts solid from the spawn side")
	_expect(_cast(level, Vector3(0, 1.1, -48.5), Vector3(0, 1.1, -54.6)).get("collider") == level.tutorial_door, "precision garage starts solid")
	actor.global_position = Vector3(0, 0.08, 9.65)
	await _settle(45)
	_expect(_cast(level, Vector3(0, 1.1, 8.8), Vector3(0, 1.1, 16.0)).is_empty(), "approaching physically raises the rear door")
	_expect(await _walk(actor, 40, Vector3(0, 0, 0.204)), "real player capsule walks through rear garage and connector")
	_expect(level.zone_at(actor.global_position) == ARENA.RangeId.ROBOTS and game.current_range == ARENA.RangeId.ROBOTS and game.arena == level, "walk-through changes range/HUD without a scene swap")
	game._pause(false)
	_expect("ROBOTS 0/10" in game.score_label.text and game.respawn_range_button.text == "RESPAWN ROBOTS", "Foundry HUD and respawn action follow position")
	level.set_ai_active(true)
	await _settle(3)
	_expect(level.enemies[0].active and level.enemies[9].active, "active play in Foundry wakes all robots")
	level.enemies[0].take_damage(1500.0)
	level.enemies[1].take_damage(1500.0)
	foundry_wall.damage_at(100.0, foundry_wall.global_position)
	_expect(game.robot_hits == 2 and "ROBOTS 2/10" in game.score_label.text, "Foundry keeps its own score")
	game.arsenal.select_weapon(3)
	var prior_slot: int = game.arsenal.slot
	var prior_position: Vector3 = actor.global_position
	game._respawn_targets()
	_expect(level.enemies[0].enabled and game.robot_hits == 0 and level.targets[0].gone, "Foundry respawn leaves hall plates down")
	_expect(foundry_wall.broken_cell_count > 0 and hall_wall.broken_cell_count > 0 and actor.global_position == prior_position and game.arsenal.slot == prior_slot, "local respawn preserves wall damage, position, loadout")
	level.enemies[0].take_damage(1500.0)
	actor.global_position = Vector3(0, 0.08, -48.05)
	await _settle(45)
	_expect(not level.enemies[9].active, "leaving Foundry suspends robot AI")
	_expect(_cast(level, Vector3(0, 1.1, -48.5), Vector3(0, 1.1, -54.6)).is_empty(), "approaching physically raises the precision door")
	_expect(await _walk(actor, 39, Vector3(0, 0, -0.194)), "real player crosses the precision garage into tutorial")
	_expect(level.tutorial_targets.size() == 2 and game.current_range == ARENA.RangeId.TUTORIAL and ("TUTORIAL" in game.score_label.text or "TRAINING LAB" in game.score_label.text), "short playable tutorial is its own zone")
	_expect(_cast(level, Vector3(0, 0.9, -60.5), Vector3(0, 0.9, -62.6)).is_empty() and not _cast(level, Vector3(0, 0.45, -60.5), Vector3(0, 0.45, -62.6)).is_empty(), "tutorial's first drill is a physical jump")
	_expect(_cast(level, Vector3(0, 0.8, -64.65), Vector3(0, 0.8, -66.75)).is_empty() and not _cast(level, Vector3(0, 1.4, -64.65), Vector3(0, 1.4, -66.75)).is_empty(), "tutorial has a usable low slide gate")
	level.tutorial_targets[0].take_damage(1500.0)
	tutorial_wall.blast_at(tutorial_wall.global_position + Vector3(0, -0.5, 0.35))
	_expect(level.tutorial_targets[0].gone and tutorial_wall.broken_cell_count >= 8, "tutorial teaches shooting and localized destruction on real props")
	game._respawn_targets()
	_expect(not level.tutorial_targets[0].gone and not level.enemies[0].enabled and level.targets[0].gone, "tutorial respawn is also isolated")
	actor.global_position = Vector3(0, 0.08, -85.1)
	await _settle(80)
	var terminal: KinematicCollision3D = actor.move_and_collide(Vector3(0, 0, -4.2))
	_expect(terminal != null and terminal.get_collider() == level.sealed_door, "third shutter remains physically sealed even after approaching")
	var imperial := false
	for child in level.get_children():
		if child is Label3D and "177 FT" in child.text:
			imperial = true
	_expect(imperial, "long-range bank is marked in rounded feet")
	actor.global_position = Vector3(0, 0.08, -47.0)
	await _settle()
	game._respawn_targets()
	_expect(not level.targets[0].gone and not level.enemies[0].enabled and hall_wall.broken_cell_count > 0, "hall respawn restores only hall plates")
	game._reset()
	_expect(level.enemies[0].enabled and hall_wall.broken_cell_count == 0 and foundry_wall.broken_cell_count == 0 and tutorial_wall.broken_cell_count == 0, "full reset restores the entire connected facility")
	_expect(actor.global_position.is_equal_approx(level.spawn_point), "full reset starts back at Pressure Hall's spawn")
	game.queue_free()
	await process_frame
	if failures == 0:
		print("CRACKSHOT RANGES PASS: connected garage traversal, independent practice, playable tutorial and sealed third shutter")
	quit(1 if failures > 0 else 0)
