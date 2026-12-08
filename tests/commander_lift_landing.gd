extends SceneTree
const Arena:=preload("res://scripts/commander_arena.gd")
const Player:=preload("res://scripts/player.gd")
const Actions:Array[StringName]=[&"move_left",&"move_right",&"move_forward",&"move_back",&"jump",&"dash",&"crouch",&"sprint",&"run"]
var failures:=0

class Witness extends "res://scripts/commander.gd":
	var first_field_hit:=false
	var first_field_landed:=false
	func _apply_pattern(wave:Dictionary) -> void:
		var before:float=player.health
		super._apply_pattern(wave)
		if wave.kind=="arena_lift_field" and not first_field_landed:
			first_field_landed=true
			first_field_hit=player.health<before

func _initialize() -> void:
	call_deferred("_run")

func _check(ok:bool,note:String) -> void:
	if not ok:
		failures+=1
		printerr("COMMANDER LIFT LANDING FAIL: ",note)

func _run_route(redirect:bool) -> Dictionary:
	var room:=Arena.new()
	room.build("Lift landing test",Color.WHITE)
	root.add_child(room)
	var actor:=Player.new()
	root.add_child(actor)
	actor.relocate_player(Vector3(-13.0,.05,21.0))
	var boss:=Witness.new()
	boss.configure_commander(1)
	boss.position=Arena.BOSS
	room.add_child(boss)
	boss.set_arena_combat(0.0,room.global_position)
	var cue:=Vector3.INF
	var snapshot:=Vector3.INF
	var held_shift:=false
	var jump_frame:=-20
	var cue_frame:=-1
	var warning_duration:=0.0
	var floor_before:=false
	for frame in 460:
		await physics_frame
		if actor.health<=0.0 or boss.first_field_landed:
			break
		Input.action_release(&"jump")
		if (actor.is_on_floor() or (actor.velocity.y<.8 and actor._air_jump_available)) and frame-jump_frame>4:
			Input.action_press(&"jump")
			jump_frame=frame
		for wave:Dictionary in boss._events:
			if wave.kind!="arena_lift_field" or not (wave.marker as Node3D).visible:
				continue
			if not cue.is_finite():
				cue=wave.target
				snapshot=actor.global_position
				cue_frame=frame
				warning_duration=float(wave.duration)
				floor_before=actor.is_on_floor()
			held_shift=held_shift or not cue.is_equal_approx(wave.target)
		if redirect and cue.is_finite():
			Input.action_release(&"move_right")
			Input.action_press(&"move_forward")
		else:
			Input.action_press(&"move_right",.60)
	var outcome:={"hit":boss.first_field_hit,"landed":boss.first_field_landed,"shift_x":cue.x-snapshot.x,
		"held_shift":held_shift,"cue_frame":cue_frame,"snapshot":snapshot,"warning":warning_duration,
		"grounded":floor_before,"cue":cue,"end":actor.global_position,"hp":actor.health}
	print("CRACKSHOT LIFT LANDING REDIRECT=",redirect," ",outcome)
	for action in Actions:
		Input.action_release(action)
	actor.queue_free()
	room.queue_free()
	await physics_frame
	await physics_frame
	return outcome

func _run() -> void:
	for action in Actions:
		if not InputMap.has_action(action):
			InputMap.add_action(action)
	var steady:=await _run_route(false)
	var evasion:=await _run_route(true)
	if "--observe" not in OS.get_cmdline_user_args():
		_check(steady.landed and steady.shift_x>=1.0 and steady.shift_x<=6.0 and steady.hit,
			"a repeated moving jump puts the field at a nearby landing and can no longer glide through the fixed cue")
		_check(evasion.landed and evasion.warning>=1.3 and not evasion.hit and evasion.hp>0.0,
			"the full visible warning gives the avatar time to take a different route")
		_check(not steady.held_shift and not evasion.held_shift,
			"the forecast is always fixed after the warning becomes visible")
		if failures==0:
			print("CRACKSHOT COMMANDER LIFT LANDING PASS")
	quit(failures)
