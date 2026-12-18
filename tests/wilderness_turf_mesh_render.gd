extends SceneTree
const Arena:=preload("res://scripts/arena.gd")
const Turf:=preload("res://scripts/wilderness_short_grass.gd")
const GPS:=[Vector2(-2650.,300.),Vector2(-3350.,1430.),Vector2(3020.,2930.),Vector2(-2650.,4850.),Vector2(-2650.,7250.),Vector2(-3020.,9070.)]
func _initialize() -> void:
	call_deferred(&"_run")
func _run() -> void:
	var folder:=ProjectSettings.globalize_path("res://build/turf-witness")
	var fixed:=""
	for arg:String in OS.get_cmdline_user_args():
		if arg.begins_with("--capture-dir="): folder=arg.get_slice("=",1)
		if arg.begins_with("--anchors="): fixed=arg.get_slice("=",1)
	DirAccess.make_dir_recursive_absolute(folder)
	var starts:Dictionary={}
	if not fixed.is_empty():
		var raw:Variant=JSON.parse_string(FileAccess.get_file_as_string(fixed))
		if raw is Dictionary: starts=raw
	var arena:=Arena.new()
	arena._basin_layout_override=1
	root.add_child(arena)
	arena.build()
	arena.set_process(false)
	arena.set_physics_process(false)
	var world:Node3D=arena.open_world
	var camera:=Camera3D.new()
	root.add_child(camera)
	camera.fov=50.0
	camera.far=3000.0
	camera.make_current()
	var chosen:Dictionary={}
	for i in GPS.size():
		var key:=str(i)
		var search:Vector2=GPS[i]
		var watch:Vector3=world._world(search,world._rendered_height(search)+2.)
		camera.position=watch
		camera.look_at(watch+Vector3(.1,-.32,-.7))
		arena.set_outdoor_view(true,false,-1.,false,watch)
		for tick in 30:
			world.update_view(watch,false)
			await RenderingServer.frame_post_draw
		var pos:=Vector3.INF
		if starts.has(key):
			var arr:Array=starts[key]
			pos=Vector3(arr[0],arr[1],arr[2])
		else:
			var best:float=-INF
			for tile:Node3D in world.chunks.values():
				var patch:=tile.get_node_or_null("WildernessShortGrass") as MeshInstance3D
				if patch==null: continue
				var anchors:PackedVector3Array=patch.get_meta(&"short_grass_anchors",PackedVector3Array())
				for a:Vector3 in anchors:
					if a.distance_squared_to(watch)>110.0*110.0 or world.biome_at(world._map(a))!=i: continue
					var at:Vector2=world._map(a)
					var dx:float=world._rendered_height(at+Vector2(.66,0.))-a.y
					var dz:float=world._rendered_height(at+Vector2(0.,-.66))-a.y
					var steep:float=smoothstep(.12,.49,1.0-absf(Vector3(-dx,.66,-dz).normalized().y))
					var coverage:float=_candidate(Vector2(a.x,a.z),a.y,steep)
					var score:=coverage-a.distance_to(watch)*.00065
					if score>best:
						best=score
						pos=a
		if not pos.is_finite(): continue
		var q:Vector2=world._map(pos)
		var eye_map:=q+Vector2(1.35,-1.68)
		var eye:Vector3=world._world(eye_map,world._rendered_height(eye_map)+1.52)
		camera.position=eye
		camera.look_at(pos+Vector3.UP*.08)
		arena.set_outdoor_view(true,false,-1.,false,eye)
		for tick in 20:
			world.update_view(eye,false)
			await RenderingServer.frame_post_draw
		var frame:=root.get_texture().get_image()
		if frame.save_png(folder.path_join("biome-%d.png"%i))==OK:
			chosen[key]=[pos.x,pos.y,pos.z]
	var output:=FileAccess.open(folder.path_join("anchors.json"),FileAccess.WRITE)
	output.store_string(JSON.stringify(chosen))
	print("TURF MESH WITNESSES ",chosen.size())
	quit(0 if chosen.size()==GPS.size() else 1)


func _candidate(at:Vector2,altitude:float,steep:float) -> float:
	# The terrain pitch and sand reject select cameras that actually see
	# full blades instead of candidates that collapse into underlying soil.
	var p:=Vector2(at.x*.922-at.y*.387,at.x*.387+at.y*.922)
	var deposit:=Turf._field(p*.0107+Vector2(7.7,22.3))
	var bowls:=Turf._field(p*.038+Vector2(-11.5,31.2)+Vector2.ONE*deposit*.93)
	var rock:=smoothstep(.23,.75,steep*.73+Turf._field(p*.064+Vector2(8.1,-3.7))*.30)
	var drift:=Turf._field(p*Vector2(.038,.061)+Vector2(-15.4,3.9)+Vector2.ONE*deposit*.63)
	var sand:=smoothstep(.537,.693,drift*.70+deposit*.20+(1.0-bowls)*.13-steep*.27)
	sand*=(1.0-smoothstep(44.,145.,altitude))*(1.0-rock)
	return smoothstep(.473,.596,Turf._grass_score(at,steep))*(1.0-steep*.93)*(1.0-rock-sand)
