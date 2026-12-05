extends SceneTree
const RAMP_BASE := preload("res://scripts/meridian_base.gd")

const GAME := preload("res://main.tscn")
const Arena := preload("res://scripts/arena.gd")
const Awareness := preload("res://scripts/combat_awareness.gd")
var failures := 0

func _initialize() -> void:
	call_deferred(&"_run")

func _check(ok: bool, reason: String) -> void:
	if not ok:
		failures += 1
		printerr("FOUNDRY DOORWAY FAIL: ",reason)

func _ticks(frames: int) -> void:
	for i in frames:
		await physics_frame

func _ready_shot(game: Node, slot: int) -> bool:
	var guns: Node = game.arsenal
	guns.select_weapon(slot)
	guns.active = true
	guns._equip_remaining = 0.0
	guns._shot_cooldowns[slot] = 0.0
	return guns.fire_weapon()

func _responsive_foundry(arena: Node) -> int:
	var responses := 0
	for bot in arena.enemies:
		if bot.active and bot.has_combat_reaction():
			responses += 1
	return responses

func _run() -> void:
	var game := GAME.instantiate()
	game.campaign_save_path = "user://foundry_doorway_awareness_fixture.cfg"
	game.reward_save_path = "user://foundry_doorway_awareness_reward_fixture.cfg"
	root.add_child(game)
	await _ticks(5)
	var arena: Node3D = game.arena
	var shutter: AnimatableBody3D = arena.foundry_door
	var closed_height := shutter.position.y
	var player: CharacterBody3D = game.player
	game._start(false)
	await _ticks(20)
	# The closed-door path test starts on the Hall side of the leaf.
	player.relocate_player((Vector3(-96.2,96.95,-5285.89)+Vector3.UP*RAMP_BASE.FLIGHT_RISE))
	player.rotation.y = PI * 0.5
	player._pitch = 0.43
	player._head.rotation.x = player._pitch
	await _ticks(2)
	_check(shutter.position.y - closed_height < 0.50,"closed-door shot precedes aperture clearance")
	_check(_ready_shot(game,3),"rifle fires at the closed shutter")
	_check(_responsive_foundry(arena) == 0,"shutter blocks the shot report while it is closed to the recipient ray")
	var blocked_target: CharacterBody3D = arena.enemies[0]
	Awareness.report_injury(blocked_target,blocked_target.global_position+Vector3.UP*1.3)
	_check(arena.enemies.all(func(bot): return not bot.active),
		"impact messages from beyond the closed leaf cannot start dormant Foundry dummies")
	for bot in arena.enemies:
		bot.reset_enemy()
	await _ticks(48)
	# The report is just past the physical leaf but still in the Plates zone.
	# Aim high enough to miss the dummies so only the shot report can react.
	player.relocate_player((Vector3(-98.90,96.95,-5285.89)+Vector3.UP*RAMP_BASE.FLIGHT_RISE))
	player.rotation.y = PI * 0.5
	player._pitch = 0.43
	player._head.rotation.x = player._pitch
	await _ticks(3)
	_check(game.current_range == Arena.RangeId.PLATES and arena._on_foundry_approach(player.global_position),
		"marked coordinates reproduce the zone gap at the physical Foundry shutter")
	_check(shutter.position.y - closed_height > 4.50,"marked position is next to a fully open shutter")
	_check(_ready_shot(game,2),"suppressed pistol fires in the open threshold")
	_check(_responsive_foundry(arena) == 0,"suppressed pistol never opens the doorway hearing exception")
	await _ticks(24)
	_check(_ready_shot(game,3),"rifle fires in the open threshold")
	var near_responses := _responsive_foundry(arena)
	print("Open shutter responsive Foundry dummies: ",near_responses,"/",arena.enemies.size())
	_check(near_responses > 0 and near_responses < arena.enemies.size(),
		"open shutter wakes only Foundry dummies with a clear nearby acoustic path")
	_check(arena.enemies.all(func(bot): return bot.health == bot.max_health),"real loud shot wakes dummies without hitting them")
	await _ticks(3)
	_check(_responsive_foundry(arena) > 0,"doorway listeners stay active long enough to investigate")
	# Replaying the second report: look through an open shutter from the
	# Hall side and fire Gridline at a dummy without moving into Foundry.
	arena.set_ai_active(false)
	for bot in arena.enemies:
		bot.reset_enemy()
	arena.set_ai_active(true)
	player.relocate_player((Vector3(-97.82,96.95,-5283.42)+Vector3.UP*RAMP_BASE.FLIGHT_RISE))
	await _ticks(34)
	var target: CharacterBody3D
	for bot in arena.enemies:
		var aim: Vector3 = bot.global_position + Vector3.UP * 1.30
		var shot_query := PhysicsRayQueryParameters3D.create(player.camera.global_position,aim,3,[player.get_rid()])
		var hit := arena.get_world_3d().direct_space_state.intersect_ray(shot_query)
		if hit.get("collider") == bot:
			target = bot
			break
	_check(is_instance_valid(target),"second report can directly hit a real Foundry dummy")
	if is_instance_valid(target):
		game.arsenal.aiming = true
		game.arsenal._rng.seed = 107
		for i in 6:
			player.camera.look_at(target.global_position + Vector3.UP * 1.30)
			_check(_ready_shot(game,1),"actual automatic fires into Foundry from the marked Hall coordinates")
			if target.health < target.max_health:
				break
		_check(target.health<target.max_health,"actual Gridline hits the real marked-room target")
		var active_scatter := 0
		var dormant_scatter := 0
		for bot in arena.enemies:
			if bot._reaction == bot.Reaction.SCATTER and bot.has_combat_reaction():
				if bot.active:
					active_scatter += 1
				else:
					dormant_scatter += 1
		print("Marked Gridline hit on ",target.name,": active scatter=",active_scatter,", dormant scatter=",dormant_scatter)
		_check(active_scatter >= 3 and dormant_scatter > 0,
			"a clear loud hit wakes nearby witnesses, not every dormant dummy with a distant injury cue")
		await _ticks(4)
		_check(arena.enemies.any(func(bot): return bot.active and bot._gesture_time > 0.0)
			and arena.enemies.any(func(bot): return not bot.active and bot._gesture_time == 0.0),
			"armed witnesses actually animate while distant dormant actors remain still")
	player.relocate_player(arena._deck_origin + Vector3(-57.0,0.1,0))
	await _ticks(4)
	_check(_responsive_foundry(arena) == 0,"leaving the doorway puts the Foundry outside its activation region again")

	player.relocate_player(arena.foundry_room.to_global(Vector3(0,0.10,5.0)))
	await _ticks(48)
	for bot in arena.enemies:
		bot.reset_enemy()
	_check(game.current_range == Arena.RangeId.ROBOTS and arena.enemies.all(func(bot): return bot.active),
		"entering Foundry retains normal full room activation")
	_check(_ready_shot(game,3) and _responsive_foundry(arena) > 0,"ordinary in-room gunshot awareness still responds")
	print("Foundry doorway hearing failures: ",failures)
	quit(1 if failures else 0)
