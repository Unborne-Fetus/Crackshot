extends SceneTree

const Enemy := preload("res://scripts/enemy.gd")
var failures := 0

func _initialize() -> void:
	_run.call_deferred()

func check(ok: bool,label: String) -> void:
	if not ok:
		failures+=1
		printerr("REMNANT DEFEAT FOLLOW-THROUGH FAIL: ",label)

func _run() -> void:
	for crowd: bool in [false,true]:
		var foe := Enemy.new()
		foe.exterior_creature=true
		foe.fortress_crowd=crowd
		root.add_child(foe)
		foe.set_physics_process(false)
		for style in 9:
			foe.reset_enemy()
			foe.phase = .72+.16*float(style)
			foe._pose_motion(.97,true,Vector2.LEFT)
			var initial := foe.leg_left.rotation
			var right_initial := foe.leg_right.rotation
			var actual_ribbon := Vector3.ZERO
			if not crowd:
				actual_ribbon=foe._ash_veils[2].rotation
			foe._shot_death_count=style
			foe.take_damage(foe.max_health)
			foe.set_physics_process(false)
			check(foe._shot_death_style==style and not foe.can_lock() and foe.visible,
				"defeat immediately ends targeting, selecting authored style %d"%style)
			var total := foe._shot_death_duration
			foe._advance_shot_death(0.0)
			check(foe.leg_left.rotation.is_equal_approx(initial) and foe.leg_right.rotation.is_equal_approx(right_initial),
				"entry holds exact running panel angles")
			foe._advance_shot_death(total*.10)
			var sharp := foe.leg_left.rotation-initial
			var opposite := foe.leg_right.rotation-right_initial
			check(sharp.distance_to(opposite)>.22,"impact is asymmetric instead of frozen")
			foe._advance_shot_death(total*.40)
			check(foe.leg_left.rotation.distance_to(initial+sharp)>.20,"the shell folds away after its impact beat")
			if not crowd:
				check((foe._ash_veils[2].rotation as Vector3).distance_to(actual_ribbon)>.045,
					"full-detail ribbon follows after its parent shell")
			foe._advance_shot_death(total*.41)
			var held := foe.leg_left.rotation
			foe._advance_shot_death(total*.06)
			check(foe.visible and foe.leg_left.rotation.is_equal_approx(held),"late fold holds before the original hide time")
			foe._advance_shot_death(total*.04)
			check(not foe.visible and foe._shot_death_time<0.0,"defeat closure is still at the authored time")
		foe.queue_free()
	await process_frame
	if failures==0:
		print("CRACKSHOT REMNANT DEFEAT FOLLOW-THROUGH PASS: all nine full and crowd silhouettes retain contact, recoil, fold and hold")
	quit(int(failures>0))
