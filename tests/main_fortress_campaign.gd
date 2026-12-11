extends SceneTree
const SAVE := preload("res://scripts/campaign_save.gd")
const MAIN := preload("res://main.tscn")
var failures := 0

func _initialize() -> void:
	call_deferred("_run")

func check(ok: bool,message: String) -> void:
	if not ok:
		failures += 1
		push_error("FORTRESS CAMPAIGN: "+message)

func _game(path: String) -> Node:
	var game := MAIN.instantiate()
	game.campaign_save_path = path
	game.reward_save_path = path+".rewards"
	root.add_child(game)
	return game

func _run() -> void:
	OS.unset_environment("CRACKSHOT_LEGACY_FRONTIER_FIXTURE")
	var path := "user://cinder-main-integration-%d.cfg" % Time.get_ticks_usec()
	var game := _game(path)
	for i in 6:
		await process_frame
	var fort: Node3D = game.main_fortress
	check(is_instance_valid(fort),"normal title scene instantiated the fortress")
	if not is_instance_valid(fort):
		quit(1)
		return
	check(game.commander_rewards.has(&"motorcycle"),"retiring Ghostlight does not strand a fresh player without the motorcycle")
	check(game.atlas.main_fortress==fort and game.atlas._waypoints.size()==1,"Atlas shows objective and only the carrier fast-travel waypoint")
	game._start(false)
	game.capture_confirmed = true
	game.player.active = true
	game.player.relocate_player(fort.entry+Vector3.UP*.35)
	game._sync_zone()
	game._update_atlas()
	check(game.navigation_title.text.begins_with("MAIN OBJECTIVE"),"the active campaign HUD guides toward the gatehouse")
	game.player.relocate_player(fort.stations[0]+Vector3.DOWN*1.0)
	game._sync_zone()
	game._lift_poll = 0.0
	game._tick_lift_hint(0.0)
	check(game.lift_hint.text.contains("Unlock the causeway"),"real interaction hint at the gatehouse")
	var use := InputEventAction.new()
	use.action = &"dispatch_relay"
	use.pressed = true
	game._input(use)
	check(fort.progress==1 and int(SAVE.read(path).get("cinder_crown_progress",0))==1,"Use path advances and saves")
	game.free()
	await process_frame
	var restarted := _game(path)
	for i in 6:
		await process_frame
	check(is_instance_valid(restarted.main_fortress) and restarted.main_fortress.progress==1,"new game instance restores progress")
	check(restarted._campaign_landing().distance_to(restarted.main_fortress.checkpoint())<.2,"continue lands on the saved fortress deck")
	restarted.free()
	SAVE.clear([path,path+".rewards"])
	if failures==0:
		print("CRACKSHOT FORTRESS CAMPAIGN PASS: title, Atlas, HUD, Use, save and cold restore")
	quit(0 if failures==0 else 1)
