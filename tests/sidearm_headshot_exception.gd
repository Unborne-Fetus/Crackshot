extends SceneTree

const Arsenal := preload("res://scripts/arsenal.gd")
const Actor := preload("res://scripts/player.gd")
const Guard := preload("res://scripts/enemy.gd")
const Sentry := preload("res://scripts/fortress_turret.gd")
const Commander := preload("res://scripts/commander.gd")
var failures := 0

func _initialize() -> void:
	call_deferred("_run")

func _check(ok: bool,label: String) -> void:
	if not ok:
		failures += 1
		printerr("SIDEARM HEADSHOT EXCEPTION FAIL: ",label)

func _fire_at(gear: Arsenal,at: Vector3,role := Arsenal.PISTOL_SLOT) -> void:
	var source := at+Vector3.BACK*8.0
	gear._damage_ray(source,source.direction_to(at),20.0,30.0,1,Color.WHITE,
		-1.0,1.0,-1,{},role,false,{},{})

func _guard(x: float,armor: bool) -> Guard:
	var guard := Guard.new()
	guard.exterior_creature = true
	guard.sidearm_headshot_only = armor
	guard.max_health=500.0
	guard.position = Vector3(x,2,-12)
	root.add_child(guard)
	guard.set_physics_process(false)
	return guard

func _run() -> void:
	var player := Actor.new()
	root.add_child(player)
	player.set_physics_process(false)
	var gear := Arsenal.new()
	root.add_child(gear)
	gear.setup(player,player.camera)
	gear.set_process(false)
	gear.set_physics_process(false)
	var ordinary := _guard(1.0,false)
	var exception := _guard(5.0,true)
	var sentry := Sentry.new()
	sentry.setup("weak_point_fixture",{})
	sentry.position=Vector3(10.0,2,-12)
	root.add_child(sentry)
	sentry.set_physics_process(false)
	var commander := Commander.new()
	commander.configure_commander(0)
	commander.position=Vector3(15,2,-12)
	root.add_child(commander)
	commander.set_physics_process(false)
	await physics_frame
	await physics_frame
	_fire_at(gear,ordinary.global_position+Vector3.UP*.52)
	_check(not ordinary.enabled,"ordinary live Remnant still falls to an unobstructed body shot")
	_fire_at(gear,exception.global_position+Vector3.UP*.52)
	_check(exception.enabled and is_equal_approx(exception.health,470.0),"explicit armored opt-in takes ordinary body damage")
	_fire_at(gear,exception._head_collision.global_position)
	_check(not exception.enabled,"actual fitted head is still a one-hit weakness on an opted-in Remnant")
	_fire_at(gear,sentry.global_position+Vector3.UP*.65)
	_check(sentry.enabled and is_equal_approx(sentry.health,115.0),"armored hostile sentry base still takes normal damage")
	_fire_at(gear,sentry._head_shapes[0].global_position,1)
	_check(sentry.enabled and sentry.health<115.0,"the sentry head exception does not grant lethality to other roles")
	_fire_at(gear,sentry._head_shapes[0].global_position)
	_check(not sentry.enabled,"fitted sentry head now has a sidearm one-hit weakness")
	_fire_at(gear,commander._head_collision.global_position)
	_check(commander.enabled and commander.health>0.0 and commander.health<commander.max_health,
		"a real commander head hit still obeys its own damage and armor")
	if failures==0:
		print("CRACKSHOT SIDEARM HEADSHOT EXCEPTION PASS: clean ordinary body, armored body/head, sentry weak point, protected commander")
	quit(int(failures>0))
