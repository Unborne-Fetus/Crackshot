extends SceneTree

var failures := 0

func _initialize() -> void:
	call_deferred("_run")

func _expect(ok: bool, reason: String) -> void:
	if not ok:
		failures += 1
		printerr("CRACKSHOT DESTRUCTION FAIL: ", reason)

func _cell_hit(wall, point: Vector3) -> Dictionary:
	var ray := PhysicsRayQueryParameters3D.create(point + Vector3.BACK * 0.35, point + Vector3.FORWARD * 0.30, 1)
	return wall.get_world_3d().direct_space_state.intersect_ray(ray)

func _run() -> void:
	var game = load("res://main.tscn").instantiate()
	root.add_child(game)
	await physics_frame
	await physics_frame
	var wall = game.arena.barriers[0]
	var arsenal = game.arsenal
	var point: Vector3 = wall.to_global(wall.cells[17].at)
	var outer: Vector3 = wall.to_global(wall.cells[34].at)
	_expect(wall.cells.size() == 35 and _cell_hit(wall, point).get("collider") == wall, "center cell physically blocks the intact wall")
	arsenal._damage_ray(point + Vector3.BACK * 0.5, Vector3.FORWARD, 0.72, 20.0, 1, Color.WHITE)
	_expect(wall.cells[17].hp < wall.capacity and wall.broken_cell_count == 0, "weak shot chips the actual hit cell without breaking through")
	arsenal._damage_ray(point + Vector3.BACK * 0.5, Vector3.FORWARD, 0.72, 80.0, 1, Color.WHITE)
	wall.damage_at(5000.0, point + Vector3.BACK * 0.1, 0.06)
	_expect(wall.cells[16].hp == wall.capacity and wall.cells[18].hp == wall.capacity, "repeat pellets hitting a just-removed cell do not retarget an intact neighbor")
	await physics_frame
	await physics_frame
	_expect(wall.broken_cell_count == 1 and not wall.gone and _cell_hit(wall, point).is_empty(), "real firing ray opens only one collision cell")
	_expect(_cell_hit(wall, outer).get("collider") == wall and wall.cells[34].hp == wall.capacity, "untouched wall keeps collision and health")
	_expect(game.breached and "1/35 CELLS OUT" in game.score_label.text, "HUD reports the localized damage")
	_expect(wall.debris.get_child_count() == 1 and wall.debris.get_child(0) is RigidBody3D, "one real physical debris fragment")
	var first: RigidBody3D = wall.debris.get_child(0)
	var loft := first.global_position.y
	for frame in 95:
		await physics_frame
	_expect(first.global_position.y < loft - 0.30 and first.global_position.y >= 0.0, "fragment drops and remains near the floor")
	game._respawn_targets()
	_expect(wall.broken_cell_count == 1 and wall.debris.get_child_count() == 1, "target-only respawn preserves holes and fragments")
	game._reset()
	await physics_frame
	await physics_frame
	_expect(wall.broken_cell_count == 0 and wall.debris.get_child_count() == 0 and _cell_hit(wall, point).get("collider") == wall, "full restart seals holes and clears debris")

	var blast_point: Vector3 = wall.global_position + Vector3(0.0, -0.50, 0.34)
	var shield := StaticBody3D.new()
	shield.position = blast_point + Vector3(0.0, 0.44, -0.14)
	var cover := CollisionShape3D.new()
	var box := BoxShape3D.new()
	box.size = Vector3(3.1, 1.8, 0.10)
	cover.shape = box
	shield.add_child(cover)
	root.add_child(shield)
	await physics_frame
	await physics_frame
	arsenal._explode(blast_point)
	_expect(wall.broken_cell_count == 0, "solid scenery shields the wall from the blast")
	shield.queue_free()
	await physics_frame
	await physics_frame
	arsenal._explode(blast_point)
	await physics_frame
	await physics_frame
	_expect(wall.broken_cell_count >= 8 and wall.broken_cell_count < wall.cells.size(), "real grenade opens a wide local area without deleting the entire wall")
	_expect(wall.cells[34].hp == wall.capacity and _cell_hit(wall, outer).get("collider") == wall, "distant upper corner stays intact")
	_expect(wall.debris.get_child_count() == wall.broken_cell_count and wall.debris.get_child_count() <= wall.cells.size(), "fragment count stays bounded by the authored cells")
	var opening_player_width := 0.63
	var capsule := CapsuleShape3D.new()
	capsule.radius = opening_player_width / 2.0
	capsule.height = 0.96
	var shape_query := PhysicsShapeQueryParameters3D.new()
	shape_query.shape = capsule
	shape_query.collision_mask = 1
	shape_query.transform = Transform3D(Basis.IDENTITY, wall.global_position + Vector3.DOWN * 0.36)
	_expect(wall.get_world_3d().direct_space_state.intersect_shape(shape_query).is_empty(), "grenade opening is traversable at crouch/slide height")
	if failures == 0:
		print("CRACKSHOT DESTRUCTION PASS: shot chip/hole, local blast/cover, persistent debris, crouch traversal, reset")
	quit(0 if failures == 0 else 1)
