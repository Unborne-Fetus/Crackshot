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

func _run() -> void:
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
	bed.set_scene(deck,true)
	bed._process(DELTA)
	check(bed._audible_scene==deck and bed._lanes[0].voice.stream==deck_clip,
		"first Atrium deployment starts the prewarmed stream immediately")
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
	bed.set_scene(basin,true)
	for frame in 24:
		bed._process(DELTA)
	check(bed._audible_scene==basin and bed._clips[basin].data==Ambience.render_bed(basin).data,
		"the third zone gets the same loop with no blocking cold generation")
	bed.set_scene(basin,true,true)
	for frame in 34:
		bed._process(DELTA)
	var dry := Ambience.Zone.BASIN_DRY
	var dry_clip: AudioStreamWAV = bed._clips.get(dry)
	check(bed._audible_scene==dry and dry_clip!=null and dry_clip.data!=bed._clips[basin].data,
		"radio crossfades to the wind-only Basin bed rather than stopping ambience")
	check(dry_clip!=null and dry_clip.data==Ambience.render_bed(dry).data and dry_clip.data.count(0)<dry_clip.data.size()-100,
		"the no-surf mix has stable, non-silent wind and resonance")
	bed.set_scene(basin,true,false)
	check(bed._audible_scene==basin,"stopping the radio restores the original Basin bed")
	bed.set_scene(deck,true,true)
	check(bed._audible_scene==deck,"radio leaves Meridian's engine/deck ambience alone")
	bed.set_scene(deck,false)
	for frame in 33:
		bed._process(DELTA)
	check(not bed.is_processing() and bed._bakes.is_empty(),"idle paused playback stops processing after its preparations finish")
	if failures==0:
		print("CRACKSHOT AMBIENCE WARMUP PASS: silent title warmup, exact cached loops, bounded preparation and responsive crossfade")
	# Let the dummy audio driver release its playback references before
	# a fixed-fps test exits faster than one real audio mixing callback.
	var mixer_deadline := Time.get_ticks_msec()+120
	while Time.get_ticks_msec()<mixer_deadline:
		await process_frame
	bed.free()
	quit(int(failures>0))
