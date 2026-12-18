extends SceneTree
## Capture actual terrain in the normal game, not effects in a model room.
const Arena := preload("res://scripts/arena.gd")
const World := preload("res://scripts/open_world.gd")
const Wind := preload("res://scripts/wilderness_wind.gd")
const TIME_NAME := &"crackshot_basin_motion_seconds"
var failures:=0
var results:Dictionary={}
var folder:String

func _initialize() -> void:
	call_deferred(&"_run")

func _run() -> void:
	OS.unset_environment("CRACKSHOT_LEGACY_FRONTIER_FIXTURE")
	var arena:=Arena.new()
	arena._basin_layout_override=1
	root.add_child(arena)
	arena.build()
	arena.set_process(false)
	arena.set_physics_process(false)
	var world:Node3D=arena.open_world
	var camera:=Camera3D.new()
	camera.fov=57.0
	camera.far=3600.0
	root.add_child(camera)
	camera.make_current()
	folder=ProjectSettings.globalize_path("res://build/wilderness-wind")
	for arg in OS.get_cmdline_user_args():
		if arg.begins_with("--capture-dir="): folder=arg.get_slice("=",1)
	DirAccess.make_dir_recursive_absolute(folder)
	var search: Array[Vector2]=[World.HUB_MAP+Vector2(-251.,233.),Vector2(943.,1035.),Vector2(-2650.,300.)]
	for spot in search:
		var h:float=world._rendered_height(spot)
		var eye:Vector3=world._world(spot,h+3.2)
		camera.position=eye
		camera.look_at(eye+Vector3(.22,-.13,-.9))
		arena.set_outdoor_view(true,false,-1.,false,eye)
		for i in 40:
			world.update_view(eye,false)
			await RenderingServer.frame_post_draw
		var weed:=_nearest(world,spot,&"wilderness_tumbleweed_sites")
		var sand:=_nearest(world,spot,&"wilderness_sand_wind_sites")
		var brush:=_densest(world,spot)
		if not results.has("tumbleweeds") and not weed.is_empty():
			await _wind_pair(world,camera,weed,false)
		if not results.has("dune-sand") and not sand.is_empty():
			await _wind_pair(world,camera,sand,true)
		if not results.has("underbrush") and not brush.is_empty():
			await _brush_pair(world,camera,brush)
		if results.size()==3: break
	_check(results.size()==3,"all three effects visible in the normal world")
	if failures==0: print("CRACKSHOT WILDERNESS WIND RENDER PASS")
	print("WILDERNESS WIND ",JSON.stringify(results))
	var f:=FileAccess.open(folder.path_join("verification.json"),FileAccess.WRITE)
	if f!=null: f.store_string(JSON.stringify(results,"\t"))
	quit(0 if failures==0 else 1)

func _nearest(w:Node3D,q:Vector2,tag:StringName) -> Dictionary:
	var best:=INF
	var found:Dictionary={}
	for tile in w.chunks.values():
		var points:Array=tile.get_meta(tag,[])
		for i in points.size():
			var at:Vector2=points[i]
			var d:=at.distance_squared_to(q)
			if d<best:
				best=d
				found={"tile":tile,"q":at,"i":i}
	return found

func _densest(world:Node3D,center:Vector2) -> Dictionary:
	var score:float=-INF
	var result:Dictionary={}
	for tile in world.chunks.values():
		var plants:Array=tile.get_meta(&"wilderness_brush_sites",[])
		for point:Vector2 in plants:
			var d:=point.distance_to(center)
			if d>110.0: continue
			var close:=0
			for other:Vector2 in plants:
				if point.distance_squared_to(other)<158.0: close+=1
			var w:=float(close)-d*.028
			if w>score:
				score=w
				result={"tile":tile,"q":point,"i":0}
	return result

func _wind_pair(world:Node3D,camera:Camera3D,hit:Dictionary,sand:bool) -> void:
	var name:="WildernessWindSand" if sand else "WildernessTumbleweeds"
	var label:="dune-sand" if sand else "tumbleweeds"
	var tile:Node3D=hit.tile
	var point:Vector2=hit.q
	var node:=tile.get_node_or_null(name) as MultiMeshInstance3D
	if node==null: return
	var data:=node.multimesh.get_instance_custom_data(hit.i)
	var wind:=Vector2(data.r,-data.g)
	var side:=Vector2(-wind.y,wind.x)
	var trail:=7.8+3.7*data.a if sand else 14.0+6.0*data.a
	var eye_at:=point+wind*trail*.43+side*(9.3 if sand else 7.9)-wind*2.7
	var true_eye:Vector3=world._world(eye_at,world._rendered_height(eye_at)+(3.1 if sand else 1.8))
	var aim_at:=point+wind*trail*.43
	var aim:Vector3=world._world(aim_at,world._rendered_height(aim_at)+(.58 if sand else .64))
	camera.position=true_eye
	camera.look_at(aim)
	for i in 23:
		world.update_view(true_eye,false)
		await RenderingServer.frame_post_draw
	if not is_instance_valid(node): return
	var cycle:=3.3+data.a*2.6 if sand else 10.6+data.a*4.3
	var t1:=fposmod(.27-data.a,1.0)*cycle+cycle*3.0
	var t2:=fposmod(.65-data.a,1.0)*cycle+cycle*3.0
	var frames:Array[Image]=[]
	for mode in [0,1,2,3]:
		node.visible=mode%2==1
		RenderingServer.global_shader_parameter_set(TIME_NAME,t1 if mode<2 else t2)
		for j in 6: await RenderingServer.frame_post_draw
		var frame:=root.get_texture().get_image()
		frames.append(frame)
		_check(frame.save_png(folder.path_join(label+"-%d.png"%mode))==OK,label+" screenshot")
	node.visible=true
	var delta:=maxf(_mean(frames[0],frames[1]),_mean(frames[2],frames[3]))
	var motion:=_effect_motion(frames)
	var lower:=.000065 if sand else .000085
	_check(delta>lower,label+" is visible with a same-time control")
	_check(motion>.000055,label+" visibly moves after removing background motion")
	if delta>lower:
		results[label]={"difference":delta,"isolated_motion":motion,"cycles":[t1,t2],"at":str(point)}
		for i in 30:
			RenderingServer.global_shader_parameter_set(TIME_NAME,t1+float(i)*.10)
			await RenderingServer.frame_post_draw
			var snap:=root.get_texture().get_image()
			snap.resize(640,360,Image.INTERPOLATE_LANCZOS)
			_check(snap.save_jpg(folder.path_join("%s-wind-%02d.jpg"%[label,i]),.85)==OK,label+" motion frame")
		if sand:
			world.set_rain_wetness(.98)
			RenderingServer.global_shader_parameter_set(TIME_NAME,t1)
			var wet:Array[Image]=[]
			for visible in [false,true]:
				node.visible=visible
				for frame in 6: await RenderingServer.frame_post_draw
				wet.append(root.get_texture().get_image())
			var remaining_dust:=_mean(wet[0],wet[1])
			_check(remaining_dust<delta*.30+.00006,"wet sand suppresses the airborne dust")
			results[label]["wet_effect_delta"]=remaining_dust
			world.set_rain_wetness(0.0)
			node.visible=true


func _effect_motion(frames:Array[Image]) -> float:
	var samples:=0
	var total:=0.0
	for y in range(7,frames[0].get_height()-7,3):
		for x in range(7,frames[0].get_width()-7,3):
			var a:=frames[0].get_pixel(x,y)
			var b:=frames[1].get_pixel(x,y)
			var c:=frames[2].get_pixel(x,y)
			var d:=frames[3].get_pixel(x,y)
			total+=absf((b.r-a.r)-(d.r-c.r))+absf((b.g-a.g)-(d.g-c.g))+absf((b.b-a.b)-(d.b-c.b))
			samples+=3
	return total/maxi(1,samples)

func _brush_pair(world:Node3D,camera:Camera3D,hit:Dictionary) -> void:
	var q:Vector2=hit.q
	var eye_q:=q+Vector2(4.2,-4.9)
	var at:Vector3=world._world(eye_q,world._rendered_height(eye_q)+2.14)
	var look:Vector3=world._world(q,world._rendered_height(q)+.72)
	camera.position=at
	camera.look_at(look)
	for i in 28:
		world.update_view(at,false)
		await RenderingServer.frame_post_draw
	var nodes:Array[MultiMeshInstance3D]=[]
	for tile in world.chunks.values():
		for k in 12:
			var m:=tile.get_node_or_null("WildernessBrush"+str(k)) as MultiMeshInstance3D
			if m!=null: nodes.append(m)
	var frames:Array[Image]=[]
	for mode in [false,true]:
		for m in nodes: m.visible=mode
		RenderingServer.global_shader_parameter_set(TIME_NAME,24.6)
		for j in 7: await RenderingServer.frame_post_draw
		var frame:=root.get_texture().get_image()
		frames.append(frame)
		_check(frame.save_png(folder.path_join("underbrush-"+("after" if mode else "before")+".png"))==OK,"underbrush screenshot")
	var bend_at:Vector3=world._world(q,world._rendered_height(q))
	RenderingServer.global_shader_parameter_set(&"crackshot_leaf_brush_body",Vector4(bend_at.x,bend_at.y,bend_at.z,1.76))
	RenderingServer.global_shader_parameter_set(&"crackshot_leaf_brush_tail",Vector4(bend_at.x-.43,bend_at.y,bend_at.z,.85))
	RenderingServer.global_shader_parameter_set(TIME_NAME,24.6)
	for i in 8: await RenderingServer.frame_post_draw
	var brushed:=root.get_texture().get_image()
	_check(brushed.save_png(folder.path_join("underbrush-bends.png"))==OK,"visual brush response photo")
	var bend_delta:=_mean(frames[1],brushed)
	RenderingServer.global_shader_parameter_set(&"crackshot_leaf_brush_body",Vector4.ZERO)
	RenderingServer.global_shader_parameter_set(&"crackshot_leaf_brush_tail",Vector4.ZERO)
	var delta:=_mean(frames[0],frames[1])
	if delta>.0011 and bend_delta>.000045: results["underbrush"]={"difference":delta,"tile_batches":nodes.size(),"visual_bend":bend_delta,"at":str(q)}

func _mean(a:Image,b:Image) -> float:
	var n:=0
	var s:=0.0
	for y in range(9,a.get_height()-9,3):
		for x in range(9,a.get_width()-9,3):
			var p:=a.get_pixel(x,y)
			var q:=b.get_pixel(x,y)
			s+=absf(p.r-q.r)+absf(p.g-q.g)+absf(p.b-q.b)
			n+=3
	return s/maxi(n,1)

func _check(ok:bool,label:String) -> void:
	if not ok:
		failures+=1
		printerr("WILDERNESS WIND RENDER FAIL: ",label)
