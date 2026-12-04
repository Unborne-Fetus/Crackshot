extends SceneTree

const Guns = preload("res://scripts/arsenal.gd")
const Player = preload("res://scripts/player.gd")
const Guard = preload("res://scripts/enemy.gd")
const Moves = preload("res://scripts/finishers.gd")
const Awareness = preload("res://scripts/combat_awareness.gd")
var failures := 0
var gun: Node3D
var actor: CharacterBody3D

func _initialize() -> void:
	call_deferred("_run")

func check(ok: bool,label: String) -> void:
	if not ok:
		failures += 1
		printerr("STEALTH FINISHERS FAIL: ",label)

func block(at: Vector3,size: Vector3) -> StaticBody3D:
	var body := StaticBody3D.new()
	var collider := CollisionShape3D.new()
	var bounds := BoxShape3D.new()
	bounds.size = size
	collider.shape = bounds
	body.position = at
	body.add_child(collider)
	root.add_child(body)
	return body

func _place(at: Vector3,face: Vector3) -> void:
	actor.reset_player(at)
	actor.set_physics_process(false)
	await physics_frame
	await physics_frame
	actor.camera.look_at(face)

func _run() -> void:
	InputMap.add_action(&"melee")
	block(Vector3(0,-0.5,0),Vector3(36,1,36))
	actor = Player.new()
	root.add_child(actor)
	actor.set_physics_process(false)
	actor.active = true
	gun = Guns.new()
	root.add_child(gun)
	gun.setup(actor,actor.camera)
	gun.set_physics_process(false)
	gun.set_process(false)
	gun.active = true
	var guard := Guard.new()
	var watcher := Guard.new()
	watcher.position = Vector3(5,0.04,0)
	root.add_child(guard)
	root.add_child(watcher)
	guard.set_physics_process(false)
	watcher.set_physics_process(false)
	await _place(Vector3(0,0.04,-1.45),guard.aim_point())
	check(not gun.melee_attack(true),"frontal hold cannot select a quiet ground finish")
	await _place(Vector3(0,0.04,1.45),guard.aim_point())
	guard.receive_sighting(actor.global_position)
	check(not gun.melee_attack(true),"an already notified guard cannot be quietly grabbed")
	guard.clear_pursuit()
	gun._melee_input_held = true
	gun._melee_input_elapsed = Guns.STEALTH_HOLD-0.04
	gun._tick_melee_input(0.02)
	check(not gun.is_melee_active(),"F must be held past the quiet threshold")
	gun._tick_melee_input(0.03)
	check(gun.is_melee_active() and gun._finisher_style==Moves.STEALTH and actor._melee_invulnerable,"held rear finish starts a unique protected pose")
	check(watcher._finisher_retreat==0.0,"rear takedown must not send the loud finisher retreat cue to a nearby guard")
	actor.health = 37.0
	gun.tick_timers(Guns.MELEE_IMPACT+0.01)
	check(actor.health==100.0,"successful ground stealth kill refills full health")
	check(not guard.enabled and actor.shield_kills==1 and not watcher.has_combat_reaction(),"rear kill awards shield charge and does not instantly alert bystanders")
	gun.tick_timers(1.0)
	check(not actor._melee_invulnerable and not actor._finisher_locked,"rear finish restores player control")
	await physics_frame
	await physics_frame
	watcher._look_for_bodies(1.0)
	check(guard.is_in_group(Awareness.BODY_GROUP) and not guard.get_meta(&"body_reported",false),
		"finished body exists but does not alarm a guard looking away")
	watcher.rotation.y = PI*.5
	watcher._look_for_bodies(1.0)
	check(guard.get_meta(&"body_reported",false) and watcher._reaction==Guard.Reaction.BODY
		and not watcher.knows_player_whereabouts(),"an actual corpse sighting starts a body search without a player lock")
	watcher.clear_pursuit()
	guard.reset_enemy()
	await _place(Vector3(0,8.1,1.55),guard.aim_point())
	var roof := block(Vector3(0,4,0),Vector3(9,0.32,8))
	await physics_frame
	await physics_frame
	check(not gun.melee_attack(true),"roof blocks otherwise valid aerial finish")
	roof.queue_free()
	await physics_frame
	await physics_frame
	actor.camera.look_at(guard.aim_point())
	check(gun.melee_attack(true) and gun._finisher_style==Moves.AERIAL,"an 8 m aerial approach can select the separate animation")
	var start: Vector3 = actor.global_position
	actor.health = 27.0
	for i in 50:
		gun.tick_timers(1.0/60.0)
	check(actor.global_position.y<0.45 and actor.global_position.y>=0.0 and start.y-actor.global_position.y>7.0,"dive moves the real collision body down safely")
	check(not guard.enabled and actor.shield_kills==1 and not watcher.has_combat_reaction(),"aerial impact finishes silently and awards shield charge")
	check(actor.health==100.0,"successful aerial stealth kill refills full health")
	var ground_pose: Dictionary = Moves.hands(Moves.STEALTH,0.567)
	var sky_pose: Dictionary = Moves.hands(Moves.AERIAL,0.567)
	check((ground_pose.boot as Vector3).is_equal_approx(Moves.BOOT_HOME) and (sky_pose.boot as Vector3).z<-1.0,"aerial boot plant is not the rear restraint animation")
	gun.tick_timers(1.0)
	check(not actor._melee_invulnerable and not actor._finisher_locked,"aerial finish releases protection and controls")
	guard.queue_free()
	watcher.queue_free()
	await physics_frame
	await _place(Vector3(0,0.04,9.4),Vector3(0,1,5))
	gun.reset_arsenal()
	var targets: Array[CharacterBody3D] = []
	for i in 5:
		var unit := Guard.new()
		unit.position = Vector3(0,0.04,8.0-float(i)*3.5)
		root.add_child(unit)
		unit.set_physics_process(false)
		targets.append(unit)
	await physics_frame
	actor.camera.look_at(targets[0].aim_point())
	actor.health = 44.0
	check(gun.melee_attack(),"initial normal finisher starts")
	for i in 4:
		check(gun.queue_melee_followup()==(i<3),"queue allows only three extra finishers")
		check(not gun.queue_melee_followup(),"extra presses cannot queue more than one follow-up per finisher")
		for t in 155:
			await physics_frame
			gun.tick_timers(1.0/60.0)
			if gun._melee_target==targets[i+1] and gun._melee_elapsed<0.12:
				break
		check(not targets[i].enabled,"queued target %d is defeated"%i)
	check(targets[4].enabled and not gun.is_melee_active() and not actor._finisher_locked and actor.health==44.0,"four-kill cap releases movement, leaves fifth target and no healing on loud kills")
	for unit in targets:
		unit.queue_free()
	await physics_frame
	await _place(Vector3(0,0.04,9.4),Vector3(0,1,5))
	gun.reset_arsenal()
	var near := Guard.new()
	var hidden := Guard.new()
	near.position = Vector3(0,0.04,8.0)
	hidden.position = Vector3(0,0.04,4.0)
	root.add_child(near)
	root.add_child(hidden)
	near.set_physics_process(false)
	hidden.set_physics_process(false)
	var gate := block(Vector3(0,1.1,6.0),Vector3(6,2.2,0.24))
	await physics_frame
	actor.camera.look_at(near.aim_point())
	check(gun.melee_attack() and gun.queue_melee_followup(),"queue starts in front of cover")
	for t in 140:
		gun.tick_timers(1.0/60.0)
	check(not near.enabled and hidden.enabled and actor.global_position.z>6.4 and not gun.is_melee_active(),"solid cover blocks chained movement and preserves hidden target")
	gate.queue_free()
	if failures==0:
		print("CRACKSHOT STEALTH FINISHERS PASS: quiet healing, safe aerial descent, physically chained melee and cap")
	quit(failures)
