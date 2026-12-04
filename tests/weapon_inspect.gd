extends SceneTree

const Controls := preload("res://scripts/main.gd")
const Arsenal := preload("res://scripts/arsenal.gd")
const Player := preload("res://scripts/player.gd")
const Inspect := preload("res://scripts/weapon_inspect.gd")
var failed := 0

func _initialize() -> void:
	call_deferred("_run")

func expect(value: bool, what: String) -> void:
	if not value:
		failed += 1
		printerr("CRACKSHOT WEAPON INSPECT FAIL: ",what)

func _run() -> void:
	var game := Controls.new()
	game._install_controls()
	game.free()
	var actor := Player.new()
	root.add_child(actor)
	actor.set_physics_process(false)
	actor.set_process(false)
	var arsenal := Arsenal.new()
	root.add_child(arsenal)
	arsenal.setup(actor,actor.camera)
	arsenal.set_physics_process(false)
	arsenal.set_process(false)
	var profiles: Array[Transform3D] = []
	for role in [0,1,2,3]:
		arsenal.select_weapon(role)
		arsenal.tick_timers(.19)
		arsenal._process(.19)
		var rest: Transform3D = arsenal._view.transform
		var camera_before := actor.camera.global_transform
		var rounds := arsenal.magazines.duplicate()
		expect(arsenal.inspect_weapon(),"stock role %d starts inspection"%role)
		arsenal._process(.48)
		expect(arsenal.is_inspecting() and not arsenal._view.transform.is_equal_approx(rest),"stock role %d visibly reveals the actual viewmodel"%role)
		expect(arsenal.magazines==rounds and actor.camera.global_transform.is_equal_approx(camera_before),"inspection changes neither ammo nor actual view/aim")
		profiles.append(arsenal._view.transform)
		arsenal._process(Inspect.duration(role,false))
		expect(not arsenal.is_inspecting() and arsenal._view.transform.is_equal_approx(rest),"stock role %d returns to exact resting transform"%role)
	for i in range(profiles.size()):
		for j in range(i):
			expect(not profiles[i].is_equal_approx(profiles[j]),"distinct inspection poses for roles %d and %d"%[i,j])

	arsenal.touch_input = true
	arsenal.set_physics_process(true)
	var key := InputEventKey.new()
	key.physical_keycode = KEY_I
	key.pressed = true
	Input.parse_input_event(key)
	await physics_frame
	await physics_frame
	expect(arsenal.is_inspecting(),"physical I key reaches the actual arsenal binding")
	key = InputEventKey.new()
	key.physical_keycode = KEY_I
	key.pressed = false
	Input.parse_input_event(key)
	arsenal.set_physics_process(false)
	arsenal._process(.40)
	var mag := arsenal.magazines[3]
	expect(arsenal.fire_weapon() and arsenal.magazines[3]==mag-1 and not arsenal.is_inspecting(),"firing cancels immediately without delaying the shot")
	arsenal._process(.016)
	expect(arsenal._inspect_last_offset.is_zero_approx(),"firing pose cannot inherit inspection offset")
	arsenal.tick_timers(1.0)
	arsenal._process(.20)
	expect(arsenal.inspect_weapon() and arsenal.reload_weapon() and not arsenal.is_inspecting(),"reload has priority over inspection")
	arsenal.tick_timers(2.0)
	arsenal._process(.20)
	expect(arsenal.inspect_weapon(),"can inspect again after a reload")
	arsenal.select_weapon(0)
	expect(not arsenal.is_inspecting(),"equip cancels inspection")
	arsenal.tick_timers(.20)
	arsenal._process(.20)
	expect(arsenal.inspect_weapon(),"can inspect a newly equipped gun")
	arsenal.melee_attack()
	expect(not arsenal.is_inspecting(),"melee input cancels inspection")
	expect(arsenal.inspect_weapon(),"can inspect after melee without a target")
	actor.traversal_motion.emit(&"dash",1.0,0.0)
	expect(not arsenal.is_inspecting(),"real traversal signal cancels on dash")
	expect(arsenal.inspect_weapon(),"can inspect after dash")
	arsenal.input_suspended = true
	expect(not arsenal.is_inspecting() and not arsenal.inspect_weapon(),"pause clears or rejects inspection")
	arsenal.input_suspended = false

	for role in [0,1,2,3]:
		arsenal.reset_arsenal()
		arsenal.select_weapon(role)
		arsenal.tick_timers(.20)
		expect(arsenal.activate_super() and not arsenal.inspect_weapon(),"inspection waits for role %d conversion"%role)
		arsenal.tick_timers(.30)
		arsenal._process(.30)
		if role in [0,3]:
			expect(not arsenal.inspect_weapon(),"inspection does not interrupt the real saw or magazine transfer")
		arsenal.tick_timers(1.30)
		arsenal._process(1.30)
		var time := arsenal.super_remaining
		var model: Node3D = arsenal._viewmodel_rigs[role]["model"]
		var form := model.transform
		expect(arsenal.inspect_weapon(),"role %d can inspect its live super form"%role)
		arsenal._process(.57)
		expect(arsenal.is_inspecting() and is_equal_approx(arsenal._super_blend,1.0)
			and is_equal_approx(arsenal.super_remaining,time) and model.transform.is_equal_approx(form),
			"inspection presents role %d live form without folding it or owning the super timer"%role)
		arsenal.tick_timers(time+.01)
		expect(not arsenal.is_inspecting(),"super expiry interrupts inspection for role %d"%role)
	if failed == 0:
		print("CRACKSHOT WEAPON INSPECT PASS: physical I key, four timed roles, live super forms, and action priority")
	quit(1 if failed else 0)
