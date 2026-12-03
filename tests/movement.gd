extends SceneTree
const PLAYER = preload("res://scripts/player.gd")
var failed := 0
func _initialize() -> void:
	call_deferred("check")
func fixture(at: Vector3, size: Vector3) -> void:
	var f := StaticBody3D.new()
	var c := CollisionShape3D.new()
	var b := BoxShape3D.new()
	b.size = size
	c.shape = b
	f.add_child(c)
	f.position = at
	root.add_child(f)
func expect(report: String, yes: bool) -> void:
	print(report, " ", "PASS" if yes else "FAIL")
	if not yes:
		failed += 1
func check() -> void:
	for a in ["move_left", "move_right", "move_forward", "move_back", "crouch", "jump", "sprint"]:
		InputMap.add_action(a)
	fixture(Vector3(0,-0.5,0), Vector3(100,1,100))
	# Closet begins just ahead of initial position but within a short slide step.
	fixture(Vector3(0,1.27,-17.8), Vector3(7,0.1,2))
	var p = PLAYER.new()
	p.position = Vector3(0,0.1,0)
	root.add_child(p)
	for i in 25:
		await physics_frame
	Input.action_press("move_forward")
	Input.action_press("sprint")
	for i in 180:
		if p.global_position.z <= -16.32:
			break
		await physics_frame
	expect("sprint reaches the overhang fixture", p.global_position.z <= -16.32)
	Input.action_press("crouch")
	var tallest := 0.0
	for i in 7:
		await physics_frame
		if p.global_position.z < -16.8:
			tallest = maxf(tallest, p.camera.global_position.y)
	expect("slide into low overhang keeps camera below underside (%f)" % tallest, tallest > 0.1 and tallest < 1.22)
	Input.action_release("crouch")
	Input.action_release("sprint")
	Input.action_release("move_forward")

	p.reset_player(Vector3(10,0.1,0))
	for i in 25:
		await physics_frame
	Input.action_press("jump")
	for i in 4:
		await physics_frame
	Input.action_release("jump")
	for i in 100:
		if p.velocity.y <= -4.0 and p.global_position.y <= 0.43:
			break
		await physics_frame
	expect("jump descends to the grounded buffer fixture", p.velocity.y <= -4.0 and p.global_position.y <= 0.43)
	await process_frame
	Input.action_press("jump")
	await physics_frame
	await physics_frame
	Input.action_release("jump")
	p.active = false
	for i in 16:
		await physics_frame
	p.active = true
	var launched := false
	for i in 22:
		await physics_frame
		if p.velocity.y > 2.0:
			launched = true
	expect("pre-pause jump edge does not launch on resume", not launched)
	if failed == 0:
		print("CRACKSHOT MOVEMENT PASS: low camera clearance and paused jump input")
	quit(0 if failed == 0 else 1)
