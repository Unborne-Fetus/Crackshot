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
	var hull := hub.get_node("StarboardKeel")
	var centre_hit := space.intersect_ray(PhysicsRayQueryParameters3D.create(hub.to_global(eye),hub.to_global(eye+(centre-eye)*2),1))
	var right_hit := space.intersect_ray(PhysicsRayQueryParameters3D.create(hub.to_global(eye),hub.to_global(right),1))
	var valid := not hull.has_node("QuartersRearWall") and not hull.has_node("QuartersRearWallBody")
	# The old display no longer bisects this route. The moved cabinet
	# still has collision where it is actually visible.
	var quarters:Node3D=arena.open_world.base._quarters
	var armory:Vector3=quarters.get_node("Armory").position+Vector3.UP
	var armory_hit:=space.intersect_ray(PhysicsRayQueryParameters3D.create(
		quarters.to_global(armory+Vector3.FORWARD*1.3),quarters.to_global(armory+Vector3.BACK*.4),1))
	valid = valid and centre_hit.is_empty() and armory_hit.get("collider")==quarters._rack
	valid = valid and right_hit.is_empty()
	# The marked new route is still protected by the original curb at ankle height.
	for z: float in [84.5,87.0,91.0]:
		var edge_x := 66.0+(z-78.0)*2.0/3.0
		var curb_hit := space.intersect_ray(PhysicsRayQueryParameters3D.create(
			hub.to_global(Vector3(edge_x+1.5,11.42,z)),hub.to_global(Vector3(edge_x-1.5,11.42,z)),1))
		valid = valid and not curb_hit.is_empty() and String(curb_hit.collider.name).begins_with("RecessedDeckRimBody")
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
	valid = valid and open_count>=2
	var portal_hit := space.intersect_ray(PhysicsRayQueryParameters3D.create(
		hub.to_global(Vector3(91.0,12.6,93.0)),hub.to_global(Vector3(91.0,12.6,98.0)),1))
	valid = valid and portal_hit.is_empty()
	if valid:
		print("CRACKSHOT MERIDIAN QUARTERS REAR WALL PASS: marked short infill removed; low rim and portal retained; armory no longer spans the marked lane")
	else:
		printerr("CRACKSHOT MERIDIAN QUARTERS REAR WALL FAIL: centre=",centre_hit," screen-right=",right_hit," portal=",portal_hit)
	arena.queue_free()
	await process_frame
	quit(0 if valid else 1)
