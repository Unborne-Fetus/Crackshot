extends SceneTree

const Awareness := preload("res://scripts/combat_awareness.gd")
const Basin := preload("res://scripts/open_world.gd")
const REPORT_ORIGIN := Vector3(233.58,45.18,-4903.54)
var failures := 0

class Target extends CharacterBody3D:
	var active := true
	var health := 100.0
	var is_crouched := false
	var is_sprinting := false
	var is_sliding := false
	var impacts: Array[int] = []
	func take_damage_from(_amount: float,_source: Vector3) -> void:
		impacts.append(Engine.get_physics_frames())

func _initialize() -> void:
	call_deferred("_run")

func expect(ok: bool,label: String) -> void:
	if not ok:
		failures += 1
		printerr("FRONTIER ENCOUNTER PACING FAIL: ",label)

func _wait_frames(n: int) -> void:
	for i in n:
		await physics_frame

func _run() -> void:
	var basin := Basin.new()
	basin.defer_initialization = true
	root.add_child(basin)
	var floor := StaticBody3D.new()
	var floor_fit := CollisionShape3D.new()
	var floor_box := BoxShape3D.new()
	floor_box.size = Vector3(55.0,1.0,55.0)
	floor_fit.shape = floor_box
	floor.position = REPORT_ORIGIN-Vector3.UP*.50
	floor.add_child(floor_fit)
	root.add_child(floor)
	var target := Target.new()
	var capsule := CapsuleShape3D.new()
	capsule.height = 1.8
	capsule.radius = .33
	var fit := CollisionShape3D.new()
	fit.shape = capsule
	fit.position.y = .9
	target.position = REPORT_ORIGIN+Vector3(0,.05,-10)
	target.add_to_group(&"player")
	target.add_child(fit)
	root.add_child(target)
	var guards: Array[CharacterBody3D] = []
	var guard := basin._spawn_guard(basin,20001,0,basin._map(REPORT_ORIGIN),Vector2.ZERO,guards,REPORT_ORIGIN.y)
	guard.rotation.y = 0.0
	guard.active = true
	await _wait_frames(625)
	var longest := 0
	for i in range(1,target.impacts.size()):
		longest = maxi(longest,target.impacts[i]-target.impacts[i-1])
	print("FRONTIER DUEL: %d hits in 10.4s, longest interval %.2fs"%[target.impacts.size(),float(longest)/60.0])
	expect(target.impacts.size()>=5 and longest<141,
		"a spawned frontier patrol presents sustained readable pressure without repeated group rests or bonus damage")
	guard.active = false

	# Verify three different production ingress functions share one clock,
	# including when the attacker order changes within the same frame.
	var receiver := Node3D.new()
	var turret := Node3D.new()
	var fauna := Node3D.new()
	root.add_child(receiver)
	root.add_child(turret)
	root.add_child(fauna)
	var spacing := ceili(Awareness.FIRE_SPACING_SECONDS*Engine.physics_ticks_per_second)
	expect(Awareness.reserve_fire_lane(guard,receiver) and Awareness.consume_fire_lane(guard,receiver),
		"a guard with an open lane can land the first attack")
	expect(not Awareness.consume_wildlife_strike(fauna,receiver) and not Awareness.consume_turret_pulse(turret,receiver),
		"a guard hit blocks same-frame wildlife and turret damage")
	await _wait_frames(spacing)
	expect(Awareness.consume_turret_pulse(turret,receiver) and not Awareness.consume_wildlife_strike(fauna,receiver),
		"a turret hit blocks same-frame wildlife damage")
	await _wait_frames(spacing)
	expect(Awareness.consume_wildlife_strike(fauna,receiver) and Awareness.fire_wave_recovering(receiver),
		"three mixed impacts trigger the shared group recovery")
	expect(not Awareness.reserve_fire_lane(guard,receiver) and not Awareness.consume_turret_pulse(turret,receiver),
		"recovery blocks new ranged starts and damage")
	await _wait_frames(ceili(Awareness.FIRE_WAVE_BREAK*Engine.physics_ticks_per_second))
	Awareness.reserve_commander_impact(receiver,.30)
	expect(not Awareness.consume_wildlife_strike(fauna,receiver) and not Awareness.consume_turret_pulse(turret,receiver),
		"ambient sources respect a commander pattern reservation")
	await _wait_frames(ceili(.64*Engine.physics_ticks_per_second))
	expect(Awareness.consume_wildlife_strike(fauna,receiver),"a pattern reservation releases promptly")
	if failures==0:
		print("CRACKSHOT FRONTIER ENCOUNTER PACING PASS: live duel, mixed impact spacing and recovery, commander reservation")
	quit(0 if failures==0 else 1)
