extends SceneTree

const Fauna := preload("res://scripts/basin_fauna_actor.gd")
var failures := 0

func _initialize() -> void:
	call_deferred("_run")

func _check(condition: bool, label: String) -> void:
	if not condition:
		failures += 1
		printerr("CRACKSHOT GLINTWEAVER MOTION FAIL: ",label)

func _run() -> void:
	var weaver := Fauna.new()
	weaver.configure(Fauna.GLINTWEAVER,Vector3(85.75,17.73,-5758.76),null)
	root.add_child(weaver)
	weaver.set_physics_process(false)
	_check(weaver.species_name == "GLINTWEAVER" and weaver._leg_chains.size() == 6,
		"verified report species uses the six-leg skinned rig")
	var gameplay_pose := weaver.transform
	var collider := weaver.get_child(0) as CollisionShape3D
	var collision_pose := collider.transform
	for i in 40:
		weaver._update_rig(1.0/60.0,2.0)
	var walk_height := weaver._rig.position.y
	var walk_hip := weaver._skeleton.get_bone_pose_rotation(4)
	_check(weaver._weaver_run_mix<.02,"two-metre walk stays in the sequential gait")
	var walking_simultaneous := 0
	var running_simultaneous := 0
	for tick in 60:
		var walking := 0
		var running := 0
		for i in 6:
			var cycle := float(tick)/60.0
			walking += int(weaver._weaver_step(i,cycle,0.0).y>.04)
			running += int(weaver._weaver_step(i,cycle,1.0).y>.11)
		walking_simultaneous = maxi(walking_simultaneous,walking)
		running_simultaneous = maxi(running_simultaneous,running)
	_check(walking_simultaneous<=2 and running_simultaneous==3,
		"walk rolls through the feet while run uses three-foot groups")
	weaver.behavior_state = Fauna.State.CHASE
	for i in 50:
		weaver._update_rig(1.0/60.0,5.62)
	_check(weaver._weaver_run_mix>.96 and walk_height-weaver._rig.position.y>.05
		and not walk_hip.is_equal_approx(weaver._skeleton.get_bone_pose_rotation(4)),
		"chase has lower carapace, visibly distinct foot timing and leg pose")
	for i in 50:
		weaver._update_rig(1.0/60.0,0.0)
	var stopped_phase := weaver._stride_phase
	weaver.behavior_state = Fauna.State.WINDUP
	var gather := 0.0
	var dip := 0.0
	var peak := 0.0
	var largest_step := 0.0
	var prior := weaver._rig.position
	for i in 34:
		weaver._windup = maxf(0.0,.55-float(i)/60.0)
		weaver._update_rig(1.0/60.0,0.0)
		gather = maxf(weaver._rig.position.z,gather)
		dip = minf(weaver._rig.position.y,dip)
		peak = minf(weaver._rig.position.z,peak)
		largest_step = maxf(largest_step,prior.distance_to(weaver._rig.position))
		prior = weaver._rig.position
	_check(gather>.10 and dip<-.09 and peak<-.17,
		"attack gathers back and down before a clearly staged drive")
	weaver.behavior_state = Fauna.State.CHASE
	weaver._update_rig(1.0/60.0,0.0)
	_check(prior.distance_to(weaver._rig.position)<.047 and weaver._rig.position.z<-.14 and largest_step<.056,
		"attack follows through instead of snapping back at the state transition")
	for i in 45:
		weaver._update_rig(1.0/60.0,0.0)
	_check(absf(weaver._rig.position.z)<.005 and is_equal_approx(weaver._stride_phase,stopped_phase),
		"attack recovers to idle without treading while stopped")
	_check(weaver.transform.is_equal_approx(gameplay_pose) and collider.transform.is_equal_approx(collision_pose)
		and weaver._windup == 0.0, "presentation leaves body, collider and attack countdown untouched")
	weaver.free()
	if failures == 0:
		print("CRACKSHOT GLINTWEAVER MOTION PASS: walking ripple, running tripods, continuous gather/drive/settle, unchanged physics")
	quit(1 if failures else 0)
