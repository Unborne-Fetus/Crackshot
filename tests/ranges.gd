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
			printerr("Path blocked at ", actor.global_position, " by ", wall.get_collider(), " normal ", wall.get_normal())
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
	_expect(level.target_count == 12 and level.enemy_count == 10 and get_nodes_in_group("arena_enemy").size() == 21, "three zones share one physical world")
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
	_expect(_cast(level, Vector3(0, 1.08, -132.8), Vector3(0, 1.08, -137.0)).get("collider") == level.exterior_door, "third garage starts solid while far away")
	_expect(_cast(level, Vector3(0, 1.1, -48.5), Vector3(0, 1.1, -54.6)).get("collider") == level.tutorial_door, "precision garage starts solid")
	actor.global_position = Vector3(0, 0.08, 9.65)
	await _settle(45)
	_expect(_cast(level, Vector3(0, 1.1, 8.8), Vector3(0, 1.1, 16.0)).is_empty(), "approaching physically raises the rear door")
	_expect(await _walk(actor, 40, Vector3(0, 0, 0.204)), "real player capsule walks through rear garage and connector")
	_expect(level.zone_at(actor.global_position) == ARENA.RangeId.ROBOTS and game.current_range == ARENA.RangeId.ROBOTS and game.arena == level, "walk-through changes range/HUD without a scene swap")
	game._pause(false)
	_expect("DUMMIES 0/10" in game.score_label.text and game.respawn_range_button.text == "RESPAWN DUMMIES", "Foundry HUD and respawn action follow position")
	level.set_ai_active(true)
	await _settle(3)
	_expect(level.enemies[0].active and level.enemies[9].active, "active play in Foundry wakes all robots")
	level.enemies[0].take_damage(1500.0)
	level.enemies[1].take_damage(1500.0)
	foundry_wall.damage_at(100.0, foundry_wall.global_position)
	_expect(game.robot_hits == 2 and "DUMMIES 2/10" in game.score_label.text, "Foundry keeps its own score")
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
	var tutorial_bots: Array = level.zone_enemies(ARENA.RangeId.TUTORIAL)
	_expect(tutorial_bots.size() == 5 and "DUMMIES 0/5" in game.score_label.text, "tutorial HUD tracks its own scout and four squad robots")
	_expect(not tutorial_bots[0].active and not tutorial_bots[4].active, "basics and breach drills remain safe")
	# Walk around the breach frame, through the zig-zag isolating the scout,
	# then into the deeper combat bay using the actual actor hull.
	actor.global_position = Vector3(3.4, 0.08, -85.05)
	_expect(await _walk(actor, 35, Vector3(0, 0, -0.22)), "walk from the breach lesson to the first dogleg")
	await _settle(4)
	_expect(tutorial_bots[0].active and not tutorial_bots[4].active, "only the scout wakes at the first live drill")
	var safe_health: float = actor.health
	actor.active = true
	await _settle(110)
	_expect(is_equal_approx(actor.health, safe_health) and tutorial_bots[0].warning <= 0.01, "the live scout cannot fire through its solid baffle")
	actor.active = false
	_expect(await _walk(actor, 31, Vector3(-0.22, 0, 0)), "actual hull crosses the turn between the two baffles")
	_expect(await _walk(actor, 19, Vector3(0, 0, -0.22)), "actual hull reaches the isolated scout lane")
	actor.active = true
	await _settle(165)
	_expect(actor.health < safe_health and actor.health > 0.0, "visible scout delivers real non-lethal incoming fire")
	_expect(tutorial_bots[0].global_position.z <= tutorial_bots[0].arena_max_z + 0.12, "scout remains leashed past the safety baffle")
	actor.active = false
	tutorial_bots[0].take_damage(1500.0)
	_expect("DUMMIES 1/5" in game.score_label.text and game.robot_hits == 1, "tutorial robot score increments without reading Foundry defeats")
	_expect(await _walk(actor, 55, Vector3(0, 0, -0.22)), "first drill leads continuously to the squad wing")
	_expect(await _walk(actor, 31, Vector3(0.22, 0, 0)), "cover wing uses a real side opening")
	_expect(await _walk(actor, 31, Vector3(0, 0, -0.22)), "actual hull reaches the deeper multi-robot drill")
	await _settle()
	_expect(tutorial_bots[1].active and tutorial_bots[4].active, "the four squad robots activate only in the deep wing")
	for i in range(1, tutorial_bots.size()):
		tutorial_bots[i].take_damage(1500.0)
	await _settle()
	_expect(game.robot_hits == 5 and game.robot_down, "clearing all five robots completes the live drills")
	_expect(await _walk(actor, 23, Vector3(-0.22, 0, 0)), "can move into the open path beyond center cover")
	_expect(await _walk(actor, 75, Vector3(0, 0, -0.195)), "course is walkable beyond the far squad cover")
	game._respawn_targets()
	_expect(tutorial_bots[0].enabled and tutorial_bots[4].enabled and game.robot_hits == 0 and not level.enemies[0].enabled and tutorial_wall.broken_cell_count > 0, "reset drills restores only tutorial dummies/plates and preserves wall damage")
	tutorial_bots[0].take_damage(1500.0)
	actor.global_position.z = -131.65
	await _settle(46)
	_expect(_cast(level, Vector3(0, 1.08, -132.8), Vector3(0, 1.08, -137.0)).is_empty(), "third garage actually lifts on approach")
	_expect(await _walk(actor, 32, Vector3(0, 0, -0.21)), "real actor hull crosses the tutorial garage outside")
	var remnants: Array = level.zone_enemies(ARENA.RangeId.EXTERIOR)
	_expect(game.arena == level and game.current_range == ARENA.RangeId.EXTERIOR and level.zone_targets(ARENA.RangeId.EXTERIOR).is_empty(), "Ashfall Yard is a continuous exterior zone without dummies or plates")
	_expect(remnants.size() == 6 and "REMNANTS 0/6" in game.score_label.text, "outside HUD tallies the six local creatures")
	for enemy in remnants:
		_expect(enemy.exterior_creature, "outdoor foe has the nonliving creature model")
	for enemy in tutorial_bots:
		_expect(not enemy.exterior_creature and not enemy.active, "facility dummies never wake or spill outside")
	_expect(remnants[0].active and remnants[1].active and not remnants[2].active, "entry wakes only first exterior group")
	_expect(_cast(level, Vector3(0, 1.0, -149), Vector3(0, 23.0, -149)).is_empty(), "outdoor yard has an open sky with no pretend ceiling")
	var blocker := _cast(level, Vector3(-5.4, 1.20, -142.0), Vector3(-5.4, 1.20, -149.1))
	_expect(blocker.get("collider") is StaticBody3D and "Basalt" in str(blocker.collider.name), "outdoor rock geometry is real sight-blocking cover")
	remnants[1].take_damage(1500.0)
	actor.global_position = Vector3(0, 0.08, -140.85)
	var outside_health: float = actor.health
	actor.active = true
	await _settle(163)
	_expect(actor.health < outside_health and actor.health > 0.0, "an exposed player takes genuine incoming fire from the first remnant")
	actor.active = false
	remnants[0].take_damage(1500.0)
	await _settle()
	_expect(await _walk(actor, 62, Vector3(0, 0, -0.22)), "center lane passes the two exterior entry outcrops")
	_expect(await _walk(actor, 24, Vector3(0.22, 0, 0)), "turn around the center monolith")
	_expect(await _walk(actor, 38, Vector3(0, 0, -0.22)), "actual actor passes from first to second exterior group")
	await _settle()
	_expect(remnants[2].active and remnants[5].active, "inner group wakes only deeper in the yard")
	for i in range(2, remnants.size()):
		remnants[i].take_damage(1500.0)
	await _settle()
	_expect(game.robot_hits == 6 and game.robot_down and "REMNANTS 6/6" in game.score_label.text, "all six count only in Ashfall Yard")
	# Return toward open center before passing the two far spurs.
	_expect(await _walk(actor, 17, Vector3(-0.22, 0, 0)), "cut from the right lane back toward the survey beacon")
	_expect(await _walk(actor, 108, Vector3(0, 0, -0.22)), "actual actor reaches the beacon end without special traversal")
	game._respawn_targets()
	_expect(remnants[0].enabled and remnants[5].enabled and game.robot_hits == 0 and not tutorial_bots[0].enabled and not level.enemies[0].enabled, "exterior reset restores only the creatures")
	for step in 68:
		if game.current_range == ARENA.RangeId.WORLD:
			break
		actor.move_and_collide(Vector3(0,0,-0.22))
		await process_frame
		await physics_frame
	var landing: Vector3 = level.open_world.spawn_at_base()
	_expect(actor.global_position.distance_to(landing)<1.0, "walking out of training transfers to the central base deck")
	_expect(game.current_range == ARENA.RangeId.WORLD and game.arena == level and "MERIDIAN EXCHANGE" in game.score_label.text, "transfer changes HUD without replacing the scene")
	_expect(actor.camera.far > 1000.0 and level.open_world.contains_position(actor.global_position), "world bounds and exterior view distance are active")
	var ground: Vector3 = level.open_world.base.global_position + Vector3(0,0,56)
	var world_floor := _cast(level,ground+Vector3.UP*4.0,ground-Vector3.UP*3.0)
	_expect(not world_floor.is_empty() and absf(world_floor.position.y-ground.y) < 0.3, "real streamed collision continues below the ramp")
	game.playing = true
	game.capture_confirmed = true
	Input.action_press(&"atlas")
	game._update_atlas()
	_expect(game.atlas.visible and game.arsenal.input_suspended, "hold M shows the working atlas and blocks firing")
	for i in 16:
		game.atlas._process(0.0)
	var map_colors := {}
	for yy in range(0, game.atlas.MAP_SIZE, 12):
		for xx in range(0, game.atlas.MAP_SIZE, 12):
			map_colors[game.atlas._survey.get_pixel(xx, yy)] = true
	_expect(game.atlas._row >= game.atlas.MAP_SIZE and map_colors.size() > 4, "atlas renders real sampled elevation across the full bounds")
	Input.action_release(&"atlas")
	game._update_atlas()
	_expect(not game.atlas.visible and not game.arsenal.input_suspended, "release M restores weapon input")
	game.playing = false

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
		print("CRACKSHOT RANGES PASS: connected garage traversal, independent practice, playable tutorial, lifting exterior garage and active Ashfall Yard")
	quit(1 if failures > 0 else 0)
