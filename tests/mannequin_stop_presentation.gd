extends SceneTree

const Guard := preload("res://scripts/enemy.gd")
var failures := 0

class StraightPathMannequin extends "res://scripts/enemy.gd":
	func _route_step(_desired: Vector3, _delta: float) -> Vector3:
		return Vector3.RIGHT

class PassiveObserver extends CharacterBody3D:
	var health := 100.0
	var active := true
	var is_crouched := false
	var is_sliding := false
	var is_sprinting := false

func _initialize() -> void:
	call_deferred("_run")

func _check(ok: bool, issue: String) -> void:
	if not ok:
		failures += 1
		printerr("CRACKSHOT MANNEQUIN STOP FAIL: ", issue)

func _solid(at: Vector3, size: Vector3) -> StaticBody3D:
	var body := StaticBody3D.new()
	body.position = at
	var collider := CollisionShape3D.new()
	var box := BoxShape3D.new()
	box.size = size
	collider.shape = box
	body.add_child(collider)
	root.add_child(body)
	return body

func _run() -> void:
	_solid(Vector3(0,-.5,0), Vector3(64,1,64))
	var observer := PassiveObserver.new()
	observer.position = Vector3(0,0,50)
	root.add_child(observer)
	var unit := StraightPathMannequin.new()
	unit.player = observer
	unit.notice_radius = 0.0
	unit.position.y = .05
	root.add_child(unit)
	var hull := unit.collision.transform
	# Cover the worst possible visual frame: one toe is in full swing
	# immediately before a real solid obstruction blocks the next step.
	var raised := 0
	for i in 90:
		await physics_frame
		raised = 0 if unit._knees[0].rotation.x > unit._knees[1].rotation.x else 1
		if unit.is_on_floor() and unit._knees[raised].rotation.x > .68:
			break
	var before := unit._knees[raised].rotation.x
	_check(before > .68 and unit.get_real_velocity().x > 4.2, "the live mannequin approaches with a fully raised knee")
	_solid(unit.global_position + Vector3(.300,1.2,0), Vector3(.100,2.4,6.0))
	var pos := unit.global_position
	await physics_frame
	var approach_speed := absf(unit.get_real_velocity().x)
	_check(unit.is_on_wall() and approach_speed < 3.5, "real solid obstruction brakes the next translated step")

	var first := unit._knees[raised].rotation.x
	_check(first > before * .69 and first <= before, "wall contact carries the existing pose into a single controlled plant")
	var peak := absf(before - first)
	var last := first
	for i in 21:
		await physics_frame
		var knee := unit._knees[raised].rotation.x
		peak = maxf(peak,absf(last-knee))
		_check(knee <= last+.001 and knee >= -.001, "braking lowers the same foot without reversing or taking extra steps")
		last = knee
		_check(unit.global_position.distance_to(pos)<.085 and unit.collision.transform.is_equal_approx(hull), "moving visible legs never pull the capsule through the obstruction")
		_check(unit.aim_point().is_equal_approx(unit.global_position + Vector3.UP*.97), "visual plant does not displace the robot’s logical center")
		var pose := unit._finisher_torso.transform * unit._arms[0].transform * Transform3D(Basis.IDENTITY,Vector3(0,-.109,.006))
		_check(pose.is_equal_approx(unit._arm_collisions[0].transform), "visible leg easing does not change upper hitbox fitting")
	_check(last < .007 and peak < .20, "the knee returns to rest with bounded angular movement")
	print("MANNEQUIN STOP MEASUREMENTS: %.3f → %.3f rad at obstruction, final %.3f rad, peak step %.3f rad; first clipped speed %.3f m/s" % [before,first,last,peak,approach_speed])
	if failures == 0:
		print("CRACKSHOT MANNEQUIN STOP PASS: actual abrupt wall stop, controlled mechanical plant, no second step or logical movement")
	quit(int(failures>0))
