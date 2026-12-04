extends SceneTree
## Exact playtest fixtures; compare their streamed shape placements to the
## actual road, not the raw routes which can continue through unpaved areas.
const World := preload("res://scripts/open_world.gd")
const Road := preload("res://scripts/frontier_road.gd")
const Land := preload("res://scripts/frontier_landscape.gd")
const Legacy := preload("res://scripts/frontier_service_locations.gd")
const PUMPS := [
	[5,Vector2(601.2869,416.7837),Vector2(-.982399,.186795),9.0],
	[173,Vector2(-2470.158,8585.451),Vector2(.254606,.967045),6.3],
]
const SERVICE_ISLAND := [9,Vector2(-1421.146,801.3322),Vector2(-.982399,.186794)]
const AUBERGINE_STATION := [64,Vector2(-996.7285,5425.079),Vector2(-.899799,.436304)]
const CARGO_WRECK := [76,Vector2(2015.697,5709.724),Vector2(.854295,.519789)]
const GATES := [
	[11,Vector2(-1876.102,887.838),Vector2(-.982399,.186796)],
	[122,Vector2(1228.868,5772.571),Vector2(.853361,-.521321)],
	[182,Vector2(-1231.247,8774.530),Vector2(.991223,.132204)],
	[205,Vector2(-1140.874,7659.246),Vector2(.842500,-.538696)],
	[206,Vector2(-937.0682,7528.936),Vector2(.842500,-.538696)],
]
# Centers and tangents where the old fixture occupied the carriageway,
# measured against the built road spans (not against authored raw routes).
const RECOVERED_LANES := [
	[30,1,Vector2(2685.215, 1184.182),Vector2(0.968841, -0.247682)],
	[53,0,Vector2(1789.798, 4119.67),Vector2(-0.91029, 0.413971)],
	[63,1,Vector2(-771.8188, 5316.027),Vector2(-0.89981, 0.436282)],
	[88,1,Vector2(-30.6692, 2068.565),Vector2(0.915291, -0.402793)],
	[89,1,Vector2(194.8385, 1969.326),Vector2(0.915293, -0.402789)],
	[94,0,Vector2(-3040.505, 2323.434),Vector2(0.404116, -0.914708)],
	[95,3,Vector2(-2926.304, 2087.686),Vector2(0.479878, -0.877335)],
	[105,0,Vector2(-2919.404, 4845.917),Vector2(-0.444686, 0.895686)],
	[124,0,Vector2(1839.938, 5399.272),Vector2(0.853372, -0.521302)],
	[125,1,Vector2(2042.732, 5275.387),Vector2(0.853363, -0.521317)],
	[126,3,Vector2(3080.45, 4684.512),Vector2(-0.498995, 0.866605)],
	[128,3,Vector2(3481.872, 4451.234),Vector2(0.871907, -0.489672)],
	[129,0,Vector2(3691.315, 4333.612),Vector2(0.871903, -0.489679)],
	[133,3,Vector2(3240.992, 4368.392),Vector2(-0.37802, 0.925797)],
	[188,1,Vector2(-2028.419, 6751.898),Vector2(-0.585424, 0.810727)],
]
const RECOVERED_JUNCTIONS := [[0,1],[31,1],[72,0],[81,1]]
var failures := 0

func _initialize() -> void:
	call_deferred(&"_run")

func check(ok: bool,label: String) -> void:
	if not ok:
		failures += 1
		printerr("FRONTIER ROADSIDE FAIL: ",label)

func _run() -> void:
	var world := World.new()
	root.add_child(world)
	check(world._route_feature_positions.size()==Legacy.ROWS.size(),"legacy encounter IDs were retained")
	var moved := [5,9,11,64,76,122,173,182,205,206]
	for fixture: Array in RECOVERED_LANES:
		moved.append(fixture[0])
	for fixture: Array in RECOVERED_JUNCTIONS:
		moved.append(fixture[0])
	for id in Legacy.ROWS.size():
		if id not in moved:
			var original: Array = Legacy.ROWS[id]
			check(world._route_feature_positions[id].is_equal_approx(Vector2(original[0],original[1])),
				"unrelated fixture %d stayed in place"%id)
	for pump: Array in PUMPS:
		await _check_pump(world,pump)
	await _check_roadside_structure(world,SERVICE_ISLAND,3,"service island",16)
	await _check_roadside_structure(world,AUBERGINE_STATION,3,"Aubergine Shelf field station",16)
	await _check_roadside_structure(world,CARGO_WRECK,1,"cargo wreck",22)
	for gate: Array in GATES:
		await _check_gate(world,gate)
	_check_wind_relay_art(world)
	for fixture: Array in RECOVERED_LANES:
		await _check_recovered_lane(world,fixture)
	for fixture: Array in RECOVERED_JUNCTIONS:
		await _check_recovered_junction(world,fixture)
	if failures==0:
		print("CRACKSHOT FRONTIER ROADSIDE PASS: two marked bollard groups, three roadside structures, five relay spans, 15 carriageways and four junctions clear")
	quit(int(failures>0))

func _check_wind_relay_art(world: World) -> void:
	var id := Land.WEST_WIND_RELAY_ID
	var indexed: Vector2 = world._route_feature_positions[id]
	var row := _fixture(world,id)
	var at := world._world(indexed,world._rendered_height(indexed))
	var terrain := func(p: Vector3) -> float:
		return world._rendered_height(world._map(p))
	var relay := Land.new()
	var plain := Land.new()
	relay.build_feature(at,row[1],row[2],id,terrain)
	plain.build_feature(at,row[1],row[2],id+3,terrain)
	check(row[2]==0 and not world._in_tunnel(indexed,38.0),"wind relay belongs to the open western road fixture")
	check(relay.solids==plain.solids,"wind telemetry housings preserve every collider transform")
	var travel := Vector3(row[1].x,0,-row[1].y)
	var lateral := travel.cross(Vector3.UP)
	var additions := 0
	for batch in relay.groups.size():
		for piece: Transform3D in relay.groups[batch]:
			if piece in plain.groups[batch]:
				continue
			additions+=1
			var basis := piece.basis
			var radius := (absf(lateral.dot(basis.x))+absf(lateral.dot(basis.y))+absf(lateral.dot(basis.z)))*.5
			check(absf(lateral.dot(piece.origin-at))-radius>Road.HALF_WIDTH+2.0,
				"wind sail keeps its whole visible envelope past the shoulder")
	check(additions==11,"one named crossing adds eleven boxes to its existing batches")


func _check_pump(world: World,pump: Array) -> void:
	var id: int = pump[0]
	var pos: Vector2 = pump[1]
	var dir: Vector2 = pump[2]
	var offset: float = pump[3]
	var indexed: Vector2 = world._route_feature_positions[id]
	world.update_view(world._world(indexed,world._rendered_height(indexed)),false)
	await physics_frame
	var origin := world._origin(world._cell(indexed))
	var row := _fixture(world,id)
	var tile: Node3D = world.chunks.get(world._cell(indexed))
	var glow := tile.get_node_or_null("CorridorInfrastructure1") as MultiMeshInstance3D
	check(row[2]==2 and glow!=null and glow.multimesh.instance_count>=4,"recorded pump %d and its bollards stream"%id)
	# The headless renderer cannot read GPU MultiMesh transforms. Run the
	# same geometry builder with the actual indexed pose to inspect CPU data.
	var land := Land.new()
	land.build_feature(Vector3(indexed.x-origin.x,world._rendered_height(indexed),origin.y-indexed.y),row[1],row[2],row[3],
		func(p: Vector3) -> float: return world._rendered_height(origin+Vector2(p.x,-p.z)),
		world._roadside_marker_shoulder(id))
	var lamps := 0
	for pose: Transform3D in land.groups[1]:
		if absf(pose.basis.y.length()-.12)>.001:
			continue
		lamps += 1
		var map_at := origin+Vector2(pose.origin.x,-pose.origin.z)
		check(absf(absf((map_at-pos).cross(dir))-offset)<.09,"bollard %d follows the actual %.1f m shoulder"%[lamps,offset])
		check(absf(pose.origin.y-world._rendered_height(map_at)-.64)<.01,"bollard %d matches local terrain"%lamps)
	check(lamps==4,"pump %d still has four shoulder bollards"%id)

func _check_roadside_structure(world: World,fixture: Array,kind: int,label: String,extent: int) -> void:
	var id: int = fixture[0]
	var center: Vector2 = fixture[1]
	var heading: Vector2 = fixture[2]
	var indexed: Vector2 = world._route_feature_positions[id]
	world.update_view(world._world(indexed,world._rendered_height(indexed)),false)
	await physics_frame
	await physics_frame
	var tile: Node3D = world.chunks[world._cell(indexed)]
	var body := tile.get_node_or_null("CorridorInfrastructureCollision") as StaticBody3D
	check(_fixture(world,id)[2]==kind and is_instance_valid(body) and body.get_child_count()>=6,
		"the marked %s retains its structure and physical colliders"%label)
	var across := Vector2(heading.y,-heading.x)
	var blocked := 0
	for station in range(-extent,extent+1):
		for offset: float in [-Road.HALF_WIDTH,-2.7,0.0,2.7,Road.HALF_WIDTH]:
			var point := center+heading*station+across*offset
			var ground := world._rendered_height(point)
			var query := PhysicsRayQueryParameters3D.create(world._world(point,ground+4.0),world._world(point,ground+.15),1)
			blocked += int(not world.get_world_3d().direct_space_state.intersect_ray(query).is_empty())
	check(blocked==0,"the %s clears the entire marked roadway (%d blocked rays)"%[label,blocked])

func _check_gate(world: World,gate: Array) -> void:
	var id := int(gate[0])
	var center: Vector2 = gate[1]
	var heading: Vector2 = gate[2]
	var indexed: Vector2 = world._route_feature_positions[id]
	var row := _fixture(world,id)
	world.update_view(world._world(indexed,world._rendered_height(indexed)),false)
	await physics_frame
	await physics_frame
	var tile: Node3D = world.chunks[world._cell(indexed)]
	var body := tile.get_node_or_null("CorridorInfrastructureCollision") as StaticBody3D
	check(row[2]==0 and is_instance_valid(body),"relay %d exists with real colliders"%id)
	if not is_instance_valid(body):
		return
	var posts: Array[float] = []
	for child: Node in body.get_children():
		var collider := child as CollisionShape3D
		var box := collider.shape as BoxShape3D
		if absf(box.size.x-1.45)>.001 or absf(box.size.z-1.45)>.001:
			continue
		var pole := world._map(collider.global_position)
		if pole.distance_to(center)<30.0:
			posts.append((pole-center).cross(heading))
	posts.sort()
	check(posts.size()==2 and absf(posts[0]+12.0)<.09 and absf(posts[1]-12.0)<.09,
		"relay %d has two physical support posts on opposite shoulders: %s"%[id,posts])
	var normal := Vector2(heading.y,-heading.x)
	for offset: float in [-Road.HALF_WIDTH,-2.7,0.0,2.7,Road.HALF_WIDTH]:
		var point := center+normal*offset
		var ground := world._rendered_height(point)
		var query := PhysicsRayQueryParameters3D.create(world._world(point,ground+4.0),world._world(point,ground+.15),1)
		check(world.get_world_3d().direct_space_state.intersect_ray(query).is_empty(),
			"relay %d leaves the live carriageway clear at offset %.2f m"%[id,offset])

func _check_recovered_lane(world: World,fixture: Array) -> void:
	var id: int = fixture[0]
	var kind: int = fixture[1]
	var center: Vector2 = fixture[2]
	var heading: Vector2 = fixture[3]
	var base: Vector2 = world._route_feature_positions[id]
	var key := world._cell(base)
	world.update_view(world._world(base,world._rendered_height(base)),false)
	await physics_frame
	await physics_frame
	var tile: Node3D = world.chunks[key]
	var body := tile.get_node_or_null("CorridorInfrastructureCollision") as StaticBody3D
	check(_fixture(world,id)[2]==kind and is_instance_valid(body)
		and body.get_child_count()>=(13 if kind==1 else 8),
		"fixture %d retains its original roadside collision pieces"%id)
	check(world.road_supports_travel(world._world(center,world._rendered_height(center))),"fixture %d retained its paved centerline"%id)
	var hits := 0
	for station in range(-14,15):
		for lateral: float in [-Road.HALF_WIDTH,-4.0,-3.0,-1.5,0.0,1.5,3.0,4.0,Road.HALF_WIDTH]:
			var p := center+heading*station+heading.orthogonal()*lateral
			var y := world._rendered_height(p)
			var query := PhysicsRayQueryParameters3D.create(world._world(p,y+3.3),world._world(p,y+.21),1)
			var contact := world.get_world_3d().direct_space_state.intersect_ray(query)
			hits += int(not contact.is_empty() and contact.collider==body)
	check(hits==0,"fixture %d clears 261 sampled lane positions (%d collisions)"%[id,hits])

func _check_recovered_junction(world: World,fixture: Array) -> void:
	var id: int = fixture[0]
	var kind: int = fixture[1]
	var original := Vector2(Legacy.ROWS[id][0],Legacy.ROWS[id][1])
	var base: Vector2 = world._route_feature_positions[id]
	var old_cell := world._cell(original)
	var key := world._cell(base)
	world.update_view(world._world(base,world._rendered_height(base)),false)
	await physics_frame
	await physics_frame
	var tile: Node3D = world.chunks[key]
	var body := tile.get_node_or_null("CorridorInfrastructureCollision") as StaticBody3D
	check(_fixture(world,id)[2]==kind and is_instance_valid(body)
		and body.get_child_count()==(13 if kind==1 else 8),
		"junction fixture %d retains all original solid pieces"%id)
	check(original.distance_to(base)<40.0 and world.road_supports_travel(world._world(base,world._rendered_height(base))),
		"junction fixture %d stays at a nearby real road"%id)
	# Check overlapping road strips, not merely the nearest straight line;
	# a good-looking placement on one shoulder can obstruct another leg.
	var seen := {}
	var headings := {}
	var hits := 0
	for x in range(-1,2):
		for y in range(-1,2):
			for line: Array in world._roads.get(old_cell+Vector2i(x,y),[]):
				var a: Vector2 = line[0]
				var b: Vector2 = line[1]
				var length := a.distance_to(b)
				if length<.01 or original.distance_to(Geometry2D.get_closest_point_to_segment(original,a,b))>70.0:
					continue
				var axis := a.direction_to(b)
				var cross := axis.orthogonal()
				for j in ceili(length):
					var center := a.lerp(b,float(j)/length)
					if original.distance_squared_to(center)>64.0*64.0:
						continue
					headings[roundi(absf(axis.x)*20.0)] = true
					for side: float in [-Road.HALF_WIDTH,-4.0,-3.0,-1.5,0.0,1.5,3.0,4.0,Road.HALF_WIDTH]:
						var p := center+cross*side
						var sample := Vector2i((p*20.0).round())
						if seen.has(sample):
							continue
						seen[sample] = true
						var h := world._rendered_height(p)
						var q := PhysicsRayQueryParameters3D.create(world._world(p,h+3.3),world._world(p,h+.21),1)
						var contact := world.get_world_3d().direct_space_state.intersect_ray(q)
						hits += int(not contact.is_empty() and contact.collider==body)
	check(headings.size()>=2 and seen.size()>=1900 and hits==0,
		"junction fixture %d clears the mapped approaches (%d samples, %d hits)"%[id,seen.size(),hits])

func _fixture(world: World,id: int) -> Array:
	for row: Array in world._route_feature_bins[world._cell(world._route_feature_positions[id])]:
		if row[3]==id:
			return row
	return [Vector2.ZERO,Vector2.RIGHT,-1,-1]
