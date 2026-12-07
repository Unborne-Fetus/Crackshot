extends SceneTree
const Guard = preload("res://scripts/enemy.gd")
var failures := 0

class Target extends CharacterBody3D:
	var active := true
	var is_crouched := false
	var health := 1000.0
	var hits := 0
	func take_damage(amount: float) -> void:
		hits += 1
		health -= amount

func _initialize() -> void:
	call_deferred("_run")

func _ticks(count: int) -> void:
	for _i in count:
		await physics_frame

func _block(at: Vector3,size: Vector3) -> StaticBody3D:
	var body := StaticBody3D.new()
	var collider := CollisionShape3D.new()
	var box := BoxShape3D.new()
	box.size = size
	collider.shape = box
	body.add_child(collider)
	body.position = at
	root.add_child(body)
	return body

func _expect(ok: bool,description: String) -> void:
	if not ok:
		failures += 1
		printerr("PURSUIT FAIL: ",description)

func _verify_fortress_search_memory() -> void:
	var guard := Guard.new()
	guard.exterior_creature = true
	guard.fortress_crowd = true
	guard._pursuing = true
	var sighting := Vector3(8.0, 0.0, -12.0)
	guard._remember_sighting(sighting)
	guard.age_hidden_pursuit(4.0)
	_expect(guard._pursuing and guard._last_seen_player==sighting, "ordinary fortress guard remembers its last sighting beyond 3.8 seconds")
	guard.age_hidden_pursuit(2.9)
	_expect(guard._pursuing and guard._last_seen_player==sighting, "ordinary fortress guard still searches just before seven seconds")
	guard.age_hidden_pursuit(0.2)
	_expect(not guard._pursuing and guard._last_seen_player==Vector3.INF, "ordinary fortress guard forgets the last sighting after seven seconds")
	guard.free()

func _run() -> void:
	_verify_fortress_search_memory()
	_block(Vector3(0,-0.5,-43),Vector3(180,1,185))
	var screen := _block(Vector3(0,2.5,-18),Vector3(100,5,0.52))
	var target := Target.new()
	var hitbox := CollisionShape3D.new()
	var capsule := CapsuleShape3D.new()
	capsule.radius = 0.34
	capsule.height = 1.82
	hitbox.shape = capsule
	hitbox.position.y = 0.91
	target.add_child(hitbox)
	target.add_to_group(&"player")
	target.position = Vector3(0,0.03,-39)
	root.add_child(target)
	var enemy := Guard.new()
	enemy.exterior_creature = true
	enemy.spawn_delay = 0.1
	enemy.attack_repeat_delay = 0.6
	enemy.position = Vector3(0,0.04,4)
	root.add_child(enemy)
	await _ticks(140)
	var walked := enemy.global_position.distance_to(enemy.spawn_pos)
	_expect(walked>1.6 and walked<Guard.GUARD_RADIUS+2.0,"undetected exterior Remnant roams")
	_expect(not enemy.is_pursuing() and target.hits==0,"solid facade prevents initial detection/fire")
	screen.position.y = 9.0
	await _ticks(2)
	var toward := enemy.global_position.direction_to(target.global_position)
	enemy.rotation.y = atan2(-toward.x,-toward.z)
	enemy._sight_scan = 0.0
	await _ticks(125)
	_expect(enemy.is_pursuing() and target.hits>0,"actual sight acquires and fires beyond 21m")
	var last_seen: Vector3 = enemy._last_seen_player
	screen.position.y = 2.5
	target.position = Vector3(29,0.03,-92)
	var from := enemy.global_position
	var before := target.hits
	await _ticks(100)
	_expect(enemy.is_pursuing() and enemy.global_position.z<from.z-2.0,"brief loss of sight keeps a search active")
	_expect(enemy._last_seen_player.is_equal_approx(last_seen) and absf(enemy.global_position.x)<8.0,"hidden movement never changes the last seen position or pursuit heading")
	_expect(target.hits==before,"chasing guard cannot fire through cover")
	screen.position.y = 9.0
	target.position = Vector3(0,0.03,-46.0)
	await _ticks(85)
	_expect(enemy.is_pursuing() and enemy._last_seen_player.distance_to(target.global_position)<0.2 and enemy._pursuit_memory>6.5,"real reacquisition refreshes the search timer")
	screen.position = Vector3(0,2.5,enemy.global_position.z-2.0)
	target.position = Vector3(29,0.03,-92)
	await _ticks(435)
	_expect(not enemy.is_pursuing() and enemy._last_seen_player==Vector3.INF and enemy.stealth_status()<=0.0,"after seven seconds without sight the guard gives up")
	target.health = 0.0
	await _ticks(3)
	_expect(not enemy.is_pursuing(),"avatar death ends pursuit")
	enemy.reset_enemy()
	_expect(enemy.global_position.is_equal_approx(enemy.spawn_pos),"reset restores original home")
	# The same actor must survive its original terrain chunk being recycled.
	var world = preload("res://scripts/open_world.gd").new()
	root.add_child(world)
	var place := Vector2(1090.0,2430.0)
	var cell: Vector2i = world._cell(place)
	world._ensure_chunk(cell)
	world._set_collision(cell,true)
	target.health = 1000.0
	target.position = world._world(place+Vector2(0,18),world._rendered_height(place+Vector2(0,18)))
	var spawned: Array[CharacterBody3D] = []
	var scout: CharacterBody3D = world._spawn_guard(world.chunks[cell],9200,0,place,world._origin(cell),spawned)
	if is_instance_valid(scout):
		scout.player = target
		scout._pursuing = true
		scout._remember_sighting(target.global_position)
		scout.take_damage(19.0)
		var hp: float = scout.health
		var prior := scout.global_position
		world._encounter_keys[cell] = [scout]
		world._forget_chunk(cell)
		await _ticks(2)
		_expect(is_instance_valid(scout) and scout.get_parent()==world and scout.is_pursuing() and scout.health==hp and scout.global_position.distance_to(prior)<0.25,"streaming preserves the same wounded pursuer and its world position")
		for i in 15:
			world._step_far_pursuit(true)
		_expect(scout._pursuit_memory<Guard.PURSUIT_MEMORY and scout.global_position.distance_to(prior)<0.25,"offscreen pursuit ages without following live player coordinates")
	else:
		_expect(false,"streaming fixture spawns a guard")
	world.queue_free()
	await process_frame
	if failures==0:
		print("CRACKSHOT PURSUIT PASS: roaming, real reacquisition, last-known search, fortress timeout and streaming")
	quit(0 if failures==0 else 1)
