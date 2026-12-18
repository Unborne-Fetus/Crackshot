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
		if label=="grove":
			var origin_grove := tree+Vector3(6.0,3.8,5.0)
			var mapped: Vector2=world._map(origin_grove)
			origin_grove.y=world._rendered_height(mapped)+3.4
			await _shade_pair(camera,world,origin_grove,tree+Vector3.UP*.73)
		await _pair_xyz(camera,world,label+"-plants",herb+Vector3(2.2,1.35,2.7),herb+Vector3.UP*.50)
		var patches: Array[Vector2]=[]
		for tile in world.chunks.values():
			for point: Vector2 in tile.get_meta(&"wilderness_frond_sites",[]):
				if point.distance_squared_to(pos)<100.0*100.0:
					patches.append(point)
		patches.sort_custom(func(a:Vector2,b:Vector2) -> bool: return a.distance_squared_to(pos)<b.distance_squared_to(pos))
		_check(not patches.is_empty(),label+" has live fern and scree sites")
		if not patches.is_empty():
			var patch: Vector2=patches[0]
			var v: Vector3=world._world(patch,world._rendered_height(patch))
			var a := patch+Vector2(2.7,-3.1)
			var at: Vector3 = world._world(a,world._rendered_height(a)+1.8)
			await _detail_pair(camera,world,label+"-habitat",at,v+Vector3.UP*.52)
	# Witness gravel, open clay and grass as actual separate rendered
	# areas. Palette debug is confined to this test and is never saved.
	await _grass_pair(camera,world,World.HUB_MAP+Vector2(-257.,228.),folder)
	var material: ShaderMaterial=world._terrain_mat
	var composition: Array[Dictionary] = []
	for loc in [
		World.HUB_MAP+Vector2(-251.,233.),
		World.HUB_MAP+Vector2(45.,760.),
		Vector2(861.,1058.),
		Vector2(-2650.,300.),
		Vector2(-2650.,4850.),
	]:
		var q: Vector2=loc
		var view_surface: Vector3=world._world(q,world._rendered_height(q)+14.5)
		camera.position=view_surface
		camera.look_at(view_surface+Vector3(.20,-.92,.43))
		for i in 32:
			world.update_view(view_surface,false)
			await RenderingServer.frame_post_draw
		var count := composition.size()
		var frame := root.get_texture().get_image()
		_check(frame.save_png(folder.path_join("separate-ground-%d.png"%count))==OK,"separate ground rendered")
		if count in [0,2,3]:
			material.set_shader_parameter(&"wilderness_scan_weight",0.0)
			for i in 4: await RenderingServer.frame_post_draw
			var preview := root.get_texture().get_image()
			_check(preview.save_png(folder.path_join("no-scan-%d.png"%count))==OK,"scan fallback rendered")
			var scan_delta := _mean_delta(preview,frame)
			results["scan-%d"%count]={"image_delta":scan_delta}
			_check(scan_delta>.00045,"subtle scanned relief visible at ground level")
			material.set_shader_parameter(&"wilderness_scan_weight",.91)
		material.set_shader_parameter(&"wilderness_surface_debug",true)
		for i in 5: await RenderingServer.frame_post_draw
		var pixels := root.get_texture().get_image()
		material.set_shader_parameter(&"wilderness_surface_debug",false)
		var amounts := [0,0,0]
		for y in range(22,pixels.get_height()-22,3):
			for x in range(22,pixels.get_width()-22,3):
				var c := pixels.get_pixel(x,y)
				if c.r>.72 and c.g<.32 and c.b<.32: amounts[0]+=1
				elif c.g>.72 and c.r<.32 and c.b<.32: amounts[1]+=1
				elif c.b>.72 and c.r<.32 and c.g<.32: amounts[2]+=1
		composition.append({"gravel":amounts[0],"dirt":amounts[1],"grass":amounts[2]})
		if count==0:
			await _capture_material_insets(camera,world,material,pixels)

		_check(pixels.save_png(folder.path_join("ground-mask-%d.png"%count))==OK,"surface witness saved")
	var seen := [0,0,0]
	for sample in composition:
		seen[0]+=sample.gravel
		seen[1]+=sample.dirt
		seen[2]+=sample.grass
	_check(seen[0]>900 and seen[1]>900 and seen[2]>900,"separate primary areas for gravel, clay and grass")
	results["ground-families"]={"per_view":composition,"dominant_samples":seen}
	# The keep's natural ground is identical when only the wilderness
	# finish is disabled. Look straight down inside the footprint.
	var fortress = arena.main_fortress
	var at: Vector2 = fortress.footprint.get_center()
	var origin: Vector3 = world._world(at,world._rendered_height(at)+4.8)
	camera.position=origin
	arena.set_outdoor_view(true,false,-1.0,false,origin)
	_check(arena._wilderness_light_mix==0.0,"wilderness lighting isolated from the Crown")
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
	if failures==0: print("CRACKSHOT WILDERNESS DEPTH RENDER PASS")
	quit(0 if failures==0 else 1)

func _pair(camera: Camera3D,world: Node3D,label: String,at: Vector2,aim: Vector2,eye_y: float,target_y: float) -> void:
	await _pair_xyz(camera,world,label,world._world(at,world._rendered_height(at)+eye_y),
		world._world(aim,world._rendered_height(aim)+target_y))

func _pair_xyz(camera: Camera3D,world: Node3D,label: String,eye: Vector3,aim: Vector3) -> void:
	world.get_parent().set_outdoor_view(true,false,-1.0,false,eye)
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

func _detail_pair(camera: Camera3D,world: Node3D,label: String,eye: Vector3,aim: Vector3) -> void:
	camera.position=eye
	camera.look_at(aim)
	for i in 30:
		world.update_view(eye,false)
		await RenderingServer.frame_post_draw
	var parts: Array[MeshInstance3D] = []
	for tile in world.chunks.values():
		for n in [&"WildernessScree",&"WildernessFronds"]:
			var part := tile.get_node_or_null(NodePath(n)) as MeshInstance3D
			if part!=null:
				parts.append(part)
	var frames: Array[Image] = []
	for mode in [false,true]:
		for part in parts:
			part.visible=mode
		for i in 14:
			await RenderingServer.frame_post_draw
		var frame := root.get_texture().get_image()
		_check(frame.save_png(folder.path_join(("modeled-" if mode else "undressed-")+label+".png"))==OK,label+" detail image")
		frames.append(frame)
	var delta := _mean_delta(frames[0],frames[1])
	results[label]={"geometry_delta":delta}
	_check(delta>.001,label+" visibly changes with modeled geometry")

func _shade_pair(camera:Camera3D,world:Node3D,eye:Vector3,aim:Vector3) -> void:
	camera.position=eye
	camera.look_at(aim)
	for i in 30:
		world.update_view(eye,false)
		await RenderingServer.frame_post_draw
	var image_pair: Array[Image] = []
	var samples: Array[PackedFloat32Array] = [PackedFloat32Array(),PackedFloat32Array()]
	for repeat in 2:
		for mode in ([0,1] if repeat==0 else [1,0]):
			world.set_wilderness_canopy_shadows_enabled(mode==1)
			for i in 36:
				await RenderingServer.frame_post_draw
			if repeat==0:
				var frame := root.get_texture().get_image()
				image_pair.append(frame)
				_check(frame.save_png(folder.path_join(("canopy-shade-" if mode==1 else "unshaded-")+"grove.png"))==OK,"canopy shade frame")
			for j in 120:
				var t := Time.get_ticks_usec()
				camera.position=eye+Vector3(sin(float(j)*.058)*.47,0.0,0.0)
				camera.look_at(aim)
				await RenderingServer.frame_post_draw
				samples[mode].append(float(Time.get_ticks_usec()-t)/1000.)
			camera.position=eye
			camera.look_at(aim)
	world.set_wilderness_canopy_shadows_enabled(true)
	var change := _mean_delta(image_pair[0],image_pair[1])
	results["grove-shadow-test"]={"image_delta":change}
	for mode in 2:
		samples[mode].sort()
		metrics["shade-%d"%mode]={"frames":samples[mode].size(),"median_ms":samples[mode][120],"p95_ms":samples[mode][228]}
	_check(change>.002,"visible native canopy shadow")

func _grass_pair(camera:Camera3D,world:Node3D,q:Vector2,destination:String) -> void:
	var eye: Vector3=world._world(q,world._rendered_height(q)+2.4)
	camera.position=eye
	camera.look_at(eye+Vector3(.36,-.38,.84))
	for i in 35:
		world.update_view(eye,false)
		await RenderingServer.frame_post_draw
	var patches: Array[MeshInstance3D]=[]
	for tile in world.chunks.values():
		var node := tile.get_node_or_null("WildernessShortGrass") as MeshInstance3D
		if node!=null:
			patches.append(node)
	var found := Vector3.INF
	var closest := INF
	for patch in patches:
		for at: Vector3 in patch.get_meta(&"short_grass_anchors",PackedVector3Array()):
			var dist := at.distance_squared_to(eye)
			if dist<closest:
				closest=dist
				found=at
	_check(found.is_finite(),"live turf anchor available")
	if found.is_finite():
		var hq: Vector2=world._map(found+Vector3(1.7,0.,1.9))
		camera.position=world._world(hq,world._rendered_height(hq)+1.38)
		camera.look_at(found+Vector3.UP*.19)
	var frames: Array[Image]=[]
	for visible in [false,true]:
		for mesh in patches: mesh.visible=visible
		for i in 7: await RenderingServer.frame_post_draw
		var frame := root.get_texture().get_image()
		frames.append(frame)
		_check(frame.save_png(destination.path_join("short-grass-"+("on" if visible else "off")+".png"))==OK,"short grass crop")
	var variation := _mean_delta(frames[0],frames[1])
	_check(variation>.00008,"short blades are visible in live terrain")
	results["short-grass"]={"image_delta":variation,"tile_batches":patches.size()}

func _capture_material_insets(camera:Camera3D,world:Node3D,material:ShaderMaterial,mask:Image) -> void:
	var positions: Array[Vector2] = []
	for family in 3:
		var selected := Vector2.INF
		var best := INF
		for y in range(65,mask.get_height()-65,4):
			for x in range(65,mask.get_width()-65,4):
				var c := mask.get_pixel(x,y)
				var vals := Vector3(c.r,c.g,c.b)
				if vals[family]<.86 or vals[(family+1)%3]>.19 or vals[(family+2)%3]>.19:
					continue
				var interior := true
				for off: Vector2i in [Vector2i(-12,0),Vector2i(12,0),Vector2i(0,-12),Vector2i(0,12)]:
					var sample:=mask.get_pixel(x+off.x,y+off.y)
					var rgb:=Vector3(sample.r,sample.g,sample.b)
					if rgb[family]<.79 or rgb[(family+1)%3]>.27 or rgb[(family+2)%3]>.27:
						interior=false
						break
				if not interior: continue
				var uv := Vector2(x,y)
				var dist := uv.distance_squared_to(Vector2(mask.get_width(),mask.get_height())*.5)
				if dist<best:
					selected=uv
					best=dist
		_check(selected.is_finite(),"macro view has pure surface family")
		if not selected.is_finite(): continue
		var local_pixel := selected*camera.get_viewport().get_visible_rect().size/Vector2(mask.get_size())
		var origin := camera.project_ray_origin(local_pixel)
		var direction := camera.project_ray_normal(local_pixel)
		var lower := 0.0
		var upper := 58.0
		for i in 14:
			var mid := (lower+upper)*.5
			var probe := origin+direction*mid
			if probe.y>world._rendered_height(world._map(probe)):
				lower=mid
			else:
				upper=mid
		positions.append(world._map(origin+direction*((lower+upper)*.5)))
	var names := ["gravel","dirt","grass"]
	for i in positions.size():
		var q := positions[i]
		var focus: Vector3=world._world(q,world._rendered_height(q)+.019)
		var tile_eye: Vector2=q+Vector2(1.25,-1.7)
		camera.position=world._world(tile_eye,world._rendered_height(tile_eye)+1.9)
		camera.look_at(focus)
		for j in 8: await RenderingServer.frame_post_draw
		for enabled in [false,true]:
			material.set_shader_parameter(&"wilderness_scan_weight",.91 if enabled else 0.0)
			for j in 8: await RenderingServer.frame_post_draw
			var img := root.get_texture().get_image()
			_check(img.save_png(folder.path_join("scan-macro-%s-%s.png"%[names[i],"on" if enabled else "off"]))==OK,"macro dirt/gravel/grass screenshot")
	material.set_shader_parameter(&"wilderness_scan_weight",.91)
