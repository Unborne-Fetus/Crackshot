extends SceneTree
## Runtime check: all game commanders retain their original fight, gain an
## individually timed signature, and close their warning before impact.
const Boss = preload("res://scripts/commander.gd")
var failed := 0

class Actor extends CharacterBody3D:
	var active := true
	var health := 100.0
	var is_crouched := false
	func take_damage(amount: float) -> void:
		health = maxf(0.0,health-amount)

func _initialize() -> void:
	call_deferred("_run")

func check(ok: bool,label: String) -> void:
	if not ok:
		failed += 1
		push_error("COMMANDER PERSONA: "+label)

func _wall(at: Vector3,size: Vector3) -> StaticBody3D:
	var body := StaticBody3D.new()
	var hit := CollisionShape3D.new()
	var cube := BoxShape3D.new()
	cube.size = size
	hit.shape = cube
	body.position = at
	body.add_child(hit)
	root.add_child(body)
	return body

func _actor() -> Actor:
	var actor := Actor.new()
	var hit := CollisionShape3D.new()
	var capsule := CapsuleShape3D.new()
	capsule.height = 1.8
	capsule.radius = .29
	hit.shape = capsule
	hit.position.y = .9
	actor.add_child(hit)
	actor.position = Vector3(0,0,14)
	root.add_child(actor)
	return actor

func _run() -> void:
	var floor := _wall(Vector3(0,-.5,0),Vector3(100,1,100))
	var actor := _actor()
	var identities := {}
	var timings := {}
	for profile in Boss.PROFILES.size():
		var boss := Boss.new()
		boss.configure_commander(profile)
		root.add_child(boss)
		boss.set_physics_process(false)
		boss.player = actor
		await physics_frame
		await physics_frame
		check(String(Boss.PROFILES[profile][0])==boss.commander_title,"gallery and encounter share identity")
		identities[boss.commander_title] = true
		boss._sequence = 1
		boss._shoot(boss._player_center())
		check(not boss._events.is_empty(),boss.commander_title+": complete second volley")
		if profile!=Boss.GHOSTLIGHT_PROFILE:
			check(boss._authored_volley and not boss.commander_telegraph.is_empty(),boss.commander_title+": authored second phrase")
			check(is_equal_approx(float(boss._events[0].duration),float(Boss.PHRASES[profile][1])),boss.commander_title+": declared warning span")
			timings[boss._events[0].duration] = true
			var unguarded := 100.0
			check(boss.scale_projectile_hit(100.0,1,false)<unguarded,boss.commander_title+": distinctive plating")
			boss._counter_left = 1.0
			check(boss.scale_projectile_hit(100.0,1,true)>185.0,boss.commander_title+": visible weak-point bonus")
			boss._counter_left = 0.0
		check(boss._events.size()<=Boss.ARENA_WAVE_LIMIT,boss.commander_title+": bounded queue")
		var marker_count := 0
		for event: Dictionary in boss._events:
			if (event.marker as Node3D).visible:
				marker_count += 1
		check(marker_count==1,boss.commander_title+": one cue at a time")

		if profile==0:
			boss._clear_patterns()
			boss._authored_volley = true
			boss.cooldown = 60.0
			boss._physics_process(.016)
			check(boss._core.visible and boss._counter_left>1.4,"the automatic post-phrase cue and the precision window coincide")
			boss._physics_process(1.55)
			check(not boss._core.visible and boss._counter_left<=0,"the glowing module closes with the window")

		if profile==1:
			var impulse: Dictionary = boss._events[0]
			actor.position = Vector3(1,0,14)
			await physics_frame
			await physics_frame
			boss._apply_pattern(impulse)
			check(actor.health<100.0 and actor.velocity.x>5.0,"a standing actor takes a floor shove")
			actor.health = 100.0
			actor.velocity = Vector3.ZERO
			actor.position = Vector3(7,0,14)
			await physics_frame
			await physics_frame
			boss._apply_pattern(impulse)
			check(actor.health==100.0 and actor.velocity==Vector3.ZERO,"out of the marked shove, no damage or impulse")

		if profile==2 or profile==5:
			actor.position = Vector3(0,0,14)
			await physics_frame
			await physics_frame
			check(boss._mirror_left==0.0,boss.commander_title+": no return on the second volley")
			boss._clear_patterns()
			boss._sequence = 3
			boss._shoot(boss._player_center())
			check(boss._mirror_left>0.0,boss.commander_title+": fourth volley opens the mirror")
			var count: int = boss._events.size()
			var first := boss.scale_projectile_hit(100.0,1,false)
			var second := boss.scale_projectile_hit(100.0,1,false)
			check(first<second and boss._events.size()==count+1,boss.commander_title+": one return only, not one per contact")
			var echo: Dictionary = boss._events.back()
			check(echo.kind=="mirror_note" and float(echo.duration)>=.9,boss.commander_title+": marked, reactable return")
			actor.position.x = 4.0
			await physics_frame
			await physics_frame
			boss._apply_pattern(echo)
			check(actor.health==100.0,boss.commander_title+": reflected line can be sidestepped")
			actor.position.x = 0.0
			await physics_frame
			await physics_frame
			boss._apply_pattern(echo)
			check(actor.health<100.0,boss.commander_title+": staying put allows the pulse to connect")
			actor.health = 100.0

		if profile==10:
			var blink: Dictionary = boss._events[0]
			var origin: Vector3 = boss.global_position
			var mark: Vector3 = blink.target
			var edge := (mark-origin).normalized()
			var barrier := _wall((mark+origin)*.5+Vector3.UP,Vector3(.55,2.4,5))
			await physics_frame
			await physics_frame
			boss._apply_pattern(blink)
			check(not boss._blink_arrived and boss.global_position.is_equal_approx(origin),"the premarked blink cannot cross a solid wall")
			boss._tick_pattern_at(1,.016)
			check(boss._events.size()==1,"blocked arrivals cannot send a phantom follow-up")
			barrier.free()
			await physics_frame
			await physics_frame
			boss._apply_pattern(blink)
			check(boss._blink_arrived and (boss.global_position-origin).dot(edge)>4.0,"a clear blink lands inside its warning")

		boss.free()
		actor.position = Vector3(0,0,14)
		await physics_frame
	check(identities.size()==11 and timings.size()>=9,"full roster and distinct opening cadence")
	actor.free()
	floor.free()
	if failed==0:
		print("CRACKSHOT COMMANDER PERSONA PASS: 11 identities, 10 new signatures, preserved Ghostlight, visible counters and bounded reflection")
	quit(1 if failed else 0)
