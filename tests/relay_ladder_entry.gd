extends SceneTree
const World = preload("res://scripts/open_world.gd")
const Towers = preload("res://scripts/waypoint_towers.gd")
const Player = preload("res://scripts/player.gd")
const APPROACH := Vector3(-4404.80,9.16,-9453.32)
var failures := 0

func _initialize() -> void:
	call_deferred("_run")

func _expect(ok: bool, note: String) -> void:
	if not ok:
		failures += 1
		printerr("RELAY LADDER ENTRY FAIL: ",note)

func _ticks(n: int) -> void:
	for frame in n:
		await physics_frame

func _run() -> void:
	for action: StringName in [&"move_forward",&"move_back",&"move_left",&"move_right",&"sprint",&"crouch",&"dash",&"jump"]:
		if not InputMap.has_action(action):
			InputMap.add_action(action)
	var world := World.new()
	root.add_child(world)
	var towers := Towers.new()
	root.add_child(towers)
	towers.setup(world)
	world.update_view(APPROACH,false)
	towers.update_view(APPROACH,true)
	var ladder := towers._live[&"basin_relay_24"].get_node("RelayLadder") as Marker3D
	var actor := Player.new()
	actor.position = APPROACH+Vector3.UP*.03
	actor.rotation.y = deg_to_rad(3.5)
	root.add_child(actor)
	await _ticks(12)
	_expect(actor.is_on_floor() and absf(actor.global_position.y-ladder.global_position.y)<.03,
		"marked Relay 24 approach is on the real apron at the foot of the ladder")
	Input.action_press(&"move_forward")
	await _ticks(10)
	_expect(not actor.is_ladder_climbing and actor.is_on_floor(),"walking away on the inside doesn't snap back onto the ladder")
	Input.action_release(&"move_forward")
	actor.relocate_player(APPROACH+Vector3.UP*.03)
	actor.rotation.y = deg_to_rad(3.5)
	await _ticks(4)
	# The recording starts while already backing across the lower apron.
	actor.velocity = Vector3(.49,0,8.18)
	Input.action_press(&"move_back")
	await _ticks(15)
	Input.action_release(&"move_back")
	await _ticks(8)
	var finish_backing := actor.global_position-ladder.global_position
	_expect(finish_backing.z>.20 and finish_backing.z<1.1 and not actor.is_ladder_climbing and actor.is_on_floor(),
		"backing across the ladder foot keeps normal momentum: %s"%finish_backing)
	Input.action_press(&"move_forward")
	await _ticks(6)
	_expect(actor.is_ladder_climbing and actor.ladder_climb_axis>.85,
		"turnaround mounts immediately with forward input; no jump or delay")
	await _ticks(23)
	Input.action_release(&"move_forward")
	_expect(actor.global_position.y>ladder.global_position.y+3.0
		and absf(actor.global_position.x-ladder.global_position.x)<.08 and absf(actor.global_position.z-ladder.global_position.z)<.08,
		"the fit still sweeps onto the actual ladder and climbs its center")
	var seen_release := false
	var saw_exit := false
	Input.action_press(&"move_forward")
	for i in 1200:
		await physics_frame
		saw_exit = saw_exit or actor.is_relay_ladder_exiting()
		if saw_exit and not actor.is_ladder_climbing and actor.is_on_floor():
			seen_release = true
			break
	Input.action_release(&"move_forward")
	var rel := actor.global_position-ladder.global_position
	_expect(seen_release and rel.z<-1.2 and absf(rel.y-float(ladder.get_meta(&"rise")))<.4,
		"holding forward throughout mounts, ascends and steps fully onto the Relay 24 summit")
	if failures==0:
		print("CRACKSHOT RELAY LADDER ENTRY PASS: recorded Relay 24 approach, climb, and solid summit dismount")
	quit(int(failures>0))
