extends SceneTree
const Arena = preload("res://scripts/commander_arena.gd")
const Commander = preload("res://scripts/commander.gd")
const Player = preload("res://scripts/player.gd")
const Arsenal = preload("res://scripts/arsenal.gd")
const AUTO_SLOT := 1
const WALK_RADIUS := 19.0
const WALK_STEP := Player.SPRINT_SPEED/(60.0*WALK_RADIUS)
var failures := 0

func _initialize() -> void:
	call_deferred("_run")

func _check(condition: bool, note: String) -> void:
	if not condition:
		failures += 1
		printerr("GHOSTLIGHT SPRINT FAIL: ",note)

func _fight(dodge: bool, spin: float, profile: int) -> Dictionary:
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
	var boss := Commander.new()
	boss.configure_commander(profile)
	boss.commander_title += " / RELAY GUARD"
	boss.max_health = 1642.0
	boss.position = Arena.BOSS
	boss.rotation.y = PI
	room.add_child(boss)
	boss.set_arena_combat(0.0,room.global_position)
	var actual_hit := false
	var angle := 0.0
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
			if wave.kind not in ["arena_intercept","ghostlight_lane"]:
				continue
			var id: int = wave.marker.get_instance_id()
			if handled.has(id):
				continue
			handled[id] = true
			var next_angle := angle+spin*WALK_STEP*60.0*float(wave.time)
			var projected := Vector3(sin(next_angle)*WALK_RADIUS,.05,cos(next_angle)*WALK_RADIUS)
			if _at_risk(wave,projected):
				projected_moves += 1
				if dodge:
					spin *= -1.0

		angle += spin*WALK_STEP
		player.position = Vector3(sin(angle)*WALK_RADIUS,.05,cos(angle)*WALK_RADIUS)
		if frame%4==0:
			# Give the constant-orbit strategy near-continuous fire and perfect aim.
			# These are real Gridline hit rays with the normal armor and cover checks.
			var from := player.position+Vector3.UP*1.52
			var hit: Vector3 = boss._head_collision.global_position
			var hp: float = boss.health
			gun._damage_ray(from,from.direction_to(hit),float(Arsenal.WEAPONS[AUTO_SLOT]["range"]),
				float(Arsenal.WEAPONS[AUTO_SLOT]["damage"]),1,Color.WHITE,-1.0,1.0,-1,{},AUTO_SLOT,false,{},{})
			actual_hit = actual_hit or boss.health<hp
	var result := {"hp":player.health,"boss_down":not boss.enabled,"intercepts":projected_moves,"hit":actual_hit}
	print("CRACKSHOT Ghostlight sprint: profile ",profile," adaptive=",dodge," ",result)
	gun.queue_free()
	player.queue_free()
	room.queue_free()
	await physics_frame
	await physics_frame
	return result

func _at_risk(wave: Dictionary, at: Vector3) -> bool:
	var diff: Vector3 = at-wave.target
	if wave.kind=="ghostlight_lane":
		return absf(diff.dot(wave.axis))<float(wave.half_length) and absf(diff.dot(Vector3.UP.cross(wave.axis)))<float(wave.radius)+.25
	return diff.length_squared()<pow(float(wave.radius)+.5,2.0)

func _run() -> void:
	for profile: int in [6]:
		for spin: float in [-1.0,1.0]:
			var static_orbit := await _fight(false,spin,profile)
			_check(static_orbit.hit and static_orbit.intercepts>=3 and static_orbit.hp<=0.0 and not static_orbit.boss_down,
				"a held sprint + near-continuous Gridline fire must lose, both orbital directions")
		var adaptive_orbit := await _fight(true,1.0,profile)
		_check(adaptive_orbit.hit and adaptive_orbit.intercepts>=3 and adaptive_orbit.hp>0.0 and adaptive_orbit.boss_down,
			"changing direction on the warning still leaves a winnable fight with the same gun")
	if failures==0:
		print("CRACKSHOT GHOSTLIGHT SPRINT PASS")
	quit(failures)
