extends SceneTree

const Score := preload("res://scripts/frontier_score.gd")
var failures := 0

func _initialize() -> void:
	call_deferred("_run")

func expect(ok: bool, why: String) -> void:
	if not ok:
		failures+=1
		printerr("FRONTIER SCORE COMFORT FAIL: ",why)

# Read the playback voices' actual dB gains, normalized to their existing
# individual trims; an equal-power handoff stays at unity across both lanes.
func mix_power(score: Node) -> float:
	var power := 0.0
	for i in score.voices.size():
		var voice: AudioStreamPlayer = score.voices[i]
		if voice.playing:
			power += pow(db_to_linear(voice.volume_db-float(score.voice_levels[i])),2.0)
	return power

func check_selection_timing(score: Node) -> void:
	score.direct(true,Score.Mood.ROAM,"meridian_daybreak")
	score._process(Score.BLEND)
	var first: int=score.active
	score.direct(true,Score.Mood.ROAM,"the_salt_wire")
	score._process(Score.CONTEXT_BLEND*.5)
	var second: int=score.active
	expect(second!=first and score.voices[second].playing and score.active_manual_title=="the_salt_wire"
		and is_equal_approx(score.gains[second],.5) and is_equal_approx(score.gains[first],.5),
		"manual selection reaches both equal-power midpoints within 0.4 seconds")
	expect(absf(mix_power(score)-1.0)<.001,"manual crossfade has no envelope dip or boost")
	score._process(Score.CONTEXT_BLEND*.5)
	expect(is_equal_approx(score.gains[second],1.0) and score.voices[first].stream==null,
		"manual selection reaches full level and frees the old stream within 0.8 seconds")
	score.direct(true,Score.Mood.ROAM,"")
	score._process(Score.BLEND)
	var automatic: int=score.active
	# Invoke the same start path used at an automatic track's phrase ending.
	score._start(Score.Mood.ROAM)
	score._process(1.0)
	var incoming: int=score.active
	expect(score._blend_seconds==Score.BLEND and is_equal_approx(score.gains[incoming],.25)
		and is_equal_approx(score.gains[automatic],.75) and absf(mix_power(score)-1.0)<.001,
		"uninterrupted automatic phrase overlap is still four seconds at equal power")
	var oldest: AudioStream=score.voices[automatic].stream
	score.direct(true,Score.Mood.ROAM,"copper_mile")
	score._process(Score.CONTEXT_BLEND*.25)
	expect(score.active==incoming and score.voices[automatic].stream==oldest and score.voices[automatic].playing
		and absf(mix_power(score)-1.0)<.001,"waiting for a lane does not cut or amplify the existing mix")
	score._process(Score.CONTEXT_BLEND*.50)
	expect(score.voices[automatic].stream==null and is_equal_approx(score.gains[incoming],1.0),
		"queued manual selection retires the older recording within the short fade")
	score._process(Score.CONTEXT_BLEND*.125)
	expect(score.active==automatic and score.voices[automatic].playing and score.active_manual_title=="copper_mile"
		and score.voices[automatic].stream.resource_path==Score.recording_path("copper_mile")
		and score.gains[automatic]>0.0 and absf(mix_power(score)-1.0)<.001,
		"queued physical recording starts within 0.7 seconds, at an intact mix envelope")
	score.direct(false,Score.Mood.ROAM,"copper_mile")
	score._process(.1)
	expect(score.voices[automatic].stream_paused,"manual playback still retains its stream when paused")
	score.direct(false,Score.Mood.ROAM,"the_fiddlers_fare")
	score._process(.1)
	expect(score.active==-1 and not score.voices[automatic].playing,"a changed selection stays silent while the cabinet is open")
	score.direct(true,Score.Mood.ROAM,"the_fiddlers_fare")
	score._process(Score.CONTEXT_BLEND*.5)
	expect(score.active>=0 and score.voices[score.active].playing and is_equal_approx(score.gains[score.active],.5),
		"when the cabinet closes, the new recording fades in promptly instead of taking four seconds")
	score.direct(false,Score.Mood.ROAM)
	score._process(Score.BLEND)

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
	expect(second!=first and score.gains[first]>0.0 and score.gains[second]>0.0,"live crossfade retains both voices")
	score.direct(true,Score.Mood.ROAM,"the_salt_wire")
	score._process(.1)
	expect(score.active==second and score.active_manual_title=="wire_over_arroyo","a genuinely audible outgoing voice delays the queued request")
	score.voices[first].stop()
	score._process(.1)
	expect(score.active==first and score.active_manual_title=="the_salt_wire" and score.voices[first].playing,"ended outgoing voice releases lane immediately for queued track")
	expect(score.gains[first]>0.0 and score.gains[first]<.2,"reused silent lane begins with a fresh envelope")
	var surviving_stream := score.voices[second].stream
	var surviving_gain: float = score.gains[second]
	score.voices[first].stop()
	score.direct(true,Score.Mood.ROAM,"meridian_daybreak")
	score._process(.05)
	expect(score.active==first and score.active_manual_title=="meridian_daybreak" and score.voices[first].playing,
		"interrupted incoming lane can immediately restart without waiting for outgoing silence")
	expect(score.voices[second].playing and score.voices[second].stream==surviving_stream and score.gains[second]>0.0
		and score.gains[second]<surviving_gain,"the still-audible outgoing lane retains its recording and continues fading")
	expect(is_equal_approx(score.gains[first],.05/Score.CONTEXT_BLEND),"interrupted incoming lane starts with a fresh envelope")
	score.direct(false,Score.Mood.ROAM)
	score._process(Score.BLEND)
	expect(score.active==-1 and score.gains==[0.0,0.0] and score.voices[0].stream==null and score.voices[1].stream==null,"disabling score releases both streams")
	score.direct(true,Score.Mood.ROAM,"meridian_daybreak")
	score._process(.25)
	expect(score.active>=0 and score.active_manual_title=="meridian_daybreak" and score.voices[score.active].playing,"reenabling starts a fresh audible selection")
	score.direct(false,Score.Mood.ROAM)
	score._process(Score.BLEND)
	check_selection_timing(score)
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
