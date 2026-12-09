extends SceneTree

const Player := preload("res://scripts/player.gd")
const Arsenal := preload("res://scripts/arsenal.gd")

var faults := 0

func _initialize() -> void:
	_run.call_deferred()

func check(ok: bool,label: String) -> void:
	if not ok:
		faults+=1
		printerr("VIEWMODEL SCENERY FAIL: ",label)

func _run() -> void:
	var actor := Player.new()
	root.add_child(actor)
	actor.set_physics_process(false)
	var arsenal := Arsenal.new()
	root.add_child(arsenal)
	arsenal.setup(actor,actor.camera)
	arsenal.set_process(false)
	arsenal.set_physics_process(false)
	arsenal.select_weapon(0)
	await physics_frame
	arsenal.tick_timers(.4)
	for i in 10:
		arsenal._process(.05)
	var eye := actor.camera.global_position
	var forward := -actor.camera.global_basis.z
	var free_tip := arsenal._barrel_end.global_position
	var free_depth := (free_tip-eye).dot(forward)
	check(free_depth>.8 and arsenal._view.scale.is_equal_approx(Vector3.ONE),"free space leaves held rig alone")
	var blocker := StaticBody3D.new()
	blocker.name="GrowthCollision"
	blocker.collision_layer=1
	var collider := CollisionShape3D.new()
	var bounds := BoxShape3D.new()
	bounds.size=Vector3(1.3,1.7,.32)
	collider.shape=bounds
	blocker.add_child(collider)
	root.add_child(blocker)
	blocker.global_position=eye+forward*.82
	await physics_frame
	await physics_frame
	arsenal._process(.016)
	var clipped_tip := arsenal._barrel_end.global_position
	var lateral := (clipped_tip-free_tip).dot(-actor.camera.global_basis.x)
	check(arsenal._view.visible and (clipped_tip-eye).dot(forward)<=.655,
		"held tip fits in front of the scenery without clipping on the first frame")
	check(arsenal._view.rotation.y>.25 and lateral>.24 and arsenal._view.scale.x>=.73,
		"nearby obstruction visibly folds the prop across the chest rather than just shrinking its depth: yaw %.2f, lateral %.2f, scale %.2f"%[arsenal._view.rotation.y,lateral,arsenal._view.scale.x])
	var rig: Dictionary = arsenal._viewmodel_rigs[0]
	var hand: Node3D = rig.offhand
	var sleeve: MeshInstance3D = arsenal._continuous_sleeves[0]
	check(sleeve.is_visible_in_tree() and sleeve.endpoints()[3].distance_to(
		actor.camera.to_local(hand.to_global(Vector3(0,-.016,.058))))<.002,
		"both held model and tracked wrist use the same fitted transform")
	var before: int = arsenal.magazines[0]
	check(arsenal.fire_weapon() and arsenal.magazines[0]==before-1 and actor.camera.global_position.is_equal_approx(eye),
		"cosmetic clearance leaves fire dispatch, ammo and camera origin unchanged")
	blocker.global_position=eye+forward*.11
	await physics_frame
	await physics_frame
	arsenal._process(.016)
	check(not arsenal._view.visible and not sleeve.is_visible_in_tree(),"no prop or sleeve floats through a zero-clearance wall")
	blocker.queue_free()
	await physics_frame
	await physics_frame
	arsenal._process(.016)
	check(arsenal._view.visible and arsenal._view.scale.is_equal_approx(Vector3.ONE) and absf(arsenal._view.rotation.y)<.12,
		"first unobstructed frame restores normal presentation without a stale factor")
	arsenal.select_weapon(3)
	arsenal.tick_timers(.7)
	for i in 45:
		arsenal._process(1.0/60.0)
	var longbreath: Dictionary = arsenal._viewmodel_rigs[3]
	var trim := (longbreath.chassis as Node3D).get_node_or_null("LongbreathDecorativeKeels") as Node3D
	check(is_instance_valid(trim) and trim.is_visible_in_tree(),"decorative Longbreath extension is visible in open space")
	if is_instance_valid(trim):
		var old_reach := (trim.to_global(Vector3(.044,.006,-1.087))-eye).dot(forward)
		var casing := StaticBody3D.new()
		casing.collision_layer=1
		var cap := CollisionShape3D.new()
		var slab := BoxShape3D.new()
		slab.size=Vector3(1.4,1.7,.24)
		cap.shape=slab
		casing.add_child(cap)
		root.add_child(casing)
		casing.global_position=eye+forward*(old_reach-.08)
		await physics_frame
		await physics_frame
		arsenal._process(.016)
		var tip_reach := (trim.to_global(Vector3(.044,.006,-1.087))-eye).dot(forward)
		check(not arsenal._view.visible or tip_reach<old_reach-.19,"decorative extension respects the visual wall clearance")
		casing.queue_free()
	arsenal.queue_free()
	actor.queue_free()
	await process_frame
	if faults==0:
		print("CRACKSHOT VIEWMODEL SCENERY PASS: fitted prop and sleeve, unchanged shot dispatch and clean recovery")
	quit(int(faults>0))
