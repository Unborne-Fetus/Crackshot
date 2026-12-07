extends SceneTree
const Road := preload("res://scripts/frontier_road.gd")
const World := preload("res://scripts/open_world.gd")
const Tunnel := preload("res://scripts/frontier_tunnels.gd")

func _initialize() -> void:
	call_deferred("_run")

func _mesh(lip: bool,junction := false) -> Mesh:
	var surface := SurfaceTool.new()
	surface.begin(Mesh.PRIMITIVE_TRIANGLES)
	var line := [Vector2(0,-10),Vector2(0,10),Vector2.RIGHT,Vector2.RIGHT,0.0]
	var strip := Road.footprint(line)
	strip["junction"]=junction
	Road.emit_triangle(surface,strip,PackedVector2Array([Vector2(-6,-10),Vector2(-6,10),Vector2(6,-10)]),Vector3(2,4,2),Vector2.ZERO,Road.DRAW_BIAS,true,lip)
	Road.emit_triangle(surface,strip,PackedVector2Array([Vector2(-6,10),Vector2(6,10),Vector2(6,-10)]),Vector3(4,4,2),Vector2.ZERO,Road.DRAW_BIAS,true,lip)
	surface.generate_normals()
	return surface.commit()

func _run() -> void:
	var level := _mesh(false)
	var relief := _mesh(true)
	var protected := _mesh(true,true)
	var original: PackedVector3Array = level.surface_get_arrays(0)[Mesh.ARRAY_VERTEX]
	var verts: PackedVector3Array = relief.surface_get_arrays(0)[Mesh.ARRAY_VERTEX]
	var upward := 0
	var outside := 0
	var outside_min := INF
	var outside_max := -INF
	var crown := -INF
	var left_side := 0
	var right_side := 0
	for i in range(0,verts.size(),3):
		var p := verts[i]
		var q := verts[i+1]
		var r := verts[i+2]
		var face := (r-p).cross(q-p).normalized()
		var center := (p+q+r)/3.0
		var asphalt_y := 3.0-center.z*.10+Road.DRAW_BIAS
		# Inspect geometric face normals, not SurfaceTool's averaged shading
		# normals along the shared crease. Check that the outside is front
		# facing under ordinary Godot backface culling on BOTH sides.
		if center.y>asphalt_y+.016 and face.y>.15 and absf(center.x)>4.9:
			upward += 1
		if absf(p.x)>5.13 and absf(q.x)>5.13 and absf(r.x)>5.13 \
				and absf(p.x-q.x)<.002 and absf(p.x-r.x)<.002 and face.x*signf(center.x)>.97:
			outside += 1
			for v: Vector3 in [p,q,r]:
				var rise := v.y-(3.0-v.z*.10+Road.DRAW_BIAS)
				outside_min = minf(outside_min,rise)
				outside_max = maxf(outside_max,rise)
			if center.x<0:
				left_side += 1
			else:
				right_side += 1
	# Share both sides of the actual terrain diagonal without a seam; no
	# geometry can protrude into the shoulder at the original grade.
	var clean := true
	for v: Vector3 in verts:
		clean = clean and absf(v.x)<=Road.HALF_WIDTH+.002 and absf(v.z)<=10.002
		if absf(absf(v.x)-(Road.HALF_WIDTH-Road.EDGE_LIP_WIDTH*.35))<.002:
			crown = maxf(crown,v.y-(3.0-v.z*.10+Road.DRAW_BIAS))
	for v: Vector3 in original:
		clean = clean and verts.has(v)
	var linear := Road.footprint([Vector2(0,-10),Vector2(0,10),Vector2.RIGHT,Vector2.RIGHT,0.0])
	var miter := Road.footprint([Vector2(0,10),Vector2(2,20),Vector2.RIGHT,Vector2.RIGHT,0.0])
	var fork := Road.footprint([Vector2(-4,0),Vector2(8,4),Vector2.UP,Vector2.UP,0.0])
	var fake := World.new()
	var clear_set: Array[Dictionary] = [linear,miter]
	var merge_set: Array[Dictionary] = [linear,fork]
	var masks: bool = fake._road_edge_has_clear_shoulder(linear,clear_set) and not fake._road_edge_has_clear_shoulder(linear,merge_set)
	# The actual horizon stitch must reproduce the same clipped shoulder
	# vertices as a regular cell, including the original no-edge path.
	var stitch_strips: Array[Dictionary] = [linear]
	var stitch_ok := true
	for enabled: bool in [false,true]:
		var stitched := SurfaceTool.new()
		stitched.begin(Mesh.PRIMITIVE_TRIANGLES)
		var flags: Array[bool] = [enabled]
		fake._stitch_road_triangle(stitched,stitch_strips,PackedVector2Array([Vector2(-6,-10),Vector2(-6,10),Vector2(6,-10)]),Vector3(2,4,2),Vector2.ZERO,flags)
		fake._stitch_road_triangle(stitched,stitch_strips,PackedVector2Array([Vector2(-6,10),Vector2(6,10),Vector2(6,-10)]),Vector3(4,4,2),Vector2.ZERO,flags)
		stitched.generate_normals()
		var stitched_mesh := stitched.commit()
		var stitched_vertices: PackedVector3Array = stitched_mesh.surface_get_arrays(0)[Mesh.ARRAY_VERTEX]
		stitch_ok = stitch_ok and stitched_vertices==(verts if enabled else original)
	fake.free()
	var apron := SurfaceTool.new()
	apron.begin(Mesh.PRIMITIVE_TRIANGLES)
	Road.append_apron_edges(apron,Vector3(-5.4,.016,65.0),Vector3(5.4,.016,187.0))
	var apron_node := Road.mesh_instance(apron,"TestApronEdges")
	var apron_verts: PackedVector3Array = apron_node.mesh.surface_get_arrays(0)[Mesh.ARRAY_VERTEX]
	var apron_uv: PackedVector2Array = apron_node.mesh.surface_get_arrays(0)[Mesh.ARRAY_TEX_UV]
	var apron_ok := apron_verts.size()==108 and apron_node.material_override==Road.material()
	var max_height := -INF
	for i in apron_verts.size():
		var v := apron_verts[i]
		apron_ok = apron_ok and absf(v.x)<=5.401 and absf(v.x)>=5.4-Road.EDGE_LIP_WIDTH-.001 and v.z>=64.999 and v.z<=187.001
		apron_ok = apron_ok and apron_uv[i].is_equal_approx(Vector2(v.x,v.z))
		if absf(v.z-65.0)<.001 or absf(v.z-187.0)<.001:
			apron_ok = apron_ok and absf(v.y-.016)<.004
		max_height = maxf(max_height,v.y)
	apron_ok = apron_ok and absf(max_height-.081)<.001
	apron_node.free()
	var tunnel_ok := true
	var straight := [Vector2(0,0),Vector2(0,10),Vector2.RIGHT,Vector2.RIGHT,0.0]
	var plain_flat := SurfaceTool.new()
	plain_flat.begin(Mesh.PRIMITIVE_TRIANGLES)
	Road.flat_segment(plain_flat,straight,Vector2.ZERO,2.0,3.0)
	var plain_verts: PackedVector3Array = plain_flat.commit_to_arrays()[Mesh.ARRAY_VERTEX]
	var raised_flat := SurfaceTool.new()
	raised_flat.begin(Mesh.PRIMITIVE_TRIANGLES)
	Road.flat_segment(raised_flat,straight,Vector2.ZERO,2.0,3.0,true,.05,1.0)
	var raised_verts: PackedVector3Array = raised_flat.commit_to_arrays()[Mesh.ARRAY_VERTEX]
	tunnel_ok = raised_verts.size()==42 and plain_verts.size()==6
	for p: Vector3 in plain_verts:
		tunnel_ok = tunnel_ok and raised_verts.has(p)
	for p: Vector3 in raised_verts:
		tunnel_ok = tunnel_ok and absf(p.x)<=Road.HALF_WIDTH+.002
		if absf(p.z)<.001:
			tunnel_ok = tunnel_ok and p.y<=2.0+Road.DRAW_BIAS+.004
		elif absf(p.z+10.0)<.001:
			tunnel_ok = tunnel_ok and p.y<=3.0+Road.DRAW_BIAS+Road.EDGE_LIP_HEIGHT+.001
	var tunnel_data := {"length":100.0}
	tunnel_ok = tunnel_ok and is_equal_approx(Tunnel._edge_gain(tunnel_data,-Tunnel.DECK_EXTENSION),.05)
	tunnel_ok = tunnel_ok and is_equal_approx(Tunnel._edge_gain(tunnel_data,100.0+Tunnel.DECK_EXTENSION),.05)
	tunnel_ok = tunnel_ok and is_equal_approx(Tunnel._edge_gain(tunnel_data,50.0),1.0)
	var ok := clean and masks and apron_ok and stitch_ok and tunnel_ok and relief.get_surface_count()==1 and verts.size()>original.size()
	var no_ridge: PackedVector3Array = protected.surface_get_arrays(0)[Mesh.ARRAY_VERTEX]
	ok = ok and no_ridge==original and upward==16 and outside==8 and left_side==4 and right_side==4
	# Four clipped edge pieces at six triangles each: 72 more vertices
	# in this representative split tile, with no per-road draw overhead.
	ok = ok and verts.size()-original.size()==72 and absf(crown-.065)<.002
	ok = ok and absf(outside_min+.012)<.002 and absf(outside_max-.006)<.002
	if ok:
		print("CRACKSHOT FRONTIER ROAD EDGE PASS: one batched surface, actual 3D perimeter, original grade and protected merge")
	else:
		printerr("CRACKSHOT FRONTIER ROAD EDGE FAIL: verts=",verts.size()," top=",upward," outer=",outside," original=",original.size()," grade/bounds=",clean," junction mask=",masks," apron=",apron_ok," tunnel=",tunnel_ok," stitch=",stitch_ok," crown=",crown," outer range=",[outside_min,outside_max])
	quit(int(not ok))
