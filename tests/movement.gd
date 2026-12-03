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
	for a in ["move_left", "move_right", "move_forward", "move_back", "crouch", "jump", "sprint", "lean_left", "lean_right"]:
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
	var bob_before_slide: float = p._bob_strength
	expect("sprint reaches a distinct higher speed", p.movement_state == "SPRINT" and sprint_speed > walk_speed)
	Input.action_press("crouch")
	await physics_frame
	await physics_frame
	var slide_speed: float = Vector2(p.velocity.x, p.velocity.z).length()
	expect("sprint chains into a faster slide", p.is_sliding and slide_speed > sprint_speed)
	expect("slide starts fading the gait bob without clearing it instantly",
		p._bob_strength > 0.0 and p._bob_strength < bob_before_slide)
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

	p.reset_player(Vector3(-29,0.12,0))
	motion.screen_relative = Vector2(22.0, -14.0)
	p._apply_mouse_motion(motion, true)
	p._drain_pending_mouse_look(1.0 / 60.0)
	expect("normal Web input fits into the next rendered frame in full",
		is_equal_approx(p.rotation.y, -22.0 * p.look_sensitivity) and p._web_look_pending.is_zero_approx())
	p.reset_player(Vector3(-29,0.12,0))
	# A group of perfectly legal packets can arrive in one browser tick.
	motion.screen_relative = Vector2(100.0, -50.0)
	for i in 6:
		p._apply_mouse_motion(motion, true)
	p._drain_pending_mouse_look(1.0 / 30.0)
	expect("a grouped Web burst cannot turn past the cap in one frame",
		absf(p.rotation.y) < 0.24 and p.rotation.y < -0.12 and p._web_look_pending.length() > 0.8)
	for i in 12:
		p._drain_pending_mouse_look(1.0 / 60.0)
	expect("a deliberate quick Web flick preserves all yaw and pitch over subsequent frames",
		is_equal_approx(p.rotation.y, -600.0 * p.look_sensitivity)
		and is_equal_approx(p._pitch, 300.0 * p.look_sensitivity)
		and p._web_look_pending.is_zero_approx())
	var aim_before_warp: Vector3 = p.camera.global_basis.z
	var eye_before_warp: Vector3 = p.camera.global_position
	motion.screen_relative = Vector2(1498.0, 561.0)
	p._apply_mouse_motion(motion, true)
	motion.screen_relative = Vector2(-1502.0, -574.0)
	p._apply_mouse_motion(motion, true)
	p._drain_pending_mouse_look(1.0 / 60.0)
	expect("Web viewport-sized input and reciprocal snapback leave aim and eye unchanged",
		p.camera.global_basis.z.is_equal_approx(aim_before_warp) and p.camera.global_position.is_equal_approx(eye_before_warp))
	motion.screen_relative = Vector2(1498.0, 0.0)
	p._apply_mouse_motion(motion)
	var yaw_dir_before := Vector2(aim_before_warp.x, aim_before_warp.z).normalized()
	var yaw_dir_after := Vector2(p.camera.global_basis.z.x, p.camera.global_basis.z.z).normalized()
	expect("without the Web guard, the injected packet reproduces a near-half-turn",
		yaw_dir_after.dot(yaw_dir_before) < -0.95)
	motion.screen_relative = Vector2(360.0, 0.0)
	p._apply_mouse_motion(motion, true)
	p.active = false
	p.active = true
	expect("pause discards unrendered look packets", p._web_look_pending.is_zero_approx())
	p.reset_player(Vector3(-29,0.12,0))
	p.rotation.y = PI - 0.018
	motion.screen_relative = Vector2.ZERO
	p._apply_mouse_motion(motion)
	var aim_before_wrap: Vector3 = p.camera.global_basis.z
	motion.screen_relative = Vector2(-21.0, 0.0)
	p._apply_mouse_motion(motion)
	expect("crossing the +pi/-pi yaw seam keeps the camera angle continuous",
		p.rotation.y < -3.0 and p.camera.global_basis.z.dot(aim_before_wrap) > 0.99)

	p.reset_player(Vector3(-30,0.12,0))
	for i in 24:
		await physics_frame
	var unleaned_eye: Vector3 = p.camera.global_position
	var feet_at_lean: Vector3 = p.global_position
	Input.action_press("lean_left")
	for i in 34:
		await physics_frame
	expect("toggling lean left shifts only the view", p.camera.global_position.x < unleaned_eye.x - 0.48
		and p.global_position.is_equal_approx(feet_at_lean) and p.camera.global_basis.y.x < -0.03)
	Input.action_release("lean_left")
	for i in 20:
		await physics_frame
	expect("releasing Q leaves lean toggled", p.camera.global_position.x < unleaned_eye.x - 0.48)
	Input.action_press("lean_left")
	for i in 34:
		await physics_frame
	expect("pressing the same lean twice smoothly centers", absf(p.camera.global_position.x - unleaned_eye.x) < 0.01)
	Input.action_release("lean_left")
	fixture(Vector3(-29.50,1.35,0), Vector3(0.12,2.7,3))
	for i in 4:
		await physics_frame
	Input.action_press("lean_right")
	for i in 34:
		await physics_frame
	expect("the view leans beside a wall without crossing it or moving the body",
		p.camera.global_position.x > -29.75 and p.camera.global_position.x < -29.64
		and p.global_position.is_equal_approx(feet_at_lean))
	Input.action_release("lean_right")
	Input.action_press("lean_left")
	for i in 31:
		await physics_frame
	expect("pressing the opposite lean switches sides", p.camera.global_position.x < unleaned_eye.x - 0.48)
	Input.action_release("lean_left")
	p.reset_player(Vector3(-30,0.12,0))
	expect("reset clears toggled lean and recenters immediately",
		absf(p.camera.global_position.x - unleaned_eye.x) < 0.001 and p._lean_direction == 0)

	p.reset_player(Vector3(-36,0.12,0))
	var steps: Array[StringName] = []
	p.footstep.connect(func(gait: StringName) -> void: steps.append(gait))
	for i in 20:
		await physics_frame
	expect("idle creates no steps and four original WAVs are ready",
		steps.is_empty() and p._step_samples.size() == 4 and p._step_samples[0].data.size() > 1000)
	Input.action_press("move_forward")
	var minimum_eye: float = INF
	var maximum_eye: float = -INF
	var maximum_view_step := 0.0
	var previous_eye: float = p._head.position.y
	for i in 90:
		await physics_frame
		minimum_eye = minf(minimum_eye, p.camera.global_position.y)
		maximum_eye = maxf(maximum_eye, p.camera.global_position.y)
		maximum_view_step = maxf(maximum_view_step, absf(p._head.position.y - previous_eye))
		previous_eye = p._head.position.y
	var walk_bob_range := maximum_eye - minimum_eye
	expect("walking has visible but smooth stride bob with footsteps (range %.3f, step %.3f, sounds %d)" % [
		walk_bob_range, maximum_view_step, steps.size()],
		walk_bob_range > 0.018 and walk_bob_range < 0.058 and maximum_view_step < 0.014
		and p.camera.global_basis.z.is_equal_approx(Vector3.BACK)
		and steps.size() >= 3 and steps.count(&"walk") == steps.size())
	Input.action_press("sprint")
	for i in 17:
		await physics_frame
	minimum_eye = INF
	maximum_eye = -INF
	maximum_view_step = 0.0
	previous_eye = p._head.position.y
	for i in 48:
		await physics_frame
		minimum_eye = minf(minimum_eye, p.camera.global_position.y)
		maximum_eye = maxf(maximum_eye, p.camera.global_position.y)
		maximum_view_step = maxf(maximum_view_step, absf(p._head.position.y - previous_eye))
		previous_eye = p._head.position.y
	expect("sprint bob is noticeably stronger without individual height snaps (range %.3f, step %.3f)" % [
		maximum_eye - minimum_eye, maximum_view_step],
		maximum_eye - minimum_eye > walk_bob_range * 1.7 and maximum_view_step < 0.026)
	p.aim_fov = 38.0
	for i in 33:
		await physics_frame
	expect("scoping damps rather than stuttering the sprint bob", p._bob_strength > 0.008 and p._bob_strength < 0.019)
	Input.action_release("sprint")
	p.aim_fov = 0.0
	for i in 20:
		await physics_frame
	var before_jump_bob: float = p._bob_strength
	var last_step_count := steps.size()
	Input.action_press("jump")
	for i in 3:
		await physics_frame
	expect("jump fades existing bob instead of resetting or continuing the stride", p._bob_strength > 0.0 and p._bob_strength < before_jump_bob)
	for i in 29:
		await physics_frame
	expect("airborne bob decays to neutral and produces no grounded footsteps",
		p._bob_strength < 0.002 and steps.size() == last_step_count)
	Input.action_release("jump")
	Input.action_release("move_forward")
	for i in 54:
		await physics_frame
	expect("a stationary player returns smoothly to its neutral eye height",
		p._bob_strength < 0.001 and absf(p.camera.global_position.y - p.global_position.y - 1.65) < 0.005)
	p.active = false
	expect("pause immediately stops any footstep tail", not p._step_audio.playing)

	var impulse := Vector2(deg_to_rad(4.0), deg_to_rad(2.0))
	p.reset_player(Vector3(-24,0.12,0))
	var stable_eye: Vector3 = p.camera.global_position
	p.apply_weapon_recoil(impulse.x, impulse.y)
	expect("first shot is still aimed where the player aimed before the queued kick",
		p.camera.global_basis.z.is_equal_approx(Vector3.BACK))
	p._process(1.0 / 60.0)
	var baseline_recoil: Vector2 = p._weapon_kick
	var shot_forward: Vector3 = -p.camera.global_basis.z
	expect("real camera ray kicks up and left on positive pitch and yaw",
		shot_forward.y > 0.03 and shot_forward.x < -0.015
		and p.rotation.is_zero_approx() and is_zero_approx(p._pitch)
		and p.camera.global_position.is_equal_approx(stable_eye))
	for i in 48:
		p._process(1.0 / 60.0)
	expect("kick returns toward unmodified aim without a manual correction",
		p.camera.global_basis.z.distance_to(Vector3.BACK) < 0.0002)

	p.reset_player(Vector3(-24,0.12,0))
	p.aim_fov = 38.0
	p.apply_weapon_recoil(impulse.x, impulse.y)
	p._process(1.0 / 60.0)
	expect("scoping reduces both axes of recoil", p._weapon_kick.is_equal_approx(baseline_recoil * 0.55))
	p.reset_player(Vector3(-24,0.12,0))
	Input.action_press("crouch")
	for i in 3:
		await physics_frame
	p.apply_weapon_recoil(impulse.x, -impulse.y)
	p._process(1.0 / 60.0)
	expect("crouching reduces both axes and negative yaw kicks right",
		p.is_crouched and p._weapon_kick.is_equal_approx(baseline_recoil * Vector2(0.70, -0.70))
		and (-p.camera.global_basis.z).x > 0.0)
	p.reset_player(Vector3(-24,0.12,0))
	for i in 3:
		await physics_frame
	p.aim_fov = 38.0
	p.apply_weapon_recoil(impulse.x, impulse.y)
	p._process(1.0 / 60.0)
	expect("crouched scoping intentionally combines the two recoil reductions",
		p._weapon_kick.is_equal_approx(baseline_recoil * (0.55 * 0.70)))
	Input.action_release("crouch")

	p.reset_player(Vector3(-24,0.12,0))
	Input.action_press("move_forward")
	for i in 24:
		await physics_frame
	var velocity_without_recoil: Vector3 = p.velocity
	p.apply_weapon_recoil(impulse.x, impulse.y)
	for i in 5:
		await physics_frame
	expect("recoil does not steer the player or interrupt walking",
		p.movement_state == "WALK" and absf(p.velocity.x) < 0.001
		and absf(p.velocity.z - velocity_without_recoil.z) < 0.001 and p._weapon_kick.length() > 0.001)
	motion.screen_relative = Vector2(-36.0, -10.0)
	p._apply_mouse_motion(motion)
	expect("active kick does not change the raw yaw or pitch applied from mouse input",
		absf(p.rotation.y - 36.0 * p.look_sensitivity) < 0.0001
		and absf(p._pitch - 10.0 * p.look_sensitivity) < 0.0001)
	Input.action_release("move_forward")
	p.reset_player(Vector3(-24,0.12,0))
	expect("reset clears all remaining recoil and camera rotation",
		p._recoil_target.is_zero_approx() and p._weapon_kick.is_zero_approx()
		and p.camera.global_basis.z.is_equal_approx(Vector3.BACK))
	if failed == 0:
		print("CRACKSHOT MOVEMENT PASS: movement, scope, browser look guard, lean, footsteps, smooth bob, and real aim recoil")
	quit(0 if failed == 0 else 1)
