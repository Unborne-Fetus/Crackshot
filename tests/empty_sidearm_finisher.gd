extends SceneTree

const Arsenal := preload("res://scripts/arsenal.gd")
const Player := preload("res://scripts/player.gd")
const Enemy := preload("res://scripts/enemy.gd")
const Moves := preload("res://scripts/finishers.gd")

var failures := 0
var clicks := 0
var final_contacts := 0

func _initialize() -> void:
	call_deferred("_run")

func check(condition: bool, what: String) -> void:
	if not condition:
		failures += 1
		printerr("EMPTY SIDEARM FINISHER FAIL: ",what)

func listen(node: Node) -> void:
	if node is AudioStreamPlayer:
		if node.stream==Moves.empty_click():
			clicks += 1
		elif node.name==&"close_impact":
			final_contacts += 1

func _run() -> void:
	for action in [&"move_left",&"move_right",&"move_forward",&"move_back",&"sprint",&"crouch",&"jump",&"dash"]:
		if not InputMap.has_action(action):
			InputMap.add_action(action)
	var player := Player.new()
	root.add_child(player)
	player.set_physics_process(false)
	var gun := Arsenal.new()
	root.add_child(gun)
	gun.setup(player,player.camera)
	gun.set_physics_process(false)
	gun.set_process(false)
	gun._build_audio(true)
	gun._sound.child_entered_tree.connect(listen)
	var foe := Enemy.new()
	foe.position = Vector3(0,.01,-1.4)
	root.add_child(foe)
	foe.active = false
	await physics_frame
	await physics_frame

	gun.select_weapon(1)
	gun.magazines[2] = 0
	var ammo := gun.magazines.duplicate()
	var before: float = foe.health
	check(gun.melee_attack() and gun._finisher_style==Moves.EMPTY_SIDEARM, "empty sidearm chooses the fallback from another selected slot")
	check(gun.queue_melee_followup() and not gun.queue_melee_followup(), "only one followup can be buffered")
	var elapsed := 0.0
	for i in Moves.EMPTY_CLICK_BEATS.size():
		var next: float = (Moves.EMPTY_CLICK_BEATS[i]+.016)*Arsenal.MELEE_DURATION
		gun.tick_timers(next-elapsed)
		gun._process(.14)
		elapsed = next
		check(clicks==i+1 and foe.health==before and gun._effects.is_empty(),"click %d is distinct and non-damaging, with no firing visuals"%(i+1))
		check(gun.slot==1 and gun._models[2].is_visible_in_tree() and gun.magazines==ammo,"clicks display the sidearm without using ammo or swapping slots")
	var ready_pose: Transform3D = gun._view.transform
	var inspect := .45*Arsenal.MELEE_DURATION
	gun.tick_timers(inspect-elapsed)
	gun._process(.14)
	check(gun._view.rotation.z>.38 and not ready_pose.is_equal_approx(gun._view.transform) and clicks==3 and foe.health==before,
		"inspect holds a contrasting roll after the third click, before any hit")
	gun.tick_timers(Arsenal.MELEE_IMPACT-inspect+.001)
	gun._process(.14)
	check(foe.health<=0.0 and final_contacts==1 and clicks==3,"the final contact alone defeats the target")
	check(gun.magazines==ammo and gun.slot==1,"the finish does not grant or spend ammo")
	gun.cancel_finisher()
	check(gun._models[1].visible and not gun._models[2].visible and not player._finisher_locked,"cancel restores the held slot and camera control")

	foe.reset_enemy()
	foe.active = false
	player.relocate_player(Vector3.ZERO)
	await physics_frame
	await physics_frame
	check(gun.melee_attack(),"same action can be attempted again")
	gun.tick_timers(.52)
	check(clicks==6,"one coarse tick still dispatches all three clicks exactly once")
	gun.cancel_finisher()
	gun.tick_timers(1.0)
	check(clicks==6 and foe.health>0.0 and final_contacts==1,"cancel leaves no delayed clicks or hit")

	gun.magazines[2] = 1
	check(gun.melee_attack() and not Moves.SIDEARM_STYLES.is_empty() and gun._finisher_style==Moves.SIDEARM_STYLES[0],
		"loaded sidearm keeps the ordinary rotation, even after empty attempts")
	gun.cancel_finisher()
	if failures==0:
		print("CRACKSHOT EMPTY SIDEARM FINISHER PASS: three clicks, inspect, bounded contact and unchanged loadout")
	for child in root.get_children():
		child.queue_free()
	for i in 4:
		await process_frame
	# Allow headless dummy audio to retire playback objects on wall time.
	await create_timer(.36,true,false,true).timeout
	quit(int(failures>0))
