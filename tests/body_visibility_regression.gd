extends RefCounted
## Shared cosmetic body checks for actual gameplay and Windows fixtures.

static func check_torso(player: Node3D,check: Callable) -> void:
	var body: Node3D = player._lower_suit
	var camera: Camera3D = player.camera
	var torso: MeshInstance3D = body._marshal_torso
	check.call(body._body_active and player.is_on_floor(),"on-foot suit is active on the physical floor")
	check.call(camera.is_position_in_frustum(body.to_global(body._chest_pose.origin)),
		"looking down reveals the torso of the live suit")
	check.call(is_instance_valid(torso),"the actual imported armor torso is available, not just an anchor")
	if is_instance_valid(torso):
		var center := torso.to_global(torso.get_aabb().get_center())
		check.call(torso.is_visible_in_tree() and camera.is_position_in_frustum(center),
			"actual imported armor is visible on the steep downward glance")
		check.call((camera.cull_mask & torso.layers)!=0,"the primary camera renders the armor layer")
		check.call(torso.mesh is ArrayMesh,"visible armor comes from the imported contact mesh")
	_check_reflection_garment(body,camera,check)

static func check_slide_pose(body: Node3D,check: Callable) -> void:
	var marshal: Node3D = body._marshal
	check.call(is_instance_valid(marshal),"the actual imported lower-body rig is available")
	if not is_instance_valid(marshal):
		return
	var animator: AnimationPlayer = marshal._animation
	check.call(animator.has_animation("field_pose/slide"),"field rig has its fitted asymmetric slide clip")
	var rig: Skeleton3D
	for node: Node in marshal.find_children("*","MeshInstance3D",true,false):
		var mesh := node as MeshInstance3D
		if mesh.visible and mesh.skin!=null:
			rig = mesh.get_node_or_null(mesh.skeleton) as Skeleton3D
			if is_instance_valid(rig):
				break
	check.call(is_instance_valid(rig),"visible slide mesh uses a live skeleton")
	if not is_instance_valid(rig):
		return
	var left_index := rig.find_bone("foot.L")
	var right_index := rig.find_bone("foot.R")
	check.call(left_index>=0 and right_index>=0,"both imported boots are articulated")
	if left_index<0 or right_index<0:
		return
	var pose_root := body.global_transform
	for frame in 30:
		body.pose(pose_root,Vector3(0,0,-5),0.0,true,true,true,false,1.0/60.0)
	var left := body.to_local(rig.to_global(rig.get_bone_global_pose(left_index).origin))
	var right := body.to_local(rig.to_global(rig.get_bone_global_pose(right_index).origin))
	check.call(animator.current_animation=="field_pose/slide","slide pose selects the fitted local animation")
	_check_reflection_garment(body,null,check)
	check.call(left.z<-.26 and right.z>-.15 and right.y>=.02 and right.z-left.z>.38,
		"imported slide retains the leading boot and tucked heel silhouette")
	for frame in 18:
		body.pose(pose_root,Vector3.ZERO,0.0,true,false,false,false,1.0/60.0)
	check.call(animator.current_animation!="field_pose/slide","idle presentation exits the slide clip")

static func _check_reflection_garment(body: Node3D,camera: Camera3D,check: Callable) -> void:
	var drape: MeshInstance3D = body._reflection_drape
	check.call(is_instance_valid(drape),"the imported reflection garment exists")
	if not is_instance_valid(drape):
		return
	check.call(drape.is_visible_in_tree(),"reflection garment remains visible in the active body pose")
	check.call(drape.transform.is_equal_approx(body._chest_pose),
		"reflection garment follows the current chest pose without a stale transform")
	check.call(drape.mesh is ArrayMesh and drape.mesh.get_meta(&"source_region","")=="drape",
		"reflection garment is the authored cloth region")
	var bounds := drape.get_aabb()
	check.call(bounds.position.is_finite() and bounds.size.is_finite()
		and bounds.size.x>0.0 and bounds.size.y>0.0 and bounds.size.z>0.0,
		"reflection garment has finite, nonempty geometry")
	# Measure the authored garment around both shoulder anchors instead of
	# guessing from the overall silhouette. This is diagnostic, not a
	# claim that a vertex-distance sample proves absence of intersections.
	for side: float in [-1.0,1.0]:
		var shoulder: Vector3 = drape.to_local(body.shoulder_anchor(side))
		var nearest := INF
		var nearby_edge := -INF
		var samples := 0
		for surface in drape.mesh.get_surface_count():
			var vertices: PackedVector3Array = drape.mesh.surface_get_arrays(surface)[Mesh.ARRAY_VERTEX]
			for vertex: Vector3 in vertices:
				nearest=minf(nearest,vertex.distance_to(shoulder))
				if absf(vertex.y-shoulder.y)<=.07 and absf(vertex.z-shoulder.z)<=.09:
					nearby_edge=maxf(nearby_edge,side*vertex.x)
					samples+=1
		check.call(is_finite(nearest),"each shoulder has a measurable imported garment surface")
		print("GARMENT CLEARANCE: side=%s shoulder=%s nearest=%s local_edge=%s samples=%d"%
			[side,shoulder,nearest,nearby_edge,samples])
	if is_instance_valid(camera):
		check.call((camera.cull_mask & drape.layers)==0,
			"reflection-only garment cannot obscure the primary camera")
