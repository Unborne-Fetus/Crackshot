extends SceneTree
const Ambience := preload("res://scripts/world_ambience.gd")
const DELTA := 1.0/60.0
var failures := 0

func _initialize() -> void:
	call_deferred(&"_run")

func check(ok: bool,label: String) -> void:
	if not ok:
		failures += 1
		printerr("AMBIENCE WARMUP FAIL: ",label)

# The old mechanical brushing appeared as 20ms high-band bursts of
# 5.5–6.9x the median. Preserve continuously audible texture, not that pulse.
func _check_breeze_without_brush(clip: AudioStreamWAV) -> void:
	var bins: Array[float] = []
	var data := clip.data
	const window := 240
	for start in range(0,int(data.size()/2)-window,window):
		var power := 0.0
		for i in range(start+1,start+window):
			var edge := float(data.decode_s16(i*2)-data.decode_s16((i-1)*2))/32768.0
			power+=edge*edge
		bins.append(sqrt(power/(window-1)))
	bins.sort()
	var median := bins[bins.size()>>1]
	check(median>.003 and bins.back()<2.0*median,"breeze remains audible without the periodic high-band brush")

func _check_basin_wind(clip: AudioStreamWAV) -> void:
	const block_seconds := 2
	var pcm := clip.data
	check(clip.loop_begin==0 and clip.loop_end==clip.mix_rate*12 and pcm.size()==clip.loop_end*2 and not clip.stereo,
		"only the outdoor wind uses a seamless twelve-second mono bed")
	var block_length := clip.mix_rate*block_seconds
	var quietest := 1.0
	var strongest := 0.0
	var peak := 0.0
	for block in 6:
		var power := 0.0
		for i in range(block*block_length,(block+1)*block_length):
			var sample := float(pcm.decode_s16(2*i))/32768.0
			power += sample*sample
			peak=maxf(peak,absf(sample))
		var rms := sqrt(power/block_length)
		quietest=minf(quietest,rms)
		strongest=maxf(strongest,rms)
	var seam := absf(float(pcm.decode_s16(0)-pcm.decode_s16(pcm.size()-2))/32768.0)
	check(quietest>.012 and strongest>quietest*1.12 and strongest<quietest*1.70,
		"slow wind actually changes over the loop without falling silent or swinging too hard")
	check(peak<.13 and seam<.025,"wind peak and first/last sample step stay bounded")
	print("BASIN WIND: six windows, quietest %.4f, strongest %.4f, peak %.4f, seam %.5f" % [quietest,strongest,peak,seam])

func _check_idle_title_deployment() -> void:
	var fresh := Ambience.new()
	root.add_child(fresh)
	var basin := Ambience.Zone.BASIN
	# Simulate waiting on the title until both background preparations
	# finish. Then use actual SceneTree ticks, not direct calls which
	# would conceal a lost process wake-up.
	for _i in 170:
		fresh._process(DELTA)
	check(not fresh.is_processing() and fresh._score.stream!=null
		and fresh._bakes.is_empty() and not fresh._clips.has(basin),
		"long title wait leaves an idle mixer with uncached Basin wind")
	await process_frame
	fresh.set_scene(basin,true)
	await process_frame
	check(fresh.is_processing() and fresh._basin_clip_frames==1
		and not fresh._clips.has(basin),"cold Basin keeps processing through its first handoff frame")
	await process_frame
	check(fresh._clips.get(basin)==Ambience.BASIN_WIND
		and fresh._audible_scene==basin and fresh._lanes[0].voice.playing,
		"first deployment from the idle title actually plays the packaged outdoor bed")
	fresh.queue_free()

func _check_queued_third_zone() -> void:
	var fresh := Ambience.new()
	root.add_child(fresh)
	var deck := Ambience.Zone.DECK
	var interior := Ambience.Zone.INTERIOR
	var basin := Ambience.Zone.BASIN
	for _i in 170:
		fresh._process(DELTA)
	fresh._clips[interior] = Ambience.render_bed(interior)
	fresh._clips[basin] = Ambience.BASIN_WIND
	fresh.set_scene(deck,true)
	fresh._process(1.0)
	fresh.set_scene(interior,true)
	fresh._process(.25)
	check(fresh._lanes[0].voice.playing and fresh._lanes[1].voice.playing,
		"both real mixer lanes are occupied when a third zone is requested")
	fresh.set_scene(basin,true)
	fresh._process(.45)
	check(fresh.is_processing(), "freeing a voice does not put a queued third zone to sleep")
	await process_frame
	await process_frame
	var outdoor_playing := false
	for lane: Dictionary in fresh._lanes:
		outdoor_playing = outdoor_playing or (lane.scene==basin and lane.voice.playing
			and lane.voice.stream==Ambience.BASIN_WIND)
	check(fresh._audible_scene==basin and outdoor_playing,
		"the newest zone starts on real SceneTree frames without another request")
	fresh.queue_free()

func _run() -> void:
	check(Ambience.SCORE_VOLUME_DB==-6.0 and is_equal_approx(Ambience.OUTDOOR_WEATHER_MIX,.22),"quieter weather and stronger manual score have separate gain controls")
	var bed := Ambience.new()
	root.add_child(bed)
	var deck := Ambience.Zone.DECK
	var interior := Ambience.Zone.INTERIOR
	var basin := Ambience.Zone.BASIN
	check(bed._clips.is_empty() and bed._bakes.has(deck),"title queues the deck, not a complete synchronous render")
	for frame in 24:
		var job: Ambience.BedBake = bed._bakes.get(deck)
		var before := job.synthesized+job.encoded
		bed._process(DELTA)
		check(job.synthesized+job.encoded-before<=Ambience.BAKE_SAMPLES_PER_FRAME,
			"each frame has one shared synthesis/PCM budget")
	check(bed._clips.has(deck) and not bed._lanes[0].voice.playing and not bed._lanes[1].voice.playing,
		"the title prewarms the deck in silence")
	var deck_clip: AudioStreamWAV = bed._clips.get(deck)
	check(deck_clip!=null and deck_clip.data==Ambience.render_bed(deck).data and deck_clip.loop_mode==AudioStreamWAV.LOOP_FORWARD,
		"budgeted deck output retains authored PCM and loop points")
	_check_breeze_without_brush(deck_clip)
	bed.set_scene(deck,true)
	bed._process(DELTA)
	check(bed._audible_scene==deck and bed._lanes[0].voice.stream==deck_clip,
		"first Atrium deployment starts the prewarmed stream immediately")
	bed.set_playback_suspended(true)
	check(bed._playback_suspended and bed._lanes[0].voice.stream_paused,"report overlay pauses active ambience without discarding its stream")
	var held_gain: float = bed._lanes[0].gain
	var held_cursor: int = bed._score_cursor
	for frame in 30:
		bed._process(DELTA)
	check(bed._lanes[0].gain==held_gain and bed._score_cursor==held_cursor,"report pause freezes the mix and incremental score preparation")
	bed.set_playback_suspended(false)
	check(not bed._playback_suspended and not bed._lanes[0].voice.stream_paused and bed._lanes[0].voice.stream==deck_clip,"closing report resumes the same clip")
	for frame in 36:
		bed._process(DELTA)
	bed.set_scene(interior,true)
	check(not bed._clips.has(interior) and bed._bakes.has(interior) and bed._audible_scene==deck,
		"cold zone requests bounded preparation while the old bed remains audible")
	var pending: Ambience.BedBake = bed._bakes.get(interior)
	bed._process(DELTA)
	bed.set_scene(interior,false)
	bed._process(DELTA)
	bed.set_scene(interior,true)
	check(bed._bakes.get(interior)==pending and pending.synthesized==2*Ambience.BAKE_SAMPLES_PER_FRAME,
		"pause and resume preserve queued work instead of synthesizing again")
	for frame in 24:
		bed._process(DELTA)
	check(bed._audible_scene==interior and bed._clips[interior].data==Ambience.render_bed(interior).data,
		"interior loop completes identically and becomes audible")
	bed.set_scene(deck,true)
	check(bed._audible_scene==deck and bed._clips[deck]==deck_clip and bed._bakes.is_empty(),
		"rapid reversal reuses the already-playing deck voice and clip")
	for frame in 36:
		bed._process(DELTA)
	bed.set_scene(interior,true)
	for frame in 17:
		bed._process(DELTA)
	var normalized_power := 0.0
	for lane: Dictionary in bed._lanes:
		var voiced: AudioStreamPlayer = lane.voice
		var level := db_to_linear(voiced.volume_db-float(Ambience.MIX[lane.scene]))
		check(voiced.playing and level>.62 and level<.78,"both room streams remain audible near crossfade midpoint")
		normalized_power+=level*level
	check(normalized_power>.98 and normalized_power<1.02,
		"ordinary room transitions maintain unity combined normalized audio power")
	# Crossing a third boundary halfway through a crossfade cannot drop
	# one of the still-audible streams to reuse its mixer voice.
	bed.set_scene(basin,true)
	check(bed._lanes[0].voice.playing and bed._lanes[1].voice.playing,
		"cold third room does not cut either audible room abruptly")
	check(bed._basin_clip_frames==2 and not bed._bakes.has(basin),
		"cold Basin queues a handoff without allocating a synthesis job")
	var min_power := 1.0
	for frame in 75:
		bed._process(DELTA)
		if frame==1:
			check(bed._clips.get(basin)==Ambience.BASIN_WIND,
				"the packaged wind is ready after one transition frame")
		var total_power := 0.0
		for lane: Dictionary in bed._lanes:
			var voice: AudioStreamPlayer = lane.voice
			if voice.playing:
				var amplitude := db_to_linear(voice.volume_db-float(Ambience.MIX[lane.scene]))
				total_power += amplitude*amplitude
		min_power = minf(min_power,total_power)
	check(min_power>.98,"rapid three-room transition has no normalized mix dip (minimum %.3f)" % min_power)
	check(bed._audible_scene==basin and bed._clips[basin].data==Ambience.render_bed(basin).data,
		"the third zone gets the same loop with no blocking cold generation")
	_check_breeze_without_brush(bed._clips[basin])
	_check_basin_wind(bed._clips[basin])
	for pair: Array in [[basin,Ambience.Zone.BASIN_RADIO],[deck,Ambience.Zone.DECK_RADIO],[interior,Ambience.Zone.INTERIOR_RADIO]]:
		var normal: int = pair[0]
		var quiet: int = pair[1]
		bed.set_scene(normal,true,false)
		for frame in 40:
			bed._process(DELTA)
		var weather_lane: Dictionary = bed._lanes[0] if bed._lanes[0].scene==normal else bed._lanes[1]
		var before_fade: float = weather_lane.gain
		bed.set_scene(normal,true,true)
		bed._process(DELTA)
		check(weather_lane.gain<before_fade,"weather begins fading before a cold radio bed is fully baked")
		for frame in 38:
			bed._process(DELTA)
		var quiet_clip: AudioStreamWAV = bed._clips.get(quiet)
		check(bed._audible_scene==quiet and quiet_clip!=null and quiet_clip.data!=bed._clips[normal].data,
			"radio selects the no-wind/water bed for zone "+str(normal))
		check(quiet_clip!=null and quiet_clip.data==Ambience.render_bed(quiet).data and quiet_clip.data.count(0)<quiet_clip.data.size()-100,
			"radio keeps the deterministic room fan, engine or cavity tone for zone "+str(normal))
		check(quiet_clip!=null and quiet_clip.loop_end==quiet_clip.mix_rate*4,
			"all radio-safe clips keep the short weather-free loops")
		for lane: Dictionary in bed._lanes:
			if lane.scene==normal:
				check(not lane.voice.playing and is_zero_approx(float(lane.gain)),"full weather bed fades out, not just down")
		bed.set_scene(normal,true,false)
		check(bed._audible_scene==normal,"stopping the radio immediately begins restoration using the cached bed")
	check(is_zero_approx(Ambience._pluck(57,0.0)) and is_zero_approx(Ambience._breathy_whistle(69,0.0))
		and absf(Ambience._breathy_whistle(69,.5))<.001,"original instrument-inspired voices have bounded note edges")
	check(Ambience.SCORE_SECONDS==32 and Ambience.SCORE_MELODY.size()==64 and Ambience.SCORE_BASS.size()==16,"original score contains a complete 32-second two-phrase arrangement")
	var score := bed._score.stream as AudioStreamWAV
	check(score!=null and score.loop_end==Ambience.SCORE_SAMPLES and score.data.size()==Ambience.SCORE_SAMPLES*2,"longer original score is fully prepared within the incremental budget")
	if score!=null:
		check(score.data.decode_s16(0)==0 and absi(score.data.decode_s16(score.data.size()-2))<=1,"score loop has a silent seam")
		check(score.data.slice(0,score.data.size()/2)!=score.data.slice(score.data.size()/2),"second phrase is not a duplicate of the first")
	# Switching score-only to the same environmental zone must restart
	# the bed, even though the selected zone ID has not changed.
	bed.set_manual_selection(6)
	bed.set_scene(basin,true)
	for frame in 100:
		bed._process(DELTA)
	check(bed._score.playing and is_equal_approx(bed._score_gain,1.0),"manual score plays without a weather bed")
	check(is_equal_approx(bed._score.volume_db,Ambience.SCORE_VOLUME_DB) and bed._score.bus==&"Music","full manual score uses its increased Music-bus gain")
	for lane: Dictionary in bed._lanes:
		check(not lane.voice.playing,"score-only choice releases environmental playback")
	bed.set_scene(basin,false)
	for frame in 80:
		bed._process(DELTA)
	check(bed._score_held and bed._score.stream_paused and bed._score.stream==score
		and is_equal_approx(bed._score_gain,1.0),"ordinary pause holds the selected Western score clip and gain")
	bed.set_scene(basin,true)
	bed._process(DELTA)
	check(not bed._score_held and not bed._score.stream_paused and bed._score.stream==score,
		"resume reuses the same Western score decoder")
	bed.set_manual_selection(basin)
	bed.set_scene(basin,true)
	for frame in 64:
		bed._process(DELTA)
	check(bed._audible_scene==basin and (bed._lanes[0].voice.playing or bed._lanes[1].voice.playing) and not bed._score.playing,"same-zone manual choice restores the ambient bed")
	bed.set_manual_selection(-1)
	bed.set_scene(interior,false)
	for frame in 38:
		bed._process(DELTA)
	check(not bed.is_processing() and bed._bakes.is_empty(),"idle paused playback stops processing after its preparations finish")
	await _check_idle_title_deployment()
	await _check_queued_third_zone()
	if failures==0:
		print("CRACKSHOT AMBIENCE WARMUP PASS: silent title warmup, exact cached loops, bounded preparation and responsive crossfade")
	# Let the dummy audio driver release its playback references before
	# a fixed-fps test exits faster than one real audio mixing callback.
	var mixer_deadline := Time.get_ticks_msec()+120
	while Time.get_ticks_msec()<mixer_deadline:
		await process_frame
	bed.free()
	quit(int(failures>0))
