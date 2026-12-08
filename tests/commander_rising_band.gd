extends SceneTree
const Arena:=preload("res://scripts/commander_arena.gd")
const Player:=preload("res://scripts/player.gd")
const World:=preload("res://scripts/open_world.gd")
var failures:=0
var difficulty:=Player.Difficulty.NORMAL
var profile:=1
var use_roof:=false
var impulse:=false

class WitnessCommander extends "res://scripts/commander.gd":
	var high_misses:=0
	var field_hits:=0
	var raised_hits:=0
	var raised_air_hits:=0
	var raised_clears:=0
	var field_air_hits:=0
	func _apply_pattern(wave:Dictionary) -> void:
		var before:float=player.health
		super._apply_pattern(wave)
		var delta:Vector3=player.global_position-wave.target
		if wave.kind=="arena_pulse" and before==player.health and absf(delta.y)>1.4 and Vector2(delta.x,delta.z).length()<float(wave.radius):
			high_misses+=1
		if wave.kind=="arena_rising_band":
			if before>player.health:
				raised_hits += 1
				if delta.y>1.4:
					raised_air_hits += 1
			else:
				var r:=Vector2(delta.x,delta.z).length()
				if r<float(wave.inner_radius) or r>float(wave.radius):
					raised_clears += 1
		if wave.kind=="arena_lift_field" and before>player.health:
			field_hits+=1
			if delta.y>1.4:
				field_air_hits+=1

func _initialize() -> void:
	call_deferred("_run")

func _check(ok:bool,note:String) -> void:
	if not ok:
		failures+=1
		printerr("COMMANDER RISING BAND FAIL: ",note)

func _fight(hop:bool,adaptive:bool) -> Dictionary:
	var room:=Arena.new()
	root.add_child(room)
	room.seals_during_fight=use_roof
	room.ghostlight_foundry=use_roof and profile==6
	room.build("Jump response test",Color.WHITE,use_roof,0)
	if use_roof:
		room.set_rooftop_sealed(true)
	var player:=Player.new()
	root.add_child(player)
	player.set_difficulty(difficulty)
	player.relocate_player(Vector3(0,.05,18))
	if impulse:
		player.commander_perks[&"impulse"]=true
	var boss:=WitnessCommander.new()
	boss.configure_commander(profile)
	if use_roof:
		boss.commander_title += " / RELAY GUARD"
	boss.position=Arena.BOSS
	room.add_child(boss)
	boss.set_arena_combat(0.0,room.global_position)
	if use_roof:
		room.bind_phase_commander(boss)
	var world:=World.new()
	world.defer_initialization=true
	root.add_child(world)
	world.set_process(false)
	world.set_physics_process(false)
	world._command_arena=room
	world._commander=boss
	player._frontier_ground=world
	var high:=0.0
	var jump_frame:=-30
	var field_count:=0
	var raised_count:=0
	var radius_goal:=18.0
	var cue_by_id:Dictionary={}
	var slipped:=0
	var warning_min:=INF
	var warnings:Dictionary={}
	var combat_windows:=0
	var exposed_before:=false
	var planar_speed:=0.0
	var percent_at_start:=boss.health
	for frame:int in 4200:
		await physics_frame
		high=maxf(high,player.global_position.y)
		if player.health<=0.0 or boss.health<=0.0:
			break
		Input.action_release(&"jump")
		if hop and (not adaptive or use_roof or boss.raised_clears==0) and (player.is_on_floor() or (player.velocity.y<.8 and player._air_jump_available)) and frame-jump_frame>4:
			Input.action_press(&"jump")
			jump_frame=frame
		var active_warning: Dictionary = {}
		for wave:Dictionary in boss._events:
			var marker := wave.marker as Node3D
			if not marker.visible:
				continue
			active_warning = wave
			var id: int = marker.get_instance_id()
			if wave.kind=="arena_rising_band":
				var signature: Array = [wave.target,wave.inner_radius,wave.radius]
				if cue_by_id.has(id) and cue_by_id[id]!=signature:
					slipped += 1
				cue_by_id[id]=signature
			if warnings.has(id):
				continue
			warnings[id]=true
			if wave.kind=="arena_rising_band":
				raised_count += 1
				warning_min = minf(warning_min,float(wave.duration))
				if adaptive:
					var mid: float = (float(wave.inner_radius)+float(wave.radius))*.5
					radius_goal = float(wave.radius)+1.55 if mid<(18.0 if use_roof else 21.25) else float(wave.inner_radius)-1.55
			elif adaptive and not use_roof and wave.kind=="arena_orbit_band":
				var mid: float = (float(wave.inner_radius)+float(wave.radius))*.5
				radius_goal = float(wave.radius)+1.55 if mid<21.25 else float(wave.inner_radius)-1.55
			elif wave.kind=="arena_lift_field":
				field_count+=1
		for action in [&"move_left",&"move_right",&"move_forward",&"move_back"]:
			Input.action_release(action)
		var offset:=Vector2(player.position.x,player.position.z)
		var radial:=offset.normalized()
		var radial_limit := .9 if adaptive else .65
		var intent:=(Vector2(radial.y,-radial.x)+radial*clampf((radius_goal-offset.length())*.30,-radial_limit,radial_limit)).normalized()
		if adaptive and not active_warning.is_empty() and active_warning.kind in ["arena_lift_field","arena_pulse","arena_intercept","arena_break","aftershock","zone"]:
			var mark:Vector3=active_warning.target
			var away:=offset-Vector2(mark.x,mark.z)
			var safety:=float(active_warning.radius)+1.30
			if away.length()<safety:
				# Read the actual fixed circular warning, not the boss's future intent.
				# Exit toward the adjacent lane, then resume the encounter route.
				# When near an outside wall, take the inward path around the cue.
				var perpendicular:=Vector2(radial.y,-radial.x)
				var direction:=away.normalized() if away.length_squared()>.09 else perpendicular
				if (offset+direction*safety).length()>25.5:
					direction=(perpendicular-radial*.8).normalized() if away.dot(perpendicular)>=0.0 else (-perpendicular-radial*.8).normalized()
				intent=direction
		Input.action_press(&"move_right" if intent.x>0.0 else &"move_left",absf(intent.x))
		Input.action_press(&"move_back" if intent.y>0.0 else &"move_forward",absf(intent.y))
		planar_speed += Vector2(player.velocity.x,player.velocity.z).length()
		var exposed:=boss._arena_exposed>0.0
		if exposed and not exposed_before:
			combat_windows += 1
		exposed_before=exposed
		# Equal, synthetic game damage budget in every route; no aim model.
		if exposed and frame%12==0:
			boss.take_damage(65.0)
	var data:={"boss_remaining":boss.health/percent_at_start,"windows":combat_windows,"speed_sum":planar_speed,"hp":player.health,"high":high,"air_marks_escaped":boss.high_misses,"fields":field_count,"field_hits":boss.field_hits,"field_air_hits":boss.field_air_hits,"raised":raised_count,
		"raised_hits":boss.raised_hits,"raised_air_hits":boss.raised_air_hits,"raised_clears":boss.raised_clears,"cue_mutations":slipped,"warning_min":warning_min}
	print("CRACKSHOT commander hopping: hop=",hop," adaptive=",adaptive," ",data)
	for action in [&"jump",&"move_left",&"move_right",&"move_forward",&"move_back"]:
		Input.action_release(action)
	world.queue_free()
	room.queue_free()
	player.queue_free()
	await physics_frame
	await physics_frame
	return data

func _cover_control() -> void:
	var room:=Arena.new()
	root.add_child(room)
	room.build("Cover witness",Color.WHITE)
	var avatar:=Player.new()
	root.add_child(avatar)
	avatar.set_physics_process(false)
	avatar.set_difficulty(difficulty)
	avatar.relocate_player(Vector3(0,3.1,18))
	var commander:=WitnessCommander.new()
	commander.configure_commander(1)
	commander.position=Arena.BOSS
	room.add_child(commander)
	commander.set_physics_process(false)
	commander.set_arena_combat(0.0,room.global_position)
	commander.player=avatar
	commander._arena_drift=Vector3.RIGHT*Player.WALK_SPEED
	var slab:=StaticBody3D.new()
	var collider:=CollisionShape3D.new()
	var shape:=BoxShape3D.new()
	shape.size=Vector3(3.5,.3,3.5)
	collider.shape=shape
	slab.position=Vector3(0,1.6,18)
	slab.collision_layer=1
	slab.add_child(collider)
	room.add_child(slab)
	await physics_frame
	await physics_frame
	var made:=commander._queue_arena_orbit_band(avatar.global_position,true)
	_check(made and commander._events.size()==1,"new warning shares actual arena band geometry")
	if not made or commander._events.is_empty():
		room.queue_free()
		avatar.queue_free()
		return
	var cue:Dictionary=commander._events[0]
	var hp:=avatar.health
	commander._apply_pattern(cue)
	var protected:bool=avatar.health==hp
	slab.queue_free()
	await physics_frame
	await physics_frame
	commander._apply_pattern(cue)
	_check(protected and avatar.health<hp,"a physical intervening cover box blocks the new field, while the same uncovered point takes damage")
	print("CRACKSHOT rising band physical cover protected=",protected," open_damage=",hp-avatar.health)
	room.queue_free()
	avatar.queue_free()
	await physics_frame
	await physics_frame

func _run() -> void:
	for action in [&"move_left",&"move_right",&"move_forward",&"move_back",&"jump",&"dash",&"crouch",&"sprint",&"run"]:
		if not InputMap.has_action(action):
			InputMap.add_action(action)
	var modes: Array[int] = [Player.Difficulty.EASY,Player.Difficulty.NORMAL,Player.Difficulty.HARD]
	var checks: Array[int] = [1,6]
	for argument: String in OS.get_cmdline_user_args():
		if argument.begins_with("--difficulty="):
			modes.assign([int(argument.get_slice("=",1))])
		if argument.begins_with("--profile="):
			checks.assign([int(argument.get_slice("=",1))])
	for selected_profile: int in checks:
		profile = selected_profile
		use_roof = profile==6
		impulse = use_roof
		for mode: int in modes:
			difficulty = mode
			await _verify_routes()
	if failures==0 and "--observe" not in OS.get_cmdline_user_args():
		print("CRACKSHOT COMMANDER RISING BAND PASS")
	quit(failures)

func _verify_routes() -> void:
	var grounded_orbit:=await _fight(false,false)
	var hopping_orbit:=await _fight(true,false)
	var responsive:=await _fight(true,true)
	print("MATCHED ORBIT difficulty=",difficulty," profile=",profile," roof=",use_roof," impulse=",impulse,
		" ground=",grounded_orbit," hopping=",hopping_orbit," responsive=",responsive)
	if "--observe" in OS.get_cmdline_user_args():
		return
	await _cover_control()
	_check(grounded_orbit.raised==0 and grounded_orbit.hp<=0.0,"the ordinary grounded fixed loop is unchanged")
	_check(hopping_orbit.raised>=2 and hopping_orbit.raised_air_hits>=1 and hopping_orbit.hp<=0.0 and hopping_orbit.boss_remaining>0.0,
		"the same repeated-hop route no longer trivializes the boss")
	_check(responsive.raised>=1 and responsive.raised_clears>=1 and responsive.raised_hits==0
		and responsive.hp>0.0 and responsive.boss_remaining<=0.0,"an intentional radius change still wins the same fight")
	_check(hopping_orbit.warning_min>=1.3 and responsive.warning_min>=1.3 and hopping_orbit.cue_mutations+responsive.cue_mutations==0,
		"the called-out safety lane stays fixed for the whole warning")
