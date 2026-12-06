extends SceneTree
## godot --headless --path . -s tests/meridian_twin_keels.gd
const Hull := preload("res://scripts/meridian_carrier_hull.gd")

func _initialize() -> void:
	call_deferred("_run")

func _run() -> void:
	var hull := Hull.new()
	root.add_child(hull)
	hull.build()
	var skin := (hull.get_node("CarrierSkin") as MeshInstance3D).mesh
	var triangles := PackedVector3Array()
	for i in skin.get_surface_count():
		triangles.append_array(skin.surface_get_arrays(i)[Mesh.ARRAY_VERTEX])
	# Check the visual gap sits between two distinct and symmetric hulls,
	# with both sides ending in real floors (not painted flats or holes).
	for station: float in [-79.0, -65.0, -42.0]:
		if _crosses(triangles, Vector3(0, 12, station), Vector3.DOWN):
			_fail("old outer deck is still drawn across the stern channel")
			return
		for side: float in [-1, 1]:
			if not _crosses(triangles, Vector3(75 * side, 12, station), Vector3.DOWN):
				_fail("a visual keel misses a stern cross section")
				return
	await physics_frame
	await physics_frame
	var gap := PhysicsRayQueryParameters3D.create(Vector3(0, 10, -79), Vector3(0, 3, -79), 1)
	if not hull.get_world_3d().direct_space_state.intersect_ray(gap).is_empty():
		_fail("central air gap has invisible armour")
		return
	for side: float in [-1, 1]:
		var end := Vector3(75.0 * side, 8.50, -79)
		var ray := PhysicsRayQueryParameters3D.create(end + Vector3.UP, end, 1)
		var contact := hull.get_world_3d().direct_space_state.intersect_ray(ray)
		if contact.get("collider") != hull.get_node("CarrierHullCollision"):
			_fail("visible keel deck must carry the player")
			return
	print("CRACKSHOT MERIDIAN TWIN KEELS PASS: separated stern silhouette and two solid keel decks")
	quit()

func _crosses(triangles: PackedVector3Array, origin: Vector3, direction: Vector3) -> bool:
	for i in range(0, triangles.size(), 3):
		if Geometry3D.ray_intersects_triangle(origin, direction, triangles[i], triangles[i + 1], triangles[i + 2]) != null:
			return true
	return false

func _fail(reason: String) -> void:
	printerr("CRACKSHOT MERIDIAN TWIN KEELS FAIL: ", reason)
	quit(1)
