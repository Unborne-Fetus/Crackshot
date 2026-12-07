extends RefCounted
## Shared selector state regression for both field utilities and Windows HUD tests.

static func check_traversal(game: Node,check: Callable) -> void:
	game._apply_capture_state(1.0,true)
	var original_slot: int = game.arsenal.slot
	var original_time := Engine.time_scale
	check.call(game._can_use_wheel(),"selector is available during ordinary gameplay")
	game.player.is_ladder_climbing = true
	game._begin_wheel_press(100)
	game._update_wheel_hold(100+game.WHEEL_HOLD_MS+1)
	game._open_weapon_wheel()
	check.call(not game.wheel_open and game._wheel_pressed_at<0 and Engine.time_scale==original_time,
		"ladder blocks both held and direct selector opening")
	var scroll := InputEventMouseButton.new()
	scroll.button_index = MOUSE_BUTTON_WHEEL_DOWN
	scroll.pressed = true
	game._input(scroll)
	game._release_wheel_press(500)
	check.call(game.arsenal.slot==original_slot,"ladder scroll and trailing release do not select equipment")
	game.player.is_ladder_climbing = false
	game._begin_wheel_press(1000)
	game.player.is_ladder_climbing = true
	game._update_wheel_hold(1000+game.WHEEL_HOLD_MS+1)
	check.call(not game.wheel_open and game._wheel_pressed_at<0,"entering ladder during hold discards the pending selector")
	game.player.is_ladder_climbing = false
	game._begin_wheel_press(2000)
	game._update_wheel_hold(2000+game.WHEEL_HOLD_MS+1)
	check.call(game.wheel_open and game.arsenal.input_suspended and Engine.time_scale<original_time,
		"grounded hold still opens the modal selector")
	game.wheel_slot = (original_slot+1)%4
	game.player.is_ladder_climbing = true
	game._release_wheel_press(2500)
	check.call(not game.wheel_open and game.arsenal.slot==original_slot and not game.arsenal.input_suspended
		and is_equal_approx(Engine.time_scale,original_time),"ladder entry cancels the open selector and restores time without equipping")
	game.player.is_ladder_climbing = false
	game.player.is_wall_climbing = true
	check.call(not game._can_use_wheel(),"wall-climbing also blocks selector")
	game.player.is_wall_climbing = false
	game.player.is_mantling = true
	check.call(not game._can_use_wheel(),"mantling blocks selector")
	game.player.is_mantling = false
	game.player.is_swimming = true
	check.call(not game._can_use_wheel(),"swimming blocks selector")
	game.player.is_swimming = false
	check.call(game._can_use_wheel(),"selector resumes after traversal")

