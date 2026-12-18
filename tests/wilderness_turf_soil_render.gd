extends SceneTree
const Arena := preload("res://scripts/arena.gd")
const SITES := [Vector2(-2650.,300.),Vector2(-3350.,1430.),Vector2(3020.,2930.),Vector2(-2650.,4850.),Vector2(-2650.,7250.),Vector2(-3020.,9070.)]
var folder: String
var failed := false

func _initialize() -> void:
	call_deferred(&"_run")

func _frame() -> Image:
	for i in 6: await RenderingServer.frame_post_draw
	return root.get_texture().get_image()

func _run() -> void:
	OS.unset_environment("CRACKSHOT_LEGACY_FRONTIER_FIXTURE")
	folder = ProjectSettings.globalize_path("res://build/turf-soil")
	var fixed := ""
	var old_finish := false
	for arg:String in OS.get_cmdline_user_args():
		if arg == "--old-finish": old_finish = true
		if arg.begins_with("--capture-dir="): folder=arg.get_slice("=",1)
		if arg.begins_with("--anchors="): fixed=arg.get_slice("=",1)
	DirAccess.make_dir_recursive_absolute(folder)
	var arena:=Arena.new()
	arena._basin_layout_override=1
	root.add_child(arena)
	arena.build()
	arena.set_process(false)
	arena.set_physics_process(false)
	var world:Node3D=arena.open_world
	var mat:ShaderMaterial=world._terrain_mat
	if old_finish: mat.set_shader_parameter(&"wilderness_close_finish",0.0)
	var cam:=Camera3D.new()
	root.add_child(cam)
	cam.fov=59.
	cam.far=3800.
	cam.make_current()
	var starts := {}
	if not fixed.is_empty():
		var result:Variant=JSON.parse_string(FileAccess.get_file_as_string(fixed))
		if result is Dictionary: starts=result
	var points:Dictionary={}
	var detail:Dictionary={}
	for index in SITES.size():
		var q:Vector2=SITES[index]
		var high:Vector3=world._world(q,world._rendered_height(q)+16.5)
		cam.position=high
		cam.look_at(high+Vector3(.14,-1.,.16))
		arena.set_outdoor_view(true,false,-1.,false,high)
		for i in 27:
			world.update_view(high,false)
			await RenderingServer.frame_post_draw
		mat.set_shader_parameter(&"wilderness_surface_debug",true)
		var mask:=await _frame()
		mat.set_shader_parameter(&"wilderness_surface_debug",false)
		var shape:=Vector2(mask.get_size())
		var best := [INF,INF,INF]
		var pixels := [Vector2.INF,Vector2.INF,Vector2.INF]
		var counts := [0,0,0]
		for y in range(22,mask.get_height()-22,4):
			for x in range(22,mask.get_width()-22,4):
				var shade:=mask.get_pixel(x,y)
				var k:=_kind(shade)
				if k<0: continue
				counts[k]+=1
				var good:=true
				for offset:Vector2i in [Vector2i(-13,0),Vector2i(13,0),Vector2i(0,-12),Vector2i(0,12)]:
					if _kind(mask.get_pixel(x+offset.x,y+offset.y))!=k:
						good=false
						break
				if not good: continue
				var pixel:=Vector2(x,y)
				var score:=pixel.distance_squared_to(shape*.5)
				if score<best[k]:
					best[k]=score
					pixels[k]=pixel
		detail[str(index)]=counts
		var found:Dictionary={}
		for k in 3:
			var key: String=["soil","turf","seam"][k]
			var tag:="%02d-%s"%[index,key]
			if starts.has(tag):
				var xy:Array=starts[tag]
				found[k]=Vector2(xy[0],xy[1])
				points[tag]=xy
				continue
			var selected:Vector2=pixels[k]
			if not selected.is_finite(): continue
			var screen:=selected*cam.get_viewport().get_visible_rect().size/shape
			var ray:=cam.project_ray_normal(screen)
			var low:=0.0
			var high_d:=52.0
			for i in 18:
				var sample:=high+ray*((low+high_d)*.5)
				if sample.y>world._rendered_height(world._map(sample)):
					low=(low+high_d)*.5
				else:
					high_d=(low+high_d)*.5
			var at:Vector2=world._map(high+ray*((low+high_d)*.5))
			found[k]=at
			points[tag]=[at.x,at.y]
		for k in found.keys():
			var at:Vector2=found[k]
			var eye_map:=at+Vector2(2.25,-2.40)
			var eye:Vector3=world._world(eye_map,world._rendered_height(eye_map)+1.68)
			cam.position=eye
			cam.look_at(world._world(at,world._rendered_height(at)+.065))
			arena.set_outdoor_view(true,false,-1.,false,eye)
			for i in 13:
				world.update_view(eye,false)
				await RenderingServer.frame_post_draw
			var img:=await _frame()
			var key:String=["soil","turf","seam"][k]
			if img.save_png(folder.path_join("%02d-%s.png"%[index,key]))!=OK: failed=true
	var file:=FileAccess.open(folder.path_join("anchors.json"),FileAccess.WRITE)
	file.store_string(JSON.stringify(points,"\t"))
	var metrics:=FileAccess.open(folder.path_join("mask-counts.json"),FileAccess.WRITE)
	metrics.store_string(JSON.stringify(detail,"\t"))
	print("WILDERNESS TURF/SOIL ",JSON.stringify(detail)," captures=",points.size())
	if not failed and points.size()>=11: print("WILDERNESS TURF/SOIL PASS")
	quit(0 if not failed and points.size()>=11 else 1)

func _kind(c:Color) -> int:
	if c.r<.26 and c.g>.75 and c.b<.26: return 0
	if c.r<.23 and c.g<.24 and c.b>.76: return 1
	# Mixed dirt and turf; gravel and the three specialty materials excluded.
	if c.r<.22 and c.g>.31 and c.b>.31 and c.g<.83 and c.b<.83: return 2
	return -1
