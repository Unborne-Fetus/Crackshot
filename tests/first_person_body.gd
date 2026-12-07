extends SceneTree
const SleevePreview := preload("res://tests/sleeve_preview_regression.gd")
const BodyRain := preload("res://tests/body_rain_regression.gd")
const BodyVisibility := preload("res://tests/body_visibility_regression.gd")
const PLAYER := preload("res://scripts/player.gd")
const ARSENAL := preload("res://scripts/arsenal.gd")
var failures := 0

func _initialize() -> void:
	call_deferred("_run")

func _check(ok: bool, label: String) -> void:
	if not ok:
		failures += 1
		printerr("CRACKSHOT FIRST PERSON BODY FAIL: ",label)

func _run() -> void:
	SleevePreview.check_preview(root,_check)
	for move: StringName in [&"move_left",&"move_right",&"move_forward",&"move_back",&"jump",&"crouch",&"sprint",&"dash"]:
		if not InputMap.has_action(move):
			InputMap.add_action(move)
	var floor := StaticBody3D.new()
	var zone := CollisionShape3D.new()
	var box := BoxShape3D.new()
	box.size = Vector3(60,1,60)
	zone.shape = box
	zone.position.y = -.5
	floor.add_child(zone)
	root.add_child(floor)
	var player := PLAYER.new()
	root.add_child(player)
	for i in 5:
		await physics_frame
	player._process(.08)
	var body = player._lower_suit
	var mesh: MeshInstance3D = body._rider_mesh
	var skel: Skeleton3D = body._skeleton
	BodyRain.check_finish(body,_check)
	var foot := skel.find_bone("LeftFoot")
	_check(body._body_active and player.is_on_floor() and foot>=0 and skel.find_bone("RightFoot")>=0,
		"grounded player has two animated feet on the same skeleton")
	_check(mesh.skin!=null and mesh.skeleton==mesh.get_path_to(skel),"hand and fallback mesh stays bound to its Skeleton3D")
	var visible_skel := skel
	var visible_foot := foot
	if is_instance_valid(body._marshal):
		var bound := 0
		for node in body._marshal.find_children("*","MeshInstance3D",true,false):
			var imported := node as MeshInstance3D
			if not imported.visible:
				continue
			var rig := imported.get_node_or_null(imported.skeleton) as Skeleton3D
			if rig!=null and imported.skin!=null:
				bound+=1
				visible_skel=rig
		_check(bound>0,"visible imported Marshal mesh is skinned")
		visible_foot=-1
		for i in visible_skel.get_bone_count():
			var name := String(visible_skel.get_bone_name(i)).to_lower().replace(".","").replace("_","")
			if name.ends_with("footl"):
				visible_foot=i
				break
		_check(visible_foot>=0,"imported lower body has an articulated left foot")
		if visible_foot<0:
			player.free()
			quit(1)
			return
	_check(player.get_child_count()>2 and body.find_children("*","CollisionShape3D",true,false).is_empty(),"presentation adds no collision shape")
	_check(not player.camera.is_position_in_frustum(body.to_global(body._chest_pose.origin)),"body does not block level center view")
	player._apply_look_angles(Vector2(0,deg_to_rad(84)))
	BodyVisibility.check_torso(player,_check)
	_check(player.camera.is_position_in_frustum(body.to_global(body._chest_pose.origin))
		and player.camera.is_position_in_frustum(visible_skel.to_global(visible_skel.get_bone_global_pose(visible_foot).origin)),
		"looking down reveals both boot and torso, not only floating arms")
	var guns := ARSENAL.new()
	root.add_child(guns)
	guns.setup(player,player.camera)
	guns.set_process(false)
	guns.set_physics_process(false)
	guns._process(.04)
	for side in [-1,1]:
		var sleeve: MeshInstance3D = guns._continuous_sleeves[0 if side<0 else 1]
		_check(sleeve.visible and sleeve._shoulder.distance_to(player.camera.to_local(player.first_person_shoulder(side)))<.012,
			"lowering the view connects sleeve %s to the visible chest"%side)
	_check(mesh.skin.get_bind_count()==skel.get_bone_count() and skel.get_bone_count()>24
		and body._supplement.size()>0,"the same skin includes weapon, climb and utility hand poses")
	_check_sarape_sweep(player,guns)
	var active_parts:=0
	for record: Dictionary in body._supplement:
		var control: MeshInstance3D = record.node
		_check(control.layers==0,"animation template cannot draw a detached piece")
		if record.shown:
			active_parts+=1
			var joint := body.to_global(skel.get_bone_global_pose(record.bone).origin) as Vector3
			_check(joint.distance_to(control.global_position)<.003,"retargeted glove stays at its authored contact")
	_check(active_parts>=10,"both visible hands are animated")
	var blend_vertices:=0
	var vertex_count:=0
	for surface in mesh.mesh.get_surface_count():
		var buffer: Array=mesh.mesh.surface_get_arrays(surface)
		var weights: PackedFloat32Array=buffer[Mesh.ARRAY_WEIGHTS]
		var vertices: PackedVector3Array=buffer[Mesh.ARRAY_VERTEX]
		vertex_count+=vertices.size()
		_check(weights.size()==vertices.size()*4,"every mesh vertex has weights")
		for i in vertices.size():
			var sum := weights[i*4]+weights[i*4+1]+weights[i*4+2]+weights[i*4+3]
			if absf(sum-1.0)>.001:
				_check(false,"weights must be normalized")
				break
			if weights[i*4+1]>.01:
				blend_vertices+=1
	_check(blend_vertices>30,"ribcage, elbows and knees use shared weights")
	print("PLAYER RIG METRICS: ",skel.get_bone_count()," bones, ",vertex_count," vertices, ",mesh.mesh.get_surface_count()," material surfaces, ",blend_vertices," blended vertices")
	# v128 report: looking straight up could expose the near-plane cut
	# through the rear of the sleeve. The visible arm stays forward of it.
	player._apply_look_angles(Vector2(0,player._pitch-deg_to_rad(85.5)))
	guns._process(.04)
	var safe_depth := -player.camera.near-.065
	for sleeve in guns._continuous_sleeves:
		var centers: PackedVector3Array = sleeve.endpoints()
		_check(centers[0].z<=safe_depth and centers[1].z<=safe_depth and centers[2].z<=safe_depth,
			"steep upward view keeps the fitted sleeve outside the near clipping plane")
	player._apply_look_angles(Vector2(0,player._pitch+deg_to_rad(84.0)))
	var before := player.position
	var low := INF
	var high := -INF
	Input.action_press(&"move_forward")
	for i in 40:
		await physics_frame
		player._process(.016)
		# Measure the displayed foot in its skeleton's coordinates, so the
		# player's translation cannot masquerade as a walking animation.
		var lift := visible_skel.get_bone_global_pose(visible_foot).origin.y
		low = minf(low,lift)
		high = maxf(high,lift)
	Input.action_release(&"move_forward")
	_check(player.position.distance_to(before)>2.0 and high-low>.035,
		"moving player drives visible lift from actual traveled gait")
	var stand_y: float = body._pelvis_pose.origin.y
	Input.action_press(&"crouch")
	for i in 16:
		await physics_frame
		player._process(.016)
	Input.action_release(&"crouch")
	_check(player.is_crouched and body._pelvis_pose.origin.y<stand_y-.24,"crouching lowers and folds the suit")
	player.relocate_player(Vector3(0,.03,4))
	for i in 3:
		await physics_frame
	Input.action_press(&"move_forward")
	Input.action_press(&"sprint")
	for i in 28:
		await physics_frame
	Input.action_press(&"crouch")
	var slide_frames := 0
	var min_stagger := INF
	for i in 28:
		await physics_frame
		player._process(.016)
		if not player.is_sliding or i<13:
			continue
		slide_frames += 1
		var left: Vector3 = body.to_local(visible_skel.to_global(visible_skel.get_bone_global_pose(visible_foot).origin))
		var right_name := "RightFoot" if visible_skel==skel else "foot.R"
		var right_bone := visible_skel.find_bone(right_name)
		_check(right_bone>=0,"sliding uses the displayed right boot")
		if right_bone>=0:
			var right: Vector3 = body.to_local(visible_skel.to_global(visible_skel.get_bone_global_pose(right_bone).origin))
			min_stagger=minf(min_stagger,right.z-left.z)
			_check(left.z<-.26 and right.z>-.15 and right.y>=.02,
				"slide shows only one leading boot; the other heel stays tucked under the body")
	_check(slide_frames>=12 and min_stagger>.38,"steady slide retains the one-leg-out silhouette")
	Input.action_release(&"crouch")
	Input.action_release(&"sprint")
	Input.action_release(&"move_forward")
	for i in 12:
		await physics_frame
		player._process(.016)
	_check(not player.is_sliding,"normal control still ends the slide")
	BodyVisibility.check_slide_pose(body,_check)
	if is_instance_valid(body._marshal):
		var animator: AnimationPlayer = body._marshal._animation
		_check(animator.has_animation("field_pose/slide") and animator.current_animation!="field_pose/slide",
			"the fitted clip is local to the field rig and ends on slide release")
	player._set_motorcycle_active(true)
	player._process(.016)
	_check(not body._body_active,"bike does not show a second on-foot body")
	player._set_motorcycle_active(false)
	player.set_finisher_locked(true)
	player._process(.016)
	_check(not body._body_active,"cinematic pose does not duplicate on-foot legs")
	player.set_finisher_locked(false)
	player.relocate_player(Vector3(15,.03,3))
	player._process(.016)
	_check(body._body_active and body.global_position.distance_to(player.global_position)<.05,
		"relocation snaps visual feet without leaving a ghost at the old location")
	guns.queue_free()
	player.queue_free()
	await process_frame
	if failures==0:
		print("CRACKSHOT FIRST PERSON BODY PASS: visible skinned body, animated joints and hands, real gait, crouch and clean transitions")
	quit(int(failures>0))


func _check_sarape_sweep(player: Node3D, guns: Node3D) -> void:
	var body: Node3D = player._lower_suit
	var cloth: MeshInstance3D = body._reflection_drape
	_check(is_instance_valid(cloth) and body._marshal_arms.size()==4,
		"sarape sweep uses the actual imported garment and arm parts")
	if not is_instance_valid(cloth) or body._marshal_arms.size()!=4:
		return
	var old_pitch: float = player._pitch
	var old_active: bool = guns.active
	guns.active = true
	for mode: String in ["standing","crouch","climb","aim"]:
		player.is_crouched = mode=="crouch"
		player.is_wall_climbing = mode=="climb"
		guns.aiming = mode=="aim"
		for degrees: float in [-86.0,-60.0,-30.0,0.0,30.0,45.0,60.0,75.0,86.0]:
			player._apply_look_angles(Vector2(0,player._pitch+deg_to_rad(degrees)))
			player._process(.08)
			for frame in 10:
				guns._process(.016)
			var cloth_visible := cloth.is_visible_in_tree()
			_check(cloth_visible==(mode!="climb"),
				"the sarape stays visible outside the authored climb concealment")
			for side in 2:
				var upper: MeshInstance3D = body._marshal_arms[side*2]
				var lower: MeshInstance3D = body._marshal_arms[side*2+1]
				var sleeve: MeshInstance3D = guns._continuous_sleeves[side]
				var label := "%s, %d degrees, arm %d"%[mode,degrees,side]
				_check(upper.visible==sleeve.visible and lower.visible==sleeve.visible,
					"arm segment visibility follows the authored hand: "+label)
				if not upper.visible:
					continue
				var points: PackedVector3Array = sleeve.endpoints()
				_check(upper.to_global(Vector3.UP).distance_to(lower.global_position)<.002
					and lower.to_global(Vector3.UP).distance_to(player.camera.to_global(points[-1]))<.002,
					"elbow and wrist contacts remain connected: "+label)
				# Below this view angle the arm can pass through the
				# off-screen torso. Check the actual cloth once it enters view.
				if cloth_visible and degrees>=45.0:
					_check(not _cloth_crosses_arm(cloth,upper) and not _cloth_crosses_arm(cloth,lower),
						"arm no longer crosses the sarape outside the shoulder seam: "+label)
	player.is_wall_climbing = false
	player.is_crouched = false
	guns.aiming = false
	guns.active = old_active
	player._apply_look_angles(Vector2(0,player._pitch-old_pitch))
	player._process(.08)
	guns._process(.04)

func _face_bounds(a: Vector3,b: Vector3,c: Vector3) -> AABB:
	return AABB(a,Vector3.ZERO).expand(b).expand(c).grow(.00001)

func _cloth_crosses_arm(cloth: MeshInstance3D, arm: MeshInstance3D) -> bool:
	var local := cloth.global_transform.affine_inverse()*arm.global_transform
	var arm_faces := arm.mesh.get_faces()
	var arm_bounds := local*arm.mesh.get_aabb()
	var cloth_faces := cloth.mesh.get_faces()
	var nearby := PackedInt32Array()
	var boxes: Array[AABB] = []
	for i in range(0,cloth_faces.size(),3):
		var bounds := _face_bounds(cloth_faces[i],cloth_faces[i+1],cloth_faces[i+2])
		if arm_bounds.intersects(bounds):
			nearby.append(i)
			boxes.append(bounds)
	for i in range(0,arm_faces.size(),3):
		# Y=0 is the attachment at the torso/elbow. Ignore contact
		# limited to the first quarter, not clipping down the plate.
		if maxf(maxf(arm_faces[i].y,arm_faces[i+1].y),arm_faces[i+2].y)<=.25:
			continue
		var a := local*arm_faces[i]
		var b := local*arm_faces[i+1]
		var c := local*arm_faces[i+2]
		var bounds := _face_bounds(a,b,c)
		for j in nearby.size():
			if not bounds.intersects(boxes[j]):
				continue
			var k := nearby[j]
			var u := cloth_faces[k]
			var v := cloth_faces[k+1]
			var w := cloth_faces[k+2]
			if Geometry3D.segment_intersects_triangle(a,b,u,v,w)!=null \
				or Geometry3D.segment_intersects_triangle(b,c,u,v,w)!=null \
				or Geometry3D.segment_intersects_triangle(c,a,u,v,w)!=null \
				or Geometry3D.segment_intersects_triangle(u,v,a,b,c)!=null \
				or Geometry3D.segment_intersects_triangle(v,w,a,b,c)!=null \
				or Geometry3D.segment_intersects_triangle(w,u,a,b,c)!=null:
				return true
	return false
