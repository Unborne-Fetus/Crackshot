extends SceneTree
const SelectorRegression := preload("res://tests/selector_traversal_regression.gd")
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


func _run() -> void:
	var game := Game.instantiate()
	game.campaign_save_path = "user://field_utility_campaign.cfg"
	game.reward_save_path = "user://field_utility_rewards.cfg"
	# The utility wheel saves its selection into the audio settings file.
	# Other suites may legitimately leave a different tool selected.
	game.audio_settings_path = "user://field_utility_audio_%d_%d.cfg" % [OS.get_process_id(),Time.get_ticks_usec()]
	root.add_child(game)
	for i in 3:
		await process_frame
	game._start(false)
	for i in 18:
		await process_frame
	SelectorRegression.check_traversal(game,check)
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
