extends SceneTree
## godot --headless --path . -s tests/meridian_carrier_hull.gd
const Base := preload("res://scripts/meridian_base.gd")

func _initialize() -> void:
	call_deferred("_run")

func _run() -> void:
	var base := Base.new()
	root.add_child(base)
	base.build(Callable())
	base.add_wing_lift()
	var hull := base.get_node("MeridianCarrierHull") as Node3D
	var skin := hull.get_node("CarrierSkin") as MeshInstance3D
	var bounds := skin.mesh.get_aabb()
	if hull.get_child_count() != 1 or skin.mesh.get_surface_count() != 5 or bounds.size.x < 325 or bounds.size.y < 53.8 or bounds.size.z < 197:
		_fail("expected one batched skin reaching all decks and both wings")
		return
	# Geometry must not render in the lift center nor in the approach lane.
	var probes: Array[Array] = [
		[Vector3(13, 23, -21.95), Vector3.UP, 12.0],
		[Vector3(14.8, 23, -23.8), Vector3.UP, 12.0],
		[Vector3(0, 0.5, 54), Vector3(0, 0.266, -1).normalized(), 34.0],
		[Vector3(16, 13, 21), Vector3(0, 0, -1), 4.0],
	]
	for i in skin.mesh.get_surface_count():
		var verts: PackedVector3Array = skin.mesh.surface_get_arrays(i)[Mesh.ARRAY_VERTEX]
		for j in range(0, verts.size(), 3):
			for p in probes:
				var hit: Variant = Geometry3D.ray_intersects_triangle(p[0], p[1], verts[j], verts[j + 1], verts[j + 2])
				if hit != null and p[0].distance_to(hit) < p[2]:
					_fail("new armor crosses a lift, ramp, or window sightline: %s" % p[0])
					return
	print("CRACKSHOT MERIDIAN CARRIER PASS: shared hull, clear docking lane, glazing and lift clearance")
	quit()

func _fail(details: String) -> void:
	printerr("CRACKSHOT MERIDIAN CARRIER FAIL: ", details)
	quit(1)
