extends SceneTree
## Six matched vegetation views from the playable campaign. Re-run this
## script on each revision to capture the same world positions and angles.
const Arena := preload("res://scripts/arena.gd")
const World := preload("res://scripts/open_world.gd")
const Flora := preload("res://scripts/basin_flora.gd")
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
	for spec in [
		["grove",World.HUB_MAP+Vector2(-251.,233.),false],
		["wetland",Vector2(World.BASINS[0].x,World.BASINS[0].y)+Vector2(-217.,26.),true],
		["upland",World.HUB_MAP+Vector2(45.,760.),false],
	]:
		var label: String=spec[0]
		var pos: Vector2=spec[1]
		var watch: Vector3=world._world(pos,world._rendered_height(pos)+3.0)
		camera.position=watch
		for i in 48:
			world.update_view(watch,false)
			await process_frame
		var trees: Array[Vector3]=[]
		var herbs: Array[Vector3]=[]
		for tile in world.chunks.values():
			for batch in tile.get_children():
				if not batch is MultiMeshInstance3D: continue
				var name_matches := false
				var tall := false
				for n in Flora.LARGE_NAMES:
					if batch.name==n.replace(" ",""):
						name_matches=true
						tall=true
						break
				if not tall:
					for n in Flora.GROUND_NAMES:
						if batch.name==n.replace(" ",""):
							name_matches=true
							break
				if not name_matches: continue
				for j in batch.multimesh.instance_count:
					var point: Vector3=batch.to_global(batch.multimesh.get_instance_transform(j).origin)
					if point.distance_squared_to(watch)>150.0*150.0: continue
					if tall: trees.append(point)
					else: herbs.append(point)
		trees.sort_custom(func(a:Vector3,b:Vector3) -> bool: return a.distance_squared_to(watch)<b.distance_squared_to(watch))
		herbs.sort_custom(func(a:Vector3,b:Vector3) -> bool: return a.distance_squared_to(watch)<b.distance_squared_to(watch))
		_check(not trees.is_empty() and not herbs.is_empty(),label+" contains live plants")
		if trees.is_empty() or herbs.is_empty(): continue
		var tree: Vector3=trees[0]
		var herb: Vector3=herbs[0]
		await _pair_xyz(camera,world,label+"-tree",tree+Vector3(8.0,3.6,6.8),tree+Vector3.UP*4.8)
		await _pair_xyz(camera,world,label+"-plants",herb+Vector3(2.2,1.35,2.7),herb+Vector3.UP*.50)
	# The keep's natural ground is identical when only the wilderness
	# finish is disabled. Look straight down inside the footprint.
	var fortress = arena.main_fortress
	var at: Vector2 = fortress.footprint.get_center()
	var origin: Vector3 = world._world(at,world._rendered_height(at)+4.8)
	camera.position=origin
	camera.look_at(origin+Vector3(.09,-1.,.11))
	for i in 38:
		world.update_view(origin,false)
		await RenderingServer.frame_post_draw
	var ground_material: ShaderMaterial = world._terrain_mat
	_check(is_equal_approx(float(ground_material.get_shader_parameter(&"wilderness_ground_finish")),1.0),"wilderness ground finish enabled")
	var rect: Vector4=ground_material.get_shader_parameter(&"wilderness_keep_rect")
	_check(origin.x>rect.x and origin.z>rect.y and origin.x<rect.z and origin.z<rect.w,
		"protected terrain view lies inside the keep mask")
	var keep_images: Array[Image] = []
	for mode in [0.0,1.0,0.0]:
		ground_material.set_shader_parameter(&"wilderness_ground_finish",mode)
		for i in 5:
			await RenderingServer.frame_post_draw
		keep_images.append(root.get_texture().get_image())
	var off_on := _mean_delta(keep_images[0],keep_images[1])
	var off_off := _mean_delta(keep_images[0],keep_images[2])
	print("WILDERNESS KEEP CONTROL: off/on ",off_on,"; background motion control ",off_off)
	_check(off_on<off_off*1.5+.0006,"keep terrain unchanged within background motion tolerance")
	ground_material.set_shader_parameter(&"wilderness_ground_finish",1.0)
	RenderingServer.global_shader_parameter_set(NAME,1.0)
	var report := {"gpu":RenderingServer.get_video_adapter_name(),"screen_points":results,"timing":metrics}
	print("WORLD COHESION ",JSON.stringify(report))
	var f := FileAccess.open(folder.path_join("verification.json"),FileAccess.WRITE)
	_check(f!=null,"report writes")
	if f!=null:
		f.store_string(JSON.stringify(report,"\t"))
	if failures==0: print("CRACKSHOT WILDERNESS VEGETATION PASS")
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
	var timings := PackedFloat32Array()
	var frame := root.get_texture().get_image()
	_check(frame!=null and not frame.is_empty(),"rendered frame "+label)
	if frame==null or frame.is_empty():
		return
	_check(frame.save_png(folder.path_join("before-"+label+".png"))==OK,"PNG "+label)
	for j in 42:
		var start := Time.get_ticks_usec()
		camera.position=eye+camera.basis.x*sin(float(j)*.115)*.42
		camera.look_at(aim)
		await RenderingServer.frame_post_draw
		timings.append(float(Time.get_ticks_usec()-start)/1000.)
	timings.sort()
	metrics[label]=[{"median_ms":timings[21],"p95_ms":timings[39],"frames":timings.size()}]
	results[label]={"eye":str(eye),"aim":str(aim)}

func _mean_delta(a: Image,b: Image) -> float:
	var total := 0.0
	var samples := 0
	for y in range(4,a.get_height()-4,3):
		for x in range(4,a.get_width()-4,3):
			var p := a.get_pixel(x,y)
			var q := b.get_pixel(x,y)
			total+=absf(p.r-q.r)+absf(p.g-q.g)+absf(p.b-q.b)
			samples+=1
	return total/maxi(1,samples*3)
