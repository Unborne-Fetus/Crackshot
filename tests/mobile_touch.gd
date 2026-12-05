extends SceneTree

const Mobile := preload("res://scripts/mobile_touch.gd")
const PlayerBody := preload("res://scripts/player.gd")
const Arsenal := preload("res://scripts/arsenal.gd")
var misses := 0
var pause_count := 0
var map_count := 0

func _initialize() -> void:
	call_deferred("_run")

func check(ok: bool, message: String) -> void:
	if not ok:
		misses += 1
		printerr("CRACKSHOT MOBILE TOUCH FAIL: ",message)

func _send_touch(id: int,down: bool,position: Vector2,canceled: bool=false) -> void:
	var e := InputEventScreenTouch.new()
	e.index = id
	e.position = position
	e.pressed = down
	e.canceled = canceled
	root.push_input(e,true)

func _send_drag(id: int,at: Vector2,delta: Vector2) -> void:
	var e := InputEventScreenDrag.new()
	e.index = id
	e.position = at
	e.relative = delta
	e.screen_relative = delta
	root.push_input(e,true)

func _run() -> void:
	root.size = Vector2i(1152,648)
	for key: StringName in Mobile.DIRECTIONS + Mobile.SELECT + [&"fire",&"aim",&"jump",&"grenade",&"special",&"reload",&"sprint",&"melee",&"crouch",&"reward_cycle",&"reward_use",&"field_radio_next"]:
		if not InputMap.has_action(key):
			InputMap.add_action(key)
	var deadzone := InputMap.action_get_deadzone(&"move_forward")
	var player := PlayerBody.new()
	root.add_child(player)
	player.active = true
	var gear := Arsenal.new()
	root.add_child(gear)
	gear.slot = 2
	var pad := Mobile.new()
	root.add_child(pad)
	pad.setup(player,func(): pause_count += 1,func(): map_count += 1,gear)
	check(not Mobile.detect(),"desktop headless device does not activate mobile mode")
	check(not pad._surface.visible and Input.emulate_mouse_from_touch,"title remains tappable using emulation")
	pad.set_mode(true,false)
	await process_frame
	var pos := pad._stick_center + Vector2(0,-pad._stick_radius*.55)
	var look := pad._surface.size*Vector2(.72,.33)
	_send_touch(1,true,pos)
	_send_touch(2,true,look)
	var yaw := player.rotation.y
	_send_drag(2,look+Vector2(31,-12),Vector2(31,-12))
	var direction := Input.get_vector(&"move_left",&"move_right",&"move_forward",&"move_back")
	check(direction.y < -.34 and direction.y > -.65 and absf(direction.x)<.01,
		"physical event uses analog half-stick input without a second deadzone")
	check(player.rotation.y < yaw-.02 and player._pitch > .01,
		"camera drag changes real player yaw and pitch without mouse mode")
	var trigger: Vector2 = pad._regions[&"fire"][0]
	_send_touch(3,true,trigger)
	check(Input.is_action_pressed(&"fire") and Input.is_action_pressed(&"move_forward"),
		"fire and move remain held by separate real screen fingers")
	check(not Input.emulate_mouse_from_touch,"gameplay taps do not emulate extra mouse shots")
	var skip: Vector2 = pad._regions[&"field_radio_next"][0]
	check(pad._hit(skip)!=&"field_radio_next","skip is absent with the radio off")
	pad.set_radio_skip(true)
	_send_touch(7,true,skip)
	check(Input.is_action_pressed(&"field_radio_next") and Input.is_action_pressed(&"move_forward") and Input.is_action_pressed(&"fire"),
		"real touch skip works without stealing held movement or triggering another fire event")
	_send_touch(7,false,skip)
	check(not Input.is_action_pressed(&"field_radio_next"),"touch releases the skip action")
	pad.set_radio_skip(false)
	_send_touch(2,false,look)
	check(Input.is_action_pressed(&"fire"),"releasing look doesn't release the trigger")
	_send_touch(3,false,trigger,true)
	check(not Input.is_action_pressed(&"fire"),"canceled fires release without stuck input")
	var target: Vector2=pad._regions[&"cycle_weapon"][0]
	_send_touch(4,true,target)
	check(Input.is_action_pressed(&"weapon_4"),"swap sends the next weapon action from actual slot")
	await physics_frame
	await physics_frame
	await process_frame
	check(not Input.is_action_pressed(&"weapon_4"),"weapon pulse releases automatically")
	var pause: Vector2 = pad._regions[&"pause"][0]
	_send_touch(5,true,pause)
	check(pause_count==1,"pause button calls main UI hook")
	var map_button: Vector2 = pad._regions[&"atlas"][0]
	_send_touch(6,true,map_button)
	check(map_count==1,"atlas button calls map hook")
	pad.set_mode(true,true)
	check(not Input.is_action_pressed(&"move_forward") and Input.emulate_mouse_from_touch
		and is_equal_approx(InputMap.action_get_deadzone(&"move_forward"),deadzone),
		"atlas changes control layer, releases movement and restores normal clicks")
	var close: Vector2 = pad._regions[&"close_map"][0]
	var click := InputEventMouseButton.new()
	click.button_index = MOUSE_BUTTON_LEFT
	click.position = close
	click.pressed = true
	root.push_input(click,true)
	check(map_count==2 and not pad._surface.visible,"emulated map close tap calls callback exactly once")
	pad.set_mode(true,false)
	root.size = Vector2i(648,1152)
	await process_frame
	await process_frame
	check(pad._surface.size.y > pad._surface.size.x
		and pad._regions[&"fire"][0].x < pad._surface.size.x
		and pad._stick_center.y < pad._surface.size.y,"portrait controls use live viewport layout")
	player.commander_perks[&"motorcycle"]=true
	pad.set_mode(true,false)
	var kit: Vector2=pad._regions[&"reward_cycle"][0]
	_send_touch(31,true,kit)
	check(Input.is_action_pressed(&"reward_cycle"),"touch Kit can equip a migrated motorcycle without keyboard")
	_send_touch(31,false,kit)
	var now_trigger: Vector2=pad._regions[&"fire"][0]
	_send_touch(32,true,now_trigger)
	player.motorcycle_active=true
	pad.set_mode(true,false)
	check(not Input.is_action_pressed(&"fire") and pad._hit(now_trigger)!=&"fire","mounting releases an existing touch trigger and hides fire")
	var gear_use: Vector2=pad._regions[&"reward_use"][0]
	_send_touch(33,true,gear_use)
	check(Input.is_action_pressed(&"reward_use"),"the dismount control remains tappable")
	_send_touch(33,false,gear_use)
	var boost: Vector2=pad._regions[&"sprint"][0]
	_send_touch(34,true,boost)
	check(Input.is_action_pressed(&"sprint"),"mounted Boost touch holds the same action as Shift")
	_send_touch(34,false,boost)
	check(not Input.is_action_pressed(&"sprint"),"releasing Boost immediately releases the held action")
	pad.queue_free()
	await process_frame
	check(Input.emulate_mouse_from_touch,"touch layer restores title mouse emulation on disposal")
	if misses==0:
		print("CRACKSHOT MOBILE TOUCH PASS: phone detection gate, physical multi-touch analog movement and FPS look, actions, atlas, release and portrait layout")
	quit(0 if misses==0 else 1)
