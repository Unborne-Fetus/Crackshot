extends SceneTree

const World = preload("res://scripts/open_world.gd")
const Player = preload("res://scripts/player.gd")
# Ghostlight's recording marker: x=-65.41, outside its north perimeter.
const APPROACH := Vector3(-65.41,55.50,-6776.43)
const BESIDE_BAY := Vector3(-60.0,55.50,-6776.43)
var failures := 0

func _initialize() -> void:
	call_deferred("_run")

func expect(ok: bool, label: String) -> void:
	if not ok:
		failures += 1
		printerr("FORTRESS MANTLE FAIL: ",label)

func _climb(at: Vector3) -> Dictionary:
	var actor := Player.new()
	actor.position = at
	actor.rotation.y = PI
	root.add_child(actor)
	Input.action_press(&"move_forward")
	Input.action_press(&"jump")
	var climbed := false
	var mantled := false
	var highest := at.y
	for frame in 150:
		await physics_frame
		climbed = climbed or actor.is_wall_climbing
		highest = maxf(highest,actor.position.y)
		mantled = mantled or actor.is_mantling
		if mantled and actor.is_on_floor():
			break
	Input.action_release(&"jump")
	Input.action_release(&"move_forward")
	var result := {"climbed":climbed,"mantled":mantled,"grounded":actor.is_on_floor(),
		"highest":highest,"position":actor.position}
	actor.queue_free()
	await physics_frame
	return result

func _run() -> void:
	for action: StringName in [&"move_forward",&"move_back",&"move_left",&"move_right",&"sprint",&"crouch",&"dash",&"jump"]:
		if not InputMap.has_action(action):
			InputMap.add_action(action)
	var world := World.new()
	root.add_child(world)
	world.update_view(APPROACH,false)
	for frame in 7:
		await physics_frame
	var entered := await _climb(APPROACH)
	expect(entered.climbed and entered.mantled and entered.grounded
		and entered.position.y>63.5 and entered.position.z>APPROACH.z+.75,
		"recorded approach crests the wall and stands on the catwalk: %s"%[entered])
	var stopped := await _climb(BESIDE_BAY)
	expect(stopped.climbed and not stopped.mantled and stopped.highest<entered.highest-.95,
		"adjacent solid catwalk overhang still stops a blind climb: %s"%[stopped])
	if failures==0:
		print("FORTRESS MANTLE PASS: Ghostlight recording approach crests a marked bay while the neighbouring solid overhang still blocks climbing")
	quit(int(failures>0))
