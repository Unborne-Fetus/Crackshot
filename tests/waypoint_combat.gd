extends SceneTree
const World = preload("res://scripts/open_world.gd")
const Towers = preload("res://scripts/waypoint_towers.gd")
const Player = preload("res://scripts/player.gd")
const Arsenal = preload("res://scripts/arsenal.gd")
const MARKED: Array[StringName] = [&"basin_relay_01",&"basin_relay_21",&"basin_relay_24",&"basin_relay_25"]
var failures := 0
var claimed: Array[StringName] = []

func _initialize() -> void:
	call_deferred("_run")

func _check(ok: bool, note: String) -> void:
	if not ok:
		failures += 1
		printerr("WAYPOINT COMBAT FAIL: ",note)

func _step(frames: int) -> void:
	for frame in frames:
		await physics_frame

func _shoot_head(gun: Arsenal,boss: CharacterBody3D,role: int,damage: float,enhanced: bool) -> void:
	var aim: Vector3 = boss._head_collision.global_position
	var from := aim+Vector3.RIGHT*1.5
	gun._damage_ray(from,from.direction_to(aim),2.0,damage,1,Color.WHITE,-1.0,1.0,-1,{},role,enhanced,{},{})

func _run() -> void:
	for action:StringName in [&"move_forward",&"move_back",&"move_left",&"move_right",&"jump",&"crouch",&"sprint",&"run"]:
		if not InputMap.has_action(action):
			InputMap.add_action(action)
	var world := World.new()
	root.add_child(world)
	var towers := Towers.new()
	root.add_child(towers)
	towers.setup(world)
	towers.unlocked.connect(func(id: StringName): claimed.append(id))
	var p := Player.new()
	root.add_child(p)
	p.set_physics_process(false)
	var gun := Arsenal.new()
	root.add_child(gun)
	gun.setup(p,p.camera)
	gun.set_physics_process(false)
	for id: StringName in MARKED:
		var row: Dictionary = towers._items[id]
		var roof := towers._center(row)+Vector3.UP*towers.summit_height(row)
		p.global_position = roof+Vector3(0,.04,7.2)
		p.health = 100.0
		p.is_ladder_climbing = true
		towers.update_view(p.global_position,true)
		await _step(35)
		_check(not world.command_arena_active() and p.health==100.0 and claimed.is_empty(),
			"the roof remains quiet while the player finishes the ladder: %s"%id)
		p.is_ladder_climbing = false
		var origin := towers._challenge_point(row)
		towers.update_summit_encounter(origin,true)
		_check(world.active_relay_room()!=null,"crossing the physical threshold engages the summit arena: %s"%id)
		var landing := origin
		p.relocate_player(landing)
		world.update_view(landing,true)
		var boss: CharacterBody3D = world._commander
		await _step(4)
		# Strafe behind a real cover block, then step out into the center lane.
		var cover_feet: Vector3 = world._command_arena.to_global(Vector3(15,.08,3.5))
		var cover := PhysicsRayQueryParameters3D.create(cover_feet+Vector3.UP,cover_feet+Vector3(0,1,-8),1,[p.get_rid(),boss.get_rid()])
		var blocker := world.get_world_3d().direct_space_state.intersect_ray(cover)
		_check(not blocker.is_empty(),"the duel has solid cover: %s"%id)
		var armor: float = boss.health
		# An actual head ray with deliberately oversized damage used to
		# enter the break immediately. It now only chips the first plate.
		_shoot_head(gun,boss,3,armor,true)
		_check(boss._arena_stage==0 and boss._arena_volleys==0 and boss.health>=armor*.759,
			"an oversized precision hit cannot skip the opening volleys: %s"%id)
		if id==MARKED[0]:
			p.global_position = cover_feet
			var pulse_landed := false
			for frame in 150:
				await physics_frame
				if p.health<100.0:
					pulse_landed = true
					break
			_check(pulse_landed,"standing still even behind cover takes a telegraphed floor pulse")
			var hurt: float = p.health
			p._frontier_ground = world
			p._tick_health_regen(20.0)
			_check(p.health==hurt,"camping cannot regenerate during a live duel")
			towers.update_summit_encounter(roof+Vector3(0,0,9.),true)
			await _step(2)
			towers.update_summit_encounter(origin,true)
			boss = world._commander
			armor = boss.health
			p.health = 100.0
			p.relocate_player(landing)
			world.update_view(landing,true)
			await _step(3)
		var opening_seen := [false,false,false]
		var breaks_seen := [false,false,false]
		var elapsed := 0.0
		var angle := 0.0
		var direction := 1.0
		var radius := 22.0
		var radius_goal := radius
		var avoided: Dictionary = {}
		var intercept_seen := false
		var belt_seen := false
		var center: Vector3 = world._command_arena.global_position
		for frame in 2700:
			await physics_frame
			elapsed = float(frame)/60.0
			if not is_instance_valid(boss) or not boss.enabled or p.health<=0.0:
				break
			for wave: Dictionary in boss._events:
				if wave.kind not in ["arena_intercept","arena_orbit_band"] or not (wave.marker as Node3D).visible:
					continue
				var marker_id: int = wave.marker.get_instance_id()
				if avoided.has(marker_id):
					continue
				avoided[marker_id] = true
				if wave.kind=="arena_orbit_band":
					belt_seen = true
					radius_goal = (float(wave.radius)+.8) if radius < 21.5 else (float(wave.inner_radius)-.8)
					continue
				var projected_angle := angle+direction*Player.WALK_SPEED/maxf(radius,1.0)*float(wave.time)
				var projected := center+Vector3(sin(projected_angle)*radius,.08,cos(projected_angle)*radius)
				if projected.distance_squared_to(wave.target)<pow(float(wave.radius)+1.3,2.0):
					direction *= -1.0
					intercept_seen = true
			if absf(radius-radius_goal)>.01:
				radius = move_toward(radius,radius_goal,Player.WALK_SPEED/60.0)
			else:
				angle += direction*Player.WALK_SPEED/(60.0*radius)
			p.global_position = center+Vector3(sin(angle)*radius,.08,cos(angle)*radius)
			var stage: int = boss._arena_stage
			if boss._arena_exposed>0.0:
				opening_seen[stage] = opening_seen[stage] or (boss._arena_volleys==2 and boss.commander_telegraph=="EXPOSED / ATTACK NOW")
			if boss.commander_telegraph.begins_with("ARMOR BREAK") or boss.commander_telegraph.begins_with("LAST STAND"):
				breaks_seen[stage] = true
			if frame%10==0:
				boss.apply_shot_pressure(Vector3.FORWARD,.8,16.0)
				_shoot_head(gun,boss,3,armor,true)
		_check(elapsed>8.0 and p.health>0 and intercept_seen and belt_seen and opening_seen==[true,true,true] and breaks_seen[1] and breaks_seen[2],
			"continuous oversized hits still require real volleys and dodge windows, elapsed %.2fs HP %.1f: %s"%[elapsed,p.health,id])
		print("CRACKSHOT COMMANDER ARENA PRESSURE %s %.2fs HP %.1f"%[id,elapsed,p.health])
		_check((not is_instance_valid(boss) or not boss.enabled) and towers.pending_ids().has(id) and claimed.is_empty() and not towers.landing(id).is_finite(),
			"a clean follow-up wins only this fight and arms its terminal, not fast travel: %s"%id)
		await _step(2)
		_check(not world.command_arena_active() and towers._roofs.has(id),"roof stays after boss defeat; no return teleport: %s"%id)
		var completed:Node3D=towers._roofs[id]
		var card:=completed.get_node_or_null("DroppedSecurityKeycard") as Node3D
		_check(card!=null,"each defeated guard drops its keycard: %s"%id)
		if card==null:
			quit(1)
			return
		p.relocate_player(card.global_position)
		p.set_physics_process(true)
		await _step(6)
		_check(towers.start_terminal(p),"each defeated guard leaves a reachable physical card")
		p.relocate_player(completed.to_global(Towers.TERMINAL_SITE+Vector3(0,.055,1.4)))
		await _step(6)
		_check(towers.start_terminal(p),"each marked terminal accepts a grounded post-fight user")
		for gate in Towers.TERMINAL_GATES.size():
			await _step(65)
			_check(towers._terminal_waiting() and towers.start_terminal(p),"explicit link confirmation %d"%gate)
		await _step(65)
		p.set_physics_process(false)
		_check(towers.unlocked_ids().has(id) and claimed==[id] and towers.landing(id).is_finite(),"only the completed handshake unlocks its matching waypoint")
		await _step(2)
		claimed.clear()
	if failures==0:
		print("CRACKSHOT WAYPOINT COMBAT PASS: safe ladder, cover pulse, suppressed regen, paced armor, and travel rewards at four marked relays")
	quit(int(failures>0))
