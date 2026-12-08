extends SceneTree
## Same points as terrain cover: each published outer-Windows tower, including
## its actual exclusion fringe, plus open cells along two cross-basin rides.
const Waypoints := preload("res://scripts/frontier_waypoints.gd")
var failures := 0

func _initialize() -> void:
	var samples := PackedVector2Array()
	for row: Dictionary in Waypoints.SITES:
		var center: Vector2 = row.position
		# Cover tap cadence is 2.35 m on production tiles. Exercise actual
		# signs, negative coordinates and cuts across multiple index bins.
		var corner := (center/128.0).floor()*128.0
		for y in range(-55,111):
			for x in range(-55,111):
				samples.append(corner+Vector2(float(x)*2.35,float(y)*2.35))
		for at: Vector2 in [center,center+Vector2(26.999,0),center+Vector2(27,0),
			center+Vector2(27.001,0),center-Vector2(0,26.999),center-Vector2(0,27)]:
			samples.append(at)
	for i in 2048:
		var t := float(i)/2047.0
		samples.append(Vector2(-10000.0,-4000.0).lerp(Vector2(10000.0,15100.0),t))
		samples.append(Vector2(10000.0,-4000.0).lerp(Vector2(-10000.0,15100.0),t))
	var misses := 0
	var blocked := 0
	for sample: Vector2 in samples:
		var exact := _reference(sample)
		blocked += int(not exact)
		misses += int(Waypoints.clears_foundation(sample)!=exact)
	_check(blocked>3500 and misses==0,"all actual outer terrain, sign centers, and exact 27 m boundaries match original predicate")
	var reference := PackedInt64Array()
	var optimized := PackedInt64Array()
	for pass_index in 7:
		if pass_index%2==0:
			reference.append(_measure(samples,true,blocked))
			optimized.append(_measure(samples,false,blocked))
		else:
			optimized.append(_measure(samples,false,blocked))
			reference.append(_measure(samples,true,blocked))
	reference.sort()
	optimized.sort()
	print("FRONTIER FOUNDATION LOOKUP: samples=",samples.size()," blocked=",blocked," differences=",misses,
		"; median original/active ms=",reference[3]*.001,"/",optimized[3]*.001)
	if failures==0: print("CRACKSHOT FRONTIER FOUNDATION LOOKUP PASS")
	quit(mini(1,failures))

func _reference(at: Vector2) -> bool:
	for site: Dictionary in Waypoints.SITES:
		if at.distance_squared_to(site.position)<27.0*27.0:
			return false
	return true

func _measure(samples: PackedVector2Array, use_reference: bool, blocked: int) -> int:
	var start := Time.get_ticks_usec()
	var count := 0
	if use_reference:
		for at: Vector2 in samples:
			count += int(not _reference(at))
	else:
		for at: Vector2 in samples:
			count += int(not Waypoints.clears_foundation(at))
	var duration := Time.get_ticks_usec()-start
	_check(count==blocked,"timed path visits every point")
	return duration

func _check(ok: bool,what: String) -> void:
	if not ok:
		failures+=1
		printerr("FRONTIER FOUNDATION LOOKUP FAIL: ",what)
