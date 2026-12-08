extends RefCounted
## Stretched Windows survey: preserve the Basin route graph's existing junctions
## and diagonal cross-links without duplicating the legacy core corridors.
const Beacons := preload("res://scripts/frontier_waypoints.gd")
const Stops := preload("res://scripts/friendly_frontier.gd")
const START_JUNCTION_ID := 80
const PAD_RADIUS := 46.0
const Tunnel := preload("res://scripts/frontier_tunnels.gd")
const FEEDERS := [
	[15,Vector2(-6300,990),Vector2(-5550,1050)],
	[18,Vector2(-6700,5800),Vector2(-5700,5800)],
	[24,Vector2(-6520,11950),Vector2(-5015,10420)],
	[25,Vector2(6580,11620),Vector2(5650,10450)],
	[17,Vector2(6610,3450),Vector2(5650,3470)],
	[1,Vector2(6240,-2990),Vector2(1850,-660)],
]
# Preserve the west and east sequences and the old cross-links between
# quadrants. Don't overlay a second copy of every road inside the Basin.
const SPINES := [[2,6],[6,28],[28,31],[8,10],[10,14],[14,19],[31,22],[22,19]]


static func _row(a: int,b: int,points: Array,start_fort: int=-1,end_fort: int=-1) -> Dictionary:
	return {"id":Vector2i(a,b),"points":points,"start_fort":start_fort,"end_fort":end_fort}

static func _veg_buffer(at: Vector2,half: float) -> Rect2:
	return Rect2(at-Vector2.ONE*half,Vector2.ONE*half*2.0)

static func _clearance_layout(world: Node) -> Array[Dictionary]:
	var result: Array[Dictionary] = []
	for i in world.POIS.size():
		var p: Vector2 = world.POIS[i][1]
		if i in world.FORT_IDS:
			var moved: Vector2 = world.site_map(i) if world.has_method(&"site_map") else p
			result.append({"box":_veg_buffer(moved,world.FORT_HALF+34.0),"site":i})
			if moved.distance_squared_to(p)>1.0:
				result.append({"box":_veg_buffer(p,world.FORT_HALF+34.0),"site":-1})
		else:
			var half := 100.0 if world.POIS[i][2]=="village" else 66.0
			if i==world.HUB_SITE:
				half = 275.0
			result.append({"box":_veg_buffer(p,half),"site":i})
	for r: Dictionary in Beacons.SITES:
		result.append({"box":_veg_buffer(r.position,58.0),"site":-1})
	for r: Dictionary in Stops.SITES:
		result.append({"box":_veg_buffer(r.position,48.0),"site":-1})
	# A tunnel may carve 120 m out of terrain beside another route. Stay
	# entirely out of its steep cut-and-cover shoulders, not just the deck.
	for data: Dictionary in world._tunnels:
		var lo: Vector2 = data.a-Vector2(data.dir)*(Tunnel.APRON+42.0)
		var hi: Vector2 = data.b+Vector2(data.dir)*(Tunnel.APRON+42.0)
		var half := Tunnel.CUT_EDGE+62.0
		var broad := Rect2(lo,Vector2.ZERO).expand(hi).grow(half)
		result.append({"box":Rect2(Vector2(0,-half),Vector2(lo.distance_to(hi),2*half)),
			"site":-1,"a":lo,"dir":data.dir,"world_box":broad})
	for box: Rect2 in [Rect2(3145,7490,385,380),Rect2(795,7480,108,133),
			Rect2(-365,4870,344,260),Rect2(427,4765,396,480)]:
		result.append({"box":box,"site":-1})
	return result

static func _local(item: Dictionary,p: Vector2) -> Vector2:
	if not item.has("a"):
		return p
	var axis: Vector2 = item.dir
	var offset := p-Vector2(item.a)
	return Vector2(offset.dot(axis),offset.dot(axis.orthogonal()))

static func _world(item: Dictionary,p: Vector2) -> Vector2:
	if not item.has("a"):
		return p
	var axis: Vector2 = item.dir
	return Vector2(item.a)+axis*p.x+axis.orthogonal()*p.y

static func _fits(p: Vector2,rect: Rect2,protected: Array[Dictionary]) -> bool:
	if not rect.has_point(p):
		return false
	for item: Dictionary in protected:
		if item.box.grow(18.0).has_point(_local(item,p)):
			return false
	return true

static func _survey_point(p: Vector2,region: Rect2,protected: Array[Dictionary]) -> Vector2:
	var candidate := p.clamp(region.position,region.end)
	if _fits(candidate,region,protected):
		return candidate
	for d: float in [130.0,240.0,370.0,520.0,680.0]:
		for angle in range(8):
			var probe := candidate+Vector2.RIGHT.rotated(float(angle)*TAU/8.0)*d
			if _fits(probe,region,protected):
				return probe
	return candidate

static func _corner_options(rect: Rect2) -> Array[Array]:
	var w: float = rect.position.x
	var e: float = rect.end.x
	var s: float = rect.position.y
	var n: float = rect.end.y
	return [[Vector2(w,s),Vector2(e,s)],[Vector2(w,n),Vector2(e,n)],
		[Vector2(w,s),Vector2(w,n)],[Vector2(e,s),Vector2(e,n)]]

static func _path_with_clearance(world: Node,points: Array,exclude: Array,protected: Array[Dictionary]) -> Array:
	# Move noisy intermediate survey points out of footprints, then make
	# short detours around protected dry pads (including the old terraces).
	var result: Array = [points[0]]
	var region: Rect2 = world.map_bounds().grow(-125.0)
	var corridor := Rect2(points[0],Vector2.ZERO)
	for p: Vector2 in points:
		corridor = corridor.expand(p)
	corridor = corridor.grow(510.0)
	var nearby: Array[Dictionary] = []
	for item: Dictionary in protected:
		if int(item.site)<0 or not int(item.site) in exclude:
			if corridor.intersects(item.get("world_box",item.box),true):
				nearby.append(item)
	for i in range(1,points.size()-1):
		result.append(_survey_point(points[i],region,nearby))
	result.append(points[-1])
	for item: Dictionary in nearby:
		var box: Rect2 = item.box
		for j in range(result.size()-2,-1,-1):
			var a := _local(item,result[j])
			var b := _local(item,result[j+1])
			if box.has_point(a) or box.has_point(b) or not world._segment_enters_box(a,b,box):
				continue
			var best := INF
			var chosen: Array = []
			for corners: Array in _corner_options(box.grow(42.0)):
				for rev in 2:
					var c: Vector2 = corners[rev]
					var d: Vector2 = corners[1-rev]
					if not region.has_point(_world(item,c)) or not region.has_point(_world(item,d)) or world._segment_enters_box(a,c,box) or world._segment_enters_box(d,b,box):
						continue
					var length := a.distance_to(c)+c.distance_to(d)+d.distance_to(b)
					if length<best:
						best = length
						chosen = [c,d]
			if not chosen.is_empty():
				result.insert(j+1,_world(item,chosen[1]))
				result.insert(j+1,_world(item,chosen[0]))
	return result

static func _legacy_handoff(world: Node,site: int,center: Vector2,approach: Vector2) -> Vector2:
	var best := -INF
	var result := center
	for edge: Vector2i in world._road_courseways:
		if edge.x!=site and edge.y!=site:
			continue
		var course: PackedVector2Array = world._road_courseways[edge].duplicate()
		if edge.y==site:
			course.reverse()
		for j in range(1,course.size()):
			if center.distance_squared_to(course[j])<78.0*78.0:
				continue
			var a := course[j-1]
			var b := course[j]
			var hi := 1.0
			var lo := 0.0
			for attempt in 12:
				var t := (lo+hi)*.5
				if a.lerp(b,t).distance_squared_to(center)<78.0*78.0:
					lo=t
				else:
					hi=t
			var point := a.lerp(b,hi)
			var fit := center.direction_to(point).dot(center.direction_to(approach))
			if fit>best:
				best = fit
				result = point
			break
	return result

static func _nearest_trunk(at: Vector2,rows: Array[Dictionary],trunk_count: int) -> Dictionary:
	var best := INF
	var hit := {}
	for i in trunk_count:
		var row: Dictionary = rows[i]
		var points: Array = row.points
		for j in range(1,points.size()):
			var from: Vector2 = points[j-1]
			var to: Vector2 = points[j]
			if from.distance_squared_to(to)<160.0*160.0:
				continue
			var nearest := Geometry2D.get_closest_point_to_segment(at,from,to)
			var inset := 72.0
			var dir := from.direction_to(to)
			var q := from+dir*clampf((nearest-from).dot(dir),inset,from.distance_to(to)-inset)
			var score := at.distance_squared_to(q)
			if score<best:
				best=score
				hit={"route":i,"segment":j,"at":q}
	return hit

static func _port(world: Node,site: int,toward: Vector2,ports: Dictionary,nodes: Dictionary,
		pads: Dictionary,port_levels: Dictionary,rows: Array[Dictionary]) -> int:
	var center: Vector2 = world.site_map(site)
	var gate: Vector2 = world.route_endpoint(site,toward)
	var axis := center.direction_to(gate)
	var code := Vector3i(site,roundi(axis.x),roundi(axis.y))
	if ports.has(code):
		return ports[code]
	var key := START_JUNCTION_ID+nodes.size()
	var end := gate+axis*184.0
	nodes[key] = end
	pads[key] = end
	# A fixed junction on lumpy ground must be physically reachable from
	# the fortress gate. Otherwise two end locks cannot both meet the max
	# road grade and a last-pass clamp creates a step at the gate.
	var gate_level: float = world._raw_height(gate)
	var reach := gate.distance_to(end)*.14
	port_levels[end] = clampf(world._junction_datum(end),gate_level-reach,gate_level+reach)
	ports[code] = key
	rows.append(_row(site,key,[gate,gate+axis*31.0,end],site,-1))
	return key

static func _splice(rows: Array[Dictionary],hit: Dictionary,limit: int,nodes: Dictionary,pads: Dictionary) -> int:
	var index: int = hit.route
	var trunk: Dictionary = rows[index]
	var tee: Vector2 = hit.at
	var old: Vector2i = trunk.id
	var key := START_JUNCTION_ID+nodes.size()
	nodes[key] = tee
	pads[key] = tee
	var before: Array = trunk.points.slice(0,hit.segment)
	var after: Array = trunk.points.slice(hit.segment)
	rows[index] = _row(old.x,key,before+[tee],trunk.start_fort,-1)
	rows.insert(limit,_row(key,old.y,[tee]+after,-1,trunk.end_fort))
	return key

# Split only the Atlas edge on the old starter road. Its pavement and
# relay endpoint stay put; the new branch reaches the separate fort.
static func _ghostlight_gate_link(world: Node,ports: Dictionary,nodes: Dictionary,pads: Dictionary,
		port_levels: Dictionary,rows: Array[Dictionary]) -> Dictionary:
	const FROM := Vector2i(36,16)
	const SURVEYED_TEE := Vector2(0.0,5956.005)
	var legacy: PackedVector2Array = world._road_courseways.get(FROM,PackedVector2Array())
	var distance := INF
	var tee := Vector2.ZERO
	var cut := -1
	for i in range(1,legacy.size()):
		var spot := Geometry2D.get_closest_point_to_segment(SURVEYED_TEE,legacy[i-1],legacy[i])
		if spot.distance_squared_to(SURVEYED_TEE)<distance:
			distance = spot.distance_squared_to(SURVEYED_TEE)
			tee = spot
			cut = i
	if cut<1 or distance>25.0:
		return {}
	var throat := _port(world,16,world.HUB_MAP,ports,nodes,pads,port_levels,rows)
	var tee_id := START_JUNCTION_ID+nodes.size()
	nodes[tee_id] = tee
	pads[tee_id] = tee
	# At the merge, use the existing lane's cut, not a new raw-ground datum.
	var tee_level: float = world._rendered_height(tee)
	port_levels[tee] = tee_level
	var head: Vector2 = nodes[throat]
	var grade_margin := tee.distance_to(head)*.065
	port_levels[head] = clampf(float(port_levels[head]),tee_level-grade_margin,tee_level+grade_margin)
	rows.append(_row(tee_id,throat,[tee,Vector2(-68,5995),Vector2(-480,6165),head]))
	return {"edge":FROM,"cut":cut,"point":tee,"node":tee_id}

static func layout(world: Node) -> Dictionary:
	var rows: Array[Dictionary] = []
	var nodes := {}
	var pads := {}
	var stops := {}
	var ports := {}
	var port_levels := {}
	var protected := _clearance_layout(world)
	var bounds: Rect2 = world.map_bounds().grow(-170.0)
	# Plan backbone segments first and keep them contiguous for the
	# later nearest-trunk search. A fort may use the same throat on
	# two branches; the actual entrance spur is emitted only once.
	var spokes: Array[Dictionary] = []
	for edge: Array in SPINES:
		var from: Vector2 = world.site_map(edge[0])
		var to: Vector2 = world.site_map(edge[1])
		var a := _port(world,edge[0],to,ports,nodes,pads,port_levels,spokes)
		var b := _port(world,edge[1],from,ports,nodes,pads,port_levels,spokes)
		var left: Vector2 = nodes[a]
		var right: Vector2 = nodes[b]
		var normal := left.direction_to(right).orthogonal()
		var turn := left.lerp(right,.52)+normal*minf(left.distance_to(right)*.075,374.0)
		var points := _path_with_clearance(world,[left,turn,right],[],protected)
		rows.append(_row(a,b,points))
	# The low S through the old southeast-to-southwest corridor keeps its
	# recognizable diagonal connectors; it isn't a straight frame edge.
	var south := START_JUNCTION_ID+nodes.size()
	var split := _survey_point(Vector2(70,-3520),bounds,protected)
	nodes[south]=split
	pads[south]=split
	for site: int in [2,8]:
		var a := _port(world,site,split,ports,nodes,pads,port_levels,spokes)
		var side := signf(float(world.site_map(site).x))
		var middle := Vector2(side*2870,-4190.0)
		rows.append(_row(a,south,_path_with_clearance(world,[nodes[a],middle,split],[],protected)))
	var trunk_count := rows.size()
	rows.append_array(spokes)
	var hollow := _port(world,0,split,ports,nodes,pads,port_levels,rows)
	rows.append(_row(hollow,south,_path_with_clearance(world,[nodes[hollow],Vector2(0,-945),split],[],protected)))
	for guide: Array in FEEDERS:
		var site: int = guide[0]
		var search: Vector2 = guide[1]
		var outside: Vector2 = guide[2]
		var hit := _nearest_trunk(search,rows,trunk_count)
		if hit.is_empty():
			continue
		var destination := _splice(rows,hit,trunk_count,nodes,pads)
		trunk_count += 1
		var town: Vector2 = world.POIS[site][1]
		var goal: Vector2 = nodes[destination]
		var start := _legacy_handoff(world,site,town,outside)
		var ray := town.direction_to(start)
		if ray.is_zero_approx():
			continue
		var angle := ray.angle_to(town.direction_to(outside))
		var parts := maxi(1,ceili(absf(angle)/.74))
		var course: Array = [start]
		for step in parts+1:
			course.append(town+ray.rotated(angle*float(step)/parts)*182.0)
		course.append(outside)
		course.append(goal)
		rows.append(_row(site,destination,_path_with_clearance(world,course,[site],protected)))
	# The transformed Ghostlight is still in the old core. Reach its gate
	# from the actual existing north/south lanes, rather than multiplying
	# every neighboring core diagonal and re-cutting the original hills.
	var ghost_in := 35
	var ghost_start: Vector2 = world.POIS[ghost_in][1]
	var ghost_toward: Vector2 = world.site_map(16)
	var ghost_gate := _port(world,16,ghost_start,ports,nodes,pads,port_levels,rows)
	var travel := Vector2(-1630.0,8190.0)
	var old := _legacy_handoff(world,ghost_in,ghost_start,travel)
	rows.append(_row(ghost_in,ghost_gate,_path_with_clearance(world,[old,old+ghost_start.direction_to(old)*116.0,
		travel,Vector2(-570.0,8010.0),nodes[ghost_gate]],[],protected)))
	var terminals: Array = []
	for r: Dictionary in Stops.SITES:
		terminals.append([StringName(r.id),r.position,false])
	for r: Dictionary in Beacons.SITES:
		terminals.append([StringName(r.id),r.position,true])
	for e: Array in terminals:
		var p: Vector2 = e[1]
		var tower: bool = e[2]
		var hit := _nearest_trunk(p,rows,trunk_count)
		if hit.is_empty():
			continue
		var tee_id := _splice(rows,hit,trunk_count,nodes,pads)
		trunk_count += 1
		var tee: Vector2 = nodes[tee_id]
		var destination := p+Vector2(-3.3,-68.0) if tower else p+p.direction_to(tee)*62.0
		if tee.distance_to(destination)<22.0:
			stops[e[0]]=tee_id
			continue
		var end_id := START_JUNCTION_ID+nodes.size()
		nodes[end_id] = destination
		var course: Array = [tee]
		if tower and tee.y>p.y and absf(tee.x-p.x)<86.0:
			var x := 86.0 if tee.x>=p.x else -86.0
			course.append(p+Vector2(x,74.0))
			course.append(p+Vector2(x,-68.0))
		course.append(destination)
		rows.append(_row(tee_id,end_id,_path_with_clearance(world,course,[],protected)))
		stops[e[0]] = end_id
	var legacy_split := _ghostlight_gate_link(world,ports,nodes,pads,port_levels,rows)
	return {"rows":rows,"nodes":nodes,"pads":pads,"stops":stops,"port_levels":port_levels,"legacy_split":legacy_split}
