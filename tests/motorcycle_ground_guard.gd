extends SceneTree
const World = preload("res://scripts/open_world.gd")
const Player = preload("res://scripts/player.gd")
var failures := 0

func _initialize() -> void:
	call_deferred("_run")

func check(ok: bool, detail: String) -> void:
	if not ok:
		failures += 1
		printerr("MOTORCYCLE GROUND FAIL: ",detail)

func _run() -> void:
	for key: StringName in [&"move_left",&"move_right",&"move_forward",&"move_back",&"sprint",&"crouch",&"jump",&"dash"]:
		if not InputMap.has_action(key):
			InputMap.add_action(key)
	var world := World.new()
	root.add_child(world)
	var incident := Vector3(-52.67,2.67,-9864.65)
	world.update_view(incident,false)
	for i in 5:
		await physics_frame
	check(world.crossed_solid_ground(incident,incident-Vector3.UP*1.5),"real incident mesh has solid ground between the two sampled poses")
	check(not world.crossed_solid_ground(incident+Vector3.UP*3.5,incident+Vector3.UP),"ordinary drops above terrain are not rejected")
	check(not world.crossed_solid_ground(incident-Vector3.UP*.8,incident-Vector3.UP*1.5),"already-below-surface motion cannot trigger a false reset")
	for trial in 3:
		var rider := Player.new()
		root.add_child(rider)
		rider.set_deferred("global_position",Vector3(-37,7.49,-9833.23)+Vector3(trial*.02,0,0))
		await physics_frame
		rider.rotation.y = deg_to_rad(24.7)
		rider._set_motorcycle_active(true)
		rider.velocity = Vector3(-29.94,-9.73,-64.95)
		Input.action_press("move_forward")
		Input.action_press("move_left")
		var minimum := INF
		var reached_plant := false
		for frame in 145:
			if frame==64+trial:
				Input.action_release("move_left")
			await physics_frame
			if frame>30:
				minimum = minf(minimum,rider.global_position.y)
			reached_plant = reached_plant or rider.global_position.distance_to(incident)<1.0
		Input.action_release("move_forward")
		Input.action_release("move_left")
		check(reached_plant and minimum>2.0 and rider.motorcycle_active,
			"replayed high-speed turn into the marked plant stays above terrain (trial %d, y=%.2f)"%[trial,minimum])
		if trial==0:
			check(rider.global_position.x<-54.0,"continued steering gets past the formerly fatal foliage contact")
			var stop := rider.global_position
			Input.action_press("move_back")
			for frame in 100:
				await physics_frame
			Input.action_release("move_back")
			check(rider.global_position.distance_to(stop)>1.5 and rider.global_position.y>1.0,
				"reverse still moves the rider after safely steering around the obstruction (%s -> %s)"%[stop,rider.global_position])
		rider.queue_free()
		await physics_frame
	if failures==0:
		print("CRACKSHOT MOTORCYCLE GROUND PASS: marked foliage collision, no terrain fall, and reverse escape")
	quit(0 if failures==0 else 1)
