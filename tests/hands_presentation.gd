extends SceneTree
const Arsenal := preload("res://scripts/arsenal.gd")
const Player := preload("res://scripts/player.gd")
const Guard := preload("res://scripts/enemy.gd")
const Moves := preload("res://scripts/finishers.gd")
const Inspect := preload("res://scripts/weapon_inspect.gd")
const Contact := preload("res://scripts/fitted_grips.gd")
var failures := 0

func _initialize() -> void:
	call_deferred("_run")

func check(ok: bool,detail: String) -> void:
	if not ok:
		failures += 1
		printerr("CRACKSHOT HANDS PRESENTATION FAIL: ",detail)

func expect_sleeve(gun: Arsenal,index: int,hand: Node3D) -> void:
	var sleeve: MeshInstance3D = gun._continuous_sleeves[index]
	var path: PackedVector3Array = sleeve.endpoints()
	var desired := gun._camera.to_local(hand.to_global(Vector3(0,-.016,.058)))
	check(sleeve.is_visible_in_tree() and path[3].is_equal_approx(desired),"single fabric surface reaches actual moving wrist")
	check(path[0].y<-.72 and path[0].z<-.045 and not gun._suit_links[index*2].get_child(0).visible,
		"proximal cut stays beneath visible frame; no overlapping long tubes")
	var baked := sleeve.freeze_for_preview() as MeshInstance3D
	var span := baked.mesh.get_aabb()
	check(span.size.x>.04 and span.size.z>.12,"sampled sleeve follows curve and has cloth volume")
	baked.free()

func _run() -> void:
	var actor := Player.new()
	root.add_child(actor)
	actor.set_physics_process(false)
	var gun := Arsenal.new()
	root.add_child(gun)
	gun.setup(actor,actor.camera)
	gun.set_physics_process(false)
	gun.set_process(false)
	for role in 4:
		gun.select_weapon(role)
		gun.tick_timers(.16)
		gun._process(.16)
		var rig: Dictionary = gun._viewmodel_rigs[role]
		var firing: Node3D = rig.firing
		check(rig.fitted_firing.visible and not firing.get_node("PaddedGlove").visible,"right hand uses the fitted prop-specific grip")
		var index: MeshInstance3D = rig.fitted_firing.get_node("ContactFinger0")
		var outer: PackedVector3Array = index.mesh.surface_get_arrays(0)[Mesh.ARRAY_VERTEX]
		var neutral_path: Array[Vector3] = Contact.rear_finger(role,0,1.0)
		var near := INF
		for pt in outer:
			near = minf(near,(rig.model.to_local(index.to_global(pt))).distance_to(neutral_path[3]))
		check(near<.018,"finger geometry follows its prop-specific fitted contact")
		if role!=2:
			check(rig.fitted_support.visible and not rig.offhand.get_node("PaddedGlove").visible,
				"support fingers wrap actual fore-end in ready state")
		if role==2:
			check(not gun._continuous_sleeves[0].is_visible_in_tree(),"one-hand ready hides the unused sleeve")
		else:
			expect_sleeve(gun,0,rig.offhand)
		expect_sleeve(gun,1,rig.firing)
		check(gun.inspect_weapon(),"each role enters actual inspect")
		gun._process(Inspect.duration(role,false)*.44)
		if role!=2:
			expect_sleeve(gun,0,rig.offhand)
		expect_sleeve(gun,1,rig.firing)
		gun._cancel_inspect()
		gun.magazines[role]-=1
		if role!=1:
			check(gun.reload_weapon(),"reload enters real animated release")
			gun.tick_timers(.18)
			gun._process(.18)
			if role==2:
				check(not rig.offhand.is_visible_in_tree() and not gun._continuous_sleeves[0].is_visible_in_tree(),
					"early one-handed reload has no floating support sleeve")
				var until_reach := gun._reload_duration*.60-.18
				gun.tick_timers(until_reach)
				gun._process(until_reach)
				expect_sleeve(gun,0,rig.offhand)
			if role!=2:
				check(not rig.fitted_support.visible and rig.offhand.get_node("PaddedGlove").visible,
					"support fingers leave the installed grip during reload")
		gun.tick_timers(1.25)
		gun._process(.05)
	var dummy := Guard.new()
	dummy.position = Vector3(0,.01,-1.47)
	root.add_child(dummy)
	dummy.active = false
	await physics_frame
	await physics_frame
	gun._next_finisher = Moves.SIDEARM_STYLES.find(21)
	check(gun.melee_attack(),"actual high sidearm finisher starts")
	gun._melee_elapsed = Arsenal.MELEE_DURATION*.33
	gun._process(.02)
	check(gun._view.position.y<.10 and gun._models[2].visible and not gun._glove.visible,
		"high sidearm windup stays compact, with no floating glove")
	expect_sleeve(gun,1,gun._viewmodel_rigs[2].firing)
	gun._melee_elapsed = Arsenal.MELEE_IMPACT-.01
	gun.tick_timers(.022)
	check(not dummy.enabled and gun._effects.size()==7,"real damaging impact spawns bounded sparks and contact cue")
	for effect: Dictionary in gun._effects:
		var mesh: MeshInstance3D = effect.mesh
		var sphere := mesh.mesh as SphereMesh
		var paint := mesh.material_override as StandardMaterial3D
		check(sphere!=null and sphere.radius<=.065 and paint.albedo_color.a<=.63
			and paint.transparency==BaseMaterial3D.TRANSPARENCY_ALPHA,"no opaque strike polygon; compatibility renderer honors material alpha")
	if failures==0:
		print("CRACKSHOT HANDS PRESENTATION PASS: fitted holds, both continuous sleeves, role-specific inspect, compact windup and bounded alpha strike FX")
	quit(1 if failures else 0)
