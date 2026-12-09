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
	var wall := StaticBody3D.new()
	var wall_collision := CollisionShape3D.new()
	var wall_box := BoxShape3D.new()
	wall_box.size = Vector3(8,4,1)
	wall_collision.shape = wall_box
	wall.add_child(wall_collision)
	root.add_child(wall)
	wall.position = Vector3(14,5,-21)
	await physics_frame
	await physics_frame
	for target: Target in [standard,commander,unrelated]:
		arsenal._damage_ray(Vector3(target.position.x,5,0),Vector3.FORWARD,45.0,31.0,1,Color.WHITE,
			12.0,.44,-1,{},Arsenal.PISTOL_SLOT,false,{},{})
	check(standard.health==0.0,"one unobstructed standard sidearm body hit defeats a regular enemy")
	check(commander.health>100.0 and commander.health<140.0,"commander still takes base sidearm damage")
	check(unrelated.health>100.0 and unrelated.health<140.0,"ordinary damageable objects do not inherit the enemy-only rule")
	check(arsenal._surface_marks.is_empty(),"damageable enemies never carry static scenery impact marks")
	check(arsenal._effects.size()==3,"each resolved enemy hit keeps one brief local cue")
	for impact: Dictionary in arsenal._effects:
		var chips: MeshInstance3D = impact.mesh
		check(chips.mesh is ArrayMesh and float(impact.opacity)<1.0 and not chips.material_override.emission_enabled,
			"real character impacts use translucent pointed chips, not bright spheres")
	for role: int in [1,2,0,3]:
		arsenal._damage_ray(Vector3(14,5,0),Vector3.FORWARD,45.0,15.0,1,Color.WHITE,-1.0,1.0,-1,{},role)
	check(arsenal._surface_marks.size()==3,"pistol, shotgun and sniper place cosmetic scenery marks but Gridline does not")
	for mark: MeshInstance3D in arsenal._surface_marks:
		check(mark.get_parent()==wall and absf(mark.global_position.z+20.496)<.01
			and mark.global_basis.y.normalized().dot(Vector3.BACK)>.999,
			"wall marks stay flush with and attached to the actual ray hit")
	for i in range(80):
		arsenal._damage_ray(Vector3(14+float(i%17)*.04,5,0),Vector3.FORWARD,45.0,15.0,1,Color.WHITE,-1.0,1.0,-1,{},2)
	check(arsenal._surface_marks.size()==Arsenal.ProjectileFeedback.MARK_CAP,"long sessions cap cosmetic mark allocation")
	arsenal._clear_surface_marks()
	await process_frame
	check(wall.get_child_count()==1,"reset removes all cosmetic marks without touching collision")

	for role: int in [2,0,3,1]:
		arsenal.select_weapon(role)
		arsenal.tick_timers(.2)
		arsenal._tick_effects(1.0)
		await process_frame
		var case_count := arsenal._sidearm_cases.size()
		check(arsenal.fire_weapon(),"base shot fires for role %d"%role)
		check(arsenal._shot_visuals.size()==1 and arsenal._shot_visuals[0].lines.size()==(1 if role==1 else 0),
			"ordinary role %d queues expected non-beam/energy art"%role)
		arsenal._flush_shot_visuals()
		var flashes := 0
		var lines := 0
		var kinetic := 0
		var wisp := 0
		for effect: Dictionary in arsenal._effects:
			var fx: MeshInstance3D = effect.mesh
			if fx.name==&"MuzzleFlash":
				flashes += 1
				check(fx.mesh is CylinderMesh and fx.mesh.bottom_radius<fx.mesh.top_radius*.2 and float(effect.life)<.05,
					"barrel feedback is brief and tapered, not a white sphere")
			if fx.name==&"FeatheredShotWisp":
				wisp += 1
				var paint := fx.material_override as StandardMaterial3D
				var mask := paint.albedo_texture.get_image()
				check(fx.mesh is QuadMesh and not paint.no_depth_test and float(effect.opacity)<.4
					and effect.has("velocity") and float(effect.life)<.32
					and mask.get_pixel(0,0).a==0.0 and mask.get_pixel(24,24).a>.25,
					"one soft-edged, depth-tested wisp stays local and translucent")
			lines += int(fx.name==&"ShotTracer")
			if fx.name==&"KineticStreak":
				kinetic += 1
				check(fx.scale.y<=4.001 and is_equal_approx(float(effect.opacity),.86) and effect.has("velocity")
					and fx.mesh is CylinderMesh and fx.mesh.top_radius>=.029 and float(effect.life)<=.139,
					"brighter kinetic streaks stay short, tapered and moving rather than becoming full-length beams")
		check(flashes==1 and lines==(1 if role==1 else 0),"actual emitted effects keep a short flash and only the Gridline optic")
		check(kinetic==(0 if role==1 else 1),"each standard kinetic trigger adds at most one streak")
		check(wisp==(0 if role==1 else 1),"the kinetic roles get one wisp; Gridline keeps only its energy effect")
		check(arsenal._sidearm_cases.size()==case_count+(1 if role==0 else 0),"only Breakbeam ejects a decorative shell on discharge")
		if role==0 and arsenal._sidearm_cases.size()>case_count:
			var shell: Node3D = arsenal._sidearm_cases.back().node
			var old_pos := shell.global_position
			check(shell.name==&"SpentShotgunCase" and shell.get_child_count()==2,"actual Breakbeam prop is red-and-brass, not a dummy cylinder")
			arsenal._tick_sidearm_cases(.04)
			check((shell.global_position-old_pos).dot(actor.camera.global_basis.x)>.03,"spent shell moves away from the fitted receiver")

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
	arsenal._tick_sidearm_cases(4.0)
	check(arsenal._sidearm_cases.is_empty(),"all decorative case nodes expire")
	arsenal.select_weapon(1)
	arsenal.set_commander_reward(&"minigun")
	check(not arsenal._uses_gridline_beam(),"the earned minigun does not inherit Gridline's beam")
	var before_reward_mark := arsenal._surface_marks.size()
	arsenal._damage_ray(Vector3(14,5,0),Vector3.FORWARD,45.0,15.0,1,Color.WHITE,-1.0,1.0,-1,{},1)
	check(arsenal._surface_marks.size()==before_reward_mark+1
		and (arsenal._surface_marks.back() as MeshInstance3D).get_parent()==wall,
		"reward kinetic rounds leave scenery marks without reclassifying Gridline")
	if failures==0:
		print("CRACKSHOT STANDARD SHOT FEEDBACK PASS: clean sidearm takedown only for regular enemy, preserved hit dispatch and brief standard flashes")
	quit(0 if failures==0 else 1)
