extends SceneTree
const PLAYER = preload("res://scripts/player.gd")
const ARSENAL = preload("res://scripts/arsenal.gd")
const ENEMY = preload("res://scripts/enemy.gd")
const BREACH_PANEL = preload("res://scripts/arena_prop.gd")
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
	for a in ["move_left", "move_right", "move_forward", "move_back", "crouch", "jump", "sprint", "dash", "fire", "grenade", "special", "reload", "melee", "weapon_1", "weapon_2", "weapon_3", "weapon_4"]:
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
		if p.global_position.z <= -15.95:
			break
		await physics_frame
	expect("sprint reaches the overhang fixture", p.global_position.z <= -15.95)
	Input.action_press("crouch")
	var tallest := 0.0
	for i in 12:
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
	expect("full sprint is exactly 30 mph at world scale", p.movement_state == "SPRINT" and absf(sprint_speed * (3600.0 / 1609.344) - 30.0) < 0.02 and sprint_speed > walk_speed)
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

	# Long flat track: retain the entry burst but spend it even with both keys held.
	p.reset_player(Vector3(35,0.1,30))
	for i in 20:
		await physics_frame
	Input.action_press("move_forward")
	Input.action_press("sprint")
	for i in 25:
		await physics_frame
	Input.action_press("crouch")
	for i in 8:
		await physics_frame
	var entry_speed: float = Vector2(p.velocity.x,p.velocity.z).length()
	for i in 66:
		await physics_frame
	var first_speed: float = Vector2(p.velocity.x,p.velocity.z).length()
	for i in 60:
		await physics_frame
	var later_speed: float = Vector2(p.velocity.x,p.velocity.z).length()
	expect("a held flat slide spends its entry momentum rather than accelerating",
		entry_speed > sprint_speed and first_speed < entry_speed - 2.0
		and later_speed < first_speed - 2.0
		and (p.is_sliding or (p.is_crouched and absf(later_speed-PLAYER.CROUCH_SPEED)<.05)))
	var restarted := false
	for i in 150:
		await physics_frame
		if i >= 70:
			restarted = restarted or p.is_sliding
	expect("holding both inputs settles to crouch pace without relaunching",
		not restarted and p.is_crouched and absf(Vector2(p.velocity.x,p.velocity.z).length() - PLAYER.CROUCH_SPEED) < .05)
	Input.action_release("crouch")
	await physics_frame
	await physics_frame
	expect("releasing crouch lets sprint resume normally",p.is_sprinting and not p.is_sliding)
	Input.action_release("move_forward")
	Input.action_release("sprint")

	# A speed built up over a longer run still stops against a thin collider.
	p.reset_player(Vector3(41,0.1,10))
	fixture(Vector3(41,1.35,1.25),Vector3(4,2.7,0.12))
	for i in 20:
		await physics_frame
	Input.action_press("move_forward")
	Input.action_press("sprint")
	for i in 25:
		await physics_frame
	Input.action_press("crouch")
	for i in 3:
		await physics_frame
	p.velocity.z = -150.0
	await physics_frame
	await physics_frame
	expect("active grounded slides hard-limit even extreme pre-existing momentum",
		p.is_sliding and Vector2(p.velocity.x,p.velocity.z).length()<=PLAYER.SLIDE_SPEED_LIMIT+0.025)
	Input.action_release("move_forward")
	Input.action_release("sprint")
	for i in 29:
		await physics_frame
	expect("capped slide still sweeps and stops against a thin wall",p.global_position.z > 1.54 and p.global_position.z < 1.78)
	var rest: Vector3 = p.global_position
	p.rotation.y += PI * 0.5
	for i in 36:
		await physics_frame
	expect("crouch held after a blocked slide never reaccelerates along the new camera heading",
		p.is_crouched and not p.is_sliding and p.global_position.distance_to(rest)<0.05)
	Input.action_release("crouch")
	p.rotation.y = 0.0

	# The feet climb the lip, not through it; a tall face or overhead
	# obstruction must still require the normal movement controls.
	fixture(Vector3(12,0.225,4.0),Vector3(4,0.45,4))
	fixture(Vector3(20,0.50,4.0),Vector3(4,1.0,4))
	fixture(Vector3(27,0.225,4.0),Vector3(4,0.45,4))
	fixture(Vector3(27,2.14,6.12),Vector3(4,0.30,1.9))
	p.reset_player(Vector3(12,0.1,8))
	for i in 20:
		await physics_frame
	Input.action_press("move_forward")
	for i in 28:
		await physics_frame
	expect("forward walk automatically climbs a squared 45 cm ledge without spending a jump",
		p.global_position.z<5.72 and absf(p.global_position.y-0.45)<0.07 and p.is_on_floor() and p._air_jump_available)
	Input.action_release("move_forward")
	p.reset_player(Vector3(20,0.1,8))
	for i in 18:
		await physics_frame
	Input.action_press("move_forward")
	for i in 28:
		await physics_frame
	expect("auto step never climbs a full wall",p.global_position.z>6.27 and p.global_position.y<0.12)
	Input.action_release("move_forward")
	p.reset_player(Vector3(27,0.1,8))
	for i in 18:
		await physics_frame
	Input.action_press("move_forward")
	for i in 28:
		await physics_frame
	expect("auto step rejects a small ledge with a blocked overhead capsule sweep",
		p.global_position.z>6.27 and p.global_position.y<0.12)
	Input.action_release("move_forward")

	# Vertical surfaces hold while Space is down, with capsule collision and
	# no automatic re-grab into an obstructing ceiling.
	fixture(Vector3(33,4.0,11.0),Vector3(4,8,0.24))
	fixture(Vector3(38,4.0,11.0),Vector3(4,8,0.24))
	fixture(Vector3(38,3.56,12.03),Vector3(4,0.24,2.2))
	p.reset_player(Vector3(33,0.1,11.55))
	for i in 18:
		await physics_frame
	Input.action_press("jump")
	for i in 56:
		await physics_frame
	expect("holding Space grips a solid wall and climbs beyond ordinary jump height",
		p.global_position.y>3.5 and p.is_wall_climbing and p.movement_state=="CLIMB" and p.global_position.z>11.40
		and p._air_jump_available)
	Input.action_release("jump")
	for i in 35:
		await physics_frame
	expect("releasing Space lets go and restores normal gravity",not p.is_wall_climbing and p.velocity.y<0.0)
	p.reset_player(Vector3(38,0.1,11.55))
	for i in 18:
		await physics_frame
	Input.action_press("jump")
	var highest := 0.0
	for i in 62:
		await physics_frame
		highest = maxf(highest,p.global_position.y)
	expect("wall climbing stops at real overhead collision without repeated grabs",
		highest>1.35 and highest<1.66 and not p.is_wall_climbing and p._wall_climb_blocked)
	Input.action_release("jump")

	fixture(Vector3(-18,2.1,18),Vector3(6,4.2,6))
	p.reset_player(Vector3(-18,0.1,21.43))
	for i in 18:
		await physics_frame
	Input.action_press("jump")
	var mantle_frames := 0
	var detached_early := false
	var last_feet: Vector3 = p.global_position
	var largest_mantle_shift := 0.0
	for i in 128:
		await physics_frame
		if p.is_mantling:
			mantle_frames += 1
			largest_mantle_shift = maxf(largest_mantle_shift,last_feet.distance_to(p.global_position))
			detached_early = detached_early or (p.global_position.z<21.0 and p.global_position.y<4.2)
		last_feet = p.global_position
	expect("climber can crest a finite wall onto its rooftop without a second key",
		p.is_on_floor() and absf(p.global_position.y-4.2)<.06 and p.global_position.z<20.7 and not p.is_wall_climbing)
	expect("mantle sweeps the body up and over instead of snapping through the ledge",
		mantle_frames>10 and largest_mantle_shift<.17 and not detached_early)
	Input.action_release("jump")

	# A narrow divider isn't a rooftop; a proper roof with low headroom
	# must also fail even though there is visible horizontal support.
	fixture(Vector3(-26,2.1,18),Vector3(4,4.2,.3))
	fixture(Vector3(-34,2.1,18),Vector3(6,4.2,6))
	fixture(Vector3(-34,6.05,18.35),Vector3(6,.34,6.7))
	for ledge: Vector2 in [Vector2(-26,18.55),Vector2(-34,21.43)]:
		p.reset_player(Vector3(ledge.x,.1,ledge.y))
		for i in 18:
			await physics_frame
		Input.action_press("jump")
		var climbed := false
		var mantled := false
		for i in 110:
			await physics_frame
			climbed = climbed or p.is_wall_climbing
			mantled = mantled or p.is_mantling
		expect("mantle rejects bad support or headroom (%.0f)" % ledge.x,
			climbed and not mantled and (ledge.x==-26 or p.global_position.z>=ledge.y-.13))
		Input.action_release("jump")

	p.reset_player(Vector3(10,9,8))
	for i in 3:
		await physics_frame
	p.velocity = Vector3(27,0,0)
	await physics_frame
	await physics_frame
	expect("slide cap never reduces independent airborne velocity",p.velocity.x>26.5)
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
	await _check_impulse_boots(p)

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


	# Releasing crouch below a slab only 1 cm shorter than the standing
	# capsule used to overlap the roof. Walking out must still stand up.
	fixture(Vector3(120,-.5,-120),Vector3(18,1,12))
	fixture(Vector3(120,1.86,-120),Vector3(2,.10,2))
	p.reset_player(Vector3(117.75,.025,-120))
	Input.action_press(&"crouch")
	for i in 12:
		await physics_frame
	Input.action_press(&"move_right")
	for i in 34:
		await physics_frame
	Input.action_release(&"move_right")
	for i in 8:
		await physics_frame
	expect("crouch traversal reaches the center of the marginal overhang",
		p.is_crouched and absf(p.global_position.x-120.0)<.75)
	Input.action_release(&"crouch")
	for i in 15:
		await physics_frame
	expect("crouch release under a marginal overhang never expands into collision",
		p.is_crouched and is_equal_approx(p._capsule.height,PLAYER.CROUCH_HEIGHT))
	Input.action_press(&"move_right")
	for i in 35:
		await physics_frame
	Input.action_release(&"move_right")
	expect("clearing a marginal overhang restores standing on the same floor",
		not p.is_crouched and is_equal_approx(p._capsule.height,PLAYER.STAND_HEIGHT) and p.global_position.x>121.4)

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

	p.reset_player(Vector3(-31,0.12,0))
	for i in 20:
		await physics_frame
	var feet_before_dash: Vector3 = p.global_position
	Input.action_press("dash")
	for i in 7:
		await physics_frame
	expect("dash defaults forward and moves the collision body rapidly", p.global_position.z < feet_before_dash.z - 1.8
		and absf(p.global_position.x - feet_before_dash.x) < 0.03 and p.movement_state == "DASH")
	for i in 58:
		await physics_frame
	expect("holding Q never repeats a dash", p._dash_remaining <= 0.0 and p._dash_cooldown <= 0.0)
	Input.action_release("dash")
	await physics_frame
	Input.action_press("move_right")
	Input.action_press("dash")
	for i in 6:
		await physics_frame
	expect("a second press after cooldown dashes in the held direction", p.global_position.x > feet_before_dash.x + 1.4
		and p.movement_state == "DASH")
	var paused_feet: Vector3 = p.global_position
	p.active = false
	for i in 10:
		await physics_frame
	p.active = true
	Input.action_release("move_right")
	for i in 3:
		await physics_frame
	expect("pause does not store a dash press or restart its burst", p._dash_remaining <= 0.0
		and p.global_position.distance_to(paused_feet) < 0.85)
	Input.action_release("dash")

	fixture(Vector3(-30,1.35,-1.55), Vector3(4,2.7,0.12))
	p.reset_player(Vector3(-30,0.12,0))
	for i in 20:
		await physics_frame
	Input.action_press("dash")
	for i in 12:
		await physics_frame
	expect("capsule dash stops at a thin solid wall", p.global_position.z > -1.17 and p.global_position.z < -1.05
		and p._dash_remaining <= 0.0)
	Input.action_release("dash")

	p.reset_player(Vector3(-24, 20, 0))
	for i in 4:
		await physics_frame
	Input.action_press("dash")
	for i in 6:
		await physics_frame
	expect("air dash retains gravity and spends one air charge", not p._air_dash_available and p.velocity.y < 0.0
		and p.movement_state == "DASH")
	Input.action_release("dash")
	for i in 47:
		await physics_frame
	Input.action_press("dash")
	await physics_frame
	await physics_frame
	expect("cooldown does not grant a second dash before landing", not p.is_on_floor() and p._dash_remaining <= 0.0 and p._dash_cooldown <= 0.0)
	Input.action_release("dash")
	for i in 35:
		await physics_frame
	expect("landing restores the air charge", p.is_on_floor() and p._air_dash_available)

	p.reset_player(Vector3(-36,0.12,0))
	var steps: Array[StringName] = []
	p.footstep.connect(func(gait: StringName) -> void: steps.append(gait))
	for i in 20:
		await physics_frame
	expect("idle creates no steps and the stone clip can be loaded",
		steps.is_empty() and p.FIELD_AUDIO.sample(&"stone").data.size() > 1000)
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
	var baseline_recoil := Vector2(p._pitch, p.rotation.y)
	var shot_forward: Vector3 = -p.camera.global_basis.z
	expect("real camera ray kicks up and left without moving the camera anchor",
		shot_forward.y > 0.03 and shot_forward.x < -0.015
		and p.camera.global_position.is_equal_approx(stable_eye))
	for i in 48:
		p._process(1.0 / 60.0)
	var settled_aim: Vector3 = p.camera.global_basis.z
	for i in 20:
		p._process(1.0 / 60.0)
	expect("recoil moves the real aim, settles, and never automatically recenters",
		absf(p._pitch - impulse.x) < 0.0001 and absf(p.rotation.y - impulse.y) < 0.0001
		and p.camera.global_basis.z.is_equal_approx(settled_aim) and p._recoil_pending.is_zero_approx())

	p.reset_player(Vector3(-24,0.12,0))
	p.aim_fov = 38.0
	p.apply_weapon_recoil(impulse.x, impulse.y)
	p._process(1.0 / 60.0)
	expect("scoping reduces both axes of recoil", Vector2(p._pitch, p.rotation.y).is_equal_approx(baseline_recoil * 0.55))
	p.reset_player(Vector3(-24,0.12,0))
	Input.action_press("crouch")
	for i in 3:
		await physics_frame
	p.apply_weapon_recoil(impulse.x, -impulse.y)
	p._process(1.0 / 60.0)
	expect("crouching reduces both axes and negative yaw kicks right",
		p.is_crouched and Vector2(p._pitch, p.rotation.y).is_equal_approx(baseline_recoil * Vector2(0.70, -0.70))
		and (-p.camera.global_basis.z).x > 0.0)
	p.reset_player(Vector3(-24,0.12,0))
	for i in 3:
		await physics_frame
	p.aim_fov = 38.0
	p.apply_weapon_recoil(impulse.x, impulse.y)
	p._process(1.0 / 60.0)
	expect("crouched scoping intentionally combines the two recoil reductions",
		Vector2(p._pitch, p.rotation.y).is_equal_approx(baseline_recoil * (0.55 * 0.70)))
	Input.action_release("crouch")

	p.reset_player(Vector3(-24,0.12,0))
	Input.action_press("move_forward")
	for i in 24:
		await physics_frame
	var velocity_without_recoil: Vector3 = p.velocity
	p.apply_weapon_recoil(impulse.x, impulse.y)
	p._process(1.0 / 60.0)
	expect("recoil itself never injects physical movement", p.velocity.is_equal_approx(velocity_without_recoil))
	for i in 5:
		await physics_frame
	expect("new aim leaves the player walking at normal speed",
		p.movement_state == "WALK" and absf(p.velocity.length() - velocity_without_recoil.length()) < 0.2)
	var pre_mouse_aim := Vector2(p._pitch, p.rotation.y)
	motion.screen_relative = Vector2(36.0, 10.0)
	p._apply_mouse_motion(motion)
	expect("raw mouse input counters recoil in full, without waiting for the impulse",
		absf(p.rotation.y - pre_mouse_aim.y + 36.0 * p.look_sensitivity) < 0.0001
		and absf(p._pitch - pre_mouse_aim.x + 10.0 * p.look_sensitivity) < 0.0001)
	Input.action_release("move_forward")
	p.apply_weapon_recoil(impulse.x, impulse.y)
	p._process(1.0 / 60.0)
	var before_pause_recoil: Vector3 = p.camera.global_basis.z
	p.active = false
	p.active = true
	for i in 10:
		p._process(1.0 / 60.0)
	expect("pause discards uncommitted recoil while preserving aim already applied",
		p._recoil_pending.is_zero_approx() and p.camera.global_basis.z.is_equal_approx(before_pause_recoil))
	p.reset_player(Vector3(-24,0.12,0))
	p.rotation.y = PI - 0.015
	p._render_view()
	var recoil_wrap_before: Vector3 = p.camera.global_basis.z
	p.apply_weapon_recoil(0.0, impulse.y)
	for i in 20:
		p._process(1.0 / 60.0)
	expect("positive recoil crosses the yaw seam with a continuous camera angle",
		p.rotation.y < -3.0 and p.camera.global_basis.z.dot(recoil_wrap_before) > 0.99)
	p.reset_player(Vector3(-24,0.12,0))
	expect("reset clears all remaining recoil and camera rotation",
		p._recoil_pending.is_zero_approx()
		and p.camera.global_basis.z.is_equal_approx(Vector3.BACK))

	for i in 4:
		p.add_melee_kill()
	expect("four melee kills cannot activate a shield", not p.activate_energy_shield() and p.shield_kills == 4)
	for i in 3:
		p.add_melee_kill()
	expect("shield banks at most five kills and consumes exactly five on activation", p.shield_kills == 5
		and p.activate_energy_shield() and p.shield_kills == 0 and is_equal_approx(p.shield_remaining, 4.0))
	p.take_damage(70.0)
	Input.action_press("move_forward")
	var shield_feet: Vector3 = p.global_position
	for i in 12:
		await physics_frame
	Input.action_release("move_forward")
	expect("shield blocks actual damage without disabling movement", p.health == 100.0
		and p.global_position.distance_to(shield_feet) > 0.25)
	p.active = false
	var shield_paused: float = p.shield_remaining
	for i in 15:
		await physics_frame
	expect("shield countdown pauses with the game", is_equal_approx(shield_paused, p.shield_remaining))
	p.active = true
	p.set_finisher_locked(true)
	for i in 30:
		await physics_frame
	expect("shield countdown remains independent of finisher", p.shield_remaining < shield_paused - 0.4)
	p.set_finisher_locked(false)
	for i in 245:
		await physics_frame
	p.take_damage(10.0)
	expect("shield expires after the active interval and normal damage resumes", p.shield_remaining == 0.0
		and is_equal_approx(p.health, 90.0))
	p.add_melee_kill()
	p.reset_player(Vector3(0, 0.12, 0))
	expect("restart clears shield progress and duration", p.shield_remaining == 0.0 and p.shield_kills == 0)
	p.take_damage(50.0)
	for i in 140:
		await physics_frame
	expect("received damage delays healing until a full 2.5 active seconds", is_equal_approx(p.health, 50.0))
	p.active = false
	var regen_wait_before_pause: float = p._regen_wait
	for i in 22:
		await physics_frame
	expect("pause freezes both the regen delay and health",
		is_equal_approx(p._regen_wait, regen_wait_before_pause) and is_equal_approx(p.health, 50.0))
	p.active = true
	p.set_melee_invulnerable(true)
	p.take_damage(20.0)
	p.set_melee_invulnerable(false)
	expect("blocked hits do not restart regeneration", is_equal_approx(p._regen_wait, regen_wait_before_pause))
	for i in 17:
		await physics_frame
	expect("rapid regeneration starts after the active delay", p.health > 52.0 and p.health < 59.0)
	p.take_damage(10.0)
	var health_after_hit: float = p.health
	for i in 15:
		await physics_frame
	expect("a later hit immediately postpones regen again", is_equal_approx(p.health, health_after_hit) and p._regen_wait > 2.20)
	p._tick_health_regen(10.0)
	expect("fast healing caps at full health", is_equal_approx(p.health, 100.0))
	p.commander_perks[&"medweave"] = true
	p.take_damage(20.0)
	_expect_exact_regen_bonus(p)
	p.commander_perks.erase(&"medweave")
	p.take_damage(500.0)
	p._tick_health_regen(10.0)
	expect("a dead player never regenerates", is_zero_approx(p.health) and not p.active)

	p.reset_player(Vector3(-24,0.12,0))
	p.aim_fov = 38.0
	Input.action_press("move_forward")
	for i in 20:
		await physics_frame
	var feet_before_finisher: Vector3 = p.global_position
	var aim_before_finisher: Vector3 = p.camera.global_basis.z
	var world_eye_before: Vector3 = p.camera.global_position
	var scope_before_finisher: float = p.camera.fov
	p.set_finisher_locked(true)
	p._apply_mouse_motion(motion)
	p.apply_weapon_recoil(impulse.x, impulse.y)
	for i in 8:
		await physics_frame
	expect("finisher lock freezes feet and aim without an automatic camera move",
		p.global_position.is_equal_approx(feet_before_finisher) and p.camera.global_position.is_equal_approx(world_eye_before)
		and p.camera.global_basis.z.is_equal_approx(aim_before_finisher) and p._recoil_pending.is_zero_approx())
	expect("a locked finisher smoothly releases scoped FOV without changing view angle",
		scope_before_finisher < 44.0 and p.camera.fov > scope_before_finisher + 10.0 and p.camera.fov < p.base_fov)
	p.set_finisher_camera(Vector3(0.09, -0.08, 0.05), Vector3(0.06, 0.04, 0.02))
	expect("caller-supplied finisher offsets affect only the camera",
		p.camera.global_position.distance_to(world_eye_before) > 0.09
		and not p.camera.global_basis.z.is_equal_approx(aim_before_finisher)
		and p.global_position.is_equal_approx(feet_before_finisher) and p.rotation.is_zero_approx())
	p.set_finisher_camera(Vector3.ZERO, Vector3.ZERO)
	p.move_and_collide(Vector3(0.13, 0.0, 0.0))
	var externally_stepped: Vector3 = p.global_position - feet_before_finisher
	p.advance_finisher_camera(externally_stepped)
	expect("a scripted colliding finisher step creates an interpolated camera span",
		externally_stepped.length() > 0.12
		and absf(p._camera_current_position.x - p._camera_previous_position.x - externally_stepped.x) < 0.001)
	p.advance_finisher_camera(Vector3.ZERO)
	p.set_finisher_camera(Vector3.ZERO, Vector3.ZERO)
	expect("finisher camera follows the displacement and zero travel settles the blend",
		p._camera_previous_position.is_equal_approx(p._camera_current_position)
		and absf(p.camera.global_position.x - world_eye_before.x - externally_stepped.x) < 0.001)
	p.set_finisher_locked(false)
	var unlocked_view_sample: Vector3 = p._camera_current_position
	p.advance_finisher_camera(Vector3(4.0, 0.0, 0.0))
	expect("unlocked view ignores cinematic travel", p._camera_current_position.is_equal_approx(unlocked_view_sample))
	for i in 8:
		await physics_frame
	expect("unlock returns control", p.global_position.z < feet_before_finisher.z - 0.10)
	Input.action_release("move_forward")
	p.set_finisher_locked(true)
	p.set_finisher_camera(Vector3(0.15, 0.0, 0.0), Vector3(0.0, 0.11, 0.0))
	p.reset_player(Vector3(-24,0.12,0))
	expect("restart clears camera offsets, lock and regeneration delay",
		not p._finisher_locked and p._finisher_camera_offset.is_zero_approx() and p._finisher_camera_angles.is_zero_approx()
		and is_zero_approx(p._regen_wait) and p.camera.global_basis.z.is_equal_approx(Vector3.BACK))
	await _check_motorcycle(p)
	if failed == 0:
		print("CRACKSHOT MOVEMENT PASS: movement, scope, browser look guard, dash, shield, footsteps, smooth bob, permanent recoil, regeneration and finisher lock")
	quit(0 if failed == 0 else 1)


func _expect_exact_regen_bonus(p: CharacterBody3D) -> void:
	expect("Medweave's faster wait is proportionally halved too",is_equal_approx(p._regen_wait,1.75))
	p._tick_health_regen(1.74)
	expect("Medweave does not skip its damage-free interval",is_equal_approx(p.health,80.0))
	p._tick_health_regen(.02)
	expect("Medweave starts recovering after 1.75 seconds",p.health>80.0)

func _check_impulse_boots(p: PLAYER) -> void:
	p.reset_player(Vector3(18,.12,0))
	p.commander_perks[&"impulse"] = true
	for i in 20:
		await physics_frame
	Input.action_press("move_forward")
	for i in 18:
		await physics_frame
	Input.action_press("jump")
	for i in 20:
		await physics_frame
	expect("Impulse Boots wait for fresh taps",p._air_jumps_used==0)
	for i in 3:
		Input.action_release("jump")
		for j in 10:
			await physics_frame
		var flat := Vector2(p.velocity.x,p.velocity.z).length()
		Input.action_press("jump")
		await physics_frame
		await physics_frame
		expect("Impulse Boots airborne tap %d adds lift without losing planar speed"%[i+1],
			p._air_jumps_used==i+1 and p.velocity.y>6.0
			and Vector2(p.velocity.x,p.velocity.z).length()>=flat*.98)
	Input.action_release("jump")
	for i in 10:
		await physics_frame
	var before: float = p.velocity.y
	Input.action_press("jump")
	await physics_frame
	await physics_frame
	expect("Four jumps total, fifth press doesn't lift",p._air_jumps_used==3 and p.velocity.y<before)
	Input.action_release("jump")
	Input.action_release("move_forward")
	for i in 150:
		await physics_frame
	expect("A real landing refills all three air jumps",p.is_on_floor() and p._air_jumps_used==0)
	p.commander_perks.erase(&"impulse")


func _check_motorcycle(p: PLAYER) -> void:
	# Isolated runway for the real full-throttle physics test.
	fixture(Vector3(46, -.5, -120), Vector3(45, 1, 140))
	p.reset_player(Vector3(46, .1, 43))
	p.set_traversal_mode(&"motorcycle")
	for i in 14:
		await physics_frame
	var mask := p.collision_mask
	expect("motorcycle mounts from rest", p.use_traversal() and is_zero_approx(p.motorcycle_speed()))
	var weapon := ARSENAL.new()
	root.add_child(weapon)
	weapon.setup(p, p.camera)
	weapon.touch_input = true
	weapon.select_weapon(ARSENAL.PISTOL_SLOT)
	weapon.tick_timers(.3)
	expect("mounted pistol rejects both trigger paths", not weapon.request_fire() and not weapon.fire_weapon())
	weapon._pending_fire_remaining = .07
	weapon._deadlock_queue.append(weakref(p))
	weapon.tick_timers(.03)
	expect("motorcycle cancels trigger buffers and the queued pistol burst",
		is_zero_approx(weapon._pending_fire_remaining) and weapon._deadlock_queue.is_empty())
	weapon.select_weapon(1)
	weapon.tick_timers(.3)
	var heat: float = weapon._auto_heat
	Input.action_press(&"fire")
	Input.action_press(&"move_forward")
	Input.action_press(&"jump")
	Input.action_press(&"crouch")
	Input.action_press(&"sprint")
	for i in 12:
		await physics_frame
	var early_speed := p.motorcycle_speed()
	expect("motorcycle builds speed without jump, crouch, sprint, slide or shooting",
		early_speed > 0.0 and early_speed < PLAYER.SPRINT_SPEED and p.is_on_floor()
		and not p.is_crouched and not p.is_sprinting and not p.is_sliding and p._air_jumps_used == 0
		and is_equal_approx(weapon._auto_heat, heat))
	Input.action_release(&"fire")
	Input.action_release(&"jump")
	Input.action_release(&"crouch")
	Input.action_release(&"sprint")
	for i in 250:
		await physics_frame
	expect("motorcycle tops out at exactly 160 mph on real ground",
		p.is_on_floor() and absf(p.motorcycle_speed() * (3600.0 / 1609.344) - 160.0) < .025)
	Input.action_press(&"move_left")
	for i in 12:
		await physics_frame
	Input.action_release(&"move_left")
	var heading := -p.global_basis.z
	var motion := Vector3(p.velocity.x, 0.0, p.velocity.z).normalized()
	expect("steering rotates the chassis and travels forward rather than strafing",
		heading.x < -.12 and heading.dot(motion) > .995)
	p._apply_look_angles(Vector2(.35, .15))
	expect("mounted camera can look around without rotating the chassis", p._head.rotation.y < -.3 and (-p.global_basis.z).dot(heading) > .999)
	Input.action_release(&"move_forward")
	Input.action_press(&"move_back")
	for i in 30:
		await physics_frame
	Input.action_release(&"move_back")
	expect("full-speed braking sheds speed without an instant stop (%f)" % p.motorcycle_speed(),
		p.motorcycle_speed() > 20.0 and p.motorcycle_speed() < 50.0)
	var carried := p.velocity
	expect("dismount retains half the world velocity and restores the player mask", p.use_traversal() and p.velocity.is_equal_approx(carried * .5) and p.collision_mask == mask)
	expect("dismounted weapon again accepts firing", weapon.fire_weapon())
	weapon.queue_free()

	p.reset_player(Vector3(46, .1, 22))
	var enemy := ENEMY.new()
	enemy.position = Vector3(46, .02, 10)
	root.add_child(enemy)
	enemy.set_physics_process(false)
	var speeds: Array[float] = []
	p.motorcycle_impact.connect(func(speed: float) -> void: speeds.append(speed))
	for i in 14:
		await physics_frame
	p.use_traversal()
	Input.action_press(&"move_forward")
	for i in 125:
		await physics_frame
		if not enemy.enabled:
			break
	expect("actual enemy capsule impact defeats enemy and retains 75% of approach speed",
		not enemy.enabled and speeds.size() == 1 and speeds[0] > PLAYER.SPRINT_SPEED
		and is_equal_approx(p.motorcycle_speed(),speeds[0]*.75))
	Input.action_release(&"move_forward")
	enemy.queue_free()

	p.reset_player(Vector3(46, .1, 22))
	fixture(Vector3(46, 1.5, 11.0), Vector3(4, 3, .28))
	var shielded := ENEMY.new()
	shielded.position = Vector3(46, .02, 10)
	root.add_child(shielded)
	shielded.set_physics_process(false)
	for i in 14:
		await physics_frame
	p.use_traversal()
	Input.action_press(&"move_forward")
	for i in 125:
		await physics_frame
	expect("solid scenery stops the bike and protects the enemy behind it",
		shielded.enabled and p.global_position.z > 11.2 and speeds.size() == 1)
	Input.action_release(&"move_forward")
	shielded.queue_free()


	p.reset_player(Vector3(-43,.1,20))
	speeds.clear()
	var walls: Array[StaticBody3D] = []
	for depth: float in [8.0,2.0]:
		var panel := BREACH_PANEL.new()
		panel.position = Vector3(-43,1.68,depth)
		root.add_child(panel)
		panel.setup(Vector3(5.4,3.4,.19),StandardMaterial3D.new(),Color.WHITE,true,46.0)
		walls.append(panel)
	await _motorcycle_frames(14)
	p.use_traversal()
	Input.action_press(&"move_forward")
	var losses_ok := true
	var impacts := 0
	for i in 145:
		await physics_frame
		if speeds.size()>impacts:
			impacts = speeds.size()
			losses_ok = losses_ok and is_equal_approx(p.motorcycle_speed(),speeds[-1]*.75)
		if p.global_position.z<1.1:
			break
	Input.action_release(&"move_forward")
	expect("bike drives straight through two breakable walls with one 25%% loss apiece (%s, %s, %s)" % [p.global_position,speeds,p.motorcycle_active],
		p.global_position.z<1.1 and losses_ok and impacts==2)
	for panel in walls:
		expect("bike leaves a local hole, persistent shards, and untouched wall",
			panel.broken_cell_count>1 and panel.broken_cell_count<panel.cells.size()
			and panel.debris.get_child_count()==panel.broken_cell_count)
		panel.queue_free()

func _motorcycle_frames(count: int) -> void:
	for i in count:
		await physics_frame
