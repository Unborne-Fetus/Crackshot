extends SceneTree
## Check all seven marked Basin convergences on the actual generated roads and
## the mesh submitted to the renderer. Preserve the whole asphalt footprint.
const World := preload("res://scripts/open_world.gd")
const Road := preload("res://scripts/frontier_road.gd")
const REPORTS := [Vector3(1.54,11.28,-6113.67),Vector3(-2953.38,15.27,-1293.42),
	Vector3(5.08,94.15,-5552.15),Vector3(1667.40,12.11,-5695.92),
	Vector3(-365.03,24.75,-5296.70),Vector3(474.0,121.0,-5388.50),Vector3(248.04,106.0,-5739.61)]
var _failures := 0

func _initialize() -> void:
	call_deferred(&"_run")

func _run() -> void:
	var world := World.new()
	root.add_child(world)
	for i in REPORTS.size():
		_verify_convergence(world,world._map(REPORTS[i]),i==0,1.0 if i>=4 else 2.0)
	_check_marked_blank_lane(world)
	_check_streamed_road_handoff(world)
	_check_road_footprint_cache(world)
	if _failures==0:
		print("CRACKSHOT ROAD JUNCTIONS PASS: all seven marked convergences are disjoint and preserve the entire paved footprint")
	quit(int(_failures>0))

func _verify_convergence(world: World,at: Vector2,has_centerline: bool,spacing: float) -> void:
	var raw := {}
	var resolved := {}
	var shared_points := {}
	var shared := 0
	var holes := 0
	var spills := 0
	var layers := 0
	var paint := 0
	var crossing_points := 0
	for y in range(-ceili(64.0/spacing),ceili(64.0/spacing)+1):
		for x in range(-ceili(64.0/spacing),ceili(64.0/spacing)+1):
			var p := at+Vector2(x,y)*spacing+Vector2(.131,.417)
			var key := world._cell(p)
			if not raw.has(key):
				var roads: Array[Dictionary] = []
				for row: Array in world._roads.get(key,[]):
					roads.append(Road.footprint(row))
				raw[key] = roads
				resolved[key] = world._road_strips(key)
			var old_inside := 0
			var old_touch := 0
			var crossing := false
			var first := {}
			for strip: Dictionary in raw[key]:
				if Road.overlaps(strip,p,p):
					var side := _convex_inside(p,strip.outline)
					old_inside += int(side==1)
					old_touch += int(side>=0)
					if side==1:
						if first.is_empty():
							first = strip
						else:
							crossing = crossing or not _same_axis(first,strip)
			var new_inside := 0
			var new_touch := 0
			var neutral := 0
			for piece: Dictionary in resolved[key]:
				if Road.overlaps(piece,p,p):
					var side := _convex_inside(p,piece.outline)
					new_inside += int(side==1)
					new_touch += int(side>=0)
					neutral += int(side==1 and piece.get("junction",false))
			holes += int(old_inside>0 and new_touch==0)
			spills += int(old_touch==0 and new_inside>0)
			layers += int(new_inside>1)
			if old_inside>1:
				shared += 1
				crossing_points += int(crossing)
				paint += int(crossing and new_inside==1 and neutral==0)
				if neutral==1:
					var samples: Array = shared_points.get_or_add(key,[])
					if samples.size()<24:
						samples.append(p)
	_check(shared>=30,"the recorded location %s really had overlapping roads (%d points)"%[at,shared])
	_check(holes==0 and spills==0 and layers==0,"paint fix retains full pavement without stacked surfaces at %s (%d holes, %d spills, %d layers)"%[at,holes,spills,layers])
	_check(crossing_points>=30 and paint==0,"distinct lanes have no internal paint at %s (%d crossing points, %d stripes)"%[at,crossing_points,paint])
	var tested := 0
	var bad := 0
	for key: Vector2i in shared_points:
		var cell := world._origin(key)
		var surface := SurfaceTool.new()
		surface.begin(Mesh.PRIMITIVE_TRIANGLES)
		var pieces: Array[Dictionary] = resolved[key]
		var emitted := world._road_on_regular_cell(surface,key,cell,cell,pieces,world.SUBDIVISIONS,false)
		if emitted==0:
			continue
		var arrays := surface.commit().surface_get_arrays(0)
		var vertices: PackedVector3Array = arrays[Mesh.ARRAY_VERTEX]
		var colors: PackedColorArray = arrays[Mesh.ARRAY_COLOR]
		for p: Vector2 in shared_points[key]:
			var n := 0
			var neutral := 0
			for i in range(0,vertices.size(),3):
				var v1 := vertices[i]
				var v2 := vertices[i+1]
				var v3 := vertices[i+2]
				var points := PackedVector2Array([Vector2(v1.x,-v1.z),Vector2(v2.x,-v2.z),Vector2(v3.x,-v3.z)])
				if _convex_inside(p-cell,points)!=1:
					continue
				n += 1
				neutral += int(absf(colors[i].r-float(has_centerline))<.01 and colors[i].g>.99)
			if n>0:
				tested += 1
				bad += int(n!=1 or neutral!=1)
	_check(tested>=10 and bad==0,"emitted mesh uses one layer and suppresses internal shoulder paint at %s (%d sampled, %d bad)"%[at,tested,bad])

func _check_marked_blank_lane(world: World) -> void:
	var at := world._map(Vector3(.45,11.48,-6141.85))
	var dashes := 0
	var support := 0
	# Sample the actual middle of the paved approach in the rider's view.
	# The active layer is already unique; its paint must guide the rider.
	for distance in range(1,20):
		var p := Vector2(0.03,at.y-float(distance)-.04)
		for strip: Dictionary in world._road_strips(world._cell(p)):
			if not Road.overlaps(strip,p,p) or _convex_inside(p,strip.outline)!=1:
				continue
			var uv := Road.uv_at(strip.line,p)
			var dash := absf(fposmod(uv.y+Road.PAINT_PERIOD*.5,Road.PAINT_PERIOD)-Road.PAINT_PERIOD*.5)
			if strip.get("junction",false) and strip.get("junction_center",false) and absf(uv.x)<.08 and dash<1.66:
				dashes += 1
		support += int(world.road_supports_travel(world._world(p,world._rendered_height(p))))
	_check(support==19 and dashes>=3,"the marked bare lane keeps full road support and has center dashes (%d supported, %d painted)"%[support,dashes])

func _check_streamed_road_handoff(world: World) -> void:
	# Representative true pavement points from the two recorded sightlines.
	# The west set straddles the streamed cell edge; the hub set verifies
	# its shared road never vanishes when the detailed tile takes over.
	for points: Array in [
		[Vector2(-357.7772,5102.183),Vector2(-354.9609,5102.444),
			Vector2(-351.8833,5099.889),Vector2(-350.6057,5101.427)],
		[Vector2(4.151192,5341.511),Vector2(3.968668,5338.688),Vector2(1.146136,5338.871)],
	]:
		var first: Vector2i = world._cell(points[0])
		var group: Vector2i = world._coarse_key(first)
		world._build_coarse(group)
		for pass_number in 3:
			if pass_number==1:
				world._ensure_chunk(first)
				world._flush_detail_transitions()
			elif pass_number==2:
				world._forget_chunk(first)
				world._flush_detail_transitions()
			var horizon: MeshInstance3D = world._coarse[group]
			for p: Vector2 in points:
				var at := world._world(p)
				var rock := _visible_road_heights(horizon,at)
				var asphalt := _visible_road_heights(horizon.get_node_or_null("HorizonRoadways"),at)
				var tile: Node3D = world.chunks.get(world._cell(p))
				if is_instance_valid(tile):
					rock.append_array(_visible_road_heights(tile.get_node_or_null("Terrain"),at))
					asphalt.append_array(_visible_road_heights(tile.get_node_or_null("MaintenanceRoad"),at))
				_check(rock.size()==1 and asphalt.size()==1 and absf(asphalt[0]-rock[0]-Road.DRAW_BIAS)<.002,
					"streaming phase %d at %s shows one flush paved layer"%[pass_number,p])

func _check_road_footprint_cache(world: World) -> void:
	var cell := world._cell(world._map(REPORTS[0]))
	var group := world._coarse_key(cell)
	if not world._coarse.has(group):
		world._build_coarse(group)
	_check(world._coarse_road_strips(cell)==world._road_strips(cell,true),
		"cached road footprints match uncached collision-independent road metadata")
	world._prune_coarse(group+Vector2i(4,4),1)
	_check(not world._coarse_road_cache.has(group),"road footprints evict with their distant render group")


func _visible_road_heights(surface: MeshInstance3D,at: Vector3) -> Array[float]:
	var heights: Array[float] = []
	if not is_instance_valid(surface) or not is_instance_valid(surface.mesh):
		return heights
	var local := surface.to_local(at)
	var p := Vector2(local.x,-local.z)
	var faces := surface.mesh.get_faces()
	for i in range(0,faces.size(),3):
		var a := faces[i]
		var b := faces[i+1]
		var c := faces[i+2]
		var sample := p-Vector2(a.x,-a.z)
		var u := Vector2(b.x-a.x,a.z-b.z)
		var v := Vector2(c.x-a.x,a.z-c.z)
		var d := u.cross(v)
		if absf(d)<.00005:
			continue
		var s := sample.cross(v)/d
		var t := u.cross(sample)/d
		if s>.00008 and t>.00008 and s+t<.99992:
			heights.append(surface.global_position.y+a.y+s*(b.y-a.y)+t*(c.y-a.y))
	return heights

func _same_axis(a: Dictionary,b: Dictionary) -> bool:
	var anchor: Vector2 = a.line[0]
	var heading := anchor.direction_to(a.line[1])
	var start: Vector2 = b.line[0]
	var finish: Vector2 = b.line[1]
	return absf((start-anchor).cross(heading))<.12 and absf((finish-anchor).cross(heading))<.12

func _convex_inside(p: Vector2,points: PackedVector2Array) -> int:
	var positive := false
	var negative := false
	var touch := false
	for i in points.size():
		var a := points[i]
		var edge := points[(i+1)%points.size()]-a
		if edge.length_squared()<.0000001:
			continue
		var d := edge.cross(p-a)/edge.length()
		positive = positive or d>.003
		negative = negative or d<-.003
		touch = touch or absf(d)<=.003
	return -1 if positive and negative else (0 if touch else 1)

func _check(condition: bool,message: String) -> void:
	if not condition:
		_failures += 1
		printerr("ROAD JUNCTIONS FAIL: "+message)
