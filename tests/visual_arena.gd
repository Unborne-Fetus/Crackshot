extends SceneTree

var failures: int = 0

func _initialize() -> void:
	call_deferred("_run")

func _expect(ok: bool, text: String) -> void:
	if not ok:
		failures += 1
		printerr("CRACKSHOT VISUAL ARENA FAIL: ", text)

func _cast(arena: Node3D, a: Vector3, b: Vector3) -> Dictionary:
	var hall = arena.get(&"hall_room")
	var ray := PhysicsRayQueryParameters3D.create(hall.to_global(a),hall.to_global(b),1)
	return arena.get_world_3d().direct_space_state.intersect_ray(ray)

func _run() -> void:
	var level = load("res://scripts/arena.gd").new()
	root.add_child(level)
	level.build()
	var interior: Sky = level._atmosphere.sky
	level.set_outdoor_view(true)
	var outside: Sky = level._atmosphere.sky
	_expect(is_instance_valid(outside) and outside != interior and outside.sky_material is ShaderMaterial and level._atmosphere.fog_enabled, "outdoors switches to the authored extra-planetary sky and haze")
	level.set_outdoor_view(false)
	_expect(level._atmosphere.sky == interior and not level._atmosphere.fog_enabled, "facility lighting restores on return")
	_expect(level.target_count == 15 and level.targets.size() == 15, "all 12 authored targets and 3 moving targets built")
	_expect(get_nodes_in_group("crackshot_target").size() == 17, "all practice plates opt into target focus")
	_expect(level.enemy_count == 10 and get_nodes_in_group("arena_enemy").size() == 20, "five stealth dummies join the separate existing training populations")
	for bot in level.enemies:
		_expect(level.zone_at(bot.global_position) == level.RangeId.ROBOTS and not bot.active, "Pressure Hall has no robots and off-zone robot AI stays inactive")
	_expect(level.targets[8].global_position.distance_to(level.hall_room.to_global(Vector3(0,0.08,8))) > 50.0, "expanded precision lane extends 50 m from spawn")
	var batches := 0
	var placed := 0
	var guide_batches := 0
	const GUIDE_BATCHES := [&"Shell_floor_guide_lip", &"Shell_floor_guide_amber", &"Shell_floor_guide_cyan"]
	for child in level.get_children():
		if child is MultiMeshInstance3D:
			if child.name in GUIDE_BATCHES:
				guide_batches += 1
			else:
				batches += 1
				placed += child.multimesh.instance_count
	_expect(batches > 8 and batches <= 20 and placed > 300, "static articulated hall dressing stays within its Web batch budget")
	_expect(guide_batches == GUIDE_BATCHES.size() and batches + guide_batches <= 23, "recessed steel, amber and cyan floor guides use one explicitly budgeted batch each")
	for name: String in ["floor", "concrete", "rail"]:
		var surf := level.mats.get(name) as ShaderMaterial
		_expect(is_instance_valid(surf) and is_instance_valid(surf.get_shader_parameter(&"surface_atlas") as Texture2D)
			and is_instance_valid(surf.get_shader_parameter(&"detail_normal") as Texture2D),
			"original color/normal textures retained under shared shader: " + name)
	var clearance_sign: Label3D
	for child in level.hall_room.get_children():
		if child is Label3D and "LOW CLEARANCE" in child.text:
			clearance_sign = child
			break
	_expect(is_instance_valid(clearance_sign), "clearance sign exists")
	if is_instance_valid(clearance_sign):
		await _check_sign_fade(clearance_sign)
	var actor := Node3D.new()
	actor.position = Vector3(3.0, 0.05, -4.0)
	level.add_child(actor)
	await physics_frame
	var roof := _cast(level, Vector3(0, 2, 8), Vector3(0, 15, 8))
	_expect(not roof.is_empty() and is_equal_approx(level.hall_room.to_local(roof.get("position", Vector3.ZERO)).y, 12.8), "main roof is a physical boundary at 12.8 m")
	_expect(_cast(level, Vector3(0, 2.0, 8.0), Vector3(0, 7.5, 8.0)).is_empty(), "free vertical lane for double jump")
	var slide_low := _cast(level, Vector3(6.55, 0.8, 2.10), Vector3(6.55, 0.8, 0.2))
	var slide_high := _cast(level, Vector3(6.55, 1.32, 2.10), Vector3(6.55, 1.32, 0.2))
	_expect(slide_low.is_empty() and not slide_high.is_empty(), "separate low slide gate keeps clearance")
	_expect(not _cast(level, Vector3(19.0, 1.0, -46.0), Vector3(19.0, -1.0, -46.0)).is_empty(), "long-range extension has a real floor")
	await _check_reachable_colliders(level)
	var wall = level.barriers[0]
	wall.damage_at(100.0, wall.global_position)
	level.targets[0].take_damage(500.0)
	await physics_frame
	_expect(wall.broken_cell_count > 0 and level.targets[0].gone, "breach and target react independently")
	var lowered := _cast(level, Vector3(-4.35, 1.16, -0.60), Vector3(-4.35, 1.16, 0.65))
	var down_stand := _cast(level, Vector3(-4.35, 0.48, -0.60), Vector3(-4.35, 0.48, 0.65))
	_expect(lowered.is_empty() and _hit_name(down_stand).begins_with("TargetStand"), "downing a plate removes its face collision but leaves its visible stand solid")
	level.respawn_targets_and_enemies()
	await physics_frame
	_expect(not level.targets[0].gone and level.targets[0].can_lock(), "respawn restores plate hitboxes/focus eligibility")
	_expect(wall.broken_cell_count > 0 and actor.position == Vector3(3.0, 0.05, -4.0), "partial respawn leaves breach and player position untouched")
	level.reset_arena()
	await physics_frame
	_expect(wall.broken_cell_count == 0, "full reset still repairs the breach")
	if failures == 0:
		print("CRACKSHOT VISUAL ARENA PASS: high physical roof, low slide lane, expanded precision bank, batched original art, isolated respawn, world sign proximity fade, and fitted prop collisions")
	quit(0 if failures == 0 else 1)

func _check_sign_fade(sign: Label3D) -> void:
	var camera := Camera3D.new()
	root.add_child(camera)
	camera.make_current()
	camera.global_position = sign.global_position + Vector3.BACK * 8.0
	await process_frame
	await process_frame
	_expect(sign.visible and not sign.double_sided and is_equal_approx(sign.modulate.a, 1.0) and is_equal_approx(sign.outline_modulate.a, 1.0), "clearance text stays readable from the approach side without a mirrored backside")
	camera.global_position = sign.global_position + Vector3.BACK * 2.80
	await process_frame
	await process_frame
	_expect(sign.visible and sign.modulate.a > 0.1 and sign.modulate.a < 0.9 and is_equal_approx(sign.modulate.a, sign.outline_modulate.a), "clearance sign fades smoothly, including its outline")
	camera.global_position = sign.global_position + Vector3.BACK * 0.5
	await process_frame
	await process_frame
	_expect(not sign.visible and is_zero_approx(sign.modulate.a), "nearby clearance text makes way for the view")
	camera.global_position = sign.global_position + Vector3.BACK * 8.0
	await process_frame
	await process_frame
	_expect(sign.visible and is_equal_approx(sign.modulate.a, 1.0), "clearance text reappears after moving away or respawning")
	camera.queue_free()
	await process_frame

func _hit_name(hit: Dictionary) -> String:
	var collider := hit.get("collider") as Node
	return String(collider.name) if is_instance_valid(collider) else ""

func _check_reachable_colliders(level: Node3D) -> void:
	var plate := _cast(level, Vector3(-2.79, 1.15, -2.0), Vector3(-2.79, 1.15, -0.50))
	_expect(plate.get("collider") == level.targets[1], "round target disk blocks approach from the back")
	var target_origin: Vector3 = level.hall_room.to_local(level.targets[1].global_position)
	var ghost_side := _cast(level, target_origin + Vector3(0.369, 0.0, 0.11), target_origin + Vector3(0.369, 0.0, 0.24))
	var octagon_corner := _cast(level, target_origin + Vector3(0.350, 0.145, -0.20), target_origin + Vector3(0.350, 0.145, 0.21))
	var center_button := _cast(level, target_origin + Vector3(0.0, 0.0, 0.4), target_origin)
	_expect(ghost_side.is_empty() and octagon_corner.is_empty(), "air next to raised rings and outside the octagonal rim no longer blocks shots")
	_expect(center_button.get("collider") == level.targets[1] and absf(level.hall_room.to_local(center_button.get("position", Vector3.ZERO)).z - target_origin.z - 0.222) < 0.005, "frontmost target button takes a shot at its visible depth")
	var bench_pad := _cast(level, Vector3(-17, 1.0, 9.64), Vector3(-17, 0.44, 9.64))
	_expect(_hit_name(bench_pad).contains("Bench seat pad"), "raised bench seat, not buried furniture geometry, stops a descending object")
	var lid := _cast(level, Vector3(-3.7, 1.5, 0.45), Vector3(-3.7, 0.55, 0.45))
	_expect(_hit_name(lid).contains("Cargo cube lid"), "container top collision follows its visible metal lid")
	var case_front := _cast(level,Vector3(-4.18,0.28,-1.0),Vector3(-4.18,0.28,0.45))
	var case_corner := _cast(level,Vector3(-4.299,0.04,-0.149),Vector3(-4.299,0.64,-0.149))
	var case_node := case_front.get("collider") as StaticBody3D
	_expect(is_instance_valid(case_node) and case_node.name.begins_with("Reinforced cargo cube")
		and case_node.get_child(0).shape is ConvexPolygonShape3D and case_node.get_child(1).mesh is ArrayMesh,
		"cargo cover uses physically fitted beveled geometry instead of a box")
	_expect(case_corner.is_empty(),"air at a clipped cargo corner stays clear of collision")

	var stand := _cast(level, Vector3(-4.35, 0.48, -0.60), Vector3(-4.35, 0.48, 0.65))
	_expect(_hit_name(stand).begins_with("TargetStand"), "visible target stand has collision below the disk")
	var near_console := _cast(level, Vector3(-3.7, 0.40, 1.5), Vector3(-3.7, 0.40, 0.7))
	_expect(_hit_name(near_console).contains("Cargo console face"), "cargo/control console face is solid")
	var far_console := _cast(level, Vector3(17.13, 0.47, -36.9), Vector3(17.13, 0.47, -38.1))
	_expect(_hit_name(far_console).contains("Far target control console"), "maintenance console beneath the exposed target is still solid")
	for at: Vector3 in [Vector3(-10.38,1.95,-43.70),Vector3(-8.32,1.95,-43.70),Vector3(14.52,1.95,-37.75),Vector3(17.27,1.95,-37.75)]:
		var clear := _cast(level,at-Vector3.BACK*.09,at+Vector3.BACK*.09)
		_expect(clear.is_empty(),"clear air beside and through the removed far target backboard at "+str(at))
	for n: int in [8,9,10,11]:
		var target: Vector3 = level.hall_room.to_local(level.targets[n].global_position)
		var shot := _cast(level,target+Vector3.BACK*1.0,target-Vector3.BACK*.45)
		_expect(shot.get("collider")==level.targets[n],"each exposed plate still reacts at its original location")
	var endpoint := _cast(level, Vector3(0, 0.95, -49.6), Vector3(0, 0.95, -52.2))
	_expect(_hit_name(endpoint).contains("Foundry safety shutter"), "end shutter blocks at the visible face, not the shell behind it")
	var seam := _cast(level, Vector3(22.1, 0.8, -50.4), Vector3(24.1, 0.8, -53.0))
	_expect(not seam.is_empty(), "side shell joins end wall without a gap")
	var probe := CharacterBody3D.new()
	probe.collision_layer = 0
	probe.collision_mask = 1
	var collider := CollisionShape3D.new()
	var capsule := CapsuleShape3D.new()
	capsule.radius = 0.34
	capsule.height = 1.82
	collider.shape = capsule
	collider.position.y = 0.91
	probe.add_child(collider)
	root.add_child(probe)
	await physics_frame
	var result := KinematicCollision3D.new()
	var near_ground := Transform3D(Basis.IDENTITY,level.hall_room.to_global(Vector3(-2.79,0.015,-2.35)))
	_expect(probe.test_move(near_ground, level.hall_room.global_basis*Vector3(0,0,1.34),result) and String(result.get_collider().name).contains("TargetStand"), "actual character capsule cannot walk through the near target stand")
	var near_air := Transform3D(Basis.IDENTITY,level.hall_room.to_global(Vector3(-2.79,0.95,-2.35)))
	_expect(probe.test_move(near_air, level.hall_room.global_basis*Vector3(0,0,1.34),result) and result.get_collider() == level.targets[1], "actual character capsule cannot jump through the near disk")
	var end_start := Transform3D(Basis.IDENTITY,level.hall_room.to_global(Vector3(0,0.015,-49.6)))
	_expect(probe.test_move(end_start, level.hall_room.global_basis*Vector3(0,0,-2.7),result) and String(result.get_collider().name).contains("Foundry safety shutter"), "actual character capsule is stopped at the end shutter")
	probe.queue_free()
