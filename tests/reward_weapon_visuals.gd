extends SceneTree

const Arsenal = preload("res://scripts/arsenal.gd")
const Actor = preload("res://scripts/player.gd")
const Inspect = preload("res://scripts/weapon_inspect.gd")
const Mounts := [&"rocket",&"minigun"]
const LocalBores := [Vector3(0,.052,-.534),Vector3(.047,0,-.263)]

func _initialize() -> void:
	call_deferred("_run")

func _ribbon_occluders(rig: Dictionary, include_hands: bool) -> Array[MeshInstance3D]:
	var meshes: Array[MeshInstance3D] = []
	var model: Node3D = rig.model
	var mount: Node3D = rig.reward_mount
	for part: Node in model.find_children("*","MeshInstance3D",true,false):
		var mesh := part as MeshInstance3D
		if mesh.mesh==null or mesh.layers==0 or not mesh.is_visible_in_tree():
			continue
		if include_hands or mount.is_ancestor_of(mesh):
			meshes.append(mesh)
	return meshes

func _ribbon_open(from: Vector3, to: Vector3, meshes: Array[MeshInstance3D], prepared: Array[PackedVector3Array]) -> bool:
	for i: int in meshes.size():
		var part := meshes[i]
		var local_from := part.to_local(from)
		var local_to := part.to_local(to)
		if not part.get_aabb().intersects_segment(local_from,local_to):
			continue
		var faces := prepared[i]
		for t in range(0,faces.size(),3):
			if Geometry3D.segment_intersects_triangle(local_from,local_to,faces[t],faces[t+1],faces[t+2])!=null:
				return false
	return true

func _check_ribbon_readability(arsenal: Node, camera: Camera3D, rig: Dictionary, cells: MultiMeshInstance3D) -> void:
	var view: Node3D = arsenal._view
	var art: Node3D = arsenal._held_art
	var artist: RefCounted = arsenal._model_artist
	var hold := view.transform
	var held_scale := art.scale
	var hip: Vector3 = arsenal._hip_view_pose()
	var roll: Vector3 = Arsenal.HAND_HELD_ROLL[1]
	art.scale = Vector3(Arsenal.HELD_ART_WIDTH,1.0,1.0)
	var visible_meshes := _ribbon_occluders(rig,true)
	var prepared: Array[PackedVector3Array] = []
	for mesh in visible_meshes:
		prepared.append(mesh.mesh.get_faces())
	var reach: Array[int] = []
	var duration := Inspect.duration(1,false)
	for pose in 5:
		var staged := Transform3D(Basis.from_euler(roll),hip)
		if pose==1:
			staged = Transform3D(Basis.IDENTITY,Vector3(.042,-.163,-.56))
		elif pose>=2:
			var glance := Inspect.sample(1,duration*[.22,.48,.74][pose-2],false)
			staged.origin += glance.origin
			staged.basis *= glance.basis
		view.transform = staged
		var open_centers := 0
		for step in 72:
			artist.update_reward_shell(rig,true,TAU*float(step)/(72.0*.63))
			var center := cells.to_global(cells.get_meta(&"animated_first_cell"))
			var eye := camera.global_position
			var projected := camera.unproject_position(center)
			if not camera.is_position_behind(center) and camera.get_viewport().get_visible_rect().has_point(projected) \
				and _ribbon_open(eye,center,visible_meshes,prepared):
				open_centers += 1
		reach.append(open_centers)
	print("WARDEN COSMETIC RIBBON VIEW: hip/sight/three inspect poses, open of 72 each ",reach)
	assert(reach[0]>=48 and reach[1]>=48 and reach[2]>=48 and reach[3]>=48 and reach[4]>=48,
		"decorative belt is readable at hip, in the sight pose, and through inspection")
	view.transform = hold
	art.scale = held_scale
	artist.update_reward_shell(rig,true,0.0)

func _run() -> void:
	var actor := Actor.new()
	root.add_child(actor)
	actor.set_physics_process(false)
	var arsenal := Arsenal.new()
	root.add_child(arsenal)
	arsenal.setup(actor,actor.camera)
	arsenal.set_physics_process(false)
	arsenal.set_process(false)
	for slot: int in 2:
		arsenal.set_commander_reward(Mounts[slot])
		assert(arsenal.slot==slot)
		var rig: Dictionary = arsenal._viewmodel_rigs[slot]
		var mount: Node3D = rig.reward_mount
		var shell: Node3D = rig.reward_shell
		var stock: Node3D = rig.chassis
		assert(mount.is_visible_in_tree() and not stock.is_visible_in_tree())
		assert(mount.get_parent()==rig.model and shell.get_parent()==mount)
		assert(shell.name==[&"SiegeBore",&"WardenRotor"][slot])
		assert(mount.find_children("*","MeshInstance3D",true,false).size()>=16)
		assert(mount.find_children("*","CollisionObject3D",true,false).is_empty())
		assert(arsenal._barrel_end.global_position.is_equal_approx(shell.to_global(LocalBores[slot])))
		var cells := mount.get_node_or_null("WardenMotorHousing/WardenHolographicPowerChain") as MultiMeshInstance3D
		var origin := Vector3.ZERO
		if slot==1:
			var carry := mount.get_node("WardenMotorHousing/WardenCarryLoop") as Node3D
			assert(carry.is_visible_in_tree() and carry.get_child_count()==4 and carry.position.y>.10)
			assert(cells!=null and cells.is_visible_in_tree() and cells.multimesh.instance_count==12)
			var link := cells.multimesh.mesh as ArrayMesh
			assert(link!=null and link.get_surface_count()==1)
			var colors: PackedColorArray = link.surface_get_arrays(0)[Mesh.ARRAY_COLOR]
			var accent := 0
			var backing := 0
			for tint in colors:
				if tint.g>.65 and tint.b>.65:
					accent += 1
				elif tint.g<.42 and tint.b<.48:
					backing += 1
			assert(accent>0 and backing>accent)
			assert((cells.material_override as StandardMaterial3D).vertex_color_use_as_albedo)
			_check_ribbon_readability(arsenal,actor.camera,rig,cells)
			origin = cells.get_meta(&"animated_first_cell")
		arsenal._model_artist.update_reward_shell(rig,true,PI*.5)
		arsenal._align_reward_muzzle()
		assert(arsenal._barrel_end.global_position.is_equal_approx(shell.to_global(LocalBores[slot])))
		if slot==1:
			assert(absf(shell.rotation.z-PI*.5)<.0001)
			assert(mount.get_node("WardenMotorHousing").rotation.z==0)
			var moved: Vector3 = cells.get_meta(&"animated_first_cell")
			assert(moved.distance_to(origin)>.01 and cells.custom_aabb.has_point(moved))
			if DisplayServer.get_name()!="headless":
				assert(cells.multimesh.get_instance_transform(0).origin.is_equal_approx(moved))
			var envelope := cells.custom_aabb
			assert(envelope.position.z>-.36 and envelope.end.x<-.11,
				"purely visual chain stays out of the rotating front assembly")
		arsenal.set_commander_reward(&"")
		assert(stock.is_visible_in_tree() and not mount.is_visible_in_tree())
	arsenal.free()
	actor.free()
	print("CRACKSHOT REWARD VISUALS PASS: separate mesh mounts; stock hides/restores; both bores track live visual origins")
	quit(0)
