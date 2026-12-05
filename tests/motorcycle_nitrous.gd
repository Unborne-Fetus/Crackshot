extends SceneTree
const Rider := preload("res://scripts/player.gd")
var bad := 0

func _initialize() -> void:
	call_deferred("_run")

func check(ok: bool,label: String) -> void:
	if not ok:
		bad+=1
		printerr("NITROUS FAIL: "+label)

func frames(amount: int) -> void:
	for i in amount:
		await physics_frame

func _run() -> void:
	for key: StringName in [&"move_forward",&"move_back",&"move_left",&"move_right",&"jump",&"sprint",&"crouch",&"dash"]:
		if not InputMap.has_action(key):
			InputMap.add_action(key)
	var ground := StaticBody3D.new()
	var fixture := CollisionShape3D.new()
	var pad := BoxShape3D.new()
	pad.size=Vector3(1800,1,2800)
	fixture.shape=pad
	ground.add_child(fixture)
	ground.position.y=-.5
	root.add_child(ground)
	var rider := Rider.new()
	root.add_child(rider)
	await frames(10)
	rider._set_motorcycle_active(true)
	Input.action_press(&"move_forward")
	await frames(280)
	check(absf(rider.motorcycle_speed()-Rider.MOTORCYCLE_SPEED)<.08,"drive still caps at exactly 160 mph without Shift")
	var flat := rider.motorcycle_speed()
	Input.action_press(&"sprint")
	await frames(2)
	check(rider.is_motorcycle_boosting() and rider.motorcycle_speed()>flat and rider.motorcycle_speed()-flat<.95,"first two boost frames accelerate rather than snap")
	await frames(80)
	check(absf(rider.motorcycle_speed()-Rider.MOTORCYCLE_NITROUS_SPEED)<.10 and rider.motorcycle_nitrous_fraction()<.70,"boost reaches 184 mph and drains its charge")
	Input.action_release(&"sprint")
	var before := rider.motorcycle_speed()
	await frames(2)
	check(not rider.is_motorcycle_boosting() and rider.motorcycle_speed()<before and before-rider.motorcycle_speed()<.40,"boost release coasts instead of snapping down")
	await frames(30)
	check(rider.motorcycle_nitrous_fraction()>.70,"released boost recharges while riding")
	Input.action_press(&"sprint")
	await frames(225)
	check(not rider.is_motorcycle_boosting() and rider.motorcycle_nitrous_fraction()<=.001,"holding an exhausted boost cannot auto-recharge")
	Input.action_release(&"move_forward")
	Input.action_release(&"sprint")
	await frames(60)
	check(rider.motorcycle_nitrous_fraction()>.11,"recharge starts when Shift is released")
	Input.action_press(&"move_back")
	Input.action_press(&"sprint")
	var start:=rider.motorcycle_nitrous_fraction()
	await frames(220)
	check(not rider.is_motorcycle_boosting() and is_equal_approx(start,rider.motorcycle_nitrous_fraction()),"braking and reverse never spend nitrous")
	check(absf(rider.motorcycle_speed()-Rider.MOTORCYCLE_REVERSE_SPEED)<.1,"reverse keeps the original speed limit")
	Input.action_release(&"move_back")
	Input.action_release(&"sprint")
	rider._set_motorcycle_active(false)
	rider._set_motorcycle_active(true)
	check(is_equal_approx(start,rider.motorcycle_nitrous_fraction()),"dismounting and remounting do not grant extra charge")
	rider.traversal_mode = &"motorcycle"
	Input.action_press(&"move_forward")
	await frames(360)
	var exit_velocity := rider.velocity
	check(rider.use_traversal() and not rider.motorcycle_active and rider.velocity.is_equal_approx(exit_velocity),
		"deliberate high-speed dismount carries exact world momentum")
	await frames(2)
	var planar := Vector2(rider.velocity.x,rider.velocity.z).length()
	check(planar>60.0 and planar<Vector2(exit_velocity.x,exit_velocity.z).length(),
		"the first walking ticks brake smoothly instead of snapping to walking speed")
	Input.action_release(&"move_forward")
	rider.reset_player(Vector3.ZERO)
	check(not rider.is_motorcycle_boosting() and rider.motorcycle_nitrous_fraction()==1.0 and not rider.motorcycle_active,"new life clears boost state and restores charge")
	if bad==0:
		print("CRACKSHOT MOTORCYCLE NITROUS PASS: unchanged 160 mph base, 184 mph hold boost, smooth recovery, finite recharge and reverse safety")
	quit(int(bad>0))
