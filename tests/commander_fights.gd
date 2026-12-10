extends SceneTree
const Arsenal = preload("res://scripts/arsenal.gd")
const Player = preload("res://scripts/player.gd")
const ENEMY = preload("res://scripts/enemy.gd")
const BOSS = preload("res://scripts/commander.gd")
const TimeStop = preload("res://scripts/sidearm_time_stop.gd")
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
	assert(BOSS.SILHOUETTES.size()==BOSS.PROFILES.size())
	var unique_profiles := {}
	for profile in BOSS.SILHOUETTES:
		unique_profiles[hash(profile)]=true
	assert(unique_profiles.size()==BOSS.PROFILES.size())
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
		if id==BOSS.GHOSTLIGHT_PROFILE:
			var crown := boss.find_child("OpenAstrolabe",true,false) as MeshInstance3D
			check(crown!=null and crown.mesh is TorusMesh and boss.find_child("SummitObservatoryMask",true,false)!=null,
				"Ghostlight summit has an open observatory silhouette, distinct from the relay guard")
			check(boss.find_child("JusticarShoulderAureoleL",true,false)==null and boss._ghostlight_shield==null,
				"the summit does not inherit the relay guard's shell or protective logic")
			var dial := boss.find_child("SummitAstrolabeDial",true,false) as Node3D
			check(dial!=null and dial.find_children("*","MeshInstance3D",true,false).size() in [2,3],
				"the open astrolabe carries a batched decorative dial")
			if dial!=null:
				var resting := dial.rotation.z
				for i in 18: await physics_frame
				check(dial.rotation.z>resting+.04,"the dial moves on ordinary boss physics")
				var time_stop := TimeStop.new()
				time_stop.set_active(true,[boss])
				var paused_angle := dial.rotation.z
				for i in 12: await physics_frame
				check(is_equal_approx(dial.rotation.z,paused_angle),"Time Stop also holds the cosmetic dial")
				time_stop.set_active(false,[])
				for i in 12: await physics_frame
				check(dial.rotation.z>paused_angle+.02,"the dial resumes in place")
				boss.reset_enemy()
				boss.cooldown = 50.0
				check(is_zero_approx(dial.rotation.z),"boss reset restores the dial's resting phase")

		var persona := {0:"VelvetStageFins",1:"SculptorQuarriedMantle",4:"LongWakeHydrofoil"}
		if persona.has(id):
			var visual: Node3D = boss.find_child(persona[id],true,false)
			check(visual!=null and visual.get_parent()==boss._finisher_torso and
				visual.find_children("*","MeshInstance3D",true,false).size()>=2 and
				visual.find_children("*","CollisionObject3D",true,false).is_empty(),
				"distinct, torso-attached cosmetic silhouette with no added collision: "+boss.commander_title)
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
	for pellet in 20:
		guns._damage_ray(origin,origin.direction_to(aim),2.0,35.0*2.0,1,Color.WHITE,-1.0,1.0,-1,{},0,true,{}, {})
	check(boss.enabled and boss.health>boss.max_health*.4,
		"even two full doubled contact volleys do not erase a commander health phase")
	var before_rifle: float = boss.health
	guns._damage_ray(origin,origin.direction_to(aim),2.0,116.0,1,Color.WHITE,-1.0,1.0,-1,{},3,false,{}, {})
	check(is_equal_approx(before_rifle-boss.health,313.2) and boss.enabled,
		"precise rifle weak-point shot is substantially stronger but never executes a healthy commander")
	boss.queue_free()
	await physics_frame
	await _check_ghostlight_burst()
	await _check_ghostlight_shotgun_response(false)
	await _check_ghostlight_shotgun_response(true)
	await _check_ram(false)
	await _check_ram(true)
	await _check_ram(true,true)
	guns.queue_free()
	shooter.queue_free()
	actor.queue_free()
	floor.queue_free()
	await physics_frame
	if failures==0:
		print("CRACKSHOT COMMANDER FIGHTS PASS: eleven telegraphs, real hitboxes, cover and dodge, armored contact-gauge, rifle weak-point damage, Ghostlight ward and close-shot counter")
	quit(1 if failures else 0)

func _check_ram(commander: bool, weakened := false) -> void:
	var rider := Player.new()
	rider.position = Vector3(-12,0,0)
	root.add_child(rider)
	rider.set_physics_process(false)
	rider.set_process(false)
	rider._set_motorcycle_active(true)
	var enemy: CharacterBody3D = BOSS.new() if commander else ENEMY.new()
	if commander:
		enemy.configure_commander(6)
	enemy.position = Vector3(-12,0,-1.73)
	root.add_child(enemy)
	enemy.set_physics_process(false)
	await physics_frame
	await physics_frame
	if commander:
		check(not enemy.take_motorcycle_hit(.12) and enemy.health==enemy.max_health,"rolling into a commander cannot chip away its health")
	if weakened:
		enemy.health = enemy.max_health*.10
	var start_health: float = enemy.health
	rider.velocity = Vector3.FORWARD*Player.MOTORCYCLE_SPEED
	rider._tick_motorcycle(1.0/60.0,false)
	if commander and not weakened:
		var damage: float = start_health-enemy.health
		check(enemy.enabled and damage>=start_health*.19 and damage<=start_health*.23,
			"top-speed ram takes a meaningful, nonlethal bite out of a full-health boss (%.0f / %.0f)"%[damage,start_health])
		check(absf(rider.velocity.z)<Player.MOTORCYCLE_SPEED*.1,"living commander physically stops a direct ram")
	else:
		check(not enemy.enabled,"a regular or weakened commander still goes down in a single direct ram")
		check(rider.velocity.z<-Player.MOTORCYCLE_SPEED*.7,"a regular kill still carries bike momentum through")
	enemy.queue_free()
	rider.queue_free()
	await physics_frame


func _check_ghostlight_burst() -> void:
	var shooter := Player.new()
	shooter.position = Vector3(0,0,-12)
	root.add_child(shooter)
	shooter.set_physics_process(false)
	shooter.set_process(false)
	var guns := Arsenal.new()
	root.add_child(guns)
	guns.setup(shooter,shooter.camera)
	guns.set_physics_process(false)
	guns.slot = 3
	guns.super_remaining = Arsenal.SUPER_DURATION
	guns._super_blend = 1.0
	var boss := BOSS.new()
	boss.configure_commander(6)
	boss.active = true
	root.add_child(boss)
	boss.player = shooter
	boss.cooldown = 50.0
	await physics_frame
	await physics_frame
	var cadence := 1.0/60.0
	var starting_health: float = shooter.health
	var shots: Array[float] = []
	var hp_trace: Array[float] = []
	var ward_starts := 0
	var previously_warded := false
	var dodged := false
	for frame in 240:
		await physics_frame
		guns.tick_timers(cadence)
		if boss.enabled:
			var warded: bool = boss._ward_visual.visible
			if warded and not previously_warded:
				ward_starts += 1
				check(boss._events.size()==1 and boss.commander_telegraph.begins_with("GHOSTLIGHT WARD"),"ward and dodge marker are visible together")
			previously_warded = warded
			if shots.size()==4 and warded and not dodged:
				check(boss.health>0.0,"Ghostlight survives the opening burst long enough to telegraph")
				shooter.position.x += 7.0
				dodged = true
			var aim: Vector3 = boss._head_collision.global_position
			shooter.camera.look_at_from_position(shooter.global_position+Vector3.UP*1.64,aim)
			if guns.fire_weapon():
				shots.append(frame*cadence)
				hp_trace.append(boss.health)
		else:
			break
	print("Ghostlight scoped super trace, time and HP: ",shots," / ",hp_trace)
	check(hp_trace.size()>2 and is_equal_approx(hp_trace[0],1360.2) and is_equal_approx(hp_trace[1],915.0)
		and (is_equal_approx(hp_trace[1]-hp_trace[2],174.0*BOSS.WARD_DAMAGE_FACTOR)
			or is_equal_approx(hp_trace[1]-hp_trace[2],469.8*BOSS.WARD_DAMAGE_FACTOR)),
		"first headshot is unchanged; ward transition stops overflow, but shots still do damage")
	check(ward_starts==1 and dodged and shooter.health==starting_health and not boss.enabled and not boss._ward_visual.visible
		and shots.back()>1.50,"one ward turn, marked area is dodgeable, and boss can be defeated normally after it")
	boss.reset_enemy()
	check(is_equal_approx(boss.health,1830.0) and not boss._ghostlight_ward_used and boss._events.is_empty(),"reset restores normal health and readies a fresh ward")
	boss.cooldown = 50.0
	shooter.position = Vector3(0,0,-12)
	await physics_frame
	await physics_frame
	boss.take_damage(1000.0)
	check(boss._events.size()==1,"new encounter can re-create the ward pulse")
	for frame in 68:
		await physics_frame
	check(is_equal_approx(starting_health-shooter.health,30.0) and boss._events.is_empty() and not boss._ward_visual.visible,
		"remaining in the marked area lands exactly one pulse, and the ward expires")
	var exposed_hp: float = boss.health
	boss.take_damage(100.0)
	check(is_equal_approx(exposed_hp-boss.health,100.0),"ordinary damage is restored when the ward expires")
	boss.queue_free()
	guns.queue_free()
	shooter.queue_free()
	await physics_frame

func _check_ghostlight_shotgun_response(dodge: bool) -> void:
	var shooter := Player.new()
	shooter.position = Vector3(20.0,0,-3.2)
	root.add_child(shooter)
	shooter.set_physics_process(false)
	shooter.set_process(false)
	var guns := Arsenal.new()
	root.add_child(guns)
	guns.setup(shooter,shooter.camera)
	guns.set_physics_process(false)
	guns.set_process(false)
	guns.slot = 0
	guns.super_remaining = Arsenal.SUPER_DURATION
	guns._super_blend = 1.0
	var boss := BOSS.new()
	boss.position = Vector3(20,0,0)
	boss.configure_commander(6)
	root.add_child(boss)
	boss.player = shooter
	var initial_health: float = shooter.health
	var triggered := false
	var counter_starts := 0
	var was_counter := false
	var finished_seconds := -1.0
	for frame in 300:
		await physics_frame
		if not boss.enabled:
			finished_seconds = float(frame)/60.0
			break
		var counter_active: bool = boss.commander_telegraph.begins_with("GHOSTLIGHT COUNTER")
		if counter_active and not was_counter:
			counter_starts += 1
			check(boss._events.size()==2 and boss._ward_visual.visible,
				"sustained close pressure announces two readable counter zones before impact")
			if dodge:
				shooter.position.x += 6.0
			triggered = true
		was_counter = counter_active
		guns.tick_timers(1.0/60.0)
		shooter.camera.look_at_from_position(shooter.global_position+Vector3.UP*1.64,boss.aim_point())
		guns.fire_weapon()
	check(triggered and counter_starts==1 and finished_seconds>=2.20
		and (not boss._ward_visual.visible) and boss._events.is_empty(),
		"one bounded close-shot counter resolves; Ghostlight stays normally defeatable")
	check(is_equal_approx(initial_health-shooter.health,0.0 if dodge else 65.0),
		"counter rewards clearing both marks, not continuing to tank the shotgun burst")
	print("Ghostlight close super shotgun: %.3fs, %d health left, dodge=%s"%[finished_seconds,shooter.health,dodge])
	boss.queue_free()
	guns.queue_free()
	shooter.queue_free()
	await physics_frame
