extends SceneTree
const World := preload("res://scripts/open_world.gd")
const Towers := preload("res://scripts/waypoint_towers.gd")
const Player := preload("res://scripts/player.gd")
const SignFit := preload("res://scripts/physical_sign_fit.gd")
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
	_check(towers._live.has(added_id) and towers._live.size()<=3,
		"only nearby added towers stream in")
	var added_lift: Vector3 = towers._challenge_point(towers._items[added_id])
	_check(added_lift.y>added_apron.y+50.0 and towers._roofs.has(added_id)
		and not world.command_arena_active(),"physical new tower roof streams without spawning a guard")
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
	_check(claimed.is_empty() and not world.command_lift_target(apron).is_finite(),
		"no command arena access at the tower base")
	var hub: StaticBody3D = towers._live[id]
	var relay_label := hub.get_node("RelaySign") as Label3D
	var summit_label := hub.get_node("SummitChallenge") as Label3D
	_check(hub.has_node("RelaySignBack") and hub.has_node("SummitSignBack"),"both relay captions have fitted physical backing")
	var spine := hub.get_node("BeaconSpine") as MeshInstance3D
	var backing := hub.get_node("SummitSignBack") as MeshInstance3D
	var spine_front := (spine.transform*spine.get_aabb()).end.z
	var backing_face := (backing.transform*backing.get_aabb()).end.z
	_check(backing_face>spine_front+.09 and summit_label.position.z>backing_face+.010,
		"the actual spine and backing cannot obscure center letters from the summit deck")
	for caption: Label3D in [relay_label,summit_label]:
		var size := SignFit.dimensions(caption)
		var area: Vector2 = caption.get_meta(&"sign_safe_area",Vector2.ZERO)
		_check(size.x<=area.x+.001 and size.y<=area.y+.001,"locked relay caption fits without truncation")
	var ladder := hub.get_node("RelayLadder") as Marker3D
	var ground_guide: Dictionary = towers.nearest_command_guide(apron)
	_check(ground_guide.get("climb",false) and (ground_guide.get("target",Vector3.INF) as Vector3).distance_to(apron)<.01
		and float(ground_guide.get("height",0.0))>100.0,"ground guide explicitly sends players to the ladder")
	var summit_guide: Dictionary = towers.nearest_command_guide(towers._challenge_point(rec))
	_check(not summit_guide.get("climb",true) and summit_guide.get("title","").contains("SUMMIT ARENA"),"on the roof the guide leads directly into the open arena")
	_check(hub.has_node("MonolithicRelayShell") and hub.has_node("RelayShellCollision0") and hub.has_node("RelayShellCollision1")
		and hub.has_node("EmbossedSkinPanels") and hub.has_node("VerticalConduit"),"one continuous detailed tower shares its solid shell and trim")
	for child: Node in hub.get_children():
		_check(not child.name.begins_with("ServiceFloor") and not child.name.begins_with("LadderRest")
			and child.name!="LadderMarkers","obsolete ladder cubes and intermediate landings are gone")
	var saved_old_floor := c+Vector3(2,15,6)
	_check(towers.recover_interior_checkpoint(saved_old_floor).distance_to(apron)<.1,
		"legacy checkpoint stranded on a removed deck returns to apron")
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
	var crest: Vector3 = p.global_position
	var room := hub.get_node("SummitArena") as Node3D
	_check(not world.command_arena_active() and not room.has_node("Roof") and room.has_node("Deck"),
		"ladder crest is a real open-air floor, gated until the player steps inward")
	await _walk(p,&"move_forward",0.0,c.z+4.8,false,false)
	var landing := p.global_position
	_check(world.command_arena_active() and world.active_relay_room()==room and not world.command_arena_is_enclosed()
		and absf(landing.y-(c.y+summit))<.27,
		"walking straight ahead starts the summit duel without relocation")
	var boss = world._commander
	_check(is_instance_valid(boss) and boss.is_commander,"summit challenge spawns a recognized commander")
	# Real damage/phase progression is exercised in waypoint_combat.gd.
	# This fixture checks reward wiring after the combat gate.
	boss._arena_stage = 2
	boss._arena_exposed = 1.0
	var drop_source: Vector3 = boss.global_position+Vector3.UP*.78
	boss.take_damage(10000.0)
	await _ticks(3)
	_check(claimed.is_empty() and towers.unlocked_ids().is_empty() and id in towers.pending_ids(),"defeating the guard arms the terminal but does not unlock travel")
	var kiosk := room.get_node("SummitLinkTerminal") as StaticBody3D
	var front := kiosk.to_global(Vector3(0,.05,1.34))
	p.relocate_player(front)
	await _ticks(8)
	_check(p.is_on_floor() and towers.terminal_prompt(front)=="Retrieve the security keycard"
		and not towers.start_terminal(p),"grounded terminal still requires the defeated commander's card")
	var card := room.get_node_or_null("DroppedSecurityKeycard") as Node3D
	_check(is_instance_valid(card),"the real defeated commander drops a physical card")
	if is_instance_valid(card):
		var visual := card.get_node("KeycardVisual") as Node3D
		var marker := card.get_node("CardMarker") as Label3D
		_check(visual.global_position.distance_to(drop_source)<1.8 and not marker.visible,
			"the visible keycard ejects from the defeated guard before the pickup marker appears")
		await _ticks(43)
		_check(visual.position.length()<.01 and marker.visible,
			"the animated card settles at the protected pickup position")
		p.relocate_player(card.global_position)
		await _ticks(8)
		_check(towers.terminal_prompt(p.global_position)=="Pick up security keycard"
			and towers.start_terminal(p) and towers.dropped_cards().is_empty(),"pick up the real card exactly once")
	p.relocate_player(front)
	await _ticks(8)
	_check(towers.terminal_prompt(front)=="Swipe security keycard" and towers.start_terminal(p),
		"grounded player swipes the collected card at the real terminal")
	for phase: String in ["Tune relay channel","Transmit relay code"]:
		await _ticks(65)
		_check(claimed.is_empty() and towers.terminal_prompt(front)==phase,
			"terminal waits for explicit input to "+phase.to_lower())
		_check(towers.start_terminal(p),"accept the pending relay step")
	await _ticks(60)
	_check(claimed==[id] and towers.unlocked_ids()==[id],"finishing the handshake claims the stable post-fight ID")
	for caption: Label3D in [relay_label,summit_label]:
		if is_instance_valid(caption):
			var size := SignFit.dimensions(caption)
			var area: Vector2 = caption.get_meta(&"sign_safe_area",Vector2.ZERO)
			_check(caption.text.contains("RELAY ONLINE") and size.x<=area.x+.001 and size.y<=area.y+.001,"unlocked caption refits to its authored size")
	_check(not world.command_lift_target(landing).is_finite() and not world.command_arena_active() and is_instance_valid(room),
		"clearing the fight retains the physical roof and opens ordinary return by ladder")
	p.relocate_player(crest)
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

	_check(towers.landing(&"invalid")==Vector3.INF,"unknown waypoint cannot be a travel destination")
	towers.set_unlocked([id,added_id])
	for travel_id: StringName in [id,added_id]:
		var travel_row: Dictionary = towers._items[travel_id]
		var expected_summit := towers._center(travel_row).y+towers.summit_height(travel_row)
		var arrival := towers.landing(travel_id)
		_check(arrival.is_finite() and absf(arrival.y-expected_summit-.21)<.001,
			"unlocked relay arrival is above the summit deck: %s"%travel_id)
		if not arrival.is_finite():
			continue
		p.relocate_player(arrival)
		await _ticks(24)
		_check(p.is_on_floor() and absf(p.global_position.y-expected_summit)<.1,
			"summit deck physically supports the arriving player: %s"%travel_id)
	p.relocate_player(apron)
	await _ticks(2)
	towers.set_unlocked([str(id),"invalid"])
	towers.update_view(c+Vector3(1000,0,0),true)
	await _ticks(5)
	towers.update_view(apron,true)
	_check(not world.command_arena_active() and towers.nearest_command_guide(apron).is_empty() and towers.unlocked_ids()==[id],"loading unlock suppresses defeated boss in rebuilt tower")
	towers.update_summit_encounter(towers._challenge_point(rec),true)
	_check(not world.command_arena_active(),"re-entering unlocked rooftop cannot respawn its guard")
	# Marked v553 Ghostlight Stoop frame: the center of RELAY ONLINE
	# appeared through the spine. Trace that exact eye-to-caption line.
	var report_mark := Vector3(-.77,96.01,-6888.75)
	towers.set_unlocked([id,Towers.GHOSTLIGHT])
	towers.update_view(report_mark,true)
	var reported_hub := towers._live.get(Towers.GHOSTLIGHT) as Node3D
	_check(is_instance_valid(reported_hub),"marked position loads the Ghostlight summit")
	if is_instance_valid(reported_hub):
		var reported_label := reported_hub.get_node("SummitChallenge") as Label3D
		var reported_spine := reported_hub.get_node("BeaconSpine") as MeshInstance3D
		var sight_from := reported_spine.to_local(report_mark+Vector3.UP*Player.EYE_STANDING)
		var sight_into := reported_spine.to_local(reported_label.global_position)
		_check(reported_label.text=="RELAY ONLINE" and reported_label.global_position.distance_to(report_mark)<5.0
			and reported_spine.get_aabb().intersects_segment(sight_from,sight_into)==null,
			"the exact Ghostlight report line no longer intersects the spine")
	print("CRACKSHOT WAYPOINT TOWERS %s"%("PASS" if failures==0 else "FAIL"))
	quit(0 if failures==0 else 1)
