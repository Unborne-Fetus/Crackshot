extends SceneTree

const GAME := preload("res://main.tscn")
const Arena := preload("res://scripts/arena.gd")
var misses := 0

func _initialize() -> void:
	call_deferred("_run")

func _check(ok: bool, reason: String) -> void:
	if not ok:
		misses += 1
		printerr("CRACKSHOT COMBAT SIM COVER FAIL: ",reason)

func _run() -> void:
	var game := GAME.instantiate()
	var save := "user://qa_sim_cover_%d" % Time.get_ticks_usec()
	game.campaign_save_path = save+".run"
	game.reward_save_path = save+".rewards"
	root.add_child(game)
	await process_frame
	await physics_frame
	await physics_frame
	var arena: Node3D = game.arena
	var room: Node3D = arena.foundry_room
	var space := root.world_3d.direct_space_state
	var capsule := CapsuleShape3D.new()
	capsule.radius = .32
	capsule.height = 1.6
	var query := PhysicsShapeQueryParameters3D.new()
	query.shape = capsule
	query.collision_mask = 1
	query.exclude = [game.player.get_rid()]
	var spots := PackedVector2Array()
	for guard: CharacterBody3D in arena.enemies:
		var p := room.to_local(guard.global_position)
		var at := Vector2(p.x,p.z)
		_check(arena.zone_at(guard.global_position)==Arena.RangeId.ROBOTS,"dummy remains inside active Combat Sim")
		for other: Vector2 in spots:
			_check(at.distance_to(other)>3.7,"the live dummies are separated by more than 3.7 m")
		spots.append(at)
		query.transform = Transform3D(Basis.IDENTITY,room.to_global(Vector3(p.x,.91,p.z)))
		_check(space.intersect_shape(query).is_empty(),"dummy spawn does not overlap room cover")
	_check(spots.size()==10 and arena.tutorial_enemies.size()==5 and arena.targets.size()==15,
		"the live drill, tutorial, and Target Practice retain their contents")
	var covers := 0
	for obstacle: Node in room.get_children():
		if obstacle is StaticBody3D and String(obstacle.name).begins_with("Reinforced cargo cube"):
			covers += 1
			var center: Vector3 = obstacle.global_position
			var ray := PhysicsRayQueryParameters3D.create(center+Vector3.FORWARD*2.0,
				center+Vector3.BACK*2.0,1,query.exclude)
			_check(space.intersect_ray(ray).get("collider")==obstacle,"obstacle provides real physical cover")
	_check(covers==3,"three obstacles are added to the actual Combat Sim")
	# The near entrance lane and the connection's center remain traversable.
	for z: float in [-1.8,-.8,.3,1.2,2.3]:
		query.transform = Transform3D(Basis.IDENTITY,room.to_global(Vector3(-9.3,.89,z)))
		_check(space.intersect_shape(query).is_empty(),"front approach remains free")
	var hub: Node3D = arena.open_world.base._new_hub
	for z: float in [46.0,47.0,47.5,48.0,49.0]:
		query.transform = Transform3D(Basis.IDENTITY,hub.to_global(Vector3(-103.5,11.89,z)))
		_check(space.intersect_shape(query).is_empty(),"tutorial link retains full character clearance")
	game.free()
	if misses==0:
		print("CRACKSHOT COMBAT SIM COVER PASS: ten spread-out dummies, three physical obstacles, and clear entrances")
	quit(int(misses>0))
