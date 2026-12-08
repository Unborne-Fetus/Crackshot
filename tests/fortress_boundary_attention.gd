extends SceneTree
const Guard := preload("res://scripts/enemy.gd")
const Awareness := preload("res://scripts/combat_awareness.gd")
var mismatches := 0

class Target extends CharacterBody3D:
	var active := true
	var health := 1000.0
	var hits := 0
	func take_damage(damage: float) -> void:
		hits+=1
		health-=damage

func _initialize() -> void:
	call_deferred("_run")

func _run() -> void:
	var floor := StaticBody3D.new()
	var floor_shape := CollisionShape3D.new()
	var box := BoxShape3D.new()
	box.size=Vector3(230,1,250)
	floor_shape.shape=box
	floor.position.y=-.50
	floor.add_child(floor_shape)
	root.add_child(floor)
	var target := Target.new()
	var hitbox := CollisionShape3D.new()
	var capsule := CapsuleShape3D.new()
	capsule.radius=.34
	capsule.height=1.82
	hitbox.shape=capsule
	hitbox.position.y=.91
	target.add_child(hitbox)
	target.add_to_group(&"player")
	target.position=Vector3(0,.03,-30)
	root.add_child(target)
	var guard := Guard.new()
	guard.exterior_creature=true
	guard.fortress_crowd=true
	guard.active=true
	guard.position.y=.05
	root.add_child(guard)
	for i in 155:
		await physics_frame
		if guard.is_pursuing(): break
	_check(guard.is_pursuing(),"ordinary fortress guard sees real target within its normal envelope")
	# Strictly between the former 46 m acquisition and new 56 m
	# retention ranges. The guard was in motion, so use its actual pose.
	var outward := Vector3(0,0,-1)
	target.position=guard.global_position+outward*51.0
	target.position.y=.03
	var pursuit_midpoint := target.position
	var hits:=target.hits
	for i in 26:
		await physics_frame
	_check(guard.is_pursuing() and guard._last_seen_player.distance_to(pursuit_midpoint)<.2,
		"already-confirmed guard retains clear contact beyond initial range")
	_check(target.hits==hits,"expanded retention does not expand firing range")

	# No fresh confirmation is granted at that same distance. Disable
	# guard movement while independent geometry and vision still tick.
	var fresh := Guard.new()
	fresh.exterior_creature=true
	fresh.fortress_crowd=true
	fresh.active=true
	fresh.position=Vector3(15,.04,15)
	root.add_child(fresh)
	fresh.set_physics_process(false)
	target.position=fresh.global_position+outward*51.0
	target.position.y=.03
	fresh.player=target
	for i in 150:
		fresh.velocity=Vector3.ZERO
		fresh.global_position=Vector3(15,.04,15)
		fresh.set_physics_process(false)
		fresh._physics_process(1.0/60.0)
		await physics_frame
	_check(not fresh.is_pursuing(),"initial contact still needs original range")
	fresh.free()

	# Give the original guard a recent in-bounds sighting before leaving.
	target.position=guard.global_position+outward*21.0
	target.position.y=.03
	for i in 26: await physics_frame
	var former: Vector3=guard._last_seen_player
	target.position=Vector3(0,.03,-83)
	hits=target.hits
	for i in 4:
		await physics_frame
	var attention:=guard._reaction_remaining
	print("FORTRESS BOUNDARY ATTENTION: old sight=",former," local search seconds=",attention," target hits=",target.hits-hits)
	_check(not guard.is_pursuing() and not (target.get_meta(Awareness.PUSH_META,{}) as Dictionary).has(guard.get_instance_id()),
		"crossing the leash releases the slot and stops active pursuit")
	_check(attention>3.5 and guard._reaction_report==former and guard._reaction_goal.distance_to(target.position)>22.,
		"brief crossing preserves a local search anchored on the last observation")
	for i in 450:
		await physics_frame
	_check(not guard.is_pursuing() and not guard.has_combat_reaction() and target.hits==hits,
		"no indefinite search or damage beyond unchanged fortress bounds")
	if mismatches==0: print("CRACKSHOT FORTRESS BOUNDARY ATTENTION PASS")
	quit(mini(1,mismatches))

func _check(ok: bool,what:String)->void:
	if not ok:
		mismatches+=1
		printerr("FORTRESS BOUNDARY ATTENTION FAIL: ",what)
