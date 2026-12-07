extends SceneTree
## A real motorcycle, real streamed tile colliders, and recorded route geometry.
const World = preload("res://scripts/open_world.gd")
const Player = preload("res://scripts/player.gd")
const Road = preload("res://scripts/frontier_road.gd")
const Tunnel = preload("res://scripts/frontier_tunnels.gd")
const Land := preload("res://scripts/frontier_landscape.gd")
const Surfaces := preload("res://scripts/surface_catalog.gd")
var failures := 0
var world: Node3D

func _initialize() -> void:
	call_deferred(&"_run")

func check(value: bool, label: String) -> void:
	if not value:
		failures += 1
		printerr("FRONTIER ROADS FAIL: ",label)

func _run() -> void:
	for action: StringName in [&"move_left",&"move_right",&"move_forward",&"move_back",&"sprint",&"crouch",&"jump",&"dash"]:
		if not InputMap.has_action(action):
			InputMap.add_action(action)
	world = World.new()
	root.add_child(world)
	# The live approach now has one continuous central slab, not the retired
	# six turnouts. Preserve exact deck, painted UVs, and collider even with
	# a separate rendered perimeter profile.
	var land := Land.new()
	land.build_hub(Vector3(0,0,118.0))
	var visual := Node3D.new()
	root.add_child(visual)
	world._flush_landscape(visual,land,"MeridianPromenade")
	var road := visual.get_node_or_null("MeridianPromenadeRoad") as MeshInstance3D
	var edges := visual.get_node_or_null("MeridianPromenadeEdges") as MeshInstance3D
	var bodies := visual.get_node_or_null("MeridianPromenadeCollision") as StaticBody3D
	check(road!=null and road.material_override==Road.material(),"promenade uses the same regular road shader resource")
	var aggregate: Variant = Road.material().get_shader_parameter(&"promenade_aggregate")
	check(aggregate is float and is_equal_approx(float(aggregate),1.0),"promenade aggregate strength is explicitly initialized for rendering and comparison")
	check(land.solids.size()==1 and land.groups[0].size()==1 and land.groups[1].is_empty(),
		"one central slab; no obsolete turnouts, streetlights or luminous strips")
	if road!=null and land.groups[0].size()==1:
		var arrays: Array = road.mesh.surface_get_arrays(0)
		var vertices: PackedVector3Array = arrays[Mesh.ARRAY_VERTEX]
		var uv: PackedVector2Array = arrays[Mesh.ARRAY_TEX_UV]
		var normals: PackedVector3Array = arrays[Mesh.ARRAY_NORMAL]
		var colors: PackedColorArray = arrays[Mesh.ARRAY_COLOR]
		check(road.mesh.get_surface_count()==1 and vertices.size()==6 and uv.size()==6,
			"only two triangles cover the one road top, with no duplicate pavement")
		var bounds := road.mesh.get_aabb()
		check(absf(bounds.position.x+5.4)<.002 and absf(bounds.end.x-5.4)<.002 and
			absf(bounds.position.y-.016)<.002 and absf(bounds.position.z-64.95)<.002 and
			absf(bounds.end.z-187.01)<.002,"ramp has 5 cm paved overlap, unchanged lane width, grade and far join")
		if vertices.size()==6:
			var transform: Transform3D = land.groups[0][0]
			var corners := [Vector3(-.5,.5,-.5),Vector3(.5,.5,-.5),Vector3(.5,.5,.5),Vector3(-.5,.5,.5)]
			var indices := [0,1,2,0,2,3]
			for i in vertices.size():
				var expected: Vector3 = transform*corners[indices[i]]+Vector3.UP*.006
				check(vertices[i].is_equal_approx(expected), "road top is welded to the exact slab")
				check(uv[i].is_equal_approx(Vector2(vertices[i].x,vertices[i].z)) and normals[i].y>.99,"road uses metre UVs and upward faces")
				check(colors[i].is_equal_approx(Color(0,0,0,0)),"promenade uses dark textured pavement without blue luminous guides")
	check(edges!=null and edges.material_override==Road.material() and edges.mesh.get_surface_count()==1,
		"the separate perimeter finish uses the regular road material")
	if edges!=null:
		var rim: PackedVector3Array = edges.mesh.surface_get_arrays(0)[Mesh.ARRAY_VERTEX]
		var raised := 0
		for i in range(0,rim.size(),3):
			var a := rim[i]
			var b := rim[i+1]
			var c := rim[i+2]
			var normal := (c-a).cross(b-a)
			if normal.length_squared()<.0000001:
				continue # The tapered metal fades down at the two road joins.
			for p: Vector3 in [a,b,c]:
				check(absf(p.x)>=5.4-Road.EDGE_LIP_WIDTH-.002 and absf(p.x)<=5.402,
					"modeled relief never overlaps the drivable central pavement")
			var center := (a+b+c)/3.0
			check(absf(a.y-.016)>.0005 or absf(b.y-.016)>.0005 or absf(c.y-.016)>.0005,
				"the perimeter contains no duplicate coplanar asphalt triangle")
			raised+=int(center.y>.025)
		check(raised>0,"the perimeter has actual raised geometry, not a second asphalt plane")
	check(bodies!=null and bodies.get_child_count()==1 and visual.get_child_count()==3,
		"one existing road solid; the separate perimeter has no physics body")
	if bodies!=null and bodies.get_child_count()==1 and land.solids.size()==1:
		var shape := bodies.get_child(0) as CollisionShape3D
		var data: Array = land.solids[0]
		var box := shape.shape as BoxShape3D
		check(shape.transform.is_equal_approx(Transform3D(data[0],data[1])) and box.size.is_equal_approx(data[2]) and
			box.size.is_equal_approx(Vector3(10.8,.24,122.06)),
			"central collision is the original width/height with the matching apron extension")
	# Use the live indexed road and triangulator from the exact reported
	# north seam. Matching the apron at every central-lane boundary point
	# prevents the illuminated terrain line seen from the sloping approach.
	var join := World.HUB_MAP+World.HUB_ROAD_OUTLET
	var key: Vector2i = world._cell(join)
	var strip_list: Array[Dictionary] = world._road_strips(key)
	var real_strips: Array[Dictionary] = []
	for strip: Dictionary in strip_list:
		if strip.has("meridian_join"):
			real_strips.append(strip)
	check(not real_strips.is_empty(),"actual streamed road tags the narrow Meridian outlet only")
	if not real_strips.is_empty():
		var strip := real_strips[0]
		var mesh := SurfaceTool.new()
		mesh.begin(Mesh.PRIMITIVE_TRIANGLES)
		var triangle := PackedVector2Array([join+Vector2(-8,-1),join+Vector2(-8,9),join+Vector2(8,-1)])
		var datum: float = world.height_at(World.HUB_MAP)
		var emitted := Road.emit_triangle(mesh,strip,triangle,Vector3(datum,datum,datum),join)
		check(emitted>=3,"live outlet footprint triangulates at the exact seam")
		if emitted>=3:
			var arrays: Array = mesh.commit().surface_get_arrays(0)
			var verts: PackedVector3Array = arrays[Mesh.ARRAY_VERTEX]
			var colors: PackedColorArray = arrays[Mesh.ARRAY_COLOR]
			var welds := 0
			for i in verts.size():
				if absf(verts[i].z)<.002:
					welds+=1
					check(absf(verts[i].y-(datum+.016))<.001 and colors[i].a<.005,
						"outlet starts at the apron top and finish, not the raised standard asphalt")
			check(welds>=2,"multiple intersections at the seam use the matching finish")
			check(is_equal_approx(Road._finished_road_y(strip,join+Vector2(0,7),datum+.075),datum+.075),
				"short longitudinal weld leaves the usual road bias intact beyond the join")
	visual.free()
	var sections: Array = [[36,16,360.0],[36,12,360.0],[8,10,460.0],[36,34,260.0],[36,10,260.0]]
	for row: Array in sections:
		var points: PackedVector2Array = world._road_courseways[Vector2i(row[0],row[1])]
		var passed := await _ride(points,14.0,row[2])
		check(passed,"live 160 mph ride on route %d → %d" % [row[0],row[1]])
	# Captured Windows routes: the fairly low plaza slab had a sheer side
	# that trapped a bike, and a high parallel hairpin contaminated the low lane.
	var plaza_center := World.HUB_MAP+Vector2(0,87.49)
	var sideways := PackedVector2Array([plaza_center+Vector2(8.7,0),plaza_center+Vector2(1.3,0)])
	check(await _ride(sideways,0.0,6.0),"real rider crosses onto the Meridian promenade at the reported side seam")
	# The marked central yard was blocking the straight lane; it must
	# stay continuously drivable after removing the detached road slice.
	var plaza_run := PackedVector2Array([World.HUB_MAP+Vector2(0,72),World.HUB_MAP+Vector2(0,180)])
	check(await _ride(plaza_run,0.0,102.0),"real rider clears the opened Meridian promenade outbound")
	plaza_run.reverse()
	check(await _ride(plaza_run,0.0,102.0),"real rider clears the opened Meridian promenade inbound")
	# The 403 report walked past buried asphalt at x≈11, 170 m north
	# of the landing. The original road slabs are continuous in plan;
	# check the streamed ground and the full physical seam both ways.
	var datum: float = world.height_at(World.HUB_MAP)
	for station: int in range(165,188,2):
		for side: float in [-5.2,0.0,5.2]:
			var mapped := World.HUB_MAP+Vector2(side,float(station))
			check(world._rendered_height(mapped)<=datum+.012,
				"streamed terrain does not cover Meridian apron asphalt: %s"%Vector2(side,station))
	var marked_join := PackedVector2Array([World.HUB_MAP+Vector2(0,143),World.HUB_MAP+Vector2(0,239)])
	check(await _ride(marked_join,0.0,90.0),"mounted rider crosses the revealed apron into the boulevard")
	marked_join.reverse()
	check(await _ride(marked_join,0.0,90.0),"mounted rider crosses the same boulevard join inbound")
	var cairn := PackedVector2Array([Vector2(261.56,5319.34),Vector2(260.66,5326.66),Vector2(259.32,5333.88),
		Vector2(257.55,5341.00),Vector2(255.34,5348.03),Vector2(252.69,5354.97)])
	var worst := 0.0
	for j in cairn.size()-1:
		var a: Vector2 = cairn[j]
		var b: Vector2 = cairn[j+1]
		for i in 4:
			var lo := a.lerp(b,float(i)*.25)
			var hi := a.lerp(b,float(i+1)*.25)
			worst = maxf(worst,absf(_road_height(hi)-_road_height(lo))/lo.distance_to(hi))
	check(worst<.44,"lower eastern hairpin stays drivable at the reported stall (peak grade %.1f%%)" % (worst*100.0))
	check(await _ride(cairn,0.0,31.0),"live mounted rider clears the actual eastern hairpin stall")
	# The marked approach north of Meridian used to hit a 75% grade on
	# the east branch. Inspect the actual sampled road mesh and ride it.
	var marked_branch: PackedVector2Array = world._road_courseways[Vector2i(World.HUB_SITE,11)]
	var marked_grade := 0.0
	for segment in range(1,marked_branch.size()):
		var a := marked_branch[segment-1]
		var b := marked_branch[segment]
		for k in 8:
			var from := a.lerp(b,k/8.0)
			var to := a.lerp(b,(k+1)/8.0)
			if from.x<58.0 or from.x>108.0 or from.distance_to(to)<.01:
				continue
			marked_grade = maxf(marked_grade,absf(_road_height(to)-_road_height(from))/from.distance_to(to))
	check(marked_grade>0.0 and marked_grade<.46,"marked Meridian east approach grade is passable (peak %.1f%%)"%(marked_grade*100.0))
	check(await _ride(marked_branch,14.0,185.0),"physical rider clears the marked Meridian east approach")

	# The v0.56 and v0.61 clips return to the same Basin crossing.
	# Replay the latest marked line through both grades, inside the paved area.
	var crossing := Vector2(770.55,6052.55)
	var marked_curve := PackedVector2Array([Vector2(783.6,6066.33),Vector2(782.0,6061.14),
		Vector2(781.97,6058.7),Vector2(782.74,6051.01),Vector2(783.91,6046.84)])
	var highest_grade := 0.0
	for i in range(1,marked_curve.size()):
		for j in 6:
			var a := marked_curve[i-1].lerp(marked_curve[i],j/6.0)
			var b := marked_curve[i-1].lerp(marked_curve[i],(j+1)/6.0)
			highest_grade = maxf(highest_grade,absf(_road_height(b)-_road_height(a))/a.distance_to(b))
	check(highest_grade<.30,"marked Basin lane no longer drops across the crossing (peak %.1f%%)"%(highest_grade*100.0))
	for axis: Vector2 in [Vector2(10.4294,12.0346).normalized(),Vector2(13.5765,-8.2940).normalized()]:
		check(await _ride(PackedVector2Array([crossing-axis*39,crossing+axis*39]),0.0,68.0),
			"real mounted rider clears both sides of the marked Basin crossing")

	# The next two reports identify a different intersection at the eastern
	# ledge, where one old 16m span dropped over 70m into the lower lane.
	var ledge := Vector2(248.04,5548.11)
	for route_id: Vector2i in [Vector2i(36,34),Vector2i(27,16)]:
		var route: PackedVector2Array = world._road_courseways[route_id]
		var distances := PackedFloat32Array([0.0])
		var best := INF
		var station := 0.0
		for i in route.size()-1:
			var a := route[i]
			var b := route[i+1]
			var q := Geometry2D.get_closest_point_to_segment(ledge,a,b)
			if q.distance_to(ledge)<best:
				best = q.distance_to(ledge)
				station = distances[-1]+a.distance_to(q)
			distances.append(distances[-1]+a.distance_to(b))
		var grade := 0.0
		var junction_grade := 0.0
		for j in range(-112,80,2):
			var a := _point(route,distances,station+j)
			var b := _point(route,distances,station+j+2)
			var slope := absf(_road_height(a)-_road_height(b))/maxf(.001,a.distance_to(b))
			grade = maxf(grade,slope)
			if absi(j)<45:
				junction_grade = maxf(junction_grade,slope)
		# The approach is still a mountain road. Bound it separately from
		# the formerly near-vertical grade right at the junction.
		check(best<10.0 and junction_grade<.35 and grade<.53,
			"eastern ledge route %s joins smoothly (junction %.1f%%, approach %.1f%%)"%[route_id,junction_grade*100.0,grade*100.0])
		check(await _ride(route,station-112.0,190.0),"physical rider stays on pavement at the eastern ledge route %s"%route_id)

	var chosen: Dictionary = {}
	for data: Dictionary in world._tunnels:
		if absf(float(data.hb)-float(data.ha))/float(data.length)<.075 and data.roof_first<65.0:
			chosen = data
			break
	check(not chosen.is_empty(),"a real straight bore allows a controlled physical traversal")
	if not chosen.is_empty():
		var middle := float(chosen.roof_first)+18.0
		var station: Vector2 = chosen.a+chosen.dir*middle
		var deck := Tunnel.deck(chosen,middle)
		check(world.road_supports_travel(world._world(station,deck)) and not world.road_supports_travel(world._world(station,deck+Tunnel.ROOF_HEIGHT+2.0)),
			"pavement support does not engage on the mountain above a bore")
		var axis: Vector2 = chosen.dir
		var a: Vector2 = chosen.a-axis*42.0
		var end: Vector2 = chosen.b+axis*42.0
		var covered := await _ride(PackedVector2Array([a,end]),0.0,minf(a.distance_to(end)-1.0,float(chosen.roof_first)+105.0))
		check(covered,"real physical ride crosses flush bore apron into mountain liner")
	var prism: Dictionary = {}
	for data: Dictionary in world._tunnels:
		if Vector2(data.a).distance_to(World.PRISM_BORE_START)<.03:
			prism = data
			break
	check(not prism.is_empty(),"Prism road retains its surveyed new escarpment tunnel")
	if not prism.is_empty():
		var axis: Vector2 = prism.dir
		var before: Vector2 = prism.a-axis*55.0
		var after: Vector2 = prism.b+axis*55.0
		var span := before.distance_to(after)-4.0
		check(check_prism_road(prism),"Prism asphalt and hillside use separate surfaces through the tunnel")
		check(await _ride(PackedVector2Array([before,after]),0.0,span),"motorcycle traverses the entire Prism tunnel east to west")
		check(await _ride(PackedVector2Array([after,before]),0.0,span),"motorcycle traverses the entire Prism tunnel west to east")
	var sundrop: Dictionary = {}
	for data: Dictionary in world._tunnels:
		if Vector2(data.a).distance_to(World.SUNDROP_BORE_START)<.03:
			sundrop = data
			break
	check(not sundrop.is_empty(),"Crown of Silt ↔ Sundrop Fault retains its dry surveyed bore")
	if not sundrop.is_empty():
		var axis: Vector2 = sundrop.dir
		var before: Vector2 = sundrop.a-axis*58.0
		var after: Vector2 = sundrop.b+axis*58.0
		var span := before.distance_to(after)-4.0
		var roof := float(sundrop.roof_last)-float(sundrop.roof_first)
		check(roof>270.0 and absf(float(sundrop.hb)-float(sundrop.ha))/float(sundrop.length)<.06,
			"Sundrop bore provides an extended sheltered ride with a moderate grade")
		var min_cover := INF
		for metre in range(ceili(sundrop.roof_first+15.0),floori(sundrop.roof_last-15.0),2):
			for lane: float in [-6.0,0.0,6.0]:
				var sample: Vector2 = sundrop.a+axis*float(metre)+Vector2(sundrop.cross)*lane
				var cover: float = world._raw_height(sample)-Tunnel.deck(sundrop,float(metre))-Tunnel.ROOF_HEIGHT
				min_cover = minf(min_cover,cover)
		check(min_cover>4.5,"Sundrop liner remains buried beneath solid ridge cover across its full core")
		for edge: Vector2 in [before,after,Vector2(sundrop.a),Vector2(sundrop.b)]:
			check(world._raw_height(edge)>World.WATER_LEVEL+3.0
				and world._water_depth(edge,world._cell(edge))<=0.0,
				"Sundrop portals and their feeder lanes are dry")
		check(await _ride(PackedVector2Array([before,after]),0.0,span),"motorcycle traverses the entire Sundrop tunnel westbound")
		check(await _ride(PackedVector2Array([after,before]),0.0,span),"motorcycle traverses the entire Sundrop tunnel eastbound")
	await _verify_meridian_split()
	await _verify_east_ridge()
	if failures==0:
		print("CRACKSHOT FRONTIER ROADS PASS: continuous graded routes, live mounted steering and flush tunnel approach")
	quit(int(failures>0))

func check_prism_road(bore: Dictionary) -> bool:
	# The roof can be walked on but must not count as the road or enable the bike boost.
	var station: float = (bore.roof_first+bore.roof_last)*.5
	var point: Vector2 = bore.a+bore.dir*station
	var deck := Tunnel.deck(bore,station)
	return float(bore.roof_last)-float(bore.roof_first)>82.0 and world._raw_height(point)>deck+24.0 \
		and world.road_supports_travel(world._world(point,deck)) \
		and not world.road_supports_travel(world._world(point,deck+Tunnel.ROOF_HEIGHT+2.0))

func _verify_east_ridge() -> void:
	# One lane used to lose about 90 m over a single 16 m span. These
	# axes reproduce both differently graded approaches through the mesh.
	var center := World.EAST_RIDGE_CROSSING
	var axes := [Vector2(-.540,.842).normalized(),Vector2(.827,-.562).normalized()]
	for axis: Vector2 in axes:
		var start := center-axis*81.0
		var finish := center+axis*81.0
		var other_grade := 0.0
		var peak_banking := 0.0
		for dist in range(-66,67):
			var at := center+axis*float(dist)
			var next := at+axis
			var side := axis.orthogonal()
			for offset: float in [-2.5,0.0,2.5]:
				var prior_h := _road_height(at+side*offset)
				var next_h := _road_height(next+side*offset)
				other_grade = maxf(other_grade,absf(prior_h-next_h))
			var height_left := _road_height(at-side*2.5)
			var height_right := _road_height(at+side*2.5)
			peak_banking = maxf(peak_banking,absf(height_left-height_right)/5.0)
		check(other_grade<.45 and peak_banking<.27,
			"reported east ridge lanes have one passable grade and crossfall (%.1f%% / %.1f%%)"%[other_grade*100.0,peak_banking*100.0])
		var key: Vector2i = world._cell(center)
		world._ensure_chunk(key)
		world._set_collision(key,true)
		await physics_frame
		await physics_frame
		var space := world.get_world_3d().direct_space_state
		var hit := space.intersect_ray(PhysicsRayQueryParameters3D.create(world._world(center,180.0),world._world(center,90.0),1))
		check(not hit.is_empty() and hit.collider.name=="TerrainCollision" and absf(hit.position.y-_road_height(center))<.025,
			"east ridge render grade has matching collision at the actual crossing")
		check(await _ride(PackedVector2Array([start,finish]),0.0,157.0),"motorcycle crosses the repaired eastern ridge lane")

func _verify_meridian_split() -> void:
	var marks := [Vector2(-1.02,5355.43),Vector2(-.36,5360.39),Vector2(.30,5365.34),
		Vector2(-4.84,5365.72),Vector2(-3.84,5365.72)]
	for p: Vector2 in marks:
		var key: Vector2i = world._cell(p)
		world._ensure_chunk(key)
		world._set_collision(key,true)
	await physics_frame
	await physics_frame
	var heights := PackedFloat32Array()
	var space := world.get_world_3d().direct_space_state
	for p: Vector2 in marks:
		var hit := space.intersect_ray(PhysicsRayQueryParameters3D.create(world._world(p,135.0),world._world(p,65.0),1))
		check(not hit.is_empty() and hit.collider.name=="TerrainCollision","reported Meridian lane owns the physical ground at %s"%p)
		var surface: float = hit.position.y if not hit.is_empty() else INF
		heights.append(surface)
		check(world.road_supports_travel(world._world(p,surface)),"reported Meridian sample stays paved at %s"%p)
	var longitudinal := absf(heights[2]-heights[1])/5.0
	var banking := absf(heights[4]-heights[3])
	check(longitudinal<.12 and banking<.08,"smooth marked approach and crossfall (%.1f%% and %.1f%%)"%[longitudinal*100.0,banking*100.0])
	var center := PackedVector2Array([Vector2(0,5323),Vector2(0,5410)])
	check(await _ride(center,0.0,72.0),"motorcycle stays grounded following the reported center approach")

func _ride(points: PackedVector2Array,start_distance: float,length: float) -> bool:
	var chain := PackedFloat32Array([0.0])
	for i in range(1,points.size()):
		chain.append(chain[-1]+points[i-1].distance_to(points[i]))
	var start := _point(points,chain,start_distance)
	var heading := start.direction_to(_point(points,chain,start_distance+5.0))
	var h := _road_height(start)
	var player := Player.new()
	player.position = world._world(start,h+.075)
	player.rotation.y = atan2(-heading.x,heading.y)
	root.add_child(player)
	player.set_traversal_mode(&"motorcycle")
	world.update_view(player.global_position,false)
	for tick in 18:
		await physics_frame
	if not player.use_traversal():
		player.queue_free()
		await physics_frame
		return false
	player.velocity = -player.global_basis.z*Player.MOTORCYCLE_SPEED
	var focus: Vector2i = world._cell(start)
	Input.action_press(&"move_forward")
	var far_distance := start_distance
	var stalled := 0
	var grounded_frames := 0
	var count := 0
	for i in ceili(length*1.55):
		var p: Vector2 = world._map(player.global_position)
		var cell: Vector2i = world._cell(p)
		if cell!=focus or i%45==0:
			world.update_view(player.global_position,false)
			focus = cell
		var progress := start_distance
		var error := INF
		for n in points.size()-1:
			if chain[n+1]<far_distance-28.0 or chain[n]>far_distance+60.0:
				continue
			if points[n].distance_squared_to(points[n+1])<.00001:
				continue
			var near := Geometry2D.get_closest_point_to_segment(p,points[n],points[n+1])
			var distance := p.distance_squared_to(near)
			if distance<error:
				error = distance
				progress = chain[n]+points[n].distance_to(near)
		far_distance = maxf(progress,far_distance)
		if progress>=start_distance+length:
			break
		var target := _point(points,chain,minf(chain[-1],progress+12.5))
		var steer := p.direction_to(target)
		var yaw := atan2(-steer.x,steer.y)
		var input := clampf(wrapf(yaw-player.rotation.y,-PI,PI)*4.2,-1.0,1.0)
		Input.action_press(&"move_left",maxf(0.0,input))
		Input.action_press(&"move_right",maxf(0.0,-input))
		stalled += int(player.motorcycle_speed()<.62*Player.MOTORCYCLE_SPEED)
		grounded_frames += int(player.is_on_floor())
		count += 1
		await physics_frame
	Input.action_release(&"move_left")
	Input.action_release(&"move_right")
	Input.action_release(&"move_forward")
	print("Road route progress %.1f / %.1f m; %d stalled and %d grounded of %d frames; at %s" % [far_distance-start_distance,length,stalled,grounded_frames,count,world._map(player.global_position)])
	player.queue_free()
	await physics_frame
	return far_distance>=start_distance+length and stalled<maxi(5,ceilf(count*.12)) and grounded_frames>count*.67

func _point(path: PackedVector2Array, chain: PackedFloat32Array, position: float) -> Vector2:
	for i in path.size()-1:
		if position<=chain[i+1] and chain[i+1]-chain[i]>.001:
			return path[i].lerp(path[i+1],clampf((position-chain[i])/(chain[i+1]-chain[i]),0.0,1.0))
	return path[-1]

func _road_height(p: Vector2) -> float:
	var h: float = world._rendered_height(p)
	for id: int in world._tunnel_bins.get(world._cell(p),[]):
		var data: Dictionary = world._tunnels[id]
		var local := Tunnel.coordinates(data,p)
		if absf(local.y)<Road.HALF_WIDTH and local.x>-Tunnel.DECK_EXTENSION and local.x<float(data.length)+Tunnel.DECK_EXTENSION:
			h = maxf(h,Tunnel.deck(data,local.x))
	return h
