extends SceneTree

const Game := preload("res://main.tscn")
const Arena := preload("res://scripts/arena.gd")
const Mobile := preload("res://scripts/mobile_touch.gd")
const Save := preload("res://scripts/campaign_save.gd")
var failures := 0

func _initialize() -> void:
	call_deferred("_run")

func check(ok: bool,label: String) -> void:
	if not ok:
		failures += 1
		printerr("REWARD GEAR WHEEL FAIL: ",label)

func key(code: Key,down: bool=true) -> InputEventKey:
	var event := InputEventKey.new()
	event.physical_keycode = code
	event.pressed = down
	return event

func _hold_arrow(code: Key,down: bool) -> void:
	# Passing an actual bound event matters: direct _input calls don't
	# update the Input singleton sampled by the traversal physics.
	Input.parse_input_event(key(code,down))
	Input.flush_buffered_events()

func _ticks(count: int) -> void:
	for i in count:
		await physics_frame

func _distance(a: Vector3,b: Vector3) -> float:
	return Vector2(a.x-b.x,a.z-b.z).length()

func _run() -> void:
	var game := Game.instantiate()
	game.campaign_save_path = "user://gear_wheel_test_campaign.cfg"
	game.reward_save_path = "user://gear_wheel_test_rewards.cfg"
	assert(Save.clear([game.campaign_save_path,game.reward_save_path]))
	root.add_child(game)
	await process_frame
	game._start()
	game._apply_capture_state(1.0,true)
	await _ticks(24)
	game._set_atlas_open(true)
	var stop: Vector3 = game.player.global_position
	_hold_arrow(KEY_RIGHT,true)
	await _ticks(30)
	check(game.atlas._keyboard_selection>=0 and _distance(stop,game.player.global_position)<.03,
		"Atlas arrows select a waypoint without walking the physical player")
	game._set_atlas_open(false)
	await _ticks(18)
	_hold_arrow(KEY_RIGHT,false)
	check(_distance(stop,game.player.global_position)>.4,
		"closing Atlas restores physical arrows with no stuck movement latch")
	game._begin_gear_press(100)
	game._update_gear_hold(400)
	check(game.gear_wheel.visible and game._gear_choices==[&""] and game._gear_name(&"")=="Hub Polisher",
		"base kit is now usable even before a commander reward")
	game._release_gear_press(405)
	check(not game.gear_wheel.visible and game.reward_mode==&"", "releasing the stock entry retains normal weapons")
	game.commander_rewards = {&"grapple":true,&"motorcycle":true,&"impulse":true}
	game.player.commander_perks = game.commander_rewards
	game._select_reward(&"")
	game._input(key(KEY_B))
	check(game.reward_mode==&"","press alone does not cycle yet")
	game._input(key(KEY_B,false))
	check(game.reward_mode==&"grapple","tap cycles to next unlocked selectable reward")
	game._begin_gear_press(1000)
	game._update_gear_hold(1200)
	check(game.gear_wheel.visible and game.arsenal.input_suspended and game._gear_choices==[&"",&"grapple",&"motorcycle"],"hold opens gear-only choices with stock and blocks weapons")
	check(game._gear_choices[game._gear_index]==&"grapple","wheel begins at equipped gear")
	game._input(key(KEY_M))
	check(not game.atlas.visible,"open gear wheel cannot also open atlas")
	var spin := InputEventMouseMotion.new()
	spin.relative = Vector2.from_angle(PI*.83333333)*110
	game._input(spin)
	check(game._gear_choices[game._gear_index]==&"motorcycle","relative cursor can point at bike")
	game._release_gear_press(1290)
	check(not game.gear_wheel.visible and not game.arsenal.input_suspended and game.reward_mode==&"motorcycle" and game.player.traversal_mode==&"motorcycle","release equips bike and restores gun input")
	game._begin_gear_press(2000)
	game._update_gear_hold(2230)
	game._input(key(KEY_RIGHT))
	check(game._gear_choices[game._gear_index]==&"","arrow keys wrap to stock")
	game._input(key(KEY_ESCAPE))
	game._release_gear_press(2300)
	check(game.reward_mode==&"motorcycle","Escape cancels without equipping or cycling")
	game._open_weapon_wheel()
	game._begin_gear_press(2500)
	game._update_gear_hold(2700)
	check(game.wheel_open and not game.gear_wheel.visible,"weapon wheel stays distinct")
	game._close_weapon_wheel(false)
	var track: Node3D = game.arena.open_world.base._racetrack
	game.player.relocate_player(track.to_global(track._point(4)+Vector3.UP*.12))
	for i in 15:
		await physics_frame
	game._sync_zone()
	check(game.current_range==Arena.RangeId.RACETRACK and game.player.is_on_floor(),"fixture rests on the actual racetrack floor")
	game._input(key(KEY_V))
	check(game.player.motorcycle_active,"V keeps using equipped traversal gear")
	game._begin_gear_press(3000)
	game._update_gear_hold(3250)
	var old_index: int = game._gear_index
	var before_bike: Vector3 = game.player.global_position
	_hold_arrow(KEY_UP,true)
	await _ticks(24)
	_hold_arrow(KEY_UP,false)
	check(game.gear_wheel.visible and game._gear_index!=old_index
		and game.player.motorcycle_speed()<.1 and _distance(before_bike,game.player.global_position)<.03,
		"gear arrows select a reward without giving the motorcycle throttle")
	game._close_gear_wheel(false)
	_hold_arrow(KEY_UP,true)
	await _ticks(14)
	_hold_arrow(KEY_UP,false)
	check(game.player.motorcycle_speed()>.5,"closing gear selection restores bike input")

	game._input(key(KEY_V))
	check(not game.player.motorcycle_active,"V still dismounts")
	var touch := Mobile.new()
	root.add_child(touch)
	touch.setup(game.player,Callable(),Callable(),game.arsenal,game._move_gear_wheel)
	touch.set_mode(true,false)
	var kit: Vector2 = touch._regions[&"reward_cycle"][0]
	touch.button_touch(42,kit,true)
	await process_frame
	game._update_gear_hold(Time.get_ticks_msec()+300)
	check(game.gear_wheel.visible,"mobile Kit hold opens the same wheel")
	touch.drag_touch(42,kit+Vector2.UP*92,Vector2.UP*92)
	touch.button_touch(42,kit+Vector2.UP*92,false)
	await process_frame
	check(not game.gear_wheel.visible and game.reward_mode==&"","mobile drag and release equips stock")
	touch.free()
	game.free()
	if failures==0:
		print("CRACKSHOT REWARD GEAR WHEEL PASS: keyboard tap/hold, unlocked gear, cursor, cancellation, wheel separation, V, and mobile drag")
	quit(0 if failures==0 else 1)
