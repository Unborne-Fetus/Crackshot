extends SceneTree

const Guard = preload("res://scripts/enemy.gd")
var failures := 0

class TestPlayer extends CharacterBody3D:
	var active := true
	var is_crouched := false
	var hits := 0
	func take_damage(_amount: float) -> void:
		hits += 1

func _initialize() -> void:
	call_deferred("_run")

func _expect(ok: bool, thing: String) -> void:
	if not ok:
		failures += 1
		printerr("CRACKSHOT CROWD FAIL: ",thing)

func _wait(ticks: int) -> void:
	for i in ticks:
		await physics_frame

func _solid(at: Vector3, volume: Vector3) -> StaticBody3D:
	var body := StaticBody3D.new()
	var box := BoxShape3D.new()
	box.size = volume
	var collider := CollisionShape3D.new()
	collider.shape = box
	body.add_child(collider)
	body.position = at
	root.add_child(body)
	return body

func _guard(at: Vector3, lean: bool) -> CharacterBody3D:
	var body := Guard.new()
	body.exterior_creature = true
	body.fortress_crowd = lean
	body.remnant_archetype = 1
	body.spawn_delay = 0.10
	body.position = at
	root.add_child(body)
	return body

func _run() -> void:
	_solid(Vector3(0,-0.5,0),Vector3(60,1,40))
	var cover := _solid(Vector3(0,1.6,-2),Vector3(12,3.4,0.3))
	var player := TestPlayer.new()
	var capsule := CapsuleShape3D.new()
	capsule.radius = 0.34
	capsule.height = 1.82
	var shape := CollisionShape3D.new()
	shape.shape = capsule
	shape.position.y = 0.91
	player.add_child(shape)
	player.position = Vector3(0,0.035,-7)
	player.add_to_group(&"player")
	root.add_child(player)

	var full := _guard(Vector3(22,0.035,8),false)
	full.active = false
	var scout := _guard(Vector3(0,0.035,1),true)
	var wing := _guard(Vector3(1.05,0.035,1),true)
	var full_draws := full.find_children("*","MeshInstance3D",true,false).size()
	var lean_draws := scout.find_children("*","MeshInstance3D",true,false).size()
	_expect(lean_draws<=15 and lean_draws*2<full_draws,"less than half the ordinary Remnant meshes (%d/%d)" % [lean_draws,full_draws])
	_expect(scout.get("_arm_collisions").size()==2 and is_instance_valid(scout.get("_head_collision")),"head and both posed arm hitboxes remain")
	_expect(scout.get("_crowd_probe").shape is SphereShape3D,"local separation probe installed")
	await _wait(110)
	_expect(player.hits==0,"solid cover blocks the crowd rig's pulse")
	_expect(scout.position.distance_to(wing.position)>1.5,"nearby guards separate without a global scan")
	cover.position.y = 10
	await _wait(150)
	_expect(player.hits>0,"unobstructed compact Remnants still fire and hit")
	scout.active = false
	_expect(not scout.is_physics_processing(),"inactive crowd guard stops its physics callback")
	scout.take_damage(500)
	_expect(not scout.enabled and scout.is_physics_processing(),"inactive guard still receives and animates a fatal long-range shot")
	await _wait(68)
	_expect(not scout.visible and not scout.is_physics_processing(),"finished death stops hidden rig physics")
	scout.reset_enemy()
	scout.active = true
	await _wait(4)
	scout.begin_finisher(player.global_position)
	scout.take_damage(500)
	scout.pose_finisher(1.0,0.5,0.6)
	scout.end_finisher()
	await _wait(2)
	_expect(not scout.visible and not scout.is_physics_processing(),"articulated finisher cleans up compact rig")
	if failures==0:
		print("CRACKSHOT CROWD PASS: %d vs %d meshes, local separation, real LOS/hits/finishers, sleeping bodies" % [lean_draws,full_draws])
	quit(int(failures>0))
