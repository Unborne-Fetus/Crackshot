extends SceneTree
const WORLD := preload("res://scripts/open_world.gd")
const STREAM := preload("res://scripts/basin_wildlife.gd")
const PLAYER := preload("res://scripts/player.gd")
var failures := 0

func _initialize() -> void:
	call_deferred("_run")

func _check(ok: bool,why: String) -> void:
	if not ok:
		failures += 1
		printerr("WILDLIFE FAIL: ",why)

func _ticks(frames: int=2) -> void:
	for n in frames:
		await physics_frame

func _run() -> void:
	for action: StringName in [&"move_forward",&"move_back",&"move_left",&"move_right",&"sprint",&"crouch",&"dash",&"jump"]:
		if not InputMap.has_action(action):
			InputMap.add_action(action)
	var world := WORLD.new()
	root.add_child(world)
	var player := PLAYER.new()
	root.add_child(player)
	player.active=false
	var stream := STREAM.new()
	root.add_child(stream)
	stream.setup(world,player,null)
	var present := {}
	var species := {}
	var sample: Array[Vector2] = [Vector2(-2010,247),Vector2(1850,1200),Vector2(2015,2920),Vector2(1880,4865),Vector2(-1400,7440),Vector2(-1400,9400)]
	for p: Vector2 in sample:
		var keys: Vector2i = world._cell(p)
		for x in range(-1,2):
			for y in range(-1,2):
				var key := keys+Vector2i(x,y)
				var plans := stream._plan_tile(key)
				_check(plans==stream._plan_tile(key),"each habitat is deterministic")
				for row in plans:
					var q: Vector2 = row.map
					present[world.biome_at(q)]=true
					species[row.species]=true
					_check(row.height>WORLD.WATER_LEVEL and not stream._excluded(q,key),"dry habitat outside built/travel corridors")
	_check(present.size()==6 and species.size()==3,"all six biomes populated by all three archetypes")
	var path := WORLD.HUB_MAP+Vector2(0,174)
	var trail_at := world.to_global(Vector3(path.x,world._rendered_height(path),WORLD.NORTH-path.y))
	player.global_position = trail_at
	world.update_view(trail_at,false)
	await _ticks(4)
	stream.update_view(trail_at)
	await _ticks(3)
	var timid := 0
	for animal in stream._live.values():
		if animal.species==2:
			timid += 1
	_check(timid>=2,"Meridian north walk is greeted by a passive group off the road")
	var chosen: Vector2 = sample[2]
	var at := world.to_global(Vector3(chosen.x,world._rendered_height(chosen),WORLD.NORTH-chosen.y))
	player.global_position = at
	world.update_view(at,false)
	await _ticks(4)
	stream.update_view(at)
	await _ticks(5)
	_check(not stream._live.is_empty() and stream._live.size()<=STREAM.LIVE_LIMIT,"near-world actors spawn with bounded population")
	if stream._live.is_empty():
		quit(1)
		return
	var id: StringName = stream._live.keys()[0]
	var actor = stream._live[id]
	var heard: Array[StringName] = []
	stream.wildlife_defeated.connect(func(defeated_id: StringName): heard.append(defeated_id))
	actor.take_damage(999999.0)
	await _ticks(2)
	_check(id in stream.defeated_ids() and heard==[id],"actor KO registers a stable ID once")
	stream.update_view(at+Vector3(1400,0,0))
	await _ticks(2)
	stream.update_view(at)
	_check(not stream._live.has(id) and stream.defeated_ids()==[id],"crossing cells does not revive a defeated individual")
	stream.set_defeated([String(id), "bad", "fauna_99_00_04"])
	_check(stream.defeated_ids()==[id],"save restores only well-formed habitat identifiers")
	player.queue_free()
	stream.queue_free()
	world.queue_free()
	await _ticks(4)
	print("CRACKSHOT WILDLIFE %s"%("PASS" if failures==0 else "FAIL"))
	quit(0 if failures==0 else 1)
