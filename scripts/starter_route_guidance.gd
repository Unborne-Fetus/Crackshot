extends RefCounted
## Optional first outing from Meridian. This deliberately never creates a
## campaign objective, changes a personal map pin, or installs world signs.
const World := preload("res://scripts/open_world.gd")
const Route := preload("res://scripts/atlas_route.gd")
const Atlas := preload("res://scripts/basin_atlas.gd")
const RELAY_ID := &"basin_relay_16"
const ROAD_END := Vector2(0,6015.505)
const FOOT_LEAD := 28.0
const OUTLET := World.HUB_MAP+World.HUB_ROAD_OUTLET
const NEAR_MERIDIAN := 350.0
const COURSE_RANGE := 1950.0
const UPDATE_STEP := 12.0

var _world: Node3D
var _network: Dictionary = {}
var _path: Array[PackedVector2Array] = []
var _path_start := Vector2.INF
var _started := false
var _trail_index := -1
var _goal := -1

func sample(world: Node3D,towers: Node3D,at: Vector3,forward: Vector3) -> Dictionary:
	if not is_instance_valid(world) or not world.initialized or not is_instance_valid(towers):
		return {}
	if not towers._items.has(RELAY_ID) or towers._unlocked.has(RELAY_ID):
		return {}
	if _world!=world:
		_world = world
		_network.clear()
		_path.clear()
		_path_start = Vector2.INF
		_started = false
		_trail_index = -1
		_goal = -1
	var mapped: Vector2 = world._map(at)
	var local := mapped-World.HUB_MAP
	# Do not pull a returning player toward the starter outing from an
	# unrelated spawn or from under the floating carrier.
	if not _started and (local.y<61.0 or local.length_squared()>NEAR_MERIDIAN*NEAR_MERIDIAN):
		return {}
	if local.length_squared()>COURSE_RANGE*COURSE_RANGE:
		return {}
	var goal: Vector2 = world._map(towers._access_point(towers._items[RELAY_ID]))
	var distance := goal.distance_to(mapped)
	# The apron, ladder and encounter retain their native contextual cues.
	if distance<72.0:
		return {}
	var turnoff := _turnoff(world.windows_expansion_enabled())
	if _trail_index<0 and _started and (mapped.distance_to(turnoff)<FOOT_LEAD or \
			(world.windows_expansion_enabled() and mapped.y>turnoff.y and absf(mapped.x)<96.0)):
		_trail_index = 0
	if _trail_index>=0:
		var approach := _foot_path(world.windows_expansion_enabled(),goal)
		while _trail_index<approach.size()-1 and mapped.distance_to(approach[_trail_index])<FOOT_LEAD:
			_trail_index += 1
		return _cue("ON FOOT",approach[_trail_index]-mapped,forward,distance)
	if local.y>=61.0 and mapped.y<OUTLET.y-3.0 and absf(mapped.x)<12.0 \
			and world.road_guidance_matches_height(mapped,at.y):
		_started = true
		var onto_road := Vector2(0,minf(mapped.y+25.0,OUTLET.y+1.0))-mapped
		return _cue("PROMENADE",onto_road,forward,distance)
	if _network.is_empty():
		var roads: Dictionary = world.road_network_inputs()
		_network = Route.build_network(roads.roads,roads.count)
		# On the expanded map node 16 names the relocated fortress.
		# The tower and its approach still belong to the original graph.
		_goal = World.GHOSTLIGHT_SITE+world._frontier_highway_node_count
	if _path_start.distance_squared_to(mapped)>UPDATE_STEP*UPDATE_STEP:
		_path = Route.suggest_network(_network,mapped,_goal)
		_path_start = mapped
	if _path.is_empty():
		return {}
	var same_level := func(point: Vector2) -> bool: return world.road_guidance_matches_height(point,at.y)
	var offset := Route.local_bearing(_path,mapped,same_level)
	var prefix := "FOLLOW ROAD"
	if offset.length_squared()<1.0:
		# Outside the local lane, point to the nearest genuine road entry,
		# never in a straight line to the town across cliffs or tunnel roofs.
		var ingress: Vector2 = _path[0][0]
		if ingress.distance_squared_to(mapped)>80.0*80.0 or not same_level.call(ingress):
			return {}
		offset = ingress-mapped
		if offset.length_squared()<1.0:
			return {}
		prefix = "REJOIN ROAD"
	_started = true
	return _cue(prefix,offset,forward,distance)

func _cue(prefix: String,offset: Vector2,forward: Vector3,distance: float) -> Dictionary:
	return {"title":"FIRST OUTING  /  GHOSTLIGHT STOOP RELAY", "hint":prefix+"  /  "+Atlas.relative_direction(offset,forward,distance), "bearing":offset}

static func _turnoff(expanded: bool) -> Vector2:
	return ROAD_END if expanded else Vector2(0,6000.0)

static func _foot_path(expanded: bool,goal: Vector2) -> PackedVector2Array:
	# Compact terrain keeps the old fortress; the surveyed western shoulder
	# stays outside its walls before turning east to the relay approach.
	return PackedVector2Array([goal]) if expanded else PackedVector2Array([Vector2(-320,6000),Vector2(-320,6610),goal])
