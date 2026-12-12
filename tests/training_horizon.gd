extends SceneTree
const RAMP_BASE := preload("res://scripts/meridian_base.gd")
const Game := preload("res://main.tscn")
const Arena := preload("res://scripts/arena.gd")
const Graphics := preload("res://scripts/graphics_preferences.gd")
const RelayAudio := preload("res://scripts/field_audio.gd")
var misses := 0

func _initialize() -> void:
	call_deferred("_run")

func _check(ok: bool,note: String) -> void:
	if not ok:
		misses += 1
		printerr("CRACKSHOT TRAINING HORIZON FAIL: ",note)


func _check_drill_layout(space: PhysicsDirectSpaceState3D,room: Node3D,actors: Array,expected_count: int,spacing: float,excluded: Array[RID]) -> void:
	_check(actors.size()==expected_count,"drill retains its expected mannequin count")
	var capsule := CapsuleShape3D.new()
	capsule.radius = .32
	capsule.height = 1.6
	var query := PhysicsShapeQueryParameters3D.new()
	query.shape = capsule
	query.collision_mask = 1
	query.exclude = excluded
	var spots := PackedVector2Array()
	for actor: CharacterBody3D in actors:
		var local := room.to_local(actor.global_position)
		var spot := Vector2(local.x,local.z)
		for other: Vector2 in spots:
			_check(spot.distance_to(other)>=spacing,"mannequins remain separated in "+String(room.name))
		spots.append(spot)
		query.transform = Transform3D(Basis.IDENTITY,room.to_global(Vector3(local.x,.91,local.z)))
		_check(space.intersect_shape(query).is_empty(),"mannequin spawn remains clear of solid room cover")

func _check_tutorial_exit_cue(space: PhysicsDirectSpaceState3D,hub: Node3D,room: Node3D,excluded: Array[RID]) -> void:
	var cue := room.get_node_or_null("TutorialExitCaption") as Label3D
	var pad_cues := 0
	for label: Node in room.get_children():
		if label is Label3D and label.text=="BACK TO HUB" and label.position.distance_to(Vector3(8.2,2.56,4.4))<1.0:
			pad_cues += 1
	_check(pad_cues==1,"the actual return pad keeps its separate Back to Hub cue")
	var transom := hub.get_node_or_null("PortTraining/TutorialPortalTransom") as MeshInstance3D
	_check(cue!=null and cue.text=="ATRIUM EXIT" and transom!=null,"tutorial return cue has its existing opening and transom")
	if cue==null or transom==null:
		return
	var fit := preload("res://scripts/physical_sign_fit.gd").dimensions(cue)
	var left := hub.global_basis.x.normalized()
	var face_at := hub.to_local(cue.global_position)
	var transom_at := hub.to_local(transom.global_position)
	_check(cue.global_basis.z.dot(-left)>.999 and not cue.double_sided and not cue.no_depth_test
		and absf(face_at.z-transom_at.z)<.01 and absf(transom_at.x-face_at.x-.28)<.01,
		"one-sided tutorial return cue faces the indoor approach and sits just ahead of its actual transom")
	for station_x: float in [-96.0,-94.0,-91.0]:
		for station_z: float in [59.4,60.0,61.0]:
			var eye: Vector3 = hub.to_global(Vector3(station_x,12.63,station_z))
			_check((eye-cue.global_position).dot(cue.global_basis.z)>0.0,
				"normal standing return approach sees the front of its directional lettering")
			for f: Vector2 in [Vector2(-.42,-.42),Vector2(.42,-.42),Vector2.ZERO,Vector2(-.42,.42),Vector2(.42,.42)]:
				var letter: Vector3 = cue.to_global(Vector3(f.x*fit.x,f.y*fit.y,0))
				var sight := PhysicsRayQueryParameters3D.create(eye,letter,1,excluded)
				var face := PhysicsRayQueryParameters3D.create(eye,letter+left*.12,1,excluded)
				var backing := space.intersect_ray(face)
				_check(space.intersect_ray(sight).is_empty() and not backing.is_empty()
					and String(backing.collider.name).begins_with("TutorialPortalTransomBody"),
					"existing portal trim does not hide the return lettering and the glazing remains its backing")
	for lane_z: float in [59.5,60.0,61.0]:
		for height: float in [.35,1.05,1.63]:
			var start: Vector3 = hub.to_global(Vector3(-90.0,11.0+height,lane_z))
			var finish: Vector3 = hub.to_global(Vector3(-83.0,11.0+height,lane_z))
			_check(space.intersect_ray(PhysicsRayQueryParameters3D.create(start,finish,1,excluded)).is_empty(),
				"physical opening still permits ordinary pedestrian return travel at each height")

func _tap_tutorial_key(code: Key) -> void:
	for down in [true,false]:
		var key := InputEventKey.new()
		key.keycode = code
		key.physical_keycode = code
		key.pressed = down
		Input.parse_input_event(key)
		await process_frame

func _check_tutorial_relay(g: Node,room: Node3D) -> void:
	var arena: Node3D = g.arena
	var player: CharacterBody3D = g.player
	var terminal := room.get_node_or_null("PortRelayPracticeDisplay") as Label3D
	_check(terminal!=null and terminal.text.contains("PRESS X TO TUNE"),"relay practice starts with an offline, visible operation")
	if terminal==null:
		return
	var panel := room.to_global(Arena.TUTORIAL_RELAY_LOCAL)
	var source := room.to_global(Arena.TUTORIAL_RELAY_LOCAL+Vector3.BACK*.12)
	RelayAudio.allow_headless_preview = true
	_check(not is_instance_valid(arena._tutorial_relay_voice),"relay is quiet until the first successful action")
	var start := room.to_global(Vector3(1.10,.06,-7.82))
	var far := room.to_global(Vector3(1.10,.06,-5.30))
	player.relocate_player(far)
	player.look_at(Vector3(panel.x,far.y,panel.z))
	await physics_frame
	await _tap_tutorial_key(KEY_X)
	_check(arena._tutorial_relay_stage==0,"normal USE from outside the stand-off range does not advance the protocol")
	player.relocate_player(start)
	player.look_at(start+room.global_basis.z)
	await physics_frame
	await _tap_tutorial_key(KEY_X)
	_check(arena._tutorial_relay_stage==0 and not is_instance_valid(arena._tutorial_relay_voice),
		"none of the rejected inputs plays a practice cue")
	player.look_at(Vector3(panel.x,start.y,panel.z))
	arena.set_port_touch_guide(true)
	_check(terminal.text.contains("TAP USE TO TUNE"),"touch relay panel shows the actual USE button")
	arena.set_port_touch_guide(false)
	g._sync_zone()
	for i in 5:
		await physics_frame
	g._autosave_elapsed = 0.0
	var save_before: Dictionary = g._campaign.duplicate(true)
	var unlocks_before: Array = g.waypoint_towers.unlocked_ids().duplicate()
	var pending_before: Array = g.waypoint_towers.pending_ids().duplicate()
	g._lift_poll = 0.0
	g._tick_lift_hint(0.0)
	_check(g.lift_hint.visible and g.lift_hint.text.ends_with("Tune training relay"),"normal gameplay displays the current USE prompt")
	await _tap_tutorial_key(KEY_X)
	_check(arena._tutorial_relay_stage==1 and terminal.text.contains("PRESS X TO SEND")
		and g.lift_hint.text.ends_with("Transmit practice signal"),"first X tunes locally and shows the next step")
	var tune := arena._tutorial_relay_voice as AudioStreamPlayer3D
	_check(is_instance_valid(tune) and tune.get_parent()==room and tune.global_position.distance_to(source)<.01
		and tune.bus==&"SFX" and is_equal_approx(tune.max_distance,6.0)
		and tune.stream==RelayAudio.sample(&"practice_relay_tune") and tune.playing,
		"first action plays the actual directional tone at the physical panel on the effects bus")
	# No auto-advance from waiting, releasing, or an OS key repeat.
	var repeat := InputEventKey.new()
	repeat.keycode = KEY_X
	repeat.physical_keycode = KEY_X
	repeat.pressed = true
	repeat.echo = true
	Input.parse_input_event(repeat)
	await process_frame
	_check(arena._tutorial_relay_stage==1 and arena._tutorial_relay_voice==tune,
		"key repeat cannot transmit the drill or trigger another tone")
	await _tap_tutorial_key(KEY_X)
	_check(terminal.text.contains("ACKNOWLEDGED") and not g.lift_hint.visible,
		"a second X visibly transmits the practice signal without replacing other prompts")
	var ack := arena._tutorial_relay_voice as AudioStreamPlayer3D
	_check(is_instance_valid(ack) and ack.global_position.distance_to(source)<.01
		and ack.stream==RelayAudio.sample(&"practice_relay_ack") and ack.playing
		and not is_instance_valid(tune), "transmission plays a distinct reply and replaces the tuning cue")
	await _tap_tutorial_key(KEY_X)
	_check(arena._tutorial_relay_stage==2 and arena._tutorial_relay_voice==ack and g._campaign==save_before
		and g.waypoint_towers.unlocked_ids()==unlocks_before and g.waypoint_towers.pending_ids()==pending_before,
		"completed drill is inert and never writes a save or touches the real relays")
	arena.reset_zone(Arena.RangeId.TUTORIAL)
	_check(not is_instance_valid(arena._tutorial_relay_voice) and (not is_instance_valid(ack) or not ack.playing),
		"reset silences the cue immediately and clears its handle")
	RelayAudio.allow_headless_preview = false
	if misses==0:
		print("PORT RELAY AUDIO PASS: local tune and acknowledgement, silent rejected and repeat inputs, reset")

func _look_at_practice_mark(player: CharacterBody3D, mark: Vector3) -> void:
	var feet := player.global_position
	player.look_at(Vector3(mark.x,feet.y,mark.z))
	var ray: Vector3 = mark-player.camera.global_position
	var pitch := atan2(ray.y,Vector2(ray.x,ray.z).length())
	player._apply_look_angles(Vector2(0,player._pitch-pitch))

func _check_tutorial_light(g: Node,room: Node3D) -> void:
	var arena: Node3D = g.arena
	var player: CharacterBody3D = g.player
	var status := room.get_node_or_null("PortLightPracticeDisplay") as Label3D
	_check(status!=null and status.text.contains("LIGHT THE MARK"),"optional light exercise starts unconfirmed")
	if status==null:
		return
	var utility := preload("res://scripts/field_utility.gd")
	var mark := room.to_global(Arena.TUTORIAL_LIGHT_MARK)
	var feet := room.to_global(Vector3(Arena.TUTORIAL_LIGHT_MARK.x,.07,-5.8))
	player.relocate_player(feet)
	for i in 5:
		await physics_frame
	var space := room.get_world_3d().direct_space_state
	for corner: Vector2 in [Vector2(-1.61,-.34),Vector2(1.61,-.34),Vector2(-1.61,.34),Vector2(1.61,.34)]:
		var local: Vector3 = Arena.TUTORIAL_LIGHT_PANEL+Vector3(corner.x,corner.y,0)
		var witness := PhysicsRayQueryParameters3D.create(room.to_global(local+Vector3.BACK*.16),
			room.to_global(local+Vector3.FORWARD*.75),1,[player.get_rid()])
		_check(not space.intersect_ray(witness).is_empty(),"all plaque corners are backed by the real bulkhead")
	# Set only the starting test preference, then toggle through the live
	# keyboard dispatch; the practice station must not re-equip anything.
	g._utility_selected = utility.FLASHLIGHT
	_check(not g._utility_light.visible,"flashlight is initially off")
	_look_at_practice_mark(player,mark)
	for i in 30:
		await physics_frame
	_check(not arena._tutorial_light_done,"looking at the mark with the light switched off never counts")
	var save_before: Dictionary = g._campaign.duplicate(true)
	g._autosave_elapsed = 0.0
	_look_at_practice_mark(player,mark+Vector3.RIGHT*1.65)
	await _tap_tutorial_key(KEY_E)
	for i in 30:
		await physics_frame
	_check(g._utility_light.visible and not arena._tutorial_light_done,"actual E tap enables the light; pointing away does not count")
	_look_at_practice_mark(player,mark)
	for i in 9:
		await physics_frame
	_check(arena._tutorial_light_focus>.05 and not arena._tutorial_light_done,"a brief on-target beam begins but does not complete the task")
	_look_at_practice_mark(player,mark+Vector3.RIGHT*1.65)
	for i in 3:
		await physics_frame
	_check(is_zero_approx(arena._tutorial_light_focus),"keeping the mark lit requires uninterrupted focus")
	_look_at_practice_mark(player,mark)
	for i in 30:
		await physics_frame
	_check(status.text=="MARK CONFIRMED" and g._campaign==save_before and g._utility_selected==utility.FLASHLIGHT,
		"the live light completes locally without mutating equipment preference or saving")
	await _tap_tutorial_key(KEY_E)
	_check(not g._utility_light.visible and arena._tutorial_light_done,"ordinary E can stow the light without undoing local practice")

func _check_tutorial_atlas(g: Node,room: Node3D) -> void:
	var arena: Node3D = g.arena
	var player: CharacterBody3D = g.player
	var status := room.get_node_or_null("PortAtlasPracticeDisplay") as Label3D
	var atlas_hint := room.get_node("PortAtlasPracticeHint") as Label3D
	var light_hint := room.get_node("PortLightPracticeHint") as Label3D
	_check(atlas_hint.text=="PRESS M, THEN LEFT OR RIGHT" and light_hint.text=="HOLD E: SELECT FLASHLIGHT",
		"practice panels show the actual desktop controls")
	_check(status!=null and status.text=="HIGHLIGHT A WAYPOINT","map exercise starts with a clear instruction")
	if status==null:
		return
	player.relocate_player(room.to_global(Vector3(.5,.07,-6.2)))
	await physics_frame
	g._sync_zone()
	await _tap_tutorial_key(KEY_M)
	await _tap_tutorial_key(KEY_RIGHT)
	await _tap_tutorial_key(KEY_M)
	_check(arena._tutorial_atlas_stage==0 and not g.atlas.visible,"ordinary map use away from the exercise does not register")
	player.relocate_player(room.to_global(Vector3(Arena.TUTORIAL_ATLAS_PANEL.x,.07,-7.75)))
	for i in 5:
		await physics_frame
	g._sync_zone()
	_check(player.is_on_floor() and g.current_range==Arena.RangeId.TUTORIAL,"tutorial atlas practice has a grounded standing position")
	for corner: Vector2 in [Vector2(-1.58,-.34),Vector2(-1.58,.34),Vector2(1.58,.34),Vector2(1.58,-.34)]:
		var mark := Arena.TUTORIAL_ATLAS_PANEL+Vector3(corner.x,corner.y,0)
		var query := PhysicsRayQueryParameters3D.create(room.to_global(mark+Vector3.BACK*.17),
			room.to_global(mark+Vector3.FORWARD*1.50),1,[player.get_rid()])
		_check(not room.get_world_3d().direct_space_state.intersect_ray(query).is_empty(),"atlas panel edges have physical backing")
	await _tap_tutorial_key(KEY_M)
	await _tap_tutorial_key(KEY_M)
	_check(arena._tutorial_atlas_stage==0,"opening and closing without highlighting a marker earns no credit")
	g._autosave_elapsed=0.0
	var campaign: Dictionary = g._campaign.duplicate(true)
	var pin: Dictionary = g.atlas.checkpoint_pin().duplicate(true)
	var unlocked: Array = g.waypoint_towers.unlocked_ids().duplicate()
	var before := player.global_position
	await _tap_tutorial_key(KEY_M)
	await _tap_tutorial_key(KEY_RIGHT)
	_check(g.atlas.visible and arena._tutorial_atlas_stage==1 and status.text.contains("NO TRAVEL"),"real keyboard waypoint focus advances practice")
	await _tap_tutorial_key(KEY_M)
	_check(not g.atlas.visible and arena._tutorial_atlas_stage==2 and status.text=="WAYPOINT FOUND","closing the real Atlas confirms practice")
	_check(g._campaign==campaign and g.atlas.checkpoint_pin()==pin and g.waypoint_towers.unlocked_ids()==unlocked
		and player.global_position.distance_to(before)<.20,"atlas practice never travels, pins, unlocks, or saves")

	# Exercise the absolute input that Godot dispatches for a map tap.
	arena._tutorial_atlas_stage = 0
	arena._update_port_tutorial_atlas_practice()
	g.touch_mode = true
	_check(atlas_hint.text=="TAP MAP, THEN TAP A WAYPOINT" and light_hint.text=="HOLD TOOLS: SELECT FLASHLIGHT",
		"practice panels show the actual touchscreen controls")
	for hint: Label3D in [atlas_hint,light_hint]:
		var size := preload("res://scripts/physical_sign_fit.gd").dimensions(hint)
		_check(size.x<hint.get_meta(&"sign_safe_area").x and size.y<=.201,
			"the longer touch cues fit their solid plates")
	var touch_skills := ["LEFT STICK", "TAP SWAP", "TAP SUPER", "TAP MAP", "OPTICS THEN ZOOM", "PLAYTEST REPORT"]
	for i in touch_skills.size():
		var card := arena.tutorial_room.get_node("CoreTutorialBody%d"%i) as Label3D
		var extent := preload("res://scripts/physical_sign_fit.gd").dimensions(card)
		_check(card.text.contains(touch_skills[i]) and extent.x<=3.451 and extent.y<=.681,
			"active touchscreen guide names its real controls and fits card %d"%i)
	var near_bar := arena.tutorial_room.get_node("PortLowBarNearCaption") as Label3D
	var far_bar := arena.tutorial_room.get_node("PortLowBarFarCaption") as Label3D
	_check(near_bar.text=="HOLD SLIDE TO CROUCH" and near_bar.text==far_bar.text,
		"both sides of the low bar teach the touch crouch control")
	var ledge_cue := arena.tutorial_room.get_node("PortMantleCaption") as Label3D
	var cue_extent := preload("res://scripts/physical_sign_fit.gd").dimensions(ledge_cue)
	_check(ledge_cue.text=="STICK FORWARD + HOLD JUMP" and cue_extent.x<=1.541 and cue_extent.y<=.181
		and not ledge_cue.no_depth_test, "touch mantle cue names the onscreen stick and jump, and fits the actual ledge")
	g._touch_map_button()
	var marker: Vector2 = g.atlas.get_global_transform_with_canvas()*g.atlas._waypoint_screen(
		g.atlas._waypoints[0],g.atlas._map_rect())
	for down: bool in [true,false]:
		var tap := InputEventMouseButton.new()
		tap.position = marker
		tap.global_position = marker
		tap.button_index = MOUSE_BUTTON_LEFT
		tap.pressed = down
		root.push_input(tap,true)
		await process_frame
	_check(arena._tutorial_atlas_stage==1 and status.text.begins_with("TAP CLOSE") and not g.atlas.travel_loading,
		"touch map waypoint tap highlights safely instead of traveling")
	g._touch_map_button()
	_check(arena._tutorial_atlas_stage==2 and not g.atlas.visible and g._campaign==campaign
		and g.atlas.checkpoint_pin()==pin and player.global_position.distance_to(before)<.20,
		"touch MAP and CLOSE complete the same practice without mutating the run")
	var move_card := arena.tutorial_room.get_node("CoreTutorialBody0") as Label3D
	g._toggle_control_changed(true,&"crouch")
	_check(near_bar.text=="TAP SLIDE TO TOGGLE CROUCH" and near_bar.text==far_bar.text
		and move_card.text.contains("TAP SLIDE TO TOGGLE CROUCH"), "touch signs update when crouch latches on tap")
	var sign_fit := preload("res://scripts/physical_sign_fit.gd")
	var near_extent: Vector2 = sign_fit.dimensions(near_bar)
	var move_extent: Vector2 = sign_fit.dimensions(move_card)
	_check(near_extent.x<=1.961 and near_extent.y<=.191 and move_extent.x<=3.451 and move_extent.y<=.681,
		"toggle instructions fit the physical signs")
	g.touch_mode = false
	_check(near_bar.text=="CTRL / C TO TOGGLE CROUCH" and near_bar.text==far_bar.text
		and move_card.text.contains("CTRL / C TOGGLE CROUCH"), "desktop signs respect the same toggle preference")
	g._toggle_control_changed(false,&"crouch")
	_check((arena.tutorial_room.get_node("CoreTutorialBody0") as Label3D).text.contains("Q DASH")
		and near_bar.text=="CTRL / C TO CROUCH" and ledge_cue.text=="HOLD JUMP + FORWARD TO TOP OUT",
		"returning to desktop restores the original guides and the ledge cue")

func _check_port_ladder(g: Node,room: Node3D) -> void:
	var arena: Node3D = g.arena
	var player: CharacterBody3D = g.player
	var foot := Arena.PORT_LADDER_AT
	_check(arena._port_ladder_caption.text.contains("HOLD W"),"keyboard ladder names the actual forward key")
	for side: float in [-1.0,1.0]:
		player.relocate_player(room.to_global(foot+Vector3(side*1.45,0,.95)))
		player.rotation.y = 0
		for i in 6:
			await physics_frame
		Input.action_press(&"move_forward")
		var ordinary := true
		for i in 25:
			await physics_frame
			ordinary = ordinary and player.relay_ladder_for_pose()==null
		Input.action_release(&"move_forward")
		_check(ordinary and player.is_on_floor(),"neighboring walking lanes do not attach to the practice ladder")
	player.relocate_player(room.to_global(foot+Vector3(0,0,.95)))
	player.rotation.y = 0
	for i in 7:
		await physics_frame
	g._autosave_elapsed = 0.0
	var campaign: Dictionary = g._campaign.duplicate(true)
	var climbed := false
	var climbs_with_caption := false
	var exited := false
	Input.action_press(&"move_forward")
	for i in 174:
		await physics_frame
		climbed = climbed or player.relay_ladder_for_pose()==arena._port_ladder
		climbs_with_caption = climbs_with_caption or (arena._port_ladder_stage==1 and arena._port_ladder_caption.text.contains("KEEP HOLDING W"))
		exited = exited or player.is_relay_ladder_exiting()
		if arena._port_ladder_stage==2:
			break
	Input.action_release(&"move_forward")
	_check(climbed and exited and player.is_on_floor() and arena._port_ladder_stage==2,
		"ordinary movement mounts the real ladder and dismounts onto its solid top")
	_check(climbs_with_caption,"ladder changes to the correct live instruction during a climb")
	_check(g._campaign==campaign and arena._port_ladder_caption.text=="LANDING REACHED","ladder practice completes without a save, test-mode shortcut, or unlock")


func _check_touch_port_ladder(g: Node,room: Node3D) -> void:
	const Mobile := preload("res://scripts/mobile_touch.gd")
	const Fit := preload("res://scripts/physical_sign_fit.gd")
	var arena: Node3D = g.arena
	var player: CharacterBody3D = g.player
	var caption: Label3D = arena._port_ladder_caption
	var pad := Mobile.new()
	g.add_child(pad)
	g.touch_controls = pad
	pad.setup(player,Callable(),Callable(),g.arsenal)
	g.touch_mode = true
	pad.set_mode(true,false,true)
	var fit := Fit.dimensions(caption)
	_check(caption.text.contains("PUSH LEFT STICK UP") and fit.x<=2.681 and fit.y<=.241
		and not caption.no_depth_test,"touch ladder names the real control on the same fitted plaque")
	player.relocate_player(room.to_global(Arena.PORT_LADDER_AT+Vector3(0,0,.95)))
	player.rotation.y = 0.0
	for i in 7: await physics_frame
	var campaign: Dictionary = g._campaign.duplicate(true)
	var start: Vector2 = pad._stick_center
	var up := Vector2.UP*float(pad._stick_radius)
	pad.button_touch(51,start,true)
	pad.drag_touch(51,start+up,up)
	var prompted := false
	for i in 174:
		await physics_frame
		prompted = prompted or (arena._port_ladder_stage==1 and caption.text.contains("KEEP STICK UP"))
		if arena._port_ladder_stage==2: break
	pad.button_touch(51,start+up,false)
	_check(prompted and arena._port_ladder_stage==2 and player.is_on_floor() and caption.text=="LANDING REACHED"
		and g._campaign==campaign,"touch movement climbs the actual ladder without saving or changing progress")
	if prompted and arena._port_ladder_stage==2:
		print("PORT TUTORIAL LADDER: touch stick completed the physical climb and landing")
	g.touch_mode = false
	pad.set_mode(false,false)
	g.touch_controls = null
	pad.queue_free()
	await process_frame


func _check_touch_handling(g: Node,room: Node3D,board: Label3D) -> void:
	const Mobile := preload("res://scripts/mobile_touch.gd")
	var pad := Mobile.new()
	g.add_child(pad)
	g.touch_controls = pad
	pad.setup(g.player,Callable(),Callable(),g.arsenal)
	g.arsenal.select_weapon(3)
	g.arsenal.touch_input=true
	g.touch_mode=true
	pad.set_mode(true,false)
	for i in 5:
		await process_frame
	var fit := preload("res://scripts/physical_sign_fit.gd").dimensions(board)
	_check(board.text.contains("SWAP ○") and board.text.contains("AIM ○") and board.text.contains("LOAD ○")
		and fit.x<=7.221 and fit.y<=.461 and not board.no_depth_test,
		"touch handling starts fresh, fits the sign and names the available controls")
	# In the current layout everyone starts with the motorcycle. The
	# legacy fixture instead proves the starter-only rehearsal path.
	var kit_at: Vector2 = pad._regions[&"reward_cycle"][0]
	var rewards: Dictionary = g.commander_rewards.duplicate()
	var campaign: Dictionary = g._campaign.duplicate(true)
	var has_starter_bike := is_instance_valid(g.main_fortress)
	var expected_kit: Array[StringName] = [&""]
	if has_starter_bike:
		expected_kit.append(&"motorcycle")
	_check(g._unlocked_gear()==expected_kit and pad._hit(kit_at)==&"reward_cycle",
		"touch rookies can reach the Kit practice with only their starting gear")
	g.arena._tutorial_field_flags &= ~2
	g.arena._update_port_tutorial_field_practice()
	pad.button_touch(44,kit_at,true)
	_check(g._gear_held_since>=0,"holding the actual KIT control starts the ordinary gear gesture")
	g._update_gear_hold(g._gear_held_since+1000)
	await process_frame
	await process_frame
	var lab := room.get_node("PortFieldPractice") as Label3D
	var lab_fit := preload("res://scripts/physical_sign_fit.gd").dimensions(lab)
	_check(lab.text.contains("MAP ") and lab.text.contains("OPTICS ") and not "GEAR WHEEL" in lab.text and lab_fit.x<=8.351 and lab_fit.y<=.461 and not lab.no_depth_test,
		"touch field lab matches the actual MAP/KIT/OPTICS controls and fits the same sign")
	_check(g.gear_wheel.visible and lab.text.contains("HOLD KIT ✓"),
		"touch KIT opens the real wheel and credits field practice")
	pad.button_touch(44,kit_at,false)
	await process_frame
	_check(not g.gear_wheel.visible and g.commander_rewards==rewards and g._campaign==campaign,
		"releasing KIT closes the wheel without changing progress or granting gear")
	pad.set_mode(true,false)
	_check((pad._hit(kit_at)==&"reward_cycle")==has_starter_bike,
		"outside practice KIT appears only in the layout with the starter bike")
	var start_slot: int = g.arsenal.slot
	var swap_at: Vector2 = pad._regions[&"cycle_weapon"][0]
	pad.button_touch(40,swap_at,true)
	pad.button_touch(40,swap_at,false)
	for i in 5:
		await physics_frame
		await process_frame
	_check(g.arsenal.slot!=start_slot and board.text.contains("SWAP ✓"),"the real SWAP control credits the touch board")
	var aim_at: Vector2 = pad._regions[&"aim"][0]
	pad.button_touch(41,aim_at,true)
	for i in 6:
		await process_frame
	pad.button_touch(41,aim_at,false)
	_check(board.text.contains("AIM ✓"),"the real AIM control credits the touch board")
	var load_at: Vector2 = pad._regions[&"reload"][0]
	var slot_now: int = g.arsenal.slot
	pad.button_touch(42,load_at,true)
	for i in 6:
		await physics_frame
		await process_frame
	pad.button_touch(42,load_at,false)
	await physics_frame
	_check(board.text.contains("LOAD ○"),"tapping LOAD with full equipment does not count")
	g.arsenal.magazines[slot_now]-=1
	pad.button_touch(43,load_at,true)
	for i in 10:
		await physics_frame
		await process_frame
	pad.button_touch(43,load_at,false)
	_check(board.text.contains("LOAD ✓") and room.has_node("PortControlsPractice"),"the real LOAD control credits accepted practice")
	g.touch_mode=false
	g.arsenal.touch_input=false
	_check(lab.text.contains("ATLAS ") and lab.text.contains("GEAR WHEEL ✓") and lab.text.contains("BINOCS ") and not "HOLD KIT" in lab.text,
		"desktop field names return without clearing earned field practice")
	_check(board.text.contains("WHEEL ✓") and board.text.contains("INSPECT ✓") and not board.text.contains("SWAP"),
		"switching back restores independent desktop milestones")
	pad.set_mode(false,false)
	g.touch_controls=null
	pad.queue_free()
	await process_frame


func _check_practice_board(g: Node,room: Node3D) -> void:
	var arena: Node3D = g.arena
	var player: CharacterBody3D = g.player
	var board := room.get_node_or_null("PortMovementPractice") as Label3D
	_check(board!=null and board.text.contains("AIR JUMP ○") and board.text.contains("CLIMB ○"),
		"optional practice starts with uncompleted movements on the real board")
	if board==null:
		return
	var field := room.get_node_or_null("PortFieldPractice") as Label3D
	_check(field!=null and field.text.contains("GEAR WHEEL ○"),"the field lab starts with its own optional controls")
	var fit := preload("res://scripts/physical_sign_fit.gd").dimensions(board)
	_check(fit.x<6.35 and fit.y<.46 and not board.no_depth_test,"practice text fits the physical tutorial fascia")
	g._start(false)
	var training := room.to_global(Vector3(.7,.08,2.5))
	player.relocate_player(training)
	arena.set_ai_active(false)
	for i in 10:
		await physics_frame
	_check(arena.zone_at(player.global_position)==Arena.RangeId.TUTORIAL and player.is_on_floor(),
		"optional exercise is on the real Port Tutorial floor")
	Input.action_press("jump")
	for i in 10:
		await physics_frame
	Input.action_release("jump")
	await physics_frame
	_check(arena._tutorial_practice_flags==0,"ordinary jump alone does not pass the airborne repeat")
	Input.action_press("jump")
	for i in 5:
		await physics_frame
	Input.action_release("jump")
	_check(board.text.contains("AIR JUMP ✓"),"a second actual jump lights its practice milestone")
	Input.action_press("dash")
	for i in 6:
		await physics_frame
	Input.action_release("dash")
	_check(board.text.contains("DASH ✓"),"normal dash input lights its practice milestone")
	player.relocate_player(training)
	for i in 35:
		await physics_frame
	Input.action_press("move_forward")
	Input.action_press("sprint")
	for i in 22:
		await physics_frame
	Input.action_press("crouch")
	for i in 8:
		await physics_frame
	for action in ["move_forward","sprint","crouch"]:
		Input.action_release(action)
	_check(board.text.contains("SLIDE ✓"),"actual sprint-crouch credits the slide, not crouch alone")
	player.relocate_player(training)
	for i in 8:
		await physics_frame
	player.is_wall_climbing=true
	arena._track_port_tutorial_practice(training,Arena.RangeId.ATRIUM)
	_check(not board.text.contains("CLIMB ✓"),"a real movement flag from another room cannot advance this board")
	arena._track_port_tutorial_practice(training,Arena.RangeId.TUTORIAL)
	player.is_wall_climbing=false
	_check(board.text.contains("CLIMB ✓"),"observed climb is reflected without blocking play")
	g._sync_zone()
	g._set_atlas_open(true)
	await process_frame
	await process_frame
	_check(field!=null and field.text.contains("ATLAS ✓"),"opening the actual Atlas from the live tutorial credits the field board")
	g._set_atlas_open(false)
	g._set_binoculars(true)
	await process_frame
	await process_frame
	_check(field!=null and field.text.contains("BINOCS ✓"),"ordinary binoculars credit independent field practice")
	_check(field!=null and field.text.contains("OPTICS ZOOM ○"),"raising binoculars does not count as changing their zoom")
	var original_zoom: int = g._binoculars_step
	await _tap_tutorial_key(KEY_Z)
	_check(field!=null and field.text.contains("OPTICS ZOOM ✓") and g._binoculars_step!=original_zoom,
		"the ordinary Z key changes live binocular magnification and credits separate practice")
	g._set_binoculars(false)
	g._begin_gear_press(1_000)
	g._update_gear_hold(2_000)
	await process_frame
	await process_frame
	_check(field!=null and field.text.contains("GEAR WHEEL ✓"),"the ordinary hold gesture credits the gear selector")
	g._close_gear_wheel(false)
	g._begin_utility_press(1_000)
	g._update_utility_hold(2_000)
	await process_frame
	await process_frame
	_check(field!=null and field.text.contains("TOOLS ✓"),"the real field-tools picker completes the optional field lab")
	g._close_utility(false)
	var handling := room.get_node_or_null("PortControlsPractice") as Label3D
	_check(handling!=null and handling.text.contains("WHEEL ○"),"the third practice board starts empty")
	arena.record_port_controls_practice(arena.spawn_point,7)
	_check(arena._tutorial_controls_flags==0,"handling outside the tutorial cannot count")
	g._begin_wheel_press(1_000)
	g._update_wheel_hold(2_000)
	await process_frame
	await process_frame
	_check(handling!=null and handling.text.contains("WHEEL ✓"),"ordinary equipment wheel opens and credits the handling board")
	g._close_weapon_wheel(false)
	Input.action_press("aim")
	for i in 5:
		await process_frame
	Input.action_release("aim")
	await process_frame
	await process_frame
	_check(handling!=null and handling.text.contains("AIM ✓"),"live aim credits the handling board")
	_check(g.arsenal.inspect_weapon(),"ordinary inspect can start in the tutorial")
	await process_frame
	await process_frame
	_check(handling!=null and handling.text.contains("INSPECT ✓") and arena._tutorial_controls_flags==7,
		"independent inspection practice completes the board without clearing the drill")
	await _check_touch_handling(g,room,handling)
	_check(not board.text.contains("CROUCH ✓"),"ordinary crouch and the slide elsewhere do not pass the low-bar drill")
	_check(room.has_node("PortLowBarNearCaption") and room.has_node("PortLowBarFarCaption"),
		"the existing low bar has a fitted cue from either direction")
	var start := room.to_global(Vector3(3.5,.08,-4.81))
	player.relocate_player(start)
	player.rotation.y = 0.0
	for i in 8:
		await physics_frame
	Input.action_press(&"move_forward")
	for i in 40:
		await physics_frame
	Input.action_release(&"move_forward")
	_check(room.to_local(player.global_position).z> -5.30 and not board.text.contains("CROUCH ✓"),
		"standing forward stops at the real bar and earns no credit")
	Input.action_press(&"crouch")
	Input.action_press(&"move_forward")
	for i in 64:
		await physics_frame
	Input.action_release(&"move_forward")
	Input.action_release(&"crouch")
	_check(room.to_local(player.global_position).z< -6.15 and board.text.contains("CROUCH ✓"),
		"ordinary crouch walks through the real low bar and completes the board")
	_check(board.text.contains("TOP OUT ○") and room.has_node("PortMantleCaption"),
		"the optional mantle milestone and cue are on the real training cover")
	var ledge := Arena.PORT_MANTLE_BLOCK
	player.relocate_player(room.to_global(Vector3(ledge.x,.08,ledge.z+1.13)))
	player.rotation.y = 0.0
	for i in 14:
		await physics_frame
	Input.action_press(&"move_forward")
	for i in 18:
		await physics_frame
	_check(board.text.contains("TOP OUT ○"),"walking into cover does not earn a mantle")
	Input.action_press(&"jump")
	var climbed := false
	for i in 90:
		await physics_frame
		climbed = climbed or player.is_mantling
		if board.text.contains("TOP OUT ✓"):
			break
	Input.action_release(&"move_forward")
	Input.action_release(&"jump")
	var landed := climbed and board.text.contains("TOP OUT ✓") and player.is_on_floor() \
		and absf(room.to_local(player.global_position).y-1.55)<.09
	_check(landed,"real jump-hold mantle onto the marked cover earns credit on landing")
	var caption := room.get_node("PortMantleCaption") as Label3D
	var caption_extent := preload("res://scripts/physical_sign_fit.gd").dimensions(caption)
	_check(caption_extent.x<=1.541 and caption_extent.y<=.181 and not caption.no_depth_test,
		"mantle cue fits the cover face and remains depth-tested")
	if landed:
		print("PORT TUTORIAL TOP OUT: actual input reached the practice ledge at %.3f m" % room.to_local(player.global_position).y)
	await _check_tutorial_relay(g,room)
	await _check_tutorial_light(g,room)
	await _check_tutorial_atlas(g,room)
	await _check_port_ladder(g,room)
	_check(arena.tutorial_dummies_remaining()==5,"practice milestones do not alter the separate existing drill")
	arena.reset_zone(Arena.RangeId.TUTORIAL)
	_check(arena._tutorial_practice_flags==0 and arena._tutorial_field_flags==0 and arena._tutorial_controls_flags==0 and arena._tutorial_touch_controls_flags==0 and board.text.contains("DASH ○") and board.text.contains("TOP OUT ○"),"normal drill reset re-arms the optional board")
	_check(arena._tutorial_relay_stage==0 and room.get_node("PortRelayPracticeDisplay").text.contains("OFFLINE"),
		"normal tutorial reset re-arms the local practice relay")
	_check(not arena._tutorial_light_done and is_zero_approx(arena._tutorial_light_focus)
		and room.get_node("PortLightPracticeDisplay").text.contains("LIGHT THE MARK"),
		"normal tutorial reset re-arms the flashlight exercise")
	_check(arena._tutorial_atlas_stage==0 and room.get_node("PortAtlasPracticeDisplay").text=="HIGHLIGHT A WAYPOINT",
		"normal tutorial reset restarts the Atlas exercise")
	_check(arena._port_ladder_stage==0 and arena._port_ladder_caption.text.contains("HOLD W"),
		"normal tutorial reset re-arms optional ladder practice")
	await _check_touch_port_ladder(g,room)

func _check_port_shutter_drive(g: Node) -> void:
	var audio := preload("res://scripts/field_audio.gd")
	audio.allow_headless_preview = true
	var arena: Node3D = g.arena
	arena.set_environment_motion_active(true)
	var shutters := 0
	for door in arena._doors:
		if not door.garage_foley:
			continue
		shutters += 1
		door.hold = 0.0
		door.open_amount = 0.0
		door.body.position.y = door.closed_y
		var approach: Vector3 = door.body.to_global(Vector3(0,0,3.0))
		g.player.relocate_player(approach)
		arena._physics_process(.03)
		var drive := door.garage_header.get_node_or_null("PortShutterDrive") as AudioStreamPlayer3D
		_check(door.open_amount>0.0 and door.open_amount<1.0 and drive!=null and drive.playing,
			"moving Port shutter plays one physical drive loop")
		if drive==null:
			continue
		var start: Vector3 = drive.global_position
		var opening_pitch: float = drive.pitch_scale
		_check(drive.get_parent()==door.garage_header and drive.bus==&"SFX"
			and drive.stream==audio.elevator_drive_sample() and drive.max_distance<=15.0,
			"drive is local and reuses the cached mono loop")
		arena._physics_process(.03)
		_check(drive.global_position.distance_to(start)<.001,"motor stays in the fixed header while the panel travels")
		arena.set_environment_motion_active(false)
		_check(not drive.playing,"pause or transition stops the garage motor")
		arena.set_environment_motion_active(true)
		arena._physics_process(.30)
		_check(is_equal_approx(door.open_amount,1.0) and not drive.playing,"no drive while dwelling open")
		g.player.relocate_player(door.body.to_global(Vector3(0,0,10.0)))
		arena._physics_process(1.18)
		_check(not drive.playing,"closed shutter is quiet after a full step")
		door.open_amount = .88
		arena._physics_process(.08)
		_check(drive.playing and drive.pitch_scale<opening_pitch,"descending shutter has a separate lower drive pitch")
		g.player.relocate_player(door.body.to_global(Vector3(0,0,23.0)))
		arena._physics_process(.04)
		_check(not drive.playing,"drive stops when the listener is out of range")
		g.player.relocate_player(approach)
		arena._physics_process(.03)
		arena.reset_arena()
		_check(not drive.playing and is_zero_approx(door.open_amount),"arena reset closes quietly without a lingering voice")
		_check(door.garage_header.find_children("PortShutterDrive","AudioStreamPlayer3D",false,false).size()==1,
			"a shutter reuses its one drive voice")
	_check(shutters==2,"the two live Port shutters retain their local foley")
	audio.allow_headless_preview = false
	if misses==0:
		print("PORT SHUTTER DRIVE PASS: both real shutters, fixed headers, opening/closing, pause, range and reset")

func _run() -> void:
	var g := Game.instantiate()
	var stub := "user://qa_training_horizon-%d" % Time.get_ticks_usec()
	g.campaign_save_path = stub+".run"
	g.reward_save_path = stub+".rewards"
	g.graphics_settings_path = stub+".graphics"
	g.audio_settings_path = stub+".audio"
	root.add_child(g)
	await process_frame
	var arena: Node3D = g.arena
	var world: Node3D = arena.open_world
	var native: bool = g._windows_graphics()
	var hub:Node3D=world.base._new_hub
	var checkpoints: Array[Array] = [
		[hub.service_anchor(&"ArrivalCheckpoint"),Arena.RangeId.ATRIUM],
		[hub.service_anchor(&"TrainingTutorial"),Arena.RangeId.TUTORIAL],
		[hub.service_anchor(&"TrainingPlates"),Arena.RangeId.PLATES],
		[hub.service_anchor(&"TrainingFoundry"),Arena.RangeId.ROBOTS],
		[hub.to_global(Vector3(0,11.05,0)),Arena.RangeId.ATRIUM],
		[hub.service_anchor(&"ArrivalCheckpoint"),Arena.RangeId.ATRIUM],
	]
	# The old Foundry shell is now target practice. Check the original
	# physical collision coordinates, not the former semantic room role.
	await physics_frame
	var foundry: Vector3 = hub.service_anchor(&"TrainingPlates")
	for z:float in [-6.3,-3.1,0.0,3.1,6.3]:
		for y:float in [1.65,2.6,4.1,5.7]:
			var from := foundry+Vector3(13.0,y,z)*Vector3(.7,1,1)
			var to := foundry+Vector3(3.5,y,z)
			var ray:=PhysicsRayQueryParameters3D.create(from,to,1)
			var hit:=root.world_3d.direct_space_state.intersect_ray(ray)
			_check(hit.is_empty(),"target-practice overhead travel lane is unobstructed: "+str(hit.get("collider","none"))+" "+str([z,y,hit.get("position")]))
	_check(absf(hub.to_local(hub.service_anchor(&"TrainingPlates")).z+35.0)<.01,
		"plates occupy the marked former Foundry bay")
	_check(absf(hub.to_local(hub.service_anchor(&"TrainingFoundry")).z-37.0)<.01,
		"live drill occupies the bay adjoining Tutorial")
	_check(arena.targets.size()==15 and arena._pressure_runners.size()==3 and arena.enemies.size()==10
		and arena.tutorial_enemies.size()==5,"room merger preserves the interactive drills")
	var space := root.world_3d.direct_space_state
	# Preserve the actual report-specific layout checks in the mandatory
	# Windows lane, not just actor counts and room ownership.
	var excluded: Array[RID] = [g.player.get_rid()]
	var live_room: Node3D = arena.foundry_room
	var tutorial_room: Node3D = arena.tutorial_room
	_check_drill_layout(space,live_room,arena.enemies,10,3.7,excluded)
	for mannequin: CharacterBody3D in arena.enemies:
		_check(arena.zone_at(mannequin.global_position)==Arena.RangeId.ROBOTS,"live mannequin remains inside its designated room")
	_check_drill_layout(space,tutorial_room,arena.tutorial_enemies,5,4.5,excluded)
	var exclusions: Array[RID] = excluded.duplicate()
	for actor: CharacterBody3D in arena.tutorial_enemies:
		exclusions.append(actor.get_rid())
	_check_tutorial_exit_cue(space,hub,tutorial_room,exclusions)
	var skills := ["Q DASH","HOLD MIDDLE","TAB USE","M ATLAS","HOLD FOR TOOLS","HOLD TO REPORT"]
	for i in skills.size():
		var title := tutorial_room.get_node_or_null("CoreTutorialTitle%d"%i) as Label3D
		var card := tutorial_room.get_node_or_null("CoreTutorialBody%d"%i) as Label3D
		_check(title!=null and card!=null and card.text.contains(skills[i]),"live tutorial covers system "+skills[i])
		if card==null:
			continue
		var safe: Vector2 = card.get_meta(&"sign_safe_area")
		var bounds := card.get_aabb().size
		_check(safe==Vector2(3.45,.68) and bounds.x<safe.x and bounds.y<safe.y
			and not card.double_sided and not card.no_depth_test,"controls fit the actual tutorial plaques")
		var at := card.position+Vector3(0,-.58,1.6)
		_check(space.intersect_ray(PhysicsRayQueryParameters3D.create(tutorial_room.to_global(at),
			tutorial_room.to_global(at+Vector3.FORWARD*.68),1,exclusions)).is_empty(),"no new obstacle stands in front of tutorial plaque")
	var live_cover_count := 0
	for candidate: Node in live_room.get_children():
		if candidate is StaticBody3D and String(candidate.name).begins_with("Reinforced cargo cube"):
			live_cover_count += 1
			var at: Vector3 = candidate.global_position
			var crate_ray := PhysicsRayQueryParameters3D.create(at+Vector3.FORWARD*2.0,at+Vector3.BACK*2.0,1,excluded)
			_check(space.intersect_ray(crate_ray).get("collider")==candidate,"live room cover has its own solid surface")
	_check(live_cover_count==3,"the live room retains all three report-specific obstacles")
	for witness: Array in [
		[Vector3(-7.3,.4,1.2),Vector3(-7.3,.4,-.2),"Tutorial low cover north"],
		[Vector3(4.85,.65,.35),Vector3(4.85,.65,1.65),"Tutorial offset cover south"]
	]:
		var obstacle_ray := PhysicsRayQueryParameters3D.create(tutorial_room.to_global(witness[0]),tutorial_room.to_global(witness[1]),1,excluded)
		var hit := space.intersect_ray(obstacle_ray)
		_check(not hit.is_empty() and String(hit.collider.name).begins_with(witness[2]),"tutorial obstacle retains physical collision: "+String(witness[2]))
	# Probe the exact inboard connector segment that was removed in 408,
	# separately from the across-room passage exercised below.
	var removed_wall := PhysicsRayQueryParameters3D.create(hub.to_global(Vector3(-96.59,12.56,47.63)),hub.to_global(Vector3(-101.79,12.56,47.71)),1,excluded)
	_check(space.intersect_ray(removed_wall).is_empty(),"marked inboard connector wall remains absent")
	var outer_wall := PhysicsRayQueryParameters3D.create(hub.to_global(Vector3(-104,12.56,47.5)),hub.to_global(Vector3(-115,12.56,47.5)),1,excluded)
	var outer_hit := space.intersect_ray(outer_wall)
	_check(not outer_hit.is_empty() and String(outer_hit.collider.name).begins_with("LinkExteriorGlass"),"exterior glazing remains solid after connector wall removal")
	var connector: Node3D = hub.get_node("PortTraining/CombatSimConnection")
	_check(connector.find_children("LinkWall*","MeshInstance3D",false,false).is_empty() and connector.has_node("LinkRoofBody"),"connector has no obsolete wall meshes and retains its solid roof")
	for height: float in [.3,1.65,2.35]:
		var from: Vector3 = hub.to_global(Vector3(-103.5,11.0+height,50.1))
		var to: Vector3 = hub.to_global(Vector3(-103.5,11.0+height,44.9))
		var passage := PhysicsRayQueryParameters3D.create(from,to,1,[g.player.get_rid()])
		_check(space.intersect_ray(passage).is_empty(),"walk through both former side walls at height %.2f" % height)
	for z: float in [45.0,46.25,47.25,47.75,48.8,50.0]:
		var floor_ray := PhysicsRayQueryParameters3D.create(hub.to_global(Vector3(-103.5,11.7,z)),
			hub.to_global(Vector3(-103.5,10.2,z)),1,[g.player.get_rid()])
		var floor_hit := space.intersect_ray(floor_ray)
		_check(not floor_hit.is_empty() and absf(hub.to_local(floor_hit.get("position",Vector3.ZERO)).y-11.0)<.12,
			"joined walk maintains a continuous floor at z=%.2f" % z)
		var zone: int = arena.zone_at(hub.to_global(Vector3(-103.5,11.05,z)))
		_check(zone==(Arena.RangeId.TUTORIAL if z>=47.5 else Arena.RangeId.ROBOTS),
			"merged room retains activation and reset ownership at z=%.2f" % z)
	var cover := PhysicsRayQueryParameters3D.create(hub.to_global(Vector3(-103.5,12.65,47.5)),
		hub.to_global(Vector3(-103.5,12.65,39.6)),1,[g.player.get_rid()])
	var cover_hit := space.intersect_ray(cover)
	_check(not cover_hit.is_empty() and String(cover_hit.collider.name).begins_with("LiveLaneBaffle"),
		"tutorial connection is protected from the direct live lane sightline")
	for distance in range(4):
		g._graphics[&"distance"] = distance
		g._apply_graphics()
		var clip := Graphics.outdoor_clip(distance,native)
		var budget := Graphics.horizon_radius(distance,native)
		for station in checkpoints:
			g.player.relocate_player(station[0])
			g._sync_zone()
			var camera: Camera3D = g.player.camera
			_check(g.current_range==station[1],"probe is actually in room %d" % station[1])
			_check(is_equal_approx(camera.far,clip),"room %d carries graphics clip %s" % [station[1],clip])
			var near: float = g.OUTDOOR_CAMERA_NEAR if station[1]==Arena.RangeId.ATRIUM else g.INDOOR_CAMERA_NEAR
			_check(is_equal_approx(camera.near,near),"room maintains close-model depth clearance")
			_check(arena._atmosphere.sky==arena._basin_sky and is_zero_approx(arena._applied_outdoor_mix),
				"same Basin sky, but indoor illumination profile is not changed")
			_check(world._effective_horizon_radius()==budget,"room does not allocate a larger horizon budget")
	# The model museum intentionally gained a longer camera clip in v191;
	# the smaller material museum retains the original 200 m budget.
	# Check both policies independently, not the implementation's own getter.
	for models: bool in [true,false]:
		g._enter_surface_workshop(models)
		var expected := 1000.0 if models else 200.0
		_check(is_instance_valid(g._surface_workshop),"museum opens for camera probe")
		_check(is_equal_approx(g.player.camera.far,expected),"museum retains its authored preview clip")
		for preset in range(4):
			g._graphics[&"distance"]=preset
			g._apply_graphics()
			_check(is_equal_approx(g.player.camera.far,expected),"outdoor preset does not change museum clip")
			_check(world._effective_horizon_radius()==Graphics.horizon_radius(preset,native),
				"museum does not inflate the outdoor horizon allocation")
		g._exit_surface_workshop()
		g._sync_zone()
		_check(not is_instance_valid(g._surface_workshop),"museum exits cleanly")
		_check(is_equal_approx(g.player.camera.far,Graphics.outdoor_clip(3,native)),
			"returning restores the existing Basin clip")
		await process_frame
	await _check_practice_board(g,tutorial_room)
	_check_port_shutter_drive(g)
	g.free()
	if misses==0:
		print("CRACKSHOT TRAINING HORIZON PASS: port training rooms, bridge, presets, in-room lighting and workshop")
	quit(int(misses>0))
