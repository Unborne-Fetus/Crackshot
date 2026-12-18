extends SceneTree
## Multi-habitat visual/streaming soak on the normal map. No player,
## combat, or saved game needed. Terrain is the real streamed campaign.
const Arena := preload("res://scripts/arena.gd")
const World := preload("res://scripts/open_world.gd")
const GPS := [
	["approach-grove",Vector2(-250.,5347.),Vector2(-.48,-.87)],
	["brine-bank",Vector2(941.,1011.),Vector2(-.25,.96)],
	["southern-forest",Vector2(38.,6230.),Vector2(.17,.98)],
	["west-roughland",Vector2(-2650.,4850.),Vector2(.61,-.79)],
	["northern-ridge",Vector2(-2650.,300.),Vector2(.35,.94)],
	["silt-steps",Vector2(-3010.,8975.),Vector2(.82,-.57)],
]
const WEATHERS := [
	["sun-rake",.51,0.0,0],
	["mist",.47,.74,1],
	["copper-dusk",.68,.10,0],
]
const FRAMES := 240
var failures := 0

func _initialize() -> void:
	call_deferred(&"_run")

func _run() -> void:
	OS.unset_environment("CRACKSHOT_LEGACY_FRONTIER_FIXTURE")
	if DisplayServer.get_name()=="headless":
		quit(1)
		return
	var arena := Arena.new()
	arena._basin_layout_override=1
	arena.sky_cycle_enabled=true
	root.add_child(arena)
	arena.build()
	arena.set_process(false)
	arena.set_physics_process(false)
	arena.set_outdoor_view(true)
	var world: Node3D=arena.open_world
	var camera := Camera3D.new()
	root.add_child(camera)
	camera.fov=70.0
	camera.far=4400.0
	camera.make_current()
	DisplayServer.window_set_vsync_mode(DisplayServer.VSYNC_DISABLED)
	var folder := ProjectSettings.globalize_path("res://build/wilderness-tour")
	for arg in OS.get_cmdline_user_args():
		if arg.begins_with("--capture-dir="): folder=arg.get_slice("=",1)
	DirAccess.make_dir_recursive_absolute(folder)
	var report := {}
	for index in GPS.size():
		var row: Array=GPS[index]
		var pos: Vector2=row[1]
		var heading: Vector2=row[2]
		var side := Vector2(heading.y,-heading.x)
		var start: Vector3=world._world(pos,world._rendered_height(pos)+3.2)
		camera.position=start
		for i in 70:
			world.update_view(start,false)
			await RenderingServer.frame_post_draw
		var species_counts: Array[Vector2i]=[]
		for tile in world.chunks.values():
			var rock: Array=tile.get_meta(&"wilderness_scree_sites",[])
			var ferns: Array=tile.get_meta(&"wilderness_frond_sites",[])
			if not rock.is_empty():
				species_counts.append(Vector2i(rock.size(),ferns.size()))
		_check(not species_counts.is_empty(),str(row[0])+" streamed live dressing before capture")
		for profile: Array in WEATHERS:
			arena._basin_clock=Arena.BASIN_DAY_SECONDS*fposmod(float(profile[1])-Arena.BASIN_INITIAL_PHASE,1.0)
			arena._sync_basin_sky()
			arena.set_rain_overcast(float(profile[2]))
			world.set_rain_wetness(float(profile[2]))
			world.set_graphics_ground_foliage(int(profile[3]))
			arena.set_outdoor_view(true,false,-1.0,false,camera.position)
			var timing := PackedFloat32Array()
			for i in 40:
				await RenderingServer.frame_post_draw
			for j in FRAMES:
				var step := float(j)/float(FRAMES-1)
				var q := pos+heading*step*15.0+side*sin(step*TAU)*2.4
				var h: float=world._rendered_height(q)
				camera.position=world._world(q,h+2.45+sin(step*PI)*1.5)
				var aim := q+heading*24.0
				camera.look_at(world._world(aim,lerpf(h+2.2,world._rendered_height(aim)+2.2,.54)))
				var now := Time.get_ticks_usec()
				if j%15==0: world.update_view(camera.position,false)
				await RenderingServer.frame_post_draw
				timing.append(float(Time.get_ticks_usec()-now)/1000.)
			var tag := "%s-%s"%[row[0],profile[0]]
			var frame := root.get_texture().get_image()
			_check(frame!=null and frame.get_width()>0,tag+" actual viewport")
			_check(frame.save_png(folder.path_join(tag+".png"))==OK,tag+" image written")
			timing.sort()
			var result := {"frames":FRAMES,"median_ms":timing[120],"p95_ms":timing[228],
				"max_ms":timing[239],"resident_tiles":world.chunks.size(),"dressed_tiles":species_counts.size(),
				"weather":profile[2],"quality":profile[3],"terrain":world.biome_at(pos)}
			report[tag]=result
			print("WILDERNESS TOUR ",tag," ",JSON.stringify(result))
	var out := FileAccess.open(folder.path_join("verification.json"),FileAccess.WRITE)
	_check(out!=null,"tour results written")
	if out!=null: out.store_string(JSON.stringify(report,"\t"))
	_check(report.size()==GPS.size()*WEATHERS.size(),"all location/weather runs completed")
	if failures==0: print("CRACKSHOT WILDERNESS DEPTH TOUR PASS")
	quit(0 if failures==0 else 1)

func _check(ok:bool,label:String) -> void:
	if not ok:
		failures+=1
		printerr("WILDERNESS TOUR FAIL: ",label)
