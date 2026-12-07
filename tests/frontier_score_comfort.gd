extends SceneTree

const Score := preload("res://scripts/frontier_score.gd")
var failures := 0

func _initialize() -> void:
	call_deferred("_run")

func expect(ok: bool, why: String) -> void:
	if not ok:
		failures+=1
		printerr("FRONTIER SCORE COMFORT FAIL: ",why)

func _run() -> void:
	var music := AudioServer.get_bus_index(&"Music")
	expect(music>=0,"project loads the real Music bus")
	if music<0:
		quit(1)
		return
	var saved_gain:=AudioServer.get_bus_volume_db(music)
	var saved_effects:=AudioServer.get_bus_effect_count(music)
	await process_frame
	var score:=Score.new()
	root.add_child(score)
	score.set_process(false)
	score.requested_title="wire_over_arroyo"
	score._start(Score.Mood.ROAM)
	var soft:=score.voices[score.active]
	var bus:=AudioServer.get_bus_index(Score.SOFT_SCORE_BUS)
	expect(soft.stream!=null and soft.bus==Score.SOFT_SCORE_BUS and bus>=0,
		"the real bright track uses the narrow filtered stream path")
	score.requested_title="meridian_daybreak"
	score._start(Score.Mood.ROAM)
	expect(score.voices[score.active].stream!=null and score.voices[score.active].bus==&"Music"
		and soft.bus==Score.SOFT_SCORE_BUS,"unaffected incoming track and outgoing filtered track crossfade separately")
	score.requested_title="iron_horse_overdrive"
	score._start(Score.Mood.RIDE)
	expect(score.voices[score.active].stream!=null and score.voices[score.active].bus==Score.SOFT_SCORE_BUS
		and AudioServer.get_bus_index(Score.SOFT_SCORE_BUS)==bus,"riding score reuses the one comfort route")
	if bus>=0:
		var eq:=AudioServer.get_bus_effect(bus,0) as AudioEffectEQ10
		expect(eq!=null and eq.get_band_gain_db(7)==-4.0 and eq.get_band_gain_db(6)==0.0 and eq.get_band_gain_db(8)==0.0
			and AudioServer.get_bus_send(bus)==&"Music","only the measured upper-mid band is softened ahead of normal Music mix")
	expect(AudioServer.get_bus_effect_count(music)==saved_effects and AudioServer.get_bus_volume_db(music)==saved_gain,
		"main Music controls and installed effects are untouched")
	# Verify the complete measured catalogue and bounded gain correction.
	var loudest: float = -INF
	var quietest: float = INF
	var count := 0
	for title in Score.ROAM_POOL+Score.RIDING+[Score.SPECIAL[Score.Mood.FIGHT]]:
		expect(Score.ORIGINAL_LUFS.has(title),"every automatic original has a measured recording")
		var trim := Score.track_trim_db(title)
		expect(absf(trim)<=3.001,"individual trim stays within three dB")
		var adjusted := float(Score.ORIGINAL_LUFS[title])+trim
		loudest=maxf(loudest,adjusted)
		quietest=minf(quietest,adjusted)
		count+=1
	expect(count==33 and Score.ORIGINAL_LUFS.size()==33,"exactly 33 original recordings calibrated")
	expect(loudest-quietest<3.0,"static trim reduces measured source loudness span below three LU")
	expect(is_equal_approx(Score.track_trim_db("bell_at_san_lucero"),-2.7) and is_equal_approx(Score.track_trim_db("copper_mile"),2.8),"extreme recordings receive opposite bounded corrections")
	for title in Score.MANUAL_ONLY:
		expect(Score.track_trim_db(title)==0.0,"unmeasured manual recordings keep authored gain")
	# Exercise real playback voices with deterministic envelope steps.
	for voice in score.voices:
		voice.stop()
		voice.stream=null
	score.active=-1
	score.gains=[0.0,0.0]
	score.direct(true,Score.Mood.ROAM,"meridian_daybreak")
	score._process(Score.BLEND)
	var first:=score.active
	expect(first>=0 and score.voices[first].playing and is_equal_approx(score.gains[first],1.0),"initial voice reaches full envelope")
	score.direct(true,Score.Mood.ROAM,"wire_over_arroyo")
	score._process(.25)
	var second:=score.active
	expect(is_equal_approx(score.voice_trim_db[first],Score.track_trim_db("meridian_daybreak")) and is_equal_approx(score.voice_trim_db[second],Score.track_trim_db("wire_over_arroyo")),"overlap retains each recording's own trim")
	for lane in [first,second]:
		var expected_db := Score.LEVEL_DB+float(score.voice_trim_db[lane])+linear_to_db(maxf(.0001,sin(float(score.gains[lane])*PI*.5)))
		expect(is_equal_approx(score.voices[lane].volume_db,expected_db),"live voice applies its independent trim plus envelope")
	expect(second!=first and score.gains[first]>0.0 and score.gains[second]>0.0,"live crossfade retains both voices")
	score.direct(true,Score.Mood.ROAM,"the_salt_wire")
	score._process(.1)
	expect(score.active==second and score.active_manual_title=="wire_over_arroyo","a genuinely audible outgoing voice delays the queued request")
	score.voices[first].stop()
	score._process(.1)
	expect(score.active==first and score.active_manual_title=="the_salt_wire" and score.voices[first].playing,"ended outgoing voice releases lane immediately for queued track")
	expect(score.gains[first]>0.0 and score.gains[first]<.1,"reused silent lane begins with a fresh envelope")
	expect(is_equal_approx(score.voice_trim_db[first],Score.track_trim_db("the_salt_wire")),"reused lane receives the replacement track trim")
	var surviving_stream := score.voices[second].stream
	var surviving_gain: float = score.gains[second]
	var surviving_trim: float = score.voice_trim_db[second]
	score.voices[first].stop()
	score.direct(true,Score.Mood.ROAM,"meridian_daybreak")
	score._process(.05)
	expect(score.active==first and score.active_manual_title=="meridian_daybreak" and score.voices[first].playing,
		"interrupted incoming lane can immediately restart without waiting for outgoing silence")
	expect(score.voices[second].playing and score.voices[second].stream==surviving_stream and score.gains[second]>0.0
		and score.gains[second]<surviving_gain,"the still-audible outgoing lane retains its recording and continues fading")
	expect(is_equal_approx(score.voice_trim_db[second],surviving_trim) and is_equal_approx(score.voice_trim_db[first],Score.track_trim_db("meridian_daybreak")),"recovery retains outgoing trim and refreshes incoming trim")
	expect(is_equal_approx(score.gains[first],.05/Score.BLEND),"interrupted incoming lane starts with a fresh envelope")
	score.direct(false,Score.Mood.ROAM)
	score._process(Score.BLEND)
	expect(score.active==-1 and score.gains==[0.0,0.0] and score.voices[0].stream==null and score.voices[1].stream==null,"disabling score releases both streams")
	score.direct(true,Score.Mood.ROAM,"meridian_daybreak")
	score._process(.25)
	expect(score.active>=0 and score.active_manual_title=="meridian_daybreak" and score.voices[score.active].playing,"reenabling starts a fresh audible selection")
	for voice in score.voices:
		voice.stop()
		voice.stream=null
	score.queue_free()
	for frame in 12:
		await process_frame
	await create_timer(.2).timeout
	OS.delay_msec(110)
	await process_frame
	if bus>=0:
		AudioServer.remove_bus(bus)
	if failures==0:
		print("CRACKSHOT SCORE COMFORT PASS: selective upper-mid EQ, independent voices, normal Music route")
	quit(int(failures>0))
