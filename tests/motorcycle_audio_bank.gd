extends SceneTree
## Run against source or as an external script against an exported pack.
const MotorcycleAudio := preload("res://scripts/motorcycle_audio.gd")
const FIRST_MOUNT: Array[StringName] = [&"start", &"idle", &"drive"]

func _initialize() -> void:
	call_deferred(&"_run")

func _run() -> void:
	var begin := Time.get_ticks_usec()
	var first: Array[AudioStreamWAV] = []
	for cue in FIRST_MOUNT:
		first.append(MotorcycleAudio.clip(cue))
	var load_us := Time.get_ticks_usec()-begin
	var fallback_us := 0
	for i in FIRST_MOUNT.size():
		var cue := FIRST_MOUNT[i]
		var baked := MotorcycleAudio._load_baked(cue)
		if baked == null or not _same(baked,first[i]) or MotorcycleAudio.clip(cue) != first[i]:
			printerr("CRACKSHOT VEHICLE AUDIO FAIL: baked missing, not used or not cached: ",cue)
			quit(1)
			return
		begin = Time.get_ticks_usec()
		var generated := MotorcycleAudio._synthesize(cue)
		fallback_us += Time.get_ticks_usec()-begin
		if not _same(generated,baked):
			printerr("CRACKSHOT VEHICLE AUDIO FAIL: baked sample data or settings changed: ",cue)
			quit(1)
			return
	for cue: StringName in [&"stop", &"ram"]:
		if MotorcycleAudio._load_baked(cue)!=null or not _same(MotorcycleAudio.clip(cue),MotorcycleAudio._synthesize(cue)):
			printerr("CRACKSHOT VEHICLE AUDIO FAIL: fallback behavior changed: ",cue)
			quit(1)
			return
	print("CRACKSHOT VEHICLE AUDIO PASS: exact PCM+format and lazy cache; first mount bank %d us vs runtime synthesis %d us" % [load_us,fallback_us])
	quit()

func _same(a:AudioStreamWAV,b:AudioStreamWAV) -> bool:
	return a.data==b.data and a.stereo==b.stereo and a.format==b.format and a.mix_rate==b.mix_rate \
		and a.loop_mode==b.loop_mode and a.loop_begin==b.loop_begin and a.loop_end==b.loop_end
