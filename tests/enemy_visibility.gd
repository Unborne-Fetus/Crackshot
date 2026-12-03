extends SceneTree

const ENEMY = preload("res://scripts/enemy.gd")
var failed := 0

class Target extends CharacterBody3D:
	var active := true
	var is_crouched := false
	var hits := 0

	func take_damage(_damage: float) -> void:
		hits += 1

func _initialize() -> void:
	call_deferred("_run")

func _fixture(at: Vector3, size: Vector3) -> AnimatableBody3D:
	var body := AnimatableBody3D.new()
	body.sync_to_physics = false
	var collider := CollisionShape3D.new()
	var box := BoxShape3D.new()
	box.size = size
	collider.shape = box
	body.add_child(collider)
	body.position = at
	root.add_child(body)
	return body

func _expect(yes: bool, description: String) -> void:
	if not yes:
		failed += 1
	print("PASS " if yes else "FAIL ", description)

func _ticks(count: int) -> void:
	for i in count:
		await physics_frame

func _run() -> void:
	_fixture(Vector3(0, -0.5, 0), Vector3(80, 1, 80))
	var shutter := _fixture(Vector3(0, 1.6, 0), Vector3(16, 3.2, 0.5))
	var target := Target.new()
	var collider := CollisionShape3D.new()
	var capsule := CapsuleShape3D.new()
	capsule.radius = 0.34
	capsule.height = 1.82
	collider.shape = capsule
	collider.position.y = 0.91
	target.add_child(collider)
	target.position = Vector3(0, 0.03, -5)
	target.add_to_group("player")
	root.add_child(target)

	var room := Node3D.new()
	room.rotation.y = PI
	root.add_child(room)
	var guards: Array[CharacterBody3D] = []
	for point: Vector3 in [Vector3(0, 0.04, 4), Vector3(0.92, 0.04, 4)]:
		var guard := ENEMY.new()
		guard.position = room.to_local(point)
		guard.rotation.y = PI # Both instances face the shutter in world space.
		guard.arena_min_z = 1.6
		guard.spawn_delay = 0.10
		room.add_child(guard)
		guards.append(guard)

	var first = guards[0]
	var second = guards[1]
	var initial_yaw: float = first.rotation.y
	var initial_gap: float = first.global_position.distance_to(second.global_position)
	await _ticks(150)
	_expect(target.hits == 0 and first.warning == 0, "closed physical shutter occludes all attacks")
	_expect(absf(angle_difference(first.rotation.y, initial_yaw)) < 0.005 and absf(first.global_position.z - 4.0) < 0.10,
		"occluded guards neither turn toward nor pursue hidden player")
	_expect(first.global_position.distance_to(second.global_position) > initial_gap + 0.50,
		"neighbor guards spread without chasing hidden player")

	shutter.position.y = 6.0
	for i in 120:
		await physics_frame
		if first.warning > 0.05:
			break
	_expect(first.warning > 0.05, "open physical shutter permits real sight and warning in rotated room")
	shutter.position.y = 1.6
	await _ticks(42)
	_expect(target.hits == 0 and first.warning <= 0.0, "closing shutter cancels already charged attack")

	shutter.position.y = 6.0
	target.position = Vector3(0, 0.03, -10)
	var minimum_z := INF
	for i in 240:
		await physics_frame
		for guard in guards:
			minimum_z = minf(minimum_z, guard.global_position.z)
	_expect(target.hits > 0, "with unobstructed body and muzzle guards damage actual target")
	_expect(minimum_z >= 1.58 and minimum_z <= 2.0, "engaged guards approach but cannot cross room-side margin")
	first.reset_enemy()
	_expect(first.global_position.is_equal_approx(first.spawn_pos) and is_equal_approx(first.rotation.y, initial_yaw)
		and first.warning <= 0.0, "reset restores original guard pose, home and attack state")
	print("CRACKSHOT ENEMY VISIBILITY ", "PASS" if failed == 0 else "FAIL")
	quit(failed)
