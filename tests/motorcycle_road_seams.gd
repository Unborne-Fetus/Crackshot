extends SceneTree
## Windows trace showed three near-stops with full throttle on the same
## downhill road. Nearby rounded poses reproduce the underside contact on
## the Linux native physics build too, despite the full forward sweep.
const World := preload("res://scripts/open_world.gd")
const Rider := preload("res://scripts/player.gd")
const CAPTURED_APPROACHES := [
	[Vector3(238.70,106.00,-5749.72),Vector3(-8.08,0,-26.54),16.9],
	[Vector3(228.08,103.85,-5769.75),Vector3(-16.44,0,-20.09),39.3],
	[Vector3(190.92,83.16,-5829.34),Vector3(-29.15,0,-38.94),36.8],
]
var failures := 0

func _initialize() -> void:
	call_deferred(&"_run")

func check(condition: bool, label: String) -> void:
	if not condition:
		failures += 1
		printerr("MOTORCYCLE ROAD SEAM FAIL: ",label)

func _run() -> void:
	for action: StringName in [&"move_left",&"move_right",&"move_forward",&"move_back",&"sprint",&"crouch",&"dash",&"jump"]:
		if not InputMap.has_action(action):
			InputMap.add_action(action)
	var world := World.new()
	root.add_child(world)
	var rng := RandomNumberGenerator.new()
	rng.seed = 100065
	for incident: Array in CAPTURED_APPROACHES:
		var start: Vector3 = incident[0]
		var initial_velocity: Vector3 = incident[1]
		world.update_view(start,false)
		check(world.road_supports_travel(start),"captured point still uses real road traction")
		Input.action_press(&"move_forward")
		var abrupt_losses := 0
		for trial in 150:
			var at := start
			if trial>0:
				at += Vector3(rng.randf_range(-.5,.5),rng.randf_range(-.17,.18),rng.randf_range(-.5,.5))
			var yaw := deg_to_rad(float(incident[2])+(0.0 if trial==0 else rng.randf_range(-1.0,1.0)))
			var rider := await _spawn_rider(at,yaw,initial_velocity)
			var previous := rider.motorcycle_speed()
			for frame in 24:
				await physics_frame
				var speed := rider.motorcycle_speed()
				if previous-speed>8.0:
					abrupt_losses += 1
					break
				previous = speed
			rider.queue_free()
			await physics_frame
		Input.action_release(&"move_forward")
		check(abrupt_losses==0,"no false speed reset through 150 perturbations of %s; got %d"%[start,abrupt_losses])
	await _confirm_solid_blocker(world)
	if failures==0:
		print("CRACKSHOT MOTORCYCLE ROAD SEAM PASS: 450 replays across three reported losses, real road blocker still stops the rider")
	quit(int(failures>0))

func _spawn_rider(at: Vector3,yaw: float,initial_velocity: Vector3) -> Rider:
	var rider := Rider.new()
	rider.position = at+Vector3.UP*.08
	root.add_child(rider)
	rider.rotation.y = yaw
	for frame in 5:
		await physics_frame
	rider.global_position = at
	rider._set_motorcycle_active(true)
	rider.velocity = initial_velocity
	return rider

func _confirm_solid_blocker(world: World) -> void:
	var at: Vector3 = CAPTURED_APPROACHES[0][0]
	var yaw := deg_to_rad(float(CAPTURED_APPROACHES[0][2]))
	var direction := -Basis(Vector3.UP,yaw).z
	world.update_view(at,false)
	var block_at := at+direction*5.0
	var blocker := StaticBody3D.new()
	blocker.name = "RoadBlockRegression"
	blocker.position = world._world(world._map(block_at),world._rendered_height(world._map(block_at))+2.0)
	blocker.rotation.y = yaw
	var block_shape := BoxShape3D.new()
	block_shape.size = Vector3(7.5,5.0,.6)
	var collision := CollisionShape3D.new()
	collision.shape = block_shape
	blocker.add_child(collision)
	root.add_child(blocker)
	var rider := await _spawn_rider(at,yaw,direction*38.0)
	Input.action_press(&"move_forward")
	var stopped := false
	for frame in 20:
		await physics_frame
		stopped = stopped or (rider.motorcycle_speed()<3.0 and (rider.global_position-at).dot(direction)<5.0)
	Input.action_release(&"move_forward")
	check(stopped and rider.is_on_floor(),"actual solid road obstacle still blocks a mounted rider at speed")
	rider.queue_free()
	blocker.queue_free()
	await physics_frame
