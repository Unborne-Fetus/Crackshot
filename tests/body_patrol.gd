extends SceneTree
const Guard = preload("res://scripts/enemy.gd")
const Awareness = preload("res://scripts/combat_awareness.gd")
var failures := 0

class Actor extends CharacterBody3D:
	var active := true
	var is_crouched := false
	var is_sprinting := false
	var is_sliding := false
	var health := 100.0
	var _finisher_locked := false
	func take_damage(amount: float) -> void:
		health -= amount

func _initialize() -> void:
	call_deferred("_run")

func ticks(n: int) -> void:
	for _i in n:
		await physics_frame

func expect(ok: bool,label: String) -> void:
	if not ok:
		failures += 1
		printerr("BODY PATROL FAIL: ",label)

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

func guard(at: Vector3,notice: float=0.0,squad: StringName=&"training") -> CharacterBody3D:
	var unit := Guard.new()
	unit.notice_radius = notice
	unit.position = at
	unit.set_meta(&"awareness_squad",squad)
	root.add_child(unit)
	return unit

func _run() -> void:
	block(Vector3(0,-0.50,0),Vector3(450,1,450))
	var actor := Actor.new()
	actor.position = Vector3(0,0,19)
	var hit := CollisionShape3D.new()
	var capsule := CapsuleShape3D.new()
	capsule.radius = .3
	capsule.height = 1.8
	hit.position.y = .9
	hit.shape = capsule
	actor.add_child(hit)
	actor.add_to_group(&"player")
	root.add_child(actor)
	# Stealth takedowns no longer leave a permanent body. Supply one
	# registered evidence marker to test the retained patrol system without
	# introducing a shot/noise event or a blocking collision.
	var corpse := Node3D.new()
	corpse.position = Vector3(0,.03,-7)
	corpse.set_meta(&"awareness_squad",&"training")
	root.add_child(corpse)
	var witness := guard(Vector3(0,.04,0),16.0)
	var backup := guard(Vector3(-6,.04,1))
	backup.rotation.y = PI # Cannot be the first visual witness.
	var relay_edge := guard(Vector3(-94,.04,5))
	var other := guard(Vector3(0,.04,3),0.0,&"outside")
	var wall := block(Vector3(0,2,-3.5),Vector3(22,4,.3))
	var conceal := block(Vector3(0,2,11),Vector3(32,4,.25))
	await ticks(3)
	Awareness.register_body(corpse)
	await ticks(95)
	expect(not corpse.get_meta(&"body_reported",false) and not backup.has_combat_reaction(),"walls prevent body discovery")
	wall.queue_free()
	await ticks(50)
	expect(corpse.get_meta(&"body_reported",false) and backup._reaction==Guard.Reaction.BODY,"a witness and nearby squad allies go to the corpse")
	expect(not relay_edge.has_combat_reaction() and not other.has_combat_reaction(),"report has no cascading, beyond-radius, or cross-team hearing")
	expect(not witness.is_pursuing() and not backup.knows_player_whereabouts(),"body location doesn't imply the live player's location through cover")
	await ticks(140)
	expect(witness._body_search_step>0 and backup._body_search_step>0,"both witnesses sweep actual waypoints after reaching the body")
	var scan: Vector3 = backup._reaction_goal
	actor.position.x = 9.0
	await ticks(5)
	expect(not backup.is_pursuing() and backup._reaction_goal.distance_to(corpse.global_position)<=Guard.BODY_SEARCH_RADIUS+.05 and scan.distance_to(corpse.global_position)<=Guard.BODY_SEARCH_RADIUS+.05,"search stays centered on evidence when the hidden player moves")
	# A newly body-alerted guard sees beyond normal range but only with unobstructed sight.
	var alerted := guard(Vector3(0,0,50),16.0,&"heightened")
	var baseline := guard(Vector3(0,0,12),16.0,&"baseline")
	baseline.rotation.y = PI
	var far_conceal := block(Vector3(0,2,40),Vector3(12,4,.22))
	actor.position = Vector3(0,0,31)
	await ticks(4)
	alerted.receive_body_report(Vector3(0,0,48.8))
	await ticks(25)
	expect(not alerted.is_pursuing(),"heightened vision still cannot see through real cover")
	far_conceal.queue_free()
	await ticks(60)
	expect(alerted.is_pursuing() and not baseline.is_pursuing(),"heightened vision can confirm an exposed target beyond normal notice range")
	actor.position = Vector3(120,0,120)
	conceal.queue_free()
	await ticks(590)
	expect(not backup.has_combat_reaction(),"the alert has a hard expiry despite the persistent corpse")
	# Ordinary movement never causes a backstep; only a visible committed finisher.
	actor.position = Vector3(150,0,0)
	var victim := guard(Vector3(150,.04,-1))
	var open_guard := guard(Vector3(155,.04,0))
	var covered_guard := guard(Vector3(145,.04,0))
	var far_guard := guard(Vector3(162,.04,0))
	var outsider := guard(Vector3(150,.04,7),0.0,&"outside")
	var screen := block(Vector3(147.5,2,0),Vector3(.3,4,5))
	await ticks(8)
	expect(open_guard._finisher_retreat==0.0 and covered_guard._finisher_retreat==0.0,"walking up alone does not scatter guards")
	actor._finisher_locked = true
	victim.begin_finisher(actor.global_position)
	Awareness.report_finisher(actor,victim,1.5)
	expect(open_guard._finisher_retreat>0.0 and victim._finisher_retreat==0.0,"a visible nearby guard backs away but the grabbed actor does not")
	expect(covered_guard._finisher_retreat==0.0 and far_guard._finisher_retreat==0.0 and outsider._finisher_retreat==0.0,"cover, distance, and squad membership restrict the local effect")
	var initial: float = open_guard.global_position.x
	await ticks(28)
	expect(open_guard.global_position.x>initial+1.1 and not open_guard.is_pursuing(),"visible guard actually moves away without receiving a pursuit lock")
	actor._finisher_locked = false
	await ticks(2)
	expect(open_guard._finisher_retreat==0.0,"canceling the finisher cleanly ends the retreat")
	if failures==0:
		print("CRACKSHOT BODY PATROL PASS: obstruction-aware body sweep, heightened vision, finite local finisher retreat")
	quit(1 if failures else 0)
