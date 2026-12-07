extends SceneTree

const Enemy := preload("res://scripts/enemy.gd")
const Commander := preload("res://scripts/commander.gd")
var failures := 0

func _initialize() -> void:
	call_deferred("_run")

func _check(ok: bool, subject: String) -> void:
	if not ok:
		failures += 1
		printerr("CRACKSHOT ENEMY SECONDARY MOTION FAIL: ", subject)

func _spawn(exterior: bool, crowd: bool, form: int, boss: bool = false) -> CharacterBody3D:
	var enemy = Commander.new() if boss else Enemy.new()
	enemy.exterior_creature = exterior
	enemy.fortress_crowd = crowd
	enemy.remnant_archetype = form
	root.add_child(enemy)
	return enemy

func _run() -> void:
	for crowd in [false, true]:
		for form in range(Enemy.RemnantSculpt.FORM_COUNT):
			var guard := _spawn(true, crowd, form)
			guard.phase = 0.0
			guard.warning = 0.0
			guard._pose_motion(0.0)
			var rest: float = guard.leg_right.rotation.z
			var muzzle: Transform3D = guard.cannon.global_transform
			var torso: Transform3D = guard._finisher_torso.transform
			var head_hit: Transform3D = guard._head_collision.transform
			guard._pose_secondary_motion(0.85, Vector2(0, -1), 0.94)
			_check(guard.cannon.global_transform.is_equal_approx(muzzle)
				and guard._finisher_torso.transform.is_equal_approx(torso)
				and guard._head_collision.transform.is_equal_approx(head_hit),
				"motion leaves shot origin, core rig and sampled hitbox unchanged")
			guard.warning = 0.07
			guard._pose_motion(0.0)
			var drawn: float = guard.leg_right.rotation.z
			var gathered: Vector3 = guard._wisps[0].position
			guard.warning = 0.0
			guard._recoil = 1.0
			guard._pose_motion(0.0)
			var release: float = guard.leg_right.rotation.z
			_check(rest - drawn > 0.22 and release - rest > 0.31
				and guard._wisps[0].position.distance_to(gathered) > 0.14,
				"windup gathers the silhouette and recovery spreads it on both rig budgets")
			guard._recoil = 0.0
			guard._pose_motion(0.0)
			_check(is_equal_approx(guard.leg_right.rotation.z, rest), "settles back without accumulating rotation")
			guard._pose_motion(0.85)
			_check(guard.leg_right.rotation.z - rest > 0.07, "travel opens mantle without waiting for a tell")
			if not crowd:
				var trail: float = guard._ash_veils[2].rotation.z
				guard.phase = 2.0
				guard._pose_motion(0.85)
				_check(absf(guard._ash_veils[2].rotation.z - trail) > 0.10,
					"full-rig trailing petals change over the travel phase")
			guard.free()
	var dummy := _spawn(false, false, 0)
	dummy.phase = PI / 2.0
	dummy._pose_motion(0.8)
	_check(absf(dummy._knees[1].rotation.x - dummy._knees[0].rotation.x) > 0.56,
		"dummy feet alternate between swinging and planting")
	dummy.phase += PI
	dummy._pose_motion(0.8)
	_check(absf(dummy._knees[0].rotation.x - dummy._knees[1].rotation.x) > 0.56,
		"dummy footstep swaps on opposite phase")
	dummy.free()
	var boss := _spawn(true, false, 1, true)
	var boss_mantle: Vector3 = boss.leg_right.rotation
	boss._recoil = 1.0
	boss._pose_secondary_motion(1.0, Vector2(0, -1), 0.9)
	_check(boss.leg_right.rotation.is_equal_approx(boss_mantle), "commanders keep their own rig poses")
	boss.free()
	if failures == 0:
		print("CRACKSHOT ENEMY SECONDARY MOTION PASS: six remnant forms on both rigs, training gait, unchanged aim and hit proxies, commander excluded")
	quit(1 if failures > 0 else 0)
