extends SceneTree
const Guard := preload("res://scripts/enemy.gd")
var failures := 0

class Target extends CharacterBody3D:
	var active := true
	var health := 1000.0
	var hits := 0
	func take_damage(amount: float) -> void:
		hits += 1
		health -= amount

func _initialize() -> void: call_deferred("_run")

func _run() -> void:
	_box(Vector3(0,-.5,-110),Vector3(190,1,480))
	var target:=Target.new()
	var shape:=CollisionShape3D.new()
	var body:=CapsuleShape3D.new()
	body.radius=.34
	body.height=1.82
	shape.shape=body
	shape.position.y=.91
	target.add_child(shape)
	target.add_to_group(&"player")
	target.position=Vector3(0,.03,-135)
	root.add_child(target)

	var guard:=Guard.new()
	guard.exterior_creature=true
	guard.notice_radius=125.0
	guard.attack_range=49.0
	guard.position.y=.05
	guard.active=true
	root.add_child(guard)
	await _wait(150)
	_check(not guard.is_pursuing() and target.hits==0,"clear target outside 125m is not an initial sighting")

	var forward:Vector3=-guard.global_basis.z
	forward.y=0.0
	target.position=guard.position+forward.normalized()*34.0
	target.position.y=.03
	for i in 155:
		await physics_frame
		if guard.is_pursuing(): break
	_check(guard.is_pursuing(),"ordinary actor acquires via actual vision at standard range")
	guard.rotation.y=0.0
	var observed := guard.position+Vector3.FORWARD*135.0
	observed.y=.03
	target.position=observed
	var initial_hits:=target.hits
	await _wait(26)
	_check(guard.is_pursuing() and guard._last_seen_player.distance_to(observed)<.15,
		"still-visible established target is actually observed at 135m instead of just retaining the old memory")
	_check(target.hits==initial_hits,"49m fire cutoff is unchanged")
	var screen:=_box(guard.position+Vector3(0.0,2.0,-44.0),Vector3(75.0,5.0,0.5))
	target.position+=Vector3(6.0,0.0,-1.0)
	await _wait(44)
	_check(guard._last_seen_player.distance_to(observed)<.15 and target.hits==initial_hits,
		"new obstructed player movement does not update last contact or cause damage")
	screen.free()
	target.position=Vector3(0,.03,-243)
	await _wait(435)
	_check(not guard.is_pursuing() and not guard._last_seen_player.is_finite() and target.hits==initial_hits,
		"ordinary pursuit still expires beyond sight rather than tracking through the map")
	print("RURAL RETENTION: 125m original acquisition; confirmed 135m witness; zero distant hits")
	if failures==0: print("CRACKSHOT RURAL PURSUIT RETENTION PASS")
	quit(mini(1,failures))

func _wait(frames:int)->void:
	for i in frames:
		await physics_frame

func _box(at:Vector3,size:Vector3)->StaticBody3D:
	var body:=StaticBody3D.new()
	var collider:=CollisionShape3D.new()
	var shape:=BoxShape3D.new()
	shape.size=size
	collider.shape=shape
	body.add_child(collider)
	body.position=at
	root.add_child(body)
	return body

func _check(ok:bool,reason:String)->void:
	if not ok:
		failures+=1
		printerr("RURAL PURSUIT RETENTION FAIL: ",reason)
