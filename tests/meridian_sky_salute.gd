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
