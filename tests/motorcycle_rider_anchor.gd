extends SceneTree
## The mounted camera and headless rider art should agree at fractional
## render frames, especially while steering and looking away from the bike.
const World := preload("res://scripts/open_world.gd")
const Rider := preload("res://scripts/player.gd")
const Bike := preload("res://scripts/motorcycle_presentation.gd")

const MARK := Vector3(11.70,92.72,-5542.75)
const MARK_HEADING := -26.8
const MARK_SPEED := 142.5 * .44704

var faults := 0

func _initialize() -> void:
	_run.call_deferred()

func check(ok: bool, label: String) -> void:
	if not ok:
		faults += 1
		printerr("MOTORCYCLE RIDER ANCHOR FAIL: ", label)

func _flat(v: Vector3) -> Vector2:
	return Vector2(v.x,v.z)

func _check_neck_join(bike: Node3D, player: Node3D) -> void:
	var collar: Vector3 = bike._rider_spine.to_global(Vector3(0,.446,-.025))
	check(not bike._rider_neck.visible,"first-person camera never sees a stretched eye-to-collar tube")
	check(bike._rider_neck.mesh is CylinderMesh and bike._rider_neck.mesh.top_radius>=.06 and bike._rider_neck.mesh.bottom_radius>=.06,
		"neck fabric has a full cross-section rather than point contact")
	check(bike._reflection_neck.visible and bike._reflection_neck.layers==1<<(Rider.LOWER_SUIT.REFLECTION_HEAD_LAYER-1),
		"actual helmet seam connector appears in reflections only")
	var reflected_seat: Vector3 = bike._reflection_helmet.to_global(bike._helmet_neck_local)
	var reflected_axis: Vector3 = (reflected_seat-collar).normalized()
	if reflected_seat.distance_to(collar)>.001:
		check(bike._reflection_neck.to_global(Vector3.UP*.09).distance_to(reflected_seat+reflected_axis*Bike.RIDER_NECK_OVERLAP)<.006,
			"reflected fabric overlaps actual helmet base")
	check(absf(reflected_seat.distance_to(collar)-.045)<.003,"helmet follows the collar with a bounded anatomical seam")
	check(bike._reflection_helmet.global_basis.y.normalized().dot(bike._rider_spine.global_basis.y.normalized())>.999,"helmet attachment axis follows the banked or pitched collar")
	var bottom: Vector3 = bike._reflection_neck.to_global(Vector3.DOWN*.09)
	check(bottom.distance_to(collar-reflected_axis*Bike.RIDER_NECK_OVERLAP)<.006,"reflection fabric overlaps the transformed collar")

func _run() -> void:
	for action: StringName in [&"move_left",&"move_right",&"move_forward",&"move_back",&"jump",&"crouch",&"dash",&"sprint"]:
		if not InputMap.has_action(action):
			InputMap.add_action(action)
	var world := World.new()
	root.add_child(world)
	world.update_view(MARK,false)
	var player := Rider.new()
	root.add_child(player)
	var bike := Bike.new()
	player.add_child(bike)
	bike.set_mirrors_enabled(false)
	player.relocate_player(MARK)
	player.rotation.y = deg_to_rad(MARK_HEADING)
	for i in 5:
		await physics_frame
	player._set_motorcycle_active(true)
	bike.set_mounted(true,false)
	check(is_instance_valid(bike._reflection_helmet) and bike._reflection_helmet.visible,"mounted reflection helmet is present")
	check(not player.camera.get_cull_mask_value(Rider.LOWER_SUIT.REFLECTION_HEAD_LAYER),"primary eye excludes helmet layer")
	bike._mark_bike_visuals(bike._assembly)
	check(bike._reflection_neck.layers==1<<(Rider.LOWER_SUIT.REFLECTION_HEAD_LAYER-1),"recursive visual layer setup preserves the reflection-only neck")
	check(bike._rider_neck.layers==1<<(Bike.BIKE_BODY_LAYER-1),"primary fabric remains on the rider layer")
	player.velocity = -player.global_basis.z * MARK_SPEED
	Input.action_press(&"move_forward")
	var fractional_frames := 0
	var peak_error := 0.0
	var peak_actual_motion := 0.0
	var peak_shell_intrusion := 0.0
	for frame in 72:
		await process_frame
		# Use both steering directions, and free look well away from the yoke.
		var steer_right := frame < 24 or frame >= 48
		Input.action_release(&"move_left" if steer_right else &"move_right")
		Input.action_press(&"move_right" if steer_right else &"move_left")
		player._apply_look_angles(Vector2(.062 if steer_right else -.086, .014 if frame < 38 else -.020))
		player._process(player.get_process_delta_time())
		bike.update_ride(player.get_process_delta_time(),player.motorcycle_speed()/Rider.MOTORCYCLE_SPEED,
			1.0,1.0 if steer_right else -1.0,false)
		# The horizontal root test alone missed an imported shoulder shell
		# reaching the eye on a bank. Check the actual transformed meshes.
		check(not bike._rider_neck.visible,"no camera-anchored neckline can enter first-person view")
		for piece: MeshInstance3D in bike._reflection_helmet.get_children():
			check(piece.layers==1<<(Rider.LOWER_SUIT.REFLECTION_HEAD_LAYER-1),"mounted helmet remains reflection-only")
		_check_neck_join(bike,player)
		peak_shell_intrusion=maxf(peak_shell_intrusion,bike._upper_shell_height()-(player.camera.global_position.y-Bike.RIDER_EYE_CLEARANCE))
		check(bike._upper_shell_height()<=player.camera.global_position.y-Bike.RIDER_EYE_CLEARANCE+.012,"upper shell stays below rendered eye")
		var physics_eye_motion := _flat(player._camera_current_position-player._camera_previous_position).length()
		if physics_eye_motion < .5:
			continue
		var alpha := Engine.get_physics_interpolation_fraction()
		if alpha<.9:
			fractional_frames += 1
		peak_actual_motion = maxf(peak_actual_motion, physics_eye_motion)
		peak_error = maxf(peak_error,_flat(player.camera.global_position-bike.global_position).length())
		var expected_offset: Vector3 = player.global_basis.inverse()*(Vector3(player.camera.global_position.x,
			bike.global_position.y,player.camera.global_position.z)-player.global_position)
		check(_flat(bike.position-expected_offset).length()<.017,"bike horizontal root matches rendered camera rather than a second interpolation")
	Input.action_release(&"move_forward")
	Input.action_release(&"move_left")
	Input.action_release(&"move_right")
	check(fractional_frames>=8 and peak_actual_motion>.8,
		"replay exercised fractional sampling at recorded speed (%d frames, %.3fm per physics tick)"%[fractional_frames,peak_actual_motion])
	check(peak_error<.017,
		"camera and seated-rider root stay together laterally during free look (%.3fm peak error)" % peak_error)
	# Recreate the newer report's banked visual pose without altering
	# controller speed, collider or physics. The visual correction is bounded.
	for pitch: float in [-.30,-.17,0.0,.17,.30]:
		for bank: float in [-.35,-.13,.13,.35]:
			bike._assembly.rotation=Vector3(pitch,0.,bank)
			bike._pose_rider_arms()
			_check_neck_join(bike,player)
			# The synthetic slope extremes exercise the seam separately from
			# the measured camera-clearance envelope at the recorded pitch.
			if is_equal_approx(pitch,-.17):
				check(bike._upper_shell_height()<=player.camera.global_position.y-Bike.RIDER_EYE_CLEARANCE+.012,"banked upper shell clears the camera")
	check(peak_shell_intrusion<=.012,"clearance retained throughout replay")
	await _test_seated_eye(bike,player)
	bike.set_mounted(false,false)
	check(not bike._reflection_helmet.visible and not bike._reflection_neck.is_visible_in_tree(),"dismount hides mounted reflection helmet and neck connector")
	check(bike.position.is_zero_approx() and not bike.visible, "dismount clears its visual offset")
	if faults==0:
		print("CRACKSHOT MOTORCYCLE RIDER ANCHOR PASS: %.3fm peak eye/root displacement" %peak_error)
	quit(int(faults>0))

func _test_seated_eye(bike: Node3D,player: CharacterBody3D) -> void:
	player.set_physics_process(false)
	player.set_process(false)
	player.relocate_player(Vector3(0,4000,0))
	bike.position=Vector3.ZERO
	bike._assembly.rotation=Vector3(.38,0.,-.40)
	player.camera.global_position=player.global_position+Vector3(0,1.7,0)
	bike._pose_rider_arms()
	var collar: Vector3=bike._rider_spine.to_global(Vector3(0,.446,-.025))
	var anatomical_up: Vector3=bike._rider_spine.global_basis.y.normalized()
	var across: Vector3=bike._rider_spine.global_basis.x.normalized()
	var raw: Vector3=collar+anatomical_up*.25+across*.58
	var axes: Basis=player.camera.global_basis
	var physics_body:=player.global_transform
	player.camera.global_position=raw
	check(bike.seat_mounted_view(),"settled control path samples the actual sloping rider")
	var clear_eye: Vector3=player.camera.global_position
	var clear_offset:=clear_eye-collar
	check(clear_offset.length()<.33 and clear_offset.dot(anatomical_up)>.15,
		"sloped rider's rendered eye stays within its head envelope")
	check(player.global_transform.is_equal_approx(physics_body) and player.camera.global_basis.is_equal_approx(axes),
		"seating is render-only and preserves free-look direction")

	var wall := StaticBody3D.new()
	var shape := BoxShape3D.new()
	shape.size=Vector3(.75,.75,.045)
	var collider := CollisionShape3D.new()
	collider.shape=shape
	wall.add_child(collider)
	var limit := raw.lerp(clear_eye,.50)
	wall.transform=Transform3D(Basis.looking_at((clear_eye-raw).normalized()),limit)
	root.add_child(wall)
	player.camera.global_position=raw
	await physics_frame
	await physics_frame
	bike.seat_mounted_view()
	var kept_eye: Vector3=player.camera.global_position
	var ray_dir: Vector3=(clear_eye-raw).normalized()
	check((kept_eye-raw).dot(ray_dir)<(limit-raw).dot(ray_dir)-.04,
		"a close wall keeps the render camera on its original side")
	check(player.global_transform.is_equal_approx(physics_body) and player.camera.global_basis.is_equal_approx(axes),
		"the obstructed case still preserves the physics body and aim")
	_check_neck_join(bike,player)
	wall.queue_free()
