extends SceneTree

var failures: int = 0

func _initialize() -> void:
	call_deferred("_run")

func _expect(ok: bool, text: String) -> void:
	if not ok:
		failures += 1
		printerr("CRACKSHOT VISUAL ARENA FAIL: ", text)

func _cast(arena: Node3D, a: Vector3, b: Vector3) -> Dictionary:
	var ray := PhysicsRayQueryParameters3D.create(a, b, 1)
	return arena.get_world_3d().direct_space_state.intersect_ray(ray)

func _run() -> void:
	var level = load("res://scripts/arena.gd").new()
	root.add_child(level)
	level.build()
	_expect(level.target_count == 12 and level.targets.size() == 12, "all 12 authored targets built")
	_expect(get_nodes_in_group("crackshot_target").size() == 12, "all practice plates opt into target focus")
	_expect(level.targets[8].global_position.distance_to(level.spawn_point) > 50.0, "expanded precision lane extends 50 m from spawn")
	var batches := 0
	var placed := 0
	for child in level.get_children():
		if child is MultiMeshInstance3D:
			batches += 1
			placed += child.multimesh.instance_count
	_expect(batches > 8 and batches <= 20 and placed > 300, "static articulated hall dressing batched for web")
	for name: String in ["floor", "concrete", "rail"]:
		var surf := level.mats.get(name) as StandardMaterial3D
		_expect(is_instance_valid(surf) and is_instance_valid(surf.albedo_texture) and surf.normal_enabled and is_instance_valid(surf.normal_texture), "original color/normal textures loaded: " + name)
	var actor := Node3D.new()
	actor.position = Vector3(3.0, 0.05, -4.0)
	level.add_child(actor)
	await physics_frame
	var roof := _cast(level, Vector3(0, 2, 8), Vector3(0, 15, 8))
	_expect(not roof.is_empty() and is_equal_approx(roof.get("position", Vector3.ZERO).y, 12.8), "main roof is a physical boundary at 12.8 m")
	_expect(_cast(level, Vector3(0, 2.0, 8.0), Vector3(0, 7.5, 8.0)).is_empty(), "free vertical lane for double jump")
	var slide_low := _cast(level, Vector3(6.55, 0.8, 2.10), Vector3(6.55, 0.8, 0.2))
	var slide_high := _cast(level, Vector3(6.55, 1.32, 2.10), Vector3(6.55, 1.32, 0.2))
	_expect(slide_low.is_empty() and not slide_high.is_empty(), "separate low slide gate keeps clearance")
	_expect(not _cast(level, Vector3(19.0, 1.0, -46.0), Vector3(19.0, -1.0, -46.0)).is_empty(), "long-range extension has a real floor")
	var wall = level.barriers[0]
	wall.blast_break()
	level.targets[0].take_damage(500.0)
	level.enemy.take_damage(500.0)
	await physics_frame
	_expect(wall.gone and level.targets[0].gone and not level.enemy.enabled, "breach, target and robot react independently")
	level.respawn_targets_and_enemies()
	await physics_frame
	_expect(not level.targets[0].gone and level.targets[0].can_lock() and level.enemy.enabled and level.enemy.can_lock(), "respawn restores plate and robot hitboxes/focus eligibility")
	_expect(wall.gone and actor.position == Vector3(3.0, 0.05, -4.0), "partial respawn leaves breach and player position untouched")
	level.reset_arena()
	await physics_frame
	_expect(not wall.gone, "full reset still repairs the breach")
	if failures == 0:
		print("CRACKSHOT VISUAL ARENA PASS: high physical roof, low slide lane, expanded precision bank, batched original art and isolated respawn")
	quit(0 if failures == 0 else 1)
