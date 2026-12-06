extends SceneTree
const World = preload("res://scripts/open_world.gd")
const Player = preload("res://scripts/player.gd")
var failures := 0

func _initialize() -> void:
	call_deferred("_run")

func expect(result: bool, label: String) -> void:
	if not result:
		failures += 1
		printerr("BASIN BOUNDARY FAIL: ",label)

func _run() -> void:
	for key: StringName in [&"move_left",&"move_right",&"move_forward",&"move_back",&"sprint",&"crouch",&"jump",&"dash"]:
		if not InputMap.has_action(key):
			InputMap.add_action(key)
	var world := World.new()
	# Historical marked coordinates refer to the original core layout.
	world.expansion_mode=0
	root.add_child(world)
	await _verify_north_apron(world)
	_verify_outer_apron(world,Vector2i(World.CELLS-1,34),"EastCliffApron",Vector3.RIGHT)
	_verify_outer_apron(world,Vector2i(32,World.CELLS-1),"SouthCliffApron",Vector3.FORWARD)
	# The later western void report is well south of the local ocean.
	var marked := world._cell(world._map(Vector3(-5088.35,.3,-6158.59)))
	_verify_outer_apron(world,marked,"WestCliffApron",Vector3.LEFT)
	_verify_outer_apron(world,marked+Vector2i(0,1),"WestCliffApron",Vector3.LEFT)
	_verify_west_join(world,marked)
	_verify_outer_apron(world,world._cell(Vector2(-World.HALF+.1,505.0)),"WestCliffApron",Vector3.LEFT)
	var edge := World.NORTH-World.SIDE_METERS
	var at := Vector3(-1384.06,0,edge+1.15)
	world.update_view(at,false)
	at.y = world._rendered_height(world._map(at))+.035
	var rider := Player.new()
	rider.position = at
	root.add_child(rider)
	for frame in 21:
		await physics_frame
	var ground := rider.global_position.y
	Input.action_press(&"move_forward")
	for frame in 18:
		await physics_frame
	var touching := rider.global_position.z
	Input.action_press(&"jump")
	var highest := ground
	var climbed := false
	for frame in 95:
		await physics_frame
		highest = maxf(highest,rider.global_position.y)
		climbed = climbed or rider.is_wall_climbing
	Input.action_release(&"jump")
	Input.action_release(&"move_forward")
	expect(absf(touching-edge)<1.1 and rider.global_position.z>edge+.50,"the invisible world limit still blocks horizontal movement")
	expect(not climbed and highest-ground<2.15,"the invisible limit cannot be climbed (rise %.2f m)"%[highest-ground])
	if failures==0:
		print("CRACKSHOT BASIN BOUNDARY PASS: the marked map edge blocks movement without becoming a climbable wall")
	quit(0 if failures==0 else 1)

func _verify_north_apron(world: World) -> void:
	var feet := Vector3(758.29,15.59,-192.04)
	var key := world._cell(world._map(feet))
	var next := key+Vector2i.RIGHT
	world._ensure_chunk(key)
	world._ensure_chunk(next)
	var source := world.chunks[key].get_node("Terrain") as MeshInstance3D
	var apron := world.chunks[key].get_node_or_null("NorthCliffApron") as MeshInstance3D
	var adjacent := world.chunks[next].get_node_or_null("NorthCliffApron") as MeshInstance3D
	expect(is_instance_valid(apron) and is_instance_valid(adjacent),"marked north view loads contiguous cliff geometry")
	if not is_instance_valid(apron) or not is_instance_valid(adjacent):
		return
	var base := source.mesh.surface_get_arrays(0)
	var mesh := apron.mesh.surface_get_arrays(0)
	var neighbor := adjacent.mesh.surface_get_arrays(0)
	var origin: PackedVector3Array = base[Mesh.ARRAY_VERTEX]
	var cliff: PackedVector3Array = mesh[Mesh.ARRAY_VERTEX]
	var side_edge: PackedVector3Array = neighbor[Mesh.ARRAY_VERTEX]
	var stride := World.SUBDIVISIONS+1
	var weld := true
	for i in stride:
		weld = weld and cliff[i].is_equal_approx(origin[i])
		weld = weld and cliff[stride+i].z>0.0 and cliff[stride+i].y<origin[i].y-12.0
		weld = weld and mesh[Mesh.ARRAY_NORMAL][i].dot(base[Mesh.ARRAY_NORMAL][i])>.9999
		weld = weld and mesh[Mesh.ARRAY_COLOR][i].is_equal_approx(base[Mesh.ARRAY_COLOR][i])
	for row in 5:
		weld = weld and apron.to_global(cliff[row*stride+stride-1]).distance_to(adjacent.to_global(side_edge[row*stride]))<.002
	expect(weld,"all north rim points weld to terrain and adjacent cliffs before an immediate drop")
	expect(apron.mesh.get_surface_count()==1 and mesh[Mesh.ARRAY_INDEX].size()==128*3 and apron.get_child_count()==0,
		"single lightweight mesh and no apron collider")
	await physics_frame
	await physics_frame
	var sample := Vector3(feet.x,0.0,World.NORTH+15.0)
	var ray := PhysicsRayQueryParameters3D.create(sample+Vector3.UP*60.0,sample-Vector3.UP*65.0,1)
	expect(not world.contains_position(sample) and world.get_world_3d().direct_space_state.intersect_ray(ray).is_empty(),
		"outside cliff has no support and does not expand the playable world")

func _verify_outer_apron(world: World,key: Vector2i,label: String,outward: Vector3) -> void:
	world._ensure_chunk(key)
	var source := world.chunks[key].get_node("Terrain") as MeshInstance3D
	var apron := world.chunks[key].get_node_or_null(label) as MeshInstance3D
	expect(is_instance_valid(apron),label+" is present")
	if not is_instance_valid(apron):
		return
	var source_arrays := source.mesh.surface_get_arrays(0)
	var original: PackedVector3Array = source_arrays[Mesh.ARRAY_VERTEX]
	var arrays := apron.mesh.surface_get_arrays(0)
	var vertices: PackedVector3Array = arrays[Mesh.ARRAY_VERTEX]
	var stride := World.SUBDIVISIONS+1
	var welded := true
	var normal_match := true
	var color_match := true
	var reach_match := true
	for i in stride:
		var index := World.SUBDIVISIONS*stride+i
		if outward==Vector3.RIGHT:
			index=i*stride+World.SUBDIVISIONS
		elif outward==Vector3.LEFT:
			index=i*stride
		welded=welded and original[index].is_equal_approx(vertices[i])
		# Mesh storage may quantize a re-encoded unit normal. Use the
		# north apron check's angular tolerance, not component identity.
		normal_match=normal_match and arrays[Mesh.ARRAY_NORMAL][i].dot(source_arrays[Mesh.ARRAY_NORMAL][index])>.9999
		color_match=color_match and arrays[Mesh.ARRAY_COLOR][i].is_equal_approx(source_arrays[Mesh.ARRAY_COLOR][index])
		reach_match=reach_match and (vertices[stride*5+i]-vertices[i]).dot(outward)>1000.0
	expect(welded,label+" welds to exact rim vertices")
	expect(normal_match,label+" retains rim normal direction")
	expect(color_match,label+" retains rim color")
	expect(reach_match,label+" extends more than 1000 m")
	expect(apron.get_child_count()==0 and arrays[Mesh.ARRAY_INDEX].size()==World.SUBDIVISIONS*5*6,
		label+" has the expected mesh budget and no collision")

	# Godot's visible front faces use clockwise winding. Reject a strip
	# which has the right vertices but disappears when viewed from above.
	var indices: PackedInt32Array = arrays[Mesh.ARRAY_INDEX]
	var front_faces := true
	for i in range(0,indices.size(),3):
		var a := vertices[indices[i]]
		var b := vertices[indices[i+1]]
		var c := vertices[indices[i+2]]
		front_faces=front_faces and (b-a).cross(c-a).y<0.0
	expect(front_faces,label+" has visible upward-facing triangles")

func _verify_west_join(world: World,key: Vector2i) -> void:
	var a := world.chunks[key].get_node_or_null("WestCliffApron") as MeshInstance3D
	var b := world.chunks[key+Vector2i.DOWN].get_node_or_null("WestCliffApron") as MeshInstance3D
	if not is_instance_valid(a) or not is_instance_valid(b):
		expect(false,"both marked western tiles have scenery")
		return
	var av: PackedVector3Array = a.mesh.surface_get_arrays(0)[Mesh.ARRAY_VERTEX]
	var bv: PackedVector3Array = b.mesh.surface_get_arrays(0)[Mesh.ARRAY_VERTEX]
	var stride := World.SUBDIVISIONS+1
	for row in 6:
		expect(a.to_global(av[row*stride+stride-1]).distance_to(b.to_global(bv[row*stride]))<.003,
			"western apron row %d joins its adjacent tile" % row)
