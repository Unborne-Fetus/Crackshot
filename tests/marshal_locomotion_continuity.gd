extends SceneTree

const Marshal := preload("res://scripts/bronze_marshal.gd")
var failures := 0

func _initialize() -> void:
	call_deferred("_run")

func _check(condition: bool, issue: String) -> void:
	if not condition:
		failures += 1
		printerr("CRACKSHOT MARSHAL LOCOMOTION FAIL: ", issue)

func _phase(player: AnimationPlayer) -> float:
	return player.current_animation_position / maxf(0.001, player.current_animation_length)

func _phase_gap(a: float, b: float) -> float:
	return absf(wrapf(a - b, -0.5, 0.5))

func _run() -> void:
	var suit := Marshal.build(true)
	_check(suit != null, "production first-person suit imports")
	if suit == null:
		quit(1)
		return
	root.add_child(suit)
	var player: AnimationPlayer = suit.get("_animation")
	var skeleton := suit.find_children("*", "Skeleton3D", true, false)[0] as Skeleton3D
	var foot := skeleton.find_bone(&"foot.L")
	_check(foot >= 0, "the live suit exposes the left boot")
	for i in 30:
		suit.locomotion(Vector3.ZERO, true, false, false, false, 1.0/60.0)
	for i in 30:
		suit.locomotion(Vector3(0, 0, (-.31 if i % 2 == 0 else -.29)), true, false, false, false, 1.0/60.0)
		_check(player.current_animation == "idle", "small settling steps do not restart the idle clip")
	for i in 14:
		suit.locomotion(Vector3(0, 0, -4.5), true, false, false, false, 1.0/60.0)
	var walk_phase := _phase(player)
	var foot_before := skeleton.get_bone_global_pose(foot).origin
	suit.locomotion(Vector3(0, 0, -8.0), true, false, false, true, 1.0/60.0)
	var sprint_entry := _phase(player)
	var foot_after := skeleton.get_bone_global_pose(foot).origin
	_check(player.current_animation == "sprint" and _phase_gap(walk_phase, sprint_entry) < .06, "walk-to-sprint keeps the same leg beat, not a frame-zero reset")
	_check(foot_before.distance_to(foot_after) < .08, "the imported boot stays bounded across the walk-to-sprint handoff")
	for i in 7:
		suit.locomotion(Vector3(0, 0, -8.0), true, false, false, true, 1.0/60.0)
	var sprint_phase := _phase(player)
	suit.locomotion(Vector3(0, 0, -2.4), true, true, false, false, 1.0/60.0)
	var crouch_phase := _phase(player)
	_check(player.current_animation == "crouch_walk" and _phase_gap(sprint_phase, crouch_phase) < .06, "sprint-to-crouch-walk does not swap the lead boot")
	for i in 30:
		suit.locomotion(Vector3(0, 0, (-.31 if i % 2 == 0 else -.29)), true, true, false, false, 1.0/60.0)
		_check(player.current_animation == "crouch_walk", "small speed variation above the exit threshold keeps a moving stride")
	for i in 15:
		suit.locomotion(Vector3.ZERO, true, true, false, false, 1.0/60.0)
	_check(player.current_animation == "crouch", "a genuine stop settles into crouch idle")
	suit.locomotion(Vector3(0, -2.0, -.2), false, false, false, false, 1.0/60.0)
	_check(player.current_animation == "fall", "air transition remains independently controlled")
	for i in 18:
		suit.locomotion(Vector3.ZERO, true, false, false, false, 1.0/60.0)
	_check(player.current_animation == "idle", "landing is followed by idle as before")
	suit.reset_locomotion()
	for i in 16:
		suit.locomotion(Vector3(0,0,-4.5),true,false,false,false,1.0/60.0)
	var continued_phase := _phase(player)
	suit.locomotion(Vector3(0,2.0,-4.5),false,false,false,false,1.0/60.0)
	_check(player.current_animation=="jump","a real ascent selects takeoff")
	for vy: float in [.03,-.02,.015,-.04]:
		suit.locomotion(Vector3(0,vy,-4.5),false,false,false,false,1.0/60.0)
		_check(player.current_animation=="jump","the apex does not restart clips when velocity oscillates near zero")
	suit.locomotion(Vector3(0,-.45,-4.5),false,false,false,false,1.0/60.0)
	suit.locomotion(Vector3(0,.02,-4.5),false,false,false,false,1.0/60.0)
	_check(player.current_animation=="fall","small upward tick does not restart takeoff")
	suit.locomotion(Vector3(0,3.1,-4.5),false,false,false,false,1.0/60.0)
	_check(player.current_animation=="jump","air jump can re-enter ascent")
	suit.locomotion(Vector3(0,-.5,-4.5),false,false,false,false,1.0/60.0)
	suit.locomotion(Vector3(0,0,-4.5),true,false,false,false,1.0/60.0)
	_check(player.current_animation=="walk" and _phase_gap(continued_phase,_phase(player))<.07,
		"a short floor drop skips hard landing and resumes the leg beat")
	suit.locomotion(Vector3(0,-12.0,-4.5),false,false,false,false,1.0/60.0)
	suit.locomotion(Vector3(0,0,-4.5),true,false,false,false,1.0/60.0)
	_check(player.current_animation=="land" and player.speed_scale<1.0,
		"a heavier impact commits to the recovery")
	suit.reset_locomotion()
	suit.locomotion(Vector3.ZERO,true,false,false,false,1.0/60.0)
	_check(player.current_animation=="idle","return after a hidden action does not replay an old landing")
	print("MARSHAL MOTION MEASUREMENTS: walk→sprint %.3f→%.3f; sprint→crouch %.3f→%.3f; boot handoff %.4f m at game scale" % [walk_phase, sprint_entry, sprint_phase, crouch_phase, foot_before.distance_to(foot_after) * Marshal.GAME_SCALE])
	if failures == 0:
		print("CRACKSHOT MARSHAL LOCOMOTION PASS: live imported field rig retains lead leg and has stable moving/idle transitions")
	suit.queue_free()
	await process_frame
	quit(int(failures > 0))
