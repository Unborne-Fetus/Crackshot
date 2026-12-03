extends SceneTree

const Arsenal = preload("res://scripts/arsenal.gd")

var failures := 0
var detonations: Array[Vector3] = []

func _initialize() -> void:
	call_deferred("_run")

func _expect(condition: bool, message: String) -> void:
	if not condition:
		failures += 1
		printerr("CRACKSHOT GRENADE FAIL: ", message)

func _box(at: Vector3, size: Vector3) -> StaticBody3D:
	var body := StaticBody3D.new()
	var collision := CollisionShape3D.new()
	var box := BoxShape3D.new()
	box.size = size
	collision.shape = box
	body.add_child(collision)
	body.position = at
	root.add_child(body)
	return body

func _run() -> void:
	var actor := CharacterBody3D.new()
	var camera := Camera3D.new()
	var arsenal := Arsenal.new()
	root.add_child(actor)
	actor.add_child(camera)
	camera.position = Vector3(0, 1.55, 0)
	camera.current = true
	root.add_child(arsenal)
	arsenal.setup(actor, camera)
	arsenal.set_physics_process(false)
	_box(Vector3(0, -0.5, -24), Vector3(24, 1, 60))
	await physics_frame
	await physics_frame
	arsenal.grenade_detonated.connect(func(point: Vector3): detonations.append(point))

	var caps: Array[int] = [8, 40, 16, 6]
	_expect(arsenal.magazines == caps, "full initial magazines")
	for slot: int in range(4):
		arsenal.select_weapon(slot)
		arsenal.magazines[slot] = 0
		_expect(arsenal.get_status()["capacity"] == caps[slot] and arsenal.reload_weapon(), "HUD and reload use each revised capacity")
		arsenal.tick_timers(1.2)
		_expect(arsenal.magazines[slot] == caps[slot], "infinite reserve reload restores new capacity")
	arsenal.reset_arsenal()
	_expect(arsenal.magazines == caps, "reset restores revised capacities")

	var prediction: Dictionary = arsenal.get_grenade_prediction()
	var points: PackedVector3Array = prediction["points"]
	var endpoint: Vector3 = points[points.size() - 1]
	var launch: Dictionary = arsenal._grenade_launch()
	var previous_range: float = 22.5 * ((1.25 + sqrt(1.25 * 1.25 + 32.0 * 1.55)) / 16.0)
	_expect(prediction["has_impact"] and is_equal_approx(Vector3(launch["velocity"]).z, -33.75)
		and absf((Vector3(launch["origin"]).z - endpoint.z) / previous_range - 1.5) < 0.01, "throw goes 1.5x farther without changing time aloft")
	_expect(arsenal.press_grenade() and arsenal.get_status()["grenade_aiming"], "holding G begins preview immediately")
	arsenal.tick_timers(0.29)
	_expect(arsenal.release_grenade_input() and arsenal._grenades.size() == 1, "deliberate hold-release always throws immediately")
	for i: int in range(180):
		arsenal._tick_grenades(Arsenal.GRENADE_STEP)
		if not detonations.is_empty():
			break
	_expect(detonations.size() == 1 and detonations[0].is_equal_approx(endpoint), "extended preview and actual throw match")
	arsenal.reset_arsenal()

	var wall := _box(Vector3(0, 0.45, -3), Vector3(3, 0.9, 0.2))
	await physics_frame
	await physics_frame
	_expect(arsenal.press_grenade(), "first rapid tap presses")
	arsenal.tick_timers(0.06)
	_expect(not arsenal.release_grenade_input() and arsenal.get_status()["grenade_pending"] and arsenal._grenades.is_empty(),
		"first quick release waits instead of accidentally launching")
	arsenal.tick_timers(0.10)
	_expect(arsenal.press_grenade() and arsenal._grenades.size() == 1 and arsenal._grenades[0].get("roll", false),
		"second press promptly launches one roll")
	_expect(not arsenal.release_grenade_input() and not arsenal.press_grenade(), "second release and further presses don't double-launch")
	arsenal._tick_grenades(0.12)
	var rolling: Node3D = arsenal._grenades[0]["mesh"]
	_expect(is_equal_approx(rolling.global_position.y, Arsenal.GRENADE_ROLL_HEIGHT) and rolling.global_position.z < -1.0,
		"grenade stays close to the actual floor and rolls forward")
	arsenal._tick_grenades(0.34)
	_expect(detonations.size() == 2 and absf(detonations[1].z + 2.9) < 0.025 and arsenal._grenades.is_empty(),
		"rolling grenade detonates once on cover instead of gluing to the wall")
	wall.queue_free()
	await physics_frame
	await physics_frame

	arsenal.reset_arsenal()
	_expect(arsenal.roll_grenade(), "clear ground roll starts")
	arsenal._tick_grenades(1.15)
	_expect(detonations.size() == 3 and detonations[2].z < -8.0 and arsenal._grenades.is_empty(),
		"open ground roll travels, then expires on a short fuse")

	arsenal.reset_arsenal()
	arsenal.press_grenade()
	arsenal.tick_timers(0.05)
	arsenal.release_grenade_input()
	arsenal.input_suspended = true
	arsenal.input_suspended = false
	arsenal.tick_timers(0.50)
	_expect(arsenal._grenades.is_empty() and not arsenal.get_status()["grenade_pending"], "wheel cancels a pending single tap")
	arsenal.press_grenade()
	arsenal.active = false
	arsenal.active = true
	_expect(not arsenal.release_grenade_input() and not arsenal.get_status()["grenade_aiming"], "pause cancels a held grenade")
	arsenal.press_grenade()
	arsenal.tick_timers(0.05)
	arsenal.release_grenade_input()
	arsenal.tick_timers(0.26)
	_expect(arsenal._grenades.size() == 1 and not arsenal._grenades[0].get("roll", false),
		"single quick tap throws after its double-tap window")
	if failures == 0:
		print("CRACKSHOT GRENADE PASS: new magazines, extended preview, double-tap ground roll, wall impact, fuse, pause/wheel cancellation")
	quit(0 if failures == 0 else 1)
