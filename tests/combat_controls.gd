extends SceneTree

const Arsenal = preload("res://scripts/arsenal.gd")

class Dummy extends StaticBody3D:
	var received: float = 0.0

	func take_damage(amount: float) -> void:
		received += amount
		if received >= 140.0:
			hide()
			for child: Node in get_children():
				if child is CollisionShape3D:
					child.set_deferred("disabled", true)

	func aim_point() -> Vector3:
		return global_position + Vector3.UP * 0.9

var failures: int = 0
var impact: Array[Vector3] = []

func _initialize() -> void:
	call_deferred("_run")

func _expect(condition: bool, message: String) -> void:
	if not condition:
		failures += 1
		printerr("CRACKSHOT COMBAT FAIL: ", message)

func _obstacle(body: StaticBody3D, at: Vector3, size: Vector3, center: Vector3 = Vector3.ZERO) -> StaticBody3D:
	var geometry := BoxShape3D.new()
	geometry.size = size
	var collision := CollisionShape3D.new()
	collision.shape = geometry
	collision.position = center
	body.position = at
	body.add_child(collision)
	root.add_child(body)
	return body

func _robot(at: Vector3) -> Dummy:
	var robot := Dummy.new()
	robot.collision_layer = 2
	_obstacle(robot, at, Vector3(0.92, 1.82, 0.70), Vector3.UP * 0.90)
	robot.add_to_group(&"arena_enemy")
	return robot

func _run() -> void:
	var actor := CharacterBody3D.new()
	var camera := Camera3D.new()
	var arsenal := Arsenal.new()
	root.add_child(actor)
	actor.add_child(camera)
	camera.position = Vector3(0.0, 1.0, 0.0)
	camera.current = true
	root.add_child(arsenal)
	arsenal.setup(actor, camera)
	var far_touch: Dummy = _robot(Vector3(0.0, 0.0, -1.35))
	var behind: Dummy = _robot(Vector3(0.0, 0.0, 1.6))
	var clear: Dummy = _robot(Vector3(1.8, 0.0, -12.0))
	var covered: Dummy = _robot(Vector3(-2.0, 0.0, -8.0))
	var outside: Dummy = _robot(Vector3(17.0, 0.0, -7.0))
	_obstacle(StaticBody3D.new(), Vector3(-1.0, 1.0, -4.0), Vector3(0.8, 2.6, 1.1))
	_obstacle(StaticBody3D.new(), Vector3(0.0, -0.6, -9.0), Vector3(40.0, 1.0, 45.0))
	await physics_frame
	await physics_frame

	_expect(arsenal.magazines.size() == 4, "only four selectable gun magazines")
	arsenal.select_weapon(3)
	_expect(arsenal.get_status()["weapon"] == "Farline Rifle", "rifle lives in fourth slot")
	arsenal.cycle_weapon(1)
	_expect(arsenal.slot == 0, "scroll cycle wraps from rifle to shotgun")
	arsenal.cycle_weapon(-1)
	_expect(arsenal.slot == 3, "reverse cycle wraps from shotgun to rifle")
	_expect(not arsenal.melee_attack(), "enemy outside touch reach does not start a swing")
	_expect(arsenal.get_status()["melee_remaining"] == 0 and far_touch.received == 0.0, "whiff does not play or consume melee")
	far_touch.queue_free()
	var close: Dummy = _robot(Vector3(0.0, 0.0, -0.93))
	var divider := _obstacle(StaticBody3D.new(), Vector3(0.0, 0.9, -0.43), Vector3(1.0, 1.8, 0.08))
	await physics_frame
	await physics_frame
	_expect(not arsenal.melee_attack() and close.received == 0.0, "touch range does not reach through cover")
	divider.queue_free()
	await physics_frame
	await physics_frame
	arsenal.select_weapon(2)
	arsenal.select_weapon(3)
	_expect(arsenal.melee_attack(), "surface inside touch reach works immediately during equip")
	_expect(close.received >= 140.0 and behind.received == 0.0 and covered.received == 0.0, "one strike defeats closest enemy, not behind or through cover")
	_expect(arsenal.slot == 3, "melee does not replace the equipped rifle")
	_expect(not arsenal.melee_attack(), "melee has a short swing recovery")
	await physics_frame
	await physics_frame

	arsenal.select_weapon(2)
	arsenal.tick_timers(0.16)
	_expect(arsenal.activate_super(), "pistol super available")
	arsenal.refresh_pistol_lock()
	var locks: Array[Vector3] = arsenal.get_lock_points()
	_expect(locks.size() == 1 and locks[0].is_equal_approx(clear.aim_point()), "visible off-center enemy acquires a lock, covered and behind enemies do not")
	var rounds: int = arsenal.magazines[2]
	var old_basis: Basis = camera.global_basis
	_expect(arsenal.fire_weapon(), "locked shot fires")
	_expect(clear.received > 0.0 and covered.received == 0.0 and arsenal.magazines[2] == rounds, "lock redirects the shot without spending a normal round")
	_expect(camera.global_basis.is_equal_approx(old_basis), "steering and camera are untouched by lock-on")
	clear.hide()
	arsenal.refresh_pistol_lock()
	_expect(arsenal.get_lock_points().is_empty() and outside.received == 0.0, "covered, offscreen and behind enemies do not lock")
	var remaining: float = arsenal.super_remaining
	arsenal.input_suspended = true
	_expect(not arsenal.fire_weapon() and not arsenal.melee_attack(), "wheel suspension blocks combat")
	arsenal.tick_timers(0.23)
	_expect(is_equal_approx(arsenal.super_remaining, remaining - 0.23), "wheel does not stop the special clock")
	arsenal.input_suspended = false

	var prediction: Dictionary = arsenal.get_grenade_prediction()
	var arc: PackedVector3Array = prediction.get("points", PackedVector3Array())
	_expect(bool(prediction.get("has_impact", false)) and arc.size() > 13, "previews a curved route to a real collision")

	if not arc.is_empty():
		var rise: float = 0.0
		for point: Vector3 in arc:
			rise = maxf(rise, point.y - arc[0].y)
		var run: Vector3 = arc[arc.size() - 1] - arc[0]
		_expect(Vector2(run.x, run.z).length() > 8.0 and rise < 0.2, "level throw travels downrange with a shallow arc")
	_expect(arsenal.begin_grenade_aim(), "hold enters grenade aim")
	_expect(arsenal.get_status()["grenade_aiming"] and arsenal.grenade_remaining == 0.0, "holding only previews, without throwing or spending cooldown")
	arsenal.input_suspended = true
	arsenal.input_suspended = false
	_expect(not arsenal.release_grenade() and arsenal.grenade_remaining == 0.0, "release after weapon wheel cancels throw")
	_expect(arsenal.begin_grenade_aim(), "fresh hold can begin after cancellation")
	arsenal.active = false
	arsenal.active = true
	_expect(not arsenal.release_grenade(), "release after pause cancels throw")

	arsenal.grenade_detonated.connect(func(point: Vector3): impact.append(point))
	_expect(arsenal.begin_grenade_aim() and arsenal.release_grenade(), "fresh hold and release throws exactly one grenade")
	_expect(not arsenal.release_grenade() and arsenal.grenade_remaining > 0.0, "same release cannot launch again")
	for frame: int in range(180):
		arsenal._tick_grenades(1.0 / 60.0)
		if not impact.is_empty():
			break
	_expect(impact.size() == 1, "grenade detonates on the first ballistic collision")
	if not impact.is_empty() and not arc.is_empty():
		_expect(impact[0].is_equal_approx(arc[arc.size() - 1]), "actual grenade impact equals the end of the preview arc")

	if failures == 0:
		print("CRACKSHOT COMBAT PASS: gun slots, melee KO, visible lock, wheel, aim/release guard, exact impact preview")
	quit(0 if failures == 0 else 1)
