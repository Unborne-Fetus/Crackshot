extends SceneTree

const Enemy = preload("res://scripts/enemy.gd")
var failures := 0

func _initialize() -> void:
	call_deferred("_run")

func _expect(condition: bool, description: String) -> void:
	if not condition:
		failures += 1
		printerr("CRACKSHOT ENEMY FORM FAIL: ", description)

func _run() -> void:
	var dummy := Enemy.new()
	dummy.max_health = 195.0
	root.add_child(dummy)
	var remnant := Enemy.new()
	remnant.exterior_creature = true
	remnant.max_health = 96.0
	remnant.position.x = 4.0
	root.add_child(remnant)
	_expect(dummy.health == 195.0 and remnant.health == 96.0, "both forms retain their authored variant health")
	_expect(dummy._finisher_torso.has_node("MoldedTestHead") and dummy._knees.size() == 2 and dummy._arms.size() == 2,
		"training form has recognizable dummy head and independently articulated limbs")
	_expect(remnant._finisher_torso.has_node("FracturedHood") and remnant._knees.is_empty() and remnant._wisps.size() == 7,
		"outdoor form has a fractured hood, drifting ash, and no mechanical legs")
	_expect(dummy.trace.material_override.albedo_color != remnant.trace.material_override.albedo_color,
		"attack color visually identifies the threat form")
	for foe in [dummy, remnant]:
		_expect(foe.aim_point().is_equal_approx(foe.global_position + Vector3.UP * 0.97)
			and foe.collision.shape.height == dummy.collision.shape.height and foe.can_lock(), "model and special do not change the shared target capsule")
		var initial: Transform3D = foe._finisher_torso.transform
		foe.phase = PI / 2.0
		foe.warning = 0.20
		foe._pose_motion(0.81)
		if foe.exterior_creature:
			_expect(not foe._wisps[0].position.is_equal_approx(foe._wisp_rest[0]), "remnant has drifting animated ash")
		else:
			_expect(foe._knees[1].rotation.x > 0.10 and foe.leg_left.rotation.x > 0.15, "dummy animates knees and hips")
		_expect(not foe._finisher_torso.transform.is_equal_approx(initial), "both forms animate their body")
		foe.begin_finisher(Vector3(0, 0, -2))
		foe.pose_finisher(1.0, 0.6, 0.0)
		foe.take_damage(10000.0)
		foe.pose_finisher(0.0, 0.2, 0.9)
		_expect(foe.visible and not foe.enabled and foe._finisher_torso.position.y < 0.3,
			"finisher keeps each model visible through its defeat animation")
		foe.end_finisher()
		_expect(not foe.visible, "defeated model hides on finisher completion")
		foe.reset_enemy()
		_expect(foe.visible and foe.health == foe.max_health and foe._finisher_torso.transform.is_equal_approx(initial),
			"reset restores health and original pose")
	if failures == 0:
		print("CRACKSHOT ENEMY FORM PASS: articulated facility dummies, hovering remnants, shared target capsule and finishers")
	quit(0 if failures == 0 else 1)
