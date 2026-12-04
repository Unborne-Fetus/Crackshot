extends RefCounted
## Short authored material/charge cues; all are cached mono WAVs for Web and desktop.
const RATE := 24000
const MAX_VOICES := 10
static var _bank: Dictionary = {}
static var _recent: Dictionary = {}
static var allow_headless_preview := false

static func surface(collider: Object) -> StringName:
	if collider is Node:
		if collider.has_meta(&"step_surface"):
			return StringName(collider.get_meta(&"step_surface"))
		var lower := String(collider.name).to_lower()
		if "terrain" in lower or "sand" in lower or "gravel" in lower:
			return &"grit"
		if "deck" in lower or "catwalk" in lower or "gangway" in lower or "tread" in lower or "steel" in lower or "hoverstation" in lower:
			return &"metal"
	return &"stone"

static func sample(cue: StringName, take: int = 0) -> AudioStreamWAV:
	var key := "%s:%d" % [cue,take]
	if _bank.has(key):
		return _bank[key]
	var random := RandomNumberGenerator.new()
	random.seed = 948724 + take*1487 + absi(String(cue).hash())
	var duration := (0.31 if cue==&"tell" else (0.26 if cue==&"hostile" else (0.20 if cue==&"land" else 0.15)))
	var count := int(RATE*duration)
	var data := PackedByteArray()
	data.resize(count*2)
	var low := 0.0
	var grit := 0.0
	for index in count:
		var t := float(index)/RATE
		var raw := random.randf_range(-1.0,1.0)
		low = lerpf(low,raw,0.17)
		grit = lerpf(grit,raw,0.55)
		var high := raw-low
		var out := 0.0
		match cue:
			&"metal":
				out = sin(TAU*(127.0+take*13.0)*t)*exp(-t*52.0)*0.40 + high*exp(-t*190.0)*0.46
				out += (sin(TAU*730.0*t)+0.55*sin(TAU*1110.0*t))*exp(-t*26.0)*0.11
			&"grit":
				var pebbles := pow(maxf(0.0,sin(t*TAU*(37.0+take*3.0))),3.0)
				out = low*exp(-t*19.0)*0.68 + high*pebbles*exp(-t*21.0)*0.20 + sin(TAU*(54.0+take*5.0)*t)*exp(-t*48.0)*0.19
			&"land":
				var heel := maxf(0.0,t-0.028)
				out = sin(TAU*(56.0+take*4.0)*t)*exp(-t*20.0)*0.49 + grit*exp(-t*27.0)*0.41 + sin(TAU*91.0*heel)*exp(-heel*42.0)*0.18
			&"tell":
				var p := t/duration
				var sweep := t*(540.0+380.0*p)
				out = (sin(TAU*sweep)+0.38*sin(TAU*sweep*1.49))*sin(PI*p)*0.27 + high*pow(sin(PI*p),2.0)*0.075
			&"hostile":
				out = sin(TAU*t*(148.0-112.0*t))*exp(-t*20.0)*0.36 + raw*exp(-t*78.0)*0.40 + sin(TAU*760.0*t)*exp(-t*34.0)*0.14
		var ramp := minf(t*650.0,1.0)*minf((duration-t)*110.0,1.0)
		data.encode_s16(index*2,roundi(32767.0*clampf(out*ramp,-0.92,0.92)))
	var wav := AudioStreamWAV.new()
	wav.format = AudioStreamWAV.FORMAT_16_BITS
	wav.mix_rate = RATE
	wav.data = data
	_bank[key] = wav
	return wav

static func spatial(owner: Node3D,cue: StringName,at: Vector3,gain: float,reach: float) -> AudioStreamPlayer3D:
	if not owner.is_inside_tree() or (DisplayServer.get_name()=="headless" and not allow_headless_preview):
		return null
	var tree := owner.get_tree()
	if tree.get_node_count_in_group(&"field_audio_voice")>=MAX_VOICES:
		return null
	var now := Time.get_ticks_msec()
	if cue==&"tell" and now-int(_recent.get(cue,-1000))<94:
		return null
	_recent[cue] = now
	var voice := AudioStreamPlayer3D.new()
	voice.name = "FoeWindup" if cue==&"tell" else "FoePulse"
	voice.stream = sample(cue)
	voice.volume_db = gain
	voice.max_distance = reach
	voice.unit_size = 7.0
	owner.add_child(voice)
	voice.top_level = true
	voice.global_position = at
	voice.add_to_group(&"field_audio_voice")
	voice.finished.connect(voice.queue_free)
	# Fallback cleanup handles suspended or outputless browser/device audio.
	var purge := Timer.new()
	purge.one_shot = true
	voice.add_child(purge)
	purge.timeout.connect(voice.queue_free)
	purge.start(0.40)
	voice.play()
	return voice
