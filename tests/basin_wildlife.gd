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
	_check(present.size()==6 and species.size()>=12,"all six biomes populate a diverse roster")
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
	stream.set_defeated([String(id), "bad", "fauna_120_00_04"])
	_check(stream.defeated_ids()==[id],"save restores only well-formed habitat identifiers")
	await _check_windows_habitats(player,stream)
	_check_downed_visual_budget()
	player.queue_free()
	stream.queue_free()
	world.queue_free()
	await _ticks(4)
	print("CRACKSHOT WILDLIFE %s"%("PASS" if failures==0 else "FAIL"))
	quit(0 if failures==0 else 1)

func _check_downed_visual_budget() -> void:
	var stream := STREAM.new()
	root.add_child(stream)
	for slot in STREAM.CORPSE_HEADROOM+2:
		var id := StringName("fauna_00_00_%02d"%slot)
		var body := Node3D.new()
		stream.add_child(body)
		stream._live[id] = body
		stream._remember_defeat(id)
	_check(stream._downed_order.size()==STREAM.CORPSE_HEADROOM
		and stream._live.size()==STREAM.CORPSE_HEADROOM,
		"keeps recent visual remains without consuming the living actor budget")
	_check(not stream._live.has(&"fauna_00_00_00") and not stream._live.has(&"fauna_00_00_01")
		and stream.defeated_ids().size()==STREAM.CORPSE_HEADROOM+2,
		"eviction removes only oldest visuals, not saved defeat records")
	stream.free()

func _check_windows_habitats(player: CharacterBody3D, compact: Node3D) -> void:
	var expanded := WORLD.new()
	expanded.expansion_mode=1
	root.add_child(expanded)
	var stream := STREAM.new()
	root.add_child(stream)
	stream.setup(expanded,player,null)
	var outer_ids: Array[StringName] = []
	var touches := []
	for anchor: Vector2i in [Vector2i(88,46),Vector2i(48,88)]:
		var ids: Array[StringName] = []
		var first_run: Dictionary = {}
		for x in range(-2,3):
			for y in range(-2,3):
				var key := anchor+Vector2i(x,y)
				var items := stream._plan_tile(key)
				_check(items==stream._plan_tile(key),"outer tile has deterministic roster")
				for item: Dictionary in items:
					var where: Vector2 = item.map
					_check(expanded._cell(where)==key and item.height>WORLD.WATER_LEVEL
						and not stream._excluded(where,key),"expanded wildlife stays on its own traversable habitat tile")
					ids.append(item.id)
					if first_run.is_empty():
						first_run=item
		_check(ids.size()>0,"wildlife habitat exists beyond the old eastern or northern map edge")
		if not first_run.is_empty():
			touches.append(first_run)
			outer_ids.append(ids[0])
	# Attach a real outer terrain tile and require production streaming to
	# create the original saved ID, not just return an abstract plan row.
	var saw_streamed := 0
	for item: Dictionary in touches:
		var p: Vector2 = item.map
		var at := expanded.to_global(Vector3(p.x+18.,expanded._rendered_height(p+Vector2(18,0)),WORLD.NORTH-p.y))
		player.global_position=at
		expanded._ensure_chunk(expanded._cell(p))
		expanded._set_collision(expanded._cell(p),true)
		await _ticks(4)
		stream.update_view(at)
		await _ticks(2)
		# Other actors may get the single cold-model slot first.
		for i in 9:
			stream.update_view(at)
			await _ticks()
		saw_streamed += int(stream._live.has(item.id))
	_check(saw_streamed==2,"east and north habitats each materialize real streamed wildlife")
	stream.set_defeated(outer_ids + [&"fauna_-12_40_04",&"fauna_120_00_04",&"fauna_-41_00_02"])
	await _ticks()
	_check(stream.defeated_ids().size()==3 and &"fauna_-12_40_04" in stream.defeated_ids(),
		"save retains valid signed and positive extension cells and rejects cells outside the Windows grid")
	for id: StringName in outer_ids:
		_check(id in stream.defeated_ids() and not stream._live.has(id),"outer saved defeat retires the exact live animal")
	var saved: Array = stream.defeated_ids()
	compact.set_defeated(saved)
	_check(compact.defeated_ids()==saved,"loading a Windows save in compact mode preserves outer entries")
	_check(compact._plan_tile(Vector2i(88,46)).is_empty(),"compact layout does not create any outer habitat")
	stream.set_defeated(compact.defeated_ids())
	_check(stream.defeated_ids()==saved,"outer entries preserve across a compact and expanded reload")
	print("WINDOWS OUTER HABITAT: ",saw_streamed," streamed witnesses; ",stream.defeated_ids().size()," saved extension IDs")
	stream.free()
	expanded.free()
