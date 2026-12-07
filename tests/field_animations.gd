extends SceneTree

const Enemy = preload("res://scripts/enemy.gd")
const Arsenal = preload("res://scripts/arsenal.gd")
const Player = preload("res://scripts/player.gd")
const Choreo = preload("res://scripts/enemy_choreography.gd")
const Finishers = preload("res://scripts/finishers.gd")
const Extras = preload("res://scripts/finisher_additions.gd")
var failures := 0

class Target extends CharacterBody3D:
	var active := true
	var is_crouched := false
	var is_sliding := false
	var is_sprinting := false
	var _finisher_locked := true
	var health := 500.0
	func take_damage(amount: float) -> void:
		health -= amount

func _initialize() -> void:
	call_deferred("_run")

func expect(ok: bool, label: String) -> void:
	if not ok:
		failures += 1
		printerr("FIELD ANIMATION FAIL: ",label)

func ticks(n: int) -> void:
	for _i in n:
		await physics_frame

func guard(at: Vector3, exterior: bool=false, crowd: bool=false) -> CharacterBody3D:
	var foe := Enemy.new()
	foe.position = at
	foe.exterior_creature = exterior
	foe.fortress_crowd = crowd
	foe.spawn_delay = 4.0
	root.add_child(foe)
	return foe

func assert_unique(fingerprints: Array,label: String) -> void:
	for i in fingerprints.size():
		for j in range(i):
			expect(fingerprints[i]!=fingerprints[j],"%s: animation %d and %d have identical poses"%[label,i,j])

func arcade_presentation() -> void:
	var routes: Array = []
	for style: int in range(Finishers.ARCADE_START,Finishers.ARCADE_START+Finishers.ARCADE_PATHS.size()):
		var opening := Finishers.hands(style,0.0)
		var closing := Finishers.hands(style,1.0)
		var previous := opening
		var route := []
		expect(style in Finishers.SIDEARM_STYLES and not Finishers.sidearm_pulse(style),
			"arcade variant is in rotation but never adds a discharge")
		expect((opening.weapon_pos as Vector3).is_equal_approx(closing.weapon_pos) and (opening.weapon_rot as Vector3).is_equal_approx(closing.weapon_rot),
			"the flourish opens and closes at the same carry point")
		for tick in range(1,121):
			var t := float(tick)/120.0
			var current := Finishers.hands(style,t)
			var pos: Vector3 = current.weapon_pos
			var rot: Vector3 = current.weapon_rot
			expect(pos.is_finite() and rot.is_finite() and pos.distance_to(previous.weapon_pos)<.10
				and rot.distance_to(previous.weapon_rot)<.27,"120Hz sampling detects any discontinuous pose")
			expect(not current.left_visible and not current.right_visible and pos.z<.18 and pos.y>-.35
				and absf(pos.x)<.33,"pose stays in its held-model framing envelope")
			if tick in [24,49,68,86]:
				route.append(pos)
			previous = current
		for earlier: Array in routes:
			var separation := 0.0
			for j in route.size():
				separation += (route[j] as Vector3).distance_to(earlier[j])
			expect(separation>.60,"new routes differ substantially across four beats")
		routes.append(route)

func moving_finisher_continuity() -> void:
	for exterior: bool in [false,true]:
		var foe := guard(Vector3(0,.03,12),exterior)
		foe.global_rotation.y = .42
		foe.phase = 1.29
		foe._pose_motion(.57)
		var left_before: Transform3D = foe.leg_left.global_transform
		var right_before: Transform3D = foe.leg_right.global_transform
		var foot_before: Transform3D = foe._feet[0].global_transform if not exterior else Transform3D.IDENTITY
		foe.velocity = Vector3(2.1,0,.4)
		var origin: Vector3 = foe.global_position
		var chest: Transform3D = foe._finisher_torso.global_transform
		foe.begin_finisher(Vector3(-4,.03,13))
		expect(foe._finisher_torso.global_transform.is_equal_approx(chest),"the existing chest pose is preserved on entry")
		expect(foe.leg_left.global_transform.is_equal_approx(left_before)
			and foe.leg_right.global_transform.is_equal_approx(right_before),
			"both hips or mantle pivots retain the exact live pose at handoff")
		if not exterior:
			expect(foe._feet[0].global_transform.is_equal_approx(foot_before),"no ankle snap when the action takes over from a stride")
		var plate: Transform3D = foe._finisher_torso.transform
		var prior: Vector3 = origin
		var early_motion := 0.0
		for f in range(121):
			var phase := float(f)/120
			if f==68:
				foe.take_damage(10000.0)
			foe.pose_finisher(smoothstep(0.0,.3,phase),smoothstep(.567,.64,phase)*(1.0-smoothstep(.64,.84,phase)),
				smoothstep(.60,.99,phase),phase)
			expect(absf(foe.global_rotation.y-.42)<.001,"hold never turns the target into a staged pose")
			expect(foe._finisher_torso.transform.is_equal_approx(plate),"the chest plate does not bend, translate or shear against its frame")
			var drift: float = foe.global_position.distance_to(prior)
			expect(drift<.045,"no scripted step or teleport")
			if f>2 and f<18:
				early_motion += drift
			prior=foe.global_position
		expect(early_motion>.18 and foe.global_position.x>origin.x+.40,"normal movement carries into the reaction instead of stopping at entry")
		expect(foe.visible and not foe.enabled,"actual hit remains the outcome; body is visible through the reaction")
		foe.end_finisher()
		foe.reset_enemy()
		expect(foe.visible and foe.enabled and foe._visual_root.transform.is_equal_approx(Transform3D.IDENTITY),
			"reset releases the pose and restores the whole rig")
		foe.free()

func finisher_support_contact() -> void:
	for movement: Vector3 in [Vector3(2.1,0,.4),Vector3(-2.1,0,-.4)]:
		var foe := guard(Vector3(0,.03,12))
		foe.global_rotation.y = .42
		foe.phase = 1.29
		foe._pose_motion(.57)
		foe.velocity = movement
		var feet: Array[Node3D] = foe._feet
		var start: Array[Vector3] = [feet[0].global_position,feet[1].global_position]
		foe.begin_finisher(Vector3.ZERO)
		var planted_first: Vector3
		var planted_second: Vector3
		var first: int = foe._stride_first
		var first_lift := 0.0
		var second_lift := 0.0
		for f in range(101):
			var phase := f/120.0
			foe.pose_finisher(smoothstep(0,.30,phase),0.0,0.0,phase)
			if phase>.11 and phase<.23:
				first_lift = maxf(first_lift,feet[first].global_position.y-start[first].y)
			if phase>.35 and phase<.50:
				second_lift = maxf(second_lift,feet[1-first].global_position.y-start[1-first].y)
			if f==42:
				planted_first = feet[first].global_position
			if f>42:
				expect(feet[first].global_position.distance_to(planted_first)<.019,
					"the first landed ankle stays planted while the other foot comes through")
			if f==76:
				planted_second = feet[1-first].global_position
			if f>76:
				expect(feet[1-first].global_position.distance_to(planted_second)<.019,"the second foot settles without drifting")
		expect(first_lift>.043 and second_lift>.043,"catch steps alternate with visible toe clearance")
		expect((planted_first-start[first]).dot(movement.normalized())>.25
			and (planted_second-start[1-first]).dot(movement.normalized())>.25,
			"both feet carry through in the actor’s actual incoming direction")
		foe.end_finisher()
		foe.free()

func finishers() -> void:
	finisher_support_contact()
	arcade_presentation()
	var player := Player.new()
	player.position = Vector3(0,.01,20)
	root.add_child(player)
	player.set_physics_process(false)
	var arsenal := Arsenal.new()
	root.add_child(arsenal)
	arsenal.setup(player,player.camera)
	arsenal.set_physics_process(false)
	arsenal.set_process(false)
	var foe := guard(Vector3(0,.03,18.36))
	foe.active = false
	await ticks(3)
	var signatures := []
	arsenal.select_weapon(1)
	var ammo_before := arsenal.magazines.duplicate()
	arsenal._next_finisher = 0
	for i in Finishers.SIDEARM_STYLES.size():
		arsenal._melee_remaining = 0
		foe.reset_enemy()
		player.relocate_player(Vector3(0,.01,20))
		await ticks(2)
		expect(arsenal.melee_attack(),"regular input dispatch: "+Finishers.SIDEARM_NAMES[i])
		expect(arsenal._finisher_style==Finishers.SIDEARM_STYLES[i],"new finisher rotates into normal melee: "+Finishers.SIDEARM_NAMES[i])
		var frames := []
		for sample: float in [.30,.56,.72]:
			arsenal._melee_elapsed = Arsenal.MELEE_DURATION*sample
			for _j in 10:
				arsenal._process(1.0/60.0)
			frames.append(arsenal._view.transform)
		expect(arsenal._models[2].is_visible_in_tree() and not arsenal._models[1].is_visible_in_tree()
			and not arsenal._glove.visible and not arsenal._melee_boot.visible,
			"all normal variants show the revolver with its fitted hands, not the old combat props")
		expect(arsenal.slot==1 and arsenal.magazines==ammo_before,
			"presentation never swaps the selected weapon or spends its ammo")
		arsenal._melee_elapsed = Arsenal.MELEE_IMPACT-.01
		arsenal._physics_process(.02)
		expect(not foe.enabled,"new finisher deals damage at original contact beat")
		arsenal.cancel_finisher()
		expect(not arsenal._glove.visible and not arsenal._grab_glove.visible and not player._finisher_locked
			and arsenal._models[1].visible and not arsenal._models[2].visible and arsenal.magazines==ammo_before,
			"finish or cancellation restores selected slot, magazine, camera and props")
		signatures.append(frames)
	assert_unique(signatures,"first-person finishers")
	foe.free()
	arsenal.free()
	player.free()

func deaths(foe: CharacterBody3D, legacy: int, total: int) -> void:
	var names: Array = Choreo.REMNANT_NAMES if foe.exterior_creature else Choreo.DUMMY_NAMES
	var signatures := []
	var seen := {}
	for i in total:
		foe.reset_enemy()
		foe.active = false
		await ticks(2)
		var pivots: Array[Node3D] = []
		var live: Array[Transform3D] = []
		if not foe.exterior_creature:
			pivots.assign([foe._visual_root,foe._finisher_torso,foe._head,foe.leg_left,foe.leg_right])
			pivots.append_array(foe._arms)
			pivots.append_array(foe._forearms)
			pivots.append_array(foe._knees)
			if is_instance_valid(foe._practice_display):
				pivots.append_array(foe._practice_arms)
				pivots.append_array(foe._practice_forearms)
				pivots.append(foe._practice_display)
			for j in pivots.size():
				pivots[j].rotate_x(.14+float(j)*.035)
				live.append(pivots[j].transform)
		else:
			pivots.append_array(foe._wisps)
			for ember: Node3D in pivots:
				expect(is_zero_approx(ember.rotation.x) and is_zero_approx(ember.rotation.z),
					"a revived Remnant drops the prior ember defeat pitch and roll")
			foe.phase = 2.1+float(i)*.37
			foe._pose_motion(.72,false,Vector2(.57,-.82))
			for ember: Node3D in pivots:
				live.append(ember.transform)
		foe.take_damage(foe.max_health)
		if not live.is_empty():
			foe._advance_shot_death(0.0)
			for j in pivots.size():
				expect(pivots[j].transform.is_equal_approx(live[j]),"defeat starts from the actual live rig, pivot %d"%j)
			foe._advance_shot_death(1.0/60.0)
			for j in pivots.size():
				var angle := live[j].basis.get_rotation_quaternion().angle_to(pivots[j].basis.get_rotation_quaternion())
				expect(angle<(.18 if foe.exterior_creature else .12),"defeat eases through the first tick, pivot %d"%j)
				if foe.exterior_creature:
					expect(live[j].origin.distance_to(pivots[j].position)<.045,"ember does not snap to its idle origin")
		var style: int = foe._shot_death_style
		expect(foe.visible and not foe.can_lock(),"death visible but never targetable")
		await ticks(22)
		expect(foe.visible and foe.collision.disabled and foe._head_collision.disabled,"animated enemy has no blocking hitboxes")
		if foe.exterior_creature:
			var departed := false
			for j in pivots.size():
				departed = departed or not pivots[j].transform.is_equal_approx(live[j])
			expect(departed,"embers release into the authored shedding arc")
		if style>=legacy:
			seen[style] = true
			signatures.append([foe._visual_root.transform,foe._arms[0].rotation,foe._arms[1].rotation])
		await ticks(62)
		expect(not foe.visible and foe._shot_death_time<0.0,"death animation ends cleanly")
		if foe.exterior_creature:
			expect(foe._shot_death_live_embers.is_empty(),"completed defeat releases ember snapshot")
	expect(seen.size()==names.size(),"dispatch cycles all authored deaths")
	assert_unique(signatures,"shot deaths")
	foe.free()

func gestures() -> void:
	var target := Target.new()
	target.position = Vector3(0,0,-5)
	var hit := CollisionShape3D.new()
	var capsule := CapsuleShape3D.new()
	capsule.radius = .30
	capsule.height = 1.80
	hit.position.y = .90
	hit.shape = capsule
	target.add_child(hit)
	target.add_to_group(&"player")
	root.add_child(target)
	var signatures := []
	for cue in Choreo.CUE_NAMES.size():
		var foe := guard(Vector3(0,.03,0))
		foe.notice_radius = 0.0 if cue<Choreo.Cue.SPOTTED else 16.0
		await ticks(3)
		var at := target.global_position
		match cue:
			Choreo.Cue.SCATTER:
				foe.scatter_from(at)
			Choreo.Cue.INVESTIGATE:
				foe.register_projectile_hit(at)
			Choreo.Cue.RELAY:
				foe.receive_sighting(at)
			Choreo.Cue.FOOTSTEP:
				foe.hear_footstep(target,Vector3(0,0,-2),16.0)
			Choreo.Cue.GUNSHOT:
				foe.hear_gunshot(at)
			Choreo.Cue.BODY:
				foe.receive_body_report(at)
			Choreo.Cue.RETREAT:
				foe.notice_finisher(target,at,1.34)
			Choreo.Cue.SPOTTED:
				foe._suspicion = .99
				await ticks(3)
			Choreo.Cue.HIT:
				foe.take_damage(1.0)
			Choreo.Cue.LOST:
				foe._pursuing = true
				foe._last_seen_player = Vector3(.02,0,.20)
				foe._pursuit_memory = 5.0
				foe.rotation.y = PI
				await ticks(2)
				foe.notice_radius = 0.0
			Choreo.Cue.ABORT:
				foe.warning = .28
				foe.rotation.y = PI
				await ticks(2)
				foe.notice_radius = 0.0
		expect(foe._gesture==cue,"actual AI event selects "+Choreo.CUE_NAMES[cue])
		await ticks(11)
		var posed := [foe._head.rotation,foe._finisher_torso.rotation,foe._arms[0].rotation,foe._arms[1].rotation]
		var logical := foe.global_transform
		var stride := Vector2(foe.velocity.x,foe.velocity.z).length()/4.5
		foe._pose_motion(stride,false)
		expect(foe.global_transform.is_equal_approx(logical),"gesture never moves collision capsule")
		expect(posed!=[foe._head.rotation,foe._finisher_torso.rotation,foe._arms[0].rotation,foe._arms[1].rotation],"real rig played "+Choreo.CUE_NAMES[cue])
		signatures.append(posed)
		await ticks(73)
		expect(foe._gesture!=cue,"gesture expires instead of sticking: "+Choreo.CUE_NAMES[cue])
		foe.free()
	assert_unique(signatures,"enemy gestures")
	target.free()

func practice_cue_blend() -> void:
	var foe := Enemy.new()
	foe.position = Vector3(0,.03,0)
	foe.active = false
	foe.set_meta(&"awareness_squad",&"tutorial")
	root.add_child(foe)
	if not is_instance_valid(foe._practice_display):
		expect(false,"tutorial guard has the production practice presentation rig")
		foe.free()
		return
	foe.phase = 2.35
	var stride := .43
	var proxy: Transform3D = foe._head_collision.transform
	var root_pose: Transform3D = foe.global_transform
	foe._cue_visual(Choreo.Cue.SCATTER)
	var time: float = Choreo.LENGTH[Choreo.Cue.SCATTER]
	for progress: float in [0.0,.01,.21,.99]:
		foe._gesture_time = time*progress
		foe._pose_motion(stride,false)
		Choreo.gesture(foe,foe._gesture,progress)
		foe._pose_practice_support(stride)
		# Capture control pose at the same logical pose: the separate IK rig
		# compensates the visible display for its animated parent transform.
		var grip: Transform3D = foe._practice_display.transform
		var arm := foe._practice_arms[0].basis
		var elbow := foe._practice_forearms[1].basis
		foe._pose_practice_cue_blend(stride)
		if progress in [0.0,.99]:
			expect(grip.is_equal_approx(foe._practice_display.transform)
				and arm.is_equal_approx(foe._practice_arms[0].basis)
				and elbow.is_equal_approx(foe._practice_forearms[1].basis),"zero cue weight keeps both support hands and held display in place")
		elif progress==.01:
			expect(arm.get_rotation_quaternion().angle_to(foe._practice_arms[0].basis.get_rotation_quaternion())<.075,
				"first nonzero cue tick eases instead of replacing the support-arm basis")
		else:
			expect(foe._practice_arms[0].basis.is_equal_approx(foe._arms[0].basis)
				and foe._practice_display.transform.is_equal_approx(foe._practice_display_home),"full cue still reaches the authored reaction silhouette and display pose")
		expect(foe.global_transform.is_equal_approx(root_pose) and foe._head_collision.transform.is_equal_approx(proxy),
			"cosmetic hand blend does not update actor or collision transforms")
	foe.free()

func carry_defeat_motion() -> void:
	var foe := Enemy.new()
	foe.active = false
	root.add_child(foe)
	foe.rotation.y = .46
	var directions: Array[Vector3] = [Vector3.ZERO,Vector3.RIGHT,Vector3.LEFT,Vector3.FORWARD]
	var poses: Array[Vector3] = []
	for direction in directions:
		foe.reset_enemy()
		foe.rotation.y = .46
		foe._shot_death_count = 5
		foe.velocity = foe.global_basis*direction*6.0
		var baseline := foe.global_transform
		var visual := foe._visual_root.transform
		foe.take_damage(foe.max_health+1.0)
		foe._advance_shot_death(0.0)
		expect(foe._visual_root.transform.is_equal_approx(visual),"moving defeat starts on the live visible pose")
		foe._advance_shot_death(foe._shot_death_duration*.45)
		poses.append(foe._visual_root.position)
		expect(foe.global_transform.is_equal_approx(baseline) and not foe.enabled,
			"carried presentation never moves the defeated actor body")
		foe.reset_enemy()
		expect(foe._dummy_defeat_carry.is_zero_approx() and foe._visual_root.position.is_zero_approx(),
			"moving defeat never leaks a displacement into reset")
	for i in range(1,directions.size()):
		var travel := poses[i]-poses[0]
		expect(travel.dot(directions[i])>.35 and travel.length()<=.49,
			"opposing real local movement produces a distinct, bounded fall")
	var wall:=StaticBody3D.new()
	var wall_shape:=CollisionShape3D.new()
	var wall_box:=BoxShape3D.new()
	wall_box.size=Vector3(.12,2.0,2.0)
	wall_shape.shape=wall_box
	wall.add_child(wall_shape)
	root.add_child(wall)
	wall.position=foe.global_position+foe.global_basis.x*.43+Vector3.UP*.75
	wall.rotation.y=foe.rotation.y
	await physics_frame
	await physics_frame
	foe.velocity=foe.global_basis.x*6.0
	foe.take_damage(foe.max_health+1.0)
	expect(foe._dummy_defeat_carry.length()<.12,"a nearby real wall clips only the added carry")
	wall.free()
	foe.free()

func strafe_gait() -> void:
	var target := Target.new()
	target.position = Vector3(0,0.02,-6.3)
	var hit := CollisionShape3D.new()
	var capsule := CapsuleShape3D.new()
	capsule.radius = .30
	capsule.height = 1.80
	hit.position.y = .90
	hit.shape = capsule
	target.add_child(hit)
	target.add_to_group(&"player")
	root.add_child(target)
	var foe := guard(Vector3(0,.03,0))
	foe.notice_radius = 20.0
	foe.active = true
	var lateral_ticks := PackedInt32Array([0,0])
	var posed_ticks := PackedInt32Array([0,0])
	for i in 300:
		await physics_frame
		var local := foe.global_basis.inverse()*foe.get_real_velocity()
		if not foe.is_pursuing() or not foe.is_on_floor() or absf(local.x)<1.6 or absf(local.z)>absf(local.x)*.36:
			continue
		var direction := int(local.x>0.0)
		lateral_ticks[direction] += 1
		var side_support: float = foe.leg_left.rotation.z+foe.leg_right.rotation.z
		var side_step := absf(foe.leg_left.rotation.z-foe.leg_right.rotation.z)
		if side_support*local.x>0.06 and side_step>.08:
			posed_ticks[direction] += 1
	expect(lateral_ticks[0]>6 and lateral_ticks[1]>6,"normal dummy tactics still strafe both ways")
	expect(posed_ticks[0]>5 and posed_ticks[1]>5,"lateral movement makes real side steps and weight transfer instead of sliding")
	foe.reset_enemy()
	expect(is_zero_approx(foe.leg_left.rotation.z) and is_zero_approx(foe.leg_right.rotation.z),
		"reset does not leave a sideways step frozen")
	foe.free()
	target.free()

func _run() -> void:
	var ground := StaticBody3D.new()
	var collider := CollisionShape3D.new()
	var box := BoxShape3D.new()
	box.size = Vector3(180,1,180)
	collider.shape = box
	ground.position.y = -.5
	ground.add_child(collider)
	root.add_child(ground)
	moving_finisher_continuity()
	await finishers()
	await deaths(guard(Vector3(7,.04,0)),4,10)
	await deaths(guard(Vector3(7,.04,0),true),3,9)
	await deaths(guard(Vector3(7,.04,0),true,true),3,9)
	await gestures()
	practice_cue_blend()
	await carry_defeat_motion()
	await strafe_gait()
	if failures==0:
		print("CRACKSHOT FIELD ANIMATIONS PASS: 12 dispatch-tested finishers, 12 new deaths (including crowd compatibility), 11 contextual guard gestures and two-way strafe gait")
	quit(1 if failures else 0)
