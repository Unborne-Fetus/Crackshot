extends SceneTree
## A real Normal avatar and production-spawned ordinary frontier Remnants.
## Map geometry, not flags on the AI, keeps the bystanders out of this duel.
const Basin := preload("res://scripts/open_world.gd")
const Player := preload("res://scripts/player.gd")
const ORIGIN := Vector3(233.58,45.18,-4903.54)
var failures := 0

func _initialize() -> void:
	call_deferred("_run")

func _box(at: Vector3,size: Vector3) -> StaticBody3D:
	var body := StaticBody3D.new()
	var shape := CollisionShape3D.new()
	var cuboid := BoxShape3D.new()
	cuboid.size = size
	shape.shape = cuboid
	body.add_child(shape)
	body.position = at
	root.add_child(body)
	return body

func _case(world: Basin, hidden: bool) -> Dictionary:
	var player := Player.new()
	player.position = ORIGIN+Vector3(0,.05,-10)
	root.add_child(player)
	player.active = true
	player.set_difficulty(Player.Difficulty.NORMAL)
	# Stand still to measure the clock, using the live health and regen code.
	player.lift_passenger = true
	player._frontier_ground = world
	var times: Array[int] = []
	var hits: Array[float] = []
	var first_frame := Engine.get_physics_frames()
	player.damage_received.connect(func(amount: float,_bearing: Vector2) -> void:
		times.append(Engine.get_physics_frames()-first_frame)
		hits.append(amount))
	var enemies: Array[CharacterBody3D] = []
	var first := world._spawn_guard(world,20001,0,world._map(ORIGIN),Vector2.ZERO,enemies,ORIGIN.y)
	first.rotation.y = 0.0
	first.active = true
	var barriers: Array[StaticBody3D] = []
	if hidden:
		barriers.append(_box(ORIGIN+Vector3(7,3,0),Vector3(.65,6,40)))
		barriers.append(_box(ORIGIN+Vector3(26,3,0),Vector3(.65,6,40)))
		for edge in [-20.0,20.0]:
			barriers.append(_box(ORIGIN+Vector3(16.5,3,edge),Vector3(20,6,.65)))
		for i in 2:
			var socket := ORIGIN+Vector3(12.0+i*5,0,2.0)
			var peer := world._spawn_guard(world,20002,i,world._map(socket),Vector2.ZERO,enemies,ORIGIN.y)
			peer.rotation.y = 0.0
			peer.active = true
	var alert_peers := 0
	var any_guard_tell := false
	for frame in 560:
		await physics_frame
		any_guard_tell = any_guard_tell or first.warning>0.0
		for peer in enemies:
			if peer!=first and peer.active and (peer.is_pursuing() or peer.warning>0.0):
				alert_peers += 1
	var result := {"times":times,"hits":hits,"health":player.health,"alert_frames":alert_peers,"tell":any_guard_tell}
	player.queue_free()
	for enemy in enemies:
		enemy.active = false
		enemy.queue_free()
	for barrier in barriers:
		barrier.queue_free()
	await physics_frame
	await physics_frame
	return result

func _check(ok: bool,message: String) -> void:
	if not ok:
		failures += 1
		printerr("FRONTIER LOCAL SKIRMISH FAIL: ",message)

func _run() -> void:
	var world := Basin.new()
	world.defer_initialization = true
	root.add_child(world)
	_box(ORIGIN-Vector3.UP*.5,Vector3(100,1,100))
	var solo := await _case(world,false)
	var hidden := await _case(world,true)
	print("FRONTIER NORMAL LOCAL SKIRMISH -- solo ",solo,"; two covered bystanders ",hidden)
	_check(solo.times.size()>=4 and solo.health>0.0 and solo.tell and hidden.tell,
		"the baseline Normal duel has sustained pressure, visible tells and a surviving control")
	_check(hidden.alert_frames==0,"the two covered neighbors never join the encounter")
	var same_cadence: bool = solo.times.size()==hidden.times.size()
	if same_cadence:
		for i in solo.times.size():
			same_cadence = same_cadence and absi(solo.times[i]-hidden.times[i])<=1
	_check(same_cadence and solo.hits==hidden.hits and is_equal_approx(solo.health,hidden.health),
		"covered, uninvolved neighbors cannot silently suppress solo encounter pressure")
	if failures==0:
		print("CRACKSHOT FRONTIER LOCAL SKIRMISH PASS")
	quit(int(failures>0))
