extends SceneTree
## Verifies the material on obstacles emitted by the real field streamer.
const Arena := preload("res://scripts/arena.gd")
const Start := Vector2(1090,2430)

func _initialize() -> void:
	call_deferred("_run")

func _frame() -> Image:
	for i in 4:
		await RenderingServer.frame_post_draw
	return root.get_texture().get_image()

func _run() -> void:
	if DisplayServer.get_name()=="headless":
		printerr("BASIN FORMATION FINISH needs the Compatibility renderer")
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
	camera.fov=55.0
	camera.far=2300.0
	level.add_child(camera)
	camera.make_current()
	DisplayServer.window_set_vsync_mode(DisplayServer.VSYNC_DISABLED)
	var base: Vector2i = world._cell(Start)
	var dump := OS.get_environment("BASIN_FORMATION_CAPTURE_DIR")
	var total := 0
	var passed := 0
	var visited := {}
	for i in 42:
		var key := base+Vector2i(i%7,floori(float(i)/7.0))
		world._ensure_chunk(key)
		var tile: Node3D = world.chunks[key]
		var rock := tile.find_child("NaturalFormation*",false,false) as StaticBody3D
		if rock==null or visited.has(rock.name):
			world._forget_chunk(key)
			await process_frame
			continue
		visited[rock.name]=true
		var model := rock.get_child(0) as MeshInstance3D
		var middle := model.to_global(model.get_aabb().get_center())
		camera.global_position=middle+Vector3(6,.75,5.5)
		camera.look_at(middle)
		var active := model.material_override as ShaderMaterial
		model.material_override=null
		var before := await _frame()
		if dump!="":
			before.save_png(dump.path_join(str(rock.name)+"-before.png"))
		print("ACTUAL FORMATION ",rock.name," tile ",key," camera ",camera.global_position," center ",middle)
		model.material_override=active
		if active!=null and active==preload("res://scripts/basin_natural_formations.gd").world_finish():
			var after := await _frame()
			if dump!="":
				after.save_png(dump.path_join(str(rock.name)+"-after.png"))
			var dim := after.get_size()
			var near_hits := _difference(before,after,Rect2i(Vector2i(dim.x/5,dim.y/5),Vector2i(dim.x*3/5,dim.y*3/5)))
			var near_off := await _median_frame_ms(active,0.0)
			var near_on := await _median_frame_ms(active,1.0)
			camera.global_position=middle+Vector3(62,12,58)
			camera.look_at(middle)
			var far_on := await _median_frame_ms(active,1.0)
			var far := await _frame()
			var far_off := await _median_frame_ms(active,0.0)
			var far_baseline := await _frame()
			active.set_shader_parameter(&"surface_relief",1.0)
			var far_hits := _difference(far,far_baseline,Rect2i(Vector2i(dim.x*.44,dim.y*.42),Vector2i(dim.x*.12,dim.y*.16)))
			print("BASIN FORMATION FINISH ",rock.name," changed near/far=",near_hits,"/",far_hits,
				" frame median ms near (off/on)=",near_off,"/",near_on," far (off/on)=",far_off,"/",far_on)
			passed+=int(near_hits>=300 and far_hits<15)
		total+=1
		world._forget_chunk(key)
		await process_frame
		if total>=3:
			break
	print("ACTUAL FORMATIONS ",total)
	level.free()
	if total>=2 and passed==total:
		print("CRACKSHOT BASIN FORMATION FINISH PASS")
	quit(int(total<2 or passed!=total))

func _difference(a: Image, b: Image, region: Rect2i) -> int:
	var count := 0
	for y in range(region.position.y,region.end.y,2):
		for x in range(region.position.x,region.end.x,2):
			var delta := a.get_pixel(x,y)-b.get_pixel(x,y)
			count+=int(absf(delta.r)+absf(delta.g)+absf(delta.b)>.040)
	return count

func _median_frame_ms(material: ShaderMaterial, strength: float) -> float:
	material.set_shader_parameter(&"surface_relief",strength)
	for i in 4:
		await RenderingServer.frame_post_draw
	var intervals := PackedFloat32Array()
	for i in 11:
		var started := Time.get_ticks_usec()
		await RenderingServer.frame_post_draw
		intervals.append((Time.get_ticks_usec()-started)*.001)
	intervals.sort()
	return intervals[5]
