extends SceneTree
## Run real physics contact against grouped Remnants, then break that contact.
const Guard := preload("res://scripts/enemy.gd")
const Turret := preload("res://scripts/fortress_turret.gd")
const Awareness := preload("res://scripts/combat_awareness.gd")
var failures := 0

class Target extends CharacterBody3D:
	var active := true
	var health := 100.0
	var is_crouched := false
	var is_sprinting := false
	var is_sliding := false
	var impacts: Array[int] = []
	var sources: Array[Vector3] = []
	func take_damage(amount: float) -> void:
		take_damage_from(amount,Vector3.INF)
	func take_damage_from(amount: float, source: Vector3) -> void:
		health -= amount
		impacts.append(Engine.get_physics_frames())
		sources.append(source)

func _initialize() -> void:
	call_deferred("_run")

func ticks(n: int) -> void:
	for i in n:
		await physics_frame

func expect(ok: bool, label: String) -> void:
	if not ok:
		failures+=1
		printerr("CRACKSHOT FIELD SURVIVABILITY FAIL: ",label)

func block(at: Vector3, extent: Vector3) -> StaticBody3D:
	var body := StaticBody3D.new()
	var hit := CollisionShape3D.new()
	var box := BoxShape3D.new()
	box.size = extent
	hit.shape = box
	body.position = at
	body.add_child(hit)
	root.add_child(body)
	return body

func guard(at: Vector3) -> CharacterBody3D:
	var actor := Guard.new()
	actor.exterior_creature = true
	actor.fortress_crowd = true
	actor.attack_damage = 12.0
	actor.spawn_delay = .02
	actor.position = at
	root.add_child(actor)
	return actor

func _run() -> void:
	block(Vector3(0,-.5,0),Vector3(250,1,250))
	var target := Target.new()
	target.position = Vector3(0,.02,-15.0)
	var hit := CollisionShape3D.new()
	var capsule := CapsuleShape3D.new()
	capsule.height = 1.8
	capsule.radius = .33
	hit.shape = capsule
	hit.position.y = .90
	target.add_child(hit)
	target.add_to_group(&"player")
	root.add_child(target)
	var squad: Array[CharacterBody3D] = []
	for i in 24:
		squad.append(guard(Vector3((i%8-3.5)*2.4,.02,(i/8)*3.1)))
	await ticks(44)
	expect(target.impacts.is_empty(),"twenty-four actual guards cannot hit during the initial roughly 0.7 s exposure")
	var peak_tells := 0
	for i in 79:
		await physics_frame
		var tells := 0
		for actor in squad:
			if actor.warning>0.0:
				tells += 1
		peak_tells = maxi(peak_tells,tells)
	expect(peak_tells==Awareness.MAX_FIRE_TELLS,"no more than two visible windups under a real squad approach")
	for actor in squad:
		expect(actor._charge_light.scale.length()<0.2,"Remnant emitter stays fitted, not a unit-size cartoon sphere")
	var exposure_health := target.health
	var exposure_delivered := target.impacts.size()
	expect(exposure_delivered>=2 and exposure_health>=40.0 and exposure_health<100.0,
		"two seconds of loud exposure have real stakes but are survivable from full health")
	for i in range(1,target.impacts.size()):
		var gap := target.impacts[i]-target.impacts[i-1]
		expect(gap>=ceili(Awareness.FIRE_SPACING_SECONDS*Engine.physics_ticks_per_second),
			"actual damage frames cannot synchronize into a burst")
	for location in target.sources:
		expect(location.is_finite() and location.distance_to(target.position)>.5,"directional feedback gets the actual attacker position")

	block(Vector3(0.0,2.5,-11.0),Vector3(120.0,5.0,.31))
	target.position = Vector3(0,.02,-20.0)
	await ticks(6)
	var old_hits := target.impacts.size()
	var cached: Array[Vector3] = []
	for actor in squad:
		cached.append(actor._last_seen_player)
	target.position.x = -12.0
	await ticks(68)
	expect(target.impacts.size()==old_hits,"solid cover cancels already charging attacks without granting the squad a free shot")
	for i in squad.size():
		expect(squad[i].warning<=0.0 and squad[i]._last_seen_player==cached[i],"guards retain last seen position, not live movement behind cover")
	await ticks(440)
	for actor in squad:
		expect(not actor.is_pursuing() and actor.stealth_status()<=0.0,"physical line-of-sight break eventually clears pursuit")
		actor.queue_free()
	await ticks(3)

	# The crouched stance provides no invisibility; only real cover gates
	# awareness and incoming fire. Isolate that contract from the big squad.
	target.position = Vector3(50,.03,-8.0)
	target.is_crouched = true
	capsule.height = 1.08
	hit.position.y = 0.54
	var shield := block(Vector3(50,2.5,-4),Vector3(12,5,.31))
	var scout := guard(Vector3(50,.02,0))
	await ticks(16)
	expect(not scout.is_pursuing() and not scout.knows_player_whereabouts(),
		"solid cover hides the crouched player even at close range")
	shield.queue_free()
	await ticks(28)
	expect(scout.is_pursuing() and scout.knows_player_whereabouts(),
		"exposed crouching gives no stealth grace period against an actual nearby guard")
	var last_seen: Vector3 = scout._last_seen_player
	var prior_hits := target.impacts.size()
	block(Vector3(50,2.5,-4),Vector3(12,5,.31))
	target.position.x=53
	await ticks(29)
	expect(target.impacts.size()==prior_hits and scout.warning<=0.0 and scout._last_seen_player==last_seen,
		"solid cover cancels attacks and does not transmit moved player coordinates at crouch height")
	scout.queue_free()
	await ticks(2)

	# The radio alert still reaches the near and far guards as promised;
	# unaware troops spread across local lanes rather than pathing to one pin.
	var radio := guard(Vector3(20,.02,49))
	var local_a := guard(Vector3(27,.02,49))
	var local_b := guard(Vector3(14,.02,49))
	var backup := guard(Vector3(73,.02,49))
	await ticks(2)
	var reported := Vector3(20,.02,33)
	Awareness.broadcast_sighting(radio,reported)
	expect(local_a.has_combat_reaction() and local_b.has_combat_reaction() and backup.has_combat_reaction(),
		"alert still reaches this fortress squad within the existing 300-foot radius")
	expect(local_a._reaction_goal.distance_to(local_b._reaction_goal)>4.0
		and backup.global_position.distance_to(backup._reaction_goal)<=16.01 and not backup.is_pursuing(),
		"non-witnesses take distinct response lanes, and backup holds its own block")
	for listener in [radio,local_a,local_b,backup]:
		listener.queue_free()
	await ticks(2)

	# Sentries can still control a lane. They don't stack their entire
	# charge simultaneously into an untelegraphed hit at the gate.
	target.position = Vector3(-84,.02,-15.0)
	target.is_crouched = false
	capsule.height = 1.8
	hit.position.y = .90
	target.impacts.clear()
	target.health = 100.0
	var sentries: Array[StaticBody3D] = []
	for i in 3:
		var turret := Turret.new()
		turret.position = Vector3(-84.0+(i-1)*5.5,0.0,-2.0)
		turret.setup("t%d"%i,{})
		root.add_child(turret)
		sentries.append(turret)
	await ticks(35)
	expect(target.impacts.is_empty(),"sentry tracking gives a standing target a visible charge window")
	await ticks(99)
	expect(target.impacts.size()>=2 and target.health>=68.0,"three unobstructed sentries apply measured, not simultaneous, pressure (%d hits, %.0f HP)"%[target.impacts.size(),target.health])
	for i in range(1,target.impacts.size()):
		expect(target.impacts[i]-target.impacts[i-1]>=ceili(Awareness.TURRET_SPACING_SECONDS*Engine.physics_ticks_per_second),
			"all sentry damage consumes shared target cadence")
	block(Vector3(-84.0,2.5,-9.0),Vector3(20.0,5.0,.31))
	await ticks(3)
	var before_cover := target.impacts.size()
	await ticks(83)
	expect(target.impacts.size()==before_cover,"a real wall stops charged sentries")

	if failures==0:
		print("CRACKSHOT FIELD SURVIVABILITY PASS: 24 guards, %d hits / %.0f HP after 2.05s; grounded cover, paced group fire and sentries, quiet escape"%
			[exposure_delivered,exposure_health])
	quit(0 if failures==0 else 1)
