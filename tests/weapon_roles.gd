extends SceneTree

const Arsenal = preload("res://scripts/arsenal.gd")
const Player = preload("res://scripts/player.gd")
const Guard = preload("res://scripts/enemy.gd")

class SteadyPlayer extends Player:
	func apply_weapon_recoil(_pitch: float, _yaw: float) -> void:
		pass

class PressureDummy extends StaticBody3D:
	var damage: float = 0.0
	var reactions: Array[Vector2] = []

	func take_damage(amount: float) -> void:
		damage += amount

	func apply_shot_pressure(_direction: Vector3, duration: float, impulse: float) -> void:
		reactions.append(Vector2(duration, impulse))

var failures := 0

func _initialize() -> void:
	call_deferred("_run")

func expect(yes: bool, description: String) -> void:
	if not yes:
		failures += 1
		printerr("CRACKSHOT WEAPON ROLES FAIL: ", description)

func _place(body: StaticBody3D, at: Vector3, size: Vector3) -> StaticBody3D:
	var shape := BoxShape3D.new()
	shape.size = size
	var collider := CollisionShape3D.new()
	collider.shape = shape
	body.add_child(collider)
	body.position = at
	root.add_child(body)
	return body

func _target(at: Vector3, width: float = 0.9) -> PressureDummy:
	var target := PressureDummy.new()
	target.collision_layer = 2
	_place(target, at, Vector3(width, 2.5, 0.6))
	target.add_to_group(&"arena_enemy")
	return target

func _settle() -> void:
	for i in 3:
		await physics_frame

func _run() -> void:
	var actor := SteadyPlayer.new()
	root.add_child(actor)
	actor.set_physics_process(false)
	actor.set_process(false)
	actor.camera.global_position = Vector3(0.0, 1.2, 0.0)
	var guns := Arsenal.new()
	root.add_child(guns)
	guns.setup(actor, actor.camera)
	guns.set_physics_process(false)

	var close := _target(Vector3(0, 1.2, -3.0))
	await _settle()
	expect(guns.fire_weapon(), "shotgun fires its ordinary round")
	expect(close.damage >= 265.0 and close.reactions.size() == 1 and close.reactions.front().y > 3.0, "point-blank hit exceeds armored health and applies one shove, not multiple stacked pushes")
	close.queue_free()
	var far_scatter := _target(Vector3(0,1.2,-30.0),4.5)
	await _settle()
	guns.tick_timers(0.61)
	expect(guns.fire_weapon() and far_scatter.damage>22.0 and far_scatter.damage<145.0 and far_scatter.reactions.is_empty(),"shotgun's close damage and shove do not extend into rifle ranges")
	far_scatter.queue_free()
	var straight := _target(Vector3(0.0, 1.2, -6.0),2.0)
	var flank := _target(Vector3(3.0, 1.2, -4.6))
	var behind_cover := _target(Vector3(-3.0, 1.2, -4.6))
	var obstruction := _place(StaticBody3D.new(), Vector3(-1.5, 1.2, -2.3), Vector3(1.1, 4.0, 0.46))
	var behind := _target(Vector3(0, 1.2, 3.0))
	await _settle()
	guns._physics_process(0.61)
	expect(guns.fire_weapon(),"normal shotgun fires before comparison")
	var stock_scatter := straight.damage
	expect(stock_scatter>300.0,"center target catches all ordinary pellets")
	guns._physics_process(0.61)
	guns.super_charge = 100  # Isolated weapon transformation fixture.
	expect(guns.activate_super() and not guns.request_fire() and guns._pending_fire_remaining>0.0,
		"shotgun trigger buffers once while the actual saw is in hand")
	var saw_window := Arsenal.HEAVY_CONVERSION_TIME*Arsenal.SAW_FIRE_READY
	guns.tick_timers(saw_window-.012)
	expect(is_equal_approx(straight.damage,stock_scatter) and not guns.fire_weapon(),"no shotgun projectile leaves before completing the cut")
	guns.tick_timers(.013)
	expect(absf((straight.damage-stock_scatter)-stock_scatter*1.5)<.10
		and flank.damage==0.0 and flank.reactions.is_empty(),"buffered converted shotgun boosts only intersecting pellets by 50% as soon as the saw is put away")
	straight.queue_free()
	expect(behind_cover.damage == 0.0 and behind.damage == 0.0, "shotgun super respects walls and cannot hit behind the player")
	flank.queue_free()
	behind_cover.queue_free()
	obstruction.queue_free()
	behind.queue_free()
	guns.super_remaining = 0.0

	# A real physics target outside the compact pattern, but within the
	# stock spread. Vertical coverage makes this independent of pellet phase.
	var edge_of_pattern := _target(Vector3(.56,1.2,-8.0),.44)
	await _settle()
	guns._physics_process(.61)
	expect(guns.fire_weapon() and edge_of_pattern.damage>0.0,"ordinary shotgun still reaches the outer part of its pattern")
	edge_of_pattern.damage = 0.0
	guns._physics_process(.61)
	guns.super_charge = 100
	expect(guns.activate_super(),"compact-pattern comparison activates shotgun Super")
	guns.tick_timers(Arsenal.HEAVY_CONVERSION_TIME+.01)
	expect(guns.fire_weapon() and edge_of_pattern.damage==0.0,"carbon-capped Super pellets do not reach the outer stock pattern")
	edge_of_pattern.queue_free()
	guns.super_remaining = 0.0

	guns.select_weapon(1)
	guns._equip_remaining = 0.0
	expect(is_equal_approx(float(Arsenal.WEAPONS[1]["interval"]),0.064) and float(Arsenal.WEAPONS[1]["damage"])>20.0, "automatic has faster sustained cadence and competitive damage")
	var mid := _target(Vector3(0, 1.2, -12.0), 1.4)
	await _settle()
	for hit in 2:
		expect(guns.fire_weapon(), "automatic fires an ordinary round")
		guns._physics_process(0.043)
		expect(not guns.fire_weapon(),"automatic cannot fire before its faster interval elapses")
		guns._physics_process(0.024)
	expect(mid.reactions.is_empty(), "isolated automatic hits cannot cancel windup")
	expect(guns.fire_weapon() and mid.reactions.size() == 1 and mid.reactions[0].x > 0.36 and mid.reactions[0].y == 0.0, "three successive hits trigger a non-pushing stagger")
	guns._physics_process(0.55)
	mid.reactions.clear()
	for hit in 3:
		expect(guns.fire_weapon(), "slow independent automatic shot")
		guns._physics_process(0.50)
	expect(mid.reactions.is_empty(), "widely spaced hits do not fake suppression")

	guns.select_weapon(2)
	guns._equip_remaining = 0.0
	var prior := mid.damage
	expect(guns.fire_weapon(), "pistol still fires")
	expect(is_equal_approx(mid.damage - prior, 31.0) and mid.reactions.is_empty(), "pistol preserves close aimed damage and adds no hidden suppression")
	var spec: Dictionary = Arsenal.WEAPONS[2]
	expect(spec["capacity"] == 6 and spec["reload"] == 1.5 and spec["interval"] == 0.25 and spec["damage"] == 31.0 and spec["range"] == 96.0 and spec["spread"] == 0.012, "pistol core weapon values exact")
	expect(Arsenal.SUPER_DURATION == 6.0 and Arsenal.RECOIL_PITCH[2] == 0.023 and Arsenal.RECOIL_YAW[2] == 0.005 and Arsenal.FALL_OFF_START[2] == 12.0 and Arsenal.FALL_OFF_FLOOR[2] == 0.44, "time window and pistol behavior constants exact")
	mid.queue_free()
	var broad := _target(Vector3(0, 1.2, -4.0), 2.0)
	await _settle()
	guns.tick_timers(0.30)
	guns.super_remaining = 1.0
	actor.is_sprinting = true
	guns.refresh_pistol_lock()
	expect(guns.get_status()["sprint_pistol_spread"] and guns.get_lock_points().is_empty(), "sprint bloom is signaled and locks disappear")
	expect(guns.fire_weapon() and is_equal_approx(broad.damage, 31.0), "sprinting during time stop still fires the pistol at its ordinary damage")
	actor.is_sprinting = false
	broad.queue_free()
	guns.super_remaining = 0.0

	guns.select_weapon(3)
	guns._equip_remaining = 0.0
	var a := _target(Vector3(0, 1.2, -126.0))
	var b := _target(Vector3(0, 1.2, -145.0))
	var c := _target(Vector3(0, 1.2, -170.0))
	await _settle()
	expect(guns.fire_weapon() and a.damage > 72.0 and b.damage > 45.0 and b.damage < a.damage and c.damage == 0.0, "rifle reaches beyond old cap and hits two lined-up opponents")
	guns._physics_process(0.86)
	guns.super_remaining = 2.0
	var left := guns.magazines[3]
	var lead_damage := a.damage
	expect(guns.fire_weapon() and is_equal_approx(a.damage-lead_damage,lead_damage*1.5) and c.damage==0.0
		and guns.magazines[3] == left and guns.get_status().magazine==11,
		"converted Farline hits 50% harder and uses only its temporary magazine")
	guns._physics_process(1.32)
	var wall := _place(StaticBody3D.new(), Vector3(0, 1.2, -135.0), Vector3(10, 10, 2))
	await _settle()
	var before := b.damage
	expect(guns.fire_weapon() and b.damage == before, "even the rifle super cannot pierce ordinary solid cover")
	wall.queue_free()
	for fixture in [a, b, c]:
		fixture.queue_free()
	await _settle()

	# Native guard, actual collision and windup: verifies the role isn't only
	# an effect on a mock damage receiver.
	guns.reset_arsenal()
	var floor := _place(StaticBody3D.new(), Vector3(0, -0.5, -9.0), Vector3(20.0, 1.0, 30.0))
	var guard := Guard.new()
	guard.position = Vector3(0, 0.04, -3.0)
	guard.max_health = 500.0
	guard.active = false
	root.add_child(guard)
	await _settle()
	guard.active = true
	guard.warning = 0.35
	var earlier := guard.global_position.z
	expect(guns.fire_weapon() and guard.warning == 0.0 and guard.health < guard.max_health and guard.health > 0.0, "shotgun firing at a surviving live guard interrupts its real windup")
	for tick in 12:
		await physics_frame
	expect(guard.global_position.z < earlier - 0.19 and guard.warning == 0.0, "guard's capsule moves backward under pressure and does not immediately restart firing")
	guard.active = false
	guard.reset_enemy()
	guard.global_position = Vector3(0, 0.04, -6.5)
	actor.camera.look_at(guard.aim_point())
	guns.select_weapon(1)
	guns._equip_remaining = 0.0
	guns.aiming = true
	await _settle()
	for hit in 2:
		expect(guns.fire_weapon(), "real guard sustains automatic fire")
		guns._physics_process(0.10)
	guard.warning = 0.31
	var fired := guns.fire_weapon()
	expect(fired and guard.warning == 0.0 and guard._pressure_push == Vector3.ZERO, "the third real automatic hit cancels windup without knockback")
	guard.queue_free()
	await _settle()

	# An actual heavy Remnant and native posed collision shapes, rather than
	# classifying an aim ray by altitude or a guessed bounding box.
	var close_heavy := Guard.new()
	close_heavy.position = Vector3(0, 0.04, -2.3)
	close_heavy.max_health = 230.0
	close_heavy.active = false
	root.add_child(close_heavy)
	guns.select_weapon(0)
	guns._equip_remaining = 0.0
	actor.camera.look_at(close_heavy.aim_point())
	guns.tick_timers(0.60)
	await _settle()
	expect(guns.fire_weapon() and not close_heavy.enabled, "centered point-blank shot actually drops a 230-HP Heavy")
	close_heavy.queue_free()
	await _settle()
	var contact_heavy := Guard.new()
	contact_heavy.position = Vector3(0, 0.04, -1.85)
	contact_heavy.exterior_creature = true
	contact_heavy.fortress_crowd = true
	contact_heavy.max_health = 520.0
	contact_heavy.active = false
	root.add_child(contact_heavy)
	var contact_cover := _place(StaticBody3D.new(),Vector3(0,1.15,-0.83),Vector3(3,3,0.18))
	await _settle()
	actor.camera.look_at(contact_heavy.aim_point())
	guns.tick_timers(0.60)
	expect(guns.fire_weapon() and contact_heavy.health == contact_heavy.max_health,"cover at contact distance still protects a Heavy")
	contact_cover.queue_free()
	await _settle()
	# A single real ray as the sole connecting pellet models an edge hit.
	var eye := actor.camera.global_position
	var arm := contact_heavy._arm_collisions[1].global_position
	guns._damage_ray(eye,(arm-eye).normalized(),15.5,35,1,Color.WHITE,3.8,0.13,3,{},0,false,{})
	expect(not contact_heavy.enabled and contact_heavy.health == 0.0 and guns.hit_flash > 0.20,"one unobstructed contact pellet is lethal even on a narrow posed hit shape")
	contact_heavy.queue_free()
	var reach_heavy := Guard.new()
	reach_heavy.position = Vector3(0, 0.04, -4.8)
	reach_heavy.max_health = 520.0
	reach_heavy.active = false
	root.add_child(reach_heavy)
	await _settle()
	guns._damage_ray(eye,(reach_heavy.aim_point()-eye).normalized(),15.5,35,1,Color.WHITE,3.8,0.13,3,{},0,false,{})
	expect(reach_heavy.health < reach_heavy.max_health and reach_heavy.health > 450.0,"single pellet outside contact distance keeps normal scaled damage")
	reach_heavy.queue_free()
	await _settle()
	var heavy := Guard.new()
	heavy.position = Vector3(0, 0.04, -940.0)
	heavy.exterior_creature = true
	heavy.fortress_crowd = true
	heavy.max_health = 230.0
	heavy.active = false
	root.add_child(heavy)
	guns.select_weapon(3)
	guns._equip_remaining = 0.0
	actor.camera.look_at(heavy.aim_point())
	await _settle()
	var body_ray := guns._ray(actor.camera.global_position,heavy.aim_point(),guns._exclusions())
	expect(body_ray.get("collider")==heavy and not heavy.is_head_hit(int(body_ray.get("shape",-1))), "actual body hit does not classify as a headshot")
	guns.magazines[3] = 3
	expect(guns.fire_weapon() and heavy.enabled and absf(float(heavy.health)-230.0+116.0)<4.0 and guns.magazines[3]==2,
		"rifle at 940 metres has less than 4 damage falloff and body hits do not refill")
	guns.tick_timers(0.86)
	var head: Vector3 = heavy._head_collision.global_position
	actor.camera.look_at(head)
	var head_ray := guns._ray(actor.camera.global_position,head,guns._exclusions())
	expect(head_ray.get("collider")==heavy and heavy.is_head_hit(int(head_ray.get("shape",-1))), "native ray identifies the posed head capsule")
	var cover := _place(StaticBody3D.new(), Vector3(0.0,1.4,-70.0),Vector3(3,3,1))
	await _settle()
	var hp_before := heavy.health
	expect(guns.fire_weapon() and heavy.health==hp_before and guns.magazines[3]==1, "cover stops both a lined-up headshot and its refill")
	cover.queue_free()
	guns.tick_timers(0.86)
	heavy.reset_enemy()
	await _settle()
	guns.long_range_obstruction = func(origin: Vector3, end: Vector3) -> Vector3: return origin + origin.direction_to(end)*600.0
	guns.magazines[3] = 2
	expect(guns.fire_weapon() and heavy.health==230.0 and guns.magazines[3]==1, "terrain clip stops rifle before streamed body")
	guns.long_range_obstruction = Callable()
	guns.tick_timers(0.86)
	expect(guns.fire_weapon() and not heavy.enabled and heavy.health==0.0 and guns.hit_flash>0.20 and guns.magazines[3]==12,
		"a clean 940m head hit kills a fresh Heavy and refills the magazine on the final round")
	heavy.queue_free()
	floor.queue_free()
	await _settle()

	guns.reset_arsenal()
	actor.camera.look_at(actor.camera.global_position+Vector3.FORWARD)
	guns.set_commander_reward(&"minigun")
	guns.tick_timers(0.16)
	expect(guns.get_status()["reward_weapon"]=="Warden Minigun" and guns.slot==1, "commander reward equips alternate automatic")
	expect(guns.fire_weapon(), "minigun reward fires with real trigger")
	guns.tick_timers(0.050)
	expect(guns.fire_weapon(),"minigun cycles before a stock automatic could fire again")
	guns.select_weapon(2)
	expect(guns.get_status()["reward_weapon"]==null,"switching to the pistol never carries the reward behavior")
	var rocket_target := _target(Vector3(0,1.2,-13),1.6)
	var rocket_cover := _place(StaticBody3D.new(), Vector3(0,1.2,-9),Vector3(6,4,0.7))
	await _settle()
	guns.set_commander_reward(&"rocket")
	guns.tick_timers(0.16)
	expect(guns.get_status()["reward_weapon"]=="Siege Rocket" and guns.fire_weapon(),"rocket reward launches a separate projectile")
	var flight: Dictionary = guns._commander_rockets[0]
	guns._process(.016)
	var rendered_rocket := flight["mesh"] as Node3D
	expect(rendered_rocket.visible and rendered_rocket.global_position.is_equal_approx(guns._barrel_end.global_position)
		and Vector3(flight["position"]).is_equal_approx(actor.camera.global_position),
		"rocket starts visibly at its fitted muzzle without changing the gameplay ray")
	guns._tick_commander_rockets(0.080)
	expect(guns._commander_rockets.size()==1 and rocket_target.damage==0.0, "projectile has travel time and no premature damage")
	expect(rendered_rocket.global_position.is_equal_approx(Vector3(flight["position"])), "rocket rejoins its unchanged simulation after takeoff")
	guns._tick_commander_rockets(0.15)
	expect(guns._commander_rockets.is_empty() and rocket_target.damage==0.0,"rocket impacts the first wall and cannot blast through cover")
	rocket_cover.queue_free()
	await _settle()
	guns.tick_timers(1.10)
	expect(guns.fire_weapon(),"rocket can fire after its own longer recovery")
	guns._tick_commander_rockets(0.21)
	expect(rocket_target.damage>218.0,"rocket deals real direct impact damage")
	guns.set_commander_reward(&"")
	expect(guns.get_status()["reward_weapon"]==null and guns.get_status()["weapon"]==Arsenal.WEAPONS[0]["name"],"empty reward ID restores the regular shotgun")
	rocket_target.queue_free()

	guns.reset_arsenal()
	expect(guns.magazines[0]==16,"standard semi-automatic shotgun has 16 shells")
	expect(guns.fire_weapon() and not guns.fire_weapon() and guns.magazines[0]==15,
		"shotgun prevents two shots in one tick and consumes one shell")
	guns.tick_timers(.29)
	expect(not guns.fire_weapon(),"fixed ordinary shot interval is still in effect at .29 seconds")
	guns.tick_timers(.02)
	expect(guns.fire_weapon() and guns.magazines[0]==14,"second shotgun shot fires after the same fixed interval")
	guns.tick_timers(.31)
	expect(guns.fire_weapon() and guns.magazines[0]==13,"third shot has no separate pump wait")
	guns.tick_timers(.31)
	for action in [&"fire",&"grenade",&"special",&"reload",&"melee",&"weapon_1",&"weapon_2",&"weapon_3",&"weapon_4"]:
		if not InputMap.has_action(action):
			InputMap.add_action(action)
	guns.touch_input = true
	await process_frame
	Input.action_press(&"fire")
	guns._physics_process(.01)
	expect(guns.magazines[0]==12,"shotgun fires on the initial held press")
	await process_frame
	guns._physics_process(.35)
	expect(guns.magazines[0]==12,"shotgun does not auto-repeat while input stays held")
	Input.action_release(&"fire")
	guns.touch_input = false
	guns.magazines[0]=0
	expect(guns.reload_weapon() and guns._reload_shell_count==16,"empty reload shows all 16 newly loaded shells")
	guns.tick_timers(guns._reload_duration+.01)
	expect(guns.magazines[0]==16,"reload and display return to the full ammo count")
	guns.magazines[0]=0
	expect(guns.reload_weapon(),"a second empty reload begins")
	expect(not guns.request_fire() and guns._reload_slot==0,"an empty chamber cannot interrupt before any shell seats")
	var partial_duration: float = guns._reload_duration
	var first_phase: float = guns.WeaponHandling.shell_seat_phase(0,16)
	var second_phase: float = guns.WeaponHandling.shell_seat_phase(1,16)
	guns.tick_timers(partial_duration*(first_phase+second_phase)*.5)
	expect(guns.magazines[0]==1 and guns._reload_slot==0,"one seated shell is immediately recorded")
	expect(not guns.request_fire() and guns._reload_slot==-1,"trigger cuts the long reload short and readies the gun")
	guns.tick_timers(.12)
	expect(guns.magazines[0]==0 and guns._reload_slot==-1,"buffered trigger uses the one shell without filling unseated rounds")
	guns.tick_timers(.35)
	guns.magazines[0]=13
	expect(guns.reload_weapon(),"a three-shell refill starts before weapon swapping")
	var first_of_three: float = guns.WeaponHandling.shell_seat_phase(0,3)
	var second_of_three: float = guns.WeaponHandling.shell_seat_phase(1,3)
	guns.tick_timers(guns._reload_duration*(first_of_three+second_of_three)*.5)
	guns.select_weapon(2)
	expect(guns.magazines[0]==14,"switching guns also keeps only the shells already seated")

	guns.reset_arsenal()
	guns.select_weapon(1)
	guns.tick_timers(0.16)
	guns.magazines[1] = 0
	expect(guns.get_status()["infinite_mag"] and not guns.reload_weapon(), "ordinary automatic has no magazine reload")
	var shots := 0
	for i in 40:
		if not guns.fire_weapon():
			break
		shots += 1
		guns.tick_timers(0.065)
	expect(shots>=20 and shots<=25 and guns.get_status()["overheated"] and guns.magazines[1]==0,"automatic fires with zero stored ammo until reaching heat cap")
	guns.tick_timers(0.40)
	expect(not guns.fire_weapon(),"automatic locks until substantially cooled")
	guns.select_weapon(2)
	guns.tick_timers(1.30)
	guns.select_weapon(1)
	guns.tick_timers(0.14)
	expect(guns.fire_weapon() and not guns.get_status()["overheated"],"automatic cools while holstered and resumes fire")

	await _exercise_live_muzzle()
	if failures == 0:
		print("CRACKSHOT WEAPON ROLES PASS: shotgun lethal contact, shove and 50%-boosted super pellet damage and tighter spread, rapid automatic windup interruption, clean Heavy headshot and rifle penetration, ordinary pistol and time-stop shooting")
	quit(0 if failures == 0 else 1)


func _exercise_live_muzzle() -> void:
	for action in [&"move_left",&"move_right",&"move_forward",&"move_back",&"sprint",&"crouch",&"jump"]:
		if not InputMap.has_action(action):
			InputMap.add_action(action)
	# Move the actual controller with real walking and weapon recoil. Drive
	# render sampling explicitly to guarantee a shot before the upcoming draw.
	var runner := Player.new()
	runner.position = Vector3(80,.02,0)
	root.add_child(runner)
	runner.set_process(false)
	var floor := _place(StaticBody3D.new(),Vector3(80,-.5,0),Vector3(25,1,25))
	var paper := _target(Vector3(80,1.2,-14),18.0)
	var gear := Arsenal.new()
	root.add_child(gear)
	gear.setup(runner,runner.camera)
	gear.set_process(false)
	gear.set_physics_process(false)
	gear.select_weapon(1)
	gear.tick_timers(.16)
	await _settle()
	runner._process(.016)
	gear._process(.016)
	var old_muzzle := gear._barrel_end.global_position
	Input.action_press(&"move_right")
	for i in 11:
		await physics_frame
	expect(runner.global_position.x>80.55,"muzzle fixture uses actual walking body motion")
	expect(gear.fire_weapon() and paper.damage>0.0,"moving real shot resolves eye-based damage before presentation")
	var queued: Dictionary = gear._shot_visuals.front() if not gear._shot_visuals.is_empty() else {}
	expect(not queued.is_empty(),"physics shot queues presentation until the weapon rig is posed")
	var hit := Vector3(queued["lines"][0]["end"]) if not queued.is_empty() else Vector3.INF
	runner._process(1.0/45.0)
	gear._process(1.0/45.0)
	var muzzle := gear._barrel_end.global_position
	var tracer := gear.get_node_or_null(^"ShotTracer") as MeshInstance3D
	var flash := gear._barrel_end.get_node_or_null(^"MuzzleFlash") as MeshInstance3D
	expect(old_muzzle.distance_to(muzzle)>.45 and is_instance_valid(tracer) and is_instance_valid(flash),
		"first rendered shot follows the newly moved camera and viewmodel pose")
	if is_instance_valid(tracer) and is_instance_valid(flash):
		var segment := tracer.mesh as CylinderMesh
		var half_segment := tracer.global_basis.y*segment.height*.5
		expect((tracer.global_position-half_segment).distance_to(muzzle)<.001
			and (tracer.global_position+half_segment).distance_to(hit)<.001,
			"tracer starts at the fresh barrel and ends at the original hit")
		var frozen := tracer.global_transform
		await _settle()
		runner._process(.03)
		gear._process(.03)
		expect(tracer.global_transform.is_equal_approx(frozen),"released tracer stays fixed in the world while the gun moves")
		var local_flash := Vector3(0,0,-(flash.mesh as CylinderMesh).height*.38)
		expect(flash.global_position.is_equal_approx(gear._barrel_end.to_global(local_flash))
			and flash.global_position.distance_to(muzzle)>.2,"brief muzzle flash stays attached through recoil and walking")
	Input.action_release(&"move_right")
	gear.queue_free()
	runner.queue_free()
	floor.queue_free()
	paper.queue_free()
