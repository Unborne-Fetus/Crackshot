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
	_check(records.size()==6,"six discoverable tower sites: %s"%str(records))
	var seen := {}
	for row in records:
		var p: Vector2 = row.map
		_check(world.fort_index_at(p)<0 and world.height_at(p)>World.WATER_LEVEL+1.0 and not seen.has(row.id) and not row.unlocked,"dry distinct stable locked point")
		seen[row.id]=true
	if records.is_empty():
		quit(1)
		return
	var floors: Array[int] = []
	for row in records:
		floors.append(row.floors)
	_check(floors == [12,16,20,24,27,30],"six varied floor counts, tallest 30")
	var id: StringName = records[-1].id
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
