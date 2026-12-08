extends SceneTree
const PLAYER := preload("res://scripts/player.gd")

var failures := 0

func _initialize() -> void:
	call_deferred("_check")

func _expect(description: String, result: bool) -> void:
	if not result:
		push_error(description)
		failures += 1

func _wait(frames: int) -> void:
	for _i in frames:
		await physics_frame

func _planar_speed(p: CharacterBody3D) -> float:
	return Vector2(p.velocity.x, p.velocity.z).length()

func _check() -> void:
	for action: StringName in [&"move_left", &"move_right", &"move_forward", &"move_back", &"crouch", &"jump", &"sprint"]:
		if not InputMap.has_action(action):
			InputMap.add_action(action)
	var floor := StaticBody3D.new()
	floor.position.y = -0.5
	var box := BoxShape3D.new()
	box.size = Vector3(40, 1, 440)
	var collision := CollisionShape3D.new()
	collision.shape = box
	floor.add_child(collision)
	root.add_child(floor)
	var p := PLAYER.new()
	p.position.y = 0.1
	root.add_child(p)
	p.set_movement_toggle(&"crouch", true)
	await _wait(12)

	Input.action_press(&"move_forward")
	Input.action_press(&"sprint")
	await _wait(35)
	Input.action_press(&"crouch")
	await _wait(25)
	_expect("Toggle crouch supports the entry burst without waiting for the latch", p.is_sliding and _planar_speed(p) > PLAYER.CROUCH_SPEED)
	p._tick_slide_audio()
	_expect("Sliding has a dedicated loop rather than footsteps", p._slide_audio.stream is AudioStreamWAV and p._slide_audio.stream.loop_mode==AudioStreamWAV.LOOP_FORWARD and p._slide_audio.volume_db>-30.0)
	# Control audio ticks explicitly while the real physics release occurs.
	p.set_process(false)
	var slide_gain: float = p._slide_audio.volume_db
	Input.action_release(&"crouch")
	await _wait(2)
	_expect("Releasing the slide key ends slide immediately but leaves toggle crouch latched", not p.is_sliding and p.is_crouched)
	p._tick_slide_audio(1.0/60.0)
	_expect("An ordinary release starts fading the still-audible slide voice",
		p._slide_audio.playing and p._slide_audio.volume_db<slide_gain and p._slide_audio.volume_db>-60.0)
	p._tick_slide_audio(.12)
	_expect("The slide voice is silent by the end of its short release",
		not p._slide_audio.playing and is_equal_approx(p._slide_audio.volume_db,-60.0))
	p.set_process(true)
	await _wait(40)
	_expect("After releasing slide, a still-held movement key returns to ordinary crouch pace", absf(_planar_speed(p) - PLAYER.CROUCH_SPEED) < 0.05)

	# The next tap unlatches ordinary crouching rather than resuming old momentum.
	Input.action_press(&"crouch")
	await _wait(2)
	Input.action_release(&"crouch")
	await _wait(35)
	_expect("Next crouch tap stands up and ordinary sprint resumes", p.is_sprinting and not p.is_sliding and not p.is_crouched)
	Input.action_press(&"crouch")
	await _wait(6)
	_expect("Fresh crouch press can begin a deliberate slide again", p.is_sliding)
	await _wait(280)
	_expect("A held toggle slide expires on flat ground without toggling posture or relaunching",
		not p.is_sliding and p.is_crouched and absf(_planar_speed(p)-PLAYER.CROUCH_SPEED)<.05)
	Input.action_release(&"crouch")
	await _wait(2)
	Input.action_press(&"crouch")
	await _wait(2)
	Input.action_release(&"crouch")
	await _wait(35)
	Input.action_press(&"crouch")
	await _wait(6)
	_expect("After standing and sprinting, a fresh press re-arms the slide", p.is_sliding)
	p._tick_slide_audio(1.0/60.0)
	_expect("A fresh slide is audible before opening a modal",p._slide_audio.playing)
	p.directional_input_suspended = true
	p._tick_slide_audio(1.0/60.0)
	_expect("Opening a directional modal still silences slide audio immediately",
		not p._slide_audio.playing and is_equal_approx(p._slide_audio.volume_db,-60.0))
	await _wait(36)
	_expect("Opening a directional modal brakes instead of carrying a slide across the world", not p.is_sliding and _planar_speed(p) < 0.05)
	p.directional_input_suspended = false
	await _wait(10)
	_expect("Closing a directional modal never restores a stale slide even if crouch is still pressed", not p.is_sliding)
	Input.action_release(&"crouch")
	Input.action_release(&"move_forward")
	Input.action_release(&"sprint")

	if failures == 0:
		print("CRACKSHOT SLIDE RELEASE PASS: bounded held flat slide, toggle posture, and modal cancellation")
	quit(1 if failures else 0)
