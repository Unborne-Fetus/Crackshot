extends SceneTree

const GAME := preload("res://main.tscn")
const POSE := preload("res://scripts/climb_pose.gd")
var failures := 0

func _initialize() -> void:
	call_deferred("_run")

func check(ok: bool, what: String) -> void:
	if not ok:
		failures += 1
		printerr("CRACKSHOT PLAYER FEEL FAIL: ",what)

func _run() -> void:
	var game = GAME.instantiate()
	root.add_child(game)
	await process_frame
	var player = game.player
	var feedback = game.damage_feedback
	var arsenal = game.arsenal
	player.active = true
	var bearing_world: Vector3 = player.global_position+player.global_basis.x*6.0
	player.take_damage_from(18.0,bearing_world)
	check(is_equal_approx(player.health,82.0) and feedback.pulse>.70 and feedback.bearings.size()==1,"real wound changes health, meter and red rim")
	check(game.health_bar.value==82.0 and (feedback.bearings[0].dir as Vector2).x>.95,"real right-side hit draws a right bearing")
	var front_world: Vector3 = player.global_position-player.global_basis.z*6.0
	player.take_damage_from(10.0,front_world)
	check(feedback.bearings.size()==2 and (feedback.bearings[-1].dir as Vector2).y<-.95,"independent bearing points toward a front hit")
	player.shield_remaining = 1.0
	player.take_damage_from(100.0,bearing_world)
	check(player.health==72.0 and feedback.bearings.size()==2,"blocked hits do not show false damage")
	player.shield_remaining = 0.0
	feedback.tick(.65)
	check(is_zero_approx(feedback.pulse) and feedback.bearings.is_empty(),"damage pulse and directional cues expire")
	player.take_damage(45.0)
	check(game.health_bar.value==27.0 and feedback.life==27.0 and feedback.bearings.is_empty(),"unknown source still flashes and persistent critical health is explicit")
	for ladder: bool in [false,true]:
		var left_start := POSE.sample(-1.0,0.0,ladder,false)
		var right_start := POSE.sample(1.0,0.0,ladder,false)
		var left_next := POSE.sample(-1.0,.42,ladder,false)
		check((left_start.at as Vector3).distance_to(left_next.at) > .49,"arm actually reaches and pulls across the cycle")
		check(float(right_start.planted)>.55 and float(left_start.planted)<.2,"the left and right hands support in staggered phases")
		check((left_start.at as Vector3).distance_to(POSE.sample(-1.0,.9999,ladder,false).at)<.015,"climb cycle does not pop at wrap")
	check((POSE.sample(-1.0,.42,true,false).at as Vector3).distance_to(POSE.sample(-1.0,.42,false,false).at)>.13,"ladder and wall use different hand placements")
	arsenal.active = true
	player.is_ladder_climbing = true
	player.ladder_climb_axis = 1.0
	var before := int(arsenal.magazines[arsenal.slot])
	for i in 8:
		arsenal._process(.016)
	check(not arsenal._view.visible and arsenal._grab_glove.visible and arsenal._melee_palm.visible,"connected player climb state replaces weapon with both visible animated hands")
	check(not arsenal.fire_weapon() and before==arsenal.magazines[arsenal.slot],"hands cannot fire the stowed weapon")
	player.is_ladder_climbing = false
	for i in 12:
		arsenal._process(.016)
	check(arsenal._view.visible and not arsenal._grab_glove.visible,"hands clear and armed view returns when climbing ends")

	# Sample the actual first-person handoff on both sides of wall contact,
	# not just the cycle with the carried rig already hidden.
	for i in 45:
		arsenal._process(.016)
	var held_y: float = arsenal._view.position.y
	var idle_wrist := Quaternion.IDENTITY
	player.is_wall_climbing = true
	arsenal._process(.016)
	check(arsenal._view.visible and arsenal._view.position.y<held_y-.01,
		"the held rig starts lowering on the very first wall-climb frame")
	for hand: Node3D in [arsenal._grab_glove,arsenal._melee_palm]:
		check(hand.visible and hand.quaternion.angle_to(idle_wrist) < .19,
			"both wrists ease in from the lowered pose instead of snapping to full reach")
	for i in 7:
		arsenal._process(.016)
	check(not arsenal._view.visible and arsenal._grab_glove.visible and arsenal._melee_palm.visible,
		"the carried rig is fully stowed once both wall hands take over")
	player.is_wall_climbing = false
	arsenal._process(.016)
	check(arsenal._view.visible and arsenal._view.position.y<held_y-.30,
		"wall release reveals the held rig below its ready position, not instantly at aim")
	for i in 5:
		arsenal._process(.016)
	for hand: Node3D in [arsenal._grab_glove,arsenal._melee_palm]:
		check(hand.visible and hand.quaternion.angle_to(idle_wrist) < .19,
			"both wrists ease back out before disappearing")
	for i in 39:
		arsenal._process(.016)
	check(arsenal._view.visible and not arsenal._grab_glove.visible and not arsenal._melee_palm.visible
		and is_equal_approx(arsenal._view.position.y,held_y),
		"both climb hands disappear and the held rig settles back to its original pose")
	if failures==0:
		print("CRACKSHOT PLAYER FEEL PASS: directional combat feedback, clear health, two visible climb cycles, weapon restoration")
	game.queue_free()
	await process_frame
	quit(0 if failures==0 else 1)
