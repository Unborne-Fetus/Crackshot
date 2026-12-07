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
	var n:=0
	var layer:Node3D=w._far_canopy.groups[key].draw
	if not is_instance_valid(layer): return 0
	for draw:MultiMeshInstance3D in layer.get_children():
		check(draw.cast_shadow==GeometryInstance3D.SHADOW_CASTING_SETTING_OFF,"far layer does not cast shadows")
		n+=draw.multimesh.instance_count
	return n

func _check_habitat_palette() -> void:
	var canopy := FarCanopy.new()
	var tops: Array[Color] = []
	var undersides: Array[Color] = []
	var nearest_top := INF
	var nearest_bottom := INF
	var species_count_ok := true
	var per_species_identity_ok := true
	for i in Flora.LARGE_NAMES.size():
		var geometry: Array = canopy._shape(i).surface_get_arrays(0)
		var colors: PackedColorArray = geometry[Mesh.ARRAY_COLOR]
		# The reduced geometry still costs three pairs of trunk triangles
		# and four pairs of leaf triangles; gains are material-only.
		species_count_ok = species_count_ok and colors.size()==42
		var top := colors[18]
		var bottom := colors[21]
		var expected: Color = Flora.TIP[i]
		# Ignore absolute luminance: atmospheric perspective appropriately
		# lightens these meshes, but warm/cool ordering must persist.
		per_species_identity_ok = per_species_identity_ok and ((top.r>top.b)==(expected.r>expected.b))
		for other: Color in tops:
			nearest_top = minf(nearest_top, _delta(top,other))
		for other: Color in undersides:
			nearest_bottom = minf(nearest_bottom, _delta(bottom,other))
		tops.append(top)
		undersides.append(bottom)
	print("FAR CANOPY PIGMENT: min pairwise max RGB separation top=",nearest_top," underside=",nearest_bottom)
	check(species_count_ok and per_species_identity_ok and nearest_top>=.025 and nearest_bottom>=.025,
		"all six distant silhouettes retain separate warm/cool habitat colors at the same mesh cost")

func _delta(a: Color,b: Color) -> float:
	return maxf(maxf(absf(a.r-b.r),absf(a.g-b.g)),absf(a.b-b.b))

func _run()->void:
	_check_habitat_palette()
	var render:bool="--render" in OS.get_cmdline_user_args()
	var mode:=int("--expanded" in OS.get_cmdline_user_args())
	var w:=World.new()
	w.expansion_mode=mode
	root.add_child(w)
	check(w._far_canopy!=null,"normal game world loads export-ready asset")
	if w._far_canopy==null:
		quit(1)
		return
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
	var expected:=int(w._far_canopy.counts[w._far_canopy._id(witness)])
	# Use the same world ownership hook as when optics streams a detailed tile.
	w._ensure_chunk(witness)
	w._flush_detail_transitions()
	check(not group.picked.has(witness),"fine tile immediately owns this cell")
	check(not is_instance_valid(group.draw),"coarse tree batch hidden before next frame")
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


func _frame_p95()->float:
	var durations:Array[int]=[]
	for i in 30:
		var start:=Time.get_ticks_usec()
		await RenderingServer.frame_post_draw
		durations.append(Time.get_ticks_usec()-start)
	durations.sort()
	return durations[28]/1000.
