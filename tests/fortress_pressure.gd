extends SceneTree

const Guard := preload("res://scripts/enemy.gd")
const Awareness := preload("res://scripts/combat_awareness.gd")
const Player := preload("res://scripts/player.gd")
var failures := 0

class Target extends CharacterBody3D:
	var active := true
	var health := 100.0
	var is_crouched := false
	var is_sprinting := false
	var is_sliding := false
	var raw_damage := 0.0
	var impacts: Array[int] = []
	var furthest_impact := 0.0
	func take_damage(amount: float) -> void:
		take_damage_from(amount,Vector3.ZERO)
	func take_damage_from(amount: float,source: Vector3) -> void:
		raw_damage += amount
		impacts.append(Engine.get_physics_frames())
		furthest_impact = maxf(furthest_impact,global_position.distance_to(source))

func _initialize() -> void:
	call_deferred("_run")

func expect(ok: bool,label: String) -> void:
	if not ok:
		failures+=1
		printerr("FORTRESS PRESSURE FAIL: ",label)

func block(at: Vector3,size: Vector3) -> StaticBody3D:
	var world := StaticBody3D.new()
	var part := CollisionShape3D.new()
	var shape := BoxShape3D.new()
	shape.size = size
	part.shape = shape
	world.position = at
	world.add_child(part)
	root.add_child(world)
	return world

func _guard(at: Vector3,id: int) -> CharacterBody3D:
	var guard := Guard.new()
	guard.position = at
	guard.exterior_creature = true
	guard.fortress_crowd = true
	guard.notice_radius = 125.0
	guard.attack_range = 49.0
	guard.attack_damage = 8.0+float(id%5)
	guard.spawn_delay = .75+float(id%7)*.21
	guard.attack_repeat_delay = 2.36+float(id%6)*.14
	guard.set_meta(&"awareness_squad",&"fixture_garrison")
	root.add_child(guard)
	return guard

func _run() -> void:
	block(Vector3(0,-.5,0),Vector3(360,1,360))
	var target := Target.new()
	var fit := CollisionShape3D.new()
	var capsule := CapsuleShape3D.new()
	capsule.height = 1.8
	capsule.radius = .33
	fit.shape = capsule
	fit.position.y = .90
	target.add_child(fit)
	target.add_to_group(&"player")
	target.position = Vector3(0,.05,-20)
	root.add_child(target)
	var whole_garrison: Array[CharacterBody3D] = []
	for i in 24:
		var x := (float(i%8)-3.5)*3.4
		var z := float(i/8)*7.0
		whole_garrison.append(_guard(Vector3(x,.02,z),i))
	var remote := _guard(Vector3(0,.02,62),24)
	var peak_pursuers := 0
	var peak_inside_twelve := 0
	var before_recovery := 0.0
	var rested_frames := 0
	var start := Engine.get_physics_frames()
	for i in 750:
		await physics_frame
		var pursuing := 0
		var nearby := 0
		for guard in whole_garrison:
			if guard.is_pursuing():
				pursuing+=1
			if guard.global_position.distance_to(target.global_position)<12.0:
				nearby+=1
		peak_pursuers = maxi(peak_pursuers,pursuing)
		peak_inside_twelve = maxi(peak_inside_twelve,nearby)
		if Awareness.fire_wave_recovering(target):
			var active_tells := 0
			for guard in whole_garrison:
				active_tells += int(guard.warning>0.0)
			if active_tells==0:
				rested_frames += 1
		if i==300:
			before_recovery = target.raw_damage
	var longest_gap := 0
	for i in range(1,target.impacts.size()):
		longest_gap = maxi(longest_gap,target.impacts[i]-target.impacts[i-1])
	var duration := float(Engine.get_physics_frames()-start)/60.0
	var remote_motion := remote.global_position.distance_to(remote.spawn_pos)
	print("FORTRESS PRESSURE: %d pursuing, %d within 12 m, %d hits, %.0f HP lost over %.2fs, %.0f HP at 5s, longest gap %.2fs, remote moved %.1fm"%
		[peak_pursuers,peak_inside_twelve,target.impacts.size(),target.raw_damage,duration,before_recovery,float(longest_gap)/60.0,remote_motion])
	expect(peak_pursuers==Awareness.MAX_FORTRESS_PURSUERS and peak_inside_twelve<=Awareness.MAX_FORTRESS_PURSUERS,
		"a dense 24-guard street actively fills its response team without dogpiling")
	expect(target.impacts.size()>=6 and before_recovery<=42.0 and target.raw_damage<=115.0,
		"extended stationary exposure is dangerous but not instant death during the first decision window")
	expect(longest_gap>=ceili(2.40*Engine.physics_ticks_per_second) and rested_frames>=90,
		"the real hit stream includes deliberate repositioning lulls with no misleading held fire tells")
	expect(target.furthest_impact<=31.5 and not remote.is_pursuing() and remote_motion<15.0,
		"one block's fight never pulls distant guards in or shoots from across the district")

	var first_team: Array[CharacterBody3D] = []
	for guard in whole_garrison:
		if guard.is_pursuing():
			first_team.append(guard)
	for i in mini(2,first_team.size()):
		first_team[i].take_damage(first_team[i].health+1.0)
	var reinforced := false
	for frame in 164:
		await physics_frame
		var active_pushers := 0
		for guard in whole_garrison:
			if guard.is_pursuing():
				active_pushers += 1
				if guard not in first_team:
					reinforced = true
		expect(active_pushers<=Awareness.MAX_FORTRESS_PURSUERS,"replacement never increases the push cap")
	expect(reinforced,"defeating pushers opens slots to surviving nearby reserves; no new enemies spawn")

	# Put a real player behind street cover. Run the actual health recovery
	# method while the same garrison loses contact and returns to its sector.
	var survivor := Player.new()
	survivor.position = Vector3(0,.05,-29.0)
	root.add_child(survivor)
	survivor.set_physics_process(false)
	survivor.active = true
	survivor.take_damage(52.0)
	block(Vector3(0,3.0,-23.0),Vector3(180,6.0,.5))
	target.queue_free()
	for guard in whole_garrison:
		guard.player = survivor
		guard.clear_pursuit()
	remote.player = survivor
	var wait_before_heal := 0.0
	for frame in 390:
		await physics_frame
		survivor._tick_health_regen(1.0/60.0)
		if frame==238:
			wait_before_heal = survivor.health
	expect(is_equal_approx(wait_before_heal,48.0) and is_equal_approx(survivor.health,100.0),
		"hard cover breaks the pressure and permits the real five-second recovery window")
	if failures==0:
		print("CRACKSHOT FORTRESS PRESSURE PASS: phased 24-guard push, real range, reserve relief and hard-cover recovery")
	quit(0 if failures==0 else 1)
