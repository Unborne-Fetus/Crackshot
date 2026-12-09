extends SceneTree
const Fauna := preload("res://scripts/basin_fauna_actor.gd")
const MIRE_SKIPPER := 7

class StraightSkipper extends "res://scripts/basin_fauna_actor.gd":
	func _safe_step(wanted:Vector3,_delta:float)->Vector3:
		return wanted

class Visitor extends CharacterBody3D:
	var active := true
	var health := 100.0
	var is_crouched := false

func _initialize()->void:
	call_deferred("_run")

func floor_box(at:Vector3,size:Vector3)->StaticBody3D:
	var result:=StaticBody3D.new()
	result.position=at
	var collider:=CollisionShape3D.new()
	var box:=BoxShape3D.new()
	box.size=size
	collider.shape=box
	result.add_child(collider)
	root.add_child(result)
	return result

func toes(actor:Node3D)->Array[Vector3]:
	var points:Array[Vector3]=[]
	for j in actor._leg_chains.size():
		var rest:Array=actor._leg_chains[j]
		var tip:Vector3=rest[2]-rest[1]
		points.append(actor._rig.transform*(actor._skeleton.get_bone_global_pose(j*2+1)*tip))
	return points

func _run()->void:
	floor_box(Vector3(0,-.5,0),Vector3(60,1,60))
	var guest:=Visitor.new()
	guest.position=Vector3(0,.03,-4)
	root.add_child(guest)
	var actor:=StraightSkipper.new()
	actor.configure(MIRE_SKIPPER,Vector3(0,.04,0),guest)
	root.add_child(actor)
	actor.react_to_disturbance(guest.position,true)
	for i in 36:
		await physics_frame
	var speed:=actor.get_real_velocity().z
	var before:=actor.position
	var hull:Transform3D=actor.get_child(0).transform
	floor_box(before+Vector3(0,1,.67),Vector3(8,3,.10))
	var prev:=toes(actor)
	var peak:=0.0
	var settle:=0.0
	var lowest:=0.0
	var peak_frame:=0
	for frame in 28:
		await physics_frame
		var now:=toes(actor)
		for i in now.size():
			var d:=now[i].distance_to(prev[i])
			if absf(actor.get_real_velocity().z)<.8 and d>peak:
				peak=d
				peak_frame=frame
			if frame>=25:
				settle=maxf(d,settle)
			lowest=minf(lowest,now[i].y)
		prev=now
	var good:bool=speed>4.8 and actor.is_on_wall() and absf(actor.get_real_velocity().z)<.035 and actor.position.distance_to(before)<.45 and actor.get_child(0).transform.is_equal_approx(hull)
	print("MIRE SKIPPER CONTACT: %.3f m/s before actual block; max displayed toe step %.4f m (frame %d), settled step %.4f m, low %.4f m" % [speed,peak,peak_frame,settle,lowest])
	if not good or peak > .070 or settle > .010 or lowest<-.055:
		printerr("MIRE SKIPPER CONTACT FAIL: model must retain a bounded supported foot transition with the original stationary hull")
		quit(1)
	else:
		print("MIRE SKIPPER CONTACT PASS")
		quit(0)
