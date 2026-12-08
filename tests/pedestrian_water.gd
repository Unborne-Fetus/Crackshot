extends SceneTree
const World := preload("res://scripts/open_world.gd")
const Player := preload("res://scripts/player.gd")
const Arsenal := preload("res://scripts/arsenal.gd")
const Foley := preload("res://scripts/field_audio.gd")
const Contacts := preload("res://scripts/marshal_contact_parts.gd")
const SHORE := Vector3(1341.43,0,-935.94)
const DIRECTION := Vector3(-.70710678,0,-.70710678)
const OLD_LAKEBED := Vector3(1121.43,-10.20,-877.94)
var failures := 0

func _initialize() -> void:
	call_deferred("_run")

func check(ok: bool, label: String) -> void:
	if not ok:
		failures += 1
		printerr("CRACKSHOT PEDESTRIAN WATER FAIL: ",label)

func _ticks(n: int) -> void:
	for i in n:
		await physics_frame

func _run() -> void:
	for action in [&"move_left",&"move_right",&"move_forward",&"move_back",&"sprint",&"crouch",&"dash",&"jump"]:
		if not InputMap.has_action(action):
			InputMap.add_action(action)
	var w := World.new()
	root.add_child(w)
	w.update_view(SHORE,false)
	var shore := SHORE+DIRECTION*17.0
	shore.y = w._rendered_height(w._map(shore))+.032
	var p := Player.new()
	p.position = shore
	p.rotation.y = PI*.25
	root.add_child(p)
	# Actual player camera and arsenal setup, matching the game scene.
	var arsenal := Arsenal.new()
	root.add_child(arsenal)
	arsenal.setup(p,p.camera)
	await _ticks(15)
	check(p.is_on_floor() and not p.is_swimming and p.position.y<World.WATER_LEVEL,
		"dry movement wades in the actual shallow bank")
	check(arsenal._view.is_visible_in_tree(),"the carried weapon is visible while wading")
	var splash_takes: Array[AudioStreamWAV] = []
	for take in 4:
		var clip := Foley.sample(&"wade",take)
		check(is_instance_valid(clip) and clip.get_length()>.20 and clip.get_length()<.32,"four bounded water foley takes exist")
		splash_takes.append(clip)
	var wet_steps := [0]
	p.footstep.connect(func(_gait: StringName) -> void:
		if p._step_audio.stream in splash_takes:
			wet_steps[0]+=1)
	p._play_landing(6.0)
	check(p._wet_ground_audio() and p._landing_audio.stream in splash_takes and p._landing_audio.bus==&"SFX",
		"ordinary landing on physical shallow terrain plays a splash on the existing SFX bus")
	# Walk sideways along the shallow shelf before heading into deep water.
	# This route allows at least a full stride without leaving the basin bed.
	Input.action_press(&"move_right")
	await _ticks(45)
	Input.action_release(&"move_right")
	check(wet_steps[0]>0 and p._step_audio.bus==&"SFX" and not p.is_swimming,
		"ordinary grounded wading produces a water footstep without entering swim")
	p.relocate_player(shore)
	p.rotation.y=PI*.25
	await _ticks(15)
	var near := false
	Input.action_press(&"move_forward")
	for frame in 175:
		await physics_frame
		near = near or p.is_swimming
	Input.action_release(&"move_forward")
	await _ticks(50)
	var lakebed := w._rendered_height(w._map(p.position))
	check(near and p.is_swimming and p.movement_state=="SWIM" and not p.is_on_floor()
		and p.position.y>lakebed+.65,"walking into deeper water transitions to genuine supported surface swim (%.2f versus %.2f)"%[p.position.y,lakebed])
	check(absf(p.camera.position.y-World.WATER_LEVEL-Player.SWIM_EYE_CLEARANCE)<.07,
		"surface swimming settles the camera above the real waterline")
	p._tick_swim_presentation(1.0/60.0)
	check(is_instance_valid(p._swim_art) and p._swim_art.visible and p._swim_art.get_child_count()==6,
		"surface swim displays both equipped arms")
	if is_instance_valid(p._swim_art):
		var swim: Node3D = p._swim_art
		for side: String in ["Left","Right"]:
			var upper := swim.get_node_or_null("Marshal"+side+"UpperArm") as MeshInstance3D
			var forearm := swim.get_node_or_null("Marshal"+side+"Forearm") as MeshInstance3D
			var hand := swim.get_node_or_null("SwimGlove"+side) as Node3D
			var witness := Contacts.create_part(side+"Forearm",p.camera)
			check(is_instance_valid(upper) and upper.is_visible_in_tree() and upper.mesh is ArrayMesh
				and is_instance_valid(forearm) and forearm.is_visible_in_tree() and is_instance_valid(witness)
				and forearm.mesh==witness.mesh,"swimming uses the actual armored %s forearm asset"%side)
			if is_instance_valid(witness):
				witness.free()
			check(is_instance_valid(hand) and hand.is_visible_in_tree()
				and hand.has_node("PaddedGlove/OpposedThumb") and hand.has_node("PaddedGlove/Finger3")
				and hand.has_node("SegmentedFlightSleeve"),"open Marshal glove has thumb, fingers and fitted cuff")
			if is_instance_valid(forearm) and is_instance_valid(hand):
				var wrist := forearm.transform*Vector3.UP
				check(hand.position.distance_to(wrist)<.04 and -hand.basis.z.dot(forearm.basis.y.normalized())>.98,
					"the palm and suit cuff follow the live wrist axis")
	check(not arsenal._view.is_visible_in_tree(),
		"surface stroke does not overlap the firearm viewmodel")
	var dry_ammo: int = arsenal.magazines[arsenal.slot]
	check(not arsenal.request_fire() and not arsenal.fire_weapon()
		and arsenal.magazines[arsenal.slot]==dry_ammo,"both input paths block a hidden shot during surface swim")
	arsenal._pending_fire_remaining = .12
	arsenal.tick_timers(.025)
	check(arsenal._pending_fire_remaining==0.0 and arsenal.magazines[arsenal.slot]==dry_ammo,
		"a trigger carried into the water is discarded rather than saved for the shore")

	if is_instance_valid(p._swim_art):
		var phase_before: float = p._swim_art.phase
		p._tick_swim_presentation(.20)
		check(p._swim_art.phase!=phase_before,"stroke phase advances during surface swim")
	p.set_traversal_mode(&"grapple")
	check(not p.use_traversal() and p._grapple_time==0.0,"gear cannot queue a hidden boost while swimming")
	var held_health := p.health
	Input.action_press(&"jump")
	Input.action_press(&"sprint")
	await _ticks(18)
	Input.action_release(&"jump")
	Input.action_release(&"sprint")
	check(p.is_swimming and not p.is_sprinting and absf(p.velocity.y)<.12 and p.health==held_health,
		"no ground jumps, sprint mode or invented drowning while floating")
	Input.action_press(&"move_back")
	await _ticks(275)
	Input.action_release(&"move_back")
	await _ticks(14)
	check(not p.is_swimming and p.is_on_floor() and p.position.y>World.WATER_LEVEL-.75,
		"shoreward movement exits swimming without teleport or latch (%.2f)"%p.position.y)
	check(arsenal._view.is_visible_in_tree(),"original weapon viewmodel returns naturally on dry ground")
	arsenal.tick_timers(.80)
	check(arsenal.magazines[arsenal.slot]==dry_ammo and arsenal.request_fire()
		and arsenal.magazines[arsenal.slot]==dry_ammo-1,"first deliberate shore shot works without a stale queued shot")

	p._tick_swim_presentation(1.0/60.0)
	check(not is_instance_valid(p._swim_art) or not p._swim_art.visible,"shore exit hides swimming-only art")
	var dry := SHORE+DIRECTION*10.0
	dry.y=w._rendered_height(w._map(dry))+.07
	p.relocate_player(dry)
	await _ticks(15)
	p._play_landing(6.0)
	check(p.is_on_floor() and not p._wet_ground_audio() and not (p._landing_audio.stream in splash_takes),
		"real dry terrain still uses its ordinary footing audio")
	w.update_view(OLD_LAKEBED,false)
	p.relocate_player(OLD_LAKEBED+Vector3.UP*.06)
	await _ticks(175)
	check(p.is_swimming and p.position.y>OLD_LAKEBED.y+3.0 and p.health==held_health,
		"an old underwater pose rises locally rather than continuing to walk underwater")
	var over := OLD_LAKEBED
	over.y = World.WATER_LEVEL+2.0
	check(not is_finite(w.pedestrian_water_surface_at(over)),
		"a ledge above the lake is not misclassified as water")
	arsenal.queue_free()
	p.queue_free()
	await process_frame
	if failures==0:
		print("CRACKSHOT PEDESTRIAN WATER PASS: real lake, shallow shore, surface travel, local buoyancy, and dry exit")
	quit(int(failures>0))
