extends SceneTree
const Arena:=preload("res://scripts/commander_arena.gd")
const Player:=preload("res://scripts/player.gd")
const World:=preload("res://scripts/open_world.gd")
var failures:=0
var difficulty:=Player.Difficulty.NORMAL

class WitnessCommander extends "res://scripts/commander.gd":
	var high_misses:=0
	var field_hits:=0
	var field_air_hits:=0
	func _apply_pattern(wave:Dictionary) -> void:
		var before:float=player.health
		super._apply_pattern(wave)
		var delta:Vector3=player.global_position-wave.target
		if wave.kind=="arena_pulse" and before==player.health and absf(delta.y)>1.4 and Vector2(delta.x,delta.z).length()<float(wave.radius):
			high_misses+=1
		if wave.kind=="arena_lift_field" and before>player.health:
			field_hits+=1
			if delta.y>1.4:
				field_air_hits+=1

func _initialize() -> void:
	call_deferred("_run")

func _check(ok:bool,note:String) -> void:
	if not ok:
		failures+=1
		printerr("COMMANDER HOPPING FAIL: ",note)

func _fight(hop:bool,adaptive:bool,ordinary_jump:=false) -> Dictionary:
	var room:=Arena.new()
	root.add_child(room)
	room.build("Jump response test",Color.WHITE)
	var player:=Player.new()
	root.add_child(player)
	player.set_difficulty(difficulty)
	player.relocate_player(Vector3(0,.05,18))
	var boss:=WitnessCommander.new()
	boss.configure_commander(1)
	boss.position=Arena.BOSS
	room.add_child(boss)
	boss.set_arena_combat(0.0,room.global_position)
	var world:=World.new()
	world.defer_initialization=true
	root.add_child(world)
	world.set_process(false)
	world.set_physics_process(false)
	world._command_arena=room
	world._commander=boss
	player._frontier_ground=world
	var high:=0.0
	var jump_frame:=-30
	var move_direction:=0
	var field_count:=0
	var warnings:Dictionary={}
	for frame:int in 1800:
		await physics_frame
		high=maxf(high,player.global_position.y)
		if player.health<=0.0:
			break
		Input.action_release(&"jump")
		if hop and (player.is_on_floor() or (player.velocity.y<.8 and player._air_jump_available)) and frame-jump_frame>4:
			Input.action_press(&"jump")
			jump_frame=frame
		if ordinary_jump and frame==42:
			Input.action_press(&"jump")
		for wave:Dictionary in boss._events:
			if not (wave.marker as Node3D).visible or warnings.has(wave.marker.get_instance_id()):
				continue
			warnings[wave.marker.get_instance_id()]=true
			if wave.kind=="arena_lift_field":
				field_count+=1
				if adaptive:
					move_direction=1 if player.position.x<0.0 else -1
			elif adaptive and wave.kind in ["arena_pulse","arena_intercept","zone"]:
				move_direction=1 if player.position.x<0.0 else -1
		Input.action_release(&"move_left")
		Input.action_release(&"move_right")
		if move_direction!=0:
			Input.action_press(&"move_left" if move_direction<0 else &"move_right")
			if absf(player.position.x)>11.0 and player.position.x*move_direction>0.0:
				move_direction=0
	var data:={"hp":player.health,"high":high,"air_marks_escaped":boss.high_misses,"fields":field_count,"field_hits":boss.field_hits,"field_air_hits":boss.field_air_hits}
	print("CRACKSHOT commander hopping: hop=",hop," adaptive=",adaptive," ",data)
	for action in [&"jump",&"move_left",&"move_right"]:
		Input.action_release(action)
	world.queue_free()
	room.queue_free()
	player.queue_free()
	await physics_frame
	await physics_frame
	return data

func _run() -> void:
	for action in [&"move_left",&"move_right",&"move_forward",&"move_back",&"jump",&"dash",&"crouch",&"sprint",&"run"]:
		if not InputMap.has_action(action):
			InputMap.add_action(action)
	for argument:String in OS.get_cmdline_user_args():
		if argument.begins_with("--difficulty="):
			difficulty=int(argument.get_slice("=",1))
	var standing:=await _fight(false,false)
	var hopping:=await _fight(true,false)
	var grounded_dodges:=await _fight(false,true)
	var air_dodges:=await _fight(true,true)
	var single_jump:=await _fight(false,true,true)
	if "--observe" not in OS.get_cmdline_user_args():
		_check(standing.fields==0 and grounded_dodges.fields==0,"ordinary grounded movement never triggers the anti-repeat pattern")
		_check(hopping.high>1.4 and hopping.fields>=2 and hopping.field_air_hits>=2 and hopping.hp<=0.0,"repeated jumps in place cannot ignore the fight")
		_check(air_dodges.fields>=3 and air_dodges.fields-air_dodges.field_hits>=3 and air_dodges.hp>0.0,"reading and clearing the fixed warning remains a successful dodge")
		_check(grounded_dodges.hp>0.0,"grounded responders still survive")
		_check(single_jump.high>1.4 and single_jump.fields==0,"one ordinary jump is not a repeated jump regardless of difficulty")
	if failures==0 and "--observe" not in OS.get_cmdline_user_args():
		print("CRACKSHOT COMMANDER HOPPING PASS")
	quit(failures)
