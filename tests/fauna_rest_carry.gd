extends SceneTree

const Fauna := preload("res://scripts/basin_fauna_actor.gd")
var failures := 0

func _initialize() -> void:
	call_deferred("_run")

func _check(ok: bool, label: String) -> void:
	if not ok:
		failures += 1
		printerr("CRACKSHOT FAUNA REST CARRY FAIL: ", label)

func _run() -> void:
	for slope: float in [0.0, 0.30]:
		await _grade(slope)
	if failures == 0:
		print("CRACKSHOT FAUNA REST CARRY PASS: actual resolved travel carries into terrain-tangent rig settle; body, collider, and hold remain unchanged")
	quit(int(failures > 0))

func _grade(slope: float) -> void:
	var floor_body := StaticBody3D.new()
	floor_body.rotation.z = slope
	var bed := CollisionShape3D.new()
	var box := BoxShape3D.new()
	box.size = Vector3(32, .4, 32)
	bed.shape = box
	bed.position.y = -.2
	floor_body.add_child(bed)
	root.add_child(floor_body)
	var rows: Array[Dictionary] = []
	for i in 3:
		var actor := Fauna.new()
		actor.configure(Fauna.GLINTWEAVER, Vector3(0, .65, 0), null)
		root.add_child(actor)
		# Same configured home means the same authored gait phase; move the
		# fixtures apart after setup so their colliders never touch.
		actor.position.z = float(i) * 4.0
		actor._roam_at = 999.0
		actor._roam_target = actor.position
		rows.append({"actor": actor})
	for i in 48:
		await physics_frame
	for i in rows.size():
		var actor: CharacterBody3D = rows[i].actor
		actor.set_physics_process(false)
		actor.set_process(false)
		for frame in 30:
			actor._update_rig(1./60., 4.8)
		actor.velocity = Vector3((float(i) - 1.0) * 4.8, -.35, 0)
		actor.move_and_slide()
		_check(actor.is_on_floor() and actor.get_floor_normal().dot(floor_body.basis.y) > .99, "fixture uses actual terrain footing")
		_check(actor.get_real_velocity().dot(floor_body.basis.x) * (float(i) - 1.0) > 4.0 if i != 1 else absf(actor.get_real_velocity().x) < .01, "resolved drift matches the test direction")
		rows[i]["root"] = actor.transform
		rows[i]["rig"] = actor._rig.transform
		actor.take_damage(actor.max_health + 1.0)
		actor._defeat_tween.pause()
		_check(actor._rig.transform.is_equal_approx(rows[i].rig), "no snap upon starting the settle")
		_check(actor.velocity == Vector3.ZERO and actor.collision_layer == 0 and actor.collision_mask == 0, "body and collision stop immediately")
	var coast: Array[float] = []
	var end: Array[float] = []
	var worst_step := 0.0
	for entry in rows:
		var actor: CharacterBody3D = entry.actor
		var start: Transform3D = entry.rig
		var prev := start.origin
		var normal := actor.global_basis.inverse() * floor_body.basis.y
		var samples: Array = actor._defeat_support_points()
		var floor_height := actor.global_position.dot(floor_body.basis.y)
		var entry_depth: float = actor._defeat_support_depth(samples,normal) + floor_height
		for i in 26:
			actor._defeat_tween.custom_step(1./62.)
			var pos: Vector3 = actor._rig.position
			worst_step = maxf(worst_step, pos.distance_to(prev))
			prev = pos
			if i in [4, 10, 17, 25]:
				var depth: float = actor._defeat_support_depth(samples,normal) + floor_height
				_check(depth > minf(-.06,entry_depth-.025), "grounded weight catch cannot push the recorded mesh extremities through the slope")
			if i == 4:
				coast.append((pos - start.origin).dot(actor.global_basis.inverse() * floor_body.basis.x))
		end.append((prev - start.origin).dot(actor.global_basis.inverse() * floor_body.basis.x))
		_check(actor.visible and actor.transform.is_equal_approx(entry.root), "rig settle leaves the body fixed and begins the usual visible hold")
		actor._defeat_tween.custom_step(.83)
		_check(actor.visible, "settled body holds beyond the old .80-second deadline")
		actor._defeat_tween.custom_step(Fauna.DOWNED_VISUAL_HOLD_SECONDS-.75)
		_check(not actor.visible, "hide at the new visual lifecycle boundary")
		actor.queue_free()
	_check(coast[1] - coast[0] > .060 and coast[2] - coast[1] > .060, "opposite drift yields opposite early weight carry before the standard leg fold")
	_check(end[1] - end[0] > .095 and end[2] - end[1] > .095 and worst_step < .065, "separate non-jolting rests retain their directional offset")
	print("FAUNA REST CARRY %.0f°: first 81ms %s m, terminal %s m, max single frame %.4f m" % [rad_to_deg(slope), str(coast), str(end), worst_step])
	floor_body.queue_free()
	await physics_frame
