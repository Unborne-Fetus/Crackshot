extends SceneTree

const Guard := preload("res://scripts/enemy.gd")

func _initialize() -> void:
	_run.call_deferred()

func _run() -> void:
	for squad: StringName in [&"tutorial", &"foundry"]:
		var guard := Guard.new()
		guard.set_meta(&"awareness_squad", squad)
		root.add_child(guard)
		guard.set_physics_process(false)
		var display: Node3D = guard._practice_display
		if display == null or display.name != &"GridlineAutomaticDisplay" or display.get_child_count() == 0:
			_fail("%s is missing the approved shared display" % squad)
			return
		for stride: float in [0.0, 0.75, 1.2]:
			for recoil: float in [0.0, 0.5, 1.0]:
				guard.phase += 1.3
				guard.warning = 0.08 if recoil < 1.0 else 0.0
				guard._recoil = recoil
				guard._pose_motion(stride, true, Vector2.RIGHT)
				var left_palm: Vector3 = guard._practice_hands[0].to_global(Vector3(0, -0.019, -0.005))
				var contact := display.to_global(Vector3(-0.049, -0.064, -0.363))
				if left_palm.distance_to(contact) > 0.005:
					_fail("%s support palm misses the display at stride %s, recoil %s" % [squad, stride, recoil])
					return
				var right_palm: Vector3 = guard._practice_hands[1].to_global(Vector3(0, -0.019, -0.005))
				if right_palm.distance_to(display.to_global(Vector3(0.039, -0.103, 0.044))) > 0.005:
					_fail("%s right glove misses the display" % squad)
					return
				var logical_muzzle: Transform3D = guard.cannon.global_transform
				guard._pose_practice_support(stride)
				if not guard.cannon.global_transform.is_equal_approx(logical_muzzle):
					_fail("%s support positioning moved the gameplay origin" % squad)
					return
				var expected_hitbox: Transform3D = guard._finisher_torso.transform * guard._arms[0].transform * Transform3D(Basis.IDENTITY, Vector3(0, -0.109, 0.006))
				if not guard._arm_collisions[0].transform.is_equal_approx(expected_hitbox):
					_fail("%s support positioning moved a gameplay collider" % squad)
					return
		guard.free()
	var other := Guard.new()
	root.add_child(other)
	if other._practice_display != null or not other.carried_carbine.has_node("CarbineReceiver/InertRangeMagazine"):
		_fail("The default dummy should still carry its previous display")
		return
	other.free()
	print("TRAINING MANNEQUIN POSE PASS: shared props, both gloves in contact through motion and unchanged gameplay hitbox")
	quit()

func _fail(message: String) -> void:
	push_error(message)
	quit(1)
