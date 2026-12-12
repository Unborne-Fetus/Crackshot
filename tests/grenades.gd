extends SceneTree

const Arsenal = preload("res://scripts/arsenal.gd")

var failures := 0
var detonations: Array[Vector3] = []

class BlastDummy extends StaticBody3D:
	var damage_received := 0.0
	func take_damage(amount: float) -> void:
		damage_received += amount

	func aim_point() -> Vector3:
		return global_position

func _blast_dummy(at: Vector3) -> BlastDummy:
	var dummy := BlastDummy.new()
	dummy.collision_layer = 2 # Same layer as live enemy bodies.
	dummy.position = at
	var collision := CollisionShape3D.new()
	var shape := BoxShape3D.new()
	shape.size = Vector3(.62,1.24,.62)
	collision.shape = shape
	dummy.add_child(collision)
	dummy.add_to_group(&"arena_enemy")
	root.add_child(dummy)
	return dummy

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

	# Published base loadouts in slot order. Gridline retains an internal
	# capacity for reset accounting, even though live fire uses heat.
	var caps: Array[int] = [16, 40, 6, 12]
	_expect(arsenal.magazines == caps, "full initial magazines")
	for slot: int in range(4):
		arsenal.select_weapon(slot)
		if slot==1:
			_expect(arsenal.get_status()["infinite_mag"] and not arsenal.reload_weapon(),"stock automatic cools instead of reloading")
			continue
		arsenal.magazines[slot] = 0
		_expect(arsenal.get_status()["capacity"] == caps[slot] and arsenal.reload_weapon(), "HUD and reload use each revised capacity")
		arsenal.tick_timers(arsenal._reload_duration+.01)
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
	_expect(arsenal.press_grenade() and arsenal.get_status()["grenade_aiming"] and arsenal.is_grenade_prepared(), "holding G begins preview immediately")
	arsenal._grenade_stow = 1.0
	arsenal._update_utility_hand(0.0)
	var grip: Node3D = arsenal._utility_hand.get_node("UtilityFieldGlove")
	var cell: Node3D = arsenal._utility_canister
	var shell: MeshInstance3D = cell.get_node("CellShell")
	var local_cell := grip.to_local(cell.global_position)
	_expect(cell.is_visible_in_tree() and absf(local_cell.x) < .034
		and local_cell.z > -.10 and local_cell.z < -.045 and local_cell.y < -.042,
		"held pulse cell sits centered on the curled side of the glove")
	_expect(shell.mesh.get_aabb().size.x < .09 and shell.mesh.get_aabb().size.y < .12,
		"held pulse shell stays within the compact hand silhouette")
	_expect(camera.to_local(cell.global_position).y > -.27
		and camera.to_local(cell.global_position).x < -.27,
		"raised pulse cell is above the lower edge and left of the aim line")
	var ammo: int = arsenal.magazines[0]
	_expect(not arsenal.request_fire() and not arsenal.fire_weapon() and not arsenal._fire_round({}) and arsenal.magazines[0] == ammo,
		"preparing a grenade blocks fresh, held-auto, and lower-level shooting")
	arsenal.tick_timers(0.29)
	_expect(not arsenal.request_fire() and arsenal.magazines[0] == ammo,
		"a held grenade never fires or queues a shot, even if G is held longer")
	_expect(arsenal.release_grenade_input() and arsenal._grenades.size() == 1 and not arsenal.is_grenade_prepared(),
		"deliberate hold-release always throws immediately and clears the fire lock")
	_expect(not arsenal.press_grenade() and arsenal.fire_weapon() and arsenal.magazines[0] == ammo - 1,
		"fire is immediately available once the grenade leaves; a failed cooldown press does not soft-lock firing")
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
	_expect(arsenal.is_grenade_prepared() and not arsenal.request_fire() and not arsenal.fire_weapon() and arsenal.magazines[0] == caps[0],
		"waiting for the second tap still holds the grenade and prevents firing")
	arsenal.tick_timers(0.10)
	_expect(arsenal.press_grenade() and arsenal._grenades.size() == 1 and arsenal._grenades[0].get("roll", false),
		"second press promptly launches one roll")
	_expect(not arsenal.is_grenade_prepared() and arsenal.fire_weapon(), "throwing the roll lets the gun fire without waiting for the fuse")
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
	_expect(arsenal.roll_grenade(), "stationary control roll launches")
	arsenal._tick_grenades(0.20)
	var stationary_roll: Node3D = arsenal._grenades[0]["mesh"]
	var stationary_path: Vector3 = stationary_roll.global_position
	arsenal.reset_arsenal()
	var sprint_and_strafe := Vector3(4.25, 3.50, -7.0)
	actor.velocity = sprint_and_strafe
	_expect(arsenal.roll_grenade(), "moving roll launches while sprinting or strafing")
	var moving: Dictionary = arsenal._grenades[0]
	var expected_velocity := Vector3(4.25, 0, -Arsenal.GRENADE_ROLL_SPEED - 7.0)
	_expect(Vector3(moving["direction"]).is_equal_approx(expected_velocity.normalized())
		and is_equal_approx(float(moving["roll_speed"]), expected_velocity.length()),
		"roll carries full planar forward and side momentum, but no vertical speed")
	arsenal._tick_grenades(0.20)
	var moving_roll: Node3D = moving["mesh"]
	_expect(moving_roll.global_position.x > stationary_path.x + 0.65
		and moving_roll.global_position.z < stationary_path.z - 1.1
		and is_equal_approx(moving_roll.global_position.y, Arsenal.GRENADE_ROLL_HEIGHT)
		and actor.velocity.is_equal_approx(sprint_and_strafe),
		"actual roll travels farther in the inherited direction while the player's movement is untouched")
	actor.velocity = Vector3.ZERO

	arsenal.reset_arsenal()
	arsenal.select_weapon(1)
	_expect(not arsenal.request_fire() and arsenal._pending_fire_remaining > 0.0,
		"a shot can be buffered normally during equipping")
	_expect(arsenal.press_grenade() and arsenal._pending_fire_remaining == 0.0,
		"pressing G clears a shot that was already buffered")
	arsenal.tick_timers(0.18)
	_expect(arsenal.magazines[1] == caps[1] and not arsenal.fire_weapon(),
		"no delayed automatic shot slips through the grenade lock")
	_expect(arsenal.release_grenade_input() and arsenal.magazines[1] == caps[1],
		"throwing does not replay blocked shots")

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
	_expect(not arsenal.is_grenade_prepared() and arsenal.fire_weapon(), "single tap restores fire only once its delayed throw actually happens")
	# The outer enemy is in a straight line behind two live enemy bodies.
	# Compare with its solo damage, an equal-radius neighbor and solid cover.
	var blast := Vector3(0,1.0,-20)
	var back := _blast_dummy(blast+Vector3(0,0,-3.3))
	await physics_frame
	await physics_frame
	arsenal._explode(blast)
	var solo_damage := back.damage_received
	back.damage_received = 0.0
	var front := _blast_dummy(blast+Vector3(0,0,-1.1))
	var middle := _blast_dummy(blast+Vector3(0,0,-2.2))
	var side := _blast_dummy(blast+Vector3(3.3,0,0))
	side.add_to_group(&"basin_fauna") # A duplicated group member still receives one hit.
	var covered := _blast_dummy(blast+Vector3(-3.3,0,0))
	var outside := _blast_dummy(blast+Vector3(0,0,4.8))
	_box(blast+Vector3(-1.25,0,0),Vector3(.28,2,1.45))
	await physics_frame
	await physics_frame
	arsenal._explode(blast)
	_expect(is_equal_approx(solo_damage,105.75) and is_equal_approx(back.damage_received,solo_damage)
		and is_equal_approx(side.damage_received,solo_damage),
		"splash at equal distance is unchanged when enemies line up; each receives one full independent hit")
	_expect(front.damage_received>middle.damage_received and middle.damage_received>back.damage_received,
		"distance falloff applies independently to every in-range enemy")
	_expect(covered.damage_received==0.0 and outside.damage_received==0.0,
		"solid cover and the edge of the blast still protect enemies")

	# Double the same-height footprint without changing its inner effect or
	# widening the separate earned tool that shares the underlying helper.
	var wider := Vector3(0,1,-42)
	var inner := _blast_dummy(wider+Vector3(0,0,3.3))
	var expanded := _blast_dummy(wider+Vector3(5.8,0,0))
	var screened := _blast_dummy(wider+Vector3(-5.8,0,0))
	var beyond := _blast_dummy(wider+Vector3(0,0,-6.35))
	_box(wider+Vector3(-2.4,0,0),Vector3(.28,2,1.45))
	await physics_frame
	await physics_frame
	arsenal._explode(wider)
	var prior_inner := inner.damage_received
	_expect(prior_inner>0.0 and expanded.damage_received==0.0,"other shared effects keep their original footprint")
	inner.damage_received = 0.0
	arsenal._detonate_grenade({},wider)
	_expect(is_equal_approx(inner.damage_received,prior_inner),"the original inner effect stays unchanged")
	_expect(expanded.damage_received>0.0 and expanded.damage_received<76.0 and beyond.damage_received==0.0,
		"only the detonation reaches the expanded outer band, with a soft edge")
	_expect(screened.damage_received==0.0,"solid cover still blocks the expanded effect")

	if failures == 0:
		print("CRACKSHOT GRENADE PASS: new magazines, extended preview, momentum-preserving rolls, fire lock before release, wall impact, cancellation, and independent crowd damage")
	quit(0 if failures == 0 else 1)
