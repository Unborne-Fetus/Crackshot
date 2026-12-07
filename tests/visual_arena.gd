extends SceneTree

var failures := 0

func _initialize() -> void:
	call_deferred("_run")

func _expect(ok: bool, label: String) -> void:
	if not ok:
		failures += 1
		printerr("CRACKSHOT VISUAL ARENA FAIL: ", label)

func _world_ray(level: Node3D, a: Vector3, b: Vector3) -> Dictionary:
	return level.get_world_3d().direct_space_state.intersect_ray(
		PhysicsRayQueryParameters3D.create(a,b,1))

func _cast(level: Node3D, room: Node3D, a: Vector3, b: Vector3) -> Dictionary:
	return _world_ray(level,room.to_global(a),room.to_global(b))

func _run() -> void:
	var level = load("res://scripts/arena.gd").new()
	root.add_child(level)
	level.build()
	var interior: Sky = level._atmosphere.sky
	level.set_outdoor_view(true)
	var outside: Sky = level._atmosphere.sky
	_expect(is_instance_valid(outside) and outside != interior and outside.sky_material is ShaderMaterial and level._atmosphere.fog_enabled,
		"outdoors switches to the authored extra-planetary sky and haze")
	level.set_outdoor_view(false)
	_expect(level._atmosphere.sky == interior and not level._atmosphere.fog_enabled,"facility lighting restores on return")

	var hub: Node3D = level.open_world.base._new_hub
	var hall: Node3D = level.hall_room
	var tutorial: Node3D = level.tutorial_room
	var foundry: Node3D = level.foundry_room
	_expect(is_instance_valid(hub) and is_instance_valid(hall) and is_instance_valid(tutorial) and is_instance_valid(foundry),
		"production Twin Keels provides all three training spaces")
	if failures or level.targets.size() != 15 or level.enemies.size() != 10:
		_expect(false,"production training populations are available")
		quit(1)
		return
	_expect(level.target_count == 15 and level._pressure_runners.size() == 3 and level.tutorial_targets.is_empty(),
		"stationary and moving plates load only in Target Practice")
	_expect(level.tutorial_enemies.size() == 5, "all five tutorial dummies load")
	for item: StaticBody3D in level.targets:
		_expect(item.is_in_group("crackshot_target") and item.can_lock() and level.zone_at(item.global_position) == level.RangeId.PLATES,
			"practice plate is focusable in its own physical room")
	for robot: CharacterBody3D in level.enemies:
		_expect(robot.is_in_group("arena_enemy") and level.zone_at(robot.global_position) == level.RangeId.ROBOTS and not robot.active,
			"foundry guards are separately zoned and inactive outside the drill")
	for room: Node3D in [hall,tutorial,foundry]:
		_expect(level.zone_at(room.global_position+Vector3.UP*.35) ==
			{hall:level.RangeId.PLATES,tutorial:level.RangeId.TUTORIAL,foundry:level.RangeId.ROBOTS}[room],
			"reachable training anchor keeps its distinct zone: " + room.name)
	for name: String in ["floor","concrete","rail"]:
		var surf := level.mats.get(name) as ShaderMaterial
		_expect(is_instance_valid(surf) and is_instance_valid(surf.get_shader_parameter(&"surface_atlas") as Texture2D)
			and is_instance_valid(surf.get_shader_parameter(&"detail_normal") as Texture2D),
			"original color/normal textures retained under shared shader: " + name)
	var port := hub.get_node("PortTraining") as Node3D
	var route := hub.get_node("KeelRouteGuideLenses") as Node3D
	var room_draws := 0
	var guides := 0
	# The historical room-dressing budget covers fixed room geometry,
	# not the separately mounted moving garage assemblies. Include the
	# connecting room now, and report the door assemblies separately.
	var mounted_draws:=0
	for child: MeshInstance3D in port.find_children("*","MeshInstance3D",true,false):
		if not child.is_visible_in_tree():
			continue
		var branch:Node=child
		while branch.get_parent()!=port:
			branch=branch.get_parent()
		if String(branch.name).ends_with("GarageShutterMount"):
			mounted_draws+=child.mesh.get_surface_count()
		else:
			room_draws+=child.mesh.get_surface_count()
	for child: Node in route.get_children():
		guides += int(child is MeshInstance3D)
	_expect(room_draws >= 24 and room_draws <= 50 and guides == 24,"live room dressing and guides stay in their bounded draw budget: "+str(room_draws))
	print("CRACKSHOT TRAINING RENDER BUDGET: ",room_draws," fixed surfaces including connector; ",mounted_draws," mounted garage surfaces; ",guides," guides; ",room_draws+mounted_draws," total")
	_expect(level.recover_meridian_room_checkpoint(level.open_world.base.to_global(Vector3(0,11,0))) == level.spawn_point,
		"legacy removed hall checkpoint returns to safe spawn")
	var basin := Vector3(250,90,-5800)
	_expect(level.recover_meridian_room_checkpoint(basin) == basin,"wild checkpoint remains unchanged")

	await physics_frame
	await physics_frame
	_training_shell(level,hub)
	_walkable_course(level,tutorial)
	await _target_shapes_and_reset(level,hall)
	if failures == 0:
		print("CRACKSHOT VISUAL ARENA PASS: live Twin Keels physical rooms, capsule course, surface budget, fitted targets, isolated reset and checkpoint recovery")
	quit(0 if failures == 0 else 1)

func _training_shell(level: Node3D, hub: Node3D) -> void:
	for spec: Array in [[-35.0,"SentryFoundry"],[35.0,"PressureHall"],[60.0,"Tutorial"]]:
		var z: float = spec[0]
		var room_name: String = spec[1]
		# The old centerline probe meets the newly solid light before
		# reaching the roof. Test the actual roof clear of the fixture,
		# then confirm the original sightline still meets the light.
		var roof := _cast(level,hub,Vector3(-92,12.5,z),Vector3(-92,20,z))
		var light := _cast(level,hub,Vector3(-97,12.5,z),Vector3(-97,20,z))
		var ground := _cast(level,hub,Vector3(-97,11.5,z),Vector3(-97,10.7,z))
		var glazing := _cast(level,hub,Vector3(-111,13,z),Vector3(-115,13,z))
		_expect(not roof.is_empty() and roof.collider.name==room_name+"RoofBody"
			and absf(hub.to_local(roof.position).y-17.74)<.08,
			room_name+" has the visible physical roof beyond its ceiling light")
		_expect(not light.is_empty() and light.collider.name==room_name+"CeilingLightBody"
			and absf(hub.to_local(light.position).y-17.565)<.03,
			room_name+" has a separately solid fitted ceiling light")
		_expect(not ground.is_empty() and absf(hub.to_local(ground.position).y-11.0)<.08,
			"each occupied room has continuous deck support")
		_expect(not glazing.is_empty() and absf(hub.to_local(glazing.position).x+113.4)<.22,
			"glazed outer edge is solid where visible")

func _walkable_course(level: Node3D,tutorial: Node3D) -> void:
	_expect(_cast(level,tutorial,Vector3(3.5,.75,-5.05),Vector3(3.5,.75,-6.40)).is_empty(),
		"low movement bar leaves room to slide")
	var bar := _cast(level,tutorial,Vector3(3.5,1.32,-5.05),Vector3(3.5,1.32,-6.40))
	_expect(not bar.is_empty() and String(bar.collider.name).contains("Movement drill low bar"),
		"the standing player hits the visible movement bar")
	var course := _cast(level,tutorial,Vector3(3.5,1.35,-3.18),Vector3(3.5,.35,-3.18))
	_expect(not course.is_empty() and String(course.collider.name).contains("Movement drill block"),
		"the movement platform supports the player")
	var cargo := _cast(level,tutorial,Vector3(-2.9,2.0,-3.25),Vector3(-2.9,.8,-3.25))
	var cube := cargo.get("collider") as StaticBody3D
	_expect(is_instance_valid(cube) and String(cube.name).contains("Reinforced cargo cube") and cube.get_child(0).shape is ConvexPolygonShape3D
		and cube.get_child(1).mesh is ArrayMesh,"reached cover has matching beveled mesh/collision")
	var probe := CharacterBody3D.new()
	probe.collision_layer = 0
	probe.collision_mask = 1
	var collider := CollisionShape3D.new()
	var capsule := CapsuleShape3D.new()
	capsule.radius = .34
	capsule.height = 1.82
	collider.shape = capsule
	collider.position.y = .91
	probe.add_child(collider)
	root.add_child(probe)
	var out := KinematicCollision3D.new()
	var approach := Transform3D(tutorial.global_basis,tutorial.to_global(Vector3(3.5,.075,-4.85)))
	var displacement := tutorial.global_basis*Vector3(0,0,-1.48)
	_expect(probe.test_move(approach,displacement,out) and String(out.get_collider().name).contains("Movement drill low bar"),
		"standing character capsule cannot clip through the bar")
	capsule.height = .87
	collider.position.y = .435
	_expect(not probe.test_move(approach,displacement,out),"slide-height character capsule clears the same opening")
	probe.queue_free()

func _target_shapes_and_reset(level: Node3D,hall: Node3D) -> void:
	var target: StaticBody3D = level.targets[1]
	var pos: Vector3 = hall.to_local(target.global_position)
	var front := _cast(level,hall,pos+Vector3.BACK*.55,pos)
	var outside := _cast(level,hall,pos+Vector3(.350,.145,-.20),pos+Vector3(.350,.145,.21))
	var rear := _cast(level,hall,pos+Vector3.FORWARD*.25,pos+Vector3.BACK*.05)
	var stand_pos := Vector3(pos.x,.38,pos.z)
	var stand := _cast(level,hall,stand_pos+Vector3.BACK*.50,stand_pos+Vector3.FORWARD*.50)
	var support := stand.get("collider") as Node
	_expect(front.get("collider")==target and rear.get("collider")==target and outside.is_empty(),
		"target can be hit from both visible faces; clipped outside corner remains clear")
	if not front.is_empty():
		_expect(absf(hall.to_local(front.position).z-pos.z-.222)<.005,"front target button takes contact at its visible depth")
	_expect(is_instance_valid(support) and String(support.name).begins_with("TargetStand"),"the visible target stand has physical support")
	for i in range(12):
		var other: StaticBody3D = level.targets[i]
		var center := other.global_position
		var shot := _world_ray(level,center+hall.global_basis*Vector3.BACK*.55,center)
		_expect(shot.get("collider")==other,"every stationary target is physically hittable")
	# Production no longer has a permanent breakaway in the room. Give the reset APIs a
	# real breakable fixture while keeping the live layout, targeting, and ray casts above.
	_expect(level.barriers.is_empty(),"retired hall breakaway is absent from production")
	level._room_parent = hall
	level._breakaway(Vector3(3.3,2.2,.4),Vector3(0,1.25,5.3))
	var breach: StaticBody3D = level.barriers.back()
	level._room_parent = level
	var actor := Node3D.new()
	actor.position = Vector3(3,.05,-4)
	level.add_child(actor)
	breach.damage_at(100.,breach.global_position)
	target.take_damage(500.)
	await physics_frame
	_expect(breach.broken_cell_count>0 and target.gone,"breach and target take damage independently")
	_expect(_cast(level,hall,pos+Vector3.BACK*.55,pos).is_empty(),"disabled target releases its blocking face")
	_expect(_cast(level,hall,stand_pos+Vector3.BACK*.50,stand_pos+Vector3.FORWARD*.50).get("collider")==support,
		"the same visible stand remains solid after the active face drops")
	level.respawn_targets_and_enemies()
	await physics_frame
	_expect(not target.gone and target.can_lock() and _cast(level,hall,pos+Vector3.BACK*.55,pos).get("collider")==target,
		"respawn restores plate focus and hitbox")
	_expect(breach.broken_cell_count>0 and actor.position==Vector3(3,.05,-4),
		"partial respawn preserves breakage and does not relocate the player")
	level.reset_arena()
	await physics_frame
	_expect(breach.broken_cell_count==0,"full reset repairs breach")
