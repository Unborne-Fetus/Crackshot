extends SceneTree
## Native timed motion soak using the real streamed map and desktop renderer.
## Run with --duration=seconds and --capture-dir=...; never opens saves.
const Arena := preload("res://scripts/arena.gd")
const Routes := [
	[Vector2(-2650.,300.),Vector2(.22,.98),.49,0.0,0],
	[Vector2(941.,1011.),Vector2(-.22,.97),.58,.64,1],
	[Vector2(-3350.,1430.),Vector2(.55,.83),.31,0.0,1],
	[Vector2(3060.,2960.),Vector2(-.82,.58),.52,0.0,0],
	[Vector2(-2640.,4820.),Vector2(.48,.87),.49,.52,1],
	[Vector2(-254.,5370.),Vector2(.42,-.91),.52,0.0,0],
	[Vector2(38.,6200.),Vector2(.15,.98),.72,.07,0],
	[Vector2(-2770.,7270.),Vector2(.89,-.47),.53,0.0,1],
	[Vector2(2800.,7890.),Vector2(-.48,.87),.44,.52,2],
	[Vector2(-3010.,8975.),Vector2(.82,-.57),.57,0.0,0],
	[Vector2(2700.,9110.),Vector2(-.67,-.73),.64,.19,1],
	[Vector2(-500.,10010.),Vector2(.32,-.94),.51,0.0,0]
]
var duration := 600
var failures := 0

func _initialize() -> void:
	call_deferred(&"_run")

func _run() -> void:
	OS.unset_environment("CRACKSHOT_LEGACY_FRONTIER_FIXTURE")
	if DisplayServer.get_name()=="headless": quit(1); return
	var file_dir:=ProjectSettings.globalize_path("res://build/wilderness-soak")
	for arg in OS.get_cmdline_user_args():
		if arg.begins_with("--duration="): duration=clampi(int(arg.get_slice("=",1)),10,7200)
		if arg.begins_with("--capture-dir="): file_dir=arg.get_slice("=",1)
	DirAccess.make_dir_recursive_absolute(file_dir)
	Engine.max_fps=60
	DisplayServer.window_set_vsync_mode(DisplayServer.VSYNC_ENABLED)
	var arena:=Arena.new()
	arena._basin_layout_override=1
	arena.sky_cycle_enabled=true
	root.add_child(arena)
	arena.build()
	arena.set_process(false)
	arena.set_physics_process(false)
	var world: Node3D=arena.open_world
	var camera:=Camera3D.new()
	root.add_child(camera)
	camera.make_current()
	camera.fov=70.0
	camera.far=6400.0
	var segments: Array[Dictionary]=[]
	var start:=Time.get_ticks_msec()
	var end:=start+duration*1000
	var lap:=0
	while Time.get_ticks_msec()<end:
		var route: Array=Routes[lap%Routes.size()]
		var p: Vector2=route[0]
		var direction: Vector2=route[1]
		var side:=Vector2(-direction.y,direction.x)
		arena._basin_clock=Arena.BASIN_DAY_SECONDS*fposmod(float(route[2])-Arena.BASIN_INITIAL_PHASE,1.0)
		arena._sync_basin_sky()
		arena.set_rain_overcast(float(route[3]))
		world.set_rain_wetness(float(route[3]))
		world.set_graphics_ground_foliage(int(route[4]))
		var st:=Time.get_ticks_msec()
		var cut:=mini(st+55000,end)
		var measured=PackedFloat32Array()
		var max_tiles:=0
		var peak_groups:=0
		var rendered:=0
		var old:=Time.get_ticks_usec()
		while Time.get_ticks_msec()<cut:
			var elapsed:=float(Time.get_ticks_msec()-st)/1000.0
			var q:=p+direction*(elapsed*8.1)+side*sin(elapsed*.36)*8.2
			var height: float=world._rendered_height(q)
			var at: Vector3=world._world(q,height+2.35)
			if not at.is_finite():
				_printerr("nonfinite moving-camera position")
				break
			camera.position=at
			var target:=q+direction*18.0+side*sin(elapsed*.14)*3.2
			camera.look_at(world._world(target,lerpf(height,world._rendered_height(target),.49)+2.38))
			world.update_view(at,false)
			if rendered%22==0:
				arena.set_outdoor_view(true,false,-1.0,false,at)
				max_tiles=maxi(max_tiles,world.chunks.size())
				peak_groups=maxi(peak_groups,world._coarse.size())
				if world.chunks.size()>130:
					_printerr("unexpectedly large fine-terrain resident set")
					break
			RenderingServer.global_shader_parameter_set(&"crackshot_basin_motion_seconds",elapsed+lap*55.0)
			await RenderingServer.frame_post_draw
			var now:=Time.get_ticks_usec()
			if rendered>70: measured.append(float(now-old)/1000.0)
			old=now
			rendered+=1
		if failures>0: break
		if not measured.is_empty():
			measured.sort()
			var c:=measured.size()
			var last:=root.get_texture().get_image()
			var png:="%02d-zone%d.png"%[lap+1,lap%Routes.size()+1]
			if last.save_png(file_dir.path_join(png))!=OK: _printerr("could not write sample")
			var row:={"segment":lap+1,"region":lap%Routes.size()+1,"frames":c,
				"p50_interval_ms":measured[c >> 1],"p95_interval_ms":measured[int(c*.95)],
				"resident_tile_peak":max_tiles,"coarse_peak":peak_groups,"rain":float(route[3]),
				"grass_quality":int(route[4]),"capture":png}
			segments.append(row)
			print("WILDERNESS SOAK ",JSON.stringify(row))
			var report:=FileAccess.open(file_dir.path_join("running-report.json"),FileAccess.WRITE)
			if report!=null: report.store_string(JSON.stringify(segments,"\t"))
		lap+=1
	print("WILDERNESS SOAK END segments=",segments.size()," elapsed_sec=",float(Time.get_ticks_msec()-start)/1000.0)
	if failures==0 and not segments.is_empty(): print("CRACKSHOT WILDERNESS DEPTH SOAK PASS")
	quit(0 if failures==0 and not segments.is_empty() else 1)

func _printerr(message:String) -> void:
	failures+=1
	printerr("WILDERNESS SOAK FAIL: ",message)
