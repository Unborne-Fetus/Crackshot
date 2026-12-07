extends SceneTree

const Arsenal = preload("res://scripts/arsenal.gd")

const Player = preload("res://scripts/player.gd")
const Robot = preload("res://scripts/enemy.gd")

class RecoilPlayer extends Player:
	var kicks: Array[Vector2] = []

	func apply_weapon_recoil(pitch: float, yaw: float) -> void:
		kicks.append(Vector2(pitch, yaw))

class Dummy extends StaticBody3D:
	var received: float = 0.0
	var limit: float = 140.0

	func take_damage(amount: float) -> void:
		received += amount
		if received >= limit:
			hide()
			for child: Node in get_children():
				if child is CollisionShape3D:
					child.set_deferred("disabled", true)

	func aim_point() -> Vector3:
		return global_position + Vector3.UP * 0.9

var failures: int = 0
var impact: Array[Vector3] = []

func _initialize() -> void:
	call_deferred("_run")

func _expect(condition: bool, message: String) -> void:
	if not condition:
		failures += 1
		printerr("CRACKSHOT COMBAT FAIL: ", message)

func _obstacle(body: StaticBody3D, at: Vector3, size: Vector3, center: Vector3 = Vector3.ZERO) -> StaticBody3D:
	var geometry := BoxShape3D.new()
	geometry.size = size
	var collision := CollisionShape3D.new()
	collision.shape = geometry
	collision.position = center
	body.position = at
	body.add_child(collision)
	root.add_child(body)
	return body

func _robot(at: Vector3, strength: float = 140.0) -> Dummy:
	var robot := Dummy.new()
	robot.limit = strength
	robot.collision_layer = 2
	_obstacle(robot, at, Vector3(0.92, 1.82, 0.70), Vector3.UP * 0.90)
	robot.add_to_group(&"arena_enemy")
	return robot

func _run() -> void:
	var actor := RecoilPlayer.new()
	var arsenal := Arsenal.new()
	root.add_child(actor)
	actor.set_physics_process(false)
	actor.set_process(false)
	var camera: Camera3D = actor.camera
	camera.global_position = Vector3(0.0, 1.0, 0.0)
	camera.current = true
	root.add_child(arsenal)
	arsenal.setup(actor, camera)
	arsenal.set_physics_process(false)
	var far_touch: Dummy = _robot(Vector3(0.0, 0.0, -2.75))
	var behind: Dummy = _robot(Vector3(0.0, 0.0, 1.6))
	var clear: Dummy = _robot(Vector3(1.8, 0.0, -12.0))
	var covered: Dummy = _robot(Vector3(-2.0, 0.0, -8.0))
	var outside: Dummy = _robot(Vector3(17.0, 0.0, -7.0))
	_obstacle(StaticBody3D.new(), Vector3(-1.0, 1.0, -4.0), Vector3(0.8, 2.6, 1.1))
	_obstacle(StaticBody3D.new(), Vector3(0.0, -0.6, -9.0), Vector3(40.0, 1.0, 45.0))
	await physics_frame
	await physics_frame

	_expect(arsenal.magazines.size() == 4, "only four selectable gun magazines")
	arsenal.select_weapon(3)
	_expect(arsenal.get_status()["weapon"] == "Longbreath", "rifle lives in fourth slot")
	arsenal.cycle_weapon(1)
	_expect(arsenal.slot == 0, "scroll cycle wraps from rifle to shotgun")
	arsenal.cycle_weapon(-1)
	_expect(arsenal.slot == 3, "reverse cycle wraps from shotgun to rifle")
	_expect(not arsenal.melee_attack(), "enemy outside extended reach does not start a punch")
	_expect(arsenal.get_status()["melee_remaining"] == 0 and far_touch.received == 0.0, "whiff does not play or consume melee")
	far_touch.queue_free()
	var close: Dummy = _robot(Vector3(0.0, 0.0, -2.25))
	var divider := _obstacle(StaticBody3D.new(), Vector3(0.0, 0.9, -0.43), Vector3(1.0, 1.8, 0.08))
	await physics_frame
	await physics_frame
	_expect(not arsenal.melee_attack() and close.received == 0.0, "punch does not start through cover")
	divider.queue_free()
	await physics_frame
	await physics_frame
	arsenal.select_weapon(2)
	arsenal.select_weapon(3)
	_expect(arsenal.melee_attack(), "punch starts on a visible enemy beyond the old touch reach, during equip")
	arsenal._process(0.01)
	_expect(arsenal.is_melee_active() and arsenal._models[2].is_visible_in_tree()
		and not arsenal._glove.visible and close.received == 0.0, "windup draws the cosmetic sidearm but deals no early damage")
	actor.take_damage(12.0)
	_expect(actor.health == 100.0 and not arsenal.fire_weapon(), "windup blocks actual player damage and firing")
	arsenal.tick_timers(0.34)
	arsenal._process(0.01)
	_expect(arsenal._viewmodel_rigs[2].firing.is_visible_in_tree() and arsenal.slot==3 and close.received == 0.0,
		"the sidearm stays in the fitted grip without changing the equipped rifle or dealing early damage")
	var staged: Transform3D = arsenal._view.transform
	arsenal.tick_timers(Arsenal.MELEE_IMPACT - 0.34 + 0.001)
	arsenal._process(0.07)
	_expect(arsenal._view.position.z < staged.origin.z - 0.06, "the sidearm pose visibly advances at contact")
	_expect(close.received >= 140.0 and behind.received == 0.0 and covered.received == 0.0, "impact frame KOs one enemy")
	var applied: float = close.received
	arsenal.tick_timers(0.14)
	actor.take_damage(12.0)
	_expect(is_equal_approx(close.received, applied) and actor.health == 100.0, "strike happens once and recovery animation is protected")
	_expect(arsenal.slot == 3 and not arsenal.melee_attack(), "melee keeps the rifle equipped and cannot chain during recovery")
	arsenal.tick_timers(Arsenal.MELEE_DURATION - Arsenal.MELEE_IMPACT - 0.138)
	actor.take_damage(12.0)
	_expect(not arsenal.is_melee_active() and not arsenal._glove.visible and actor.health == 88.0, "taking damage resumes at the end of the animation, before cooldown ends")
	arsenal.tick_timers(Arsenal.MELEE_COOLDOWN - Arsenal.MELEE_DURATION)
	var intercepted: Dummy = _robot(Vector3(0.0, 0.0, -1.75))
	await physics_frame
	await physics_frame
	_expect(arsenal.melee_attack(), "next valid target starts a new punch")
	var late_cover := _obstacle(StaticBody3D.new(), Vector3(0.0, 0.9, -0.53), Vector3(1.0, 1.8, 0.08))
	await physics_frame
	await physics_frame
	arsenal.tick_timers(Arsenal.MELEE_IMPACT + 0.001)
	_expect(intercepted.received == 0.0, "punch cannot KO through new cover at impact")
	arsenal.reset_arsenal()
	actor.take_damage(7.0)
	_expect(not arsenal.is_melee_active() and actor.health == 81.0, "reset clears the attack and invulnerability")
	late_cover.queue_free()
	intercepted.queue_free()
	await physics_frame
	await physics_frame

	var aimed_at: Dummy = _robot(Vector3(0.0, 0.0, -7.0), 150.0)
	await physics_frame
	await physics_frame
	arsenal.select_weapon(2)
	arsenal.tick_timers(0.16)
	arsenal.super_charge = 100
	_expect(arsenal.activate_super() and arsenal.sidearm_time_stop_active(), "charged sidearm engages time stop")
	arsenal.refresh_pistol_lock()
	_expect(arsenal.get_lock_points().is_empty(), "time stop never acquires automatic targets")
	var rounds: int = arsenal.magazines[2]
	var old_basis: Basis = camera.global_basis
	var kicks_before: int = actor.kicks.size()
	_expect(arsenal.fire_weapon() and is_equal_approx(aimed_at.received,31.0), "a manual shot reaches only the point under the reticle")
	_expect(clear.received==0.0 and covered.received==0.0 and outside.received==0.0 and arsenal.magazines[2]==rounds-1,
		"time stop never hits off-reticle targets and uses normal ammunition")
	_expect(camera.global_basis.is_equal_approx(old_basis) and actor.kicks.size()-kicks_before==1,
		"manual fire kicks once and never steers the camera")
	var remaining: float = arsenal.super_remaining
	arsenal.input_suspended = true
	_expect(not arsenal.fire_weapon() and not arsenal.melee_attack(), "wheel suspension still blocks combat")
	arsenal.tick_timers(.23)
	arsenal.input_suspended = false
	arsenal.tick_timers(.23)
	_expect(is_equal_approx(aimed_at.received,31.0) and is_equal_approx(arsenal.super_remaining,remaining-.46),
		"no queued shots on wheel close; the super clock continues to run")
	arsenal.tick_timers(arsenal.super_remaining+.01)
	_expect(not arsenal.sidearm_time_stop_active() and is_equal_approx(aimed_at.received,31.0),
		"expiry returns ordinary targeting without delayed shots")
	aimed_at.queue_free()
	clear.queue_free()
	await physics_frame
	await physics_frame

	var prediction: Dictionary = arsenal.get_grenade_prediction()
	var arc: PackedVector3Array = prediction.get("points", PackedVector3Array())
	_expect(bool(prediction.get("has_impact", false)) and arc.size() > 13, "previews a curved route to a real collision")

	if not arc.is_empty():
		var rise: float = 0.0
		for point: Vector3 in arc:
			rise = maxf(rise, point.y - arc[0].y)
		var run: Vector3 = arc[arc.size() - 1] - arc[0]
		_expect(Vector2(run.x, run.z).length() > 8.0 and rise < 0.2, "level throw travels downrange with a shallow arc")
	_expect(arsenal.begin_grenade_aim(), "hold enters grenade aim")
	_expect(arsenal.get_status()["grenade_aiming"] and arsenal.grenade_remaining == 0.0, "holding only previews, without throwing or spending cooldown")
	arsenal.input_suspended = true
	arsenal.input_suspended = false
	_expect(not arsenal.release_grenade() and arsenal.grenade_remaining == 0.0, "release after weapon wheel cancels throw")
	_expect(arsenal.begin_grenade_aim(), "fresh hold can begin after cancellation")
	arsenal.active = false
	arsenal.active = true
	_expect(not arsenal.release_grenade(), "release after pause cancels throw")

	arsenal.grenade_detonated.connect(func(point: Vector3): impact.append(point))
	_expect(arsenal.begin_grenade_aim() and arsenal.release_grenade(), "fresh hold and release throws exactly one grenade")
	_expect(not arsenal.release_grenade() and arsenal.grenade_remaining > 0.0, "same release cannot launch again")
	for frame: int in range(180):
		arsenal._tick_grenades(1.0 / 60.0)
		if not impact.is_empty():
			break
	_expect(impact.size() == 1, "grenade detonates on the first ballistic collision")
	if not impact.is_empty() and not arc.is_empty():
		_expect(impact[0].is_equal_approx(arc[arc.size() - 1]), "actual grenade impact equals the end of the preview arc")

	arsenal.reset_arsenal()
	actor.is_sprinting = true
	for non_pistol: int in [0, 1, 3]:
		arsenal.select_weapon(non_pistol)
		arsenal.tick_timers(0.20)
		var magazine: int = arsenal.magazines[non_pistol]
		_expect(not arsenal.request_fire() and not arsenal.fire_weapon() and arsenal.magazines[non_pistol] == magazine,
			"sprinting blocks every non-pistol direct trigger path")
	arsenal._process(0.30)
	_expect(arsenal._sprint_blend > 0.99 and arsenal._view.rotation.y > 0.70, "sprinting folds the equipped long gun across the chest")

	actor.is_sprinting = false
	arsenal.select_weapon(0)
	_expect(not arsenal.request_fire() and arsenal._pending_fire_remaining > 0.0, "standing draw buffers one shot as usual")
	actor.is_sprinting = true
	arsenal.tick_timers(0.14)
	actor.is_sprinting = false
	arsenal.tick_timers(0.14)
	_expect(arsenal.magazines[0] == 16 and arsenal._pending_fire_remaining == 0.0, "starting a sprint cancels a buffered non-pistol shot")
	actor.is_sprinting = true
	arsenal.select_weapon(2)
	arsenal.tick_timers(0.20)
	arsenal._process(0.30)
	_expect(arsenal._sprint_blend == 0.0 and arsenal.fire_weapon() and arsenal.magazines[2] == 5 and actor.is_sprinting,
		"normal pistol stays ready and can fire without breaking sprint")
	arsenal.super_charge = 100  # Isolated weapon transformation fixture.
	_expect(arsenal.activate_super(), "sprint does not hide the charged super")
	arsenal._process(0.11)
	_expect(arsenal.sidearm_time_stop_active(), "time stop is active without a second held model")
	arsenal.tick_timers(0.25)
	_expect(arsenal.fire_weapon() and arsenal.magazines[2] == 4, "time stop keeps ordinary ammo and firing while sprinting")
	var time_before_switch: float = arsenal.super_remaining
	var previous_slot: int = arsenal.last_weapon_slot
	arsenal.select_weapon(0)
	arsenal.cycle_weapon(1)
	arsenal.cycle_weapon(-1)
	arsenal.swap_last_weapon()
	_expect(arsenal.super_remaining == time_before_switch and arsenal.slot == 2 and arsenal.last_weapon_slot == previous_slot,
		"active Super blocks direct, cycling and last-slot inputs without touching the timer or history")
	arsenal.tick_timers(arsenal.super_remaining)
	arsenal.swap_last_weapon()
	_expect(arsenal.slot == previous_slot and arsenal.slot == 0, "last-slot input works as soon as the Super expires")
	arsenal.tick_timers(0.20)
	arsenal.super_charge = 100
	_expect(arsenal.activate_super() and arsenal.get_status()["weapon"] == "Breakbeam" and arsenal.get_status()["super_name"] == "CLOSE COLLAPSE",
		"the shotgun's own Super reports the fitted mode without renaming the gun")
	arsenal.tick_timers(0.20)
	_expect(not arsenal.fire_weapon() and arsenal.magazines[0] == 16, "non-pistol supers also obey the sprint trigger restriction")
	arsenal._process(Arsenal.SUPER_DEPLOY_TIME + 0.02)
	_expect(arsenal._super_blend == 1.0, "the current chassis visibly finishes converting")
	arsenal.tick_timers(6.1)
	arsenal._process(0.07)
	_expect(arsenal._super_blend > 0.0 and arsenal._super_blend < 1.0, "special expiry animates the revert")
	arsenal._process(Arsenal.SUPER_REVERT_TIME + 0.02)
	_expect(arsenal._super_blend == 0.0 and arsenal.super_remaining == 0.0, "the same gun returns to its standard form")

	# Verify actual impacts at two distances, not just the falloff formula.
	var short_target := _robot(Vector3(-4.4, 0.0, -5.9))
	var long_target := _robot(Vector3(9.6, 0.0, -35.0))
	var grenade_target := _robot(Vector3(7.0, 0.0, -22.0), 230.0)
	await physics_frame
	await physics_frame
	var eye := camera.global_position
	for adversary: Dummy in [short_target, long_target]:
		var shot := (adversary.aim_point() - eye).normalized()
		arsenal._damage_ray(eye, shot, 45.0, 60.0, 1, Color.WHITE, 9.0, 0.40)
	_expect(is_equal_approx(short_target.received, 60.0) and long_target.received > 25.0 and long_target.received < 45.0,
		"real short and long hits show weapon damage falling off")
	arsenal._explode(grenade_target.aim_point() + Vector3(0.75, 0.0, 0.0))
	_expect(grenade_target.received > 155.0, "a real grenade blast is substantially stronger up close")

	# Exercise the actual animated robot, including its held and powered-down poses.
	actor.reset_player(Vector3.ZERO)
	arsenal.reset_arsenal()
	var styles: Array[int] = []
	var impact_poses: Array[Transform3D] = []
	const Styles := preload("res://scripts/finishers.gd")
	var rotation_size := Styles.SIDEARM_STYLES.size()
	for attempt: int in range(rotation_size+1):
		actor.global_position = Vector3.ZERO
		actor._reset_view_samples()
		var sentry := Robot.new()
		sentry.position = Vector3(0.0, 0.0, -2.18)
		sentry.max_health = 140.0
		root.add_child(sentry)
		sentry.active = false
		await physics_frame
		await physics_frame
		_expect(arsenal.melee_attack() and sentry._finisher_held and actor._finisher_locked, "finisher grabs a real robot and locks input")
		styles.append(arsenal._finisher_style)
		for tick: int in 18:
			arsenal.tick_timers(0.02)
			await physics_frame
		_expect(actor.global_position.z < -0.8 and camera.global_position.z < -0.72
			and absf(sentry._finisher_torso.rotation.z) > 0.04 and sentry.health == sentry.max_health,
			"collision-safe approach carries the view and the robot braces without an early hit")
		arsenal.tick_timers(Arsenal.MELEE_IMPACT - 0.36 + 0.008)
		arsenal._process(0.01)
		impact_poses.append(arsenal._view.transform)
		_expect(sentry.health == 0.0 and sentry.visible and not sentry.enabled,
			"each style KOs the actual robot on impact while its shutdown pose stays visible")
		_expect(actor.shield_kills == mini(attempt + 1, 5),
			"each real melee KO gives exactly one shield charge, capped at five")
		arsenal.tick_timers(Arsenal.MELEE_DURATION - Arsenal.MELEE_IMPACT + 0.002)
		_expect(not sentry.visible and not actor._finisher_locked and not arsenal.is_melee_active()
			and absf(camera.global_position.z - actor.global_position.z) < 0.09,
			"the fast finisher returns view and controls without a camera jump")
		arsenal.tick_timers(Arsenal.MELEE_COOLDOWN - Arsenal.MELEE_DURATION)
		sentry.queue_free()
	_expect(Arsenal.MELEE_DURATION < 1.5 and styles[0] == styles[-1], "the quick rotation wraps only at its full length")
	var observed_styles := {}
	for i in rotation_size:
		observed_styles[styles[i]] = true
	_expect(observed_styles.size()==rotation_size, "every sidearm finisher plays before any repeats")
	for i: int in range(8):
		for j: int in range(i + 1, 8):
			_expect(styles[i] != styles[j] and not impact_poses[i].is_equal_approx(impact_poses[j]),
				"each of the eight strikes has a distinct style and contact pose")

	_expect(actor.activate_energy_shield() and actor.shield_kills == 0, "five actual melee knockouts buy one shield")
	actor.take_damage(21.0)
	var shield_ammo: int = arsenal.magazines[0]
	_expect(actor.health == 100.0 and arsenal.fire_weapon() and arsenal.magazines[0] == shield_ammo - 1,
		"energy shield blocks real damage while keeping the weapon fireable")

	if failures == 0:
		print("CRACKSHOT COMBAT PASS: gun slots, melee KO, manual time-stop sidearm, per-shot recoil, impact preview, sprint fire gating, evolving supers")
	quit(0 if failures == 0 else 1)
