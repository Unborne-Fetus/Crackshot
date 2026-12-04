extends SceneTree

const Game := preload("res://main.tscn")
var failures := 0

func _initialize() -> void:
	call_deferred("_run")

func expect(ok: bool,note: String) -> void:
	if not ok:
		failures += 1
		printerr("WEAPON WHEEL FAIL: ",note)

func _run() -> void:
	var original := Engine.time_scale
	var game = Game.instantiate()
	root.add_child(game)
	await process_frame
	game._start(false)
	game._apply_capture_state(1.0,true)
	var guns = game.arsenal
	guns.select_weapon(3)
	game._begin_wheel_press(1000)
	game._release_wheel_press(1090)
	expect(guns.slot==0 and guns.last_weapon_slot==3 and not game.wheel_open and Engine.time_scale==original,"quick tap swaps back without showing wheel or slowing time")
	game._begin_wheel_press(1200)
	game._release_wheel_press(1310)
	expect(guns.slot==3 and guns.last_weapon_slot==0,"second tap swaps back between the two equipped weapons")
	Engine.time_scale = 0.72
	game._begin_wheel_press(1400)
	game._update_wheel_hold(1400+game.WHEEL_HOLD_MS-1)
	expect(not game.wheel_open and is_equal_approx(Engine.time_scale,0.72),"real-time threshold separates tap and hold")
	game._update_wheel_hold(1400+game.WHEEL_HOLD_MS)
	expect(game.wheel_open and game.wheel_overlay.visible and guns.input_suspended and is_equal_approx(Engine.time_scale,0.72*game.WHEEL_TIME_FACTOR),"holding opens wheel and temporarily slows actual game time")
	game._move_weapon_wheel(Vector2(90,0))
	game._release_wheel_press(1700)
	expect(not game.wheel_open and guns.slot==1 and guns.last_weapon_slot==3 and is_equal_approx(Engine.time_scale,0.72),"release equips hovered segment, tracks previous weapon and restores exact speed")
	game._begin_wheel_press(2000)
	game._update_wheel_hold(2200)
	game.wheel_slot = 2
	game._pause(false)
	expect(not game.wheel_open and not guns.input_suspended and guns.slot==1 and is_equal_approx(Engine.time_scale,0.72),"pause closes and restores without applying hover")
	game._start(false)
	game._apply_capture_state(1.0,true)
	game._begin_wheel_press(3000)
	game._pause(false)
	game._start(false)
	game._apply_capture_state(1.0,true)
	game._release_wheel_press(3300)
	expect(not game.wheel_open and guns.slot==1,"canceling before the hold delay cannot trigger a stale tap")
	game._begin_wheel_press(4000)
	game._update_wheel_hold(4200)
	game.free()
	expect(is_equal_approx(Engine.time_scale,0.72),"unloading the scene restores game time")
	Engine.time_scale = original
	if failures==0:
		print("CRACKSHOT WEAPON WHEEL PASS: tap history, real-time hold, slow motion, selection and cleanup")
	quit(0 if failures==0 else 1)
