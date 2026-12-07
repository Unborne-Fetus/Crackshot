extends SceneTree

const Arsenal := preload("res://scripts/arsenal.gd")
const Actor := preload("res://scripts/player.gd")
var failures := 0

class Target extends CharacterBody3D:
	var health := 140.0
	var is_commander := false
	func take_damage(amount: float) -> void:
		health = maxf(0.0,health-amount)

func _initialize() -> void:
	_run.call_deferred()

func check(ok: bool,label: String) -> void:
	if not ok:
		failures += 1
		printerr("STANDARD SHOT FEEDBACK FAIL: ",label)

func add_target(x: float,commander: bool,enemy: bool) -> Target:
	var target := Target.new()
	target.is_commander = commander
	var collision := CollisionShape3D.new()
	var shape := BoxShape3D.new()
	shape.size = Vector3.ONE
	collision.shape = shape
	target.add_child(collision)
	if enemy:
		target.add_to_group(&"arena_enemy")
	root.add_child(target)
	target.position = Vector3(x,5,-21)
	return target

func _run() -> void:
	var actor := Actor.new()
	root.add_child(actor)
	actor.set_physics_process(false)
	actor.set_process(false)
	var arsenal := Arsenal.new()
	root.add_child(arsenal)
	arsenal.setup(actor,actor.camera)
	arsenal.set_process(false)
	arsenal.set_physics_process(false)
	var standard := add_target(2.0,false,true)
	var commander := add_target(4.0,true,true)
	var unrelated := add_target(6.0,false,false)
	await physics_frame
	await physics_frame
	for target: Target in [standard,commander,unrelated]:
		arsenal._damage_ray(Vector3(target.position.x,5,0),Vector3.FORWARD,45.0,31.0,1,Color.WHITE,
			12.0,.44,-1,{},Arsenal.PISTOL_SLOT,false,{},{})
	check(standard.health==0.0,"one unobstructed standard sidearm body hit defeats a regular enemy")
	check(commander.health>100.0 and commander.health<140.0,"commander still takes base sidearm damage")
	check(unrelated.health>100.0 and unrelated.health<140.0,"ordinary damageable objects do not inherit the enemy-only rule")
	for role: int in [2,0,3,1]:
		arsenal.select_weapon(role)
		arsenal.tick_timers(.2)
		arsenal._tick_effects(1.0)
		await process_frame
		check(arsenal.fire_weapon(),"base shot fires for role %d"%role)
		check(arsenal._shot_visuals.size()==1 and arsenal._shot_visuals[0].lines.size()==(1 if role==1 else 0),
			"ordinary role %d queues expected non-beam/energy art"%role)
		arsenal._flush_shot_visuals()
		var flashes := 0
		var lines := 0
		for effect: Dictionary in arsenal._effects:
			var fx: MeshInstance3D = effect.mesh
			if fx.name==&"MuzzleFlash":
				flashes += 1
				check(fx.mesh is CylinderMesh and fx.mesh.bottom_radius<fx.mesh.top_radius*.2 and float(effect.life)<.05,
					"barrel feedback is brief and tapered, not a white sphere")
			if fx.mesh is SphereMesh and fx.global_position.distance_to(arsenal._barrel_end.global_position)<.4:
				check(float(effect.get("opacity",1.0))<=.2,"near-barrel wisps are translucent")
			lines += int(fx.name==&"ShotTracer")
		check(flashes==1 and lines==(1 if role==1 else 0),"actual emitted effects keep a short flash and only the Gridline optic")
	for role: int in [2,0,3,1]:
		arsenal.select_weapon(role)
		arsenal.tick_timers(.4)
		arsenal._tick_effects(1.0)
		await process_frame
		arsenal.super_remaining = 2.0
		check(arsenal.fire_weapon(),"Super presentation fixture fires for role %d"%role)
		check(arsenal._shot_visuals.size()==1 and arsenal._shot_visuals[0].lines.size()==(1 if role==1 else 0),
			"only Gridline queues an energy beam even when a Super is active")
		arsenal._flush_shot_visuals()
		arsenal.super_remaining = 0.0
	arsenal.select_weapon(1)
	arsenal.set_commander_reward(&"minigun")
	check(not arsenal._uses_gridline_beam(),"the earned minigun does not inherit Gridline's beam")
	if failures==0:
		print("CRACKSHOT STANDARD SHOT FEEDBACK PASS: clean sidearm takedown only for regular enemy, preserved hit dispatch and brief standard flashes")
	quit(0 if failures==0 else 1)
