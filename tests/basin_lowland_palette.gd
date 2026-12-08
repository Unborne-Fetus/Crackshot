extends SceneTree
## GPU A/B on streamed Basin meshes under the actual outdoor environment.
const Arena := preload("res://scripts/arena.gd")
const PARAM := &"lowland_mineral_color"
const LUMA := Vector3(.2126,.7152,.0722)

func _initialize() -> void:
	call_deferred("_run")

func _frame() -> Image:
	for i in 4:
		await RenderingServer.frame_post_draw
	return root.get_texture().get_image()

func _run() -> void:
	if DisplayServer.get_name()=="headless":
		printerr("BASIN LOWLAND PALETTE needs the Compatibility renderer")
		quit(1)
		return
	root.size = Vector2i(720,480)
	var level := Arena.new()
	root.add_child(level)
	level.build()
	level.set_physics_process(false)
	level.set_outdoor_view(true)
	level.set_environment_motion_active(false)
	var world: Node3D = level.open_world
	var camera := Camera3D.new()
	camera.fov = 66.0
	camera.far = 3800.0
	level.add_child(camera)
	camera.make_current()
	var material: ShaderMaterial = world._terrain_mat
	var ok: bool = RenderingServer.shader_get_parameter_default(material.shader.get_rid(),PARAM)==1.0
	var dump := OS.get_environment("BASIN_PALETTE_CAPTURE_DIR")
	var sites: Array[Vector2] = [Vector2(820,1555),Vector2(-2460,680),Vector2(3090,3680),
		Vector2(1290,5080),Vector2(-2730,5640)]
	var valid := 0
	for i in sites.size():
		var start := sites[i]
		var eye: Vector3 = world._world(start,world._rendered_height(start)+2.05)
		for j in 8:
			world.update_view(eye,false)
		camera.global_position = eye
		camera.look_at(eye+Vector3(.986,-.23,-.16))
		world.set_rain_wetness(0.0)
		material.set_shader_parameter(PARAM,0.0)
		var before := await _frame()
		material.set_shader_parameter(PARAM,1.0)
		var after := await _frame()
		if before==null or after==null or before.is_empty() or after.is_empty() or before.get_size()!=after.get_size():
			ok=false
			break
		var hits := 0
		var luma_delta := 0.0
		var rgb_delta := 0.0
		var count := 0
		for y in range(roundi(after.get_height()*.56),roundi(after.get_height()*.96),4):
			for x in range(roundi(after.get_width()*.1),roundi(after.get_width()*.9),4):
				var a := before.get_pixel(x,y).srgb_to_linear()
				var b := after.get_pixel(x,y).srgb_to_linear()
				var delta := Vector3(b.r-a.r,b.g-a.g,b.b-a.b)
				hits+=int(absf(delta.x)+absf(delta.y)+absf(delta.z)>.009)
				luma_delta += absf(delta.dot(LUMA))
				rgb_delta += delta.length()
				count += 1
		luma_delta /= count
		var mean_rgb := rgb_delta/count
		print("BASIN LOWLAND PALETTE: site ",i," ",eye," chromatic samples ",hits," mean luma change ",luma_delta," mean RGB change ",mean_rgb)
		if hits>=160 and luma_delta<.0045 and luma_delta<mean_rgb*.32:
			valid+=1
		if dump!="":
			before.save_png(dump.path_join("basin-%d-before.png"%i))
			after.save_png(dump.path_join("basin-%d-after.png"%i))
	level.free()
	ok=ok and valid>=2
	if ok:
		print("CRACKSHOT BASIN LOWLAND PALETTE PASS")
	else:
		printerr("CRACKSHOT BASIN LOWLAND PALETTE FAIL")
	quit(int(not ok))
