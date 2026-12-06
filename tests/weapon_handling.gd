extends SceneTree

const Arsenal = preload("res://scripts/arsenal.gd")
const Actor = preload("res://scripts/player.gd")
var failures := 0

func _initialize() -> void:
	call_deferred("_run")

func expect(ok: bool, label: String) -> void:
	if not ok:
		failures += 1
		printerr("WEAPON HANDLING FAIL: ",label)

func sample(arsenal: Node3D, time: float) -> void:
	arsenal.tick_timers(time)
	arsenal._process(time)

func _run() -> void:
	var actor := Actor.new()
	root.add_child(actor)
	actor.set_physics_process(false)
	var arsenal := Arsenal.new()
	root.add_child(arsenal)
	arsenal.setup(actor,actor.camera)
	arsenal.set_physics_process(false)
	arsenal.set_process(false)
	var draw_poses := []
	var kick_poses := []
	for slot: int in [2,0,1,3]:
		arsenal.select_weapon(slot)
		var rig: Dictionary = arsenal._viewmodel_rigs[slot]
		var model: Node3D = rig["model"]
		var firing: Node3D = rig["firing"]
		var initial := 1.0/60.0
		sample(arsenal,initial)
		draw_poses.append(model.rotation)
		expect(model.rotation.length()>.13 and firing.rotation.length()>.09,"draw animates rigid chassis and firing wrist for role %d"%slot)
		sample(arsenal,.16)
		expect(model.transform.is_equal_approx(Transform3D.IDENTITY) and firing.rotation.is_zero_approx(),"same input timing and exact recovery after draw")
		expect(arsenal.fire_weapon(),"slot %d fires after its original equip timer"%slot)
		arsenal._process(.01)
		kick_poses.append(model.rotation)
		expect(model.rotation.length()>.021,"real first shot drives differentiated chassis impulse")
		sample(arsenal,1.10)
		expect(model.rotation.is_zero_approx(),"cosmetic kick settles; no accumulated offset")
	for i in draw_poses.size():
		for j in range(i):
			expect(draw_poses[i]!=draw_poses[j] and kick_poses[i]!=kick_poses[j],"each role has separate draw and shot motion")
	for slot: int in [0,2,3]:
		arsenal.select_weapon(slot)
		sample(arsenal,.14)
		var capacity: int = Arsenal.WEAPONS[slot].capacity
		var length: float = Arsenal.WEAPONS[slot].reload
		arsenal.magazines[slot] = capacity-2
		expect(arsenal.reload_weapon(),"real reload input from a depleted role %d"%slot)
		var rig: Dictionary = arsenal._viewmodel_rigs[slot]
		var model: Node3D = rig["model"]
		var feed: Node3D = rig["feed"]
		var hand: Node3D = rig["offhand"]
		var action: Node3D = rig["action"]
		if slot==2:
			sample(arsenal,length*.02)
			expect(not hand.visible and hand.position.y<Vector3(rig["hand_rest"]).y-.3,
				"sidearm reload begins below the frame, without a spare idle hand")
		sample(arsenal,length*(.29 if slot==2 else .31))
		if slot==2:
			expect(hand.visible and model.rotation.z<-.32 and model.position.y>.03,
				"sidearm presents its distinct reload pose while the left glove is in view")
		expect(feed.visible and not feed.position.is_equal_approx(Vector3(rig["feed_home"])) and model.rotation.z<-.15,"weapon presents loading interface with old feed or loose shell visible")
		expect(arsenal.magazines[slot]==capacity-2,"pose never refills rounds early")
		if slot==0:
			sample(arsenal,length*.095)
			expect(not feed.visible,"first shell disappears in port before the second pickup")
			sample(arsenal,length*.134)
			expect(feed.visible and hand.position.distance_to(Vector3(rig["hand_rest"]))>.12,"same real reload draws a second shell")
			sample(arsenal,length*.279)
		else:
			sample(arsenal,length*.06)
			expect(not feed.visible,"spent magazine clears screen")
			sample(arsenal,length*.19)
			var expected := Vector3(-.042,-.012,.012) if slot==2 else Vector3(-.049,-.095,.042)
			expect(feed.visible and hand.position.is_equal_approx(feed.transform*expected),"new magazine travels in palm until seated")
			sample(arsenal,length*.258)
		expect(action.rotation.x<-.5 if slot==2 else action.position.z>float(rig["action_home"].z)+.06,
			"physical action moves late in the unchanged reload window")
		if slot==3:
			expect(action.rotation.x<-.75,"rifle handle separately unlocks before sliding")
		if slot==2:
			expect(action.position.is_equal_approx(Vector3(rig.action_home)),"Colt hammer turns on its fixed pin")
			sample(arsenal,length*.164)
			expect(not hand.visible and hand.position.y<Vector3(rig["hand_rest"]).y-.26,
				"the left glove peels away below frame before returning to ready")
		sample(arsenal,length*.20)
		if slot==2:
			expect(not hand.visible and model.transform.is_equal_approx(Transform3D.IDENTITY),
				"completed sidearm reload restores the exact one-hand ready pose")
		expect(arsenal.magazines[slot]==capacity and action.position.is_equal_approx(Vector3(rig["action_home"])),"ammo refills only when the existing timer completes, pose restores")
		arsenal.magazines[slot] = capacity-1
		expect(arsenal.reload_weapon(),"repeat reload for cancel")
		sample(arsenal,length*.47)
		arsenal.select_weapon((slot+1)%4)
		sample(arsenal,.20)
		expect(arsenal.magazines[slot]==capacity-1 and not arsenal.get_status().reloading,"weapon swap still cancels a partially animated reload")
	arsenal.select_weapon(0)
	sample(arsenal,.15)
	expect(arsenal.fire_weapon(),"first shotgun shot")
	sample(arsenal,.31)
	expect(arsenal.fire_weapon(),"second shotgun shot")
	sample(arsenal,.16)
	var shotgun: Dictionary = arsenal._viewmodel_rigs[0]
	var slider: Node3D = shotgun["action"]
	var left: Node3D = shotgun["offhand"]
	expect(slider.position.z-Vector3(shotgun["action_home"]).z<.017 and left.position.z-Vector3(shotgun["hand_rest"]).z<.017,
		"semiauto foregrip and hand stay seated without the manual pump pose")
	sample(arsenal,.15)
	expect(arsenal.fire_weapon(),"third round has exactly the same fixed recovery")
	if failures==0:
		print("CRACKSHOT WEAPON HANDLING PASS: real draw, shot and ammo-timed reload dispatch; differentiated hand and part motion")
	quit(0 if failures==0 else 1)
