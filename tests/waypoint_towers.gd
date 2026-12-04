extends SceneTree
const World := preload("res://scripts/open_world.gd")
const Towers := preload("res://scripts/waypoint_towers.gd")
const Player := preload("res://scripts/player.gd")
var failures := 0
var claimed: Array[StringName] = []

func _initialize() -> void:
	call_deferred("_run")

func _check(ok: bool,reason: String) -> void:
	if not ok:
		printerr("WAYPOINT FAIL: ",reason)
		failures += 1

func _ticks(n: int) -> void:
	for i in n:
		await physics_frame

func _walk(p: Player,action: StringName,x_limit: float,z_limit: float,x_direction: bool,positive: bool) -> void:
	Input.action_press(action)
	for i in 750:
		var x := p.global_position.x
		var z := p.global_position.z
		var val := x if x_direction else z
		var goal := x_limit if x_direction else z_limit
		if (positive and val>=goal) or (not positive and val<=goal):
			break
		await physics_frame
	Input.action_release(action)
	await _ticks(3)

func _run() -> void:
	for action: StringName in [&"move_forward",&"move_back",&"move_left",&"move_right",&"sprint",&"crouch",&"dash",&"jump",&"run",&"aim"]:
		if not InputMap.has_action(action):
			InputMap.add_action(action)
	var world := World.new()
	root.add_child(world)
	var towers := Towers.new()
	root.add_child(towers)
	towers.setup(world)
	towers.unlocked.connect(func(id: StringName): claimed.append(id))
	var records := towers.records()
	var legacy: Array[StringName] = [&"basin_relay_01",&"basin_relay_06",&"basin_relay_12",
		&"basin_relay_16",&"basin_relay_34",&"basin_relay_23"]
	_check(records.size()==24 and towers._live.is_empty(),"24 mapped relays; no physical towers built at setup")
	if records.size()<legacy.size():
		quit(1)
		return
	var seen := {}
	var coordinates: Array[Vector2] = []
	var legacy_ids: Array[StringName] = []
	var legacy_floors: Array[int] = []
	var bands := {}
	for i in records.size():
		var row: Dictionary = records[i]
		var spot: Vector2 = row.map
		_check(world.fort_index_at(spot)<0 and world.height_at(spot)>World.WATER_LEVEL+1.0
			and not world._in_tunnel(spot,22.0) and not seen.has(row.id) and not row.unlocked,
			"dry distinct stable locked point " + str(row.id))
		if i<legacy.size():
			legacy_ids.append(row.id)
			legacy_floors.append(row.floors)
		else:
			for previous: Vector2 in coordinates:
				_check(spot.distance_to(previous)>=Towers.INFILL_MIN_SPACING-.01,"new relays do not crowd the atlas")
			var rec: Dictionary = towers._items[row.id]
			var toe: Vector2 = spot+Vector2(-3.03,-16.9)
			var departure: Vector2 = spot+Vector2(-3.03,-20.2)
			var terrain_y: float = world._rendered_height(toe)
			var rise: float = rec.ground+Towers.PAD_TOP-terrain_y
			_check(rise>=-.17 and rise<=1.9 and absf(terrain_y-world._rendered_height(departure))<=.96,
				"new relay apron is connected to natural ground " + str(row.id))
			bands[clampi(int(spot.y/(World.SIDE_METERS*.25)),0,3)]=true
		coordinates.append(spot)
		seen[row.id]=true
	_check(bands.size()==4,"new relays are interspersed in all four north/south bands")
	_check(towers.get_title(&"basin_relay_08")=="Lacuna Waypoint Tower","Lacuna tower is labelled separately from the outpost")
	_check(legacy_ids==legacy and legacy_floors==[12,16,20,24,27,30],"existing saved IDs and floor counts are unchanged")
	towers.set_unlocked([&"basin_relay_23",&"basin_relay_25",&"nonexistent"])
	_check(towers.unlocked_ids()==[&"basin_relay_23",&"basin_relay_25"],"legacy and new travel IDs restore together")
	towers.set_unlocked([])
	var added_id := &"basin_relay_25"
	var added_apron := towers._access_point(towers._items[added_id])
	towers.update_view(added_apron,true)
	_check(towers._live.has(added_id) and towers._bosses.has(added_id) and towers._live.size()<=3,
		"only the nearby added towers stream in, each with a summit commander")
	var added_boss: Node3D = towers._bosses[added_id]
	_check(not added_boss.active and added_boss.global_position.y>added_apron.y+50.0,
		"new tower commander sits dormant on the summit")
	var id := &"basin_relay_23"
	var rec: Dictionary = towers._items[id]
	var c := towers._center(rec)
	var apron := towers._access_point(rec)
	towers.update_view(apron)
	_check(towers.nearest_locked(apron)==id and towers.landing(id)==Vector3.INF,"base only hints at locked relay; cannot travel")
	_check(towers.nearest_locked(c+Vector3.DOWN*85)==&"","air or below-ground cannot select relay")
	var p := Player.new()
	root.add_child(p)
	p.global_position = c+Vector3(-3.02,.28,11.42)
	await _ticks(12)
	towers._bosses[id].take_damage(10000.0)
	_check(claimed.is_empty() and towers._bosses[id].enabled,"shooting commander from the tower base does not unlock")
	var hub: StaticBody3D = towers._live[id]
	var ladder := hub.get_node("RelayLadder") as Marker3D
	_check(not hub.has_node("Ramp0") and hub.has_node("ServiceFloor_29") and hub.has_node("LadderRest_25"),
		"30-storey summit, actual intermediate floor and physical rest bays replace ramps")
	_check((hub.get_node("LadderRungs") as MultiMeshInstance3D).multimesh.instance_count>=240,
		"full rung geometry is instanced")
	await _walk(p,&"move_right",c.x-.1,0,true,true)
	Input.action_press(&"move_forward")
	var mounted := false
	var summit := towers.summit_height(rec)
	var positive_motion := false
	for tick in 950:
		await physics_frame
		mounted = mounted or p.is_ladder_climbing
		positive_motion = positive_motion or p.ladder_climb_axis > .65
		if p.global_position.z<c.z+8.88 and not p.is_ladder_climbing and p.global_position.y>=c.y+summit-.2:
			break
	Input.action_release(&"move_forward")
	await _ticks(23)
	_check(mounted and positive_motion,"physical forward input mounts ladder and reports upward movement")
	_check(p.is_on_floor() and p.global_position.y>=c.y+summit-.3 and p.global_position.z<c.z+9.0,
		"actual player climbed 30 floors and crested a solid summit: %s"%str(p.global_position-c))
	var boss = towers._bosses[id]
	_check(boss.active and boss.is_commander,"roof spawns and activates a recognized commander")
	boss.take_damage(10000.0)
	await _ticks(3)
	_check(claimed==[id] and towers.unlocked_ids()==[id],"only the summit commander unlocks and publishes one stable ID")
	Input.action_press(&"move_back")
	var negative_motion := false
	for tick in 950:
		await physics_frame
		negative_motion = negative_motion or p.ladder_climb_axis < -.65
		if p.global_position.y < ladder.global_position.y+.12:
			break
	Input.action_release(&"move_back")
	await _ticks(12)
	_check(negative_motion and p.is_on_floor() and p.global_position.y<c.y+.3,
		"same ladder descends to the physical apron with backward input: %s"%str(p.global_position-c))

	var arrival := towers.landing(id)
	_check(arrival!=Vector3.INF and arrival.y < c.y+1.0,"landing below the summit")
	p.relocate_player(apron+Vector3.UP*.21 if arrival==Vector3.INF else arrival)
	await _ticks(16)
	_check(p.is_on_floor() and absf(p.global_position.y-apron.y)<.1,"arrival apron physically supports player")
	towers.set_unlocked([str(id),"invalid"])
	towers.update_view(c+Vector3(1000,0,0),true)
	await _ticks(5)
	towers.update_view(apron,true)
	_check(not towers._bosses.has(id) and towers.unlocked_ids()==[id],"loading unlock suppresses defeated boss in rebuilt tower")
	print("CRACKSHOT WAYPOINT TOWERS %s"%("PASS" if failures==0 else "FAIL"))
	quit(0 if failures==0 else 1)
