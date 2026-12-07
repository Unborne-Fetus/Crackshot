extends SceneTree
const GAME := preload("res://main.tscn")
const BLOOM := preload("res://scripts/meridian_sky_bloom.gd")
var failures := 0

func _initialize() -> void:
	call_deferred("_run")

func check(ok: bool, reason: String) -> void:
	if not ok:
		failures+=1
		printerr("CRACKSHOT SKY BLOOM FAIL: ",reason)

func pressed(game: Node, action: StringName) -> void:
	var event := InputEventAction.new()
	event.action=action
	event.pressed=true
	game._input(event)

func land_on_pad(game: Node, station: Node3D) -> void:
	var forward: Vector3 = station.global_basis.z
	game.player.relocate_player(station.global_position+Vector3.UP*.08)
	game.player.rotation.y = atan2(-forward.x,-forward.z)
	game.player._reset_view_samples()
	for _i in 18:
		await physics_frame
		if game.player.is_on_floor():
			break

func _check_spark_restart() -> void:
	var display := BLOOM.new()
	root.add_child(display)
	display.build()
	var first := display.to_global(Vector3(1,4,2))
	var second := display.to_global(Vector3(-2,6,3))
	display._start_sparks(first)
	display._process(.7)
	display._start_sparks(second)
	check(display._spark_node.visible and display._spark_at.is_equal_approx(display.to_local(second)),"reused display adopts the new visual origin immediately")
	if DisplayServer.get_name()!="headless":
		for i in BLOOM.SPARK_COUNT:
			var pose := display._spark_mesh.get_instance_transform(i)
			check(pose.origin.is_equal_approx(display.to_local(second)),"restart uploads the fresh spark pose before showing it")
			check(pose.basis.get_scale().is_equal_approx(Vector3.ONE*.015),"fresh spark starts at the initial visual scale")
	display.free()

func _run() -> void:
	_check_spark_restart()
	var game := GAME.instantiate()
	var key := str(Time.get_ticks_usec())
	game.campaign_save_path="user://sky-bloom-"+key+".cfg"
	game.reward_save_path="user://sky-bloom-rewards-"+key+".cfg"
	root.add_child(game)
	current_scene=game
	await physics_frame
	game._start(false)
	await physics_frame
	game._apply_capture_state(.3,true)
	var station: Node3D = game._sky_bloom
	check(is_instance_valid(station) and station.get_parent()==game.arena.open_world.base._new_hub,"authored station in the live Meridian, not the library or a detached demo")
	if not is_instance_valid(station):
		quit(1)
		return
	check(not game._can_open_sky_bloom() and station.cooldown==0.0 and station.display_count==0 and not station._spark_node.visible,"proximity, no autoplay or passive FX")
	await land_on_pad(game,station)
	check(game.player.is_on_floor() and game._can_open_sky_bloom(),"existing outdoor port deck has safe accessible footing")
	var forward: Vector3=station.global_basis.z
	var safe_path: Dictionary = station.launch_path(game.player,forward,game.player.GRAVITY)
	check(not safe_path.is_empty() and station.launch_path(game.player,-forward,game.player.GRAVITY).is_empty(),"aim follows a bounded clear deck arc, backwards blocked")
	if safe_path.is_empty():
		quit(1)
		return
	var paths: PackedVector3Array = safe_path.points
	var test_obstacle := StaticBody3D.new()
	var shape := CollisionShape3D.new()
	var cube := BoxShape3D.new()
	cube.size=Vector3.ONE*.8
	shape.shape=cube
	test_obstacle.add_child(shape)
	root.add_child(test_obstacle)
	test_obstacle.global_position=paths[8]+Vector3.UP*.65
	await physics_frame
	check(station.launch_path(game.player,forward,game.player.GRAVITY).is_empty(),"capsule clearance catches a new overhead obstruction")
	test_obstacle.free()
	await physics_frame

	pressed(game,&"dispatch_relay")
	check(station.aiming and game.arsenal.input_suspended,"ordinary Use enters recreational aim without a weapon action")
	var prior_mode: bool = game.playing
	pressed(game,&"ui_cancel")
	check(not station.aiming and not game.arsenal.input_suspended and game.playing==prior_mode,"Escape cancels aim without leaving the game")
	pressed(game,&"dispatch_relay")
	pressed(game,&"fire")
	for _i in 4:
		await physics_frame
	check(station.display_count==1 and station.launch_count==0 and station._spark_node.visible
		and game.player.is_on_floor() and not station.aiming and not game._can_open_sky_bloom(),"sparks only, no movement or repeat while cooling down")
	station.cooldown=0.0
	pressed(game,&"dispatch_relay")
	pressed(game,&"dispatch_relay")
	var initial: Vector3=game.player.global_position
	var tallest := initial.y
	for _i in 95:
		await physics_frame
		tallest=maxf(tallest,game.player.global_position.y)
		if station.launch_count==1 and tallest>initial.y+.6 and game.player.is_on_floor():
			break
	var landed: Vector3=game.player.global_position
	check(station.launch_count==1 and station.display_count==2 and tallest>initial.y+1.0
		and game.player.is_on_floor() and landed.distance_to(initial)>3.0
		and absf(landed.y-initial.y)<.16 and not game.arsenal.input_suspended,
		"player confirmation creates a real bounded leap, spark show and same-deck landing with ordinary inputs restored")
	check(game.player.health==100.0,"no health damage from the recreational hop")
	game.queue_free()
	await process_frame
	if failures==0:
		print("CRACKSHOT SKY BLOOM PASS: deployed venue, validated aim, opt-in sparks, calibrated real leap, same-deck landing and cancel")
	quit(int(failures>0))
