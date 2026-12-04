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
		var boss: CharacterBody3D = towers._bosses[id]
		await _step(35)
		_check(not boss.active and p.health==100.0 and claimed.is_empty(),
			"the guard gives a safe full ladder exit: %s"%id)
		p.is_ladder_climbing = false
		p.global_position = roof+Vector3(-3.30,.04,4.20)
		p._set_low(true)
		await _step(30)
		var cover := PhysicsRayQueryParameters3D.create(boss._sight_origin(),p.global_position+Vector3.UP*.75,1,[p.get_rid()])
		var blocker := world.get_world_3d().direct_space_state.intersect_ray(cover)
		_check(blocker.get("collider")==towers._live[id] and not boss.is_pursuing() and p.health==100.0,
			"physical side cover provides a quiet approach: %s"%id)
		p.global_position = roof+Vector3(0,.04,7.2)
		p._set_low(false)
		var telegraphed := false
		for frame in 195:
			await physics_frame
			telegraphed = telegraphed or not boss.commander_telegraph.is_empty()
			if p.health<100.0:
				break
		_check(boss.is_pursuing() and telegraphed and p.health<100.0 and p.health>0.0,
			"standing exposed draws a readable, damaging volley: %s"%id)
		var armor: float = boss.health
		var super_pellet := float(Arsenal.WEAPONS[0].damage)*2.0
		for pellet in int(Arsenal.WEAPONS[0].pellets)*2:
			_shoot_head(gun,boss,0,super_pellet,true)
		_check(boss.enabled and boss.health>armor*.35 and boss.health<armor*.60 and not boss.can_be_finished()
			and not towers.unlocked_ids().has(id),"perfect double super shotgun burst does not instantly unlock %s"%id)
		# Real precision damage remains effective; neither a shield gate
		# nor extra adds make a fair follow-up or the unlock unreachable.
		for shot in 4:
			if boss.enabled:
				_shoot_head(gun,boss,3,float(Arsenal.WEAPONS[3].damage),false)
		_check(not boss.enabled and towers.unlocked_ids().has(id) and claimed==[id] and towers.landing(id).is_finite(),
			"follow-up precision kills just the guard and unlocks its own travel: %s"%id)
		claimed.clear()
	if failures==0:
		print("CRACKSHOT WAYPOINT COMBAT PASS: safe ladder, quiet cover, guard response, super burst, and individual travel unlock at four marked relays")
	quit(int(failures>0))
