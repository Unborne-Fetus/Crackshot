extends SceneTree

const Game := preload("res://main.tscn")

func _initialize() -> void:
	call_deferred("_run")

func _settle(ticks: int) -> void:
	for i in ticks:
		await physics_frame

func _run() -> void:
	var game := Game.instantiate()
	var state := "user://qa_pressure_targets_%d.cfg" % Time.get_ticks_usec()
	game.campaign_save_path = state
	game.reward_save_path = state+".rewards"
	root.add_child(game)
	await process_frame
	var level: Node3D = game.arena
	var hall: Node3D = level.hall_room
	var body: CharacterBody3D = game.player
	var arsenal: Node3D = game.arsenal
	body.active = false
	var hub: Node3D = level.open_world.base._new_hub
	var shoot_feet: Vector3 = hall.to_global(Vector3(8.0,.05,6.9))
	assert(absf(hub.to_local(hall.global_position).z+35.0)<.01,"Target Practice occupies the marked former Foundry")
	body.relocate_player(shoot_feet)
	level.set_environment_motion_active(true)
	await _settle(3)
	assert(level.zone_at(body.global_position)==level.RangeId.PLATES)
	var space := level.get_world_3d().direct_space_state
	var capsule := CapsuleShape3D.new()
	capsule.height = 1.52
	capsule.radius = .29
	var sweep := PhysicsShapeQueryParameters3D.new()
	sweep.shape = capsule
	sweep.collision_mask = 1
	sweep.exclude = [body.get_rid()]
	# The firing aisle is walkable in the actual new shell, and the
	# movement drill retains its physical cover in the connected sim.
	for z: float in [3.8,4.65,5.4,6.1,6.9,7.3]:
		sweep.transform = Transform3D(Basis.IDENTITY,hall.to_global(Vector3(8.0,.85,z)))
		assert(space.intersect_shape(sweep).is_empty(),"target practice firing aisle is obstructed")
	var tutorial: Node3D = level.tutorial_room
	var cover := PhysicsRayQueryParameters3D.create(tutorial.to_global(Vector3(-2.9,.56,-5.2)),
		tutorial.to_global(Vector3(-2.9,.56,-3.2)),1,[body.get_rid()])
	var cover_hit := space.intersect_ray(cover)
	assert(not cover_hit.is_empty() and String(cover_hit.collider.name).begins_with("Reinforced cargo cube"),
		"combat sim retains the intended armored movement cover")
	assert(level.targets.size()==15 and level.target_count==15 and level._pressure_runners.size()==3)
	assert(level.tutorial_targets.is_empty(),"fixed targets no longer populate the movement room")
	var spawns:=PackedVector3Array()
	for bot:CharacterBody3D in level.tutorial_enemies:
		spawns.append(tutorial.to_local(bot.global_position))
	assert(spawns.size()==5)
	for i in spawns.size():
		for j in range(i+1,spawns.size()):
			assert(spawns[i].distance_to(spawns[j])>=4.5,"live training mannequin positions are spread across both sides")
	for entry in [[Vector3(-7.3,.4,1.2),Vector3(-7.3,.4,-.2),"Tutorial low cover north"],[Vector3(4.85,.65,.35),Vector3(4.85,.65,1.65),"Tutorial offset cover south"]]:
		var obstacle:=space.intersect_ray(PhysicsRayQueryParameters3D.create(tutorial.to_global(entry[0]),tutorial.to_global(entry[1]),1,[body.get_rid()]))
		assert(not obstacle.is_empty() and String(obstacle.collider.name).begins_with(entry[2]),"staggered obstacles are physically solid")

	var first_positions:=PackedVector3Array()
	for rail: Dictionary in level._pressure_runners:
		first_positions.append(rail.body.position)
		assert(rail.body is AnimatableBody3D and rail.body.get_node_or_null("TargetStand")==null)
	await _settle(17)
	var disabled := [0]
	level.target_down.connect(func(): disabled[0]+=1)
	var camera_at := shoot_feet+Vector3.UP*1.62
	var exclusions: Array[RID] = [body.get_rid()]
	for i in level._pressure_runners.size():
		var rail: Dictionary = level._pressure_runners[i]
		var mover: StaticBody3D = rail.body
		assert(mover.position.distance_to(first_positions[i])>.1 and absf(mover.position.x-rail.center.x)<=rail.reach)
		assert(is_equal_approx(mover.position.y,rail.center.y) and is_equal_approx(mover.position.z,rail.center.z))
		var now: Vector3 = mover.global_position
		var hit: Dictionary = arsenal._ray(camera_at,now,exclusions)
		assert(hit.get("collider")==mover,"target practice firing line sees real moving target at %s; hit %s" % [now,hit.get("collider")])
		arsenal._damage_ray(camera_at,camera_at.direction_to(now),85.,24.,1,Color.WHITE)
		assert(is_equal_approx(mover.health,mover.capacity-24.) and mover.can_lock(),"real weapon damage tracks live position")
		arsenal._damage_ray(camera_at,camera_at.direction_to(now),85.,64.,1,Color.WHITE)
		assert(mover.gone and not mover.can_lock() and not mover.plate.visible,"scoring state follows existing range rules")
	await _settle(3)
	assert(disabled[0]==3)
	for rail: Dictionary in level._pressure_runners:
		assert(arsenal._ray(camera_at,rail.body.global_position,exclusions).get("collider")!=rail.body)
	level.respawn_targets_and_enemies(level.RangeId.PLATES)
	level.set_environment_motion_active(false)
	await _settle(3)
	var froze:=PackedVector3Array()
	for rail: Dictionary in level._pressure_runners:
		var expected: float = float(rail.center.x)+float(rail.reach)*sin(float(rail.phase))
		assert(rail.body.can_lock() and rail.body.plate.visible and is_equal_approx(rail.body.position.x,expected))
		froze.append(rail.body.position)
	await _settle(5)
	for i in froze.size():
		assert(level._pressure_runners[i].body.position==froze[i],"motion pauses on inactive arena")
	level.set_environment_motion_active(true)
	body.relocate_player(level.spawn_point)
	await _settle(8)
	for i in froze.size():
		assert(level._pressure_runners[i].body.position==froze[i],"movement is dormant outside Target Practice")
	assert(not FileAccess.file_exists(state))
	game.free()
	print("CRACKSHOT PRESSURE TARGETS PASS: clear firing aisle, preserved movement cover; three moving plate hitboxes, independent state and range reset")
	quit()
