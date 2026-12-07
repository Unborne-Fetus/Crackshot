extends SceneTree

const Guard = preload("res://scripts/enemy.gd")
const Boss = preload("res://scripts/commander.gd")
const Guns = preload("res://scripts/arsenal.gd")
const RifleRange := 1000.0
var failures := 0
var guns
var actor: CharacterBody3D
var cam: Camera3D

func _initialize() -> void:
	call_deferred("_run")

func expect(ok: bool,label: String) -> void:
	if not ok:
		failures += 1
		printerr("HEADSHOTS FAIL: ",label)

func ticks(n: int) -> void:
	for _i in n:
		await physics_frame

func guard(x: float,boss: bool=false) -> CharacterBody3D:
	var unit = Boss.new() if boss else Guard.new()
	if boss:
		unit.configure_commander(5)
	else:
		unit.max_health = 500.0
	unit.position = Vector3(x,0.02,0)
	root.add_child(unit)
	unit.active = false
	return unit

func shot(unit: CharacterBody3D,slot: int,distance: float,to_head:=true) -> void:
	var at: Vector3 = unit._head_collision.global_position if to_head else unit.aim_point()
	var origin := at+Vector3.BACK*distance
	var hit: Dictionary = guns._ray(origin,at,guns._exclusions())
	expect(hit.get("collider")==unit and unit.is_head_hit(int(hit.get("shape",-1)))==to_head,"fixture ray selects a real head or torso")
	guns._damage_ray(origin,Vector3.FORWARD,RifleRange,17.0,1,Color.WHITE,-1.0,1.0,-1,{},slot)

func _run() -> void:
	actor = CharacterBody3D.new()
	root.add_child(actor)
	cam = Camera3D.new()
	actor.add_child(cam)
	guns = Guns.new()
	root.add_child(guns)
	guns.setup(actor,cam)
	guns.active = false
	var pistol := guard(3.0)
	var auto := guard(6.0)
	var rifle := guard(9.0)
	var far_shotgun := guard(12.0)
	var close_shotgun := guard(15.0)
	var commander := guard(18.0,true)
	var torso := guard(21.0)
	var launcher := guard(24.0)
	var minigun := guard(27.0)
	var rocket_commander := guard(32.0,true)
	var armored_torso := guard(36.0)
	armored_torso.sidearm_headshot_only = true
	await ticks(3)
	shot(pistol,2,14.0)
	shot(auto,1,34.0)
	guns.magazines[3] = 1
	shot(rifle,3,480.0)
	shot(far_shotgun,0,7.0)
	shot(close_shotgun,0,2.1)
	shot(commander,1,12.0)
	shot(torso,2,8.0,false)
	shot(armored_torso,2,8.0,false)
	expect(not pistol.enabled and not auto.enabled and not rifle.enabled,"a clean head hit kills a full-health target with each stock bullet weapon")
	expect(guns.magazines[3]==12,"Farline retains headshot refill")
	expect(far_shotgun.enabled and is_equal_approx(far_shotgun.health,483.0) and not close_shotgun.enabled,"shotgun head impacts at range are normal, while point-blank is lethal")
	expect(commander.enabled and is_equal_approx(commander.max_health-commander.health,17.0*1.85),
		"clean automatic head hit deals finite weak-point damage to an armored commander")
	expect(not torso.enabled,"an ordinary Remnant falls to a real sidearm torso collision")
	expect(armored_torso.enabled and is_equal_approx(armored_torso.health,483.0),
		"an explicitly armored Remnant keeps normal damage at the same torso collision")
	var head: Vector3 = launcher._head_collision.global_position
	cam.global_position = head+Vector3.BACK*8.0
	guns._fire_commander_rocket(false)
	for _i in 12:
		guns._tick_commander_rockets(1.0/60.0)
	expect(not launcher.enabled,"direct rocket collision with an ordinary head is lethal")
	head = rocket_commander._head_collision.global_position
	cam.global_position = head+Vector3.BACK*8.0
	guns._fire_commander_rocket(false)
	for _i in 12:
		guns._tick_commander_rockets(1.0/60.0)
	expect(rocket_commander.enabled and rocket_commander.max_health-rocket_commander.health>=286.0
		and rocket_commander.health>=rocket_commander.max_health*.65,
		"direct rocket head hit plus blast only removes a fraction of healthy commander armor")
	head = minigun._head_collision.global_position
	cam.global_position = head+Vector3.BACK*6.0
	guns.active = true
	guns.set_commander_reward(&"minigun")
	guns.select_weapon(1)
	guns.tick_timers(1.0)
	expect(guns.fire_weapon() and not minigun.enabled,"unlocked Minigun uses the same lethal headshot rule")
	if failures==0:
		print("CRACKSHOT HEADSHOTS PASS: real colliders, lethal bullet and direct rocket hits, shotgun range and armored commander exceptions")
	quit(0 if failures==0 else 1)
