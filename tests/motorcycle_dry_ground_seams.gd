extends SceneTree
## The report lost almost all momentum on dry Basin terrain below sea
## level. Replay the saved heading/speed near the incident and prove a
## genuine solid obstacle still vetoes a short-sweep recovery.
const World := preload("res://scripts/open_world.gd")
const Rider := preload("res://scripts/player.gd")
const STARTS: Array[Vector3] = [
	Vector3(-4408.28,-5.54,-6229.25),
	Vector3(-4394.58,-6.42,-6225.43),
]
const HEADING := 74.4
var failures := 0

func _initialize() -> void:
	call_deferred(&"_run")

func check(ok: bool,label: String) -> void:
	if not ok:
		failures += 1
		printerr("MOTORCYCLE DRY SEAM FAIL: ",label)

func _run() -> void:
	for action: StringName in [&"move_left",&"move_right",&"move_forward",&"move_back",&"jump",&"crouch",&"dash",&"sprint"]:
		if not InputMap.has_action(action):
			InputMap.add_action(action)
	var world := World.new()
	root.add_child(world)
	var random := RandomNumberGenerator.new()
	random.seed = 970101
	for origin: Vector3 in STARTS:
		world.update_view(origin,false)
		check(origin.y<World.WATER_LEVEL and not world.motorcycle_deep_water_at(origin)
			and not world.road_supports_travel(origin),"marked dry terrain is below sea level, not a road or water")
		var losses := 0
		for trial in 160:
			var start := origin
			var yaw := HEADING
			if trial>0:
				start += Vector3(random.randf_range(-.65,.65),0,random.randf_range(-.65,.65))
				start.y = world._rendered_height(world._map(start))+random.randf_range(-.10,.14)
				yaw += random.randf_range(-1.0,1.0)
			var rider := await _mounted(start,yaw)
			Input.action_press(&"move_forward")
			var last := rider.motorcycle_speed()
			for frame in 32:
				await physics_frame
				var speed := rider.motorcycle_speed()
				if last-speed>8.0:
					losses += 1
					break
				last = speed
			Input.action_release(&"move_forward")
			rider.queue_free()
			await physics_frame
		check(losses==0,"no one-tick terrain stall across 160 approaches at %s (%d losses)"%[origin,losses])
	await _check_real_blocker(world)
	if failures==0:
		print("CRACKSHOT MOTORCYCLE DRY SEAM PASS: 320 dry-ground replays and real obstacle veto")
	quit(int(failures>0))

func _mounted(at: Vector3,yaw: float) -> Rider:
	var rider := Rider.new()
	rider.position = at+Vector3.UP*.08
	rider.rotation.y = deg_to_rad(yaw)
	root.add_child(rider)
	for frame in 6:
		await physics_frame
	rider.global_position = at
	rider._set_motorcycle_active(true)
	rider.velocity = -rider.global_basis.z*Rider.MOTORCYCLE_SPEED
	return rider

func _check_real_blocker(world: World) -> void:
	var start := STARTS[0]
	world.update_view(start,false)
	var heading := -Basis(Vector3.UP,deg_to_rad(HEADING)).z
	var rider := await _mounted(start,HEADING)
	rider.velocity = Vector3.ZERO
	await physics_frame
	await physics_frame
	check(rider._bike_seam_clearance(heading*.74),"real dry ground admits the non-moving clearance query")
	var obstacle := StaticBody3D.new()
	obstacle.name = "DrySeamControlObstacle"
	obstacle.position = start+heading*.71+Vector3.UP
	obstacle.rotation.y = deg_to_rad(HEADING)
	var collider := CollisionShape3D.new()
	var box := BoxShape3D.new()
	box.size = Vector3(4,3,.12)
	collider.shape = box
	obstacle.add_child(collider)
	root.add_child(obstacle)
	await physics_frame
	check(not rider._bike_seam_clearance(heading*.74),"the clearance query rejects an actual solid obstruction")
	rider.velocity = heading*Rider.MOTORCYCLE_SPEED
	Input.action_press(&"move_forward")
	for frame in 10:
		await physics_frame
	Input.action_release(&"move_forward")
	check(rider.motorcycle_active and rider.motorcycle_speed()<8.0
		and (rider.global_position-start).dot(heading)<.71,
		"an actual mounted rider comes to a stop rather than passing the solid obstacle")
	rider.queue_free()
	obstacle.queue_free()
	await physics_frame
