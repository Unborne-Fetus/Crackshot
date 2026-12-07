extends SceneTree

const Fauna := preload("res://scripts/basin_fauna_actor.gd")
var failures := 0

class Fixture extends CharacterBody3D:
	var active := true
	var health := 100.0
	var hits := 0
	var is_crouched := false
	func take_damage(amount: float) -> void:
		hits += 1
		health -= amount

func _initialize() -> void:
	call_deferred("_run")

func _check(ok: bool,label: String) -> void:
	if not ok:
		failures += 1
		printerr("CRACKSHOT FAUNA ACTION FAIL: ",label)

func _shape(at: Vector3,size: Vector3) -> CollisionShape3D:
	var fit := CollisionShape3D.new()
	fit.position = at
	var box := BoxShape3D.new()
	box.size = size
	fit.shape = box
	return fit

func _run() -> void:
	var ground := StaticBody3D.new()
	ground.add_child(_shape(Vector3(0,-.5,0),Vector3(100,1,100)))
	root.add_child(ground)
	var target := Fixture.new()
	target.position = Vector3(0,.03,-1.7)
	target.add_child(_shape(Vector3(0,.90,0),Vector3(.55,1.80,.55)))
	root.add_child(target)
	var bird := Fauna.new()
	bird.configure(Fauna.CINDER_KESTREL,Vector3(0,.03,0),target)
	root.add_child(bird)
	bird.react_to_disturbance(target.global_position,true)
	var first_hit_frame := -1
	var start_windup := -1
	var gather := 0.0
	var dive := 0.0
	var after := 0.0
	for i in 62:
		await physics_frame
		if start_windup<0 and bird.behavior_state==Fauna.State.WINDUP:
			start_windup = i
		if first_hit_frame<0 and target.hits>0:
			first_hit_frame = i
		gather = maxf(gather,bird._kestrel_strike_pose.x)
		dive = minf(dive,bird._kestrel_strike_pose.x)
		if first_hit_frame>=0 and i==first_hit_frame+2:
			after = bird._kestrel_strike_pose.x
	_check(start_windup>=0 and first_hit_frame-start_windup in [32,33,34] and target.hits==1
		and is_equal_approx(target.health,92.0),"real provoked Kestrel follows its original attack timer and damage")
	_check(gather>.078 and dive<-.17 and after<-.10 and absf(bird._kestrel_strike_pose.x)<.012,
		"actual windup gathers, dives and recovers without snapping back on the hit")
	bird.free()

	target.active = false
	target.position = Vector3(12,.03,-20)
	var dredger := Fauna.new()
	dredger.configure(Fauna.RUST_DREDGER,Vector3(12,.03,0),target)
	root.add_child(dredger)
	for i in 35:
		await physics_frame
	var walking_y: float = dredger._rig.position.y
	var walk_leg := dredger._skeleton.get_bone_pose_rotation(4)
	_check(dredger.behavior_state==Fauna.State.ROAM and dredger._dredger_run_mix<.04 and dredger._moving_mix>.65,
		"unprovoked Rust Dredger is really moving but remains in its heavy walk")
	target.position = dredger.position + Vector3(0,0,-11)
	target.active = true
	dredger._sense_at = 0.0
	for i in 65:
		await physics_frame
	var run_leg := dredger._skeleton.get_bone_pose_rotation(4)
	_check(dredger.behavior_state==Fauna.State.CHASE and dredger._dredger_run_mix>.9
		and walking_y-dredger._rig.position.y>.045 and not walk_leg.is_equal_approx(run_leg),
		"real pursuit crouches the torso and switches the actual leg pose")
	var slow_peak := 0
	var fast_peak := 0
	for i in 80:
		var slow := 0
		var fast := 0
		for leg in 6:
			var w := Fauna._dredger_step(leg,float(i)/80.0,0.0)
			var r := Fauna._dredger_step(leg,float(i)/80.0,1.0)
			slow += int(w.x>w.y)
			fast += int(r.x>r.y)
		slow_peak = maxi(slow_peak,slow)
		fast_peak = maxi(fast_peak,fast)
	_check(slow_peak==2 and fast_peak==3,"walk and charge use different foot support schedules")
	if failures==0:
		print("CRACKSHOT FAUNA ACTION PASS: real Kestrel tell/hit/settle and Rust Dredger roam/chase with distinct footwork")
	quit(1 if failures else 0)
