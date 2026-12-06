extends SceneTree

const GAME := preload("res://main.tscn")
const SCORE := preload("res://scripts/frontier_score.gd")
const ARENA := preload("res://scripts/arena.gd")

func _initialize() -> void:
	call_deferred("_run")

func _run() -> void:
	var game := GAME.instantiate()
	var stub := "user://no_stealth_%d" % Time.get_ticks_usec()
	game.campaign_save_path = stub+".cfg"
	game.reward_save_path = stub+"_rewards.cfg"
	root.add_child(game)
	for i in 3:
		await process_frame
	var arena: Node3D = game.arena
	var labels := arena.find_children("*","Label3D",true,false)
	var course_absent := arena.find_child("StealthTraining",true,false)==null
	var labels_absent := not labels.any(func(label): return "STEALTH" in str(label.text).to_upper())
	var icons_absent := game.find_child("StealthIndicator",true,false)==null
	var stealth_score_absent := SCORE.Mood.size()==3 and not SCORE.SPECIAL.values().has("a_spur_in_the_dark")
	var route_ok: bool = arena.zone_at(arena.spawn_point)==ARENA.RangeId.ATRIUM
	if course_absent and labels_absent and icons_absent and stealth_score_absent and route_ok:
		print("CRACKSHOT STEALTH TRAINING ATTEMPT PASS: retired course, signs, alert icon and score are absent")
		quit(0)
		return
	printerr("Removed stealth feature or Meridian route failed regression")
	quit(1)
