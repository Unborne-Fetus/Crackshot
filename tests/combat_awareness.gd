extends SceneTree
const Guard = preload("res://scripts/enemy.gd")
const Awareness = preload("res://scripts/combat_awareness.gd")
const Guns = preload("res://scripts/arsenal.gd")
var failures := 0
var reports: Array[Vector3] = []

class Target extends CharacterBody3D:
	var active := true
	var health := 1000.0
	var is_crouched := false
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
		printerr("AWARENESS FAIL: ",label)

func guard(at: Vector3,range_limit: float=0.0) -> CharacterBody3D:
	var unit := Guard.new()
	unit.position = at
	unit.notice_radius = range_limit
	root.add_child(unit)
	unit.player_spotted.connect(func(_unit: CharacterBody3D,point: Vector3): reports.append(point))
	return unit

func _run() -> void:
	var floor := StaticBody3D.new()
	floor.position.y = -0.5
	var fixture := CollisionShape3D.new()
	var slab := BoxShape3D.new()
	slab.size = Vector3(500,1,250)
	fixture.shape = slab
	floor.add_child(fixture)
	root.add_child(floor)
	var target := Target.new()
	target.position = Vector3(100,0.02,-18)
	var hitbox := CollisionShape3D.new()
	var capsule := CapsuleShape3D.new()
	capsule.radius = 0.30
	capsule.height = 1.8
	hitbox.shape = capsule
	hitbox.position.y = 0.9
	target.add_child(hitbox)
	target.add_to_group(&"player")
	root.add_child(target)
	var view := Camera3D.new()
	target.add_child(view)
	var guns := Guns.new()
	root.add_child(guns)
	guns.setup(target,view)
	guns.active = false
	var hurt := guard(Vector3(0,0.04,0))
	var ally := guard(Vector3(0,0.04,7))
	var outside := guard(Vector3(0,0.04,26))
	var receiver := guard(Vector3(-40,0.04,0))
	await ticks(3)
	var shot := Vector3(108,0.8,0)
	guns._damage_ray(shot,Vector3.LEFT,120.0,14.0,1,Color.WHITE)
	receiver.receive_sighting(Vector3(-26,0,0))
	receiver.scatter_from(Vector3(-39,0,0))
	await ticks(85)
	expect(hurt.health<hurt.max_health and hurt.global_position.x>3.0 and not hurt.is_pursuing() and not hurt.knows_player_whereabouts(),"a real rifle hit provokes bounded investigation, not pursuit")
	expect(ally.global_position.z>11.0 and not ally.is_pursuing(),"unaware ally physically scatters after a real shot")
	expect(not outside.has_combat_reaction(),"distant ally doesn't scatter")
	expect(receiver.global_position.x>-34.0 and receiver.knows_player_whereabouts() and reports.is_empty(),"shared location outranks scatter and isn't rebroadcast")
	hurt.register_projectile_hit(Vector3(800,2,0))
	await ticks(262)
	expect(hurt.global_position.x<25.0 and not hurt.has_combat_reaction(),"repeated hits don't refresh active bounded investigation")
	await ticks(170)
	expect(not receiver.knows_player_whereabouts(),"shared location expires")
	var still := guard(Vector3(-3.0,0.04,3.0))
	var killed := guard(Vector3(-3.0,0.04,0.0))
	await ticks(2)
	guns._damage_ray(Vector3(-12.0,0.8,0),Vector3.RIGHT,11.0,1000.0,1,Color.WHITE)
	expect(not killed.enabled and not killed.has_combat_reaction() and still.has_combat_reaction(),"a lethal hit still scatters an unaware ally")
	still.queue_free()
	killed.queue_free()
	var near_signal := guard(Vector3(100,0.04,91.2))
	var far_signal := guard(Vector3(100,0.04,-91.7))
	var team_other := guard(Vector3(105,0.04,20))
	team_other.set_meta(&"awareness_squad",&"other_room")
	var witness := guard(Vector3(100,0.04,0),60.0)
	await ticks(20)
	expect(near_signal.knows_player_whereabouts() and not near_signal.is_pursuing(),"confirmed contact alerts ally just inside 300 ft")
	expect(not far_signal.knows_player_whereabouts() and not team_other.knows_player_whereabouts(),"call doesn't reach beyond 300 ft or a different squad")
	expect(reports.size()==1 and reports[0].distance_to(target.global_position)<0.2 and witness.is_pursuing(),"direct sight broadcasts once, received sightings don't relay")
	var old_goal: Vector3 = near_signal._reaction_goal
	target.position.x += 22.0
	await ticks(12)
	expect(near_signal._reaction_goal.is_equal_approx(old_goal),"shared report doesn't follow a hidden player's movement")
	witness.scatter_from(Vector3(100,0,1))
	expect(witness.is_pursuing() and not witness.has_combat_reaction(),"known pursuit isn't interrupted by scatter")
	expect(is_equal_approx(Awareness.SIGNAL_RADIUS/0.3048,300.0),"alert radius is exactly 300 feet")
	if failures==0:
		print("CRACKSHOT AWARENESS PASS: actual shots, bounded search, scattering, and exact 300-foot sighting")
	quit(0 if failures==0 else 1)
