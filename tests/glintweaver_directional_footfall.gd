extends SceneTree

const Fauna := preload("res://scripts/basin_fauna_actor.gd")
var failures := 0

class FlatFixtureFauna extends "res://scripts/basin_fauna_actor.gd":
	var tangent := Vector3.RIGHT
	func _safe_step(_wanted: Vector3,_delta: float) -> Vector3:
		return tangent

class Target extends CharacterBody3D:
	var active := true
	var health := 100.0
	var is_crouched := false

func _initialize() -> void:
	call_deferred("_run")

func _check(ok: bool,label: String) -> void:
	if not ok:
		failures += 1
		printerr("CRACKSHOT GLINTWEAVER FOOTFALL FAIL: ",label)

func _box(size: Vector3,at: Vector3) -> CollisionShape3D:
	var box := BoxShape3D.new()
	box.size = size
	var fit := CollisionShape3D.new()
	fit.shape = box
	fit.position = at
	return fit

func _run() -> void:
	var terrain := StaticBody3D.new()
	terrain.add_child(_box(Vector3(64,1,64),Vector3(0,-.50,0)))
	root.add_child(terrain)
	var target := Target.new()
	target.position = Vector3(0,.02,-12.0)
	target.add_child(_box(Vector3(.56,1.76,.56),Vector3(0,.88,0)))
	root.add_child(target)
	var weaver := FlatFixtureFauna.new()
	weaver.configure(Fauna.GLINTWEAVER,Vector3(0,.02,0),target)
	root.add_child(weaver)
	weaver.react_to_disturbance(target.global_position,true)
	var collider: Transform3D = weaver.get_child(0).transform
	for i in 52:
		await physics_frame
	_check(weaver.behavior_state==Fauna.State.CHASE and weaver.position.x>3.5 and absf(weaver.position.z)<.10
		and weaver.global_basis.z.z>.90,"actual chase travels sideways while the body still faces the target")
	_check(weaver._weaver_travel.x>.85 and absf(weaver._weaver_travel.y)<.43
		and weaver._weaver_bank>.7,"real resolved travel turns the stride and preloads the body bank")
	weaver.tangent = Vector3.ZERO
	var brake_max := 0.0
	for i in 22:
		await physics_frame
		brake_max = maxf(brake_max,weaver._weaver_brake)
	var stopped: float = weaver._stride_phase
	for i in 55:
		await physics_frame
	_check(brake_max>.23 and weaver._weaver_brake<.02 and is_equal_approx(stopped,weaver._stride_phase),
		"the stop reads as a brief weight shift before the feet settle without treading")
	_check(weaver.get_child(0).transform.is_equal_approx(collider),"render rig does not move the solid hull")
	if failures==0:
		print("CRACKSHOT GLINTWEAVER FOOTFALL PASS: actual tangent chase, directional footfalls, brake-to-idle and unchanged hull")
	quit(1 if failures else 0)
