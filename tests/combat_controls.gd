extends SceneTree

const Arsenal = preload("res://scripts/arsenal.gd")

const Player = preload("res://scripts/player.gd")

class RecoilPlayer extends Player:
	var kicks: Array[Vector2] = []

	func apply_weapon_recoil(pitch: float, yaw: float) -> void:
		kicks.append(Vector2(pitch, yaw))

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
	var actor := RecoilPlayer.new()
	var arsenal := Arsenal.new()
	root.add_child(actor)
	actor.set_physics_process(false)
	actor.set_process(false)
	var camera: Camera3D = actor.camera
	camera.global_position = Vector3(0.0, 1.0, 0.0)
	camera.current = true
	root.add_child(arsenal)
	arsenal.setup(actor, camera)
	arsenal.set_physics_process(false)
	var far_touch: Dummy = _robot(Vector3(0.0, 0.0, -2.75))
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
	_expect(not arsenal.melee_attack(), "enemy outside extended reach does not start a punch")
	_expect(arsenal.get_status()["melee_remaining"] == 0 and far_touch.received == 0.0, "whiff does not play or consume melee")
	far_touch.queue_free()
	var close: Dummy = _robot(Vector3(0.0, 0.0, -2.25))
	var divider := _obstacle(StaticBody3D.new(), Vector3(0.0, 0.9, -0.43), Vector3(1.0, 1.8, 0.08))
	await physics_frame
	await physics_frame
	_expect(not arsenal.melee_attack() and close.received == 0.0, "punch does not start through cover")
	divider.queue_free()
	await physics_frame
	await physics_frame
	arsenal.select_weapon(2)
	arsenal.select_weapon(3)
	_expect(arsenal.melee_attack(), "punch starts on a visible enemy beyond the old touch reach, during equip")
	arsenal._process(0.01)
	_expect(arsenal.is_melee_active() and arsenal._glove.visible and close.received == 0.0, "windup shows fist but deals no early damage")
	actor.take_damage(12.0)
	_expect(actor.health == 100.0 and not arsenal.fire_weapon(), "windup blocks actual player damage and firing")
	arsenal.tick_timers(0.06)
	arsenal._process(0.01)
	var cocked: Vector3 = arsenal._glove.position
	arsenal.tick_timers(Arsenal.MELEE_IMPACT - 0.06 + 0.001)
	arsenal._process(0.01)
	_expect(arsenal._glove.position.z < cocked.z - 0.15, "punch visibly extends from the windup")
	_expect(close.received >= 140.0 and behind.received == 0.0 and covered.received == 0.0, "impact frame KOs one enemy")
	var applied: float = close.received
	arsenal.tick_timers(0.14)
	actor.take_damage(12.0)
	_expect(is_equal_approx(close.received, applied) and actor.health == 100.0, "strike happens once and recovery animation is protected")
	_expect(arsenal.slot == 3 and not arsenal.melee_attack(), "melee keeps the rifle equipped and cannot chain during recovery")
	arsenal.tick_timers(0.20)
	actor.take_damage(12.0)
	_expect(not arsenal.is_melee_active() and not arsenal._glove.visible and actor.health == 88.0, "taking damage resumes at the end of the animation, before cooldown ends")
	arsenal.tick_timers(0.20)
	var intercepted: Dummy = _robot(Vector3(0.0, 0.0, -1.75))
	await physics_frame
	await physics_frame
	_expect(arsenal.melee_attack(), "next valid target starts a new punch")
	var late_cover := _obstacle(StaticBody3D.new(), Vector3(0.0, 0.9, -0.53), Vector3(1.0, 1.8, 0.08))
	await physics_frame
	await physics_frame
	arsenal.tick_timers(Arsenal.MELEE_IMPACT + 0.001)
	_expect(intercepted.received == 0.0, "punch cannot KO through new cover at impact")
	arsenal.reset_arsenal()
	actor.take_damage(7.0)
	_expect(not arsenal.is_melee_active() and actor.health == 81.0, "reset clears the attack and invulnerability")
	late_cover.queue_free()
	intercepted.queue_free()
	await physics_frame
	await physics_frame

	var second: Dummy = _robot(Vector3(0.1, 0.0, -7.0))
	var screened: Dummy = _robot(Vector3(3.9, 0.0, -9.0))
	await physics_frame
	await physics_frame
	arsenal.select_weapon(2)
	arsenal.tick_timers(0.16)
	_expect(arsenal.activate_super(), "pistol super available")
	arsenal.refresh_pistol_lock()
	var locks: Array[Vector3] = arsenal.get_lock_points()
	_expect(locks.size() == 3 and locks.has(clear.aim_point()) and locks.has(second.aim_point()) and locks.has(screened.aim_point()),
		"every visible enemy acquires a lock; covered, behind, and offscreen enemies do not")
	var rounds: int = arsenal.magazines[2]
	var old_basis: Basis = camera.global_basis
	var kicks_before: int = actor.kicks.size()
	_expect(arsenal.fire_weapon(), "one trigger starts a sequential multi-target burst")
	_expect(second.received == 31.0 and clear.received == 0.0 and arsenal.get_status()["deadlock_active"],
		"burst starts on one locked target using the ordinary per-shot damage")
	_expect(camera.global_basis.is_equal_approx(old_basis), "lock direction never steers the camera")
	var new_cover := _obstacle(StaticBody3D.new(), Vector3(1.95, 1.0, -4.5), Vector3(0.6, 2.0, 0.3))
	await physics_frame
	await physics_frame
	for i: int in range(15):
		arsenal.tick_timers(Arsenal.DEADLOCK_INTERVAL + 0.001)
		await physics_frame
	_expect(clear.received == 155.0 and second.received == 155.0 and not arsenal.get_status()["deadlock_active"],
		"burst continues across targets until both are KO'd, then stops")
	_expect(covered.received == 0.0 and screened.received == 0.0 and outside.received == 0.0 and arsenal.magazines[2] == rounds,
		"newly occluded target is skipped, other invalid targets are untouched, and normal ammo is preserved")
	_expect(actor.kicks.size() - kicks_before == 10 and actor.kicks.back().x > 0.0,
		"each of the ten actual burst shots kicks, with no recoil for skipped targets")
	new_cover.queue_free()
	await physics_frame
	await physics_frame
	_expect(arsenal.fire_weapon() and screened.received == 31.0, "a newly available target needs a fresh trigger")
	var remaining: float = arsenal.super_remaining
	arsenal.input_suspended = true
	_expect(not arsenal.fire_weapon() and not arsenal.melee_attack(), "wheel suspension blocks combat")
	arsenal.tick_timers(0.23)
	arsenal.input_suspended = false
	arsenal.tick_timers(0.23)
	_expect(screened.received == 31.0 and not arsenal.get_status()["deadlock_active"], "opening the wheel cancels a burst rather than resuming it")
	_expect(is_equal_approx(arsenal.super_remaining, remaining - 0.46), "wheel does not stop the special clock")
	_expect(arsenal.fire_weapon() and screened.received == 62.0, "fresh trigger reacquires after wheel")
	arsenal.tick_timers(arsenal.super_remaining + 0.01)
	_expect(screened.received == 62.0 and not arsenal.get_status()["deadlock_active"], "expiry cancels remaining burst shots")
	screened.queue_free()
	second.queue_free()
	clear.queue_free()
	await physics_frame
	await physics_frame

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

	arsenal.reset_arsenal()
	actor.is_sprinting = true
	for non_pistol: int in [0, 1, 3]:
		arsenal.select_weapon(non_pistol)
		arsenal.tick_timers(0.20)
		var magazine: int = arsenal.magazines[non_pistol]
		_expect(not arsenal.request_fire() and not arsenal.fire_weapon() and arsenal.magazines[non_pistol] == magazine,
			"sprinting blocks every non-pistol direct trigger path")
	arsenal._process(0.30)
	_expect(arsenal._sprint_blend > 0.99 and arsenal._view.rotation.y > 0.70, "sprinting folds the equipped long gun across the chest")

	actor.is_sprinting = false
	arsenal.select_weapon(0)
	_expect(not arsenal.request_fire() and arsenal._pending_fire_remaining > 0.0, "standing draw buffers one shot as usual")
	actor.is_sprinting = true
	arsenal.tick_timers(0.14)
	actor.is_sprinting = false
	arsenal.tick_timers(0.14)
	_expect(arsenal.magazines[0] == 6 and arsenal._pending_fire_remaining == 0.0, "starting a sprint cancels a buffered non-pistol shot")
	actor.is_sprinting = true
	arsenal.select_weapon(2)
	arsenal.tick_timers(0.20)
	arsenal._process(0.30)
	_expect(arsenal._sprint_blend == 0.0 and arsenal.fire_weapon() and arsenal.magazines[2] == 11 and actor.is_sprinting,
		"normal pistol stays ready and can fire without breaking sprint")
	_expect(arsenal.activate_super(), "sprint does not hide the on-demand super")
	arsenal._process(0.11)
	_expect(arsenal._super_blend > 0.0 and arsenal._super_blend < 1.0, "activation animates before reaching full form")
	arsenal.tick_timers(0.25)
	_expect(arsenal.fire_weapon() and arsenal.magazines[2] == 11, "pistol super keeps firing while sprinting without normal ammo use")
	var time_across_swap: float = arsenal.super_remaining
	arsenal.select_weapon(0)
	_expect(is_equal_approx(arsenal.super_remaining, time_across_swap) and arsenal.get_status()["weapon"] == "Breakbeam Shotgun" and arsenal.get_status()["super_name"] == "CLOSE COLLAPSE",
		"switching keeps the timer and reports the fitted mode without renaming the gun")
	arsenal.tick_timers(0.20)
	_expect(not arsenal.fire_weapon() and arsenal.magazines[0] == 6, "non-pistol supers also obey the sprint trigger restriction")
	arsenal._process(0.28)
	_expect(arsenal._super_blend == 1.0, "the current chassis visibly finishes converting")
	arsenal.tick_timers(6.1)
	arsenal._process(0.07)
	_expect(arsenal._super_blend > 0.0 and arsenal._super_blend < 1.0, "special expiry animates the revert")
	arsenal._process(0.19)
	_expect(arsenal._super_blend == 0.0 and arsenal.super_remaining == 0.0, "the same gun returns to its standard form")

	if failures == 0:
		print("CRACKSHOT COMBAT PASS: gun slots, melee KO, visible multi-target burst, per-shot recoil, impact preview, sprint fire gating, evolving supers")
	quit(0 if failures == 0 else 1)
