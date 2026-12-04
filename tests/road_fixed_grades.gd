extends SceneTree
## Short deterministic grade guard. The full mounted route tests additionally
## check physical crossings and ownership across detailed-tile seams.
const World := preload("res://scripts/open_world.gd")
const Tunnel := preload("res://scripts/frontier_tunnels.gd")
const LANDINGS := [
	[Vector2i(30,25),Vector2(3246.72,7591.75),66.0,110.0,.60],
	[Vector2i(29,19),Vector2(3242.88,7595.60),63.0,95.0,.42],
	[Vector2i(34,21),Vector2(850.08,7528.24),37.0,51.0,.59],
	[Vector2i(19,30),Vector2(3440.0,8584.25),21.0,72.0,.55],
	[Vector2i(11,12),Vector2(-161.34,4983.15),69.0,75.0,.45],
	[Vector2i(11,14),Vector2(640.0,4944.0),60.0,59.0,.50],
	[Vector2i(27,16),Vector2(638.97,4940.46),45.0,120.0,.65],
]
var failures := 0
var world: World

func _initialize() -> void:
	call_deferred(&"_run")

func check(ok: bool,label: String) -> void:
	if not ok:
		failures += 1
		printerr("ROAD FIXED GRADES FAIL: ",label)

func _run() -> void:
	world = World.new()
	root.add_child(world)
	for loc: Array in LANDINGS:
		var route: PackedVector2Array = world._road_courseways[loc[0]]
		var stations := PackedFloat32Array([0.0])
		var mark := 0.0
		var nearest := INF
		for i in route.size()-1:
			var a := route[i]
			var b := route[i+1]
			var snap := Geometry2D.get_closest_point_to_segment(loc[1],a,b)
			if snap.distance_squared_to(loc[1])<nearest:
				mark=stations[i]+snap.distance_to(a)
				nearest=snap.distance_squared_to(loc[1])
			stations.append(stations[-1]+a.distance_to(b))
		check(nearest<6.0*6.0,"test follows real route near %s"%loc[1])
		var begin := maxf(0.0,mark-loc[2])
		var end := minf(stations[-1],mark+loc[3])
		var peak := 0.0
		var previous_at := _position(route,stations,begin)
		var previous_height := world._rendered_height(previous_at)
		for step in ceili((end-begin)/2.0)+1:
			var sample_at := _position(route,stations,minf(end,begin+2.0*float(step)))
			var h := world._rendered_height(sample_at)
			if sample_at.distance_squared_to(previous_at)>.0001:
				peak=maxf(peak,absf(h-previous_height)/sample_at.distance_to(previous_at))
			previous_at=sample_at
			previous_height=h
		check(peak<float(loc[4]),"repaired terrain grade near %s exceeds %.1f%% (%.1f%% actual)"%[loc[1],100.0*loc[4],100.0*peak])
	# The shaped downhill terrace begins after, not on, the solid bore deck.
	var bore := world._tunnels[5]
	var extension := float(bore.length)+Tunnel.DECK_EXTENSION
	var weld: Vector2 = bore.a+bore.dir*extension
	check(absf(world._rendered_height(weld)-Tunnel.deck(bore,extension))<.13,
		"Glass Eye keeps the paved weld flush with the existing tunnel deck")
	if failures==0:
		print("CRACKSHOT ROAD FIXED GRADES PASS: Axiom and Cinder forks, Glass Eye weld and Molten gate grades")
	quit(int(failures>0))

func _position(path: PackedVector2Array,stations: PackedFloat32Array,at: float) -> Vector2:
	for i in path.size()-1:
		if stations[i+1]>=at and stations[i+1]>stations[i]+.001:
			return path[i].lerp(path[i+1],clampf((at-stations[i])/(stations[i+1]-stations[i]),0.0,1.0))
	return path[-1]
