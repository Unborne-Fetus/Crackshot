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

func firing_x(rig: Dictionary, view: Node3D) -> float:
	return view.to_local(rig.firing.global_position).x

# Measure visible contact, not distance between authored control nodes.
func approved_grip_gap(rig: Dictionary) -> float:
	var grip: MeshInstance3D = rig.short_grip.get_node("CarbonForegrip")
	var digit: MeshInstance3D = rig.fitted_support.get_node("ContactFinger1")
	var shell := PackedVector3Array()
	for surface in grip.mesh.get_surface_count():
		for vertex: Vector3 in grip.mesh.surface_get_arrays(surface)[Mesh.ARRAY_VERTEX]:
			if absf(vertex.z+.430)<.018:
				shell.append(vertex)
	var gap := INF
	for vertex: Vector3 in digit.mesh.surface_get_arrays(0)[Mesh.ARRAY_VERTEX]:
		var local := grip.to_local(digit.to_global(vertex))
		for sample_point: Vector3 in shell:
			gap=minf(gap,local.distance_to(sample_point))
	return gap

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
		if slot==0:
			expect(model.rotation.length()>.13 and firing.rotation.is_zero_approx(),
				"shotgun draw moves the chassis and firing wrist together, not peeling off its handle")
			expect(approved_grip_gap(rig)<.009,"visible support finger wraps the approved narrower fore-end")
		else:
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
			expect(not hand.visible and feed.position.is_equal_approx(Vector3(rig.feed_home)),
				"sidearm starts seated with no support hand in view")
		if slot==2:
			sample(arsenal,length*.077)
			var before_left := firing_x(rig,arsenal._view)
			sample(arsenal,length*.041)
			var parked_left := firing_x(rig,arsenal._view)
			expect(parked_left<before_left-.125 and not hand.visible,
				"the whole shooting arm snaps left in roughly 80 ms")
			sample(arsenal,length*.027)
			expect(absf(firing_x(rig,arsenal._view)-parked_left)<.008,
				"the arm stops abruptly and holds the left position without a rebound")
			sample(arsenal,length*.145)
		else:
			sample(arsenal,length*.31)
		expect(arsenal.magazines[slot]==capacity-2,"pose never refills rounds early")
		if slot==2:
			expect(feed.visible and feed.rotation.length()>.50 and model.rotation.x>.36 and model.rotation.x<.60 and model.rotation.y>.65 and action.rotation.x<-.65,
				"the initial flick presents a diagonal side view with the connected cylinder and pronounced hammer")
			var muzzle_screen := actor.camera.unproject_position(rig.chassis.to_global(rig.muzzle))
			var center_screen := actor.camera.unproject_position(feed.global_position)
			var diagonal := muzzle_screen-center_screen
			expect(diagonal.x<0.0 and diagonal.y<0.0 and absf(diagonal.x)>absf(diagonal.y)*.50,
				"camera sees an upper-left diagonal, not an upright silhouette")
			expect(actor.reload_presentation_zoom>.9,"close-up is requested during the middle of the reload")
			actor._process(.35)
			expect(actor.camera.fov<actor.base_fov-6.0,"the player camera eases into the close-up")
			actor.aim_fov = actor.base_fov-18.0
			actor._camera_fov_target = actor.aim_fov
			actor._process(.5)
			expect(absf(actor.camera.fov-(actor.base_fov-8.0))<.15,"holding aim cannot override the reload framing")
			actor.aim_fov = 0.0
			actor._camera_fov_target = actor.base_fov
			sample(arsenal,length*.30)
			expect(hand.visible and rig.refill_visual.visible and model.rotation.x<0.0,
				"the view tilts down and the support hand visibly brings up the refill")
			sample(arsenal,length*.189)
			var before_right := firing_x(rig,arsenal._view)
			expect(before_right<-.06,"the arm stays left through the refill")
			sample(arsenal,length*.044)
			var parked_right := firing_x(rig,arsenal._view)
			expect(parked_right>before_right+.20 and not hand.visible,
				"the opposite arm snap drives right to close")
			sample(arsenal,length*.026)
			expect(absf(firing_x(rig,arsenal._view)-parked_right)<.008,
				"the arm stops at the right before settling into the ready stance")
			sample(arsenal,length*.021)
			expect(feed.position.is_equal_approx(Vector3(rig.feed_home)) and feed.rotation.is_zero_approx() and not rig.refill_visual.visible,
				"the final flick returns the cylinder and clears the refill effect")
		elif slot==0:
			expect(feed.visible and not feed.position.is_equal_approx(Vector3(rig.feed_home)) and model.rotation.z<-.15,
				"shotgun shows the first loose shell")
			sample(arsenal,length*.095)
			expect(not feed.visible,"first shell disappears in port before the second pickup")
			sample(arsenal,length*.134)
			expect(feed.visible and hand.position.distance_to(Vector3(rig.hand_rest))>.12,"same real reload draws a second shell")
			sample(arsenal,length*.279)
			expect(rig.fitted_support.visible and not hand.get_node("PaddedGlove").visible
				and action.position.z-Vector3(rig.action_home).z>.12,
				"late reload closes with the real fore-end held rather than the open shell hand")
			expect(approved_grip_gap(rig)<.009,"fitted fingers stay on the actual moving fore-end throughout the closing stroke")
			var sleeve: MeshInstance3D = arsenal._continuous_sleeves[0]
			var wrist: Vector3 = actor.camera.to_local(hand.to_global(Vector3(0,-.016,.058)))
			expect(sleeve.is_visible_in_tree() and sleeve.endpoints()[3].distance_to(wrist)<.002,
				"forearm tracks the gripping hand when the fore-end travels")
		else:
			sample(arsenal,length*.06)
			expect(not feed.visible,"spent magazine clears screen")
			sample(arsenal,length*.19)
			expect(feed.visible and hand.position.is_equal_approx(feed.transform*Vector3(-.049,-.095,.042)),
				"new magazine travels in palm until seated")
			sample(arsenal,length*.258)
			expect(action.position.z>float(rig.action_home.z)+.06 and action.rotation.x<-.75,
				"rifle still animates its late handle release")
		sample(arsenal,length*.22)
		if slot==2:
			expect(not hand.visible and model.transform.is_equal_approx(Transform3D.IDENTITY)
				and is_zero_approx(actor.reload_presentation_zoom),"completed reload restores the one-hand stance")
			actor._process(.6)
			expect(absf(actor.camera.fov-actor.base_fov)<.1,"camera returns to normal field of view")
		expect(arsenal.magazines[slot]==capacity and action.position.is_equal_approx(Vector3(rig.action_home)),
			"ammo refills only on completion and rest position returns")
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
	# Exercise the actual world-space effect above a real collision floor.
	var floor_body := StaticBody3D.new()
	var floor_shape := CollisionShape3D.new()
	var floor_box := BoxShape3D.new()
	floor_box.size = Vector3(60, .2, 60)
	floor_shape.shape = floor_box
	floor_body.position = Vector3(0, -.10, 0)
	floor_body.add_child(floor_shape)
	root.add_child(floor_body)
	await physics_frame
	await process_frame
	arsenal._tick_sidearm_cases(4.0)
	arsenal.select_weapon(2)
	sample(arsenal, .2)
	arsenal.magazines[2] = 0
	var sidearm_duration: float = Arsenal.WEAPONS[2].reload
	expect(is_equal_approx(sidearm_duration,1.5) and arsenal.reload_weapon(), "sidearm reload is 1.5 seconds (25% shorter)")
	sample(arsenal, sidearm_duration * .38)
	expect(arsenal._sidearm_cases.is_empty(), "no spent cases before the drop beat")
	sample(arsenal, sidearm_duration * .03)
	expect(arsenal._sidearm_cases.size() == 6, "drop beat spawns exactly six visual spent cases")
	for entry in arsenal._sidearm_cases:
		var casing := entry.node as MeshInstance3D
		expect(casing.has_node("Rim") and casing.has_node("DarkInset"),
			"each ejected casing looks empty rather than like another reload prop")
		var body := casing.mesh as CylinderMesh
		var inset := casing.get_node("DarkInset") as MeshInstance3D
		var lining := inset.mesh as CylinderMesh
		expect(not body.cap_top and body.cap_bottom and not lining.cap_top and lining.cap_bottom,
			"the existing cosmetic envelope has an open rim and a visibly recessed inner floor")
		expect(inset.position.y + lining.height * .5 < body.height * .5
			and inset.position.y - lining.height * .5 < body.height * .5 - .014
			and lining.material.cull_mode == BaseMaterial3D.CULL_DISABLED
			and casing.get_child_count() == 2,
			"lining shades at oblique angles without adding a fourth draw or a collider")
	sample(arsenal, sidearm_duration * .25)
	expect(arsenal._sidearm_cases.size() == 6 and arsenal.magazines[2] == 0,
		"drop fires only once and cannot alter actual ammo")
	var stationary: Array[Vector3] = []
	for fx: Dictionary in arsenal._sidearm_cases:
		stationary.append(fx.velocity)
	for step in 120:
		arsenal._tick_sidearm_cases(1.0 / 60.0)
	var landing_spots: Array[Vector3] = []
	for fx: Dictionary in arsenal._sidearm_cases:
		var at: Vector3 = fx.node.global_position
		expect(fx.bounces == 2 and absf(at.y - .018) < .005, "case reaches and settles on the collision floor")
		expect(not landing_spots.has(at), "cases scatter instead of stacking")
		landing_spots.append(at)
	sample(arsenal, sidearm_duration * .35)
	expect(arsenal.magazines[2] == 6, "six-shot capacity is unchanged")
	arsenal._tick_sidearm_cases(2.0)
	expect(arsenal._sidearm_cases.is_empty(), "spent cases expire instead of accumulating")
	arsenal.magazines[2] = 0
	expect(arsenal.reload_weapon(), "start the moving reload")
	actor.velocity = Vector3(13.0, 3.2, -8.0)
	actor.move_and_slide()
	var carried: Vector3 = actor.get_real_velocity()
	expect(carried.length()>10.0 and carried.y>2.0, "fixture moves and rises through real body motion")
	sample(arsenal, sidearm_duration * .41)
	actor.velocity = Vector3.ZERO
	actor.move_and_slide()
	var start: Vector3 = arsenal._sidearm_cases[0].node.global_position
	for i in stationary.size():
		var fx: Dictionary = arsenal._sidearm_cases[i]
		expect(Vector3(fx.velocity).is_equal_approx(stationary[i]+carried),
			"each moving case adds the resolved horizontal and vertical player velocity once")
	arsenal._tick_sidearm_cases(1.0 / 60.0)
	var travel: Vector3 = arsenal._sidearm_cases[0].node.global_position-start
	expect(travel.x>.15 and travel.z<-.08 and travel.y>0.0,
		"cases keep moving independently even after the player stops")

	if failures==0:
		print("CRACKSHOT WEAPON HANDLING PASS: real draw, shot and ammo-timed reload dispatch; differentiated hand and part motion")
	quit(0 if failures==0 else 1)
