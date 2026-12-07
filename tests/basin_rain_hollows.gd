extends SceneTree

const World := preload("res://scripts/open_world.gd")
var failures:=0

func _initialize() -> void:
	_run.call_deferred()

func check(ok:bool,note:String) -> void:
	if not ok:
		failures+=1
		printerr("CRACKSHOT RAIN HOLLOWS FAIL: ",note)

func _run() -> void:
	check(is_zero_approx(World.rain_hollow_strength(2.0,2.0,2.0,2.0,2.0)),"a flat shelf is damp but does not make an arbitrary pool")
	check(is_zero_approx(World.rain_hollow_strength(2.0,2.0,2.0,1.0,3.0)),"slope does not trap rain")
	check(is_zero_approx(World.rain_hollow_strength(2.0,1.0,3.6,2.8,2.8)),"a concave patch with an open downhill outlet drains")
	check(World.rain_hollow_strength(2.0,2.65,2.65,2.0,2.0)>.90,"shallow trench holds rain without requiring all four sides to be steep")
	check(World.rain_hollow_strength(2.0,2.7,2.5,2.9,2.5)>World.rain_hollow_strength(2.0,2.3,2.3,2.1,2.1),"deeper bowls fill before shallower edges")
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
	if failures==0:
		print("CRACKSHOT RAIN HOLLOWS PASS: %d actual pooled samples, %d dry slopes, %d shared seam samples; no collision changes"%[captured,draining,seam_cells])
	world.free()
	quit(int(failures>0))
