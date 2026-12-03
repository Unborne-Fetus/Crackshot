extends SceneTree

const Game = preload("res://scripts/main.gd")
const World = preload("res://scripts/open_world.gd")
const Guns = preload("res://scripts/arsenal.gd")
var failures := 0

class Dummy extends StaticBody3D:
	var damage := 0.0
	func take_damage(amount: float) -> void:
		damage += amount

func _initialize() -> void:
	call_deferred("_run")

func expect(ok: bool,note: String) -> void:
	if not ok:
		failures += 1
		printerr("RANGE TUNING FAIL: ",note)

func target(at: Vector3) -> Dummy:
	var node := Dummy.new()
	node.position = at
	var collider := CollisionShape3D.new()
	var bounds := BoxShape3D.new()
	bounds.size = Vector3(16.0,16.0,0.25)
	collider.shape = bounds
	node.add_child(collider)
	root.add_child(node)
	return node

func _run() -> void:
	expect(Game.camera_clip_distance(true,false)==2900.0 and Game.camera_clip_distance(false,false)==200.0,"web and other native runtimes keep original camera distance")
	expect(Game.camera_clip_distance(true,true)==8700.0 and Game.camera_clip_distance(false,true)==600.0 and World.horizon_group_radius(true)==3*World.horizon_group_radius(false),"Windows gains triple clipping and horizon")
	var actor := CharacterBody3D.new()
	var camera := Camera3D.new()
	actor.add_child(camera)
	root.add_child(actor)
	var guns := Guns.new()
	root.add_child(guns)
	guns.setup(actor,camera)
	var dummies: Array[Dummy] = []
	var distances := [35.0,150.0,78.0,2600.0]
	for slot in 4:
		dummies.append(target(Vector3(100.0*slot,0,-distances[slot])))
	for i in 3:
		await physics_frame
	for slot in 4:
		guns.reset_arsenal()
		camera.position = Vector3(100.0*slot,0.0,0.0)
		guns.select_weapon(slot)
		guns.tick_timers(1.0)
		expect(guns.fire_weapon() and dummies[slot].damage>0.0,"real shot reaches a target beyond the former range, slot %d"%slot)
	expect(Guns.MELEE_CHAIN_DISTANCE < 5.0 and Guns.MELEE_CHAIN_DISTANCE>Guns.MELEE_REACH,"chain range is tighter than before but beyond direct melee")
	if failures==0:
		print("CRACKSHOT RANGE TUNING PASS: real extended shots, tighter melee, Windows-only threefold distance")
	quit(0 if failures==0 else 1)
