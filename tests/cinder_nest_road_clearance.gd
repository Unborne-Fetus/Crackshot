extends SceneTree
## Replays the marked west-edge exit, where a Cinder Nest perimeter panel
## used to sit across the actual paved Fungal Spire↔Cinder Nest approach.
const World := preload("res://scripts/open_world.gd")
const Rider := preload("res://scripts/player.gd")
const START := Vector3(207.95,40.61,-4889.05)
const CAPTURE_VELOCITY := Vector3(13.52,-14.93,37.91)
const YAW := -160.4
const FENCE_PLANE := -4883.92
var failures := 0

func _initialize() -> void:
	call_deferred(&"_run")

func check(ok: bool,label: String) -> void:
	if not ok:
		failures += 1
		printerr("CINDER NEST ROAD CLEARANCE FAIL: ",label)

func _run() -> void:
	for action: StringName in [&"move_left",&"move_right",&"move_forward",&"move_back",&"sprint",&"crouch",&"dash",&"jump"]:
		if not InputMap.has_action(action):
			InputMap.add_action(action)
	var world := World.new()
	root.add_child(world)
	world.update_view(START,false)
	var impact := Vector3(209.65,39.0,-4884.26)
	check(world.road_supports_travel(impact),"original fence contact is on a real drivable road")
	await physics_frame
	await physics_frame
	var adjacent := Vector2(219.0,World.NORTH-(FENCE_PLANE+.42))
	var adjacent_y := world._rendered_height(adjacent)+.9
	var cast := PhysicsRayQueryParameters3D.create(Vector3(219,adjacent_y,FENCE_PLANE-1.2),
		Vector3(219,adjacent_y,FENCE_PLANE+1.5),1)
	var hit := world.get_world_3d().direct_space_state.intersect_ray(cast)
	check(not hit.is_empty() and hit.collider.name==&"FrontierCollision","adjacent off-road fence stays solid")
	for offset: Vector3 in [Vector3.ZERO,Vector3(.30,.02,.19),Vector3(-.30,-.03,-.19)]:
		var rider := Rider.new()
		rider.position = START+offset+Vector3.UP*.08
		root.add_child(rider)
		rider.rotation.y = deg_to_rad(YAW)
		for frame in 6:
			await physics_frame
		rider.global_position = START+offset
		rider._set_motorcycle_active(true)
		rider.velocity = CAPTURE_VELOCITY
		Input.action_press(&"move_right")
		var previous := rider.motorcycle_speed()
		var maximum_drop := 0.0
		for frame in 14:
			if frame==12:
				Input.action_release(&"move_right")
			await physics_frame
			var now := rider.motorcycle_speed()
			maximum_drop = maxf(maximum_drop,previous-now)
			previous = now
		Input.action_release(&"move_right")
		check(rider.global_position.z>FENCE_PLANE+.75 and maximum_drop<8.0
			and rider.motorcycle_speed()>28.0 and rider.is_on_floor(),
			"captured airborne approach lands and rolls through actual pavement at %s (z %.3f, loss %.1f m/s)"%[
				offset,rider.global_position.z,maximum_drop])
		rider.queue_free()
		await physics_frame
	if failures==0:
		print("CRACKSHOT CINDER NEST ROAD CLEARANCE PASS: captured exit lands safely and crosses the former fence")
	quit(int(failures>0))
