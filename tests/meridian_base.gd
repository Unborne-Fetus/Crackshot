extends SceneTree

const BASE := preload("res://scripts/meridian_base.gd")
const PLAYER := preload("res://scripts/player.gd")
const GUARD := preload("res://scripts/enemy.gd")
var failures := 0

class RemnantProbe extends Node3D:
	var exterior_creature := true
	var enabled := true
	var damage := 0.0
	func aim_point() -> Vector3:
		return global_position+Vector3.UP*1.25
	func take_damage(value: float) -> void:
		damage += value

func _initialize() -> void:
	call_deferred(&"_run")

func expect(ok: bool, info: String) -> void:
	if not ok:
		failures += 1
		printerr("CRACKSHOT MERIDIAN FAIL: ",info)

func _ticks(n: int) -> void:
	for i in n:
		await physics_frame

func _box(at: Vector3,size: Vector3) -> StaticBody3D:
	var floor := StaticBody3D.new()
	floor.position = at
	var shape := CollisionShape3D.new()
	var block := BoxShape3D.new()
	block.size = size
	shape.shape = block
	floor.add_child(shape)
	root.add_child(floor)
	return floor

func _ray(base: Node3D,start: Vector3,end: Vector3) -> Dictionary:
	return base.get_world_3d().direct_space_state.intersect_ray(PhysicsRayQueryParameters3D.create(start,end,1))

func _run() -> void:
	var base := BASE.new()
	root.add_child(base)
	var clear := GUARD.new()
	clear.exterior_creature = true
	clear.position = Vector3(10,0.05,58)
	root.add_child(clear)
	clear.active = false
	var shielded := RemnantProbe.new()
	shielded.position = Vector3(0,0.05,65.5)
	root.add_child(shielded)
	var dummy := RemnantProbe.new()
	dummy.position = Vector3(-9,0.01,44)
	dummy.exterior_creature = false
	root.add_child(dummy)
	var distant := RemnantProbe.new()
	distant.position = Vector3(7,0.01,82)
	root.add_child(distant)
	_box(Vector3(0,-1,23),Vector3(180,2,180))
	var cover := _box(Vector3(0,3,62.5),Vector3(20,6,0.50))
	base.build(func(): return [clear,shielded,dummy,distant])
	await _ticks(3)
	expect(_ray(base,Vector3(0,11.09,-15.98),Vector3(0,11.09,-18.52)).size()>0, "window panes block the actual visible opening")
	var underneath := _ray(base,Vector3(0,5.25,1),Vector3(0,0.1,1))
	expect(underneath.is_empty(),"station underside is visibly and physically suspended")
	for z: float in [12.0,21.0,31.0,43.0,52.7,55.0]:
		var floor_hit := _ray(base,Vector3(0,9.5,z),Vector3(0,-1.0,z))
		var expected := clampf((54.0-z)/38.0,0,1)*9.0
		expect(not floor_hit.is_empty() and absf(floor_hit["position"].y-expected)<0.2,"walkable ramp matches terrain at z %.1f" % z)
	for action: StringName in [&"move_forward",&"move_back",&"move_left",&"move_right",&"sprint",&"crouch",&"dash",&"jump"]:
		if not InputMap.has_action(action):
			InputMap.add_action(action)
	var player := PLAYER.new()
	player.position = BASE.SPAWN_OFFSET
	root.add_child(player)
	await _ticks(8)
	Input.action_press(&"move_back")
	await _ticks(360)
	Input.action_release(&"move_back")
	expect(player.position.z>54.0 and absf(player.position.y)<0.20, "a real player can walk from spawn to the ground without teleporting")
	await _ticks(72)
	expect(is_equal_approx(clear.health,clear.max_health),"paused defense produces no pulse")
	base.set_defense_active(true)
	await _ticks(96)
	expect(clear.health<clear.max_health,"ramp defense damages a clear exterior Remnant")
	expect(is_zero_approx(shielded.damage),"solid cover blocks both defenders")
	expect(is_zero_approx(dummy.damage) and is_zero_approx(distant.damage),"training targets and non-ramp targets ignored")
	cover.queue_free()
	await _ticks(6)
	clear.enabled = false
	await _ticks(135)
	expect(shielded.damage > 0,"removing cover allows a newly clear enemy to be hit")
	base.set_defense_active(false)
	var d := shielded.damage
	await _ticks(75)
	expect(shielded.damage == d,"stopping defense suspends further damage")
	if failures == 0:
		print("CRACKSHOT MERIDIAN PASS: suspended platform, solid window, real ramp walk, filtered and blocked defense")
	quit(0 if failures==0 else 1)
