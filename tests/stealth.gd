extends SceneTree

const Guard = preload("res://scripts/enemy.gd")
const Awareness = preload("res://scripts/combat_awareness.gd")
var failures := 0
var callouts := 0

class Actor extends CharacterBody3D:
	var active := true
	var is_crouched := false
	var is_sprinting := false
	var is_sliding := false
	var health := 100.0
	var hitbox: CollisionShape3D
	func posture(low: bool) -> void:
		is_crouched = low
		var shape := CapsuleShape3D.new()
		shape.radius = 0.34
		shape.height = 1.08 if low else 1.82
		hitbox.shape = shape
		hitbox.position.y = shape.height*0.5
	func take_damage(amount: float) -> void:
		health -= amount

func _initialize() -> void:
	call_deferred("_run")

func ticks(n: int) -> void:
	for i in n:
		await physics_frame

func expect(ok: bool,label: String) -> void:
	if not ok:
		failures += 1
		printerr("STEALTH FAIL: ",label)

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

func _run() -> void:
	block(Vector3(0,-0.5,0),Vector3(100,1,100))
	var panel := block(Vector3(0,0.61,-2),Vector3(6,1.22,0.36))
	var actor := Actor.new()
	actor.hitbox = CollisionShape3D.new()
	actor.add_child(actor.hitbox)
	actor.posture(false)
	actor.position = Vector3(0,0.03,-6)
	actor.add_to_group(&"player")
	root.add_child(actor)
	var witness := Guard.new()
	var ally := Guard.new()
	ally.position = Vector3(27,0.04,0)
	ally.notice_radius = 0.0
	root.add_child(witness)
	root.add_child(ally)
	witness.player_spotted.connect(func(_witness: CharacterBody3D,_at: Vector3): callouts+=1)
	await ticks(9)
	expect(witness.stealth_status()>0.12 and witness.stealth_status()<1.0 and callouts==0 and actor.health==100.0,"standing peek above real cover builds suspicion without an instant report or damage")
	actor.posture(true)
	await ticks(65)
	expect(witness.stealth_status()==0.0 and not witness.is_pursuing(),"crouched capsule fits behind low cover and suspicion clears")
	panel.position.x = 30.0
	await ticks(9)
	var crouched := witness.stealth_status()
	expect(crouched>0.12,"exposed crouch receives normal recognition")
	witness.clear_pursuit()
	actor.posture(false)
	actor.position = Vector3(0,0.03,7)
	await ticks(28)
	expect(witness.stealth_status()==0.0 and callouts==0,"player behind the guard does not build visual suspicion")
	Awareness.report_footstep(actor,&"crouch",&"training")
	expect(not witness.has_combat_reaction(),"crouch at this distance uses the same short hearing reach as walking")
	Awareness.report_footstep(actor,&"walk",&"training")
	expect(not witness.has_combat_reaction(),"walk is not audible at sprint hearing distance")
	Awareness.report_footstep(actor,&"sprint",&"training")
	expect(witness.stealth_status()==-1.0 and not witness.knows_player_whereabouts() and callouts==0,"sprint noise causes a bounded search, not a visual alert")
	var heard_at: Vector3 = witness._reaction_goal
	actor.position.z = 18.0
	await ticks(8)
	expect(witness._reaction_goal.is_equal_approx(heard_at) and not ally.has_combat_reaction(),"noise gives one sampled position and does not alert allies")
	witness.reset_enemy()
	actor.position = Vector3(0,0.03,-6)
	actor.is_sprinting = true
	await ticks(21)
	expect(witness.is_pursuing() and witness.stealth_status()==2.0 and callouts==1 and ally.knows_player_whereabouts(),"sustained direct sight confirms and alerts a nearby ally")
	actor.health = 0.0
	await ticks(2)
	expect(witness.stealth_status()==0.0,"player death clears detection")
	if failures==0:
		print("CRACKSHOT STEALTH PASS: physical cover and ordinary combat awareness without crouch concealment")
	quit(0 if failures==0 else 1)
