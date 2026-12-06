extends SceneTree
const PLAYER := preload("res://scripts/player.gd")
const Arena := preload("res://scripts/arena.gd")
const TwinKeels := preload("res://scripts/meridian_twin_keels.gd")

var failures := 0

func _initialize() -> void:
	call_deferred("_verify")

func _check(value: bool, message: String) -> void:
	if not value:
		printerr("SLIDE TERRAIN FAIL: ",message)
		failures += 1

func _wait(frames: int) -> void:
	for i in frames:
		await physics_frame

func _speed(p: CharacterBody3D) -> float:
	return Vector2(p.velocity.x,p.velocity.z).length()

func _controller(at: Vector3, yaw: float) -> CharacterBody3D:
	var p := PLAYER.new()
	p.position = at
	p.rotation.y = yaw
	root.add_child(p)
	return p

func _set_drive(on: bool) -> void:
	for key in [&"move_forward",&"sprint"]:
		if on:
			Input.action_press(key)
		else:
			Input.action_release(key)

func _verify() -> void:
	for key in [&"move_forward",&"move_back",&"move_left",&"move_right",&"sprint",&"crouch",&"jump"]:
		if not InputMap.has_action(key):
			InputMap.add_action(key)
	var floor := StaticBody3D.new()
	floor.position = Vector3(0,-.5,2000)
	var shape := CollisionShape3D.new()
	var box := BoxShape3D.new()
	box.size = Vector3(40,1,200)
	shape.shape = box
	floor.add_child(shape)
	root.add_child(floor)
	var p := _controller(Vector3(0,.1,2030),0)
	await _wait(9)
	_set_drive(true)
	await _wait(29)
	Input.action_press(&"crouch")
	# The entry impulse is 1.5 m/s, and the authored flat brake is
	# 6.2 m/s². At 60 Hz it cannot stay above sprint for 25 ticks.
	await _wait(6)
	var entry_speed := _speed(p)
	_check(p.is_sliding and entry_speed>PLAYER.SPRINT_SPEED,"a flat slide initially retains its sprint entry burst")
	await _wait(19)
	_check(p.is_sliding and _speed(p)<entry_speed-1.0 and _speed(p)<PLAYER.SPRINT_SPEED,"steering on level ground decays the entry burst instead of sustaining it")
	_set_drive(false)
	var coast_start := _speed(p)
	await _wait(20)
	_check(_speed(p)<coast_start-2.5,"no-input flat slide decelerates instead of accelerating")
	await _wait(100)
	_check(not p.is_sliding and p.is_crouched and _speed(p)<.04,"held crouch cannot sustain the reported flat glide")
	p.queue_free()
	Input.action_release(&"crouch")
	await _wait(3)

	# Use the current map and its actual ramp and approach collision, not
	# geometry from the retired hull.
	var arena := Arena.new()
	root.add_child(arena)
	arena.build()
	var station: Node3D = arena.open_world.base._new_hub
	var foot: Vector3 = station.dry_ramp_foot()
	var rise: Vector3 = TwinKeels.ARRIVAL_THRESHOLD
	var motor_yaw := station.global_rotation.y
	var ascent := rise.lerp(foot,.84)+Vector3.UP*.11
	p = _controller(station.to_global(ascent),motor_yaw)
	await _wait(11)
	_set_drive(true)
	await _wait(22)
	_check(p.is_on_floor() and p.get_floor_normal().dot(station.global_basis.z)>.23 and _speed(p)>PLAYER.SLIDE_MIN_SPEED,"actual ramp climb remains traversable at sprint")
	var before_y := p.position.y
	Input.action_press(&"crouch")
	var uphill_slide := false
	for i in 24:
		await physics_frame
		uphill_slide = uphill_slide or p.is_sliding
	_check(not uphill_slide and p.position.y>before_y+.15 and _speed(p)<5.0,"uphill crouch stays walkable without the reported sprint-to-slide boost")
	Input.action_release(&"crouch")
	_set_drive(false)
	p.queue_free()
	await _wait(3)

	var descent := rise.lerp(foot,.10)+Vector3.UP*.11
	p = _controller(station.to_global(descent),motor_yaw+PI)
	await _wait(11)
	_set_drive(true)
	await _wait(20)
	Input.action_press(&"crouch")
	await _wait(12)
	_set_drive(false)
	var downhill_start := _speed(p)
	await _wait(21)
	_check(p.is_on_floor() and p.is_sliding and p.get_floor_normal().dot(station.global_basis.z)>.23 and _speed(p)>downhill_start+.8,"ramp sustains downhill with no steering input")
	await _wait(31)
	_check(p.is_on_floor() and p.is_sliding and p.get_floor_normal().dot(station.global_basis.z)>.23
		and absf(_speed(p)-PLAYER.SLIDE_SPEED_LIMIT)<.05,"the real downhill sustains its 45 mph cap without movement input")
	Input.action_release(&"crouch")
	await _wait(2)
	_check(not p.is_sliding,"release cancels even a gravity-assisted slide")
	if failures==0:
		print("CRACKSHOT SLIDE TERRAIN PASS: flat coast, active ramp uphill/downhill, speed cap and release")
	quit(1 if failures else 0)
