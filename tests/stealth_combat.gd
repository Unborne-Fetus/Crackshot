extends SceneTree

const Guard = preload("res://scripts/enemy.gd")
const Guns = preload("res://scripts/arsenal.gd")
const Awareness = preload("res://scripts/combat_awareness.gd")
var failures := 0

class Actor extends CharacterBody3D:
	var active := true
	var is_crouched := false
	var is_sprinting := false
	var health := 100.0

func _initialize() -> void:
	call_deferred("_run")

func ticks(n: int) -> void:
	for _i in n:
		await physics_frame

func expect(ok: bool,label: String) -> void:
	if not ok:
		failures += 1
		printerr("STEALTH COMBAT FAIL: ",label)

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

func guard(at: Vector3,squad: StringName = &"training") -> CharacterBody3D:
	var unit := Guard.new()
	unit.notice_radius = 0.0 # Isolate alerts from seeing the shooter.
	unit.position = at
	unit.set_meta(&"awareness_squad",squad)
	root.add_child(unit)
	unit.active = true
	return unit

func _near_firearm_cases(actor: Actor, guns: Node3D, view: Camera3D) -> void:
	var original_location := actor.global_position
	var collision := CollisionShape3D.new()
	var capsule := CapsuleShape3D.new()
	capsule.radius = .30
	capsule.height = 1.76
	collision.shape = capsule
	collision.position.y = .88
	actor.add_child(collision)
	var trace_origin := Vector3(50,0.04,-40)
	actor.global_position = trace_origin
	guns.awareness_squad = func() -> StringName: return &"close_test"
	var cover: StaticBody3D
	for mode in [&"visible",&"covered",&"suppressed",&"impact"]:
		guns.reset_arsenal()
		guns.select_weapon(2 if mode==&"suppressed" else 1)
		await ticks(40)
		var close_guard := guard(trace_origin+Vector3(0,0,6),&"close_test")
		close_guard.notice_radius=42.0
		close_guard.active = false
		if mode==&"covered":
			cover = block(trace_origin+Vector3(0,1.5,3),Vector3(10,3,0.25))
		await ticks(2)
		close_guard.active = true
		if mode==&"impact":
			Awareness.report_gunshot(actor,view.global_position,25.0,&"close_test")
			expect(close_guard._reaction==Guard.Reaction.GUNSHOT,"impacts still create a noise investigation")
		else:
			expect(guns.fire_weapon(),"nearby test weapon really fires: %s"%mode)
		expect(not close_guard.is_pursuing(),"sound alone never publishes a sighting: %s"%mode)
		await ticks(8)
		if mode==&"visible":
			expect(close_guard.is_pursuing(),"nearby visible loud fire quickly confirms the shooter instead of lingering in investigation")
		elif mode==&"covered":
			expect(close_guard._reaction==Guard.Reaction.GUNSHOT and not close_guard.is_pursuing()
				and not close_guard.knows_player_whereabouts(),"solid cover leaves close noise as investigation only")
		else:
			expect(not close_guard.is_pursuing() and is_zero_approx(close_guard._close_gunfire_attention),
				"suppressed shots and explosions do not accelerate visual detection: %s"%mode)
		close_guard.free()
		if is_instance_valid(cover):
			cover.free()
	guns.awareness_squad = Callable()
	guns.reset_arsenal()
	actor.global_position = original_location
	collision.free()

func _motorcycle_noise_cases(actor: Actor) -> void:
	var collider := CollisionShape3D.new()
	var capsule := CapsuleShape3D.new()
	capsule.radius = .30
	capsule.height = 1.76
	collider.shape = capsule
	collider.position.y = .88
	actor.add_child(collider)
	var origin := actor.global_position
	var near := guard(origin+Vector3(8,0,0),&"motor_test")
	var muffled := guard(origin+Vector3(19,0,0),&"motor_test")
	var other_squad := guard(origin+Vector3(-5,0,0),&"other")
	var distant := guard(origin+Vector3(-40,0,0),&"motor_test")
	var wall := block(origin+Vector3(13,1.75,0),Vector3(.35,3.5,5))
	await ticks(2)
	Awareness.report_motorcycle(actor,0.0,false,&"motor_test")
	expect(near._reaction==Guard.Reaction.HEARD and not near.is_pursuing(),"idling motorcycle gives away noise, not sight")
	expect(not muffled.has_combat_reaction() and not distant.has_combat_reaction() and not other_squad.has_combat_reaction(),
		"cover muffles distant idle noise, and the cue is range- and squad-limited")
	var fixed_target: Vector3 = near._reaction_goal
	actor.global_position += Vector3(0,0,3)
	expect(near._reaction_goal.is_equal_approx(fixed_target),"engine investigation remembers a location, not the moving rider")
	await ticks(2) # Sync the real body collider after relocating the test rider.
	Awareness.report_motorcycle(actor,50.0,true,&"motor_test")
	expect(distant._reaction==Guard.Reaction.HEARD and not distant.is_pursuing(),"a fast boosted rider carries farther without revealing line of sight")
	actor.global_position = origin
	for node in [near,muffled,other_squad,distant,wall,collider]:
		node.free()
	await ticks(1)

func _run() -> void:
	block(Vector3(0,-0.5,0),Vector3(300,1,300))
	var actor := Actor.new()
	actor.position = Vector3(0,0,8)
	actor.add_to_group(&"player")
	root.add_child(actor)
	var view := Camera3D.new()
	view.position = Vector3(0,0.93,0)
	actor.add_child(view)
	var guns := Guns.new()
	root.add_child(guns)
	guns.setup(actor,view)
	await _motorcycle_noise_cases(actor)
	var hearing := guard(Vector3(33,0.04,8))
	var other_team := guard(Vector3(18,0.04,8),&"other")
	await ticks(5)
	for slot: int in [0,1,3]:
		guns.reset_arsenal()
		guns.select_weapon(slot)
		await ticks(40)
		var shot := view.global_position
		expect(guns.fire_weapon(),"loud weapon can discharge into empty space")
		expect(hearing._reaction==Guard.Reaction.GUNSHOT and hearing._reaction_goal.distance_to(Vector3(shot.x,hearing.global_position.y,shot.z))<0.06 and not hearing.is_pursuing(),"loud missed shot investigates the muzzle position, slot %d"%slot)
		expect(not other_team.has_combat_reaction(),"loud gunfire does not cross factions/rooms")
		hearing.clear_pursuit()
	guns.reset_arsenal()
	guns.select_weapon(2)
	await ticks(40)
	expect(guns.fire_weapon() and not hearing.has_combat_reaction(),"suppressed pistol misses silently")
	var barrel := view.find_child("OctagonalBarrel",true,false) as MeshInstance3D
	expect(view.find_child("ColtNavyExterior",true,false)!=null and barrel!=null
		and barrel.is_visible_in_tree(),"quiet handgun role displays the fitted Colt Navy barrel")
	await _near_firearm_cases(actor,guns,view)
	var wall := block(Vector3(4,1.55,0),Vector3(0.32,3.1,3.0))
	var target := guard(Vector3(0,0.04,0))
	target.health = 65.0
	var witness := guard(Vector3(9,0.04,0))
	witness.rotation.y = -PI*0.5 # Look away first, then turn into the occluder.
	var backup := guard(Vector3(9,0.04,74.0))
	await ticks(5)
	guns.reset_arsenal()
	guns.select_weapon(2)
	await ticks(40)
	var source: Vector3 = view.global_position
	expect(guns.fire_weapon() and target.enabled and target.health<65.0,"real pistol body shot wounds a surviving target")
	expect(target._reaction==Guard.Reaction.INVESTIGATE and absf(target._reaction_goal.z-source.z)<0.1 and not target.is_pursuing(),"the wounded target alone investigates the firing position")
	expect(not witness.has_combat_reaction() and not hearing.has_combat_reaction(),"the wound sends no automatic alert to nearby guards")
	target.health = 8.0
	await ticks(18)
	expect(guns.fire_weapon() and not target.enabled,"next pistol body shot quietly downs target")
	expect(not witness.has_combat_reaction() and not hearing.has_combat_reaction(),"quiet kill never panics or informs nearby guards by event")
	await ticks(90)
	expect(target.is_in_group(Awareness.BODY_GROUP) and target.visible and target.collision.disabled and not target.can_lock(),"quiet body remains visible and noncolliding")
	expect(not witness.has_combat_reaction() and not backup.has_combat_reaction(),"a body behind a guard doesn't alert anyone")
	witness.rotation.y = PI*0.5
	await ticks(42)
	expect(not target.get_meta(&"body_reported",false) and not backup.has_combat_reaction(),"solid wall prevents body discovery")
	wall.position.y = 10.0
	await ticks(42)
	expect(target.get_meta(&"body_reported",false) and witness._reaction==Guard.Reaction.BODY and backup._reaction==Guard.Reaction.BODY,"only visual discovery alerts nearby guards to investigate")
	expect(not witness.is_pursuing() and not witness.knows_player_whereabouts() and not backup.is_pursuing(),"body alert contains no player location")
	await ticks(1470)
	expect(not witness.has_combat_reaction() and not backup.has_combat_reaction(),"the same corpse doesn't endlessly retrigger a search")
	target.reset_enemy()
	expect(not target.is_in_group(Awareness.BODY_GROUP) and target.enabled,"range reset clears body evidence")
	# Real thrown and rolled grenades outside damage range still make nearby
	# guards investigate the impact, not reveal the player's position.
	actor.global_position = Vector3(80,0,30)
	view.rotation = Vector3.ZERO
	var blast_near := guard(Vector3(90,0.04,20),&"blast_test")
	var blast_other := guard(Vector3(74,0.04,20),&"other")
	var blast_far := guard(Vector3(120,0.04,20),&"blast_test")
	var blast_inactive := guard(Vector3(92,0.04,20),&"blast_test")
	blast_inactive.active = false
	var impacts: Array[Vector3] = []
	guns.grenade_detonated.connect(func(pos: Vector3): impacts.append(pos))
	var scope: Array[StringName] = [&"blast_test"]
	guns.awareness_squad = func() -> StringName: return scope[0]
	await ticks(5)
	for rolled in [false,true]:
		guns.reset_arsenal()
		blast_near.reset_enemy()
		blast_other.reset_enemy()
		impacts.clear()
		scope[0] = &"blast_test"
		expect(guns.roll_grenade() if rolled else guns.throw_grenade(),"grenade launches (rolled=%s)"%rolled)
		expect(not blast_near.has_combat_reaction(),"grenade launch stays quiet until detonation")
		scope[0] = &"other" # Crossing a zone boundary must not retarget a grenade in flight.
		await ticks(90)
		expect(impacts.size()==1,"actual grenade detonates once (rolled=%s)"%rolled)
		if not impacts.is_empty():
			var blast := Vector2(impacts[0].x,impacts[0].z)
			var goal := Vector2(blast_near._reaction_goal.x,blast_near._reaction_goal.z)
			expect(blast_near.health==blast_near.max_health and blast_near._reaction==Guard.Reaction.GUNSHOT and blast.distance_to(goal)<0.08,"missed grenade is heard at impact without damage (rolled=%s)"%rolled)
		expect(not blast_near.knows_player_whereabouts() and not blast_near.is_pursuing(),"blast investigation never reveals player position")
		expect(not blast_other.has_combat_reaction() and not blast_far.has_combat_reaction() and not blast_inactive.has_combat_reaction(),"blast noise remains local to active guards in scope")
	if failures==0:
		print("CRACKSHOT STEALTH COMBAT PASS: nearby loud recognition, sound-only cover, suppressed hits, guarded body discovery and local grenade hearing")
	quit(0 if failures==0 else 1)
