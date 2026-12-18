extends SceneTree
## Uses the game's actual rendered terrain masks to pick clean in-world
## close-ups of sand, solid rock and clay, rather than lab swatches.
const Arena := preload("res://scripts/arena.gd")
const World := preload("res://scripts/open_world.gd")
const TYPES := ["sand","stone","clay"]
const BEDS := [
	Vector2(-253.,5350.),Vector2(40.,6240.),Vector2(941.,1071.),
	Vector2(-2650.,300.),Vector2(-2650.,4850.),Vector2(-2650.,7770.),
	Vector2(240.,4730.),Vector2(-3010.,8975.),Vector2(3850.,2760.)
]
var failures:=0

func _initialize() -> void:
	call_deferred(&"_run")

func _run() -> void:
	OS.unset_environment("CRACKSHOT_LEGACY_FRONTIER_FIXTURE")
	var arena:=Arena.new()
	arena._basin_layout_override=1
	root.add_child(arena)
	arena.build()
	var world: Node3D=arena.open_world
	var material: ShaderMaterial=world._terrain_mat
	var camera:=Camera3D.new()
	root.add_child(camera)
	camera.fov=58.0
	camera.far=4400.0
	camera.make_current()
	DisplayServer.window_set_vsync_mode(DisplayServer.VSYNC_DISABLED)
	var folder:=ProjectSettings.globalize_path("res://build/wilderness-strata")
	for arg in OS.get_cmdline_user_args():
		if arg.begins_with("--capture-dir="): folder=arg.get_slice("=",1)
	DirAccess.make_dir_recursive_absolute(folder)
	var found: Dictionary={}
	var samples := [0,0,0]
	for index in BEDS.size():
		var q: Vector2=BEDS[index]
		var high: Vector3=world._world(q,world._rendered_height(q)+19.5)
		camera.position=high
		camera.look_at(high+Vector3(.24,-.96,.26))
		arena.set_outdoor_view(true,false,-1.,false,high)
		for i in 27:
			world.update_view(high,false)
			await RenderingServer.frame_post_draw
		material.set_shader_parameter(&"wilderness_surface_debug",true)
		for i in 5: await RenderingServer.frame_post_draw
		var mask := root.get_texture().get_image()
		material.set_shader_parameter(&"wilderness_surface_debug",false)
		for j in 4: await RenderingServer.frame_post_draw
		var frame:=root.get_texture().get_image()
		frame.save_png(folder.path_join("strata-overview-%02d.png"%index))
		var best := [INF,INF,INF]
		var best_pixel := [Vector2.INF,Vector2.INF,Vector2.INF]
		for y in range(45,mask.get_height()-45,4):
			for x in range(45,mask.get_width()-45,4):
				var v:=mask.get_pixel(x,y)
				var kind:=_seen(v)
				if kind<0: continue
				samples[kind]+=1
				if found.has(kind): continue
				var near := true
				for off: Vector2i in [Vector2i(-24,0),Vector2i(24,0),Vector2i(0,-24),Vector2i(0,24)]:
					if _seen(mask.get_pixel(x+off.x,y+off.y))!=kind:
						near=false
						break
				if not near: continue
				var pixel := Vector2(x,y)
				var score:=pixel.distance_squared_to(Vector2(mask.get_size())*.5)
				if score<best[kind]:
					best[kind]=score
					best_pixel[kind]=pixel
		# Find focus positions before moving the camera used for ray projection.
		for k in 3:
			var pixel: Vector2=best_pixel[k]
			if not pixel.is_finite(): continue
			var pos:=pixel*camera.get_viewport().get_visible_rect().size/Vector2(mask.get_size())
			var origin:=camera.project_ray_origin(pos)
			var ray:=camera.project_ray_normal(pos)
			var a:=0.0
			var b:=58.0
			for _i in 15:
				var t:=(a+b)*.5
				var at:=origin+ray*t
				if at.y>world._rendered_height(world._map(at)):
					a=t
				else:
					b=t
			found[k]=world._map(origin+ray*((a+b)*.5))
		if found.size()==3 and samples.all(func(n): return n>1200): break
	_check(found.size()==3,"real world contains pure sand, stone and clay patches")
	for k in found:
		var at: Vector2=found[k]
		var focus: Vector3=world._world(at,world._rendered_height(at)+.08)
		var eye_at:=at+Vector2(1.45,-1.70)
		var eye: Vector3=world._world(eye_at,world._rendered_height(eye_at)+1.9)
		camera.position=eye
		camera.look_at(focus)
		for i in 31:
			world.update_view(eye,false)
			await RenderingServer.frame_post_draw
		for scan in [false,true]:
			material.set_shader_parameter(&"wilderness_scan_weight",.91 if scan else 0.0)
			for j in 7: await RenderingServer.frame_post_draw
			var img:=root.get_texture().get_image()
			_check(img.save_png(folder.path_join(TYPES[k]+("-scan.png" if scan else "-base.png")))==OK,"in-game close-up")
	material.set_shader_parameter(&"wilderness_scan_weight",.91)
	if found.has(1):
		var stone_at: Vector2=found[1]
		var st: Vector3=world._world(stone_at,world._rendered_height(stone_at)+.08)
		var look_from:=stone_at+Vector2(1.45,-1.70)
		camera.position=world._world(look_from,world._rendered_height(look_from)+1.9)
		camera.look_at(st)
		arena.set_sun_shadow_enabled(false)
		for i in 19:
			world.update_view(camera.position,false)
			await RenderingServer.frame_post_draw
		var plain:=root.get_texture().get_image()
		_check(plain.save_png(folder.path_join("stone-shadow-control.png"))==OK,"stone shadow diagnostic")
		arena.set_sun_shadow_enabled(true)
	print("WILDERNESS STRATA ",JSON.stringify({"sand":samples[0],"bedrock":samples[1],"clay":samples[2],"sites":found}))
	_check(samples.all(func(n): return n>1000),"significant distinct screen areas")
	if failures==0: print("CRACKSHOT WILDERNESS STRATA PASS")
	quit(0 if failures==0 else 1)

func _seen(c: Color) -> int:
	if c.r>.76 and c.g>.76 and c.b<.26: return 0
	if c.r>.76 and c.g<.26 and c.b>.76: return 1
	if c.r<.26 and c.g>.76 and c.b>.76: return 2
	return -1

func _check(ok:bool,label:String) -> void:
	if not ok:
		failures+=1
		printerr("WILDERNESS STRATA FAIL: ",label)
