extends SceneTree
## Deterministic route audit: godot --headless --fixed-fps 60 --path . -s tests/frontier_bidirectional.gd -- --shards=8 --shard=0
## --survey inventories every route and screens pavement grade without riding.
## --route=LINK_36_11 or --route=BORE_02 limits replay by stable ID.
## --window=x,y,reach checks just the selected route within reach of a contact.
const Base := preload("res://scripts/meridian_base.gd")
const World := preload("res://scripts/open_world.gd")
const Rider := preload("res://scripts/player.gd")
const Road := preload("res://scripts/frontier_road.gd")
const Tunnel := preload("res://scripts/frontier_tunnels.gd")
const CRUISE := 54.0
const GATE_SPEED := 29.0
const CAPTURE := 12.0
var _cruise := CRUISE
var _world: World
var _routes: Array[Dictionary] = []

func _initialize() -> void:
	call_deferred(&"_run")

func _options() -> Dictionary:
	var settings := {}
	for arg in OS.get_cmdline_user_args():
		var split := arg.trim_prefix("--").split("=",true,1)
		settings[split[0]] = split[1] if split.size()>1 else true
	return settings

func _run() -> void:
	for action: StringName in [&"move_left",&"move_right",&"move_forward",&"move_back",&"sprint",&"crouch",&"dash",&"jump"]:
		if not InputMap.has_action(action):
			InputMap.add_action(action)
	_world = World.new()
	_world._frontier_patrol_seed = 8851
	root.add_child(_world)
	_inventory()
	var settings := _options()
	var shards := maxi(1,int(settings.get("shards",1)))
	var shard := clampi(int(settings.get("shard",0)),0,shards-1)
	var route_filter := String(settings.get("route",""))
	_cruise=clampf(float(settings.get("cruise-mph",CRUISE*2.23693629))*.44704,18.0,Rider.MOTORCYCLE_SPEED)
	if settings.has("window") and route_filter.is_empty():
		push_error("--window must be combined with --route")
		quit(2)
		return
	var faults := 0
	var driven := 0.0
	var attempted := 0
	var total_road := 0.0
	var counts := {}
	for route: Dictionary in _routes:
		var pieces := _chain(route.path)
		total_road += float(pieces[-1])
		counts[route.kind] = int(counts.get(route.kind,0))+1
	print("BIDIRECTIONAL INVENTORY %s; %.2f km (tunnels overlap mapped links)" % [str(counts),total_road/1000.0])
	for index: int in _routes.size():
		var route := _routes[index]
		if index % shards != shard or (not route_filter.is_empty() and route_filter != route.id):
			continue
		if settings.has("survey"):
			_survey(route)
			continue
		if settings.has("window"):
			var window := String(settings["window"]).split(",")
			if window.size()!=3:
				push_error("--window requires map_x,map_y,reach_metres")
				quit(2)
				return
			var clip := _window(route.path,Vector2(float(window[0]),float(window[1])),maxf(12.0,float(window[2])))
			route = route.duplicate()
			route.path = clip
			route.start_gate = false
			route.end_gate = false
		var directions := [0,1]
		if settings.has("direction"):
			directions = [clampi(int(settings["direction"]),0,1)]
		for direction: int in directions:
			var result := await _ride(route,direction==1)
			attempted += 1
			driven += result.metres
			faults += int(not result.passed)
			print("ROAD %s dir=%d %s %s" %[route.id,direction,"PASS" if result.passed else "FAIL",JSON.stringify(result)])
	if attempted==0 and not settings.has("survey"):
		push_error("No rides selected for this shard or route ID")
		quit(2)
		return
	print("BIDIRECTIONAL RESULT shard=%d/%d counts=%d pass=%d fail=%d ridden=%.2f km" % [shard,shards,attempted,attempted-faults,faults,driven/1000.0])
	quit(int(faults>0))

func _inventory() -> void:
	var edges: Array = _world._road_courseways.keys()
	edges.sort_custom(func(a: Vector2i,b: Vector2i) -> bool: return a.x<b.x or (a.x==b.x and a.y<b.y))
	for edge: Vector2i in edges:
		var planned: PackedVector2Array = _world._road_courseways[edge]
		var path := _paved_path(planned,edge)
		_routes.append({"id":"LINK_%d_%d"%[edge.x,edge.y],"kind":"inter-site","path":path,
			"start_gate":edge.x in World.FORT_IDS,"end_gate":edge.y in World.FORT_IDS})
	for i in _world._tunnels.size():
		var bore := _world._tunnels[i]
		_routes.append({"id":"BORE_%02d"%i,"kind":"tunnel","path":PackedVector2Array([bore.a-bore.dir*34.0,bore.b+bore.dir*34.0])})
	for site: int in World.FORT_IDS:
		var center: Vector2 = World.POIS[site][1]
		for direction: Vector2 in [Vector2.RIGHT,Vector2.DOWN]:
			var arm := direction*(World.FORT_HALF+16.0)
			_routes.append({"id":"FORT_%d_%s"%[site,"EW" if direction.x>0.5 else "NS"],"kind":"fort arterial",
				"path":PackedVector2Array([center-arm,center+arm]),"start_gate":true,"end_gate":true})
	var hub := World.HUB_MAP
	for side: float in [-1.0,1.0]:
		var plazas: Array[Vector2] = [hub+Vector2(0,Base.RAMP_APRON_END+.5),hub+Vector2(0,75),hub+Vector2(side*7.55,85.0),
			hub+Vector2(side*7.55,110.0),hub+Vector2(0,129),hub+Vector2(0,259)]
		var lanes := PackedVector2Array(_world._round_road(plazas))
		_routes.append({"id":"MERIDIAN_AROUND_%s"%("WEST" if side<0.0 else "EAST"),"kind":"base approach","path":lanes})

# The Atlas graph joins at a settlement's center, but paved roads intentionally
# finish at the grounds. Locate the exact matching baked strip rather than
# mistaking art or an adjacent crossing route for this road's terminal.
func _paved_path(path: PackedVector2Array,edge: Vector2i) -> PackedVector2Array:
	var stations := _chain(path)
	var begin := 0.0
	var finish := float(stations[-1])
	if World.POIS[edge.x][2] in ["village","anomaly"]:
		begin = _find_terminus(path,stations,false)
	if World.POIS[edge.y][2] in ["village","anomaly"]:
		finish = stations[-1]-_find_terminus(path,stations,true)
	var result := PackedVector2Array([_point(path,stations,begin)])
	for i in range(1,path.size()-1):
		if stations[i]>begin+.01 and stations[i]<finish-.01:
			result.append(path[i])
	var end := _point(path,stations,finish)
	if result[-1].distance_squared_to(end)>.0001:
		result.append(end)
	return result

func _find_terminus(path: PackedVector2Array,stations: PackedFloat32Array,related_to_end: bool) -> float:
	var length := float(stations[-1])
	for i in 200:
		var offset := float(i)*.40
		var s := length-offset if related_to_end else offset
		var point := _point(path,stations,s)
		var segment := _segment_at(stations,s)
		var heading := path[segment].direction_to(path[segment+1])
		for line: Array in _world._roads.get(_world._cell(point),[]):
			var a: Vector2 = line[0]
			var b: Vector2 = line[1]
			if absf(a.direction_to(b).dot(heading))<.99999:
				continue
			if point.distance_squared_to(Geometry2D.get_closest_point_to_segment(point,a,b))<.004:
				return offset
	push_error("Missing expected paved approach at %s" % [path[-1] if related_to_end else path[0]])
	return 0.0

func _window(path: PackedVector2Array, point: Vector2, reach: float) -> PackedVector2Array:
	var chain := _chain(path)
	var best := INF
	var station := 0.0
	for i in path.size()-1:
		var snap := Geometry2D.get_closest_point_to_segment(point,path[i],path[i+1])
		var distance := point.distance_squared_to(snap)
		if distance<best:
			best=distance
			station=chain[i]+path[i].distance_to(snap)
	var start := maxf(0.0,station-reach)
	var end := minf(chain[-1],station+reach)
	var clipped := PackedVector2Array([_point(path,chain,start)])
	for i in range(1,path.size()-1):
		if chain[i]>start+.01 and chain[i]<end-.01:
			clipped.append(path[i])
	clipped.append(_point(path,chain,end))
	return clipped

func _chain(path: PackedVector2Array) -> PackedFloat32Array:
	var stations := PackedFloat32Array([0.0])
	for i in range(1,path.size()):
		stations.append(stations[-1]+path[i-1].distance_to(path[i]))
	return stations

func _segment_at(stations: PackedFloat32Array, progress: float) -> int:
	var lo := 0
	var hi := stations.size()-1
	while hi-lo>1:
		var mid := (lo+hi)/2
		if stations[mid]<=progress:
			lo=mid
		else:
			hi=mid
	return lo

func _point(path: PackedVector2Array,stations: PackedFloat32Array,s: float) -> Vector2:
	var n := _segment_at(stations,s)
	return path[n].lerp(path[n+1],clampf((s-stations[n])/maxf(.00001,stations[n+1]-stations[n]),0.0,1.0))

func _deck(p: Vector2) -> float:
	var h := _world._rendered_height(p)
	for id: int in _world._tunnel_bins.get(_world._cell(p),[]):
		var bore := _world._tunnels[id]
		var coordinates := Tunnel.coordinates(bore,p)
		if absf(coordinates.y)<Road.HALF_WIDTH+1.0 and coordinates.x>=-Tunnel.DECK_EXTENSION and coordinates.x<=float(bore.length)+Tunnel.DECK_EXTENSION:
			return Tunnel.deck(bore,coordinates.x)
	return h

func _survey(route: Dictionary) -> void:
	var path: PackedVector2Array = route.path
	var stations := _chain(path)
	var span := float(stations[-1])
	var steps := maxi(1,ceili(span/4.0))
	var old := _deck(path[0])
	var max_grade := 0.0
	var max_at := Vector2.ZERO
	var submerged := 0
	for i in range(1,steps+1):
		var p := _point(path,stations,span*float(i)/steps)
		var h := _deck(p)
		var grade := absf(h-old)/(span/steps)
		if grade>max_grade:
			max_grade=grade
			max_at=p
		submerged += int(h<World.WATER_LEVEL-World.MOTORCYCLE_WADING_DEPTH)
		old=h
	print("SURVEY %s %.0f m max_grade=%.3f at=%s submerged_samples=%d" %[route.id,span,max_grade,max_at,submerged])

func _ride(route: Dictionary, reverse: bool) -> Dictionary:
	var path: PackedVector2Array = (route.path as PackedVector2Array).duplicate()
	if reverse:
		path.reverse()
	var stations := _chain(path)
	var span := float(stations[-1])
	var start_gate: bool = route.get("end_gate",false) if reverse else route.get("start_gate",false)
	var end_gate: bool = route.get("start_gate",false) if reverse else route.get("end_gate",false)
	# Straight-through fort gates begin and end beyond the threshold already.
	# Inter-site graph links start/end at the physical center of the gate,
	# so add the shared gate apron for the powered shutter crossing itself.
	if route.kind=="inter-site":
		if start_gate:
			path.insert(0,path[0]-path[0].direction_to(path[1])*12.0)
		if end_gate:
			path.append(path[-1]+path[-2].direction_to(path[-1])*12.0)
		stations = _chain(path)
		span = float(stations[-1])
	# The actual path terminal is preserved within 1.5 m. Crossing terrain
	# both directions uses fresh poses and standard movement/input only.
	var start := path[0]
	var start_y := _deck(start)
	_world.update_view(_world._world(start,start_y),false,true)
	var rider := Rider.new()
	rider.position = _world._world(start,start_y+.17)
	rider.rotation.y = atan2(-(path[1]-start).x,(path[1]-start).y)
	root.add_child(rider)
	rider.set_traversal_mode(&"motorcycle")
	for tick in 12:
		await physics_frame
	var result := {"passed":false,"reason":"could not mount","metres":0.0,"length":span,"max_error":0.0,"grounded_ratio":0.0,
		"at":[start.x,start.y],"contacts":[] as Array}
	if not rider.use_traversal():
		rider.queue_free()
		await physics_frame
		return result
	# The test is for infrastructure, not commander/ramp combat. Ignore the
	# enemy-only layer without changing the normal game bike or world AI.
	rider.set_collision_mask_value(Rider.MOTORCYCLE_ENEMY_LAYER,false)
	var progress := 0.0
	var last_mark := 0.0
	var stuck_ticks := 0
	var floor_ticks := 0
	var ticks := 0
	var cell := _world._cell(start)
	var max_ticks := ceili(span*6.0)+450
	var max_error := 0.0
	var position := start
	var contacts := {}
	for tick in max_ticks:
		position = _world._map(rider.global_position)
		if cell!=_world._cell(position):
			cell=_world._cell(position)
			_world.update_view(rider.global_position,false,true)
		var low := maxi(0,_segment_at(stations,progress-12.0))
		var high := _segment_at(stations,progress+18.0)
		var best := INF
		var projected := progress
		for n in range(low,high+1):
			if path[n].distance_squared_to(path[n+1])<.000001:
				continue
			var near := Geometry2D.get_closest_point_to_segment(position,path[n],path[n+1])
			var projected_at := stations[n]+path[n].distance_to(near)
			if projected_at>progress+6.0:
				continue
			var error := position.distance_squared_to(near)
			if error<best:
				best = error
				projected=projected_at
		progress=maxf(progress,projected)
		var error := sqrt(best)
		max_error=maxf(error,max_error)
		if progress>=span-1.5 and position.distance_to(path[-1])<4.5:
			result.passed = max_error<=CAPTURE
			result.reason = "completed" if result.passed else "left road envelope"
			break
		var speed := rider.motorcycle_speed()
		var lookahead := clampf(4.3+speed*.13,5.0,12.0)
		var target := _point(path,stations,projected+lookahead)
		var goal := target-position
		var yaw := atan2(-goal.x,goal.y)
		var angle := wrapf(yaw-rider.rotation.y,-PI,PI)
		var turn := clampf(angle*4.0,-1.0,1.0)
		Input.action_press(&"move_left",maxf(0,turn))
		Input.action_press(&"move_right",maxf(0,-turn))
		var before := _point(path,stations,progress)
		var ahead := _point(path,stations,projected+maxf(lookahead+5.0,speed*0.56))
		var bend := absf(before.direction_to(target).angle_to(target.direction_to(ahead)))
		var target_speed := lerpf(_cruise,15.0,smoothstep(.06,.47,maxf(absf(angle)*.9,bend)))
		if span-progress<30.0:
			target_speed=minf(target_speed,18.0)
		if ((start_gate or route.kind=="fort arterial") and progress<60.0) or (end_gate and span-progress<75.0):
			target_speed=minf(target_speed,GATE_SPEED)
		if route.kind=="base approach":
			target_speed=minf(target_speed,33.0)
		Input.action_press(&"move_forward",target_speed/Rider.MOTORCYCLE_SPEED)
		floor_ticks+=int(rider.is_on_floor())
		ticks+=1
		if progress>last_mark+2.0:
			last_mark=progress
			stuck_ticks=0
		else:
			stuck_ticks+=1
		if stuck_ticks>37 and speed < 7.0:
			for n in rider.get_slide_collision_count():
				var hit := rider.get_slide_collision(n)
				for m in hit.get_collision_count():
					var node := hit.get_collider(m) as Node
					if is_instance_valid(node):
						contacts[node.name]=[hit.get_position(m).x,World.NORTH-hit.get_position(m).z,hit.get_position(m).y]
		if not rider.motorcycle_active or rider.global_position.y<_deck(position)-4.0 or error>CAPTURE or stuck_ticks>225:
			result.reason = "dismounted" if not rider.motorcycle_active else ("off course" if error>CAPTURE else ("no progress" if stuck_ticks>225 else "below roadbed"))
			break
		await physics_frame
	for action: StringName in [&"move_left",&"move_right",&"move_forward"]:
		Input.action_release(action)
	result.metres=snappedf(progress,.01)
	result.length=snappedf(span,.01)
	result.max_error=snappedf(max_error,.01)
	result.grounded_ratio=snappedf(float(floor_ticks)/maxi(ticks,1),.001)
	result.at=[snappedf(position.x,.01),snappedf(position.y,.01)]
	result.contacts = contacts
	if not result.passed and result.reason=="could not mount":
		result.reason="time budget"
	rider.queue_free()
	await physics_frame
	return result
