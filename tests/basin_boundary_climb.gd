extends SceneTree
const World = preload("res://scripts/open_world.gd")
const Player = preload("res://scripts/player.gd")
var failures := 0

func _initialize() -> void:
	call_deferred("_run")

func expect(result: bool, label: String) -> void:
	if not result:
		failures += 1
		printerr("BASIN BOUNDARY FAIL: ",label)

func _run() -> void:
	for key: StringName in [&"move_left",&"move_right",&"move_forward",&"move_back",&"sprint",&"crouch",&"jump",&"dash"]:
		if not InputMap.has_action(key):
			InputMap.add_action(key)
	var world := World.new()
	root.add_child(world)
	var edge := World.NORTH-World.SIDE_METERS
	var at := Vector3(-1384.06,0,edge+1.15)
	world.update_view(at,false)
	at.y = world._rendered_height(world._map(at))+.035
	var rider := Player.new()
	rider.position = at
	root.add_child(rider)
	for frame in 21:
		await physics_frame
	var ground := rider.global_position.y
	Input.action_press(&"move_forward")
	for frame in 18:
		await physics_frame
	var touching := rider.global_position.z
	Input.action_press(&"jump")
	var highest := ground
	var climbed := false
	for frame in 95:
		await physics_frame
		highest = maxf(highest,rider.global_position.y)
		climbed = climbed or rider.is_wall_climbing
	Input.action_release(&"jump")
	Input.action_release(&"move_forward")
	expect(absf(touching-edge)<1.1 and rider.global_position.z>edge+.50,"the invisible world limit still blocks horizontal movement")
	expect(not climbed and highest-ground<2.15,"the invisible limit cannot be climbed (rise %.2f m)"%[highest-ground])
	if failures==0:
		print("CRACKSHOT BASIN BOUNDARY PASS: the marked map edge blocks movement without becoming a climbable wall")
	quit(0 if failures==0 else 1)
