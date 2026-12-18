extends SceneTree
const Arena := preload("res://scripts/arena.gd")
const GPS := [
	["amber-veilwoods",Vector2(-2650.,300.)],["iris-fans",Vector2(-3350.,1430.)],
	["brine-chimneys",Vector2(3020.,2930.)],["ribbonwood-groves",Vector2(-2650.,4850.)],
	["cinder-censers",Vector2(-2650.,7250.)],["moonspindle-orchards",Vector2(-3020.,9070.)],
]
var failed:=0

func _initialize() -> void:
	call_deferred(&"_run")

func _run() -> void:
	OS.unset_environment("CRACKSHOT_LEGACY_FRONTIER_FIXTURE")
	var arena := Arena.new()
	arena._basin_layout_override=1
	root.add_child(arena)
	arena.build()
	arena.set_outdoor_view(true)
	arena.set_process(false)
	arena.set_physics_process(false)
	var world:Node3D=arena.open_world
	var camera:=Camera3D.new()
	root.add_child(camera)
	camera.make_current()
	camera.fov=66.0
	camera.far=4250.0
	var folder:=ProjectSettings.globalize_path("res://build/biomes")
	for arg:String in OS.get_cmdline_user_args():
		if arg.begins_with("--capture-dir="): folder=arg.get_slice("=",1)
	DirAccess.make_dir_recursive_absolute(folder)
	var report:Dictionary={}
	var profiles:Array[Vector2]=[]
	for i in GPS.size():
		var row:Array=GPS[i]
		var q:Vector2=row[1]
		var at:Vector3=world._world(q,world._rendered_height(q)+4.6)
		camera.position=at
		camera.look_at(at+Vector3(.28,-.13,-1.0))
		arena.set_outdoor_view(true,false,-1.,false,at)
		for tick in 52:
			world.update_view(at,false)
			await RenderingServer.frame_post_draw
		var best:MultiMeshInstance3D
		var location:=Vector3.ZERO
		var nearest:=INF
		var total:=0
		for chunk:Node3D in world.chunks.values():
			var batch:=chunk.get_node_or_null("WildernessBrush"+str(i+6)) as MultiMeshInstance3D
			if batch==null: continue
			total+=batch.multimesh.instance_count
			for j in batch.multimesh.instance_count:
				var point:=batch.to_global(batch.multimesh.get_instance_transform(j).origin)
				var dist:=point.distance_squared_to(at)
				if dist<nearest:
					best=batch
					location=point
					nearest=dist
		_check(world.biome_at(q)==i and best!=null and nearest<40000.0, str(row[0])+" native signature plants")
		if best==null: continue
		var extent:=best.multimesh.mesh.get_aabb().size
		profiles.append(Vector2(extent.y/maxf(.1,extent.x),extent.z/maxf(.1,extent.x)))
		# Walk-up location with an actual signature plant in the foreground.
		camera.position=location+Vector3(1.9,2.55,4.2)
		camera.look_at(location+Vector3(-.21,.62,-4.2))
		arena.set_outdoor_view(true,false,-1.,false,camera.position)
		for tick in 21: await RenderingServer.frame_post_draw
		var image:=root.get_texture().get_image()
		_check(image.save_png(folder.path_join(str(row[0])+".png"))==OK,"screenshot "+str(row[0]))
		report[row[0]]={"nearby_signature_plants":total,"mesh_extent":str(extent),"map":str(q)}
	var pairs:=0
	for i in profiles.size():
		for j in range(i+1,profiles.size()):
			if profiles[i].distance_to(profiles[j])>.078: pairs+=1
	_check(pairs==15,"six non-color silhouette profiles ("+str(pairs)+"/15 pairs)")
	var out:=FileAccess.open(folder.path_join("verification.json"),FileAccess.WRITE)
	if out!=null: out.store_string(JSON.stringify({"distinct_pairs":pairs,"habitats":report},"\t"))
	print("WILDERNESS BIOMES ",JSON.stringify(report))
	if failed==0: print("CRACKSHOT WILDERNESS BIOMES PASS")
	quit(1 if failed else 0)

func _check(ok:bool,label:String) -> void:
	if not ok:
		printerr("WILDERNESS BIOMES FAIL: ",label)
		failed+=1
