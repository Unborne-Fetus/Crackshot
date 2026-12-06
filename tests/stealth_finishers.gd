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
	check(not gun.melee_attack(true),"obsolete quiet request never starts a frontal execution")
	await _place(Vector3(0,0.04,1.45),guard.aim_point())
	check(not gun.melee_attack(true),"obsolete quiet request never starts a rear execution")
	await _place(Vector3(0,8.1,1.55),guard.aim_point())
	check(not gun.melee_attack(true) and not gun.is_melee_active(),"obsolete quiet request never starts an aerial execution")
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
		print("CRACKSHOT STEALTH FINISHERS PASS: removed quiet executions, retained chained combat and cap")
	quit(failures)
