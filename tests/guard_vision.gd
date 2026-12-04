extends SceneTree
const Guard = preload("res://scripts/enemy.gd")
var failures := 0

class Target extends CharacterBody3D:
	var active := true
	var health := 100.0
	var is_crouched := false
	var is_sliding := false
	var is_sprinting := false

func _initialize() -> void:
	call_deferred("_run")

func ticks(count: int) -> void:
	for i in count:
		await physics_frame

func expect(ok: bool,label: String) -> void:
	if not ok:
		failures += 1
		printerr("CRACKSHOT GUARD VISION FAIL: ",label)

func block(at: Vector3,size: Vector3) -> StaticBody3D:
	var body := StaticBody3D.new()
	var hit := CollisionShape3D.new()
	var shape := BoxShape3D.new()
	shape.size = size
	hit.shape = shape
	body.add_child(hit)
	body.position = at
	root.add_child(body)
	return body

func _make_guard() -> CharacterBody3D:
	var guard := Guard.new()
	guard.notice_radius = 65.0
	guard.attack_range = 0.0
	guard.position = Vector3(0,.04,0)
	root.add_child(guard)
	return guard

func _case(target: CharacterBody3D,at: Vector3,alerted: bool,visible_contact: bool,description: String) -> void:
	var guard := _make_guard()
	target.position = at
	if alerted:
		guard.receive_body_report(guard.global_position)
		# This test measures sight during the first inspection, before
		# a patrol intentionally turns toward a different direction.
		guard._reaction_goal = guard.global_position+Vector3.FORWARD*100.0
	await ticks(40)
	expect(guard.is_pursuing()==visible_contact,description)
	if not visible_contact:
		expect(guard._suspicion<0.01 and not guard._last_seen_player.is_finite(),"no cached sightings outside the sight window: "+description)
	guard.queue_free()
	await ticks(2)

func _run() -> void:
	block(Vector3(0,-.5,0),Vector3(150,1,150))
	var target := Target.new()
	var hit := CollisionShape3D.new()
	var capsule := CapsuleShape3D.new()
	capsule.radius = .30
	capsule.height = 1.8
	hit.position = Vector3.UP*.9
	hit.shape = capsule
	target.add_child(hit)
	target.add_to_group(&"player")
	root.add_child(target)
	await ticks(2)
	await _case(target,Vector3(14.0,0,-10.0),false,false,"lateral player outside the 45-degree guard-side cone")
	await _case(target,Vector3(4.0,0,-14.0),false,true,"player within the central forward arc remains detectable")
	await _case(target,Vector3(2.0,4.65,-13.0),false,true,"player one interior story above is detectable with an open view")
	await _case(target,Vector3(0,12.2,-24.0),false,false,"roofline target far above never enters sight")
	await _case(target,Vector3(0,5.7,0),false,false,"close horizontal exception doesn't include overhead targets")
	await _case(target,Vector3(0,12.0,-23.0),true,false,"heightened body search never removes the upward cap")
	var screening := block(Vector3(0,4,-6),Vector3(10,8,.27))
	await ticks(2)
	await _case(target,Vector3(1.0,4.0,-16.0),false,false,"modest target above is still hidden by real cover")
	screening.queue_free()
	if failures==0:
		print("CRACKSHOT GUARD VISION PASS: narrow lateral arc, modest rises visible, high targets ignored, real cover")
	quit(1 if failures else 0)
