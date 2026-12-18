extends SceneTree
## Real terrain and grass under the same natural daytime lighting.
## Use the actual ground mask to confirm each sampled patch is grass.
const Arena := preload("res://scripts/arena.gd")
const ZONES := [
	["amber",Vector2(-2650.,300.)],["lilac",Vector2(-3350.,1430.)],
	["brine",Vector2(3020.,2930.)],["olive",Vector2(-2650.,4850.)],
	["copper",Vector2(-2650.,7250.)],["ice-blue",Vector2(-3020.,9070.)],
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
	var world:Node3D=arena.open_world
	var terrain:ShaderMaterial=world._terrain_mat
	var camera:=Camera3D.new()
	root.add_child(camera)
	camera.fov=61.0
	camera.far=4800.0
	camera.make_current()
	var folder:=ProjectSettings.globalize_path("res://build/wilderness-palettes")
	for arg in OS.get_cmdline_user_args():
		if arg.begins_with("--capture-dir="): folder=arg.get_slice("=",1)
	DirAccess.make_dir_recursive_absolute(folder)
	var records: Array[Dictionary]=[]
	var colors: Array[Vector3]=[]
	for zone_index in ZONES.size():
		var item: Array=ZONES[zone_index]
		var samples := [Vector2.ZERO,Vector2(42,11),Vector2(-42,22),Vector2(25,-58),Vector2(-87,45),Vector2(115,20)]
		var best:=0
		var best_color:=Vector3.ZERO
		var best_image:Image
		for offset:Vector2 in samples:
			var point:Vector2=item[1]+offset
			if world.biome_at(point)!=zone_index: continue
			var at: Vector3=world._world(point,world._rendered_height(point)+18.4)
			camera.position=at
			camera.look_at(at+Vector3(.28,-.99,.22))
			arena.set_outdoor_view(true,false,-1.,false,at)
			for j in 24:
				world.update_view(at,false)
				await RenderingServer.frame_post_draw
			var color:=root.get_texture().get_image()
			terrain.set_shader_parameter(&"wilderness_surface_debug",true)
			for j in 5: await RenderingServer.frame_post_draw
			var mask:=root.get_texture().get_image()
			terrain.set_shader_parameter(&"wilderness_surface_debug",false)
			var count:=0
			var sum:=Vector3.ZERO
			for y in range(16,mask.get_height()-16,4):
				for x in range(16,mask.get_width()-16,4):
					var v:=mask.get_pixel(x,y)
					if v.b>.77 and v.r<.24 and v.g<.24:
						var c:=color.get_pixel(x,y)
						var rgb:=Vector3(c.r,c.g,c.b)
						var lum:=rgb.x+rgb.y+rgb.z
						if lum>.1:
							sum+=rgb/lum
							count+=1
			if count>best:
				best=count
				best_color=sum/maxi(1,count)
				best_image=color
			if best>3100: break
		if best_image!=null:
			_check(best_image.save_png(folder.path_join(str(item[0])+".png"))==OK,"live palette image "+str(item[0]))
		_check(best>110,"visible grass in "+str(item[0])+" (samples "+str(best)+")")
		records.append({"palette":item[0],"live_grass_samples":best,"chroma":str(best_color)})
		colors.append(best_color)
	var different:=0
	for i in colors.size():
		for j in range(i+1,colors.size()):
			if colors[i].distance_to(colors[j])>.024: different+=1
	_check(different>=12,"habitats remain visibly distinct under the same lighting")
	var output:=FileAccess.open(folder.path_join("verification.json"),FileAccess.WRITE)
	if output!=null: output.store_string(JSON.stringify({"contrasting_pairs":different,"palettes":records},"\t"))
	print("WILDERNESS PALETTES ",JSON.stringify({"contrasting_pairs":different,"palettes":records}))
	if failures==0: print("CRACKSHOT WILDERNESS PALETTE PASS")
	quit(0 if failures==0 else 1)

func _check(ok:bool,label:String) -> void:
	if not ok:
		failures+=1
		printerr("WILDERNESS PALETTES FAIL: ",label)
