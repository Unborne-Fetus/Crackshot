extends SceneTree
## Render actual live-world surfaces in the standard campaign, no fixtures
## or model-room stand-ins. Identical camera/view and shader toggle only.
const Arena := preload("res://scripts/arena.gd")
const World := preload("res://scripts/open_world.gd")
const Bore := preload("res://scripts/frontier_tunnels.gd")
const NAME := &"crackshot_field_cohesion"
var failures := 0
var results := {}
var metrics := {}
var folder: String

func _initialize() -> void:
	call_deferred(&"_run")

func _check(ok: bool,message: String) -> void:
	if not ok:
		printerr("WORLD COHESION FAIL: ",message)
		failures += 1

func _run() -> void:
	OS.unset_environment("CRACKSHOT_LEGACY_FRONTIER_FIXTURE")
	if DisplayServer.get_name()=="headless":
		push_error("A display is needed for wilderness comparisons")
		quit(1)
		return
	folder = ProjectSettings.globalize_path("res://build/world-cohesion")
	for arg in OS.get_cmdline_user_args():
		if arg.begins_with("--capture-dir="):
			folder = arg.get_slice("=",1)
	_check(DirAccess.make_dir_recursive_absolute(folder)==OK,"capture folder")
	DisplayServer.window_set_vsync_mode(DisplayServer.VSYNC_DISABLED)
	var arena := Arena.new()
	arena._basin_layout_override = 1
	root.add_child(arena)
	arena.build()
	arena.set_outdoor_view(true)
	var world: Node3D = arena.open_world
	_check(not world.legacy_overworld_structures,"normal campaign terrain")
	var camera := Camera3D.new()
	camera.fov = 67.0
	camera.far = 3800.0
	root.add_child(camera)
	camera.make_current()
	var soil := World.HUB_MAP+Vector2(-251.,233.)
	await _pair(camera,world,"stone-soil",soil,soil+Vector2(-4.,7.),2.3,.4)
	var bank := Vector2(World.BASINS[0].x,World.BASINS[0].y)
	var overlook := bank+Vector2(-217.,26.)
	await _pair(camera,world,"basin-waterline",overlook,bank+Vector2(-58.,10.),8.,.65)
	var arch: Vector2 = World.HUB_MAP+World.EROSION_LANDMARKS[0][0]
	await _pair(camera,world,"wilderness-ridge",arch-Vector2(52.,93.),arch,33.,9.)
	_check(not world._tunnels.is_empty(),"tunnel/road network loaded")
	if not world._tunnels.is_empty():
		var t: Dictionary = world._tunnels[0]
		var view: Vector2 = t.a+t.dir*(-Bore.DECK_EXTENSION-7.0)+t.cross*2.55
		var aim_d := maxf(18.0,t.roof_first+5.0)
		var aim: Vector2 = t.a+t.dir*aim_d
		await _pair(camera,world,"road-and-metal-portal",view,aim,2.7,
			Bore.deck(t,aim_d)+2.1-world._rendered_height(aim))
		var mid := lerpf(t.roof_first,t.roof_last,.24)
		var track: Vector2 = t.a+t.dir*mid+t.cross*2.1
		var target: Vector2 = t.a+t.dir*(mid+18.)
		await _pair(camera,world,"cast-liner-and-metal",track,target,
			Bore.deck(t,mid)+1.8-world._rendered_height(track),
			Bore.deck(t,mid+18.)+2.6-world._rendered_height(target))
	var keep := arena.main_fortress
	if is_instance_valid(keep):
		var front:Vector3=keep.rooms[0]-Vector3.BACK*28.5
		var eye := front+Vector3(-6.40,1.62,11.50)
		arena.set_outdoor_view(true,false,-1.0,false,eye)
		await _pair_xyz(camera,world,"gatehouse-stone-and-bronze",eye,front+Vector3(-9.85,2.11,13.40))
	RenderingServer.global_shader_parameter_set(NAME,1.0)
	var report := {"gpu":RenderingServer.get_video_adapter_name(),"screen_points":results,"timing":metrics}
	print("WORLD COHESION ",JSON.stringify(report))
	var f := FileAccess.open(folder.path_join("verification.json"),FileAccess.WRITE)
	_check(f!=null,"report writes")
	if f!=null:
		f.store_string(JSON.stringify(report,"\t"))
	if failures==0: print("CRACKSHOT WORLD COHESION PASS")
	quit(0 if failures==0 else 1)

func _pair(camera: Camera3D,world: Node3D,label: String,at: Vector2,aim: Vector2,eye_y: float,target_y: float) -> void:
	await _pair_xyz(camera,world,label,world._world(at,world._rendered_height(at)+eye_y),
		world._world(aim,world._rendered_height(aim)+target_y))

func _pair_xyz(camera: Camera3D,world: Node3D,label: String,eye: Vector3,aim: Vector3) -> void:
	camera.position=eye
	camera.look_at(aim)
	for i in 28:
		world.update_view(eye,false)
		await RenderingServer.frame_post_draw
	var first: Image
	var timings: Array = [[],[]]
	for repeat in 2:
		for mode in ([0,1] if repeat==0 else [1,0]):
			RenderingServer.global_shader_parameter_set(NAME,float(mode))
			for i in 25:
				await RenderingServer.frame_post_draw
			if repeat==0:
				var frame := root.get_texture().get_image()
				_check(frame!=null and not frame.is_empty(),"rendered frame "+label)
				if frame==null or frame.is_empty():
					return
				_check(frame.save_png(folder.path_join(("%s-%s.png"%["before" if mode==0 else "after",label])))==OK,"PNG "+label)
				if mode==0:
					first=frame
				else:
					var changed := 0
					var sampled := 0
					var sum := 0.0
					for y in range(5,frame.get_height()-5,6):
						for x in range(5,frame.get_width()-5,6):
							var older := first.get_pixel(x,y)
							var newer := frame.get_pixel(x,y)
							var diff := absf(older.r-newer.r)+absf(older.g-newer.g)+absf(older.b-newer.b)
							sum += diff/3.
							if diff>.033: changed+=1
							sampled+=1
					results[label]={"changed_percent":100.*float(changed)/sampled,"mean_rgb_delta":sum/sampled}
			var samples := PackedFloat32Array()
			for j in 42:
				var start := Time.get_ticks_usec()
				camera.position=eye+camera.basis.x*sin(float(j)*.115)*.42
				camera.look_at(aim)
				await RenderingServer.frame_post_draw
				samples.append(float(Time.get_ticks_usec()-start)/1000.)
			timings[mode].append_array(Array(samples))
			camera.position=eye
			camera.look_at(aim)
	for i in 2:
		var data: Array = timings[i]
		data.sort()
		timings[i]={"median_ms":data[42],"p95_ms":data[79],"frames":data.size()}
	metrics[label]=timings
