extends SceneTree
## Exact playtest fixtures; compare their streamed shape placements to the
## actual road, not the raw routes which can continue through unpaved areas.
const World := preload("res://scripts/open_world.gd")
const Road := preload("res://scripts/frontier_road.gd")
const Land := preload("res://scripts/frontier_landscape.gd")
const Legacy := preload("res://scripts/frontier_service_locations.gd")
const SignFit := preload("res://scripts/physical_sign_fit.gd")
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
const RECOVERED_SHOULDERS := [
	[2,0,Vector2(-2773.619, 1112.625),Vector2(-0.999953, -0.009693)],
	[13,1,Vector2(-2318.634, 971.9816),Vector2(-0.9824, 0.18679)],
	[18,0,Vector2(-2108.119, 1989.148),Vector2(-0.751502, 0.659731)],
	[51,2,Vector2(2831.374, 3681.458),Vector2(0.854927, -0.518748)],
	[54,2,Vector2(1562.082, 4216.161),Vector2(-0.932079, 0.362256)],
	[55,0,Vector2(1324.187, 4308.621),Vector2(-0.932079, 0.362256)],
	[60,3,Vector2(130.3734, 4799.148),Vector2(-0.845804, 0.533494)],
	[79,0,Vector2(2632.609, 6085.061),Vector2(0.854308, 0.519767)],
	[80,2,Vector2(2837.935, 6209.983),Vector2(0.854312, 0.51976)],
	[90,1,Vector2(423.054, 1868.896),Vector2(0.915291, -0.402793)],
	[108,0,Vector2(-3222.075, 5455.561),Vector2(-0.444674, 0.895693)],
	[114,3,Vector2(2618.443, 1975.797),Vector2(-0.879149, 0.476546)],
	[117,2,Vector2(1304.403, 3902.504),Vector2(-0.540204, 0.841534)],
	[127,3,Vector2(3275.917, 4566.897),Vector2(0.87192, -0.489649)],
	[130,0,Vector2(3897.27, 4217.948),Vector2(0.87192, -0.489649)],
	[137,3,Vector2(2898.105, 5184.132),Vector2(0.20508, 0.978745)],
	[154,0,Vector2(2746.198, 6364.179),Vector2(-0.999924, 0.012354)],
	[158,1,Vector2(1644.071, 6345.875),Vector2(-0.997586, -0.069443)],
	[179,1,Vector2(-4216.112, 9267.17),Vector2(-0.999691, 0.024856)],
	[180,3,Vector2(-2304.55, 8706.788),Vector2(0.998747, 0.050038)],
	[186,3,Vector2(-1741.566, 6354.643),Vector2(-0.585415, 0.810734)],
	[189,1,Vector2(-2169.22, 6946.892),Vector2(-0.585419, 0.810731)],
	[196,1,Vector2(-3045.218, 7586.127),Vector2(0.440298, -0.897852)],
	[201,2,Vector2(-1962.637, 8184.667),Vector2(0.842512, -0.538677)],
	[220,3,Vector2(-1164.88, 2488.717),Vector2(-0.862531, 0.506004)],
]
const RECOVERED_PAVEMENT_EDGES := [
	[20,2,Vector2(-2460.053, 2298.11),Vector2(-0.751499, 0.659734)],
	[56,2,Vector2(1078.064, 4404.279),Vector2(-0.932068, 0.362282)],
	[77,3,Vector2(2217.78, 5832.674),Vector2(0.854308, 0.519767)],
	[96,1,Vector2(-2805.729, 1867.24),Vector2(0.479863, -0.877343)],
	[97,3,Vector2(-2677.043, 1631.966),Vector2(0.479875, -0.877337)],
	[132,3,Vector2(3328.03, 4155.228),Vector2(-0.37802, 0.925797)],
	[163,0,Vector2(-4244.642, 5846.947),Vector2(-0.908534, 0.417811)],
	[183,3,Vector2(-962.6945, 8810.349),Vector2(0.991222, 0.132205)],
	[229,0,Vector2(1835.491, 2007.81),Vector2(0.792341, -0.610078)],
]
const RECOVERED_JUNCTIONS := [[0,1],[31,1],[70,2],[72,0],[81,1],[221,3]]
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
	# Exercise the same production plaque builder with every authored POI.
	for poi in World.POIS:
		var board := Node3D.new()
		world.add_child(board)
		world._building=board
		world._direction_plaque(board,str(poi[0]),99.9)
		# Flush the real visual batches while their fixture root is alive.
		world._flush_structure(board)
		check(world._building==null and not board.has_node("SettlementCollision"),"sign plaque does not create a new solid collider")
		var captions := board.find_children("DirectionCaption*","Label3D",false,false)
		check(captions.size()==2,"direction plaque has both readable faces")
		for sign: Label3D in captions:
			var size := SignFit.dimensions(sign)
			check(size.x<=2.481 and size.y<=.491 and sign.text.contains(str(poi[0]).to_upper()) and sign.text.contains("99.9 MI"),"complete destination fits its physical plaque")
			check(sign.billboard==BaseMaterial3D.BILLBOARD_DISABLED,"caption remains fixed to its sign face")
			check(not sign.double_sided and not sign.no_depth_test,"opposing captions cannot render backwards or through their plaque")
		board.free()
	check(world._structure_groups.is_empty() and world._structure_bits.is_empty(),"plaque fixtures leave no pending structure geometry")
	var moved := [5,9,11,64,76,122,173,182,205,206]
	for fixture: Array in RECOVERED_LANES + RECOVERED_SHOULDERS + RECOVERED_PAVEMENT_EDGES:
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
	_check_cargo_marker_mounts()
	_check_fixture_road_envelopes(world)
	await _check_elevated_light_housings(world)
	await _check_bollard_road_edge(world)
	for fixture: Array in RECOVERED_LANES + RECOVERED_SHOULDERS + RECOVERED_PAVEMENT_EDGES:
		await _check_recovered_lane(world,fixture)
	for fixture: Array in RECOVERED_JUNCTIONS:
		await _check_recovered_junction(world,fixture)
	if failures==0:
		print("CRACKSHOT FRONTIER ROADSIDE PASS: two marked bollard groups, three roadside structures, five relay spans, 15 carriageways, six junctions and 34 shoulders clear")
	quit(int(failures>0))

func _check_elevated_light_housings(world: World) -> void:
	# Sample actual streamed shapes, not only the source flags. Both
	# elevations retain the authored box footprint and physical contact.
	var checked_heads:=0
	for fixture: Array in [GATES[0],GATES[1],GATES[2],GATES[3],GATES[4],SERVICE_ISLAND,AUBERGINE_STATION]:
		var id:int=fixture[0]
		var at:Vector2=world._route_feature_positions[id]
		var data:=_fixture(world,id)
		var expected_size:=Vector3(.6,1.15,.6) if data[2]==0 else Vector3(3.1,.68,1.0)
		world.update_view(world._world(at,world._rendered_height(at)),false)
		await physics_frame
		await physics_frame
		var tile:Node3D=world.chunks[world._cell(at)]
		var body:=tile.get_node_or_null("CorridorInfrastructureCollision") as StaticBody3D
		check(is_instance_valid(body),"elevated light fixture has streamed collision")
		if not is_instance_valid(body):
			continue
		var heads:=0
		for collider:Node in body.get_children():
			if not collider is CollisionShape3D or not collider.shape is BoxShape3D:
				continue
			if not collider.shape.size.is_equal_approx(expected_size):
				continue
			heads+=1
			var top:Vector3=collider.global_position+Vector3.UP*expected_size.y*.5
			var hit:=world.get_world_3d().direct_space_state.intersect_ray(PhysicsRayQueryParameters3D.create(top+Vector3.UP*.20,top-Vector3.UP*.12,1))
			check(not hit.is_empty() and hit.collider==body and absf(hit.position.y-top.y)<.01,"elevated lamp head has a matching physical top")
		check(heads==(2 if data[2]==0 else 1),"all large heads at fixture %d have collision"%id)
		checked_heads+=heads
	check(checked_heads==12,"twelve elevated light housings retain physical tops across seven streamed fixtures")
	print("FRONTIER ELEVATED LIGHTS: ",checked_heads," matched heads")

func _check_cargo_marker_mounts() -> void:
	for direction:Vector2 in [Vector2.RIGHT,Vector2(.6,.8),Vector2(-.8,.6)]:
		var landscape:=Land.new()
		var origin:=Vector3(10,5,-20)
		landscape.build_feature(origin,direction,1,76,func(_p:Vector3) -> float: return 5.0)
		var lamps:=0
		for lamp:Transform3D in landscape.groups[1]:
			if not lamp.basis.get_scale().is_equal_approx(Vector3(.23,.24,.58)):
				continue
			lamps+=1
			var matched:=false
			for piece:Array in landscape.solids:
				if not (piece[2] as Vector3).is_equal_approx(Vector3(8.4,1.55,.3)):
					continue
				var wall_basis:Basis=piece[0]
				var local:Vector3=wall_basis.inverse()*(lamp.origin-(piece[1] as Vector3))
				if local.is_equal_approx(Vector3(3.9,.16,0)) and lamp.basis.orthonormalized().is_equal_approx(wall_basis):
					matched=true
			check(matched,"each tilted cargo marker remains seated on its own solid side panel")
		check(lamps==3,"all three carriage marker lamps retain their original count")
		var roofs:=0
		for roof:Array in landscape.solids:
			if not (roof[2] as Vector3).is_equal_approx(Vector3(8.4,.425,3.82)):
				continue
			roofs+=1
			var roof_basis:Basis=roof[0]
			var roof_center:Vector3=roof[1]
			var supports:=0
			for wall:Array in landscape.solids:
				if not (wall[2] as Vector3).is_equal_approx(Vector3(8.4,1.55,.3)):
					continue
				var local:Vector3=roof_basis.inverse()*((wall[1] as Vector3)-roof_center)
				if absf(local.x)<.001 and absf(absf(local.z)-1.75)<.001 and (wall[0] as Basis).is_equal_approx(roof_basis):
					supports+=1
					check(absf(local.y+.775+.2125)<.001,"cargo roof underside meets the solid wall top")
			check(supports==2 and absf(roof_center.y+.2125-8.16)<.001,"roof spans both walls without raising the silhouette")
		check(roofs==2,"middle cargo bay remains open to the sky")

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
		and body.get_child_count()>=[8,13,14,8][kind],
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

func _check_bollard_road_edge(world: World) -> void:
	const FIXTURE_ID := 58
	var at: Vector2 = world._route_feature_positions[FIXTURE_ID]
	var cell := world._cell(at)
	world.update_view(world._world(at,world._rendered_height(at)),false)
	await physics_frame
	await physics_frame
	var holder: Node3D = world.chunks[cell]
	var solid := holder.get_node_or_null("CorridorInfrastructureCollision") as StaticBody3D
	check(is_instance_valid(solid),"old road-edge fixture still streams real collision")
	if not is_instance_valid(solid):
		return
	var state := world.get_world_3d().direct_space_state
	var retained := 0
	for child: Node in solid.get_children():
		if child is not CollisionShape3D or child.shape is not BoxShape3D:
			continue
		if not child.shape.size.is_equal_approx(Vector3(.18,.68,.20)):
			continue
		var center: Vector3 = child.global_position
		var probe := PhysicsRayQueryParameters3D.create(center+Vector3.UP*.48,center+Vector3.UP*.12,1)
		retained += int(state.intersect_ray(probe).get("collider")==solid)
	check(retained>=4,"shifted bollard housings remain physically solid")
	var old_edge := Vector2(592.5975,4588.668)
	var bed: Vector3 = world._world(old_edge,world._rendered_height(old_edge))
	var old_probe := PhysicsRayQueryParameters3D.create(bed+Vector3.UP*.85,bed+Vector3.UP*.21,1)
	check(state.intersect_ray(old_probe).get("collider")!=solid,"actual previous paved overlap is clear")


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
	# Baseline includes four fitted marker housings, but excludes the
	# worksite caption pole deliberately removed in Field Test 633.
	var solid_housings := 0
	var caption_poles := 0
	if is_instance_valid(body):
		for collision: Node in body.get_children():
			if collision is CollisionShape3D and collision.shape is BoxShape3D:
				var bounds: Vector3 = collision.shape.size
				solid_housings+=int(bounds.is_equal_approx(Vector3(.18,.68,.20)))
				caption_poles+=int(bounds.is_equal_approx(Vector3(.14,1.85,.18)))
	var actual_solids := body.get_child_count() if is_instance_valid(body) else 0
	var expected_worksite_solids: int = [9,12,13,8][kind]
	check(_fixture(world,id)[2]==kind and is_instance_valid(body)
		and actual_solids==expected_worksite_solids+4 and solid_housings==4 and caption_poles==0,
		"junction fixture %d preserves %d worksite solids and four housings without caption poles (got %d total, %d housings, %d poles)"
			%[id,expected_worksite_solids,actual_solids,solid_housings,caption_poles])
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

# Broad, renderer-independent guard for future road grading changes.
# The targeted tests above also confirm real streamed collision bodies.
func _check_fixture_road_envelopes(world: World) -> void:
	var fixtures := 0
	var sampled := 0
	var faults: Array[int] = []
	for id in world._route_feature_positions.size():
		var at: Vector2 = world._route_feature_positions[id]
		if world._in_tunnel(at,38.0):
			continue
		fixtures += 1
		var cell := world._cell(at)
		var origin := world._origin(cell)
		var tile_origin := world._world(origin,0.0)
		var data := _fixture(world,id)
		var land := Land.new()
		var local := world._world(at,world._rendered_height(at))-tile_origin
		var heading: Vector2 = data[1]
		land.build_feature(local,heading,data[2],id,
			func(p: Vector3) -> float: return world._rendered_height(origin+Vector2(p.x,-p.z)),
			world._roadside_marker_shoulder(id))
		# Include the sign's little solid post, built beside the main feature.
		var sign := Vector2(local.x,-local.z)+heading.orthogonal()*6.7
		land.part(Vector3(sign.x,world._rendered_height(origin+sign)+.92,-sign.y),
			Vector3(.14,1.85,.18),0,Land.SLATE,true)
		var boxes: Array[Array] = []
		for solid: Array in land.solids:
			var shape: Vector3 = solid[2]
			var marker: Vector3 = solid[1]
			boxes.append([Basis(solid[0]).inverse(),marker,shape*.5,
				origin+Vector2(marker.x,-marker.z),shape.length_squared()*.25])
		var points := {}
		var blocked := false
		for x in range(-1,2):
			for y in range(-1,2):
				for road: Array in world._roads.get(cell+Vector2i(x,y),[]):
					var a: Vector2 = road[0]
					var b: Vector2 = road[1]
					var length := a.distance_to(b)
					if length<.01 or at.distance_to(Geometry2D.get_closest_point_to_segment(at,a,b))>53.0:
						continue
					var across := a.direction_to(b).orthogonal()
					for station in ceili(length):
						var center := a.lerp(b,float(station)/length)
						if center.distance_squared_to(at)>43.0*43.0:
							continue
						for side: float in [-Road.HALF_WIDTH,-4.0,-3.0,-1.5,0.0,1.5,3.0,4.0,Road.HALF_WIDTH]:
							var q := center+across*side
							var key := Vector2i((q*20.0).round())
							if points.has(key):
								continue
							points[key] = true
							sampled += 1
							# Evaluate pavement height only near a solid.
							var checked_height := false
							var ground := Vector3.ZERO
							for box: Array in boxes:
								if q.distance_squared_to(box[3])>float(box[4]):
									continue
								if not checked_height:
									ground = world._world(q,world._rendered_height(q))-tile_origin
									checked_height = true
								if _box_intersects_clearance(box,ground):
									blocked = true
									break
		if blocked:
			faults.append(id)
	check(fixtures>=250 and sampled>=155000,"whole-Basin survey sampled existing roadside features on real pavement")
	check(faults.is_empty(),"legacy fixture boxes clear the paved road envelope; obstructing IDs: %s"%[faults])

func _box_intersects_clearance(box: Array,ground: Vector3) -> bool:
	var inv: Basis = box[0]
	var start := inv*(ground-Vector3(box[1]))
	var ray := inv*Vector3.UP
	var half: Vector3 = box[2]
	var lo := .21
	var hi := 3.3
	for axis in 3:
		if absf(ray[axis])<.00001:
			if absf(start[axis])>half[axis]:
				return false
		else:
			var near := (-half[axis]-start[axis])/ray[axis]
			var far := (half[axis]-start[axis])/ray[axis]
			lo = maxf(lo,minf(near,far))
			hi = minf(hi,maxf(near,far))
			if lo>hi:
				return false
	return true

func _fixture(world: World,id: int) -> Array:
	for row: Array in world._route_feature_bins[world._cell(world._route_feature_positions[id])]:
		if row[3]==id:
			return row
	return [Vector2.ZERO,Vector2.RIGHT,-1,-1]
