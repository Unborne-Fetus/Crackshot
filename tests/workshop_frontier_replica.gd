extends SceneTree
## Build the real model-room table from the respective platform bounds. No
## rendered viewport, extra terrain chunks, or friendly characters are needed.
const World := preload("res://scripts/open_world.gd")
const Room := preload("res://scripts/workshop_model_room.gd")
const Towers := preload("res://scripts/waypoint_towers.gd")
const Friendly := preload("res://scripts/friendly_frontier.gd")
var failures := 0

func _initialize() -> void:
	call_deferred("_run")

func _expect(ok: bool, label: String) -> void:
	if not ok:
		failures += 1
		printerr("WORKSHOP FRONTIER REPLICA FAIL: ",label)

func _table(world: World, records: Array) -> Room:
	var room := Room.new()
	room.terrain_source = world
	room.waypoint_records = records
	var finish := StandardMaterial3D.new()
	room._build_basin_table(finish,finish,finish)
	return room

func _model_point(p: Vector2, bounds: Rect2) -> Vector2:
	var t := (p-bounds.position)/bounds.size
	return (Vector2(t.x,1.0-t.y)-Vector2(.5,.5))*Room.MODEL_SPAN

func _check_table(room: Room, world: World, records: Array, expanded: bool) -> void:
	var bounds := world.map_bounds()
	_expect(world.map_area_sq_miles()==(160 if expanded else 40),
		"table retains the selected expanded or core survey extent")
	var samples := Room.FRONTIER_MAP_SAMPLES if expanded else Room.MAP_SAMPLES
	var relief := room.get_node("BasinRelief") as MeshInstance3D
	var tint := relief.mesh.surface_get_material(0) as ShaderMaterial
	var arrays := relief.mesh.surface_get_arrays(0)
	var vertices: PackedVector3Array = arrays[Mesh.ARRAY_VERTEX]
	var surface_uv: PackedVector2Array = arrays[Mesh.ARRAY_TEX_UV]
	var survey: PackedVector2Array = arrays[Mesh.ARRAY_TEX_UV2]
	var colors: PackedColorArray = arrays[Mesh.ARRAY_COLOR]
	_expect(relief.get_meta(&"survey_bounds")==bounds and tint.get_shader_parameter(&"basin_min")==bounds.position
		and is_equal_approx(tint.get_shader_parameter(&"basin_span"),bounds.size.x), "real extent passed to terrain mesh and shader")
	var live: ShaderMaterial = world._terrain_mat
	_expect(tint.shader==Room.BASIN_RELIEF_FINISH,"table uses the live-atlas relief shader")
	_expect(is_equal_approx(float(tint.get_shader_parameter(&"slope_transition")),.055) and is_equal_approx(float(tint.get_shader_parameter(&"relief_shading")),.60),"both survey extents use the same relief finish and slope feather")
	_expect(tint.get_shader_parameter(&"region_surface_ids")==live.get_shader_parameter(&"region_surface_ids"),
		"all twelve province texture IDs match the actual terrain")
	_expect(tint.get_shader_parameter(&"dry_sand_id")==live.get_shader_parameter(&"surface_dry_sand_id")
		and tint.get_shader_parameter(&"wet_sand_id")==live.get_shader_parameter(&"surface_wet_sand_id"),
		"both shoreline texture IDs match the actual terrain")
	_expect(vertices.size()==samples*samples and relief.mesh.surface_get_array_index_len(0)==(samples-1)*(samples-1)*6,
		"single indexed relief remains bounded for each platform")
	var cross_section := room.get_node_or_null("BasinReliefCrossSection") as MeshInstance3D
	_expect(cross_section!=null,"the raised terrain has a closed cross-section on every table edge")
	if cross_section!=null:
		var side_arrays := cross_section.mesh.surface_get_arrays(0)
		var side_vertices: PackedVector3Array = side_arrays[Mesh.ARRAY_VERTEX]
		var side_colors: PackedColorArray = side_arrays[Mesh.ARRAY_COLOR]
		var perimeter := PackedVector3Array()
		for k in range(samples-1):
			perimeter.append(vertices[k])
		for k in range(samples-1):
			perimeter.append(vertices[k*samples+samples-1])
		for k in range(samples-1):
			perimeter.append(vertices[samples*samples-1-k])
		for k in range(samples-1):
			perimeter.append(vertices[(samples-1-k)*samples])
		_expect(side_vertices.size()==perimeter.size()*6 and side_colors.size()==side_vertices.size(),"all four cross-section faces share one bounded mesh")
		var exact := side_vertices.size()==perimeter.size()*6
		if exact:
			for k in perimeter.size():
				var p := perimeter[k]
				var q := perimeter[(k+1)%perimeter.size()]
				var pb := Vector3(p.x,1.06,p.z)
				var qb := Vector3(q.x,1.06,q.z)
				var expected: Array[Vector3] = [p,pb,q,q,pb,qb]
				for j in 6:
					exact = exact and side_vertices[k*6+j].is_equal_approx(expected[j])
					exact = exact and is_equal_approx(side_colors[k*6+j].a,1.0)
		_expect(exact,"cross-section joins every survey vertex and the tabletop without gaps")
		_expect(cross_section.find_children("*","CollisionShape3D",true,false).is_empty(),"display sides introduce no collision")
	var wet := 0
	for i in vertices.size():
		var coord := surface_uv[i]
		var at := bounds.position+Vector2(coord.x,1.0-coord.y)*bounds.size
		var raw := world.height_at(at)
		var water := raw<world.WATER_LEVEL and world._water_depth(at,world._cell(at))>0.0
		if water:
			wet+=1
		var bank: Color = world._ground_color(at,raw,world._cell(at))
		if absf(raw-survey[i].x)>.001 or absf(bank.a-survey[i].y)>.001 or colors[i].a!=float(not water):
			_expect(false,"relief does not sample displayed terrain and water mask")
			break
	_expect(wet>50,"relief preserves a readable real coastline")
	var roads := room.get_node("BasinRouteInlay") as MeshInstance3D
	var pavement := roads.mesh.surface_get_material(0) as StandardMaterial3D
	_expect(pavement!=null and not pavement.emission_enabled,"miniature roads use a non-glowing physical finish")
	if pavement!=null:
		_expect(pavement.albedo_color.is_equal_approx(Color.WHITE)
			and is_equal_approx(pavement.roughness,.84)
			and is_equal_approx(pavement.metallic,.015)
			and is_equal_approx(pavement.metallic_specular,.17)
			and not pavement.texture_repeat,
			"miniature road finish retains subdued reflection and clamped texture sampling")
		var finish := pavement.albedo_texture as GradientTexture2D
		_expect(finish!=null and finish.width==64 and finish.height==2
			and finish.fill_from==Vector2.ZERO and finish.fill_to==Vector2.RIGHT,
			"one bounded texture supplies the road cross-section")
		if finish!=null:
			var profile: Gradient = finish.gradient
			_expect(profile!=null and profile.sample(.5).is_equal_approx(Color(.34,.265,.385))
				and profile.sample(.03).is_equal_approx(Color(.42,.287,.312))
				and profile.sample(.97).is_equal_approx(Color(.42,.287,.312))
				and profile.sample(.12).is_equal_approx(profile.sample(.88)),
				"actual deck and matching mineral shoulders reproduce the authored road palette")
	var road_verts: PackedVector3Array = roads.mesh.surface_get_arrays(0)[Mesh.ARRAY_VERTEX]
	var road_indices: PackedInt32Array = roads.mesh.surface_get_arrays(0)[Mesh.ARRAY_INDEX]
	var road_uv: PackedVector2Array = roads.mesh.surface_get_arrays(0)[Mesh.ARRAY_TEX_UV]
	var road_normals: PackedVector3Array = roads.mesh.surface_get_arrays(0)[Mesh.ARRAY_NORMAL]
	var slope_ok := road_normals.size()==road_verts.size()
	var tilted := 0
	if slope_ok:
		for k in road_verts.size():
			var road_point := road_verts[k]
			var grid := (Vector2(road_point.x,road_point.z)/Room.MODEL_SPAN+Vector2(.5,.5)).clamp(Vector2.ZERO,Vector2.ONE)*float(samples-1)
			var col := mini(floori(grid.x),samples-2)
			var row := mini(floori(grid.y),samples-2)
			var tail := grid-Vector2(col,row)
			# Avoid ambiguous normals exactly on a shared triangle edge;
			# independently derive the rest from the submitted relief mesh.
			if minf(minf(tail.x,tail.y),minf(1.0-tail.x,1.0-tail.y))<.001 or absf(tail.x-tail.y)<.001:
				continue
			var index := row*samples+col
			var origin := vertices[index]
			var diagonal := vertices[index+samples+1]-origin
			var side := vertices[index+1]-origin if tail.x>=tail.y else vertices[index+samples]-origin
			var expected := diagonal.cross(side).normalized() if tail.x>=tail.y else side.cross(diagonal).normalized()
			slope_ok = slope_ok and road_normals[k].dot(expected)>.999
			tilted+=int(expected.dot(Vector3.UP)<.99)
	_expect(slope_ok and tilted>0,"miniature pavement normals match the actual relief triangles on sloped roads")
	var profile_ok := road_uv.size()==road_verts.size()
	for i in range(0,road_uv.size(),2):
		profile_ok = profile_ok and i+1<road_uv.size() and road_uv[i]==Vector2(0.,.5) and road_uv[i+1]==Vector2(1.,.5)
	_expect(profile_ok,"every road station maps the complete shoulder profile across both banks")
	var route_steps := 0
	var vertex_offset := 0
	var index_offset := 0
	var routes_match := true
	var bends_join := true
	var route_step := Room.FRONTIER_MAP_ROUTE_STEP if expanded else Room.MAP_ROUTE_STEP
	var route_limit := Room.FRONTIER_MAP_MAX_ROUTE_STEPS if expanded else Room.MAP_MAX_ROUTE_STEPS
	var edge := Vector2.ONE*Room.MODEL_SPAN*.5
	for route: PackedVector2Array in world._road_courseways.values():
		var previous_left := Vector3.INF
		var previous_right := Vector3.INF
		for n in range(1,route.size()):
			var length := route[n-1].distance_to(route[n])
			if length<.1:
				continue
			var steps := ceili(length/route_step)
			var a := _model_point(route[n-1],bounds)
			var b := _model_point(route[n],bounds)
			var side := (b-a).normalized().orthogonal()*Room.MAP_ROUTE_WIDTH*.5
			if vertex_offset+(steps+1)*2>road_verts.size() or index_offset+steps*6>road_indices.size():
				routes_match=false
				continue
			if previous_left.is_finite():
				bends_join=bends_join and previous_left.distance_to(road_verts[vertex_offset])<.001 and previous_right.distance_to(road_verts[vertex_offset+1])<.001
			for k in steps+1:
				var center := a.lerp(b,float(k)/steps)
				var left := road_verts[vertex_offset+k*2]
				var right := road_verts[vertex_offset+k*2+1]
				if k==0 or k==steps:
					var clipped_center := center.clamp(-edge,edge)
					var lp := Vector2(left.x,left.z)
					var rp := Vector2(right.x,right.z)
					var max_bank := Room.MAP_ROUTE_WIDTH*.5/.60+.0001
					routes_match=routes_match and lp.distance_to(clipped_center)<=max_bank and rp.distance_to(clipped_center)<=max_bank
					if absf(center.x)<edge.x-max_bank and absf(center.y)<edge.y-max_bank:
						routes_match=routes_match and ((lp+rp)*.5).distance_to(center)<.001 and lp.distance_to(rp)>=Room.MAP_ROUTE_WIDTH-.0001
				else:
					for bank in 2:
						var expected := (center+side*(1.0 if bank==0 else -1.0)).clamp(-edge,edge)
						var vertex := road_verts[vertex_offset+k*2+bank]
						routes_match=routes_match and Vector2(vertex.x,vertex.z).distance_to(expected)<.001
			previous_left=road_verts[vertex_offset+steps*2]
			previous_right=road_verts[vertex_offset+steps*2+1]
			for k in steps:
				var v := vertex_offset+k*2
				var expected_indices := [v,v+2,v+3,v,v+3,v+1]
				for j in 6:
					routes_match=routes_match and road_indices[index_offset+k*6+j]==expected_indices[j]
			route_steps+=steps
			vertex_offset+=(steps+1)*2
			index_offset+=steps*6
	_expect(routes_match and route_steps<=route_limit and vertex_offset==road_verts.size() and index_offset==road_indices.size(),
		"every miniature road ribbon follows the aligned survey with continuous triangle connectivity")
	_expect(bends_join,"consecutive ribbons share both bank endpoints without gaps at bends")
	var pin := room.get_node("MeridianMapPin") as Marker3D
	_expect(pin!=null and pin.get_child_count()==0 and Vector2(pin.position.x,pin.position.z).distance_to(_model_point(world.HUB_MAP,bounds))<.001,"survey location retained without visible yellow block")
	var show_anchor:=room.get_node("MeridianMapShow") as Node3D
	_expect(not show_anchor.visible and show_anchor.get_child_count()==0,"idle table does not instantiate either show model")
	var source:=preload("res://scenes/meridian_twin_keels.tscn").instantiate()
	root.add_child(source)
	source._party_strength=1.0
	source._party_payload=source.PartyPayload.CHOPPER
	source._party_hatch_open=1.0
	source._party_ball_rise=.65
	source._update_party_ball(false,0.0,true)
	room.update_map_show(source)
	var bike:=show_anchor.get_node_or_null("MiniatureKickstart") as Node3D
	_expect(bike!=null and bike.visible and show_anchor.visible,"partially deployed world chopper appears in miniature")
	var first_panel:MeshInstance3D=source._kickstart_chopper.panels[0]
	var miniature:MeshInstance3D=room._map_show_bike_panels.get(String(first_panel.name))
	_expect(miniature!=null and miniature.transform.is_equal_approx(first_panel.transform),"miniature copies the actual folded panel pose")
	var old_pose:=miniature.transform
	var old_height:=bike.position.y
	room.update_map_show(source)
	_expect(miniature.transform.is_equal_approx(old_pose) and is_equal_approx(old_height,bike.position.y),"unchanged source freezes the miniature")
	source._party_ball_rise=1.0
	source._update_party_ball(false,.1,true)
	room.update_map_show(source)
	_expect(miniature.transform.is_equal_approx(first_panel.transform) and not miniature.transform.is_equal_approx(old_pose),"miniature unfolds in lockstep with actual world panels")
	_expect(room._map_show_beams.size()==source._party_beam_heads.size(),"all world spotlight directions represented by tiny display cones")
	for i in room._map_show_beams.size():
		_expect(room._map_show_beams[i].visible and room._map_show_beams[i].basis.is_equal_approx(source._party_beam_heads[i].basis),"miniature spot follows world sweep")
	source._party_payload=source.PartyPayload.EARTH
	source._party_ball_rise=.75
	source._update_party_ball(true,0.0,false)
	room.update_map_show(source)
	var globe:=show_anchor.get_node_or_null("MiniatureYMCA") as MeshInstance3D
	_expect(globe!=null and globe.visible and not bike.visible,"world switches to globe exclusively")
	if globe!=null:
		var globe_finish:=globe.material_override as ShaderMaterial
		_expect(globe.mesh==source._party_ball.mesh and is_equal_approx(float(globe_finish.get_shader_parameter(&"unfold")),source._party_ball_unfold),"table globe uses same actual folding mesh and progress")
		_expect(is_zero_approx(float(globe_finish.get_shader_parameter(&"landmark_deployed"))) and is_zero_approx(float(globe_finish.get_shader_parameter(&"ball_view_far"))),"table globe never receives giant-world projection")
	source._party_ball_rise=0.0
	source._party_hatch_open=0.0
	source._party_strength=0.0
	source._update_party_ball(false,0.0,false)
	room.update_map_show(source)
	_expect(not show_anchor.visible and not bike.visible and not globe.visible,"parked show hides miniatures")
	for beam in room._map_show_beams:
		_expect(not beam.visible,"parked show hides spotlights")
	_expect(show_anchor.find_children("*","CollisionObject3D",true,false).is_empty() and room.find_children("MiniatureSpotlight*","Light3D",true,false).is_empty(),"miniature show is display-only without dynamic lights")
	source.free()
	var site_holder := room.get_node("BasinSiteMiniatures")
	var fort_batch:=site_holder.get_node("Outposts") as MultiMeshInstance3D
	var fort_poses:Array=fort_batch.get_meta(&"submitted_poses")
	var expected_rows: Array = []
	for site_index in world.POIS.size():
		if String(world.POIS[site_index][2])!="outpost":
			continue
		for bin: Array in world._proxy_bins.values():
			for row: Array in bin:
				if int(row[1])==site_index and int(row[2]) in [7,8] and bounds.has_point(row[0]):
					expected_rows.append(row)
	_expect(fort_poses.size()==expected_rows.size() and fort_poses.size()>world.FORT_IDS.size()*5 and fort_batch.multimesh.use_colors,
		"actual indexed building and perimeter masses replace the generic fort symbols")
	var horizontal:=Room.MODEL_SPAN/bounds.size.x
	var geometry_ok:=fort_poses.size()==expected_rows.size()
	if geometry_ok:
		for j in expected_rows.size():
			var row: Array=expected_rows[j]
			var pose: Transform3D=fort_poses[j]
			var spec: Vector4=row[3]
			var point: Vector2=row[0]
			var expected_center:=_model_point(point,bounds)
			var actual_scale:=pose.basis.get_scale()
			geometry_ok=geometry_ok and Vector2(pose.origin.x,pose.origin.z).distance_to(expected_center)<.0001
			geometry_ok=geometry_ok and absf(actual_scale.x-spec.x*horizontal)<.00001 and absf(actual_scale.z-spec.z*horizontal)<.00001
			geometry_ok=geometry_ok and pose.basis.x.normalized().dot(Basis(Vector3.UP,spec.w).x)>.999
	_expect(geometry_ok,"all miniature fortress masses retain real horizontal positions, dimensions and orientation")
	var station:=site_holder.get_node("Meridian") as MultiMeshInstance3D
	var station_poses:Array=station.get_meta(&"submitted_poses")
	_expect(station.multimesh.instance_count==34 and station_poses.size()==34,"current Meridian icon retains two keels, bridge, lift and 24 ring segments")
	var station_center:Vector3=(station_poses[0].origin+station_poses[4].origin)*.5
	_expect(absf(station_poses[0].origin.x-station_poses[4].origin.x)>.10,"separated keels match the twin-hull layout")
	_expect(absf(station_poses[8].origin.x-station_center.x)<.001,"skybridge connects both keels")
	_expect(station_poses[9].origin.x>station_center.x and station_poses[9].origin.y>station_poses[8].origin.y,"port-side lift projects above the bridge")
	for i in range(10,34):
		var pose:Transform3D=station_poses[i]
		var offset:=pose.origin-station_center
		_expect(absf(Vector2(offset.x,offset.z).length()-.043)<.001 and offset.y>.02,"raised circular track follows a constant radius")
	for item in station_poses:
		var pose:Transform3D=item
		for x:float in [-.5,.5]:
			for y:float in [-.5,.5]:
				for z:float in [-.5,.5]:
					var corner:=pose*Vector3(x,y,z)
					_expect(absf(corner.x)<=Room.MODEL_SPAN*.5+.001 and absf(corner.z)<=Room.MODEL_SPAN*.5+.001,"station geometry remains inside relief")
	var locked: Array = site_holder.get_meta(&"locked_relays")
	var open: Array = site_holder.get_meta(&"open_relays")
	var friendly: Dictionary = site_holder.get_meta(&"friendly_stops")
	for record: Dictionary in records:
		var ids := open if bool(record.unlocked) else locked
		var index := ids.find(record.id)
		if not bounds.grow(.01).has_point(record.map):
			_expect(index<0,"off-map relay cannot render misleadingly at the tabletop border")
			continue
		_expect(index>=0,"every on-map relay shows its live unlock state")
		if index>=0:
			var batch := site_holder.get_node("OpenRelays" if record.unlocked else "LockedRelays")
			var pose: Transform3D = batch.get_meta(&"submitted_poses")[index]
			_expect(Vector2(pose.origin.x,pose.origin.z).distance_to(_model_point(record.map,bounds))<.001,
				"relay shows its precise real position, not an edge-clamped guess")
	if expanded:
		var stop_batch := site_holder.get_node("FriendlyStops") as MultiMeshInstance3D
		var settlement_rows := Friendly.sites()
		_expect(friendly.size()==settlement_rows.size() and stop_batch.multimesh.instance_count==settlement_rows.size()*3,
			"every live frontier settlement has one three-piece model")
		var stop_poses: Array = stop_batch.get_meta(&"submitted_poses")
		for i in settlement_rows.size():
			var row: Dictionary = settlement_rows[i]
			_expect(friendly.get(StringName(row.id))==row.position,"friendly marker coordinates come from the world catalogue")
			var pose: Transform3D = stop_poses[i*3]
			_expect(Vector2(pose.origin.x,pose.origin.z).distance_to(_model_point(row.position,bounds))<.001,
				"center of each friendly symbol projects to its actual survey position")
		_expect(room.get_node("BasinSurveyTitle").text=="BASIN + FRONTIER",
			"expanded survey uses the current fitted front-plaque title")
		var legend := room.get_node_or_null("BasinMapLegend7") as Label3D
		_expect(legend!=null and legend.text==Room.MAP_SITE_LEGEND[7]
			and legend.modulate==Room.MAP_SITE_COLORS[7].lightened(.23),
			"friendly settlement markers retain their matching legend and color")
	else:
		_expect(room.get_node("BasinSurveyTitle").text=="ASHFALL BASIN",
			"core survey keeps its own fitted front-plaque title")
		_expect(friendly.is_empty() and not site_holder.has_node("FriendlyStops") and not room.has_node("BasinMapLegend7"),"Web keeps original Basin and legend, with no Windows-only icons")

func _check_frontier_landforms(world: World, expanded: bool) -> void:
	# Exercise the indexed terrain, not an independent copy of the new
	# landform formula. Web keeps the original forty-square-mile layout.
	var bounds := world.map_bounds()
	for peak: Vector4 in World.FRONTIER_PEAKS:
		var center := Vector2(peak.x,peak.y)
		_expect(bounds.has_point(center)==expanded,"outer peak belongs only to Windows survey")
		if not expanded:
			continue
		var key := world._cell(center)
		_expect(peak in world._peak_bins.get(key,[]),"outer summit indexed at its true coordinate")
		var h := world.height_at(center)
		_expect(h>145.0,"outer summit contributes a substantial natural silhouette")
		var slope_sum := 0.0
		for dir: Vector2 in [Vector2.LEFT,Vector2.RIGHT,Vector2.UP,Vector2.DOWN]:
			slope_sum += world.height_at(center+dir*peak.z)
		_expect(h>slope_sum*.25+90.0,"summit rises above its four surrounding foothills")
	for lake: Vector4 in World.FRONTIER_BASINS:
		var center := Vector2(lake.x,lake.y)
		_expect(bounds.has_point(center)==expanded,"outer lake belongs only to Windows survey")
		if not expanded:
			continue
		var key := world._cell(center)
		_expect(lake in world._basin_bins.get(key,[]),"outer lake indexed at its true coordinate")
		_expect(world._water_depth(center,key)>20.0 and world.height_at(center)<World.WATER_LEVEL-4.0,
			"outer lake has a visible waterline and substantial central depth")
		_expect(world._water_depth(center+Vector2(lake.z*1.3,0),world._cell(center+Vector2(lake.z*1.3,0)))<=0.0,
			"outer lake has a bounded eastern shore")

func _run() -> void:
	for mode: int in [1,0]:
		var world := World.new()
		world.expansion_mode = mode
		root.add_child(world)
		_check_frontier_landforms(world,mode==1)
		var relays := Towers.new()
		relays.setup(world)
		var live := relays.records()
		_expect(live.size()>1,"real tower catalogue available")
		relays.set_unlocked([live[0].id])
		var records := relays.records()
		# Prove the projection responds to records beyond the core
		# without mutating the already indexed world or leaking Web roads.
		records.append({"id":&"qa_outside","map":Vector2(-7800,12500),"unlocked":true,"floors":13})
		var began := Time.get_ticks_usec()
		var table := _table(world,records)
		print("WORKSHOP REPLICA %d sq mi table build: %.1f ms"%
			[world.map_area_sq_miles(),(Time.get_ticks_usec()-began)/1000.0])
		_check_table(table,world,records,mode==1)
		table.free()
		relays.free()
		world.free()
	if failures==0:
		print("CRACKSHOT WORKSHOP FRONTIER REPLICA PASS: 160/40 relief, real site projections, route-compatible survey space, relay state and friendly markers")
	quit(int(failures>0))
