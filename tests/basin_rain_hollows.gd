extends SceneTree

const World := preload("res://scripts/open_world.gd")
const Catalog := preload("res://scripts/surface_catalog.gd")
const OUTPUT := "res://build/basin-rain-hollows/"
var failures:=0

func _initialize() -> void:
	_run.call_deferred()

func check(ok:bool,note:String) -> void:
	if not ok:
		failures+=1
		printerr("CRACKSHOT RAIN HOLLOWS FAIL: ",note)

func _capture() -> Image:
	for frame:int in range(4):
		await RenderingServer.frame_post_draw
	return root.get_texture().get_image()

func _render_hollow(world:Node3D,tiles:Array[Vector2i]) -> void:
	# Select the strongest level dry hollow from the actual streamed
	# terrain, rather than painting a synthetic puddle onto a plane.
	var chosen:MeshInstance3D
	var point:=Vector3.ZERO
	var best:=0.0
	for key:Vector2i in tiles:
		var terrain:=world.chunks[key].get_node("Terrain") as MeshInstance3D
		var arrays:=terrain.mesh.surface_get_arrays(0)
		var verts:PackedVector3Array=arrays[Mesh.ARRAY_VERTEX]
		var masks:PackedVector2Array=arrays[Mesh.ARRAY_TEX_UV2]
		var normals:PackedVector3Array=arrays[Mesh.ARRAY_NORMAL]
		for i:int in range(verts.size()):
			var at:=terrain.to_global(verts[i])
			var mapped:Vector2=world._map(at)
			if at.y<=World.WATER_LEVEL+2.0 or world._water_depth(mapped,key)>0.0:
				continue
			var score:=masks[i].x*smoothstep(.90,.99,absf(normals[i].y))
			if masks[i].y< -7.0 and score>best:
				best=score
				chosen=terrain
				point=at
	check(chosen!=null and best>.35,"find a real nearly level dry hollow")
	if chosen==null:
		return
	var terrain_copy:=MeshInstance3D.new()
	terrain_copy.mesh=chosen.mesh
	root.add_child(terrain_copy)
	terrain_copy.global_transform=chosen.global_transform
	var material:ShaderMaterial=world._terrain_mat
	terrain_copy.material_override=material
	var without_arrays:=chosen.mesh.surface_get_arrays(0)
	var hollow_mask:PackedVector2Array=without_arrays[Mesh.ARRAY_TEX_UV2]
	for i:int in range(hollow_mask.size()):
		hollow_mask[i].x=0.0
	without_arrays[Mesh.ARRAY_TEX_UV2]=hollow_mask
	var without_hollows:=ArrayMesh.new()
	without_hollows.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES,without_arrays)
	world.hide()
	var env:=WorldEnvironment.new()
	env.environment=Environment.new()
	env.environment.background_mode=Environment.BG_COLOR
	env.environment.background_color=Color("#18222c")
	env.environment.ambient_light_source=Environment.AMBIENT_SOURCE_COLOR
	env.environment.ambient_light_color=Color.WHITE
	env.environment.ambient_light_energy=.75
	root.add_child(env)
	var sun:=DirectionalLight3D.new()
	sun.rotation_degrees=Vector3(-65,27,0)
	sun.light_energy=1.2
	root.add_child(sun)
	var camera:=Camera3D.new()
	camera.fov=60.0
	root.add_child(camera)
	camera.global_position=point+Vector3(0,14,4)
	camera.look_at(point)
	camera.make_current()
	material.set_shader_parameter(&"wet_optics_time",.7)
	world.set_rain_wetness(0.0)
	var dry:=await _capture()
	world.set_rain_wetness(1.0)
	var pooled:=await _capture()
	terrain_copy.mesh=without_hollows
	var damp:=await _capture()
	world.set_rain_wetness(0.0)
	var dry_control:=await _capture()
	var film_pixels:=0
	var stable_pixels:=0
	var dry_differences:=0
	for y:int in range(30,dry.get_height()-30,3):
		for x:int in range(30,dry.get_width()-30,3):
			var a:=pooled.get_pixel(x,y)
			var b:=damp.get_pixel(x,y)
			var c:=dry.get_pixel(x,y)
			var d:=dry_control.get_pixel(x,y)
			var diff:=absf(a.r-b.r)+absf(a.g-b.g)+absf(a.b-b.b)
			film_pixels+=int(diff>.018)
			stable_pixels+=int(diff<.006)
			dry_differences+=int(absf(c.r-d.r)+absf(c.g-d.g)+absf(c.b-d.b)>.012)
	check(film_pixels>=12 and stable_pixels>=100,"standing film visibly differs from uniformly damp soil")
	check(dry_differences<=4,"hollow mask changes no dry-weather pixels")
	check(DirAccess.make_dir_recursive_absolute(ProjectSettings.globalize_path(OUTPUT))==OK,"capture directory")
	for entry:Array in [["01-dry",dry],["02-pooled",pooled],["03-damp-control",damp]]:
		check(entry[1].save_png(OUTPUT+entry[0]+".png")==OK,"save puddle evidence "+str(entry[0]))
	print("RAIN HOLLOW RENDER: ",film_pixels," film pixels; ",stable_pixels," stable pixels; ",dry_differences," dry differences; strength ",best)
	camera.free()
	sun.free()
	env.free()
	terrain_copy.free()

func _run() -> void:
	check(is_zero_approx(World.rain_hollow_strength(2.0,2.0,2.0,2.0,2.0)),"a flat shelf is damp but does not make an arbitrary pool")
	check(is_zero_approx(World.rain_hollow_strength(2.0,2.0,2.0,1.0,3.0)),"slope does not trap rain")
	check(is_zero_approx(World.rain_hollow_strength(2.0,1.0,3.6,2.8,2.8)),"a concave patch with an open downhill outlet drains")
	check(World.rain_hollow_strength(2.0,2.65,2.65,2.0,2.0)>.90,"shallow trench holds rain without requiring all four sides to be steep")
	check(World.rain_hollow_strength(2.0,2.7,2.5,2.9,2.5)>World.rain_hollow_strength(2.0,2.3,2.3,2.1,2.1),"deeper bowls fill before shallower edges")
	Catalog.apply_render_atlases()
	var world:=World.new()
	root.add_child(world)
	var recorded := 0
	var captured := 0
	var draining := 0
	var seam_cells := 0
	var tiles:Array[Vector2i]=[]
	var candidates := [Vector2(-2100,1750),Vector2(-3350,2930),Vector2(-2650,4850),Vector2(3020,6260),Vector2(-1900,4200),Vector2(660,810)]
	for point:Vector2 in candidates:
		var key:=world._cell(point)
		tiles.append(key)
		world._ensure_chunk(key)
		world._ensure_chunk(key+Vector2i.RIGHT)
	for key:Vector2i in tiles:
		var mesh:Mesh=world.chunks[key].get_node("Terrain").mesh
		var other:Mesh=world.chunks[key+Vector2i.RIGHT].get_node("Terrain").mesh
		var data:=mesh.surface_get_arrays(0)
		var adjacent:=other.surface_get_arrays(0)
		var pos:PackedVector3Array=data[Mesh.ARRAY_VERTEX]
		var uv:PackedVector2Array=data[Mesh.ARRAY_TEX_UV2]
		var edge:PackedVector2Array=adjacent[Mesh.ARRAY_TEX_UV2]
		var side:=World.SUBDIVISIONS+1
		check(uv.size()==pos.size(),"every fine ground vertex carries one existing-buffer hollow weight")
		if uv.size()!=pos.size():
			continue
		for i in uv.size():
			recorded+=int(is_equal_approx(uv[i].y,-7.25))
			draining+=int(uv[i].x==0.0)
			captured+=int(uv[i].x>.44)
		for row in side:
			seam_cells+=1
			check(uv[row*side+side-1].is_equal_approx(edge[row*side]),"adjacent fine tiles agree on ponding at the common edge")
		var mesh_count:int=world.chunks[key].find_children("*","CollisionShape3D",true,false).size()
		var geometry:=mesh.get_faces()
		world.set_rain_wetness(.82)
		check(is_equal_approx(float(world._terrain_mat.get_shader_parameter(&"rain_wetness")),.82),"weather reaches the actual terrain material")
		check(mesh_count==world.chunks[key].find_children("*","CollisionShape3D",true,false).size() and geometry==mesh.get_faces(),
			"rain adds no collision or geometry and never changes walking")
		world.set_rain_wetness(0.)
	check(captured>15 and draining>150 and recorded>=1000 and seam_cells>=75,
		"real sampled terrain includes both pooling bottoms and open drainage without tile seams")
	if DisplayServer.get_name()!="headless":
		await _render_hollow(world,tiles)
	if failures==0:
		print("CRACKSHOT RAIN HOLLOWS PASS: %d actual pooled samples, %d dry slopes, %d shared seam samples; no collision changes"%[captured,draining,seam_cells])
	world.free()
	quit(int(failures>0))
