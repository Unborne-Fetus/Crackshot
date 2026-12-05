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
		var landing := towers.command_lift_target(origin)
		_check(landing.is_finite(),"marked summit is reachable through its command lift: %s"%id)
		p.relocate_player(landing)
		world.update_view(landing,true)
		var boss: CharacterBody3D = world._commander
		await _step(4)
		# Strafe behind a real cover block, then step out into the center lane.
		var cover_feet: Vector3 = world._command_arena.to_global(Vector3(15,.08,3.5))
		var cover := PhysicsRayQueryParameters3D.create(cover_feet+Vector3.UP,cover_feet+Vector3(0,1,-8),1,[p.get_rid(),boss.get_rid()])
		var blocker := world.get_world_3d().direct_space_state.intersect_ray(cover)
		_check(not blocker.is_empty(),"the duel has solid cover: %s"%id)
		boss.cooldown = 20.0
		var armor: float = boss.health
		# A real perfect scoped shot trips the first break; more damage in
		# that burst cannot skip the active pulse and the final phase.
		_shoot_head(gun,boss,3,armor,true)
		_check(boss.enabled and boss._arena_stage==1 and is_equal_approx(boss.health,armor*.70)
			and boss.commander_telegraph.begins_with("ARMOR BREAK") and not boss.can_be_finished(),
			"an oversized precision burst must play the first break: %s"%id)
		_shoot_head(gun,boss,3,armor,true)
		_check(boss.enabled and boss.health>=armor*.659 and boss._events.size()==1,
			"repeat hits during the first tell cannot skip the phase: %s"%id)
		p.global_position.z -= 10.0
		await _step(65)
		_check(p.health==100.0 and boss._ward<=0.0 and boss.commander_telegraph=="EXPOSED / ATTACK NOW",
			"evading the first marker creates a damage opening: %s"%id)
		_shoot_head(gun,boss,3,armor,true)
		_check(boss.enabled and boss._arena_stage==2 and is_equal_approx(boss.health,armor*.33)
			and boss.commander_telegraph.begins_with("LAST STAND") and boss._events.size()==2,"last stand has its own readable tell: %s"%id)
		_shoot_head(gun,boss,3,armor,true)
		_check(boss.enabled and boss.health>=armor*.289 and not towers.unlocked_ids().has(id),
			"the final tell cannot be burst down: %s"%id)
		await _step(94)
		_check(is_equal_approx(p.health,100.0-World.Commander.ARENA_BREAK_DAMAGE_FINAL),
			"standing in the marked center takes the large first hit, not the separately timed annulus: %s"%id)
		_shoot_head(gun,boss,3,armor,true)
		_check(not boss.enabled and towers.unlocked_ids().has(id) and claimed==[id] and towers.landing(id).is_finite(),
			"a clean follow-up ends only this challenge and unlocks its own waypoint: %s"%id)
		var back: Vector3 = world.command_lift_target(landing)
		_check(back.distance_to(origin)<.02 and not world.command_arena_active(),"safe round trip to summit: %s"%id)
		await _step(2)
		claimed.clear()
	if failures==0:
		print("CRACKSHOT WAYPOINT COMBAT PASS: safe ladder, solid cover, both dodgeable armor breaks, and individual travel unlock at four marked relays")
	quit(int(failures>0))
