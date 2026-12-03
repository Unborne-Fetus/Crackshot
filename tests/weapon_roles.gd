extends SceneTree

const Arsenal = preload("res://scripts/arsenal.gd")
const Player = preload("res://scripts/player.gd")
const Guard = preload("res://scripts/enemy.gd")

class SteadyPlayer extends Player:
	func apply_weapon_recoil(_pitch: float, _yaw: float) -> void:
		pass

class PressureDummy extends StaticBody3D:
	var damage: float = 0.0
	var reactions: Array[Vector2] = []

	func take_damage(amount: float) -> void:
		damage += amount

	func apply_shot_pressure(_direction: Vector3, duration: float, impulse: float) -> void:
		reactions.append(Vector2(duration, impulse))

var failures := 0

func _initialize() -> void:
	call_deferred("_run")

func expect(yes: bool, description: String) -> void:
	if not yes:
		failures += 1
		printerr("CRACKSHOT WEAPON ROLES FAIL: ", description)

func _place(body: StaticBody3D, at: Vector3, size: Vector3) -> StaticBody3D:
	var shape := BoxShape3D.new()
	shape.size = size
	var collider := CollisionShape3D.new()
	collider.shape = shape
	body.add_child(collider)
	body.position = at
	root.add_child(body)
	return body

func _target(at: Vector3, width: float = 0.9) -> PressureDummy:
	var target := PressureDummy.new()
	target.collision_layer = 2
	_place(target, at, Vector3(width, 2.5, 0.6))
	target.add_to_group(&"arena_enemy")
	return target

func _settle() -> void:
	for i in 3:
		await physics_frame

func _run() -> void:
	var actor := SteadyPlayer.new()
	root.add_child(actor)
	actor.set_physics_process(false)
	actor.set_process(false)
	actor.camera.global_position = Vector3(0.0, 1.2, 0.0)
	var guns := Arsenal.new()
	root.add_child(guns)
	guns.setup(actor, actor.camera)
	guns.set_physics_process(false)

	var close := _target(Vector3(0, 1.2, -3.0))
	await _settle()
	expect(guns.fire_weapon(), "shotgun fires its ordinary round")
	expect(close.damage >= 140.0 and close.reactions.size() == 1 and close.reactions.front().y > 3.0, "one close hit deals meaningful damage and one push, not eight stacked pushes")
	close.queue_free()
	var flank := _target(Vector3(3.0, 1.2, -4.6))
	var behind_cover := _target(Vector3(-3.0, 1.2, -4.6))
	var obstruction := _place(StaticBody3D.new(), Vector3(-1.5, 1.2, -2.3), Vector3(1.1, 4.0, 0.46))
	var behind := _target(Vector3(0, 1.2, 3.0))
	await _settle()
	guns._physics_process(0.61)
	guns.super_remaining = 0.80
	expect(guns.fire_weapon() and flank.damage >= 55.0 and flank.reactions.size() == 1, "Close Collapse reaches a flank far outside the usual pellet burst")
	expect(behind_cover.damage == 0.0 and behind.damage == 0.0, "shotgun super respects walls and cannot hit behind the player")
	flank.queue_free()
	behind_cover.queue_free()
	obstruction.queue_free()
	behind.queue_free()
	guns.super_remaining = 0.0

	guns.select_weapon(1)
	guns._equip_remaining = 0.0
	var mid := _target(Vector3(0, 1.2, -12.0), 1.4)
	await _settle()
	for hit in 2:
		expect(guns.fire_weapon(), "automatic fires an ordinary round")
		guns._physics_process(0.10)
	expect(mid.reactions.is_empty(), "isolated automatic hits cannot cancel windup")
	expect(guns.fire_weapon() and mid.reactions.size() == 1 and mid.reactions[0].x > 0.36 and mid.reactions[0].y == 0.0, "three successive hits trigger a non-pushing stagger")
	guns._physics_process(0.55)
	mid.reactions.clear()
	for hit in 3:
		expect(guns.fire_weapon(), "slow independent automatic shot")
		guns._physics_process(0.50)
	expect(mid.reactions.is_empty(), "widely spaced hits do not fake suppression")

	guns.select_weapon(2)
	guns._equip_remaining = 0.0
	var prior := mid.damage
	expect(guns.fire_weapon(), "pistol still fires")
	expect(is_equal_approx(mid.damage - prior, 31.0) and mid.reactions.is_empty(), "pistol preserves close aimed damage and adds no hidden suppression")
	var spec: Dictionary = Arsenal.WEAPONS[2]
	expect(spec["capacity"] == 16 and spec["reload"] == 0.63 and spec["interval"] == 0.25 and spec["damage"] == 31.0 and spec["range"] == 32.0 and spec["spread"] == 0.012, "pistol core weapon values exact")
	expect(Arsenal.DEADLOCK_DAMAGE == 180.0 and Arsenal.LOCK_RANGE == 23.0 and Arsenal.DEADLOCK_INTERVAL == 0.22 and Arsenal.SUPER_DURATION == 6.0 and Arsenal.RECOIL_PITCH[2] == 0.023 and Arsenal.RECOIL_YAW[2] == 0.005 and Arsenal.FALL_OFF_START[2] == 12.0 and Arsenal.FALL_OFF_FLOOR[2] == 0.44, "Deadlock and pistol behavior constants exact")
	mid.queue_free()
	var broad := _target(Vector3(0, 1.2, -4.0), 2.0)
	await _settle()
	guns.tick_timers(0.30)
	guns.super_remaining = 1.0
	actor.is_sprinting = true
	guns.refresh_pistol_lock()
	expect(guns.get_status()["sprint_pistol_spread"] and guns.get_lock_points().is_empty(), "sprint bloom is signaled and locks disappear")
	expect(guns.fire_weapon() and is_equal_approx(broad.damage, 31.0), "sprinting during Deadlock still fires the pistol at its ordinary damage")
	actor.is_sprinting = false
	broad.queue_free()
	guns.super_remaining = 0.0

	guns.select_weapon(3)
	guns._equip_remaining = 0.0
	var a := _target(Vector3(0, 1.2, -126.0))
	var b := _target(Vector3(0, 1.2, -145.0))
	var c := _target(Vector3(0, 1.2, -170.0))
	await _settle()
	expect(guns.fire_weapon() and a.damage > 72.0 and b.damage > 45.0 and b.damage < a.damage and c.damage == 0.0, "rifle reaches beyond old cap and hits two lined-up opponents")
	guns._physics_process(0.81)
	guns.super_remaining = 2.0
	var left := guns.magazines[3]
	expect(guns.fire_weapon() and c.damage > 55.0 and guns.magazines[3] == left, "Through Line hits a third opponent and consumes no magazine ammunition")
	guns._physics_process(1.24)
	var wall := _place(StaticBody3D.new(), Vector3(0, 1.2, -135.0), Vector3(10, 10, 2))
	await _settle()
	var before := b.damage
	expect(guns.fire_weapon() and b.damage == before, "even the rifle super cannot pierce ordinary solid cover")
	wall.queue_free()
	for fixture in [a, b, c]:
		fixture.queue_free()
	await _settle()

	# Native guard, actual collision and windup: verifies the role isn't only
	# an effect on a mock damage receiver.
	guns.reset_arsenal()
	var floor := _place(StaticBody3D.new(), Vector3(0, -0.5, -9.0), Vector3(20.0, 1.0, 30.0))
	var guard := Guard.new()
	guard.position = Vector3(0, 0.04, -3.0)
	guard.max_health = 500.0
	guard.active = false
	root.add_child(guard)
	await _settle()
	guard.active = true
	guard.warning = 0.35
	var earlier := guard.global_position.z
	expect(guns.fire_weapon() and guard.warning == 0.0 and guard.health < guard.max_health and guard.health > 0.0, "shotgun firing at a surviving live guard interrupts its real windup")
	for tick in 12:
		await physics_frame
	expect(guard.global_position.z < earlier - 0.19 and guard.warning == 0.0, "guard's capsule moves backward under pressure and does not immediately restart firing")
	guard.active = false
	guard.reset_enemy()
	guard.global_position = Vector3(0, 0.04, -6.5)
	actor.camera.look_at(guard.aim_point())
	guns.select_weapon(1)
	guns._equip_remaining = 0.0
	guns.aiming = true
	await _settle()
	for hit in 2:
		expect(guns.fire_weapon(), "real guard sustains automatic fire")
		guns._physics_process(0.10)
	guard.warning = 0.31
	var fired := guns.fire_weapon()
	expect(fired and guard.warning == 0.0 and guard._pressure_push == Vector3.ZERO, "the third real automatic hit cancels windup without knockback")
	guard.queue_free()
	floor.queue_free()

	if failures == 0:
		print("CRACKSHOT WEAPON ROLES PASS: shotgun shove and super flank arc, automatic windup interruption, rifle penetration, pistol and Deadlock tradeoffs")
	quit(0 if failures == 0 else 1)
