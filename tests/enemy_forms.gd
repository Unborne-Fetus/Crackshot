extends SceneTree

const Enemy = preload("res://scripts/enemy.gd")
var failures := 0
var defeated_events := 0

func _initialize() -> void:
	call_deferred("_run")

func _expect(condition: bool, description: String) -> void:
	if not condition:
		failures += 1
		printerr("CRACKSHOT ENEMY FORM FAIL: ", description)

func _record_defeat() -> void:
	defeated_events += 1

func _ticks(count: int) -> void:
	for i in count:
		await physics_frame

func _motion_set(foe: CharacterBody3D, count: int) -> void:
	var samples: Array[Transform3D] = []
	var styles := {}
	foe.defeated.connect(_record_defeat)
	for i in count:
		foe.reset_enemy()
		foe.active = false
		await _ticks(2)
		_expect(foe.visible and foe.enabled and not foe.collision.disabled and foe._visual_root.transform.is_equal_approx(Transform3D.IDENTITY),
			"encounter reset restores the original pose and physical interaction")
		var before := defeated_events
		foe.take_damage(foe.max_health + 1.0)
		_expect(foe.visible and not foe.enabled and not foe.can_lock() and defeated_events == before + 1,
			"a shot defeats immediately but leaves a visible animation rig")
		foe.take_damage(1000.0)
		_expect(defeated_events == before + 1, "the visual corpse cannot be defeated twice")
		styles[foe._shot_death_style] = true
		await _ticks(23)
		_expect(foe.collision.disabled and foe._head_collision.disabled and foe._arm_collisions[0].disabled and foe.visible,
			"fitted body, head and limb collision are gone while the landing/dispersal plays")
		samples.append(foe._visual_root.transform)
		await _ticks(68)
		_expect(not foe.visible and foe._shot_death_time < 0.0, "finished death animation removes its rig")
	_expect(styles.size() == count, "shot death animation cycles through every distinct result")
	for i in samples.size():
		_expect(not samples[i].is_equal_approx(Transform3D.IDENTITY), "shot death actually transforms the rig")
		for j in range(i):
			_expect(not samples[i].is_equal_approx(samples[j]), "shot death pose differs from earlier variants")

func _body_cast(foe: Enemy, offset: Vector3, depth: float) -> Dictionary:
	var query := PhysicsRayQueryParameters3D.create(foe.global_position + offset + Vector3.FORWARD * depth,
		foe.global_position + offset + Vector3.BACK * depth, 2)
	return foe.get_world_3d().direct_space_state.intersect_ray(query)

func _run() -> void:
	var dummy := Enemy.new()
	dummy.max_health = 195.0
	root.add_child(dummy)
	_expect(dummy.carried_carbine != null and dummy.carried_carbine.get_parent() == dummy._forearms[1]
		and dummy.carried_carbine.is_ancestor_of(dummy.cannon) and dummy.cannon.name == "Muzzle",
		"dummy carries a separate carbine with its own attack muzzle")
	_expect(dummy.carried_carbine.has_node("CarbineReceiver/InertRangeMagazine")
		and dummy.cannon.global_position.distance_to(dummy.carried_carbine.global_position) > 0.40,
		"training firearm has a visible receiver and magazine, not a hand-blaster origin")
	_expect(dummy._head.has_node("SculptedYellowFace")
		and dummy._head.find_children("CalibrationTemple*", "", true, false).size() == 2
		and dummy._finisher_torso.has_node("RibbedRubberWaist")
		and dummy._finisher_torso.has_node("ExposedInstrumentedNeck")
		and dummy._finisher_torso.has_node("CalibrationChest")
		and dummy.leg_left.has_node("CalibrationHip") and dummy.leg_right.has_node("CalibrationHip"),
		"mannequin has sculpted face, belt bellows, exposed rings, and side/chest crash-test marks")
	var tutorial := Enemy.new()
	tutorial.position = Vector3(-4,0,0)
	tutorial.set_meta(&"awareness_squad",&"tutorial")
	tutorial.max_health = dummy.max_health
	root.add_child(tutorial)
	var ordinary_face := dummy._head.get_node("SculptedYellowFace") as MeshInstance3D
	var training_face := tutorial._head.get_node_or_null("SculptedYellowFace") as MeshInstance3D
	_expect(training_face!=null and training_face.mesh.get_aabb().is_equal_approx(ordinary_face.mesh.get_aabb())
		and training_face.mesh.get_aabb().end.y>.25
		and dummy.body_mat.albedo_color==Color("#f9d532")
		and tutorial.body_mat.albedo_color==dummy.body_mat.albedo_color,"Foundry and tutorial share the same tall yellow safety shell")
	var automatic := tutorial.carried_carbine.get_node_or_null("CarbineReceiver/GridlineAutomaticDisplay")
	_expect(automatic!=null and automatic.has_node("RepeaterBridge") and automatic.has_node("DetachableMagazine")
		and automatic.has_node("BlueOpaliteModule/WholeOpaliteTank"),
		"training mannequin carries the actual standard Gridline appearance, including its blue opalite vessel")
	_expect(tutorial.cannon.transform.is_equal_approx(dummy.cannon.transform)
		and tutorial.cannon.get_parent().transform.is_equal_approx(dummy.cannon.get_parent().transform)
		and tutorial._head_collision.transform.is_equal_approx(dummy._head_collision.transform)
		and tutorial.collision.shape.height==dummy.collision.shape.height
		and tutorial.collision.shape.radius==dummy.collision.shape.radius
		and tutorial.attack_damage==dummy.attack_damage and tutorial.attack_range==dummy.attack_range,
		"the display variant does not change original muzzle, physical hitboxes or combat parameters")
	var stealth := Enemy.new()
	stealth.set_meta(&"awareness_squad",&"meridian_stealth")
	stealth.max_health = 45.0
	root.add_child(stealth)
	_expect(stealth.body_mat.albedo_color == tutorial.body_mat.albedo_color
		and stealth._head.has_node("SculptedYellowFace")
		and stealth.carried_carbine.has_node("CarbineReceiver/GridlineAutomaticDisplay"),
		"Stealth Grounds matches the tutorial training fit without changing its separate squad")
	_expect(stealth.visor.albedo_color == Color("#79e5bd")
		and stealth._head_collision.transform.is_equal_approx(dummy._head_collision.transform)
		and stealth.attack_damage == dummy.attack_damage,
		"the matching shell leaves the scout lamp, hitbox and combat data intact")
	var skyway := Enemy.new()
	skyway.set_meta(&"awareness_squad",&"skyway_training")
	skyway.position = Vector3(8,0,0)
	root.add_child(skyway)
	_expect(skyway.body_mat.albedo_color==dummy.body_mat.albedo_color
		and skyway._head.has_node("SculptedYellowFace"),"Skyway uses the same yellow dummy fit")
	skyway.free()
	stealth.free()
	tutorial.free()
	dummy.warning = 0.3
	dummy.apply_shot_pressure(Vector3(1, 5, 0), 0.24, 5.0)
	_expect(dummy.warning == 0.0 and dummy._pressure_time > 0.0
		and dummy._pressure_push.is_equal_approx(Vector3.RIGHT * 5.0),
		"impact pressure cancels the windup and applies planar-only knockback")
	dummy.begin_finisher(Vector3(0, 0, -2.0))
	_expect(dummy._pressure_time == 0.0 and dummy._pressure_push == Vector3.ZERO, "finisher clears shot pressure")
	dummy.end_finisher()
	var remnant := Enemy.new()
	remnant.exterior_creature = true
	remnant.max_health = 96.0
	remnant.position.x = 4.0
	root.add_child(remnant)
	_expect(dummy.health == 195.0 and remnant.health == 96.0, "both forms retain their authored variant health")
	_expect(dummy._finisher_torso.has_node("MoldedTestHead") and dummy._knees.size() == 2 and dummy._arms.size() == 2,
		"training form has recognizable dummy head and independently articulated limbs")
	_expect(remnant._finisher_torso.has_node("FracturedHood") and remnant._knees.is_empty() and remnant._wisps.size() == 7,
		"outdoor form has a fractured hood, drifting ash, and no mechanical legs")
	_expect(dummy.trace.material_override.albedo_color != remnant.trace.material_override.albedo_color,
		"attack color visually identifies the threat form")
	for foe in [dummy, remnant]:
		_expect(foe.aim_point().is_equal_approx(foe.global_position + Vector3.UP * 0.97)
			and foe.collision.shape.radius < 0.30 and foe.can_lock(), "combat keeps its center aim point without a broad phantom body radius")
		var initial: Transform3D = foe._finisher_torso.transform
		foe.phase = PI / 2.0
		foe.warning = 0.20
		foe._pose_motion(0.81)
		if foe.exterior_creature:
			_expect(not foe._wisps[0].position.is_equal_approx(foe._wisp_rest[0]), "remnant has drifting animated ash")
		else:
			_expect(foe._knees[1].rotation.x > 0.10 and foe.leg_left.rotation.x > 0.15, "dummy animates knees and hips")
		_expect(not foe._finisher_torso.transform.is_equal_approx(initial), "both forms animate their body")
		foe.begin_finisher(Vector3(0, 0, -2))
		foe.pose_finisher(1.0, 0.6, 0.0)
		foe.take_damage(10000.0)
		foe.pose_finisher(0.0, 0.2, 0.9)
		_expect(foe.visible and not foe.enabled and foe._finisher_torso.position.y < 0.3,
			"finisher keeps each model visible through its defeat animation")
		foe.end_finisher()
		_expect(not foe.visible, "defeated model hides on finisher completion")
		foe.reset_enemy()
		_expect(foe.visible and foe.health == foe.max_health and foe._finisher_torso.transform.is_equal_approx(initial),
			"reset restores health and original pose")
	var variant_beam: Array[Color] = []
	var variant_heads: Array[int] = []
	for i in Enemy.RemnantSculpt.FORM_COUNT:
		var variant := Enemy.new()
		variant.exterior_creature = true
		variant.remnant_archetype = i
		root.add_child(variant)
		_expect(variant.carried_carbine == null and variant.cannon.name == "AshFocus" and variant._ash_veils.size() == 6,
			"nonliving Remnant has independent mantle and spectral focus, never a training gun")
		variant_beam.append(variant.trace.material_override.albedo_color)
		var head := variant._head.get_node("BuriedMask") as MeshInstance3D
		variant_heads.append(hash(head.mesh.get_faces()))
		variant.free()
	for i in variant_beam.size():
		for j in range(i+1,variant_beam.size()):
			_expect(variant_beam[i]!=variant_beam[j] and variant_heads[i]!=variant_heads[j],
				"six Remnant forms have independently sculpted heads and palettes")
	await _ticks(2)
	_expect(_body_cast(dummy, Vector3(0.0, 1.62, 0.0), 1.3).get("collider") == dummy,
		"a shot through the mannequin's visible upper head hits")
	_expect(_body_cast(dummy, Vector3(0, 1.405, 0), 1.3).get("collider") == dummy,
		"the instrumented mannequin neck is solid between torso and head")
	_expect(_body_cast(dummy, Vector3(0.265, 1.26, 0), 1.3).get("collider") == dummy,
		"a posed upper arm wider than the torso can take a hit")
	_expect(_body_cast(dummy, Vector3(0.31, 1.01, 0.0), 1.3).is_empty(),
		"a ray beside the narrow mannequin waist no longer hits phantom capsule")
	_expect(_body_cast(remnant, Vector3(0.0, 1.54, 0.0), 1.3).get("collider") == remnant,
		"shot reaches the visible upper portion of the Remnant hood")
	await _motion_set(dummy, 4)
	await _motion_set(remnant, 3)
	if failures == 0:
		print("CRACKSHOT ENEMY FORM PASS: articulated armed dummies, three remnant forms, seven distinct shot deaths, immediate collision removal, finishers and reset")
	quit(0 if failures == 0 else 1)
