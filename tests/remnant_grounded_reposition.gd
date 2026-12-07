extends SceneTree

const Guard := preload("res://scripts/enemy.gd")
var failures := 0

class Target extends CharacterBody3D:
	var active := true
	var health := 100.0
	var is_crouched := false
	var impacts := 0
	func take_damage_from(_amount: float,_source: Vector3) -> void:
		impacts+=1

func _initialize() -> void:
	call_deferred("_run")

func _expect(ok: bool,label: String) -> void:
	if not ok:
		failures += 1
		printerr("REMNANT GROUNDED REPOSITION FAIL: ",label)

func _box(at: Vector3,size: Vector3) -> StaticBody3D:
	var body := StaticBody3D.new()
	body.position = at
	var collider := CollisionShape3D.new()
	var box := BoxShape3D.new()
	box.size = size
	collider.shape = box
	body.add_child(collider)
	root.add_child(body)
	return body

func _spawn_target(at: Vector3) -> Target:
	var actor := Target.new()
	var hit := CollisionShape3D.new()
	var cap := CapsuleShape3D.new()
	cap.radius = .33
	cap.height = 1.8
	hit.shape = cap
	hit.position.y = .9
	actor.position = at
	actor.add_to_group(&"player")
	actor.add_child(hit)
	root.add_child(actor)
	return actor

func _spawn_guard(at: Vector3,step: bool) -> Guard:
	var guard := Guard.new()
	guard.exterior_creature = true
	guard.small_skirmish_pressure = step
	guard.attack_range = 49.0
	guard.position = at
	root.add_child(guard)
	guard.active = true
	return guard

func _observe_open(step: bool) -> Vector2:
	var target := _spawn_target(Vector3(0,.04,-36))
	var guard := _spawn_guard(Vector3(0,.04,0),step)
	for index in 190:
		await physics_frame
		if target.impacts>0:
			break
	_expect(target.impacts==1,"ordinary guard completes its normal first attack")
	var before := guard.position
	var clean_recovery := true
	for index in 40:
		await physics_frame
		clean_recovery = clean_recovery and guard.warning<=0.0
	var delta := guard.position-before
	_expect(clean_recovery and target.impacts==1,"lateral reposition belongs to the recovery, never another tell or hit")
	var result := Vector2(absf(delta.x),-delta.z)
	target.queue_free()
	guard.queue_free()
	await physics_frame
	return result

func _run() -> void:
	_box(Vector3(0,-.5,0),Vector3(210,1,210))
	var baseline := await _observe_open(false)
	var revised := await _observe_open(true)
	print("REMNANT REPOSITION: holding exposure legacy ",baseline," revised ",revised)
	_expect(baseline.x<.26 and revised.x>1.35 and revised.y>1.0,
		"an exposed lone guard moves across the old sightline and still closes distance")
	# A low fork can catch a capsule even when its chest-height ray clears it.
	# Vary stock wander waypoints with the actor physically stuck at the fork.
	var target := _spawn_target(Vector3(0,.04,130))
	var stuck := _spawn_guard(Vector3(0,.04,0),false)
	var collar: Array[StaticBody3D] = []
	for side in [-1.0,1.0]:
		collar.append(_box(Vector3(side*.39,.22,0),Vector3(.16,.44,.94)))
		collar.append(_box(Vector3(0,.22,side*.39),Vector3(.94,.44,.16)))
	var turn := 0.0
	var max_displacement := 0.0
	var previous := stuck.rotation.y
	for direction: Vector3 in [Vector3.FORWARD,Vector3.RIGHT,Vector3.BACK,Vector3.LEFT,Vector3.FORWARD]:
		stuck._roam_goal=stuck.spawn_pos+direction*8.0
		stuck._roam_wait=12.0
		for index in 25:
			await physics_frame
			if direction!=Vector3.FORWARD or turn>0.0:
				turn+=absf(angle_difference(previous,stuck.rotation.y))
			previous=stuck.rotation.y
			max_displacement = maxf(max_displacement,Vector2(stuck.position.x,stuck.position.z).length())
	print("REMNANT FIRM FOOTING: accumulated turn ",rad_to_deg(turn),"° while pinned at most ",max_displacement,"m")
	_expect(max_displacement<.16 and turn<1.9,"blocked steering selections cannot spin a stationary body")
	for wall in collar:
		wall.queue_free()
	stuck._roam_goal=stuck.spawn_pos+Vector3.RIGHT*8.0
	stuck._roam_wait=12.0
	for index in 54:
		await physics_frame
	_expect(stuck.position.x>1.2 and absf(angle_difference(stuck.rotation.y,-PI*.5))<.45,
		"once clear, the same actor moves and turns normally with real travel")
	if failures==0:
		print("CRACKSHOT REMNANT GROUNDED REPOSITION PASS")
	quit(int(failures>0))
