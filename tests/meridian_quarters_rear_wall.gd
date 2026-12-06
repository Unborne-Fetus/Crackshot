extends SceneTree
const Arena := preload("res://scripts/arena.gd")

func _initialize() -> void:
	call_deferred("_run")

func _run() -> void:
	var arena := Arena.new()
	root.add_child(arena)
	arena.build()
	arena.set_ai_active(false)
	await physics_frame
	await physics_frame
	var hub: Node3D = arena.open_world.base._new_hub
	var space := hub.get_world_3d().direct_space_state
	var eye := Vector3(72.19,12.6165,81.8076)
	var centre := Vector3(76.6804,12.6165,87.0098)
	var right := Vector3(72.39,12.6165,96.0)
	var wall := hub.get_node_or_null("StarboardKeel/QuartersRearWall") as MeshInstance3D
	var body := hub.get_node_or_null("StarboardKeel/QuartersRearWallBody") as StaticBody3D
	var centre_hit := space.intersect_ray(PhysicsRayQueryParameters3D.create(hub.to_global(eye),hub.to_global(eye+(centre-eye)*2),1))
	var right_hit := space.intersect_ray(PhysicsRayQueryParameters3D.create(hub.to_global(eye),hub.to_global(right),1))
	var valid := wall!=null and body!=null and wall.global_transform.is_equal_approx(body.global_transform)
	valid = valid and centre_hit.has("collider") and centre_hit["collider"].name=="QuartersCollision"
	valid = valid and right_hit.get("collider") == body and not right_hit.is_empty()
	if not right_hit.is_empty():
		var point: Vector3 = hub.to_local(right_hit["position"])
		valid = valid and point.z>84.5 and point.z<93.0
	if wall!=null:
		var panel_size := (wall.mesh as BoxMesh).size
		valid = valid and is_equal_approx(panel_size.x,Vector2(8.5*2.0/3.0,8.5).length())
		valid = valid and is_equal_approx(wall.position.y+panel_size.y*.5,14.3)
	for z: float in [83.0,94.5]:
		var edge_x := 66.0+(z-78.0)*2.0/3.0
		var side_hit := space.intersect_ray(PhysicsRayQueryParameters3D.create(
			hub.to_global(Vector3(edge_x+1.0,13.5,z)),hub.to_global(Vector3(edge_x-1.0,13.5,z)),1))
		valid = valid and side_hit.get("collider")!=body
	# A normal standing capsule fits in the walking strip beside the panel.
	var capsule := CapsuleShape3D.new()
	capsule.radius=.35
	capsule.height=1.7
	var probe := PhysicsShapeQueryParameters3D.new()
	probe.shape=capsule
	probe.collision_mask=1
	var open_count := 0
	for z: float in [85.2,86.0,88.0,91.0,92.3]:
		var edge_x := 66.0+(z-78.0)*2.0/3.0
		probe.transform=Transform3D(Basis.IDENTITY,hub.to_global(Vector3(edge_x+1.6,11.90,z)))
		var found := space.intersect_shape(probe)
		if found.is_empty():
			open_count+=1
		for hit in found:
			valid = valid and hit.get("collider")!=body
	valid = valid and open_count>=2
	var portal_hit := space.intersect_ray(PhysicsRayQueryParameters3D.create(
		hub.to_global(Vector3(91.0,12.6,93.0)),hub.to_global(Vector3(91.0,12.6,98.0)),1))
	valid = valid and portal_hit.is_empty()
	if valid:
		print("CRACKSHOT MERIDIAN QUARTERS REAR WALL PASS: marked gap backed, armory and portal unchanged")
	else:
		printerr("CRACKSHOT MERIDIAN QUARTERS REAR WALL FAIL: centre=",centre_hit," screen-right=",right_hit," portal=",portal_hit)
	arena.queue_free()
	await process_frame
	quit(0 if valid else 1)
