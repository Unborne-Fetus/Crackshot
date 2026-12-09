extends SceneTree

const Fauna := preload("res://scripts/basin_fauna_actor.gd")
const FROST_FINCH := 11
const PERIOD := TAU * 2.0
var failures := 0

class Visitor extends CharacterBody3D:
	var health := 100.0
	var active := true
	var is_crouched := false

class TerrainFixtureFinch extends "res://scripts/basin_fauna_actor.gd":
	# Keep the ordinary flee, floor, collision and presentation paths; omit
	# only route avoidance so one repeatable solid stop reaches the solver.
	func _safe_step(wanted: Vector3, _delta: float) -> Vector3:
		return wanted

func _initialize() -> void:
	call_deferred("_run")

func _check(ok: bool, issue: String) -> void:
	if not ok:
		failures += 1
		printerr("FINCH GLIDE RELEASE FAIL: ", issue)

func _box(size: Vector3, at: Vector3) -> CollisionShape3D:
	var shape := BoxShape3D.new()
	shape.size = size
	var node := CollisionShape3D.new()
	node.shape = shape
	node.position = at
	return node

func _run() -> void:
	var ground := StaticBody3D.new()
	ground.add_child(_box(Vector3(60,1,60),Vector3(0,-.5,0)))
	root.add_child(ground)
	var visitor := Visitor.new()
	visitor.position = Vector3(0,.03,-4.0)
	visitor.add_child(_box(Vector3(.56,1.72,.56),Vector3(0,.86,0)))
	root.add_child(visitor)
	var bird := TerrainFixtureFinch.new()
	bird.configure(FROST_FINCH,Vector3(0,.04,0),visitor)
	root.add_child(bird)
	bird.react_to_disturbance(visitor.position,true)
	for i in 36:
		await physics_frame
	_check(bird.species_name=="FROST FINCH" and bird.behavior_state==Fauna.State.FLEE and bird.get_real_velocity().z>5.7,
		"nearby visitor triggers the production Frost Finch’s actual flee into established gliding")
	var stop := StaticBody3D.new()
	stop.position = bird.global_position + Vector3(0,0,.37)
	stop.add_child(_box(Vector3(8,3,.10),Vector3.UP))
	root.add_child(stop)
	var collider := bird.get_child(0)
	var physical_shape = collider.transform
	var old_phase := bird._wing_phase
	var old_rate := 0.0
	var peak_shift := 0.0
	var start := bird.position
	var flight := 0.0
	var hover := 0.0
	var front_normal := bird._limbs[0].global_basis.y.normalized()
	var visible_sweep := 0.0
	for i in 31:
		await physics_frame
		var rate := fposmod(bird._wing_phase-old_phase,PERIOD)*60.0
		old_phase = bird._wing_phase
		if i == 0:
			flight = rate
		elif i == 30:
			hover = rate
		if i > 0:
			peak_shift = maxf(peak_shift,absf(rate-old_rate))
		old_rate = rate
		if i > 4:
			visible_sweep = maxf(visible_sweep,front_normal.angle_to(bird._limbs[0].global_basis.y.normalized()))
			_check(bird.is_on_wall() and absf(bird.get_real_velocity().z)<.03 and bird.position.distance_to(start)<.23,"visual easing never moves the blocked actor")
		_check(collider.transform.is_equal_approx(physical_shape),"original physical shape stays fixed")
	_check(flight-hover>5.0 and peak_shift<2.85 and visible_sweep>.28,
		"resolve the visible glide cadence into a continued slower flap, not a single-frame throttle switch")
	print("FINCH GLIDE/IDLE: %.2f → %.2f rad/s, peak rate jump %.2f rad/s, visible wing sweep %.1f°" % [flight,hover,peak_shift,rad_to_deg(visible_sweep)])
	if failures == 0:
		print("FINCH GLIDE RELEASE PASS: guest-driven flee, actual obstruction, and smoothly returning hover articulation")
	quit(int(failures > 0))
