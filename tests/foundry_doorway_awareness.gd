extends SceneTree
## The legacy Foundry shutter is gone. Exercise the physical Combat Sim
## doorway, its safety baffle and actual guard activation instead.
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

func _run() -> void:
	var game := GAME.instantiate()
	var save := "user://combat_sim_door_%d" % Time.get_ticks_usec()
	game.campaign_save_path = save+".cfg"
	game.reward_save_path = save+".rewards"
	root.add_child(game)
	await _ticks(5)
	var arena: Node3D = game.arena
	var hub: Node3D = arena.open_world.base._new_hub
	var player: CharacterBody3D = game.player
	game._start(false)
	await _ticks(20)
	# The enclosed doorway is traversable, but the metal baffle shields
	# the tutorial half from a straight sightline to the live drill.
	var tutorial: Vector3 = hub.to_global(Vector3(-103.50,11.06,49.6))
	var live: Vector3 = hub.to_global(Vector3(-103.50,11.06,45.2))
	player.relocate_player(tutorial)
	await _ticks(4)
	_check(game.current_range==Arena.RangeId.TUTORIAL,"tutorial side preserves onboarding")
	var exclusions: Array[RID] = [player.get_rid()]
	var ray := PhysicsRayQueryParameters3D.create(tutorial+Vector3.UP*1.62,live+Vector3.UP*1.62,1,exclusions)
	var space := arena.get_world_3d().direct_space_state
	_check(space.intersect_ray(ray).is_empty(),"doorway physically connects both halves")
	# The marked camera looks straight into the inboard connector side.
	# Local coordinates keep this check valid if the carrier is repositioned.
	var approach := hub.to_global(Vector3(-96.59,12.56,47.63))
	var approach_end := hub.to_global(Vector3(-101.79,12.56,47.71))
	var opening := PhysicsRayQueryParameters3D.create(approach,approach_end,1,exclusions)
	_check(space.intersect_ray(opening).is_empty(),"marked inboard connector wall and collider are removed")
	# The old inner opposite wall was removed when the glazed route
	# opened. The same walkway now runs to the actual exterior glass.
	var far_wall := PhysicsRayQueryParameters3D.create(hub.to_global(Vector3(-104,12.56,47.5)),hub.to_global(Vector3(-115,12.56,47.5)),1,exclusions)
	var opposite_hit := space.intersect_ray(far_wall)
	_check(not opposite_hit.is_empty() and String(opposite_hit.collider.name).begins_with("LinkExteriorGlass"),
		"continuous exterior glazing still supplies physical collision")
	var link := hub.get_node("PortTraining/CombatSimConnection")
	_check(link.find_children("LinkWall*","MeshInstance3D",false,false).is_empty() and link.has_node("LinkRoofBody"),
		"interior stays open under the original solid roof")
	ray.to = hub.to_global(Vector3(-103.50,12.68,39.50))
	var barrier := space.intersect_ray(ray)
	_check(not barrier.is_empty() and String(barrier.collider.name).begins_with("LiveLaneBaffle"),
		"physical panel separates the tutorial approach from the live sightline")
	player.camera.look_at(ray.to)
	_check(_ready_shot(game,3),"ordinary firearm fires from the tutorial side")
	var guard: CharacterBody3D = arena.enemies[0]
	Awareness.report_injury(guard,guard.global_position+Vector3.UP*1.30)
	await _ticks(4)
	_check(arena.enemies.all(func(bot): return not bot.active and bot.health==bot.max_health),
		"fire and injury reports do not start the live drill from behind tutorial cover")
	player.relocate_player(live)
	await _ticks(5)
	_check(game.current_range==Arena.RangeId.ROBOTS and arena.enemies.all(func(bot): return bot.active),
		"crossing the real doorway activates all live drill guards")
	# Step around the physical baffle rather than firing from inside it.
	player.relocate_player(hub.to_global(Vector3(-96.2,11.06,41.8)))
	await _ticks(4)
	var aim: Vector3 = Vector3.ZERO
	var target: CharacterBody3D
	for bot: CharacterBody3D in arena.enemies:
		var at := bot.global_position+Vector3.UP*1.30
		var shot_query := PhysicsRayQueryParameters3D.create(player.camera.global_position,at,3,exclusions)
		if space.intersect_ray(shot_query).get("collider")==bot:
			target=bot
			aim=at
			break
	_check(is_instance_valid(target),"there is a real guard sightline after clearing the baffle")
	if is_instance_valid(target):
		var guns: Node = game.arsenal
		var eye: Vector3 = player.camera.global_position
		guns._damage_ray(eye,eye.direction_to(aim),60.0,20.0,1,Color.WHITE)
		_check(target.health<target.max_health,"in-room shots can hit a live drill guard")
	player.relocate_player(tutorial)
	await _ticks(4)
	_check(game.current_range==Arena.RangeId.TUTORIAL and arena.enemies.all(func(bot): return not bot.active),
		"return across the link deactivates live drill guards")
	player.relocate_player(hub.service_anchor(&"TrainingPlates"))
	await _ticks(4)
	_check(game.current_range==Arena.RangeId.PLATES and arena.enemies.all(func(bot): return not bot.active),
		"separate Target Practice never activates combat drill guards")
	game.free()
	if failures==0:
		print("CRACKSHOT FOUNDRY DOORWAY PASS: clear combat sim link, protected tutorial, live hit and independent target practice")
	quit(int(failures>0))
