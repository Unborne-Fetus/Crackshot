extends SceneTree
const Arena := preload("res://scripts/arena.gd")
var failures := 0

func _initialize() -> void:
	call_deferred("_run")

func expect(result: bool,message: String) -> void:
	if not result:
		failures += 1
		printerr("CRACKSHOT OPTICS FAIL: ",message)

func _run() -> void:
	var game = load("res://main.tscn").instantiate()
	root.add_child(game)
	await process_frame
	game.arsenal.select_weapon(3)
	game.playing = true
	game.capture_confirmed = true
	game.player.active = true
	var base_plane: float = tan(deg_to_rad(game.player.base_fov*0.5))
	for n in [2,4,6,8,10,11,12,13,14,15,16,17,18,19,20]:
		game._set_aim(true)
		game.player._update_camera(1.0)
		game.player._process(2.0)
		expect(absf(base_plane/tan(deg_to_rad(game.player.camera.fov*0.5))-float(n))<0.013,"rendered camera projection reaches %dx"%n)
		expect(absf(base_plane/tan(deg_to_rad(game.player._camera_fov_target*0.5))-float(n))<0.013,"actual camera projection is %dx"%n)
		var motion := InputEventMouseMotion.new()
		motion.screen_relative = Vector2(10,0)
		var previous_yaw: float = game.player.rotation.y
		game.player._apply_mouse_motion(motion)
		var expected_turn: float = game.player.look_sensitivity * 10.0 / float(n)
		expect(absf(absf(angle_difference(previous_yaw,game.player.rotation.y))-expected_turn)<0.00001,"mouse scales to the focal plane at %dx"%n)
		game._step_rifle_zoom(1)
	expect(game.rifle_zoom_index==0,"the full zoom sequence wraps to 2x")
	game._step_rifle_zoom(-1)
	expect(game.rifle_zoom_index==14,"reverse wheel cycles from 2x to 20x")
	game.arsenal.select_weapon(0)
	game._set_aim(true)
	expect(game.player.aim_fov==61.0,"other weapons keep their existing sights")
	game._set_aim(false)
	var w = game.arena.open_world
	var at: Vector3 = w._world(Vector2(400.0,2400.0),420.0)
	var ahead := Vector3(0,0,-1)
	for _frame in 13:
		w.warm_optics(at,ahead,true)
	expect(w._optics_cells.size()<=12 and w._optics_cells.size()>3,"narrow scoped collision corridor has a fixed budget")
	for tile: Vector2i in w._optics_cells:
		expect(w.colliders.has(tile),"long shots have fine collision for scoped distant terrain")
	w.warm_optics(at,ahead,false)
	expect(w._optics_cells.is_empty(),"unscoping releases the distant corridor")
	var end := at+Vector3(900,-780,0)
	var stop: Vector3 = w.long_range_obstruction(at,end)
	expect(at.distance_to(stop)<at.distance_to(end),"unloaded terrain still blocks a long shot")
	await _check_far_depth(game)
	game.queue_free()
	await process_frame
	if failures==0:
		print("CRACKSHOT OPTICS PASS: fifteen exact projection levels, wrap, scaled mouse, bounded scope corridor, terrain obstruction and safe scoped depth precision")
	quit(1 if failures else 0)


func _check_far_depth(game: Node) -> void:
	game.set_process(false)
	game.player.set_physics_process(false)
	game.player.set_process(false)
	game.arsenal.select_weapon(3)
	game._set_aim(true)
	game.current_range = Arena.RangeId.WORLD
	var camera: Camera3D = game.player.camera
	camera.global_position = Vector3(7.69,89.5,-5334.1)
	camera.far = 8700.0
	camera.fov = 5.0
	await physics_frame
	await physics_frame
	game._update_scope_depth_precision()
	expect(is_equal_approx(camera.near,.35),"clear extended outdoor scope improves far-depth precision")
	var wall := StaticBody3D.new()
	var collision := CollisionShape3D.new()
	var shape := BoxShape3D.new()
	shape.size = Vector3(1.0,1.0,.04)
	collision.shape = shape
	wall.position = camera.global_position+Vector3(0,0,-.25)
	wall.add_child(collision)
	root.add_child(wall)
	await physics_frame
	await physics_frame
	game._update_scope_depth_precision()
	expect(is_equal_approx(camera.near,.095),"a wall inside the improved near plane stays visible")
	root.remove_child(wall)
	wall.free()
	await physics_frame
	await physics_frame
	game._update_scope_depth_precision()
	expect(is_equal_approx(camera.near,.35),"clearance is restored after the wall moves away")
	camera.far = 2900.0
	game._update_scope_depth_precision()
	expect(is_equal_approx(camera.near,.095),"the standard horizon keeps the original near plane")
	camera.far = 8700.0
	camera.fov = 35.0
	game._update_scope_depth_precision()
	expect(is_equal_approx(camera.near,.095),"wide optics keep the original near plane")
	camera.fov = 5.0
	game._set_aim(false)
	game._update_scope_depth_precision()
	expect(is_equal_approx(camera.near,.095),"unscoping immediately restores the ordinary near plane")
	game._set_aim(true)
	game.current_range = Arena.RangeId.TUTORIAL
	game._update_scope_depth_precision()
	expect(is_equal_approx(camera.near,.045),"interiors preserve their original near clearance")
