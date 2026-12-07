extends SceneTree

const Arsenal = preload("res://scripts/arsenal.gd")
var failures := 0

class Fixture extends StaticBody3D:
	var damage := 0.0
	func take_damage(amount: float) -> void:
		damage += amount

func _initialize() -> void:
	call_deferred("_run")

func check(ok: bool, label: String) -> void:
	if not ok:
		failures += 1
		printerr("CRACKSHOT SUPER CONVERSIONS FAIL: ",label)

func activate_on(gun: Arsenal, next_slot: int) -> void:
	gun.tick_timers(gun.super_remaining+Arsenal.SUPER_REVERT_TIME+.06)
	gun.select_weapon(next_slot)
	gun.tick_timers(.15)
	gun.super_charge = 100
	check(gun.slot==next_slot and gun.activate_super(),"selected slot activates after the previous Super expires")

func _run() -> void:
	var actor := CharacterBody3D.new()
	root.add_child(actor)
	var camera := Camera3D.new()
	actor.add_child(camera)
	camera.current = true
	var arsenal := Arsenal.new()
	root.add_child(arsenal)
	arsenal.setup(actor,camera)
	arsenal.set_physics_process(false)
	arsenal.set_process(false)
	var witness := Fixture.new()
	witness.collision_layer = 2
	witness.position.z = -7.0
	var volume := CollisionShape3D.new()
	var block := BoxShape3D.new()
	block.size = Vector3(3.0,3.0,1.0)
	volume.shape = block
	witness.add_child(volume)
	root.add_child(witness)
	await physics_frame
	await physics_frame

	arsenal.select_weapon(2)
	arsenal.tick_timers(0.15)
	arsenal.super_charge = 100  # Isolated weapon transformation fixture.
	check(arsenal.activate_super(),"one earned six-second window starts on the pistol")
	arsenal._process(Arsenal.SUPER_DEPLOY_TIME+0.05)
	check(arsenal.sidearm_time_stop_active() and int(arsenal.get_status().capacity)==6,
		"charged sidearm engages the time stop without changing its six-round capacity")
	var ammo: int = arsenal.magazines[2]
	for turn in 3:
		var prior := witness.damage
		check(arsenal.fire_weapon() and is_equal_approx(witness.damage-prior,31.0),
			"each manual sidearm trigger sends one ordinary shot")
		check(arsenal._shot_visuals.back().side==0 and arsenal.magazines[2]==ammo-turn-1,
			"time stop remains one-handed and spends one ordinary round")
		arsenal.tick_timers(float(Arsenal.WEAPONS[2].interval)+.001)

	activate_on(arsenal,1)
	arsenal.tick_timers(0.14)
	check(arsenal.get_status().coolant,"the automatic's own Super enables coolant")
	for turn in 25:
		var prior := witness.damage
		check(arsenal.fire_weapon() and is_equal_approx(witness.damage-prior,23.0),
			"uninterrupted coolant fire retains baseline output")
		arsenal.tick_timers(float(Arsenal.WEAPONS[1].interval)+.001)
	check(arsenal.get_status().heat==0.0 and not arsenal.get_status().overheated and arsenal.magazines[1]==40,
		"long enough to normally overheat, coolant remains at zero heat without consuming a mag")

	arsenal.magazines[3] = 3
	activate_on(arsenal,3)
	var before := witness.damage
	check(arsenal.get_status().capacity==12 and arsenal.get_status().magazine==12 and not arsenal.request_fire()
		and arsenal._pending_fire_remaining>0.0,"rifle Super activates a fresh 12-round mag and buffers a trigger during conversion")
	var rifle_window := Arsenal.HEAVY_CONVERSION_TIME*Arsenal.RIFLE_FIRE_READY
	arsenal.tick_timers(rifle_window-.012)
	check(arsenal.get_status().magazine==12 and is_equal_approx(witness.damage,before)
		and not arsenal.fire_weapon(),"no bullet leaves the sniper when its replacement magazine is not seated")
	arsenal.tick_timers(.013)
	check(is_equal_approx(witness.damage-before,174.0) and arsenal.get_status().magazine==11 and arsenal.magazines[3]==3,
		"converted torso hit is 1.5x, spending one converted round only")
	arsenal.tick_timers(.405)
	check(not arsenal.fire_weapon(),"super sniper still rejects a shot just short of half interval")
	arsenal.tick_timers(.006)
	check(arsenal.fire_weapon() and arsenal.get_status().magazine==10,"super sniper fires immediately after the 0.41s interval")
	arsenal.select_weapon(0)
	check(arsenal.slot==3,"rifle Super prevents switching slots")
	arsenal.tick_timers(.51)
	check(arsenal.get_status().magazine==10 and arsenal.magazines[3]==3,
		"blocked switches cannot refill the Super mag, and the ordinary mag is untouched")
	check(arsenal.reload_weapon(),"super sniper can perform a standard timed reload without reserve ammo")
	arsenal.tick_timers(1.05)
	check(arsenal.get_status().magazine==12 and arsenal.magazines[3]==3,
		"reloading a super only refills its own magazine")
	check(arsenal.fire_weapon(),"temporary rifle is ready after its own reload")
	arsenal.tick_timers(arsenal.super_remaining-.10)
	check(arsenal.reload_weapon(),"last-moment temporary reload starts without modifying stock")
	arsenal.tick_timers(.15)
	check(not arsenal.get_status().reloading,"expiry cancels any reload aimed at the discarded temporary magazine")
	check(arsenal.get_status().capacity==12 and arsenal.get_status().magazine==3,
		"expiry reveals exact saved normal capacity and remaining rounds")
	arsenal.select_weapon(1)
	arsenal.tick_timers(.14)
	check(arsenal.fire_weapon() and arsenal.get_status().heat>0.0 and not arsenal.get_status().coolant,
		"normal automatic resumes heating after expiry")

	if failures==0:
		print("CRACKSHOT SUPER CONVERSIONS PASS: manual time-stop sidearm, uninterrupted coolant, slot lock, separate 12-round sniper mag with exact damage and cadence")
	quit(0 if failures==0 else 1)
