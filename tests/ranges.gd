extends SceneTree

const ARENA = preload("res://scripts/arena.gd")
const BASE = preload("res://scripts/meridian_base.gd")
const PLAYER = preload("res://scripts/player.gd")
var failures := 0

func _initialize() -> void:
	call_deferred(&"_run")

func _expect(ok: bool, description: String) -> void:
	if not ok:
		failures += 1
		printerr("CRACKSHOT RANGES FAIL: ",description)

func _settle(frames: int = 3) -> void:
	for _i in frames:
		await physics_frame

func _cast(level: Node3D, from: Vector3, to: Vector3) -> Dictionary:
	var query := PhysicsRayQueryParameters3D.create(from,to,1)
	var actor := get_first_node_in_group(&"player") as CharacterBody3D
	if is_instance_valid(actor):
		query.exclude = [actor.get_rid()]
	return level.get_world_3d().direct_space_state.intersect_ray(query)

func _walk(actor: CharacterBody3D, motion: Vector3, distance: float) -> bool:
	var n := ceili(distance/0.24)
	for _i in n:
		var hit := actor.move_and_collide(motion*distance/n)
		if hit:
			printerr("Path blocked at ",actor.global_position," by ",hit.get_collider()," normal ",hit.get_normal())
			return false
		await physics_frame
	return true

func _run() -> void:
	var level := ARENA.new()
	root.add_child(level)
	level.build()
	level.set_ai_active(false)
	var spawn: Vector3 = level.spawn_point
	var ground: Vector3 = level.open_world.base.global_position-Vector3.UP*BASE.FLIGHT_RISE
	level.open_world.warm_base()
	var actor := PLAYER.new()
	root.add_child(actor)
	actor.active = false
	actor.global_position = spawn
	await _settle()
	_expect(level.zone_at(actor.global_position)==ARENA.RangeId.ATRIUM,"actual spawn inhabits the central Atrium, not the tutorial or practice rooms")
	_expect(absf(spawn.x)<0.2 and absf(spawn.z-ground.z)<0.2 and spawn.y-ground.y>8.0,"Atrium remains physically suspended over the center")
	_expect(level.targets.size()==15 and level._pressure_runners.size()==3 and level.enemies.size()==10 and level.tutorial_enemies.size()==5,"original targets and training enemies survive the architectural merge")
	_expect(level.hall_room.global_position.x<spawn.x and level.foundry_room.global_position.x<level.hall_room.global_position.x and level.tutorial_room.to_global(Vector3(0,0,-60)).x>spawn.x,"topology places both practice rooms west and tutorial east")
	var foundry_front := level.hall_room.to_global(Vector3(0,1,-48.2))
	var foundry_back := level.foundry_room.to_global(Vector3(0,1,10.8))
	_expect(_cast(level,foundry_front,foundry_back).get("collider")==level.foundry_door,"closed west shutter physically separates bot range")
	var tutorial_front := level.tutorial_room.to_global(Vector3(0,1,-50.0))
	var tutorial_back := level.tutorial_room.to_global(Vector3(0,1,-57.5))
	_expect(_cast(level,tutorial_front,tutorial_back).get("collider")==level.tutorial_door,"closed east shutter stops shots entering training")
	_expect(await _walk(actor,Vector3.LEFT,31.0),"walk from Atrium through a continuous west link above the planet")
	_expect(level.zone_at(actor.global_position)==ARENA.RangeId.PLATES,"west link enters Pressure Hall")
	var hall_anchor := level.hall_room.to_global(Vector3(0,0.08,13.0))
	_expect(actor.global_position.distance_to(hall_anchor)<5.0,"west aisle has no teleport")
	actor.global_position = level.hall_room.to_global(Vector3(0,0.09,-47.6))
	await _settle(15)
	_expect(_cast(level,foundry_front,foundry_back).is_empty(),"approaching clears west shutter in a quarter second")
	_expect(await _walk(actor,Vector3.LEFT,9.0),"capsule physically walks into west robot range through shutter")
	_expect(level.zone_at(actor.global_position)==ARENA.RangeId.ROBOTS,"west branch retains independent bot range")
	level.set_ai_active(true)
	await _settle()
	_expect(level.enemies[0].active and not level.tutorial_enemies[0].active,"foundry AI and tutorial AI still wake independently")
	level.set_ai_active(false)
	level.targets[0].take_damage(1200.0)
	level.enemies[0].take_damage(1200.0)
	level.respawn_targets_and_enemies(ARENA.RangeId.PLATES)
	_expect(not level.targets[0].gone and not level.enemies[0].enabled,"resetting plates preserves bot state")
	level.respawn_targets_and_enemies(ARENA.RangeId.ROBOTS)
	_expect(level.enemies[0].enabled,"bot range reset remains functional")
	actor.global_position = spawn
	await _settle()
	_expect(await _walk(actor,Vector3.RIGHT,30.0),"walk from Atrium through a continuous east link")
	await _settle(15)
	var rr := _cast(level,tutorial_front,tutorial_back)
	_expect(rr.is_empty(),"approaching clears east tutorial shutter in a quarter second")
	_expect(await _walk(actor,Vector3.RIGHT,9.0),"capsule physically crosses east doorway")
	_expect(level.zone_at(actor.global_position)==ARENA.RangeId.TUTORIAL,"east wing is optional tutorial")
	level.set_ai_active(true)
	await _settle()
	_expect(not level.tutorial_enemies[0].active,"initial east drills do not wake live enemies")
	actor.global_position = level.tutorial_room.to_global(Vector3(0,0.08,-100))
	await _settle()
	_expect(level.tutorial_enemies[0].active and not level.tutorial_enemies[3].active,"east hallway depths wake the scout first")
	actor.global_position = level.tutorial_room.to_global(Vector3(0,0.08,-117))
	await _settle()
	_expect(level.tutorial_enemies[3].active and not level.enemies[0].active,"east hallway squad progression survives rotation")
	level.set_ai_active(false)
	actor.global_position = spawn
	await _settle()
	_expect(await _walk(actor,Vector3.BACK,32.0),"player walks directly south from Atrium into separate stealth course")
	_expect(level.zone_at(actor.global_position)==ARENA.RangeId.STEALTH,"the south wing is an independent stealth zone")
	var stealth: Array[CharacterBody3D] = level.zone_enemies(ARENA.RangeId.STEALTH)
	_expect(stealth.size()==5 and stealth[0].get_meta(&"awareness_squad")==&"meridian_stealth","five dummies share the dedicated stealth squad")
	_expect(level.zone_barriers(ARENA.RangeId.STEALTH).size()==1,"south wing has a soft-panel penetration exercise")
	level.set_ai_active(true)
	await _settle()
	_expect(not stealth[0].active,"inactive drill foyer prevents alerting targets from the Atrium")
	actor.global_position = level.stealth_room.to_global(Vector3(-8,0.09,39.4))
	await _settle()
	_expect(stealth[0].active and not level.tutorial_enemies[0].active and not level.enemies[0].active,"only stealth dummies awake within the southern wing")
	level.set_ai_active(false)
	stealth[0].take_damage(1200)
	level.tutorial_enemies[0].take_damage(1200)
	level.reset_zone(ARENA.RangeId.STEALTH)
	_expect(stealth[0].enabled and not level.tutorial_enemies[0].enabled and is_equal_approx(stealth[0].rotation.y,PI),"local reset restores stealth dummies and their initial facing without changing tutorial")
	var overlook := level.stealth_room.to_global(Vector3(9.2,4.0,61.0))
	var deck_ray := _cast(level,overlook,overlook-Vector3.UP*3.0)
	_expect(not deck_ray.is_empty() and "overlook deck" in String(deck_ray.collider.name),"aerial drill staging platform has a real floor")
	actor.global_position = spawn
	for action: StringName in [&"move_forward",&"move_back",&"move_left",&"move_right",&"sprint",&"crouch",&"dash",&"jump"]:
		if not InputMap.has_action(action):
			InputMap.add_action(action)
	actor.reset_player(level.stealth_room.to_global(Vector3(9.5,0.08,43.0)))
	await _settle(8)
	Input.action_press(&"move_back")
	await _settle(142)
	Input.action_release(&"move_back")
	var aerial_ready := level.stealth_room.to_local(actor.global_position)
	_expect(aerial_ready.z>55.0 and aerial_ready.y>2.77,"actual player walks up the overlook ramp without jumping")
	actor.reset_player(spawn)
	actor.active = true
	await _settle(7)
	Input.action_press(&"move_forward")
	await _settle(720)
	Input.action_release(&"move_forward")
	_expect(actor.global_position.z<ground.z-BASE.RAMP_APRON_END and absf(actor.global_position.y-ground.y)<0.25,"W walks from Atrium directly down north ramp onto world collision")
	_expect(level.zone_at(actor.global_position)==ARENA.RangeId.WORLD,"north world exit needs neither tutorial nor teleport")
	_expect(level.open_world.contains_position(actor.global_position),"north ramp connects to playable Basin")
	Input.action_press(&"move_back")
	await _settle(720)
	Input.action_release(&"move_back")
	_expect(level.zone_at(actor.global_position)==ARENA.RangeId.ATRIUM and actor.is_on_floor(),
		"real player returns uphill through the same apron and doorway")
	var base: Node3D = level.open_world.base
	for descending: bool in [true,false]:
		var start := base.to_global(Vector3(0.0,BASE.DECK_TOP+.06,7.0) if descending else BASE.RAMP_FOOT+Vector3(0,.10,12.0))
		actor.reset_player(start)
		actor.rotation.y = 0.0 if descending else PI
		actor.active = true
		await _settle(12)
		actor._set_motorcycle_active(true)
		Input.action_press(&"move_forward")
		var crossed := false
		for frame in 430:
			await physics_frame
			var local := base.to_local(actor.global_position)
			if (local.z>BASE.RAMP_APRON_END+4.0 and absf(local.y-BASE.RAMP_FOOT.y)<.35 if descending
					else (local.z<16.5 and absf(local.y-BASE.DECK_TOP)<.35)):
				crossed = true
				break
		Input.action_release(&"move_forward")
		_expect(crossed and actor.motorcycle_active,"actual rider crosses raised ramp and plaza seam, descending=%s" % descending)
		actor._set_motorcycle_active(false)
	if failures==0:
		print("CRACKSHOT RANGES PASS: one suspended atrium, east tutorial, both west ranges, north world ramp, south stealth drills, live shutters and independent resets")
	quit(0 if failures==0 else 1)
