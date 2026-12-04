extends SceneTree
const Arsenal = preload("res://scripts/arsenal.gd")
const Player = preload("res://scripts/player.gd")
const BOSS = preload("res://scripts/commander.gd")
var failures := 0

class Actor extends CharacterBody3D:
	var active := true
	var health := 100.0
	var is_crouched := false
	func take_damage(amount: float) -> void:
		health = maxf(0.0,health-amount)

func _initialize() -> void:
	call_deferred("_run")

func check(result: bool,what: String) -> void:
	if not result:
		failures += 1
		printerr("COMMANDER FIGHT FAIL: ",what)

func _wall(at: Vector3,size: Vector3) -> StaticBody3D:
	var wall := StaticBody3D.new()
	var fit := CollisionShape3D.new()
	var bounds := BoxShape3D.new()
	bounds.size = size
	fit.shape = bounds
	wall.position = at
	wall.add_child(fit)
	root.add_child(wall)
	return wall

func _run() -> void:
	var floor := _wall(Vector3(0,-.5,0),Vector3(100,1,100))
	var actor := Actor.new()
	actor.position = Vector3(0,0,14)
	var fit := CollisionShape3D.new()
	fit.position.y = .9
	var actor_shape := CapsuleShape3D.new()
	actor_shape.height = 1.8
	actor_shape.radius = .29
	fit.shape = actor_shape
	actor.add_child(fit)
	actor.add_to_group(&"player")
	root.add_child(actor)
	await physics_frame
	await physics_frame
	var attacks := {}
	var expected_counts := [3,1,2,1,2,1,3,4,5,2,2]
	for id in BOSS.PROFILES.size():
		var boss := BOSS.new()
		boss.configure_commander(id)
		root.add_child(boss)
		boss.player = actor
		boss.cooldown = 50.0
		await physics_frame
		await physics_frame
		check(boss.max_health>=1600.0 and boss.aim_point().y>1.85 and (boss.collision.shape as CapsuleShape3D).height>2.5 and not boss.can_be_finished(),"large fitted body and health: %s"%boss.commander_title)
		var actual_head: Vector3 = boss._head_collision.global_position
		var ray := PhysicsRayQueryParameters3D.create(actual_head+Vector3.RIGHT*2.0,actual_head,2,[actor.get_rid()])
		var head := boss.get_world_3d().direct_space_state.intersect_ray(ray)
		check(head.get("collider")==boss and boss.is_head_hit(int(head.get("shape",-1))),"actual elevated head collider: %s"%boss.commander_title)
		if id==8:
			boss.health = boss.max_health*.43
		boss._shoot(actor.global_position+Vector3.UP*.9)
		check(boss._events.size()==expected_counts[id],"scheduled attack for %s: %d"%[boss.commander_title,boss._events.size()])
		attacks[boss.commander_telegraph] = true
		if id==5:
			boss.take_damage(100.0)
			check(is_equal_approx(boss.health,boss.max_health-38.0),"ward mitigates damage")
		if id==1 and not boss._events.is_empty():
			var wave: Dictionary = boss._events[0]
			actor.position.x = 8.0
			await physics_frame
			await physics_frame
			boss._apply_pattern(wave)
			check(actor.health==100.0,"target can sidestep stationary telegraph")
			actor.position.x = 0.0
			var wall := _wall(Vector3(0,2.0,8.0),Vector3(8,4,0.5))
			await physics_frame
			await physics_frame
			boss._apply_pattern(wave)
			check(actor.health==100.0,"solid cover blocks committed blast")
			wall.queue_free()
			await physics_frame
			await physics_frame
			boss._apply_pattern(wave)
			check(actor.health==57.0,"remaining in open telegraph deals damage")
			actor.health = 100.0
		boss.queue_free()
		await physics_frame
	check(attacks.size()==11,"eleven distinct fight telegraphs")
	# Run real damage rays against the largest exposed weak point to reproduce
	# the complaint, then force the worst possible all-pellet contact burst.
	var shooter := Player.new()
	root.add_child(shooter)
	shooter.set_physics_process(false)
	shooter.set_process(false)
	var guns := Arsenal.new()
	root.add_child(guns)
	guns.setup(shooter,shooter.camera)
	guns.set_physics_process(false)
	var boss := BOSS.new()
	boss.configure_commander(2)
	boss.position.x = 8.0
	boss.active = false
	root.add_child(boss)
	await physics_frame
	await physics_frame
	var aim: Vector3 = boss._head_collision.global_position
	var origin := aim+Vector3.RIGHT*1.5
	var first_hp: float = boss.health
	for pellet in 30:
		guns._damage_ray(origin,origin.direction_to(aim),2.0,35.0,1,Color.WHITE,-1.0,1.0,-1,{},0,false,{}, {})
	check(boss.enabled and boss.health>boss.max_health*.55 and boss.health<first_hp-500.0,
		"three perfect ten-pellet contact volleys are survivable but still hurt (%.0f / %.0f HP)"%[boss.health,boss.max_health])
	boss.health = boss.max_health
	for pellet in 26:
		guns._damage_ray(origin,origin.direction_to(aim),2.0,35.0*1.35,1,Color.WHITE,-1.0,1.0,-1,{},0,true,{}, {})
	check(boss.enabled and boss.health>boss.max_health*.5,
		"even two full enhanced contact volleys do not erase a commander health phase")
	var before_rifle: float = boss.health
	guns._damage_ray(origin,origin.direction_to(aim),2.0,116.0,1,Color.WHITE,-1.0,1.0,-1,{},3,false,{}, {})
	check(is_equal_approx(before_rifle-boss.health,313.2) and boss.enabled,
		"precise rifle weak-point shot is substantially stronger but never executes a healthy commander")
	boss.queue_free()
	guns.queue_free()
	shooter.queue_free()
	actor.queue_free()
	floor.queue_free()
	await physics_frame
	if failures==0:
		print("CRACKSHOT COMMANDER FIGHTS PASS: eleven telegraphs, real hitboxes, cover and dodge, armored contact-gauge and rifle weak-point damage")
	quit(1 if failures else 0)
