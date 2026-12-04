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
	for id in Legacy.ROWS.size():
		if id not in [5,9,11,64,76,122,173,182,205,206]:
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
	if failures==0:
		print("CRACKSHOT FRONTIER ROADSIDE PASS: two marked bollard groups, three roadside structures, and five physical relay spans clear")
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

func _fixture(world: World,id: int) -> Array:
	for row: Array in world._route_feature_bins[world._cell(world._route_feature_positions[id])]:
		if row[3]==id:
			return row
	return [Vector2.ZERO,Vector2.RIGHT,-1,-1]
