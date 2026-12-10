extends SceneTree
const World := preload("res://scripts/open_world.gd")
const FarCanopy := preload("res://scripts/basin_far_canopy.gd")
const Flora := preload("res://scripts/basin_flora.gd")
var failures := 0

func _initialize()->void:
	call_deferred("_run")

func check(ok:bool,label:String)->void:
	if not ok:
		failures+=1
		printerr("FAR CANOPY FAIL: ",label)

func _drain(w:Node)->Vector2i:
	var frames:=0
	var peak:=0
	for i in 360:
		if w._far_canopy.queue.is_empty() and w._far_canopy.packet.is_empty(): break
		var at:=Time.get_ticks_usec()
		w._far_canopy.step(w)
		peak=maxi(peak,Time.get_ticks_usec()-at)
		frames+=1
	check(w._far_canopy.queue.is_empty() and w._far_canopy.packet.is_empty(),"bounded staging completes")
	return Vector2i(frames,peak)

func _amount(w:Node,key:Vector2i)->int:
	var layer:Node3D=w._far_canopy.groups[key].draw
	if not is_instance_valid(layer): return 0
	var owned: Dictionary = layer.get_meta(&"cell_draw_ranges",{})
	var recorded: Dictionary = w._far_canopy.groups[key].drawn
	check(owned.size()==recorded.size(),"every drawn cell has authored batch spans")
	var expected:=0
	var by_batch:Dictionary={}
	for cell: Vector2i in owned:
		check(recorded.has(cell),"live span belongs to a drawn cell")
		for span: Array in owned[cell]:
			var batch: MultiMesh = span[0]
			var first: int = span[1]
			var end: int = span[2]
			check(first>=0 and end>first and end<=batch.instance_count,"mask span is within its batch")
			expected+=end-first
			var indices: Dictionary = by_batch.get_or_add(batch,{})
			for i in range(first,end):
				check(not indices.has(i),"no two drawn cells own the same instance")
				indices[i]=true
	for draw:MultiMeshInstance3D in layer.get_children():
		check(draw.cast_shadow==GeometryInstance3D.SHADOW_CASTING_SETTING_OFF,"far layer does not cast shadows")
		# The headless dummy server never stores per-instance color writes.
		# A real renderer must agree index-for-index with ownership.
		if DisplayServer.get_name()!="headless":
			var indices: Dictionary = by_batch.get(draw.multimesh,{})
			var mismatches:=0
			for i in draw.multimesh.instance_count:
				mismatches+=int((draw.multimesh.get_instance_color(i).a>.5)!=indices.has(i))
			check(mismatches==0,"rendered alpha matches canopy ownership at every index")
	return expected


func _inside_triangle(p: Vector2, a: Vector2, b: Vector2, c: Vector2) -> bool:
	if absf((b-a).cross(c-a))<1e-8: return false
	var ab := (b-a).cross(p-a)
	var bc := (c-b).cross(p-b)
	var ca := (a-c).cross(p-c)
	return (ab>=0.0 and bc>=0.0 and ca>=0.0) or (ab<=0.0 and bc<=0.0 and ca<=0.0)

func _bilinear_alpha(image: Image, px: Vector2) -> float:
	var corner := Vector2i(px.floor())
	var frac := px - Vector2(corner)
	var a := lerpf(image.get_pixelv(corner).a,image.get_pixelv(corner+Vector2i.RIGHT).a,frac.x)
	var b := lerpf(image.get_pixelv(corner+Vector2i.DOWN).a,image.get_pixelv(corner+Vector2i.ONE).a,frac.x)
	return lerpf(a,b,frac.y)


func _check_distance_silhouette_coverage(source: Image) -> void:
	var atlas := source.duplicate() as Image
	atlas.convert(Image.FORMAT_RGBA8)
	check(atlas.has_mipmaps(),"far atlas retains its export mip chain")
	if not atlas.has_mipmaps(): return
	var data := atlas.get_data()
	var fine := Image.create_from_data(960,1440,false,Image.FORMAT_RGBA8,data.slice(0,atlas.get_mipmap_offset(1)))
	var coarse := Image.create_from_data(120,180,false,Image.FORMAT_RGBA8,data.slice(atlas.get_mipmap_offset(3),atlas.get_mipmap_offset(4)))
	for species in FarCanopy.ALPHA_CUTS.size():
		var cuts: Vector4 = FarCanopy.ALPHA_CUTS[species]
		var crop: Vector4 = FarCanopy.VIEW_CROPS[species]
		check(is_equal_approx(cuts.x,.31),"mip 0 reproduces the unmodified near atlas coverage")
		var reference := 0
		var prior := 0
		var corrected := 0
		for view in 36:
			var tile := Vector2((view%12)*80,(species*3+int(view/12))*80)
			# Midpoint grid lies inside the shipped crop and uses the
			# same bilinear texel-center convention as textureLod.
			for y in range(int(crop.y),int(crop.w),3):
				for x in range(int(crop.x),int(crop.z),3):
					var uv := tile + Vector2(x+.5,y+.5)
					reference += int(_bilinear_alpha(fine,uv-Vector2.ONE*.5)>=cuts.x)
					var a := _bilinear_alpha(coarse,uv/8.-Vector2.ONE*.5)
					prior += int(a>=cuts.x)
					corrected += int(a>=cuts.w)
		var old_error := absf(float(prior-reference)/maxi(reference,1))
		var new_error := absf(float(corrected-reference)/maxi(reference,1))
		print("FAR CANOPY COVERAGE ",Flora.LARGE_NAMES[species],": LOD3 old/new error ",old_error," / ",new_error," corrected ratio ",float(corrected)/maxi(reference,1))
		check(reference>0 and old_error>.10 and new_error<.075 and new_error<old_error*.5,
			"distance preserves original silhouette area instead of inflating "+Flora.LARGE_NAMES[species])


func _check_authored_silhouettes() -> void:
	var canopy := FarCanopy.new()
	var card := canopy._shape()
	var card_points: PackedVector3Array = card.surface_get_arrays(0)[Mesh.ARRAY_VERTEX]
	check(card_points.size()==6,"authored silhouette needs two triangles per instance instead of fourteen")
	var atlas := load(FarCanopy.AUTHORED_VIEWS) as Texture2D
	check(atlas!=null,"authored far canopy atlas is included by the normal export")
	if atlas==null:
		return
	var image := atlas.get_image()
	check(image!=null and image.get_size()==Vector2i(960,1440),"six species have 12 directions and three elevations each")
	if image==null or image.get_size()!=Vector2i(960,1440):
		return
	_check_distance_silhouette_coverage(image)
	var near := Flora.new()
	var worst := 1.0
	var pair_count := 0
	var identities: Array[int] = []
	for species in Flora.LARGE_NAMES.size():
		var box: Vector4 = FarCanopy.VIEW_CROPS[species]
		var missing := 0
		for y in 80:
			for x in 80:
				if x>=int(box.x) and x<int(box.z) and y>=int(box.y) and y<int(box.w): continue
				for row in 3:
					for azimuth in 12:
						missing+=int(image.get_pixel(azimuth*80+x,(species*3+row)*80+y).a>.02)
		check(missing==0,"cropped render card contains every authored canopy silhouette")
		var tree := near.canopy(species,null)
		var faces := tree.get_faces()
		for view: Vector2i in [Vector2i(0,1),Vector2i(5,2),Vector2i(9,0)]:
			var angle := view.x*TAU/12.0
			var pitch := deg_to_rad((view.y-1)*25.0)
			var direction := Vector3(sin(angle)*cos(pitch),sin(pitch),cos(angle)*cos(pitch))
			var right := Vector3(cos(angle),0,-sin(angle))
			var up := direction.cross(right)
			var projected := PackedVector2Array()
			projected.resize(faces.size())
			for v in faces.size():
				projected[v] = Vector2(faces[v].dot(right),faces[v].dot(up))
			var intersection := 0
			var silhouette_union := 0
			var occupancy := PackedByteArray()
			for y in range(1,80,4):
				for x in range(1,80,4):
					var coverage := 0
					# Independently query raster coverage, not an exact pixel
					# center which can be either side of a subpixel branch.
					for sample: Vector2 in [Vector2(.25,.25),Vector2(.25,.75),Vector2(.75,.25),Vector2(.75,.75)]:
						var p := FarCanopy.VIEW_OFFSET+FarCanopy.VIEW_SIZE*Vector2((x+sample.x)/80.0,1.0-(y+sample.y)/80.0)
						for vertex in range(0,projected.size(),3):
							if _inside_triangle(p,projected[vertex],projected[vertex+1],projected[vertex+2]):
								coverage+=1
								break
					var source_solid := coverage>=2
					var far_solid := image.get_pixel(view.x*80+x,(species*3+view.y)*80+y).a>=.45
					intersection+=int(source_solid and far_solid)
					silhouette_union+=int(source_solid or far_solid)
					occupancy.append(int(far_solid))
			if view==Vector2i(0,1):
				identities.append(hash(occupancy))
			worst=minf(worst,float(intersection)/maxi(1,silhouette_union))
			pair_count+=1
	var distinct := {}
	for id: int in identities:
		distinct[id]=true
	print("FAR CANOPY AUTHORED SILHOUETTES: ",pair_count," projections, minimum mask IoU=",worst)
	check(worst>.88 and distinct.size()==6,"six distinct far silhouettes hold actual near geometry through yaw and elevation")

func _check_front_facing_cards()->void:
	var vertices:PackedVector3Array=FarCanopy.new()._shape().surface_get_arrays(0)[Mesh.ARRAY_VERTEX]
	check(vertices.size()==6,"far canopy remains two triangles per instance")
	if vertices.size()!=6:
		return
	# Godot uses clockwise front faces. In the shader, right and up form
	# the same right-handed basis looking back toward the observer.
	for i in [0,3]:
		var winding:Vector3=(vertices[i+1]-vertices[i]).cross(vertices[i+2]-vertices[i])
		check(winding.dot(Vector3.BACK)<-.01,"authored card front faces the camera without inverting its lighting normal")

func _run()->void:
	_check_front_facing_cards()
	_check_authored_silhouettes()
	if "--projection-only" in OS.get_cmdline_user_args():
		quit(mini(1,failures))
		return
	var render:bool="--render" in OS.get_cmdline_user_args()
	var mode:=int("--expanded" in OS.get_cmdline_user_args())
	var w:=World.new()
	w.expansion_mode=mode
	root.add_child(w)
	check(w._far_canopy!=null,"normal game world loads export-ready asset")
	if w._far_canopy==null:
		quit(1)
		return
	for i in w._far_canopy.materials.size():
		check(w._far_canopy.materials[i].get_shader_parameter(&"alpha_cuts")==FarCanopy.ALPHA_CUTS[i],
			"distance correction is bound to the live "+Flora.LARGE_NAMES[i]+" canopy material")
	# A marked distant view of Meridian showed a bright rectangle above
	# the real carrier. Check actual proxy ownership at both visibility
	# thresholds, independently of detailed terrain residency.
	var hub_group:Vector2i=w._coarse_key(w._cell(World.HUB_MAP))
	var hub_rows:Array=w._proxy_bins[hub_group]
	var hub_index: int = -1
	for i in hub_rows.size():
		if int(hub_rows[i][1])==World.HUB_SITE and int(hub_rows[i][2])==0:
			hub_index=i
			break
	check(hub_index>=0,"Meridian retains a distant skyline entry")
	if hub_index>=0:
		var hub_cell:Vector2i=w._cell(World.HUB_MAP)
		var only:Dictionary={hub_group:true}
		var marked_position := Vector3(0.0,96.01,-6829.38)
		var marked_distance_squared:float=w._map(marked_position).distance_squared_to(World.HUB_MAP)
		w._update_party_ship_visibility(marked_distance_squared)
		w._refresh_proxies(hub_cell,only)
		check(w.base.visible and hub_index in w._proxy_exclusions[hub_group],"visible carrier excludes its overlapping skyline")
		w._update_party_ship_visibility(1800.0*1800.0)
		check(w._dirty_proxy_groups.has(hub_group),"ship visibility change invalidates its skyline immediately")
		w._refresh_proxies(hub_cell,only)
		check(not w.base.visible and hub_index not in w._proxy_exclusions[hub_group],"hidden carrier retains its distant silhouette")
		w._party_ship_show=true
		w._update_party_ship_visibility(1800.0*1800.0)
		w._refresh_proxies(hub_cell,only)
		check(w.base.visible and hub_index in w._proxy_exclusions[hub_group],"festival visibility also excludes the placeholder")
		w._party_ship_show=false
		w._update_party_ship_visibility(0.0)
		w._refresh_proxies(hub_cell,only)
	var cell:=w._cell(Vector2(40,5250))
	var focus:Vector2=w._origin(cell)+w._cell_extent(cell)*.5
	w._focus=cell
	w.set_graphics_horizon(6 if mode==1 else 2)
	w.set_far_canopy_allowed(true)
	var distant:=w._cell(focus+(Vector2(2925,1280) if mode==1 else Vector2(1785,690)))
	var g:Vector2i=w._coarse_key(distant)
	w._build_coarse(g)
	var coarse:Node3D=w._coarse[g]
	var group:Dictionary=w._far_canopy.groups[g]
	check(not group.picked.is_empty(),"distant terrain owns authored trees")
	if group.picked.is_empty():
		quit(1)
		return
	var first:=_drain(w)
	var amount:=_amount(w,g)
	var farthest:=0.0
	var witness:=distant
	for k:Vector2i in group.picked:
		var center:Vector2=w._origin(k)+w._cell_extent(k)*.5
		if center.distance_to(focus)>farthest:
			farthest=center.distance_to(focus)
			witness=k
	var old_corner := (float(w.VIEW_RADIUS)+.5)*float(w.CELL)*sqrt(2.)
	check(farthest >= (5.*old_corner if mode==1 else 1920.),"verify scenery reach against baseline detailed-cell footprint")
	check(amount>50 and w.colliders.is_empty(),"matching visible instances without far collision")
	check(coarse.get_node_or_null("FarCanopy")!=null,"far batches parent on same coarse terrain node")
	print("BASIN FAR CANOPY mode=",mode," distance target cell=",farthest," cells=",group.picked.size(),
		" instances=",amount," slices=",first.x," peak headless slice us=",first.y)
	if render:
		await _render_pair(w,g,focus,witness,mode)
		await _render_canopy_lighting(w._far_canopy)
	var expected:=int(w._far_canopy.counts[w._far_canopy._id(witness)])
	# Use the same world ownership hook as when optics streams a detailed tile.
	var previous_draw: Node3D = group.draw
	var previous_owners: Dictionary = group.drawn.duplicate()
	w._ensure_chunk(witness)
	w._flush_detail_transitions()
	check(not group.picked.has(witness) and not group.drawn.has(witness),"fine tile immediately owns this cell")
	var expected_remaining := 0
	for previous: Vector2i in previous_owners:
		if group.picked.get(previous,-1)==previous_owners[previous]:
			expected_remaining+=int(w._far_canopy.counts[w._far_canopy._id(previous)])
	check(group.draw==previous_draw and _amount(w,g)==expected_remaining and expected_remaining>=amount*.75,
		"claimed cell and changed neighbors are masked; unchanged trees stay visible during rebake")
	_drain(w)
	check(_amount(w,g)==amount-expected,"exact authored tree count removed on fine handoff")
	w._forget_chunk(witness)
	w._flush_detail_transitions()
	_drain(w)
	check(_amount(w,g)==amount,"exact authored tree count restored after leaving")
	w.set_far_canopy_allowed(false)
	check(group.picked.is_empty() and not is_instance_valid(group.draw),"Short preference keeps baseline no-far rendering")
	w.set_far_canopy_allowed(true)
	_drain(w)
	check(_amount(w,g)==amount,"returning to default restores the same canopy")
	w._prune_coarse(g+Vector2i(9,9),2)
	check(not w._far_canopy.groups.has(g),"pruned terrain drops canopy controller state")
	w.free()
	if failures==0: print("CRACKSHOT FAR CANOPY PASS")
	quit(mini(1,failures))

func _render_pair(w:Node,g:Vector2i,focus:Vector2,witness:Vector2i,mode:int)->void:
	var target:Vector2=w._origin(witness)+w._cell_extent(witness)*.5
	var env:=WorldEnvironment.new()
	env.environment=Environment.new()
	env.environment.background_mode=Environment.BG_COLOR
	env.environment.background_color=Color(.54,.63,.72)
	env.environment.ambient_light_source=Environment.AMBIENT_SOURCE_COLOR
	env.environment.ambient_light_color=Color.WHITE
	env.environment.ambient_light_energy=.7
	root.add_child(env)
	var sun:=DirectionalLight3D.new()
	sun.rotation_degrees=Vector3(-55,-35,0)
	root.add_child(sun)
	var cam:=Camera3D.new()
	cam.far=8700. if mode==1 else 2900.
	cam.fov=24.
	root.add_child(cam)
	cam.current=true
	cam.position=w._world(focus,maxf(w._rendered_height(focus),w._rendered_height(target))+115.)
	cam.look_at(w._world(target,w._rendered_height(target)+4.))
	var layer:Node3D=w._far_canopy.groups[g].draw
	layer.hide()
	for i in 4: await RenderingServer.frame_post_draw
	var before:=root.get_texture().get_image()
	var before_p95:=await _frame_p95()
	layer.show()
	for i in 4: await RenderingServer.frame_post_draw
	var after:=root.get_texture().get_image()
	var after_p95:=await _frame_p95()
	check(before!=null and after!=null and not before.is_empty() and not after.is_empty(),"actual Compatibility images captured")
	if before==null or after==null or before.is_empty() or after.is_empty(): return
	var changed:=0
	for y in range(0,after.get_height(),2):
		for x in range(0,after.get_width(),2):
			var a:=before.get_pixel(x,y)
			var b:=after.get_pixel(x,y)
			changed+=int(absf(a.r-b.r)+absf(a.g-b.g)+absf(a.b-b.b)>.055)
	check(changed>5,"actual long-view foliage changes pixels")
	var output:=ProjectSettings.globalize_path("res://build/far-canopy")
	for arg:String in OS.get_cmdline_user_args():
		if arg.begins_with("--capture-dir="): output=arg.trim_prefix("--capture-dir=")
	check(DirAccess.make_dir_recursive_absolute(output)==OK,"capture directory available")
	check(before.save_png(output.path_join("%d-off.png"%mode))==OK,"saved baseline frame")
	check(after.save_png(output.path_join("%d-on.png"%mode))==OK,"saved far-canopy frame")
	print("BASIN FAR CANOPY rendered changed samples=",changed," mode=",mode,
		" raster-frame p95 off/on ms=",before_p95,"/",after_p95)
	check(after_p95<maxf(55.0,before_p95+22.0),"repeated software renderer frames stay inside a broad regression budget")
	cam.free()
	sun.free()
	env.free()


func _render_canopy_lighting(layer:FarCanopy)->void:
	# Use the live foliage material and the same color-enabled batch
	# as exterior terrain. Isolate sun from fill to catch down-lit cards.
	var viewport:=SubViewport.new()
	viewport.size=Vector2i(320,200)
	viewport.own_world_3d=true
	viewport.render_target_update_mode=SubViewport.UPDATE_ALWAYS
	root.add_child(viewport)
	var env:=WorldEnvironment.new()
	env.environment=Environment.new()
	env.environment.background_mode=Environment.BG_COLOR
	env.environment.background_color=Color("#101010")
	env.environment.ambient_light_source=Environment.AMBIENT_SOURCE_DISABLED
	viewport.add_child(env)
	var camera:=Camera3D.new()
	camera.position=Vector3(0,7.5,325)
	camera.fov=16.0
	camera.current=true
	viewport.add_child(camera)
	var sun:=DirectionalLight3D.new()
	sun.rotation_degrees.x=-83.0
	sun.light_energy=1.0
	viewport.add_child(sun)
	var buckets:Array=[[],[],[],[],[],[]]
	var stamp:=Transform3D(Basis.IDENTITY.scaled(Vector3(15,17,15)),Vector3.ZERO)
	buckets[3].append([stamp,Color("#e1c7b3"),Vector2i.ZERO])
	var canopy:=layer._assemble(buckets)
	viewport.add_child(canopy)
	for i in 5: await RenderingServer.frame_post_draw
	var daytime:=_readable_canopy_pixels(viewport.get_texture().get_image())
	sun.hide()
	for i in 5: await RenderingServer.frame_post_draw
	var night:=_readable_canopy_pixels(viewport.get_texture().get_image())
	print("BASIN FAR CANOPY lighting witness daytime/night pixels=",daytime,"/",night)
	check(daytime>45 and night<daytime/8.0,
		"downward sun lights the visible far canopy face without making it glow at night")
	viewport.free()


func _readable_canopy_pixels(frame:Image)->int:
	if frame==null or frame.is_empty():
		return 0
	var total:=0
	for y in range(65,145):
		for x in range(115,205):
			var px:=frame.get_pixel(x,y)
			if px.get_luminance()>.23:
				total+=1
	return total


func _frame_p95()->float:
	var durations:Array[int]=[]
	for i in 30:
		var start:=Time.get_ticks_usec()
		await RenderingServer.frame_post_draw
		durations.append(Time.get_ticks_usec()-start)
	durations.sort()
	return durations[28]/1000.
