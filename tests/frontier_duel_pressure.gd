extends SceneTree

const Basin := preload("res://scripts/open_world.gd")
const Player := preload("res://scripts/player.gd")
const ORIGIN := Vector3(233.58,45.18,-4903.54)
var failures := 0

func _initialize() -> void:
	call_deferred("_run")

func _expect(ok: bool,label: String) -> void:
	if not ok:
		failures += 1
		printerr("FRONTIER DUEL PRESSURE FAIL: ",label)

func _duel(basin: Node3D, mode: int, legacy: bool) -> Vector2:
	var avatar := Player.new()
	avatar.position = ORIGIN+Vector3(0,.05,-10)
	root.add_child(avatar)
	avatar.active = true
	avatar.lift_passenger = true # Stationary control without disabling the production regen clock.
	avatar.set_difficulty(mode)
	var hits: Array[int] = []
	avatar.damage_received.connect(func(_damage: float,_bearing: Vector2) -> void:
		hits.append(Engine.get_physics_frames()))
	var guards: Array[CharacterBody3D] = []
	var guard := basin._spawn_guard(basin,20001,0,basin._map(ORIGIN),Vector2.ZERO,guards,ORIGIN.y) as CharacterBody3D
	# Isolate damage from the independently tested skirmish timing.
	guard.small_skirmish_pressure = false
	if legacy:
		guard.attack_damage = 8.0
	guard.rotation.y = 0.0
	guard.active = true
	for index in 495:
		await physics_frame
	var result := Vector2(float(hits.size()),avatar.health)
	guard.active = false
	guard.queue_free()
	avatar.queue_free()
	await physics_frame
	return result

func _run() -> void:
	var basin := Basin.new()
	basin.defer_initialization = true
	root.add_child(basin)
	var floor := StaticBody3D.new()
	var collider := CollisionShape3D.new()
	var shape := BoxShape3D.new()
	shape.size = Vector3(55,1,55)
	collider.shape = shape
	floor.position = ORIGIN-Vector3.UP*.50
	floor.add_child(collider)
	root.add_child(floor)
	var health: Array[float] = []
	for mode in [Player.Difficulty.EASY,Player.Difficulty.NORMAL,Player.Difficulty.HARD]:
		var legacy := await _duel(basin,mode,true)
		var revised := await _duel(basin,mode,false)
		print("FRONTIER DUEL mode %d after 8.25s: legacy %d hits / %.1f HP; revised %d hits / %.1f HP"%[mode,legacy.x,legacy.y,revised.x,revised.y])
		_expect(legacy.x>=3 and legacy.x==revised.x,"pressure increases without extra landed attacks")
		_expect(revised.y>0.0 and legacy.y-revised.y>=(1.0 if mode==Player.Difficulty.EASY else 5.0),"more pressure in this exposure window without forcing defeat")
		health.append(revised.y)
	_expect(health[0]>90.0,"Easy still absorbs and quickly recovers from isolated pressure")
	_expect(health[0]>health[1] and health[1]>health[2],"the three difficulties remain distinct")
	var guards: Array[CharacterBody3D] = []
	var hub := basin._spawn_guard(basin,30000,0,basin._map(ORIGIN),Vector2.ZERO,guards,ORIGIN.y)
	var fort := basin._spawn_guard(basin,Basin.FORT_GUARD_ID_START,0,basin._map(ORIGIN),Vector2.ZERO,guards,ORIGIN.y)
	_expect(hub.attack_damage==8.0 and fort.attack_damage==8.0,"Meridian approach and garrison damage unchanged")
	if failures==0:
		print("CRACKSHOT FRONTIER DUEL PRESSURE PASS")
	quit(0 if failures==0 else 1)
