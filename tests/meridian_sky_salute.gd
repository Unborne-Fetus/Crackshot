extends SceneTree
## Verify timing against the cue sheet plus both actual display meshes.
const BASE := preload("res://scripts/meridian_base.gd")
const RADIO := preload("res://scripts/field_radio.gd")
const CUES := preload("res://scripts/sentry_radio_cues.gd")
var failures := 0

func _initialize() -> void:
	call_deferred(&"_run")

func expect(value: bool, detail: String) -> void:
	if not value:
		failures += 1
		printerr("SKY SALUTE FAIL: ",detail)

func _silence() -> AudioStreamWAV:
	var silent := AudioStreamWAV.new()
	silent.format=AudioStreamWAV.FORMAT_8_BITS
	silent.mix_rate=8000
	var pcm := PackedByteArray()
	pcm.resize(8000*6)
	silent.data=pcm
	return silent

func _run() -> void:
	var detector := RADIO.new()
	expect(CUES.TABLE.size()==22,"every packaged song has a cue sheet")
	var cues_tested := 0
	for track in CUES.TABLE.size():
		var rows: Array = CUES.TABLE[track]
		expect(rows.size()>=6,"each song has intermittent accents")
		for i in rows.size():
			var at := float(rows[i])*.001
			if i>0:
				expect(rows[i]-rows[i-1]>=2700,"song maintains quiet gaps")
			detector._festival_track = -1
			expect(detector._sample_festival_cue(track,at-.09)<0,"seeking just before the cue does not launch")
			expect(detector._sample_festival_cue(track,at-.04)<0,"the cue does not start early")
			var age := detector._sample_festival_cue(track,at+.023)
			expect(age>=0.0 and age<.040,"a cue renders on the scheduled beat")
			expect(detector._sample_festival_cue(track,at+.48)<0,"the visual expires between beats")
			expect(detector._sample_festival_cue(track,at+.11)<0,"seeking back into a cue does not replay it")
			cues_tested+=1
	detector.free()

	var base := BASE.new()
	root.add_child(base)
	base.build(Callable())
	var radio := RADIO.new()
	root.add_child(radio)
	await process_frame
	var left: Dictionary = base._turrets[0]
	var right: Dictionary = base._turrets[1]
	var left_rig: MeshInstance3D = left.sky_salute
	var right_rig: MeshInstance3D = right.sky_salute
	var held_left: Transform3D = left.casing.transform
	var held_right: Transform3D = right.casing.transform
	var start_pulses := Vector2i(left.pulses,right.pulses)
	# Use the existing installed recording when available. A bounded
	# silent stream still allows real transport tests in a source checkout.
	var track := 0
	var at := float(CUES.TABLE[track][0])*.001
	expect(at<4.0,"first cue fits the fallback transport fixture")
	var stream := load(RADIO.Catalogue.track_path(track)) as AudioStream if ResourceLoader.exists(RADIO.Catalogue.track_path(track)) else _silence()
	radio.tuned=true
	radio.track_index=track
	radio.stream=stream
	radio.play(maxf(0.0,at-.28))
	var seen := false
	var clean := true
	var timed := false
	var high := -INF
	var forward := -INF
	var deadline := Time.get_ticks_msec()+5000
	while radio.get_playback_position()<at+.65 and Time.get_ticks_msec()<deadline:
		await process_frame
		base.update_sentry_party(0.0,0.0)
		var age := radio.festival_accent_age()
		base.update_sentry_sky_salute(age)
		clean = clean and left_rig.visible==right_rig.visible
		if left_rig.visible:
			seen = true
			timed = timed or absf(radio.get_playback_position()-at)<.25
			high=maxf(high,left_rig.global_position.y-left.party_model.global_position.y)
			forward=maxf(forward,left.party_model.rotation.x)
	print("SKY SALUTE WITNESS: checked=",cues_tested," paired=",seen," rises=",high)
	expect(seen and timed and clean and high>3.0 and forward>.9,"both display flares lift, rise and share the live music cue")
	expect(left.casing.transform.is_equal_approx(held_left) and right.casing.transform.is_equal_approx(held_right),
		"no sentinel gameplay collision moved")
	expect(Vector2i(left.pulses,right.pulses)==start_pulses,"salute does not use the combat pulse")
	expect(not left_rig.visible and not right_rig.visible,"both display effects end between cues")
	radio.set_suspended(true)
	base.update_sentry_sky_salute(radio.festival_accent_age())
	expect(not left_rig.visible and not right_rig.visible,"audio suspension leaves no visible salute")
	# On successive synthetic cue windows, both ornamental birds must
	# pose before their flare; selection is not an every-N counter.
	var emitted := PackedInt32Array()
	var skipped := 0
	var min_gap := 99
	var max_gap := 0
	for cue in 18:
		base.update_sentry_party(0.0,0.0)
		base.update_sentry_sky_salute(-1.0)
		base.update_sentry_sky_salute(.025)
		expect(not left_rig.visible and not right_rig.visible,"no flash in the anticipation frames")
		base.update_sentry_party(0.0,0.0)
		base.update_sentry_sky_salute(.12)
		if left_rig.visible:
			if not emitted.is_empty():
				min_gap=mini(min_gap,cue-emitted[-1])
				max_gap=maxi(max_gap,cue-emitted[-1])
			emitted.append(cue)
			expect(right_rig.visible and left.party_model.rotation.x>.85 and right.party_model.rotation.x>.85,
				"every rendered cue has two articulated show poses")
		else:
			skipped += 1
			expect(not right_rig.visible,"skip never gives a one-sided flash")
	expect(skipped>0 and emitted.size()>5 and min_gap<max_gap and max_gap<=3,"cue spacing varies while avoiding long silent runs")
	# At a nonzero dance phase, the wrist must not snap back to the
	# neutral anchor at the cue boundary or accumulate the same cue twice.
	base.update_sentry_sky_salute(-1.0)
	base._salute_number=0
	base.update_sentry_party(.17,1.0)
	var wrist: Node3D = left.articulated_arm.wrist
	var dance_wrist := wrist.position
	base.update_sentry_sky_salute(0.0)
	expect(wrist.position.is_equal_approx(dance_wrist),"salute starts from the actual dancing wrist")
	base.update_sentry_sky_salute(.13)
	var lifted_wrist := wrist.position
	var shell_pose: Transform3D = left.party_model.transform
	base.update_sentry_sky_salute(.13)
	expect(wrist.position.is_equal_approx(lifted_wrist) and left.party_model.transform.is_equal_approx(shell_pose),
		"sampling the same salute instant twice does not move the rig")
	base.update_sentry_sky_salute(.439)
	expect(wrist.position.distance_to(dance_wrist)<.0001,"salute blends back into the underlying dance")
	base.update_sentry_sky_salute(-1.0)
	base.update_sentry_party(0.0,0.0)
	base.set_defense_active(true)
	base._enemy_provider=func() -> Array: return []
	var samples := 0
	var largest_step := 0.0
	for tick in 60:
		var before: float = left.pivot.rotation.y
		base._physics_process(1.0/60.0)
		var step := absf(angle_difference(before,left.pivot.rotation.y))
		if step>.00002:
			samples += 1
		largest_step = maxf(step,largest_step)
	expect(samples>53 and largest_step<.014,"idle sweep advances smoothly at each physics tick, not the pulse cadence")
	base.set_defense_active(false)
	var hub: Node3D = base._new_hub
	var installation: Node3D = hub._party_bloom
	var collar: MeshInstance3D = hub._party_pole_collars[hub.PARTY_BLOOM_COLLAR_STAGE]
	expect(installation.get_parent()==collar and installation.position.is_zero_approx() and not installation.visible,
		"the display is attached to a real lifting collar and hidden when idle")
	var skirt := installation.get_node("FacetedDarkSkirt") as MeshInstance3D
	var collar_width := collar.mesh.get_aabb().size.x
	var shell := skirt.mesh as TorusMesh
	var silhouette := shell.get_aabb().size * skirt.scale
	expect(is_equal_approx(installation.mount_radius,collar_width*.5)
		and absf(shell.inner_radius-collar_width*.5)<.04 and silhouette.x>10.0
		and silhouette.x>silhouette.y*8.0 and shell.rings==8,
		"wide, low, faceted skirt meets the actual outside edge of its support")
	expect(installation.find_children("*","CollisionObject3D",true,false).is_empty(),
		"the automatic display does not alter footing or create a projectile")
	for i in 125:
		hub.set_underside_rainbow(true,.10,false)
	var last_cue: int = installation.cue_count
	expect(last_cue>0 and installation.visible and hub._party_ball.visible and hub._party_ball_solid.collision_layer==1,
		"show starts itself on the deployed platform while leaving globe support intact")
	expect(collar.visible and installation.global_position.is_equal_approx(collar.global_position)
		and installation.position.y<.01 and installation.global_position.y>hub.global_position.y+hub.TRACK_Y+30.0,
		"the show housing rides the deployed common lift instead of crossing the deck")
	var parked_age: float = installation._age
	for i in 7:
		hub.set_underside_rainbow(true,0.0,false)
	expect(installation.cue_count==last_cue and is_equal_approx(parked_age,installation._age),
		"paused show neither repeats nor advances a cue")
	for i in 48:
		hub.set_underside_rainbow(true,.10,false)
	expect(installation.cue_count>last_cue,"the display cues recur without player input")
	hub.set_underside_rainbow(false,.10,false)
	expect(not installation.visible and not installation._effects.visible,"stopping the show clears the display immediately")
	var before_swap: int = installation.cue_count
	for i in 191:
		hub.set_underside_rainbow(false,.10,true)
	expect(installation.visible and installation.cue_count>before_swap and hub._kickstart_chopper.visible
		and not hub._party_ball.visible,"the other music show uses the same display without overlapping payloads")
	var fixture_count := 0
	for head: MeshInstance3D in hub._party_beam_heads:
		var etching := head.get_node_or_null("RecessedLensEtching") as MeshInstance3D
		if etching!=null and etching.mesh!=null and head.get_node_or_null("SearchlightHeadBody") is StaticBody3D:
			var bounds := etching.mesh.get_aabb()
			if bounds.size.x<1.55 and bounds.size.z<1.55:
				fixture_count+=1
	expect(fixture_count==11,"all searchlights have attached optics within their existing heads")
	# Release both buffered audio lanes before the test process exits.
	# The Dummy mixer can still hold the imported stream after pause.
	radio.stop_station()
	stream=null
	await create_timer(.18).timeout
	base.free()
	radio.free()
	await process_frame
	print("CRACKSHOT SKY SALUTE %s"%("PASS" if failures==0 else "FAIL"))
	quit(int(failures>0))
