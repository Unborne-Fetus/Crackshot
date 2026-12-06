extends SceneTree

const GAME := preload("res://main.tscn")
const ARSENAL := preload("res://scripts/arsenal.gd")
const SAVE := preload("res://scripts/campaign_save.gd")
var failures := 0

class Witness extends StaticBody3D:
	var steps := 0
	var damage := 0.0
	func _physics_process(_delta: float) -> void:
		steps += 1
	func take_damage(amount: float) -> void:
		damage += amount

func _initialize() -> void:
	call_deferred("_run")

func check(value: bool, label: String) -> void:
	if not value:
		failures += 1
		printerr("CRACKSHOT SIDEARM TIME STOP FAIL: ",label)

func frames(count: int) -> void:
	for _i in count:
		await physics_frame

func _run() -> void:
	var game := GAME.instantiate()
	var profile := "user://qa_sidearm_time_stop_%d.run" % Time.get_ticks_usec()
	game.campaign_save_path = profile
	game.reward_save_path = profile + ".rewards"
	root.add_child(game)
	game._start(false)
	await frames(32)
	var arsenal := game.arsenal as ARSENAL
	var player: CharacterBody3D = game.player
	arsenal.select_weapon(2)
	await frames(12)
	var witness := Witness.new()
	witness.collision_layer = 2
	witness.collision_mask = 0
	var collider := CollisionShape3D.new()
	var box := BoxShape3D.new()
	box.size = Vector3(3.0,3.0,1.0)
	collider.shape = box
	witness.add_child(collider)
	game.arena.add_child(witness)
	var camera: Camera3D = player.get("camera")
	witness.global_position = camera.global_position-camera.global_basis.z*7.0
	await frames(3)
	var original_scale := Engine.time_scale
	var original_mode: int = game.arena.process_mode
	arsenal.super_charge = ARSENAL.SUPER_CHARGE_MAX
	check(arsenal.activate_super() and arsenal.get_status()["time_stop"],"earned sidearm Super starts Time Stop")
	await frames(3)
	var witness_steps := witness.steps
	var before := player.global_position
	Input.action_press(&"move_forward")
	await frames(12)
	Input.action_release(&"move_forward")
	check(player.global_position.distance_to(before)>.2 and player.is_on_floor(),"the player moves and stays on solid ground")
	check(witness.steps==witness_steps and Engine.time_scale==original_scale and not paused,
		"world physics stops without pausing the scene tree or global time")
	witness.global_position = camera.global_position-camera.global_basis.z*7.0
	await frames(2)
	var rounds: int = arsenal.magazines[2]
	check(rounds==6 and arsenal.fire_weapon() and is_equal_approx(witness.damage,31.0)
		and arsenal.magazines[2]==5 and witness.steps==witness_steps and arsenal.get_lock_points().is_empty(),
		"aimed manual round hits the frozen collider, uses ordinary ammo and does not auto-lock")
	await frames(16)
	check(arsenal.reload_weapon(),"ordinary reload is available while the world is stopped")
	await frames(48)
	check(arsenal.magazines[2]==5 and arsenal.get_status().reloading, "longer reload stays in progress through the close-up")
	await frames(137)
	check(arsenal.magazines[2]==6 and witness.steps==witness_steps,"reload finishes in player time only")
	arsenal.select_weapon(1)
	await frames(4)
	check(witness.steps>witness_steps and game.arena.process_mode==original_mode and arsenal.get_status()["coolant"],
		"equipping another weapon restores the world and preserves the other shared Super")
	arsenal.select_weapon(2)
	await frames(4)
	var after_swap := witness.steps
	await frames(5)
	check(witness.steps==after_swap and arsenal.get_status()["time_stop"],"returning to the sidearm resumes the remaining time stop")
	var remaining: float = arsenal.super_remaining
	game._pause(false)
	await frames(8)
	check(is_equal_approx(arsenal.super_remaining,remaining) and game.arena.process_mode==original_mode,
		"menu pause does not tick the Super or leave the world override latched")
	game._start(false)
	await frames(25)
	arsenal.tick_timers(arsenal.super_remaining+.02)
	await frames(4)
	check(not arsenal.get_status()["time_stop"] and game.arena.process_mode==original_mode and Engine.time_scale==original_scale,
		"expiry restores the original world mode and rate")
	game.free()
	SAVE.clear([profile,profile+".rewards"])
	if failures==0:
		print("CRACKSHOT SIDEARM TIME STOP PASS: frozen world, movement, ordinary aimed shots, reload, swapping, pause and expiry")
	quit(int(failures>0))
