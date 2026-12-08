extends SceneTree

const World := preload("res://scripts/open_world.gd")
const AtlasRoute := preload("res://scripts/atlas_route.gd")
const Player := preload("res://scripts/player.gd")
const LEGACY_STARTER_ROAD := Vector2i(World.HUB_SITE,World.GHOSTLIGHT_SITE)
const Tower := preload("res://scripts/waypoint_towers.gd")
var failures := 0

func _initialize() -> void:
	call_deferred("_run")

func check(ok: bool, label: String) -> void:
	if not ok:
		failures += 1
		printerr("GHOSTLIGHT SOUTH LINK FAIL: ",label)

func _meters(route: Array[PackedVector2Array]) -> float:
	var total := 0.0
	for span: PackedVector2Array in route:
		for i in range(1,span.size()):
			total+=span[i-1].distance_to(span[i])
	return total

func _run() -> void:
	var world := World.new()
	world.expansion_mode = 1
	root.add_child(world)
	var start := World.HUB_MAP+World.HUB_ROAD_OUTLET
	var gate := world.route_endpoint(World.GHOSTLIGHT_SITE,start)
	var network := world.road_network_inputs()
	var route := AtlasRoute.suggest(network.roads,start,World.GHOSTLIGHT_SITE,network.count)
	check(not route.is_empty() and _meters(route)>1450.0 and _meters(route)<1700.0,"new Atlas course reaches the closer fort by roughly 1.6 km of road")
	if route.is_empty():
		quit(1)
		return
	check(route[-1][-1].distance_to(gate)<.05,"Atlas route ends at the live south gate, not the old relay")
	var spine: PackedVector2Array = world._road_courseways[LEGACY_STARTER_ROAD]
	var tee := Vector2(0.0,5956.005)
	var throat := gate+Vector2(0.0,-184.0)
	var towers := Tower.new()
	towers.setup(world)
	var relay: Dictionary=towers._items[&"basin_relay_16"]
	check(Vector2(relay.map).distance_to(Vector2(0.,6646.4945))<.015 and absf(float(relay.ground)-11.8529)<.025,
		"original relay and its checkpoint floor did not move")
	towers.free()
	var old := world._world(World.GHOSTLIGHT_PREVIOUS_WINDOWS_CENTER,70.0)
	var migrated := world.relocate_previous_ghostlight_checkpoint(old)
	check(world._map(migrated).distance_to(gate+Vector2(0,-15))<.02
		and absf(migrated.y-world._rendered_height(world._map(migrated))-.08)<.01,
		"modern retired Ghostlight save recovers on the real new approach")
	var nearby_other := world._world(World.GHOSTLIGHT_PREVIOUS_WINDOWS_CENTER+Vector2(350.,0.),70.0)
	check(world.relocate_previous_ghostlight_checkpoint(nearby_other)==nearby_other,
		"unrelated world positions are not remapped")
	var endpoint := INF
	for i in range(1,spine.size()):
		endpoint=minf(endpoint,tee.distance_to(Geometry2D.get_closest_point_to_segment(tee,spine[i-1],spine[i])))
	check(endpoint<.01,"existing physical legacy road still runs through the tee")
	var route_points := PackedVector2Array()
	for i in range(1,route.size()):
		for p: Vector2 in route[i]:
			if route_points.is_empty() or p.distance_to(route_points[-1])>.035:
				route_points.append(p)
	check(route_points.size()>20 and route_points[0].distance_to(tee)<.02
		and route_points.has(throat),"follow published curve and surveyed throat, not a straight shortcut")
	var seen: Dictionary = {}
	for i in range(1,route_points.size()):
		var a := route_points[i-1]
		var b := route_points[i]
		var count := ceili(a.distance_to(b)/8.0)
		for j in range(count+1):
			var point := a.lerp(b,float(j)/count)
			var cell := world._cell(point)
			if not seen.has(cell):
				world._ensure_chunk(cell)
				world._set_collision(cell,true)
				seen[cell]=true
	await process_frame
	await physics_frame
	var pierced := 0
	var dry := 0
	var count := 0
	var max_grade := 0.0
	for i in range(1,route_points.size()):
		var a := route_points[i-1]
		var b := route_points[i]
		var n := ceili(a.distance_to(b)/4.0)
		var side := a.direction_to(b).orthogonal()
		for offset in [-2.1,0.0,2.1]:
			var prior := Vector3.ZERO
			for j in range(n+1):
				var point := a.lerp(b,float(j)/n)+side*float(offset)
				var feet := world._world(point,world._rendered_height(point))
				var space := world.get_world_3d().direct_space_state
				var hit := space.intersect_ray(PhysicsRayQueryParameters3D.create(feet+Vector3.UP*.7,feet-Vector3.UP*.7,1))
				if not hit.is_empty():
					var ground: Vector3 = hit.position
					# A rough invisible or mismatched shoulder isn't usable.
					pierced+=int(String(hit.collider.name)=="TerrainCollision" and absf(feet.y-ground.y)<.03 and world.road_supports_travel(ground))
					if j>0 and not prior.is_zero_approx():
						max_grade=maxf(max_grade,absf(ground.y-prior.y)/Vector2(ground.x-prior.x,ground.z-prior.z).length())
					prior=ground
				else:
					prior=Vector3.ZERO
				dry+=int(feet.y>World.WATER_LEVEL+.65 and not world._in_tunnel(point,9.0))
				count+=1
	check(pierced==count and count>=210,"all three tracks have actual graded terrain and road support")
	check(dry==count and max_grade<.21,"sampled driving corridor is entirely dry, clear, and smoothly graded")
	print("GHOSTLIGHT SOUTH LINK Atlas=%.2f m, supported=%d/%d, dry=%d/%d, maximum resolved grade=%.3f" % [
		_meters(route),pierced,count,dry,count,max_grade])
	var forward := route_points
	var back := forward.duplicate()
	back.reverse()
	check(await _ride(world,forward),"an actual bike takes the whole new road to the south gate")
	check(await _ride(world,back),"the same road is rideable back out without sticking or leaving pavement")
	if failures==0:
		print("CRACKSHOT GHOSTLIGHT SOUTH LINK PASS")
	quit(0 if failures==0 else 1)

func _point(path: PackedVector2Array, station: float)->Vector2:
	for i in range(1,path.size()):
		var length := path[i-1].distance_to(path[i])
		if station<=length:
			return path[i-1].lerp(path[i],station/length)
		station-=length
	return path[-1]

func _job(path: PackedVector2Array, point: Vector2)->Vector2:
	var distance := INF
	var progress := 0.0
	var previous := 0.0
	for i in range(1,path.size()):
		var projection:=Geometry2D.get_closest_point_to_segment(point,path[i-1],path[i])
		var error:=point.distance_to(projection)
		if error<distance:
			distance=error
			progress=previous+path[i-1].distance_to(projection)
		previous+=path[i-1].distance_to(path[i])
	return Vector2(progress,distance)

func _ride(world: Node3D, path: PackedVector2Array)->bool:
	for action: StringName in [&"move_left",&"move_right",&"move_forward",&"move_back",&"sprint",&"crouch",&"jump",&"dash"]:
		if not InputMap.has_action(action):
			InputMap.add_action(action)
	var total := _meters([path])
	var p := _point(path,6.0)
	var facing := p.direction_to(_point(path,10.0))
	var player := Player.new()
	player.position=world._world(p,world._rendered_height(p)+.10)
	player.rotation.y=atan2(-facing.x,facing.y)
	root.add_child(player)
	player.set_traversal_mode(&"motorcycle")
	world.update_view(player.global_position,false,true)
	for i in 12:
		await physics_frame
	if not player.use_traversal():
		player.queue_free()
		await process_frame
		return false
	var last_cell: Vector2i=world._cell(p)
	var progress := 6.0
	var grounded := 0
	var samples := 0
	var furthest_error := 0.0
	for i in 4500:
		p=world._map(player.global_position)
		var cell: Vector2i=world._cell(p)
		if cell!=last_cell:
			world.update_view(player.global_position,false,true)
			last_cell=cell
		var witness:=_job(path,p)
		progress=maxf(progress,witness.x)
		furthest_error=maxf(furthest_error,witness.y)
		if not player.motorcycle_active or progress>=total-6.0 or furthest_error>7.0:
			break
		var target:=_point(path,minf(total,progress+8.0))
		var wanted:=p.direction_to(target)
		var yaw:=atan2(-wanted.x,wanted.y)
		var steer:=clampf(wrapf(yaw-player.rotation.y,-PI,PI)*4.0,-1.0,1.0)
		Input.action_press(&"move_forward",.095 if absf(steer)>.55 else .23)
		Input.action_press(&"move_left",maxf(0.0,steer))
		Input.action_press(&"move_right",maxf(0.0,-steer))
		grounded+=int(player.is_on_floor())
		samples+=1
		await physics_frame
	for action: StringName in [&"move_left",&"move_right",&"move_forward"]:
		Input.action_release(action)
	print("GHOSTLIGHT SOUTH LINK actual ride %.2f / %.2f m, maximum lateral error %.2f m, grounded %d/%d" % [
		progress,total,furthest_error,grounded,samples])
	var passed:=progress>=total-6.0 and furthest_error<5.5 and samples>0 and grounded>samples*.87
	player.queue_free()
	await process_frame
	return passed
