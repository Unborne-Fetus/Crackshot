extends SceneTree
## Test two recognition landmarks against actual local and coarse terrain,
## carrying a geometry + wetness fingerprint for before/after verification.
const World:=preload("res://scripts/open_world.gd")
const Geology:=preload("res://scripts/basin_geology.gd")
const PLOT := [
	[Vector2(-1030,1040),Vector2(-410,1210),Vector2(-900,1370),Vector2(-300,1350)],
	[Vector2(-1200,5070),Vector2(-1030,5580),Vector2(-950,5150),Vector2(-1170,5460)],
]
var failures := 0

func _initialize() -> void: call_deferred("_run")

func _run() -> void:
	_check_fades()
	for layout in [0,1]:
		var world := World.new()
		world.expansion_mode=layout
		root.add_child(world)
		var geometry := HashingContext.new()
		geometry.start(HashingContext.HASH_SHA256)
		for route in PLOT.size():
			var fine := Vector2i.ZERO
			var coarse := Vector2i.ZERO
			for at: Vector2 in PLOT[route]:
				var key: Vector2i = world._cell(at)
				world._ensure_chunk(key)
				var terrain:=world.chunks[key].get_node("Terrain") as MeshInstance3D
				var data := terrain.mesh.surface_get_arrays(0)
				var overview: Array = world._bake_coarse_cell(key,world._origin(key),0,{})[1]
				fine+=_sample(data,route,geometry)
				coarse+=_sample(overview,route,geometry)
			print("BASIN ROUTE EXPOSURE: layout=",layout," region=",route," distinct fine=",fine," coarse=",coarse)
			if "--geometry-only" not in OS.get_cmdline_user_args():
				_check(fine.x>=12 and fine.y>=12 and coarse.x>=2 and coarse.y>=2,
					"both recognizable pigments survive in fine and coarse terrain for layout %d region %d"%[layout,route])
		print("BASIN ROUTE GEOMETRY: layout=",layout," sha256=",geometry.finish().hex_encode())
		world.free()
		await process_frame
	if failures==0: print("CRACKSHOT BASIN ROUTE PALETTE PASS")
	quit(mini(1,failures))

# Rapidly moving camera should never reveal a straight palette cutoff at
# the map bounding rectangles. Test along the full practical fringe.
func _check_fades() -> void:
	var soil := Color("#615c59")
	for whole in range(-2150,420,40):
		var x := float(whole)
		for y: float in [590.5,1869.5,4320.5,6029.5]:
			var c:=Geology.route_exposure_tone(soil,Vector2(x,y),45.0,.55)
			_check(absf(c.r-soil.r)+absf(c.g-soil.g)+absf(c.b-soil.b)<.001,
				"localized terrain gradients feather to the original province at the north/south fringe")
	for whole in range(650,6029,65):
		for x: float in [-1609.5,309.5,-2339.5,119.5]:
			var y:=float(whole)
			if (y<1870.0 and x in [-1609.5,309.5]) or (y>4320.0 and x in [-2339.5,119.5]):
				var c:=Geology.route_exposure_tone(soil,Vector2(x,y),45.0,.55)
				_check(absf(c.r-soil.r)+absf(c.g-soil.g)+absf(c.b-soil.b)<.001,
					"localized terrain gradients feather to the original province at east/west edges")

func _sample(data: Array,route: int, geometry: HashingContext) -> Vector2i:
	for item: int in [Mesh.ARRAY_VERTEX,Mesh.ARRAY_INDEX,Mesh.ARRAY_NORMAL,Mesh.ARRAY_TEX_UV2]:
		geometry.update(var_to_bytes(data[item]))
	var pigment_count:=Vector2i.ZERO
	var colors: PackedColorArray = data[Mesh.ARRAY_COLOR]
	var alphas := PackedFloat32Array()
	for c: Color in colors:
		alphas.append(c.a)
		if route==0:
			pigment_count.x+=int(c.b-c.r>.037 and c.r>.28)
			pigment_count.y+=int(c.r-c.b>.16 and c.g-c.b>.065)
		else:
			pigment_count.x+=int(c.b-c.g>.073 and c.r-c.g>.052)
			pigment_count.y+=int(c.r-c.b>.04 and c.g-c.r>.007)
	geometry.update(alphas.to_byte_array())
	return pigment_count

func _check(ok:bool,detail:String)->void:
	if not ok:
		failures+=1
		printerr("CRACKSHOT BASIN ROUTE PALETTE FAIL: ",detail)
