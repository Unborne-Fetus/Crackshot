extends SceneTree

const GAME := preload("res://main.tscn")
const Arena := preload("res://scripts/arena.gd")
const Track := preload("res://scripts/meridian_racetrack.gd")
const Save := preload("res://scripts/campaign_save.gd")
var failures := 0

func _initialize() -> void:
	call_deferred(&"_run")

func check(ok: bool, reason: String) -> void:
	if not ok:
		failures += 1
		printerr("TRAINING RESET FAIL: ",reason)

func ticks(frames: int) -> void:
	for i in frames:
		await process_frame

func _run() -> void:
	var game := GAME.instantiate()
	game.campaign_save_path = "user://training_reset_fixture.cfg"
	game.reward_save_path = "user://training_reset_reward_fixture.cfg"
	root.add_child(game)
	await ticks(2)
	var arena: Node3D = game.arena
	var base: Node3D = arena.open_world.base
	var player: CharacterBody3D = game.player
	var atrium: Vector3 = arena.spawn_point
	var hall_target: StaticBody3D = arena.targets[0]
	var foundry_guard: CharacterBody3D = arena.enemies[0]
	var tutorial_guard: CharacterBody3D = arena.tutorial_enemies[0]
	var dummy: CharacterBody3D = arena.zone_enemies(Arena.RangeId.RACETRACK)[0]
	game._start(false)
	await ticks(24)

	var foundry_probe: Vector3 = arena.foundry_room.to_global(Vector3(0,.10,-1))
	player.relocate_player(foundry_probe)
	await ticks(4)
	check(game.current_range==Arena.RangeId.ROBOTS,"player starts inside the actual training Foundry")
	var residue: Node3D = game.arsenal._combat_residue
	for target: CharacterBody3D in [foundry_guard,tutorial_guard,dummy]:
		var starting_health: float = target.health
		game.arsenal._damage_player_target(target,1.0,target.aim_point(),Vector3.BACK)
		check(target.health==starting_health-1.0,"ordinary damage still reaches %s" % target.name)
		check(residue._bursts.is_empty() and residue._pools.is_empty(),"%s never sprays liquid on hit" % target.name)
		target.reset_enemy()
	game.arsenal._damage_player_target(foundry_guard,1000000.0,foundry_guard.aim_point(),Vector3.BACK)
	check(not foundry_guard.enabled and residue._bursts.is_empty() and residue._pools.is_empty(),
		"defeating a live Foundry dummy still works without liquid flecks or a floor stain")
	player.relocate_player(atrium)
	await ticks(15)
	player.relocate_player(foundry_probe)
	await ticks(77)
	check(not foundry_guard.enabled,"brief doorway crossing does not reset a room")
	player.relocate_player(atrium)
	await ticks(15)
	game._pause(false)
	await ticks(90)
	check(not foundry_guard.enabled,"pausing with a reset pending does not advance it")
	game._start(false)
	await ticks(83)
	check(foundry_guard.enabled and foundry_guard.health==foundry_guard.max_health,"away from the room, its dummies are restored")

	var world: Node3D = arena.open_world
	world._defeated["9130:0"]=true
	world._secured["fixture"]=true
	var locations: Array[Vector3] = [arena.hall_room.to_global(Vector3(0,.10,-1)),
		foundry_probe,base.new_hub_anchor(&"TrainingTutorial"),
		base.new_hub_anchor(&"TrackAccess")]
	var room_ids: Array[int] = [Arena.RangeId.PLATES,Arena.RangeId.ROBOTS,Arena.RangeId.TUTORIAL,Arena.RangeId.RACETRACK]
	for i in room_ids.size():
		player.relocate_player(locations[i])
		await ticks(3)
		check(game.current_range==room_ids[i],"test visits actual room %d"%room_ids[i])
		match i:
			0: hall_target.take_damage(1200.0)
			1: foundry_guard.take_damage(1000000.0)
			2: tutorial_guard.take_damage(1000000.0)
			3: dummy.take_damage(20.0) # Wounded race dummies must also reset.
		player.relocate_player(atrium)
		await ticks(7)
	check(hall_target.gone and not foundry_guard.enabled and not tutorial_guard.enabled and dummy.health<dummy.max_health,
		"rapid exits schedule each room independently without immediate regeneration")
	await ticks(85)
	check(not hall_target.gone and foundry_guard.enabled and tutorial_guard.enabled and dummy.health==dummy.max_health,
		"hall targets, Foundry, tutorial and racetrack all restore only after exit")
	check(world._defeated.get("9130:0",false) and world._secured.get("fixture",false),
		"room reset never clears campaign encounters or secured sites")
	# The automatic return is a marked standing lane, not a trigger
	# covering the whole tutorial or an implicit global fast-travel key.
	arena.set_ai_active(false)
	var end: Node3D = arena.tutorial_room
	# The marked jam at the rear cargo corner showed standing input and
	# only floor contacts, while the actual feet stayed in one place.
	var marked_corner := end.to_global(Vector3(-.25,.04,-4.15))
	for nudge: float in [-.020,0.0,.014]:
		player.relocate_player(marked_corner+Vector3.UP*nudge)
		player.rotation.y = 0.0
		await ticks(3)
		var corner_start: Vector3 = player.global_position
		Input.action_press(&"move_forward")
		await ticks(6)
		Input.action_release(&"move_forward")
		var traveled := Vector2(player.global_position.x-corner_start.x,player.global_position.z-corner_start.z).length()
		check(traveled>.08,"the marked crate corner must not pin the player's feet: %.3f m"%traveled)
	var cover_ray := PhysicsRayQueryParameters3D.create(
		end.to_global(Vector3(-2.9,.56,-5.2)),end.to_global(Vector3(-2.9,.56,-3.2)),1,[player.get_rid()])
	var cover_hit := player.get_world_3d().direct_space_state.intersect_ray(cover_ray)
	check(not cover_hit.is_empty() and String(cover_hit.collider.name).begins_with("Reinforced cargo cube"),
		"the continuous beveled crate still physically blocks the cover lane")
	var rear_target := arena.tutorial_enemies.back() as Node3D
	var rear_local: Vector3 = end.to_local(rear_target.global_position)
	check(rear_local.x>7.0 and rear_local.z>4.2,
		"live-fire lane extends beyond the former wall with targets at distance")
	var side := end.to_global(Vector3(4.6,.05,3.9))
	var lane := end.to_global(Vector3(8.2,.05,4.4))
	player.relocate_player(side)
	await ticks(40)
	check(game.current_range==Arena.RangeId.TUTORIAL and not arena.at_tutorial_return_pad(side),
		"waiting beside the lane never returns the player")
	player.relocate_player(lane)
	await ticks(42)
	check(game.current_range==Arena.RangeId.TUTORIAL and arena.tutorial_dummies_remaining()>0,
		"the marked return lane does not teleport with live training dummies")
	for guard: CharacterBody3D in arena.tutorial_enemies:
		if guard.enabled:
			guard.take_damage(1000000.0)
	player.relocate_player(side)
	await ticks(4)
	player.relocate_player(lane)
	await ticks(9)
	check(game.current_range==Arena.RangeId.TUTORIAL,"a brief step onto the pad does not relocate")
	player.relocate_player(side)
	await ticks(8)
	check(game._tutorial_return_elapsed==0.0,"stepping off the marked lane clears the dwell")
	player.health = 42.0
	player._regen_wait = 4.0 # Isolate the return from ordinary passive healing.
	game.arsenal.magazines[0] = 4
	player.relocate_player(lane)
	await ticks(40)
	var check_save := Save.read(game.campaign_save_path)
	check(game.current_range==Arena.RangeId.ATRIUM and not game.atlas.visible and game.playing,
		"standing in the signed lane returns to Meridian without opening the map")
	check(player.global_position.distance_to(atrium)<.20 and Vector3(check_save.position).distance_to(atrium)<.20,
		"return lands and autosaves in the Atrium")
	check(player.health==42.0 and game.arsenal.magazines[0]==4 and world._secured.get("fixture",false),
		"tutorial return leaves health, equipment, and campaign progress intact")
	if failures==0:
		print("CRACKSHOT TRAINING RESET PASS: all four rooms restore after an unpaused exit; training dummies leave no liquid")
	quit(int(failures>0))
