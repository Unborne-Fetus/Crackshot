extends SceneTree
const World := preload("res://scripts/open_world.gd")
const Road := preload("res://scripts/frontier_road.gd")
func _initialize() -> void: call_deferred(&"_run")

func _sample(arrays: Array,p: Vector2) -> Array:
	if arrays.is_empty():
		return []
	var vs: PackedVector3Array = arrays[Mesh.ARRAY_VERTEX]
	var uvs: PackedVector2Array = arrays[Mesh.ARRAY_TEX_UV]
	var cols: PackedColorArray = arrays[Mesh.ARRAY_COLOR]
	var ns: PackedVector3Array = arrays[Mesh.ARRAY_NORMAL]
	var grade: PackedVector2Array = arrays[Mesh.ARRAY_TEX_UV2]
	for i in range(0,vs.size(),3):
		var a:=Vector2(vs[i].x,-vs[i].z)
		var u:=Vector2(vs[i+1].x,-vs[i+1].z)-a
		var v:=Vector2(vs[i+2].x,-vs[i+2].z)-a
		var area:=u.cross(v)
		if absf(area)<.00005:
			continue
		var rel:=p-a
		var s:=rel.cross(v)/area
		var t:=u.cross(rel)/area
		if s<=.00008 or t<=.00008 or s+t>=.99992:
			continue
		var uv:=uvs[i]+s*(uvs[i+1]-uvs[i])+t*(uvs[i+2]-uvs[i])
		var col:=cols[i]+s*(cols[i+1]-cols[i])+t*(cols[i+2]-cols[i])
		var normal:=(ns[i]+s*(ns[i+1]-ns[i])+t*(ns[i+2]-ns[i])).normalized()
		var shade:=grade[i]+s*(grade[i+1]-grade[i])+t*(grade[i+2]-grade[i])
		return [uv,col,normal,shade]
	return []

func _run() -> void:
	var world:=World.new()
	world.expansion_mode=int("--expanded" in OS.get_cmdline_user_args())
	root.add_child(world)
	var candidates:Array[Array]=[]
	for k:Vector2i in world._roads:
		if world._fort_cells.has(k) or world._tunnel_bins.has(k) or world._paint_junction_for_cell(k)>=0:
			continue
		var lines:Array = world._roads[k]
		for line:Array in lines:
			var a:Vector2=line[0]
			var b:Vector2=line[1]
			# Prefer cells actually owning the midpoint of real visible routes.
			if world._cell(a.lerp(b,.5))!=k:
				continue
			var angle:=absf(Vector2(line[2]).angle_to(Vector2(line[3])))
			candidates.append([angle,k,line])
	candidates.sort_custom(func(a:Array,b:Array)->bool: return float(a[0])>float(b[0]))
	var visited:Dictionary={}
	var count:=0
	var max_u:=0.0
	var max_v:=0.0
	var max_rgb:=0.0
	var max_alpha:=0.0
	var max_normal_degrees:=0.0
	var witness:Array=[]
	var surface_witness:Array=[]
	var grade_matches:=0
	var grade_mismatches:=0
	var grade_worst:=0.0
	var worst_grade_angle:=0.0
	for row:Array in candidates:
		var cell:Vector2i=row[1]
		if visited.has(cell):
			continue
		visited[cell]=true
		var origin:Vector2=world._origin(cell)
		var coarse:Array=world._bake_coarse_cell(cell,origin,0,{})[2]
		var stitched:Array=world._bake_coarse_cell(cell,origin,8,{})[2]
		world._ensure_chunk(cell)
		var tile:Node3D=world.chunks[cell]
		var inst:=tile.get_node_or_null("MaintenanceRoad") as MeshInstance3D
		if inst==null:
			world._forget_chunk(cell)
			continue
		var fine:Array=inst.mesh.surface_get_arrays(0)
		if inst.material_override!=Road.material():
			printerr("Unexpected road material")
			quit(1)
			return
		var line:Array=row[2]
		var a:Vector2=line[0]
		var b:Vector2=line[1]
		var cross_a:Vector2=line[2]
		var cross_b:Vector2=line[3]
		for t:float in [.09,.16,.27,.35,.46,.52,.61,.73,.82,.94]:
			for across:float in [-4.7,-4.2,-3.57,-2.4,-.4,.5,2.1,3.57,4.11,4.66]:
				var p:=a.lerp(b,t)+cross_a.lerp(cross_b,t)*across
				if world._cell(p)!=cell:
					continue
				var f:=_sample(fine,p-origin)
				if f.is_empty():
					continue
				for lod:Array in [coarse,stitched]:
					var c:=_sample(lod,p-origin)
					if c.is_empty():
						continue
					var delta:Vector2=Vector2(c[0])-Vector2(f[0])
					if absf(delta.y)>max_v:
						witness=[cell,p,row[0],f[0],c[0]]
					max_u=maxf(max_u,absf(delta.x))
					max_v=maxf(max_v,absf(delta.y))
					var col:Color=c[1]-f[1]
					max_rgb=maxf(max_rgb,maxf(absf(col.r),maxf(absf(col.g),absf(col.b))))
					max_alpha=maxf(max_alpha,absf(col.a))
					var angle:=rad_to_deg(Vector3(c[2]).angle_to(Vector3(f[2])))
					max_normal_degrees=maxf(max_normal_degrees,angle)
					if Vector2(c[3]).x>.10 and Vector2(f[3]).x>.10:
						var phase:=Vector2(c[3]).distance_to(Vector2(f[3]))
						if phase<.012:
							grade_matches+=1
							grade_worst=maxf(grade_worst,phase)
							if angle>worst_grade_angle:
								worst_grade_angle=angle
								surface_witness=[f[2],c[2],f[3]]
						else:
							grade_mismatches+=1
					count+=1
		world._forget_chunk(cell)
		if visited.size()>=24:
			break
		await process_frame
	print("ROAD UV HANDOFF: cells=",visited.size()," samples=",count," lateral=",max_u," longitudinal=",max_v," rgb=",max_rgb," alpha=",max_alpha," normal deg=",max_normal_degrees," witness=",witness)
	print("ROAD GRADE HANDOFF: matches=",grade_matches," mismatches=",grade_mismatches," max encoded delta=",grade_worst," original lighting angle sample=",worst_grade_angle)
	world.free()
	var ok:=count>=80 and max_u<.008 and max_v<.018 and max_rgb<.002 and max_alpha<.002 and grade_matches>=600 and grade_mismatches*10<grade_matches and worst_grade_angle>18.0
	if ok and "--render" in OS.get_cmdline_user_args():
		ok=await _render_grade_pair(surface_witness)
	if ok: print("CRACKSHOT ROAD GRADE LIGHTING PASS")
	quit(int(not ok))

func _road_quad(normal: Vector3, grade: Vector2) -> MeshInstance3D:
	var tool := SurfaceTool.new()
	tool.begin(Mesh.PRIMITIVE_TRIANGLES)
	for p: Vector2 in [
		Vector2(-3,-3),Vector2(3,-3),Vector2(-3,3),
		Vector2(3,-3),Vector2(3,3),Vector2(-3,3)]:
		tool.set_normal(normal)
		tool.set_uv(Vector2(p.x,24.0+p.y))
		tool.set_uv2(grade)
		tool.set_color(Color(0.0,0.0,0.0,1.0))
		tool.add_vertex(Vector3(p.x,0.0,p.y))
	var node := MeshInstance3D.new()
	node.mesh = tool.commit()
	node.material_override = Road.material()
	root.add_child(node)
	return node

func _capture_pair(a: MeshInstance3D,b: MeshInstance3D) -> Array[Image]:
	a.show()
	b.hide()
	for i in 4: await RenderingServer.frame_post_draw
	var left := root.get_texture().get_image()
	a.hide()
	b.show()
	for i in 4: await RenderingServer.frame_post_draw
	var right := root.get_texture().get_image()
	return [left,right]

func _mean_light(a: Image,b: Image) -> float:
	if a==null or b==null or a.is_empty() or b.is_empty(): return INF
	var cx := a.get_width()/2.0
	var cy := a.get_height()/2.0
	var total := 0.0
	var count := 0
	for x in range(int(cx)-40,int(cx)+41,4):
		for y in range(int(cy)-30,int(cy)+31,4):
			var l := a.get_pixel(x,y)
			var r := b.get_pixel(x,y)
			total += absf(l.r-r.r)+absf(l.g-r.g)+absf(l.b-r.b)
			count += 1
	return total/float(count)

func _render_grade_pair(witness: Array) -> bool:
	# Apply the two measured normals from the same authored road location
	# to an otherwise identical surface to isolate lighting from shape.
	var fine: Vector3 = witness[0]
	var coarse: Vector3 = witness[1]
	var grade: Vector2 = witness[2]
	var left := _road_quad(fine,grade)
	var right := _road_quad(coarse,grade)
	var env := WorldEnvironment.new()
	env.environment = Environment.new()
	env.environment.background_mode = Environment.BG_COLOR
	env.environment.background_color = Color(.09,.10,.12)
	env.environment.ambient_light_source = Environment.AMBIENT_SOURCE_COLOR
	env.environment.ambient_light_color = Color(.54,.58,.67)
	env.environment.ambient_light_energy = .22
	root.add_child(env)
	var sun := DirectionalLight3D.new()
	root.add_child(sun)
	sun.position = fine*10.0
	sun.look_at(Vector3.ZERO,Vector3.FORWARD)
	var camera := Camera3D.new()
	root.add_child(camera)
	camera.current = true
	camera.position = Vector3(0.0,13.0,0.0)
	camera.look_at(Vector3.ZERO,Vector3.FORWARD)
	camera.fov = 43.0
	var near_frames := await _capture_pair(left,right)
	camera.position = Vector3(0.0,420.0,0.0)
	camera.fov = 1.4
	var far_frames := await _capture_pair(left,right)
	var near_delta := _mean_light(near_frames[0],near_frames[1])
	var far_delta := _mean_light(far_frames[0],far_frames[1])
	print("ROAD GRADE RENDER: near delta=",near_delta," far delta=",far_delta)
	var folder := ProjectSettings.globalize_path("res://build/road-grade-lighting")
	DirAccess.make_dir_recursive_absolute(folder)
	for n in 2:
		if near_frames[n]!=null: near_frames[n].save_png(folder.path_join("near-%d.png"%n))
		if far_frames[n]!=null: far_frames[n].save_png(folder.path_join("far-%d.png"%n))
	left.free()
	right.free()
	env.free()
	sun.free()
	camera.free()
	return is_finite(near_delta) and is_finite(far_delta) and near_delta>.012 and far_delta<.003
