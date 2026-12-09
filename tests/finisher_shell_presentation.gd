extends SceneTree

const Arsenal := preload("res://scripts/arsenal.gd")
const Player := preload("res://scripts/player.gd")
const Enemy := preload("res://scripts/enemy.gd")
var failures := 0

func _initialize() -> void:
	call_deferred("_run")

func _check(condition: bool, issue: String) -> void:
	if not condition:
		failures += 1
		printerr("CRACKSHOT SHELL PRESENTATION FAIL: ", issue)

func _run() -> void:
	var setting := WorldEnvironment.new()
	setting.environment = Environment.new()
	setting.environment.background_mode = Environment.BG_COLOR
	setting.environment.background_color = Color("#405061")
	setting.environment.ambient_light_source = Environment.AMBIENT_SOURCE_COLOR
	setting.environment.ambient_light_color = Color("#c3d2f4")
	setting.environment.ambient_light_energy = 0.8
	root.add_child(setting)
	var key := DirectionalLight3D.new()
	key.rotation_degrees = Vector3(-51, -28, 0)
	root.add_child(key)
	var plane := MeshInstance3D.new()
	plane.mesh = PlaneMesh.new()
	plane.mesh.size = Vector2(50, 50)
	root.add_child(plane)

	var player := Player.new()
	root.add_child(player)
	player.set_physics_process(false)
	var gun := Arsenal.new()
	root.add_child(gun)
	gun.setup(player, player.camera)
	gun.set_physics_process(false)
	gun.set_process(false)
	var foe := Enemy.new()
	foe.position = Vector3(0, 0.01, -1.4)
	foe.rotation.y = -0.65
	root.add_child(foe)
	foe.active = false
	foe.phase = 2.3
	foe._pose_motion(.89, true, Vector2(.57, -.78))
	await physics_frame
	await physics_frame
	var stride := foe.leg_left.transform
	var entering_arm := foe._arms[1].quaternion
	var original_yaw := foe._visual_root.global_rotation.y
	gun.magazines[2] = 0
	var ammo := gun.magazines.duplicate()
	var before: float = foe.health
	_check(gun.melee_attack(), "actual close-range input starts the fixture")
	player.camera.make_current()
	var previous := stride
	var output_dir := OS.get_environment("CRACKSHOT_SHELL_CAPTURE")
	for frame: int in range(1, 84):
		gun.tick_timers(1.0/60.0)
		gun._process(1.0/60.0)
		if frame == 1:
			_check(previous.basis.get_rotation_quaternion().angle_to(foe.leg_left.quaternion) < 0.025 and absf(angle_difference(original_yaw, foe._visual_root.global_rotation.y)) < 0.02, "first frame carries the moving rig and visible bearing")
		if frame == 14:
			_check(entering_arm.angle_to(foe._arms[1].quaternion) > .10, "the shell reacts and plants before contact instead of holding the entry pose")
		if frame == 43:
			_check(foe.health == before, "timing and pre-contact health are unchanged")
		if frame == 47:
			_check(foe.health == 0.0, "the established contact still resolves")
		if frame <= 73:
			_check(previous.basis.get_rotation_quaternion().angle_to(foe.leg_left.quaternion) < .20, "leg draw has no per-frame snap at sample %d" % frame)
		previous = foe.leg_left.transform
		if not output_dir.is_empty() and DisplayServer.get_name() != "headless":
			await RenderingServer.frame_post_draw
			var image := root.get_texture().get_image()
			if image.save_png(output_dir.path_join("f%03d.png" % frame)) != OK:
				_check(false, "first person frame capture")
				break
	_check(not gun.is_melee_active() and not player._finisher_locked and not foe.visible, "full playback releases the camera and cleans up the retired shell")
	_check(gun.magazines == ammo, "playback does not change inventory")
	gun.tick_timers(1.0)
	foe.reset_enemy()
	foe.active = false
	player.relocate_player(Vector3.ZERO)
	await physics_frame
	await physics_frame
	_check(gun.melee_attack(), "a fresh playback begins after reset")
	gun.tick_timers(.2)
	gun.cancel_finisher()
	_check(foe.health == before and not player._finisher_locked and foe._visual_root.transform.is_equal_approx(Transform3D.IDENTITY), "cancel restores the display and adds no contact")
	if failures == 0:
		print("CRACKSHOT SHELL PRESENTATION PASS: first-person live entry, carried stride and bearing, planting, unchanged contact, cleanup, cancellation")
	for child in root.get_children():
		child.queue_free()
	await process_frame
	await create_timer(.36, true, false, true).timeout
	quit(int(failures > 0))
