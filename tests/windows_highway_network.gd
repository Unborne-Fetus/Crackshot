extends SceneTree
const World := preload("res://scripts/open_world.gd")
const Atlas := preload("res://scripts/basin_atlas.gd")
const Route := preload("res://scripts/atlas_route.gd")
const Stops := preload("res://scripts/friendly_frontier.gd")
const Beacons := preload("res://scripts/frontier_waypoints.gd")
const Hwy := preload("res://scripts/frontier_highways.gd")
const Landscape := preload("res://scripts/frontier_landscape.gd")
const Rider := preload("res://scripts/player.gd")
var failures := 0

func _initialize() -> void:
	call_deferred("_run")

func _expect(ok: bool,message: String) -> void:
	if not ok:
		failures += 1
		printerr("FRONTIER HIGHWAY FAIL: ",message)

func _run() -> void:
	var wide := World.new()
	wide.expansion_mode = 1
	var then := Time.get_ticks_msec()
	root.add_child(wide)
	print("Highway index boot ms: ",Time.get_ticks_msec()-then)
	var core := World.new()
	core.expansion_mode = 0
	root.add_child(core)
	_expect(core._frontier_highway_road_ids.is_empty() and core._road_courseways.size()==World.LINKS.size()+World.HUB_LINKS.size(),
		"the browser's legacy road indices are unchanged")
	# Exercise the same mesh/collider builder as the streamed Meridian approach.
	for world: World in [wide,core]:
		var land := Landscape.new()
		land.build_hub(Vector3(0,0,118.0))
		var fixture := Node3D.new()
		world.add_child(fixture)
		world._flush_landscape(fixture,land,"MeridianPromenade")
		var pavement := fixture.get_node("MeridianPromenadeRoad") as MeshInstance3D
		var solids := fixture.get_node("MeridianPromenadeCollision") as StaticBody3D
		var bounds := pavement.mesh.get_aabb()
		var edges := fixture.get_node("MeridianPromenadeEdges") as MeshInstance3D
		var edge_bounds := edges.mesh.get_aabb()
		_expect(edges.material_override==pavement.material_override
			and absf(edge_bounds.position.x-bounds.position.x)<.002
			and absf(edge_bounds.end.x-bounds.end.x)<.002
			and absf(edge_bounds.position.z-bounds.position.z)<.002
			and absf(edge_bounds.end.z-bounds.end.z)<.002
			and absf(edge_bounds.end.y-(bounds.end.y+.065))<.002,
			"both platform approaches add matching modeled edge relief without extending the pavement footprint")
		var carrier: Node3D = world.base
		var hub: Node3D = carrier.get_node("MeridianTwinKeels")
		var ramp_foot: Vector3 = hub.call(&"dry_ramp_foot")
		var relative_foot := carrier.to_local(hub.to_global(ramp_foot))
		var datum_y: float = relative_foot.y-carrier.RAMP_FOOT.y
		_expect(absf(bounds.position.x+5.4)<.002 and absf(bounds.end.x-5.4)<.002
			and absf(bounds.end.z-187.01)<.002 and absf(bounds.position.y-.016)<.002,
			"both platform approaches preserve the central lane width, far road join and asphalt height")
		_expect(absf(bounds.position.z-(relative_foot.z-.05))<.002 and absf(datum_y)<.002,
			"the rendered apron meets the actual rebuilt ramp foot with 5 cm overlap at the Basin datum")
		_expect(solids.get_child_count()==1,"obsolete turnout collision is also removed")
		var shape := solids.get_child(0) as CollisionShape3D
		var box := shape.shape as BoxShape3D
		var low := shape.position-box.size*.5
		var high := shape.position+box.size*.5
		_expect(absf(low.x-bounds.position.x)<.002 and absf(high.x-bounds.end.x)<.002
			and absf(low.z-bounds.position.z)<.002 and absf(high.z-bounds.end.z)<.002
			and absf(box.size.y-.24)<.002 and absf(high.y-.010)<.002,
			"one unchanged-height drivable solid follows the exact visible pavement footprint")
		for x: float in [-5.0,0.0,5.0]:
			for setback: float in [.05,.5,1.0,1.75,2.25]:
				var sample := Vector2(x,relative_foot.z+setback)
				var footprint := Rect2(Vector2(low.x,low.z),Vector2(box.size.x,box.size.z))
				_expect(footprint.has_point(sample),"nearest approach solid supports former ramp gap at %s"%sample)
		# v403 report: terrain buried the central pavement at this station.
		# Recheck the recorded location on both platform terrain maps.
		var marked:Vector2=world._map(Vector3(10.96,88.07,-5450.28))
		var station:float=marked.y-World.HUB_MAP.y
		_expect(station>165.0 and station<172.0,"recorded road gap lies on the original apron")
		var datum:float=world.height_at(World.HUB_MAP)
		for longitudinal:float in [station-4.0,station,station+4.0,180.0,186.0,187.0]:
			for lateral:float in [-5.0,0.0,5.0]:
				var mapped:Vector2=World.HUB_MAP+Vector2(lateral,longitudinal)
				_expect(world._rendered_height(mapped)<=datum+.012,"marked apron asphalt remains above actual rendered terrain at "+str(mapped))
		# Report 403: test the actual terrain beneath the apron, not only
		# the synthetic fixture. Both game layouts must leave asphalt visible.
		for sample_station:int in range(165,188,2):
			for side:float in [-5.2,0.0,5.2]:
				var at:=World.HUB_MAP+Vector2(side,float(sample_station))
				_expect(world._rendered_height(at)<=datum+.012,"terrain does not bury the marked Meridian apron: "+str(at))
		var seam:=World.HUB_MAP+World.HUB_ROAD_OUTLET
		var seam_strips:Array[Dictionary]=world._road_strips(world._cell(seam))
		var matching:int=0
		for strip:Dictionary in seam_strips:
			if strip.has("meridian_join"):
				matching+=1
				_expect(absf(float(strip["meridian_join"].y)-(datum+.016))<.002,"streamed boulevard begins at fixed apron finish")
		_expect(matching>0,"actual road index contains the Meridian apron seam")
		fixture.free()
	# All four authored roadside worksite families use the same physical
	# bollard housing, including the widened shoulder on the pump terrace.
	# Exercise the real batching/collision path in both platform layouts.
	for marker_world:World in [wide,core]:
		for marker_kind:int in range(4):
			var marker_land:=Landscape.new()
			var marker_shoulder:=9.0 if marker_kind==2 else 6.3
			marker_land.build_feature(Vector3.ZERO,Vector2.RIGHT,marker_kind,7,func(_at:Vector3) -> float: return 0.0,marker_shoulder)
			var marker_fixture:=Node3D.new()
			marker_world.add_child(marker_fixture)
			marker_world._flush_landscape(marker_fixture,marker_land,"BollardFixture")
			var marker_body:=marker_fixture.get_node("BollardFixtureCollision") as StaticBody3D
			var physical_markers:=0
			for marker_index:int in range(4):
				var expected_at:=Vector3(float(marker_index*9-14),.28,-marker_shoulder)
				var housing_matches:=0
				var visual_matches:=0
				for marker_transform:Transform3D in marker_land.groups[0]:
					if marker_transform.origin.is_equal_approx(expected_at) and marker_transform.basis.get_scale().is_equal_approx(Vector3(.18,.68,.20)):
						visual_matches+=1
				for marker_node:CollisionShape3D in marker_body.get_children():
					var marker_shape:=marker_node.shape as BoxShape3D
					if marker_node.position.is_equal_approx(expected_at) and marker_shape!=null and marker_shape.size.is_equal_approx(Vector3(.18,.68,.20)) and not marker_node.disabled:
						housing_matches+=1
				_expect(visual_matches==1 and housing_matches==1,"one exact physical roadside housing at %s"%expected_at)
				physical_markers+=housing_matches
			_expect(physical_markers==4 and marker_body.collision_layer==1,"four physical bollards per worksite")
			marker_fixture.free()
	# Audit all seven transformed pillars at every anomaly landmark.
	# The three source meshes include branching and irregular profiles,
	# so exact transformed face vertices are checked, not merely boxes.
	var anomaly_count:=0
	for anomaly_index:int in World.POIS.size():
		if World.POIS[anomaly_index][2]!="anomaly":
			continue
		anomaly_count+=1
		var anomaly_holder:=Node3D.new()
		var anomaly_map:Vector2=core.site_map(anomaly_index)
		anomaly_holder.position=core._world(anomaly_map,0.0)
		core.add_child(anomaly_holder)
		core._landmark(anomaly_holder,anomaly_map,anomaly_index)
		var anomaly_fixture:=anomaly_holder.get_child(0) as Node3D
		var floating_titles:=0
		for decoration:Node in anomaly_fixture.get_children():
			if decoration is Label3D:
				floating_titles+=1
		_expect(floating_titles==0,"natural landmark has no floating title")
		_expect(anomaly_fixture.find_children("DirectionCaption*","Label3D",true,false).is_empty(),"outdoor landmark has no freestanding direction plaques")
		for shape_node:Node in anomaly_fixture.find_children("*","CollisionShape3D",true,false):
			var box_shape:BoxShape3D=(shape_node as CollisionShape3D).shape as BoxShape3D
			_expect(box_shape==null or not box_shape.size.is_equal_approx(Vector3(.24,2.75,.24)),"removed direction poles leave no invisible obstruction")
		_expect(anomaly_fixture.has_node("AnomalyPhotophores"),"natural landmark keeps its luminous identity")
		var anomaly_visual:=anomaly_fixture.get_node("AnomalyPillars") as MultiMeshInstance3D
		var anomaly_body:=anomaly_fixture.get_node("AnomalyPillarCollision") as StaticBody3D
		var anomaly_shape:ConcavePolygonShape3D=(anomaly_body.get_child(0) as CollisionShape3D).shape
		var source_faces:PackedVector3Array=anomaly_visual.multimesh.mesh.get_faces()
		var actual_faces:=anomaly_shape.get_faces()
		_expect(anomaly_visual.multimesh.instance_count==7 and actual_faces.size()==7*source_faces.size(),"all seven pillar shells are represented")
		_expect(anomaly_body.collision_layer==1 and anomaly_shape.backface_collision and anomaly_body.get_child_count()==1,"one double-sided physical stone shell per anomaly")
		# Native headless runs use the dummy rendering server, which
		# does not reliably read back MultiMesh instance transforms.
		# Independently reconstruct the authored poses from landmark
		# coordinates, sampled ground and the seven-profile layout.
		var vertex_set:Dictionary={}
		for actual_vertex:Vector3 in actual_faces:
			var vertex_key:=Vector3i((actual_vertex*1000.0).round())
			if not vertex_set.has(vertex_key):
				vertex_set[vertex_key]=[]
			vertex_set[vertex_key].append(actual_vertex)
		var anomaly_style:=anomaly_index%3
		for anomaly_pillar:int in range(7):
			var angle:=float(anomaly_pillar)*TAU/7.0+(.34 if anomaly_index==26 and anomaly_pillar==4 else 0.0)
			var radius:=11.0+anomaly_style*2.3
			var foot:=Vector3(cos(angle)*radius,0,sin(angle)*radius)
			foot.y=core._rendered_height(core._map(anomaly_fixture.to_global(foot)))-anomaly_fixture.global_position.y-.35
			var width:=4.8+float(anomaly_pillar%3)*1.6
			var height:float=(7.0+anomaly_style*2.6)*(.66+.12*anomaly_pillar)
			var expected_pose:=Transform3D(Basis(Vector3.UP,angle).scaled(Vector3(width,height,width)),foot)
			if DisplayServer.get_name()!="headless":
				_expect(anomaly_visual.multimesh.get_instance_transform(anomaly_pillar).is_equal_approx(expected_pose),"rendered instance matches authored pose")
			var found_all:=true
			for source_vertex:Vector3 in source_faces:
				var expected_vertex:=expected_pose*source_vertex
				var vertex_key:=Vector3i((expected_vertex*1000.0).round())
				var matched_vertex:=false
				# A sub-millimetre rounding boundary is not a geometry
				# difference. Probe adjacent buckets, with actual distance.
				for dx:int in range(-1,2):
					for dy:int in range(-1,2):
						for dz:int in range(-1,2):
							for candidate:Vector3 in vertex_set.get(vertex_key+Vector3i(dx,dy,dz),[]):
								if candidate.distance_to(expected_vertex)<.001:
									matched_vertex=true
							if matched_vertex:
								break
						if matched_vertex:
							break
					if matched_vertex:
						break
				if not matched_vertex:
					found_all=false
					printerr("PILLAR VERTEX MISSING: ",anomaly_index,"/",anomaly_pillar," expected=",expected_vertex," pose=",expected_pose)
					break
			_expect(found_all,"anomaly %d pillar %d matches its authored transformed surface"%[anomaly_index,anomaly_pillar])
		anomaly_holder.free()
	_expect(anomaly_count==16,"audit all sixteen anomaly sites")
	# Check the same real landmark path at the ship's outdoor approach.
	var hub_holder:=Node3D.new()
	hub_holder.position=core._world(World.HUB_MAP,0.0)
	core.add_child(hub_holder)
	core._landmark(hub_holder,World.HUB_MAP,World.HUB_SITE)
	_expect(hub_holder.find_children("DirectionCaption*","Label3D",true,false).is_empty(),"Meridian promenade has no direction board")
	_expect(hub_holder.find_children("MeridianPromenadeCollision*","StaticBody3D",true,false).size()==1,"promenade retains its walkable surface")
	hub_holder.free()
	# Sample actual indexed corridor cells, checking every eligible worksite
	# family. The absent caption must also leave no sign-only obstacle.
	var inspected_kinds:Dictionary={}
	for key:Vector2i in core._route_feature_bins:
		var features:Array=core._route_feature_bins[key]
		var adds_kind:=false
		for feature:Array in features:
			if not inspected_kinds.has(int(feature[2])) and not core._in_tunnel(feature[0],38.0):
				adds_kind=true
		if not adds_kind:
			continue
		var worksite_holder:=Node3D.new()
		var worksite_origin:Vector2=core._origin(key)
		worksite_holder.position=core._world(worksite_origin,0.0)
		core.add_child(worksite_holder)
		core._build_corridor(worksite_holder,key,worksite_origin)
		_expect(worksite_holder.find_children("*","Label3D",true,false).is_empty(),"roadside worksites have no floating text")
		var worksite_body:=worksite_holder.get_node_or_null("CorridorInfrastructureCollision") as StaticBody3D
		_expect(worksite_body!=null,"worksite retains real structural collision")
		if worksite_body!=null:
			for worksite_shape:CollisionShape3D in worksite_body.get_children():
				var shape_box:=worksite_shape.shape as BoxShape3D
				_expect(shape_box==null or not shape_box.size.is_equal_approx(Vector3(.14,1.85,.18)),"removed sign poles leave no invisible obstruction")
		for feature:Array in features:
			if not core._in_tunnel(feature[0],38.0):
				inspected_kinds[int(feature[2])]=true
		worksite_holder.free()
		if inspected_kinds.size()==4:
			break
	_expect(inspected_kinds.size()==4,"all four roadside worksite families inspected")
	# The carrier support datum is unchanged. Sample eight radial
	# directions in both world layouts; the extended shoulder has a
	# continuous blend with much less artificial grade than the old ring.
	for terrain_world:World in [wide,core]:
		var hub_datum:float=terrain_world._site_heights[World.HUB_SITE]
		for spoke:int in range(8):
			var axis:=Vector2.from_angle(float(spoke)*TAU/8.0)
			for radius:float in [0.0,95.0,190.0]:
				var at:Vector2=World.HUB_MAP+axis*radius
				_expect(absf(terrain_world._uncut_height(at,terrain_world._cell(at))-hub_datum)<.002,"carrier pad datum retained")
			for radius:float in [198.0,210.0,225.0,250.0,275.0,300.0,320.0]:
				var at:Vector2=World.HUB_MAP+axis*radius
				var natural:float=terrain_world._base_height(at,terrain_world._cell(at))
				var weight:float=World.meridian_terrain_weight(at)
				var expected:=lerpf(hub_datum,natural,weight)
				var sampled:float=terrain_world._uncut_height(at,terrain_world._cell(at))
				if terrain_world._water_depth(at,terrain_world._cell(at))<=0.0:
					_expect(absf(sampled-expected)<.01,"radial carrier blend samples exact natural relief at %s"%at)
				_expect(is_finite(terrain_world._rendered_height(at)),"rendered terrain stays finite")
	_expect(World.meridian_grade_weight(190.0)==0.0 and World.meridian_grade_weight(300.0)==1.0,"grade blends continuously into the unmodified ground")
	# Preserve the actual leaf-brush report pocket and its neighboring
	# planting seats, not just the center of the paved approach.
	var brush_map:Vector2=core._map(Vector3(-16.87,89.87,-5506.66))
	for dx:float in [-18.0,0.0,18.0]:
		for dy:float in [-18.0,0.0,18.0]:
			var brush_sample:=brush_map+Vector2(dx,dy)
			var legacy_weight:=smoothstep(190.0,225.0,brush_sample.distance_to(World.HUB_MAP))
			_expect(absf(World.meridian_terrain_weight(brush_sample)-legacy_weight)<.001,"recorded leaf contact pocket retains original grade")
	for side:float in [-1.0,1.0]:
		for distance:float in [210.0,235.0,260.0]:
			var side_sample:=World.HUB_MAP+Vector2(side*distance,0)
			_expect(absf(World.meridian_terrain_weight(side_sample)-World.meridian_grade_weight(distance))<.001,"side hills keep extended feather")
	var max_grade_weight_step:=0.0
	for radius:int in range(190,300):
		max_grade_weight_step=maxf(max_grade_weight_step,World.meridian_grade_weight(float(radius+1))-World.meridian_grade_weight(float(radius)))
	_expect(max_grade_weight_step<.014,"new transition never exceeds 1.4 percent blend change per metre")
	var network_data := wide.road_network_inputs()
	var network := Route.build_network(network_data.roads,network_data.count)
	var origins: Array[Vector2] = [World.HUB_MAP,Vector2(-8700,7500),Vector2(7100,-3700)]
	if wide.has_method(&"site_map"):
		for id: int in World.FORT_IDS:
			var moved: Vector2 = wide.call(&"site_map",id)
			if moved.distance_to(World.POIS[id][1])>100.0:
				var guide := Route.suggest_network(network,World.HUB_MAP,id)
				_expect(not guide.is_empty() and guide[-1][-1].distance_to(moved)<World.FORT_HALF+2.0,
					"relocated fortress road reaches its real gate, not its former Basin location")
	for row: Dictionary in Stops.SITES+Beacons.SITES:
		var goal := wide.highway_road_goal(StringName(row.id))
		_expect(goal>=0,"road graph key for "+String(row.id))
		for origin: Vector2 in origins:
			var guide := Route.suggest_network(network,origin,goal)
			_expect(not guide.is_empty() and guide[-1][-1].distance_to(row.position)<155.0,
				"connected real roads to %s from %s ending %s"%[row.id,origin,guide[-1][-1] if not guide.is_empty() else Vector2.INF])
	var length := 0.0
	var slope := 0.0
	var rough_worst := Vector2.ZERO
	var sampled := 0
	var dry_failures := 0
	var chosen := Vector2.INF
	for pair: Vector2i in wide._frontier_highway_road_ids:
		var points: PackedVector2Array = wide._road_courseways[pair]
		var local_max := 0.0
		var local_dry := dry_failures
		var local_pos := Vector2.ZERO
		for i in range(1,points.size()):
			var a := points[i-1]
			var b := points[i]
			var distance := a.distance_to(b)
			length += distance
			if distance<3.0:
				continue
			var count := maxi(1,ceili(distance/24.0))
			var previous := wide.height_at(a)
			for k in range(1,count+1):
				var p := a.lerp(b,float(k)/count)
				var h := wide.height_at(p)
				var pitch := absf(h-previous)/maxf(.01,distance/count)
				if pitch>local_max:
					local_max = pitch
					local_pos = p
				if pitch>slope:
					slope = pitch
					rough_worst = p
				previous = h
				if not wide.road_supports_travel(wide._world(p,wide._rendered_height(p))) or h<World.WATER_LEVEL+.6:
					dry_failures += 1
					if dry_failures<10:
						print("Road gap ",pair," at ",p," h ",h," water ",World.WATER_LEVEL," rendered ",wide._rendered_height(p))
				sampled += 1
				if not chosen.is_finite() and not core.contains_position(wide._world(p)) and k>2:
					chosen = p
		if local_max>.23 or dry_failures>local_dry:
			print("Challenging course ",pair," ",snappedf(local_max,.001)," at ",local_pos," misses ",dry_failures-local_dry)
	print("Highway: ",wide._frontier_highway_road_ids.size()," routes; ",roundi(length/1000.0)," km; ",
		sampled," sampled; max pitch ",slope," at ",rough_worst,"; dry/support misses ",dry_failures)
	_expect(wide._frontier_highway_road_ids.size()>=35 and length>=68000.0,"substantial paved network across outer map")
	_expect(dry_failures==0 and slope<=.31,"roads have dry rendered support and moderate two-way grade")
	_expect(chosen.is_finite(),"sample pavement beyond old map")
	if chosen.is_finite():
		var at := wide._world(chosen,wide._rendered_height(chosen))
		var key := wide._cell(chosen)
		wide._ensure_chunk(key)
		wide._set_collision(key,true)
		await physics_frame
		await physics_frame
		var terrain: Node3D = wide.chunks[key]
		_expect(not wide._road_strips(key).is_empty() and terrain.find_child("*Road*",true,false)!=null,
			"an outside tile streams actual pavement")
		var ray := PhysicsRayQueryParameters3D.create(at+Vector3.UP*3.0,at-Vector3.UP*4.0,1)
		var hit := wide.get_world_3d().direct_space_state.intersect_ray(ray)
		_expect(not hit.is_empty() and absf(hit.position.y-at.y)<.1,"outside road shares rideable terrain collision")
	await _ride_across_boundary(wide)
	var atlas := Atlas.new()
	atlas.terrain = wide
	atlas.size = Vector2(1152,648)
	atlas.set_waypoints([])
	atlas._rebuild_routes(Rect2(0,0,800,800))
	_expect(atlas._route_paths.size()==wide._road_courseways.size()+1,"Atlas paints every actual graded route")
	var stop: Dictionary = Stops.SITES[0]
	var marker := atlas._screen(stop.position,atlas._map_rect())
	atlas._pin_at(marker,atlas._waypoint_at(marker))
	var guide := atlas.road_preview_for(World.HUB_MAP)
	_expect(not guide.is_empty() and guide[-1][-1].distance_to(stop.position)<70.0,
		"the user-facing civil pin routes onto its real spur")
	if failures==0:
		print("CRACKSHOT WINDOWS HIGHWAY NETWORK PASS")
	atlas.free()
	core.free()
	wide.free()
	quit(int(failures>0))

func _ride_across_boundary(wide: World) -> void:
	for action: StringName in [&"move_left",&"move_right",&"move_forward",&"move_back",&"sprint",&"crouch",&"dash",&"jump"]:
		if not InputMap.has_action(action):
			InputMap.add_action(action)
	# One physical road crosses this chunk edge, well beyond the old
	# western Basin wall. Exercise the real bike and ground on both lanes.
	var seam := Vector2.INF
	var tangent := Vector2.ZERO
	for pair: Vector2i in wide._frontier_highway_road_ids:
		var course: PackedVector2Array = wide._road_courseways[pair]
		for i in range(1,course.size()):
			var a := course[i-1]
			var b := course[i]
			if a.distance_to(b)<410.0:
				continue
			var aim := a.direction_to(b)
			for t in [.50,.36,.64,.43,.57]:
				var point := a.lerp(b,t)
				if wide._core_key(wide._cell(point)) or wide._cell(point-aim*24.0)==wide._cell(point+aim*28.0):
					continue
				if absf(wide.height_at(point-aim*24.0)-wide.height_at(point+aim*28.0))>5.0:
					continue
				seam = point
				tangent = aim
				break
			if seam.is_finite():
				break
		if seam.is_finite():
			break
	_expect(seam.is_finite(),"find a real tile-crossing highway outside the legacy Basin")
	if not seam.is_finite():
		return
	for sense: float in [-1.0,1.0]:
		var heading := tangent*sense
		var p := seam-heading*27.0
		var start := wide._world(p,wide._rendered_height(p))
		var direction := Vector3(heading.x,0.0,-heading.y)
		wide.update_view(start,false)
		var rider := Rider.new()
		rider.position = start+Vector3.UP*.15
		root.add_child(rider)
		rider.rotation.y = atan2(-direction.x,-direction.z)
		for i in 5:
			await physics_frame
		rider.global_position = start+Vector3.UP*.06
		rider._set_motorcycle_active(true)
		rider.velocity = direction*44.0
		Input.action_press(&"move_forward")
		var lost := false
		for i in 62:
			await physics_frame
			if i>5 and rider.motorcycle_speed()<7.0:
				lost = true
		Input.action_release(&"move_forward")
		var finish := wide._map(rider.global_position)
		_expect(not lost and (finish-seam).dot(heading)>10.0 and absf((finish-seam).cross(heading))<7.0,
			"bike crosses the outside chunk seam under its own motion, direction %.0f"%sense)
		rider.queue_free()
		await physics_frame
