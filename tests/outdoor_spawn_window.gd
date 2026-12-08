extends SceneTree
## Witness ordinary streaming from moving eyes, independent of title and
## atlas staging. Track creation of the actual CharacterBody sockets.
const World := preload("res://scripts/open_world.gd")
const WINDOW := 64.0
const SPEED_PER_TICK := 3.8
var failures := 0

class WatchedWorld extends World:
	var observer := Vector3.INF
	var record := false
	var born: Array[Array] = []
	func _spawn_guard(holder: Node3D,id: int,index: int,pos: Vector2,cell_origin: Vector2,
			bucket: Array[CharacterBody3D],platform: float=INF,member_profile: int=-1) -> CharacterBody3D:
		var count:=bucket.size()
		var enemy:=super._spawn_guard(holder,id,index,pos,cell_origin,bucket,platform,member_profile)
		# Returning an already retained pursuer does not add to the bucket.
		if record and is_instance_valid(enemy) and bucket.size()>count:
			born.append([id,index,enemy.global_position.distance_to(observer),
				_map(observer).distance_to(_map(enemy.global_position))])
		return enemy

func _initialize() -> void: call_deferred("_run")

func _run() -> void:
	for layout in [0,1]:
		await _watch_fort(layout)
		await _watch_rural(layout)
	if failures==0: print("CRACKSHOT OUTDOOR SPAWN WINDOW PASS")
	quit(mini(1,failures))

func _watch_fort(layout: int) -> void:
	var world:=WatchedWorld.new()
	world.expansion_mode=layout
	world._frontier_patrol_seed=64011
	root.add_child(world)
	var home: Vector2 = world.site_map(World.GHOSTLIGHT_SITE)
	await _sample(world,home+Vector2(-5,-490),28)
	world.record=true
	await _ride(world,home+Vector2(-5,-490),home+Vector2(-5,120))
	await _ride(world,home+Vector2(-5,120),home+Vector2(-235,187))
	var closest:=INF
	var count:=0
	for entry: Array in world.born:
		if int(entry[0])>=World.FORT_GUARD_ID_START:
			count+=1
			closest=minf(closest,float(entry[3]))
	print("OUTDOOR SPAWN FORT: layout=",layout," guards=",count," min horizontal m=",closest)
	_check(count>=25 and closest>=WINDOW-.03,"busy regular fortress approach stages authored defenders, none new inside its protected window")
	world.free()
	await process_frame

func _watch_rural(layout: int) -> void:
	var world:=WatchedWorld.new()
	world.expansion_mode=layout
	world._frontier_patrol_seed=48101
	root.add_child(world)
	var post:=Vector2(-465,6425)
	var patrol: Array=world._frontier_patrol_for(world._cell(post))
	if patrol.is_empty() or patrol[0]!=31000:
		# Windows can replace the same map cell's surrounding land use.
		# Pick one of that layout's real pre-authored rural bands instead.
		var authored: Vector2i = World.FRONTIER_BAND_CELLS.keys()[0]
		patrol=world._frontier_patrol_for(authored)
		_check(not patrol.is_empty() and patrol[2]==&"band","expanded layout keeps an authored rural group")
		if patrol.is_empty():
			world.free()
			return
		post=patrol[1][0]
	var patrol_id: int=patrol[0]
	var saved_id: String="%d:0"%patrol_id
	var fresh := post-Vector2(350,0)
	await _sample(world,fresh,28)
	world.record=true
	await _ride(world,fresh,post-Vector2(25,0))
	var first:=_find_guard(world,saved_id)
	_check(is_instance_valid(first),"authored rural post reaches the real world on first approach")
	if is_instance_valid(first):
		_check(first.active,"approach activates the real rural actor")
		var first_id:=first.get_instance_id()
		var before:=_count_patrol(world,patrol_id)
		await _ride(world,post-Vector2(25,0),post-Vector2(180,0))
		await _ride(world,post-Vector2(180,0),post-Vector2(27,0))
		var retained:=_find_guard(world,saved_id)
		_check(is_instance_valid(retained) and retained.get_instance_id()==first_id and _count_patrol(world,patrol_id)==before,
			"loaded rural guard activates again without duplication or replacement")
	var closest:=INF
	var count:=0
	for entry: Array in world.born:
		if int(entry[0])<World.FORT_GUARD_ID_START:
			count+=1
			closest=minf(closest,float(entry[3]))
	print("OUTDOOR SPAWN RURAL: layout=",layout," guards=",count," min horizontal m=",closest)
	_check(_count_patrol(world,patrol_id)<=1 and closest>=WINDOW-.03,"fresh rural actors are prepositioned before the player is nearby")
	world.free()
	await process_frame

func _find_guard(world: WatchedWorld,id: String) -> CharacterBody3D:
	for enemy: CharacterBody3D in world.enemies:
		if is_instance_valid(enemy) and str(enemy.get_meta(&"encounter_id",""))==id:
			return enemy
	return null

func _count_patrol(world: WatchedWorld,patrol_id: int) -> int:
	var count:=0
	for entry: Array in world.born:
		count+=int(entry[0]==patrol_id and entry[1]==0)
	return count

func _ride(world: WatchedWorld,a: Vector2,b: Vector2) -> void:
	var steps:=maxi(1,ceili(a.distance_to(b)/SPEED_PER_TICK))
	for index in range(1,steps+1):
		await _sample(world,a.lerp(b,float(index)/steps),1)

func _sample(world: WatchedWorld,p: Vector2,frames: int) -> void:
	world.observer=world._world(p,world._rendered_height(p)+.08)
	for index in frames:
		world.update_view(world.observer,true)
		await physics_frame

func _check(ok:bool,detail:String)->void:
	if not ok:
		failures+=1
		printerr("CRACKSHOT OUTDOOR SPAWN WINDOW FAIL: ",detail)
