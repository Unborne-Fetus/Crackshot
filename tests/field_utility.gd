extends SceneTree
const Game := preload("res://main.tscn")
const Utility := preload("res://scripts/field_utility.gd")
var bad := 0

func _initialize() -> void:
	call_deferred("_run")

func check(ok: bool,note: String) -> void:
	if not ok:
		bad += 1
		push_error("FIELD UTILITY: "+note)

func key(game: Node,code: Key,down: bool=true) -> void:
	var event := InputEventKey.new()
	event.physical_keycode = code
	event.pressed = down
	game._input(event)

func action(game: Node,id: StringName,down: bool) -> void:
	var event := InputEventAction.new()
	event.action = id
	event.pressed = down
	game._input(event)

func _check_selector_traversal(game: Node) -> void:
	game._apply_capture_state(1.0,true)
	var original_slot: int = game.arsenal.slot
	var original_time := Engine.time_scale
	check(game._can_use_wheel(),"selector is available during ordinary gameplay")
	game.player.is_ladder_climbing = true
	game._begin_wheel_press(100)
	game._update_wheel_hold(100+game.WHEEL_HOLD_MS+1)
	game._open_weapon_wheel()
	check(not game.wheel_open and game._wheel_pressed_at<0 and Engine.time_scale==original_time,
		"ladder blocks both held and direct selector opening")
	var scroll := InputEventMouseButton.new()
	scroll.button_index = MOUSE_BUTTON_WHEEL_DOWN
	scroll.pressed = true
	game._input(scroll)
	game._release_wheel_press(500)
	check(game.arsenal.slot==original_slot,"ladder scroll and trailing release do not select equipment")
	game.player.is_ladder_climbing = false
	game._begin_wheel_press(1000)
	game.player.is_ladder_climbing = true
	game._update_wheel_hold(1000+game.WHEEL_HOLD_MS+1)
	check(not game.wheel_open and game._wheel_pressed_at<0,"entering ladder during hold discards the pending selector")
	game.player.is_ladder_climbing = false
	game._begin_wheel_press(2000)
	game._update_wheel_hold(2000+game.WHEEL_HOLD_MS+1)
	check(game.wheel_open and game.arsenal.input_suspended and Engine.time_scale<original_time,
		"grounded hold still opens the modal selector")
	game.wheel_slot = (original_slot+1)%4
	game.player.is_ladder_climbing = true
	game._release_wheel_press(2500)
	check(not game.wheel_open and game.arsenal.slot==original_slot and not game.arsenal.input_suspended
		and is_equal_approx(Engine.time_scale,original_time),"ladder entry cancels the open selector and restores time without equipping")
	game.player.is_ladder_climbing = false
	game.player.is_wall_climbing = true
	check(not game._can_use_wheel(),"wall-climbing also blocks selector")
	game.player.is_wall_climbing = false
	game.player.is_mantling = true
	check(not game._can_use_wheel(),"mantling blocks selector")
	game.player.is_mantling = false
	game.player.is_swimming = true
	check(not game._can_use_wheel(),"swimming blocks selector")
	game.player.is_swimming = false
	check(game._can_use_wheel(),"selector resumes after traversal")

func _run() -> void:
	var game := Game.instantiate()
	game.campaign_save_path = "user://field_utility_campaign.cfg"
	game.reward_save_path = "user://field_utility_rewards.cfg"
	root.add_child(game)
	for i in 3:
		await process_frame
	game._start(false)
	for i in 18:
		await process_frame
	_check_selector_traversal(game)
	game.player.shield_kills = 5
	var before_reward: StringName = game.reward_mode
	check(not InputMap.has_action(&"energy_shield"),"old shield binding was removed")
	check(game.find_child("ShieldCharge",true,false)==null and game.find_child("ShieldOverlay",true,false)==null,
		"old shield HUD and shield overlay were removed")
	key(game, KEY_E)
	check(not game._utility_light.visible and game.player.shield_remaining==0,"E down never activates anything early")
	key(game, KEY_E, false)
	check(game._utility_light.visible and game._utility_light.get_parent()==game.player.camera
		and game._utility_light.spot_range>20 and game.player.shield_remaining==0,
		"tap E emits a real camera-attached flashlight, not the charged legacy shield")
	key(game, KEY_E)
	game._update_utility_hold(game._utility_down_at+game.WHEEL_HOLD_MS+4)
	check(game.utility_wheel.visible and game.player.directional_input_suspended and game.arsenal.input_suspended,
		"held E opens a modal wheel and cannot fire or move under it")
	key(game, KEY_D)
	key(game, KEY_E, false)
	check(not game.utility_wheel.visible and game._utility_selected==Utility.BINOCULARS
		and not game._utility_light.visible and not game._binoculars_active
		and not game.player.directional_input_suspended and game.reward_mode==before_reward,
		"releasing on optics equips it without activation or interfering with commander kit")
	key(game, KEY_E)
	key(game, KEY_E, false)
	check(game._binoculars_active and game.player.aim_fov>0.0,"next E tap raises selected binoculars")
	key(game, KEY_E)
	game._update_utility_hold(game._utility_down_at+game.WHEEL_HOLD_MS+4)
	key(game, KEY_LEFT)
	key(game, KEY_ESCAPE)
	key(game, KEY_E, false)
	check(game._utility_selected==Utility.BINOCULARS and not game._binoculars_active,
		"Escape discards highlighted choice and trailing release does nothing")
	# Touch submits the same semantic action, and touch drag selects on the same wheel.
	action(game, &"field_utility", true)
	game._update_utility_hold(game._utility_down_at+game.WHEEL_HOLD_MS+4)
	game._move_gear_wheel(Vector2(-50,0))
	action(game, &"field_utility", false)
	check(game._utility_selected==Utility.FLASHLIGHT and not game.utility_wheel.visible,"touch hold/drag uses the same two-slot wheel")
	action(game, &"field_utility", true)
	action(game, &"field_utility", false)
	check(game._utility_light.visible and game.player.shield_kills==5,"touch tap works without accessing the legacy charge")
	game.player.commander_perks[&"aegis"]=true
	game.player.health=100.0
	game.player.take_damage(10.0)
	check(is_equal_approx(game.player.health,91.2) and game.player.shield_remaining==0.0,
		"the existing Aegis reward still reduces damage without restoring the shield ability")
	game._prepare_relocation()
	check(not game._utility_light.visible and not game._binoculars_active,"relocation stows tools")
	key(game, KEY_E)
	game._update_utility_hold(game._utility_down_at+game.WHEEL_HOLD_MS+4)
	game._pause(false)
	check(not game.utility_wheel.visible and not game._utility_light.visible and not game._binoculars_active
		and game._utility_down_at<0 and not game.arsenal.input_suspended,"pause clears a held utility action and all tool state")
	if bad==0:
		print("CRACKSHOT FIELD UTILITY PASS: physical E and touch share flashlight, binoculars wheel, release/cancel, and legacy shield isolation")
	quit(int(bad>0))
