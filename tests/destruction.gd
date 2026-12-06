extends SceneTree

const PROP = preload("res://scripts/arena_prop.gd")
var failures := 0

func _initialize() -> void:
	call_deferred("_run")

func _expect(ok: bool, reason: String) -> void:
	if not ok:
		failures += 1
		printerr("CRACKSHOT DESTRUCTION FAIL: ", reason)

func _cell_hit(wall, point: Vector3) -> Dictionary:
	var ray := PhysicsRayQueryParameters3D.create(point + wall.global_basis.z * 0.35, point - wall.global_basis.z * 0.30, 1)
	return wall.get_world_3d().direct_space_state.intersect_ray(ray)

func _run() -> void:
	var game = load("res://main.tscn").instantiate()
	root.add_child(game)
	await physics_frame
	await physics_frame
	game.player.global_position = game.arena.hall_room.to_global(Vector3(0,0.08,8))
	game._sync_zone()
	# The current Target Practice layout deliberately has no wall. Install
	# one normal tracked breakaway in the open space to exercise real weapon
	# rays, HUD signaling, material/collision behavior and room resets.
	var wall = PROP.new()
	game.arena.hall_room.add_child(wall)
	wall.position = Vector3(0,.90,4.5)
	wall.setup(Vector3(2.7,1.8,.20),game.arena.mats["slate"],Color("#ffa24c"),true,46.0)
	wall.breach_changed.connect(func(): game.arena.wall_opened.emit())
	game.arena.barriers.append(wall)
	await physics_frame
	await physics_frame
	var arsenal = game.arsenal
	var point: Vector3 = wall.to_global(wall.cells[17].at)
	var outer: Vector3 = wall.to_global(wall.cells[34].at)
	_expect(wall.cells.size() == 35 and _cell_hit(wall, point).get("collider") == wall, "center cell physically blocks the intact wall")
	arsenal._damage_ray(point + wall.global_basis.z * 0.5, -wall.global_basis.z, 0.72, 20.0, 1, Color.WHITE)
	_expect(wall.cells[17].hp < wall.capacity and wall.broken_cell_count == 0, "weak shot chips the actual hit cell without breaking through")
	arsenal._damage_ray(point + wall.global_basis.z * 0.5, -wall.global_basis.z, 0.72, 80.0, 1, Color.WHITE)
	var previous_left: float = wall.cells[16].hp
	var previous_right: float = wall.cells[18].hp
	wall.damage_at(5000.0, point + wall.global_basis.z * 0.1, 0.0, 0)
	_expect(wall.cells[16].hp == previous_left and wall.cells[18].hp == previous_right, "repeat pellets hitting a just-removed cell do not retarget an intact neighbor")
	await physics_frame
	await physics_frame
	_expect(wall.broken_cell_count == 1 and not wall.gone and _cell_hit(wall, point).is_empty(), "real firing ray opens only one collision cell")
	_expect(_cell_hit(wall, outer).get("collider") == wall and wall.cells[34].hp == wall.capacity, "untouched wall keeps collision and health")
	_expect(game.breached and "1/35 CELLS OUT" in game.score_label.text, "HUD reports the localized damage")
	_expect(wall.debris.get_child_count() == 1 and wall.debris.get_child(0) is RigidBody3D, "one real physical debris fragment")
	var edge := Vector2.ZERO
	var diagonal := 0
	var contour: PackedVector2Array = wall.cells[17].contour
	for i in contour.size():
		edge = contour[i] - contour[(i + 1) % contour.size()]
		if absf(edge.x) > 0.035 and absf(edge.y) > 0.035:
			diagonal += 1
	_expect(contour.size() >= 4 and diagonal >= 2 and wall.cells[17].collider.shape is ConvexPolygonShape3D, "visible irregular contours use matching non-box collision")
	var first: RigidBody3D = wall.debris.get_child(0)
	_expect(first.get_child(0).shape is ConvexPolygonShape3D and first.get_child(1).mesh is ArrayMesh, "debris is an actual polygonal shard, not a cube")
	var loft := first.global_position.y
	for frame in 95:
		await physics_frame
	_expect(first.global_position.y < loft - 0.30 and first.global_position.y >= game.arena.hall_room.global_position.y-.04, "fragment drops and remains near the floor")
	game._respawn_targets()
	_expect(wall.broken_cell_count == 1 and wall.debris.get_child_count() == 1, "target-only respawn preserves holes and fragments")
	game._reset()
	await physics_frame
	await physics_frame
	_expect(wall.broken_cell_count == 0 and wall.debris.get_child_count() == 0 and _cell_hit(wall, point).get("collider") == wall, "full restart seals holes and clears debris")

	var full_impact: Vector3 = wall.to_global(Vector3(0, -0.32, 0.11))
	var tier_sizes: Array[int] = []
	for tier in 4:
		arsenal._damage_ray(full_impact + wall.global_basis.z * 0.5, -wall.global_basis.z, 0.72, 30.0, 1, Color.WHITE, -1.0, 1.0, tier)
		tier_sizes.append(wall.broken_cell_count)
		if tier == 3:
			await physics_frame
			await physics_frame
			_expect(_crouch_open(wall), "full shotgun tier makes a usable crouch opening")
		_expect(wall.cells[34].hp == wall.capacity, "each low impact tier preserves the distant upper corner")
		wall.restore()
		await physics_frame
		await physics_frame
	_expect(tier_sizes[0] == 1 and tier_sizes[0] < tier_sizes[1] and tier_sizes[1] < tier_sizes[2] and tier_sizes[2] < tier_sizes[3], "impact footprint grows from pistol to auto to sniper to shotgun: %s" % str(tier_sizes))

	var blast_point: Vector3 = wall.to_global(Vector3(0.0,-0.50,0.34))
	var shield := StaticBody3D.new()
	shield.position = blast_point + wall.global_basis*Vector3(0.0,0.44,-0.14)
	shield.basis = wall.global_basis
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
	_expect(_crouch_open(wall), "grenade opening is traversable at crouch/slide height")
	if failures == 0:
		print("CRACKSHOT DESTRUCTION PASS: irregular contour/hull, four weapon tiers %s, local blast/cover, fall/settle, crouch traversal, reset" % str(tier_sizes))
	quit(0 if failures == 0 else 1)

func _crouch_open(wall) -> bool:
	var opening_player_width := 0.63
	var capsule := CapsuleShape3D.new()
	capsule.radius = opening_player_width / 2.0
	capsule.height = 0.96
	var shape_query := PhysicsShapeQueryParameters3D.new()
	shape_query.shape = capsule
	shape_query.collision_mask = 1
	shape_query.transform = Transform3D(Basis.IDENTITY, wall.global_position + Vector3.DOWN * 0.36)
	return wall.get_world_3d().direct_space_state.intersect_shape(shape_query).is_empty()
