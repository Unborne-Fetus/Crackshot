extends RefCounted
## A map preview, not a promise about currently open gates or off-road ground.
## Use the indexed courseways as separate spans; never invent short lines
## through a village or fortress to join two road ends.
const HUD_SCAN_METERS := 104.0
const HUD_LOOKAHEAD_METERS := 22.0
const SAME_ENDPOINT_SQ := .000001

static func build_network(roads: Dictionary,site_count: int) -> Dictionary:
	var edges: Array[Dictionary] = []
	var links := []
	for i in site_count:
		links.append([])
	for pair: Vector2i in roads:
		if mini(pair.x,pair.y)<0 or maxi(pair.x,pair.y)>=site_count:
			continue
		var points: PackedVector2Array = roads[pair]
		if points.size()<2:
			continue
		var length := 0.0
		var lo := points[0]
		var hi := points[0]
		for j in range(1,points.size()):
			var point := points[j]
			length += points[j-1].distance_to(point)
			lo = lo.min(point)
			hi = hi.max(point)
		if length<=.01:
			continue
		links[pair.x].append(edges.size())
		links[pair.y].append(edges.size())
		edges.append({"sites":pair,"points":points,"length":length,"lo":lo,"hi":hi})
	return {"edges":edges,"links":links}

static func suggest(roads: Dictionary,origin: Vector2,goal: int,site_count: int) -> Array[PackedVector2Array]:
	return suggest_network(build_network(roads,site_count),origin,goal)

static func suggest_network(network: Dictionary,origin: Vector2,goal: int) -> Array[PackedVector2Array]:
	var none: Array[PackedVector2Array] = []
	var edges: Array[Dictionary] = network.edges
	var links: Array = network.links
	var site_count := links.size()
	if goal<0 or goal>=site_count or not origin.is_finite():
		return none
	var costs := PackedFloat64Array()
	var next_edge := PackedInt32Array()
	var seen := PackedByteArray()
	costs.resize(site_count)
	next_edge.resize(site_count)
	seen.resize(site_count)
	costs.fill(INF)
	next_edge.fill(-1)
	costs[goal] = 0.0
	for step in site_count:
		var from := -1
		var best := INF
		for i in site_count:
			if seen[i]==0 and costs[i]<best:
				best = costs[i]
				from = i
		if from<0:
			break
		seen[from] = 1
		for edge_id: int in links[from]:
			var edge := edges[edge_id]
			var pair: Vector2i = edge.sites
			var to := pair.y if pair.x==from else pair.x
			var cost: float = best+edge.length
			if cost<costs[to]:
				costs[to] = cost
				next_edge[to] = edge_id
	# Start where the player can enter the nearest usable connection, not
	# at the nearest named town (which could be behind them on the road).
	var nearest := INF
	var remaining := INF
	var ingress_edge := -1
	var ingress_segment := 0
	var ingress_at := Vector2.ZERO
	var ingress_to := -1
	for e in edges.size():
		var edge := edges[e]
		var pair: Vector2i = edge.sites
		if is_inf(costs[pair.x]) and is_inf(costs[pair.y]):
			continue
		# The nearest point of the containing rectangle is a safe lower
		# bound, including the existing 1 cm route tie-break tolerance.
		var bounds: Vector2 = origin.clamp(edge.lo,edge.hi)
		var distance_limit := nearest+.011
		if origin.distance_squared_to(bounds)>distance_limit*distance_limit:
			continue
		var points: PackedVector2Array = edge.points
		var station := 0.0
		for j in range(1,points.size()):
			var a := points[j-1]
			var b := points[j]
			var length := a.distance_to(b)
			if length<=.001:
				continue
			var on_road := Geometry2D.get_closest_point_to_segment(origin,a,b)
			var distance := origin.distance_to(on_road)
			var along := station+a.distance_to(on_road)
			station += length
			var toward_a := costs[pair.x]+along
			var toward_b: float = costs[pair.y]+edge.length-along
			var cost := minf(toward_a,toward_b)
			if distance<nearest-.01 or (absf(distance-nearest)<=.01 and cost<remaining):
				nearest = distance
				remaining = cost
				ingress_edge = e
				ingress_segment = j
				ingress_at = on_road
				ingress_to = pair.x if toward_a<toward_b else pair.y
	if ingress_edge<0:
		return none
	var result: Array[PackedVector2Array] = []
	var initial: Dictionary = edges[ingress_edge]
	var initial_sites: Vector2i = initial.sites
	var initial_points: PackedVector2Array = initial.points
	var start := PackedVector2Array([ingress_at])
	if ingress_to==initial_sites.x:
		for j in range(ingress_segment-1,-1,-1):
			_append_distinct(start,initial_points[j])
	else:
		for j in range(ingress_segment,initial_points.size()):
			_append_distinct(start,initial_points[j])
	if start.size()>1:
		result.append(start)
	var at := ingress_to
	for step in site_count:
		if at==goal or next_edge[at]<0:
			break
		var edge := edges[next_edge[at]]
		var pair: Vector2i = edge.sites
		var points: PackedVector2Array = edge.points.duplicate()
		if at==pair.y:
			points.reverse()
		result.append(points)
		at = pair.y if at==pair.x else pair.x
	return result

static func _append_distinct(path: PackedVector2Array,point: Vector2) -> void:
	if path[-1].distance_squared_to(point)>.000001:
		path.append(point)

# Read only the local portion when the first span is already long enough.
# Extend a short lead over exactly shared endpoints, never across a gap.
static func _local_continuous_strip(paths: Array[PackedVector2Array]) -> PackedVector2Array:
	var lead := paths[0]
	if paths.size()==1:
		return lead
	var traversed := 0.0
	var length_budget := HUD_SCAN_METERS+HUD_LOOKAHEAD_METERS
	for j in range(1,lead.size()):
		traversed += lead[j-1].distance_to(lead[j])
		if traversed>=length_budget:
			return lead
	var result := lead
	var extended := false
	for i in range(1,paths.size()):
		var next := paths[i]
		if next.size()<2 or result[-1].distance_squared_to(next[0])>SAME_ENDPOINT_SQ:
			break
		if not extended:
			result = lead.duplicate()
			extended = true
		for j in range(1,next.size()):
			traversed += result[-1].distance_to(next[j])
			_append_distinct(result,next[j])
			if traversed>=length_budget:
				return result
	return result

## The small HUD points along a physically continuous part of the route.
## Do not bridge disconnected spans or jump across close-looking hairpins.
static func local_bearing(paths: Array[PackedVector2Array],at: Vector2,same_level: Callable=Callable()) -> Vector2:
	if paths.is_empty() or paths[0].size()<2:
		return Vector2.ZERO
	var line := _local_continuous_strip(paths)
	var nearest := 32.0*32.0
	var segment := -1
	var projection := Vector2.ZERO
	var walked := 0.0
	for i in range(1,line.size()):
		var a := line[i-1]
		var b := line[i]
		var length := a.distance_to(b)
		if length<=.001:
			continue
		var p := Geometry2D.get_closest_point_to_segment(at,a,b)
		var along := walked+a.distance_to(p)
		var distance := at.distance_squared_to(p)
		if along<=HUD_SCAN_METERS and distance<nearest:
			nearest = distance
			projection = p
			segment = i
		walked += length
		if walked>HUD_SCAN_METERS:
			break
	if segment<0 or (same_level.is_valid() and not same_level.call(projection)):
		return Vector2.ZERO
	# A shoulder or parking area gets a connector to the approach, not a
	# fictional continuous route farther away than this local road cue.
	if nearest>13.0*13.0:
		return projection-at
	var ahead := HUD_LOOKAHEAD_METERS
	var cursor := projection
	for i in range(segment,line.size()):
		var next := line[i]
		var length := cursor.distance_to(next)
		if length>=ahead:
			return cursor.lerp(next,ahead/length)-at
		ahead -= length
		cursor = next
	# If the nearest fragment has ended, prefer the neutral pin bearing
	# over telling the player to make a U-turn or guessing across the gap.
	if ahead>=HUD_LOOKAHEAD_METERS-5.0:
		return Vector2.ZERO
	return cursor-at
