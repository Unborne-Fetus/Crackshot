extends SceneTree
const Arena := preload("res://scripts/arena.gd")
const World := preload("res://scripts/open_world.gd")
var failures:=0

func _initialize() -> void:
	call_deferred(&"_run")

func _run() -> void:
	if DisplayServer.get_name()=="headless":
		quit(1)
		return
	var arena:=Arena.new()
	arena._basin_layout_override=1
	arena.sky_cycle_enabled=true
	root.add_child(arena)
	arena.build()
	arena.set_process(false)
	arena.set_physics_process(false)
	var world:Node3D=arena.open_world
	var camera:=Camera3D.new()
	root.add_child(camera)
	camera.fov=64.0
	camera.far=4100.0
	camera.make_current()
	var p:=Vector2(1180,374)
	var water:Vector3=world._world(p,World.WATER_LEVEL)
	var bank:=water+Vector3(.85,4.2,3.65)
	camera.position=bank
	camera.look_at(water)
	for i in 58:
		world.update_view(bank,false)
		await RenderingServer.frame_post_draw
	arena.set_outdoor_view(true,false,-1.,false,bank)
	var mat:ShaderMaterial=world._water_mat
	var protected:Vector4=mat.get_shader_parameter(&"wilderness_water_protection")
	_check(protected.z>protected.x and protected.w>protected.y,"protected Crown coordinates assigned")
	_check(float(mat.get_shader_parameter(&"wilderness_water_finish"))>.99,"natural water shader enabled")
	var folder:=ProjectSettings.globalize_path("res://build/wilderness-water-weather")
	for arg in OS.get_cmdline_user_args():
		if arg.begins_with("--capture-dir="): folder=arg.get_slice("=",1)
	DirAccess.make_dir_recursive_absolute(folder)
	var reports:Dictionary={}
	for profile in [["day",.48,0.0],["evening",.726,0.0],["overcast",.49,.72]]:
		arena._basin_clock=Arena.BASIN_DAY_SECONDS*fposmod(float(profile[1])-Arena.BASIN_INITIAL_PHASE,1.0)
		arena._sync_basin_sky()
		arena.set_rain_overcast(float(profile[2]))
		world.set_rain_wetness(float(profile[2]))
		for i in 10: await RenderingServer.frame_post_draw
		var captures:Array[Image]=[]
		for change in [0.0,1.0]:
			mat.set_shader_parameter(&"wilderness_water_finish",change)
			for i in 9: await RenderingServer.frame_post_draw
			var image:=root.get_texture().get_image()
			captures.append(image)
			_check(image.save_png(folder.path_join("%s-%s.png"%[profile[0],"updated" if change>.5 else "prior"]))==OK,
				"actual water and bank capture")
		var difference:=_delta(captures[0],captures[1])
		reports[profile[0]]=difference
	_check(float(reports.evening)>.001,"reflectance visibly responds during evening")
	_check(float(reports.day)>.0002,"day reflection and wet shoreline still render")
	_check(is_equal_approx(World.WATER_LEVEL,water.y),"same physical water level")
	print("WILDERNESS WATER/WEATHER ",JSON.stringify(reports))
	if failures==0: print("CRACKSHOT WILDERNESS WATER WEATHER PASS")
	quit(0 if failures==0 else 1)

func _delta(a:Image,b:Image)->float:
	var d:=0.0
	var n:=0
	for y in range(a.get_height() >> 2,a.get_height()-12,4):
		for x in range(14,a.get_width()-14,4):
			var p:=a.get_pixel(x,y)
			var q:=b.get_pixel(x,y)
			d+=absf(p.r-q.r)+absf(p.g-q.g)+absf(p.b-q.b)
			n+=3
	return d/maxi(1,n)

func _check(ok:bool,label:String) -> void:
	if not ok:
		failures+=1
		printerr("WILDERNESS WATER FAIL: ",label)
