extends SceneTree
const Arena = preload("res://scripts/commander_arena.gd")
const Commander = preload("res://scripts/commander.gd")
const Player = preload("res://scripts/player.gd")
const Arsenal = preload("res://scripts/arsenal.gd")
const AUTO_SLOT := 1
const WALK_RADIUS := 22.0
const WALK_STEP := Player.WALK_SPEED/(60.0*WALK_RADIUS)
var failures := 0

class WitnessCommander extends "res://scripts/commander.gd":
	var belt_hits := 0
	func _apply_pattern(wave: Dictionary) -> void:
		var before := float(player.get(&"health")) if is_instance_valid(player) else 0.0
		super._apply_pattern(wave)
		if wave.kind=="arena_orbit_band" and is_instance_valid(player) and float(player.get(&"health"))<before:
			belt_hits += 1

func _initialize() -> void:
	call_deferred("_run")

func _check(condition: bool, note: String) -> void:
	if not condition:
		failures += 1
		printerr("COMMANDER ORBIT FAIL: ",note)

func _fight(dodge: bool, spin: float, profile: int, step_off_band := false) -> Dictionary:
	var room := Arena.new()
	root.add_child(room)
	room.build("Orbit test",Color.WHITE)
	var player := Player.new()
	root.add_child(player)
	player.set_physics_process(false)
	var gun := Arsenal.new()
	root.add_child(gun)
	gun.setup(player,player.camera)
	gun.set_physics_process(false)
	var boss := WitnessCommander.new()
	boss.configure_commander(profile)
	boss.position = Arena.BOSS
	boss.rotation.y = PI
	room.add_child(boss)
	boss.set_arena_combat(0.0,room.global_position)
	var actual_hit := false
	var angle := 0.0
	var radius := WALK_RADIUS
	var radius_goal := WALK_RADIUS
	var belts := 0
	var projected_moves := 0
	var handled: Dictionary = {}
	player.position = Vector3(0,.05,WALK_RADIUS)
	for frame in 4800:
		await physics_frame
		if not boss.enabled or player.health<=0.0:
			break
		for wave: Dictionary in boss._events:
			if not (wave.marker as Node3D).visible:
				continue
			if wave.kind not in ["arena_intercept","arena_orbit_band"]:
				continue
			var id: int = wave.marker.get_instance_id()
			if handled.has(id):
				continue
			handled[id] = true
			if wave.kind=="arena_orbit_band":
				belts += 1
				if step_off_band:
					radius_goal = (float(wave.radius)+.8) if radius < WALK_RADIUS-.5 else (float(wave.inner_radius)-.8)
				continue
			var next_angle := angle+spin*Player.WALK_SPEED/maxf(radius,1.0)*float(wave.time)
			var projected := Vector3(sin(next_angle)*radius,.05,cos(next_angle)*radius)
			if projected.distance_squared_to(wave.target)<pow(float(wave.radius)+.5,2.0):
				projected_moves += 1
				if dodge:
					spin *= -1.0

		if absf(radius-radius_goal)>.01:
			radius = move_toward(radius,radius_goal,Player.WALK_SPEED/60.0)
		else:
			angle += spin*Player.WALK_SPEED/(60.0*radius)
		player.position = Vector3(sin(angle)*radius,.05,cos(angle)*radius)
		if frame%4==0:
			# Give the constant-orbit strategy near-continuous fire and perfect aim.
			# These are real Gridline hit rays with the normal armor and cover checks.
			var from := player.position+Vector3.UP*1.52
			var hit: Vector3 = boss._head_collision.global_position
			var hp: float = boss.health
			gun._damage_ray(from,from.direction_to(hit),float(Arsenal.WEAPONS[AUTO_SLOT]["range"]),
				float(Arsenal.WEAPONS[AUTO_SLOT]["damage"]),1,Color.WHITE,-1.0,1.0,-1,{},AUTO_SLOT,false,{},{})
			actual_hit = actual_hit or boss.health<hp
	var result := {"hp":player.health,"boss_down":not boss.enabled,"intercepts":projected_moves,
		"hit":actual_hit,"belts":belts,"belt_hits":boss.belt_hits}
	print("CRACKSHOT commander orbit: profile ",profile," adaptive=",dodge," ",result)
	gun.queue_free()
	player.queue_free()
	room.queue_free()
	await physics_frame
	await physics_frame
	return result

func _run() -> void:
	var profiles: Array[int] = [0,6]
	if "--all-profiles" in OS.get_cmdline_user_args():
		profiles.assign(range(11))
	for profile: int in profiles:
		for spin: float in [-1.0,1.0]:
			var static_orbit := await _fight(false,spin,profile)
			_check(static_orbit.hit and static_orbit.intercepts+static_orbit.belts>=3 and static_orbit.hp<=0.0 and not static_orbit.boss_down,
				"a held walk + near-continuous Gridline fire must lose, both orbital directions")
		var reversal_only := await _fight(true,1.0,profile)
		_check(reversal_only.belts>=2 and reversal_only.belt_hits>=2
			and reversal_only.hp<=0.0 and not reversal_only.boss_down,
			"same-distance reversal fails even with perfect aim")
		var adaptive_orbit := await _fight(true,1.0,profile,true)
		_check(adaptive_orbit.hit and adaptive_orbit.belts>=1 and adaptive_orbit.belt_hits==0
			and adaptive_orbit.hp>0.0 and adaptive_orbit.boss_down,
			"reading both telegraphs still leaves a winnable fight with the same gun")
	if failures==0:
		print("CRACKSHOT COMMANDER ORBIT PASS")
	quit(failures)
