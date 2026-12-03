extends SceneTree
const PLAYER = preload("res://scripts/player.gd")
var failed := 0
func _initialize() -> void:
	call_deferred("check")
func fixture(at: Vector3, size: Vector3) -> void:
	var f := StaticBody3D.new()
	var c := CollisionShape3D.new()
	var b := BoxShape3D.new()
	b.size = size
	c.shape = b
	f.add_child(c)
	f.position = at
	root.add_child(f)
func expect(report: String, yes: bool) -> void:
	print(report, " ", "PASS" if yes else "FAIL")
	if not yes:
		failed += 1
func check() -> void:
	for a in ["move_left", "move_right", "move_forward", "move_back", "crouch", "jump", "sprint"]:
		InputMap.add_action(a)
	fixture(Vector3(0,-0.5,0), Vector3(100,1,100))
	# Closet begins just ahead of initial position but within a short slide step.
	fixture(Vector3(0,1.27,-17.8), Vector3(7,0.1,2))
	var p = PLAYER.new()
	p.position = Vector3(0,0.1,0)
	root.add_child(p)
	for i in 25:
		await physics_frame
	Input.action_press("move_forward")
	Input.action_press("sprint")
	for i in 180:
		if p.global_position.z <= -16.32:
			break
		await physics_frame
	expect("sprint reaches the overhang fixture", p.global_position.z <= -16.32)
	Input.action_press("crouch")
	var tallest := 0.0
	for i in 7:
		await physics_frame
		if p.global_position.z < -16.8:
			tallest = maxf(tallest, p.camera.global_position.y)
	expect("slide into low overhang keeps camera below underside (%f)" % tallest, tallest > 0.1 and tallest < 1.22)
	Input.action_release("crouch")
	Input.action_release("sprint")
	Input.action_release("move_forward")

	p.reset_player(Vector3(-10,0.1,0))
	for i in 20:
		await physics_frame
	Input.action_press("move_forward")
	for i in 25:
		await physics_frame
	var walk_speed: float = Vector2(p.velocity.x, p.velocity.z).length()
	expect("normal movement is a walk", p.movement_state == "WALK" and walk_speed > 0.0)
	Input.action_press("sprint")
	for i in 25:
		await physics_frame
	var sprint_speed: float = Vector2(p.velocity.x, p.velocity.z).length()
	expect("sprint reaches a distinct higher speed", p.movement_state == "SPRINT" and sprint_speed > walk_speed)
	Input.action_press("crouch")
	await physics_frame
	await physics_frame
	var slide_speed: float = Vector2(p.velocity.x, p.velocity.z).length()
	expect("sprint chains into a faster slide", p.is_sliding and slide_speed > sprint_speed)
	Input.action_press("jump")
	await physics_frame
	await physics_frame
	expect("slide chains into a jump without losing launch speed",
		p.movement_state == "AIRBORNE" and Vector2(p.velocity.x, p.velocity.z).length() >= slide_speed * 0.94)
	Input.action_release("jump")
	Input.action_release("sprint")
	for i in 75:
		await physics_frame
	expect("landing with crouch held returns to crouch pace",
		p.movement_state == "CROUCH" and Vector2(p.velocity.x, p.velocity.z).length() < walk_speed)
	Input.action_release("crouch")
	Input.action_release("move_forward")

	p.reset_player(Vector3(10,0.1,0))
	for i in 25:
		await physics_frame
	Input.action_press("jump")
	for i in 4:
		await physics_frame
	Input.action_release("jump")
	for i in 100:
		if p.velocity.y <= -4.0 and p.global_position.y <= 0.43:
			break
		await physics_frame
	expect("jump descends to the grounded buffer fixture", p.velocity.y <= -4.0 and p.global_position.y <= 0.43)
	await process_frame
	Input.action_press("jump")
	await physics_frame
	await physics_frame
	Input.action_release("jump")
	p.active = false
	for i in 16:
		await physics_frame
	p.active = true
	var launched := false
	for i in 22:
		await physics_frame
		if p.velocity.y > 2.0:
			launched = true
	expect("pre-pause jump edge does not launch on resume", not launched)

	p.reset_player(Vector3(18,0.12,0))
	for i in 20:
		await physics_frame
	Input.action_press("move_forward")
	Input.action_press("sprint")
	for i in 22:
		await physics_frame
	var jump_origin: float = p.global_position.y
	var jump_peak: float = jump_origin
	Input.action_press("jump")
	for i in 24:
		await physics_frame
		jump_peak = maxf(jump_peak, p.global_position.y)
	expect("first jump reaches the raised apex; holding jump never spends the second", jump_peak - jump_origin > 1.52 and p._air_jump_available)
	Input.action_release("jump")
	await physics_frame
	var chain_speed: float = Vector2(p.velocity.x, p.velocity.z).length()
	Input.action_press("jump")
	await physics_frame
	await physics_frame
	expect("a fresh second tap lifts in air and retains horizontal speed",
		p.velocity.y > 6.0 and not p._air_jump_available and Vector2(p.velocity.x, p.velocity.z).length() > chain_speed * 0.98)
	Input.action_release("jump")
	await physics_frame
	var before_third: float = p.velocity.y
	Input.action_press("jump")
	await physics_frame
	await physics_frame
	expect("a third airborne press cannot push off", p.velocity.y < before_third and not p._air_jump_available)
	Input.action_release("jump")
	Input.action_release("move_forward")
	Input.action_release("sprint")
	for i in 90:
		await physics_frame
	expect("landing restores the second jump", p.is_on_floor() and p._air_jump_available)

	fixture(Vector3(30,4.5,0), Vector3(4,1,4))
	p.reset_player(Vector3(30,5.12,0))
	for i in 20:
		await physics_frame
	Input.action_press("move_forward")
	for i in 60:
		await physics_frame
		if not p.is_on_floor():
			break
	expect("ledge fixture enters coyote window", not p.is_on_floor() and p.global_position.y > 4.6)
	Input.action_press("jump")
	await physics_frame
	await physics_frame
	expect("coyote jump remains the ground jump, preserving the second tap",
		p.velocity.y > 8.0 and p._air_jump_available)
	Input.action_release("jump")
	Input.action_release("move_forward")
	p.reset_player(Vector3(19,0.12,0))
	expect("reset removes old camera position and restores air jump",
		p.camera.global_position.is_equal_approx(Vector3(19,1.77,0)) and p._air_jump_available)

	var motion := InputEventMouseMotion.new()
	motion.relative = Vector2(270.0, -190.0)
	motion.screen_relative = Vector2(30.0, -11.0)
	p._apply_mouse_motion(motion)
	var original_aim: Vector3 = p.camera.global_basis.z
	expect("look is immediate and uses unscaled pixel delta",
		is_equal_approx(p.rotation.y, -30.0 * p.look_sensitivity) and original_aim.y < 0.0)
	p.reset_player(Vector3(19,0.12,0))
	motion.relative = Vector2(15.0, -2.0)
	p._apply_mouse_motion(motion)
	expect("viewport scale cannot change the same raw aim movement", p.camera.global_basis.z.is_equal_approx(original_aim))
	p.aim_fov = 38.0
	for i in 45:
		await physics_frame
	expect("scope narrows camera FOV smoothly", absf(p.camera.fov - 38.0) < 0.3)
	p.aim_fov = 0.0
	for i in 45:
		await physics_frame
	expect("unscoping returns smoothly to base FOV", absf(p.camera.fov - p.base_fov) < 0.3)

	fixture(Vector3(36,3.20,0), Vector3(4,0.16,4))
	p.reset_player(Vector3(36,0.12,0))
	for i in 20:
		await physics_frame
	Input.action_press("jump")
	var maximum_feet: float = 0.0
	var head_hit := false
	for i in 19:
		await physics_frame
		maximum_feet = maxf(maximum_feet, p.global_position.y)
		head_hit = head_hit or p.is_on_ceiling()
	Input.action_release("jump")
	await physics_frame
	Input.action_press("jump")
	for i in 16:
		await physics_frame
		maximum_feet = maxf(maximum_feet, p.global_position.y)
	Input.action_release("jump")
	expect("neither jump passes through the overhead collision", head_hit and maximum_feet < 1.33)

	p.reset_player(Vector3(19,0.12,0))
	for i in 20:
		await physics_frame
	var old_fps_limit := Engine.max_fps
	Engine.max_fps = 180
	Input.action_press("move_forward")
	var prior_body: Vector3 = p.global_position
	var prior_view: Vector3 = p.camera.global_position
	var translated_between_ticks := false
	for i in 90:
		await process_frame
		if p.global_position.is_equal_approx(prior_body) and absf(p.camera.global_position.z - prior_view.z) > 0.0003:
			translated_between_ticks = true
		prior_body = p.global_position
		prior_view = p.camera.global_position
	Input.action_release("move_forward")
	Engine.max_fps = old_fps_limit
	expect("the rendered camera advances between fixed player physics updates", translated_between_ticks)
	if failed == 0:
		print("CRACKSHOT MOVEMENT PASS: states, slide-jump, double-jump, ceiling, pause, raw look, and scope")
	quit(0 if failed == 0 else 1)
