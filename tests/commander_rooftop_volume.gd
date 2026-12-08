extends SceneTree
const Arena:=preload("res://scripts/commander_arena.gd")
const World:=preload("res://scripts/open_world.gd")
const Player:=preload("res://scripts/player.gd")
const MOVE:Array[StringName]=[&"move_forward",&"move_back",&"move_left",&"move_right",&"jump",&"run",&"dash",&"crouch",&"sprint"]
var failures:=0

func _initialize() -> void:
	call_deferred("_run")

func _check(ok:bool,message:String) -> void:
	if not ok:
		failures+=1
		printerr("COMMANDER ROOFTOP VOLUME FAIL: ",message)

func _climb(mode:int) -> Dictionary:
	var world:=World.new()
	world.defer_initialization=true
	root.add_child(world)
	var roof:=Arena.new()
	roof.seals_during_fight=true
	roof.ghostlight_foundry=true
	root.add_child(roof)
	roof.build("Ghostlight arena height",Color.WHITE,true)
	var avatar:=Player.new()
	root.add_child(avatar)
	avatar.set_difficulty(mode)
	avatar.relocate_player(Vector3(-.5,.05,-31.55))
	for i in 8:
		await physics_frame
	var started:=world.begin_relay_rooftop(roof,6,1700.0,func() -> void: pass)
	var boss:=world._commander
	if not started or not is_instance_valid(boss):
		_check(false,"production relay start creates the actual sealed summit and commander")
		return {}
	var highest:=0.0
	var upper_frames:=0
	var blind_frames:=0
	var orphaned_markers:=0
	var prior_remaining:=0.0
	var prior_id:=0
	var marked:=0
	var climbing_frames:=0
	Input.action_press(&"move_forward")
	Input.action_press(&"jump")
	for frame in 180:
		await physics_frame
		if not avatar.active:
			break
		var at:=avatar.global_position
		world.update_view(at,true)
		highest=maxf(highest,at.y)
		if avatar.is_wall_climbing:
			climbing_frames+=1
		if at.y>Arena.CEILING+.08 and roof.contains_feet(at):
			upper_frames+=1
			if not boss._duel_target_locked:
				blind_frames+=1
			var current_id:=0 if boss._events.is_empty() else (boss._events[0].marker as Node3D).get_instance_id()
			if prior_remaining>.06 and current_id!=prior_id:
				orphaned_markers+=1
		if boss._events.is_empty():
			prior_remaining=0.0
			prior_id=0
		else:
			prior_remaining=float(boss._events[0].time)
			prior_id=(boss._events[0].marker as Node3D).get_instance_id()
			marked+=1
	Input.action_release(&"move_forward")
	Input.action_release(&"jump")
	var outside_rejected:=0
	for point:Vector3 in [Vector3(Arena.HALF_WIDTH+.15,11.6,0),Vector3(0,11.6,Arena.HALF_LENGTH+.15),
			Vector3(0,Arena.RELAY_LOCK_HEIGHT+.12,0),Vector3(0,-.52,0)]:
		avatar.relocate_player(roof.to_global(point))
		if not roof.contains_feet(avatar.global_position) and not boss._in_live_duel():
			outside_rejected+=1
	var result:={"outside_rejected":outside_rejected,"highest":highest,"upper":upper_frames,"blind":blind_frames,"orphaned":orphaned_markers,
		"marked":marked,"climbing":climbing_frames,"hp":avatar.health,"fight":world.command_arena_active()}
	print("CRACKSHOT ROOFTOP VOLUME ",mode," ",result)
	world.close_command_arena()
	world.queue_free()
	avatar.queue_free()
	roof.queue_free()
	await physics_frame
	await physics_frame
	return result

func _run() -> void:
	for action in MOVE:
		if not InputMap.has_action(action):
			InputMap.add_action(action)
	for mode in [Player.Difficulty.EASY,Player.Difficulty.NORMAL,Player.Difficulty.HARD]:
		var result:=await _climb(mode)
		if "--observe" not in OS.get_cmdline_user_args():
			_check(not result.is_empty() and result.highest>11.5 and result.upper>=6 and result.climbing>80 and result.fight,
				"ordinary wall-climb input reaches a legal position above the indoor ceiling in Ghostlight")
			_check(not result.is_empty() and result.outside_rejected==4,"the expanded interior does not accept feet above the cap, beyond the edges, or beneath the deck")
			_check(not result.is_empty() and result.marked>=45 and result.blind==0 and result.orphaned==0,
				"the commander stays engaged and present warnings are not erased in its own sealed room")
	if failures==0 and "--observe" not in OS.get_cmdline_user_args():
		print("CRACKSHOT COMMANDER ROOFTOP VOLUME PASS")
	quit(failures)
