extends SceneTree
const Hub := preload("res://scenes/meridian_twin_keels.tscn")
var failures := 0

func _initialize() -> void:
	call_deferred("_run")

func _check(valid: bool, label: String) -> void:
	if not valid:
		printerr("BRIDGE DECK SEAM FAIL: ", label)
		failures += 1

func _covers_top(mesh: MeshInstance3D, at: Vector2, y: float) -> bool:
	var vertices := mesh.mesh.get_faces()
	for i in range(0, vertices.size(), 3):
		var a: Vector3 = mesh.global_transform * vertices[i]
		var b: Vector3 = mesh.global_transform * vertices[i+1]
		var c: Vector3 = mesh.global_transform * vertices[i+2]
		if absf(a.y-y)>.001 or absf(b.y-y)>.001 or absf(c.y-y)>.001:
			continue
		if Geometry2D.point_is_inside_triangle(at, Vector2(a.x,a.z), Vector2(b.x,b.z), Vector2(c.x,c.z)):
			return true
	return false

func _run() -> void:
	var hub := Hub.instantiate()
	root.add_child(hub)
	await physics_frame
	await physics_frame
	var bridge := hub.get_node("SkybridgeBelowTrack/BridgeDeck") as MeshInstance3D
	var collider := hub.get_node("SkybridgeBelowTrack/BridgeDeckBody").get_child(0) as CollisionShape3D
	var bounds: AABB = bridge.global_transform * bridge.get_aabb()
	var datum: float = hub.DECK_Y
	_check(absf(bounds.end.y-datum)<.001 and absf(bounds.size.y-.92)<.001 and absf(bounds.size.z-8.76)<.001,
		"original visual deck level, depth and aisle width")
	_check((collider.shape as BoxShape3D).size.is_equal_approx(Vector3(132.3,.92,8.76))
		and collider.global_position.is_equal_approx(bridge.global_position), "original exact bridge collider")
	var count := 0
	for side: float in [-1.0,1.0]:
		var keel := hub.get_node(("PortKeel" if side<0 else "StarboardKeel")+"/FlightDeck") as MeshInstance3D
		var edge := side*66.0
		var visual_edge := bounds.position.x if side<0 else bounds.end.x
		_check(absf(visual_edge-edge)<.001, "visual edge meets the keel without extending onto it: "+str(side))
		for z: float in [-4.27,-3.2,-1.2,.07,1.13,3.2,4.27]:
			for offset: float in [-.30,-.149,-.05,-.012,.012,.05,.149,.30]:
				var px := edge+side*offset
				var at := Vector2(px,z)
				var a := _covers_top(bridge,at,datum)
				var b := _covers_top(keel,at,datum)
				if not (a==(offset<0.0) and b==(offset>0.0)):
					printerr("Duplicate or missing top triangle at ", at)
					failures += 1
				var p := Vector3(px,datum,z)
				var hit := root.world_3d.direct_space_state.intersect_ray(
					PhysicsRayQueryParameters3D.create(p+Vector3.UP*.32,p-Vector3.UP*.25))
				_check(not hit.is_empty() and absf((hit.get("position",Vector3.ZERO) as Vector3).y-datum)<.001,
					"existing solid floor remains level across both docks: "+str(p))
				count += 1
	hub.free()
	if failures==0:
		print("CRACKSHOT BRIDGE DECK SEAM PASS: ", count, " top-face ownership and physical footing probes")
	quit(int(failures>0))
