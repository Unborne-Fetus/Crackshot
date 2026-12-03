extends SceneTree

const Guns = preload("res://scripts/arsenal.gd")
const Player = preload("res://scripts/player.gd")
const Guard = preload("res://scripts/enemy.gd")
const Moves = preload("res://scripts/finishers.gd")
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
	gun.tick_timers(Guns.MELEE_IMPACT+0.01)
	check(not guard.enabled and actor.shield_kills==1 and not watcher.has_combat_reaction(),"rear kill awards shield charge and does not instantly alert bystanders")
	gun.tick_timers(1.0)
	check(not actor._melee_invulnerable and not actor._finisher_locked,"rear finish restores player control")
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
	for i in 50:
		gun.tick_timers(1.0/60.0)
	check(actor.global_position.y<0.45 and actor.global_position.y>=0.0 and start.y-actor.global_position.y>7.0,"dive moves the real collision body down safely")
	check(not guard.enabled and actor.shield_kills==1 and not watcher.has_combat_reaction(),"aerial impact finishes silently and awards shield charge")
	var ground_pose: Dictionary = Moves.hands(Moves.STEALTH,0.567)
	var sky_pose: Dictionary = Moves.hands(Moves.AERIAL,0.567)
	check((ground_pose.boot as Vector3).is_equal_approx(Moves.BOOT_HOME) and (sky_pose.boot as Vector3).z<-1.0,"aerial boot plant is not the rear restraint animation")
	gun.tick_timers(1.0)
	check(not actor._melee_invulnerable and not actor._finisher_locked,"aerial finish releases protection and controls")
	if failures==0:
		print("CRACKSHOT STEALTH FINISHERS PASS: held rear attack, silent resolution, blocked and safe aerial descent")
	quit(failures)
