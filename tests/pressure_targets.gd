extends SceneTree

const Game := preload("res://main.tscn")
const CubeMark := Vector3(-72.2,96.95,-5290.82)
const ShootMark := Vector3(-43.02,96.95,-5283.11)
const State := "user://qa_pressure_targets.cfg"

func _initialize() -> void:
	call_deferred("_run")

func _settle(ticks: int) -> void:
	for i in ticks:
		await physics_frame

func _run() -> void:
	var game := Game.instantiate()
	game.campaign_save_path = State
	game.reward_save_path = State+".rewards"
	root.add_child(game)
	await process_frame
	var level: Node3D = game.arena
	var hall: Node3D = level.hall_room
	var body: CharacterBody3D = game.player
	var arsenal: Node3D = game.arsenal
	body.active = false
	var cube_feet := Vector3(CubeMark.x,hall.global_position.y-.04,CubeMark.z)
	var shoot_feet := Vector3(ShootMark.x,hall.global_position.y-.04,ShootMark.z)
	body.relocate_player(cube_feet)
	await _settle(4)
	assert(level.zone_at(body.global_position)==level.RangeId.PLATES)
	var center_local := hall.to_local(cube_feet)
	var look := -Basis(Vector3.UP,deg_to_rad(74.8)).z
	var eye := cube_feet+Vector3.UP*.83
	var nearest := PhysicsRayQueryParameters3D.create(eye,eye+look*5.7,1,[body.get_rid()])
	assert(level.get_world_3d().direct_space_state.intersect_ray(nearest).is_empty(),"marked orange-lined cube and its collision are removed")
	assert(center_local.distance_to(Vector3(11.1,0,-29.85))<5.5)
	var capsule := CapsuleShape3D.new()
	capsule.height = 1.52
	capsule.radius = .29
	var sweep := PhysicsShapeQueryParameters3D.new()
	sweep.shape = capsule
	sweep.collision_mask = 1
	sweep.exclude = [body.get_rid()]
	for z: float in [-28.0,-29.0,-29.85,-30.5,-31.2]:
		sweep.transform = Transform3D(Basis.IDENTITY,hall.to_global(Vector3(11.1,.80,z)))
		assert(level.get_world_3d().direct_space_state.intersect_shape(sweep).is_empty(),"walking volume clear through exact cube footprint")
	var cover := PhysicsRayQueryParameters3D.create(hall.to_global(Vector3(1.5,.45,-7.7)),
		hall.to_global(Vector3(4.3,.45,-7.7)),1,[body.get_rid()])
	assert(String(level.get_world_3d().direct_space_state.intersect_ray(cover).collider.name).begins_with("Reinforced cargo cube"),
		"intended midrange cover is still present")

	body.relocate_player(shoot_feet)
	level.set_environment_motion_active(true)
	await _settle(3)
	assert(level.targets.size()==15 and level.target_count==15 and level._pressure_runners.size()==3)
	assert(level.tutorial_targets.size()==2)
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
		assert(hit.get("collider")==mover,"marked firing point sees real moving target at %s; hit %s" % [now,hit.get("collider")])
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
		assert(level._pressure_runners[i].body.position==froze[i],"movement is dormant outside Pressure Hall")
	assert(not FileAccess.file_exists(State))
	game.free()
	print("CRACKSHOT PRESSURE TARGETS PASS: cleared marked cube sightline and footprint; three moving plate hitboxes, independent state and range reset")
	quit()
