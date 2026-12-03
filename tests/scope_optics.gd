extends SceneTree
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
	var base_plane: float = tan(deg_to_rad(game.player.base_fov*0.5))
	for n in [2,4,6,8,10]:
		game._set_aim(true)
		game.player._update_camera(0.12)
		expect(absf(base_plane/tan(deg_to_rad(game.player._camera_fov_target*0.5))-float(n))<0.013,"actual camera projection is %dx"%n)
		game._step_rifle_zoom(1)
	expect(game.rifle_zoom_index==0,"fifth step wraps to 2x")
	game._step_rifle_zoom(-1)
	expect(game.rifle_zoom_index==4,"reverse wheel cycles from 2x to 10x")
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
	game.queue_free()
	await process_frame
	if failures==0:
		print("CRACKSHOT OPTICS PASS: five exact projection levels, wrap, bounded scope corridor and terrain obstruction")
	quit(1 if failures else 0)
