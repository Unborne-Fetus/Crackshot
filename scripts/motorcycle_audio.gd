extends RefCounted
## Original synthesized vehicle cues. Periodic combustion cycles avoid an
## audible sample seam; pitched rolloff and load mixing happen at playback.
const RATE := 22050
static var _clips: Dictionary = {}

## Bake only the three clips that are requested on a first mount. They
## use native resources and lazy loading, so neither title nor arena
## boot has to decode audio for someone who does not ride.
const BANK := {
	&"start": "res://assets/motorcycle_audio/start.res",
	&"idle": "res://assets/motorcycle_audio/idle.res",
	&"drive": "res://assets/motorcycle_audio/drive.res",
}

static func clip(cue: StringName) -> AudioStreamWAV:
	if not _clips.has(cue):
		var stream := _load_baked(cue)
		_clips[cue] = _synthesize(cue) if stream == null else stream
	return _clips[cue]

static func _load_baked(cue: StringName) -> AudioStreamWAV:
	var path: String = BANK.get(cue, "")
	if path.is_empty() or not ResourceLoader.exists(path, "AudioStreamWAV"):
		return null
	# The cue cache already owns playback; avoid registering a second resource cache.
	var stream := ResourceLoader.load(path, "AudioStreamWAV", ResourceLoader.CACHE_MODE_IGNORE) as AudioStreamWAV
	if stream == null or stream.stereo or stream.mix_rate != RATE or stream.format != AudioStreamWAV.FORMAT_16_BITS:
		return null
	var looped := cue in [&"idle", &"drive"]
	if looped and (stream.loop_mode != AudioStreamWAV.LOOP_FORWARD or stream.loop_begin != 0 or stream.loop_end != RATE):
		return null
	if not looped and stream.loop_mode != AudioStreamWAV.LOOP_DISABLED:
		return null
	var frames := RATE if looped else roundi(float(RATE)*.73)
	return stream if stream.data.size() == frames*2 else null

static func _synthesize(cue: StringName) -> AudioStreamWAV:
	var stream := AudioStreamWAV.new()
	stream.format = AudioStreamWAV.FORMAT_16_BITS
	stream.mix_rate = RATE
	match cue:
		&"idle", &"drive":
			stream.data = _engine(cue==&"drive")
			stream.loop_mode = AudioStreamWAV.LOOP_FORWARD
			stream.loop_end = RATE
		_:
			stream.data = _effect(cue)
	return stream

static func _engine(drive: bool) -> PackedByteArray:
	# Two unequal exhaust pulses per crank envelope, not a smooth sine.
	# Whole cycles and a periodic texture keep both ends phase-continuous.
	var cycles := 31.0 if drive else 21.0
	var bytes := PackedByteArray()
	bytes.resize(RATE*2)
	for i in RATE:
		var t := float(i)/float(RATE)
		var phase := t*cycles
		var p := fposmod(phase,1.0)
		var q := fposmod(phase+.38,1.0)
		var press := pow(1.0-p,15.0)*smoothstep(0.0,.036,p)
		press += .78*pow(1.0-q,12.0)*smoothstep(0.0,.040,q)
		var crank := sin(TAU*phase)*.29 + sin(TAU*(phase*2.0-.16))*.34
		var bore := sin(TAU*phase*4.0)*.14+sin(TAU*phase*7.0)*.08
		var valve := sin(TAU*t*277.0)*sin(TAU*t*173.0)*press*.19
		var casing := sin(TAU*t*97.0+sin(TAU*t*5.0)*.45)*.044
		var buzz := (sin(TAU*t*479.0)+sin(TAU*t*683.0)*.40)*press
		var load_tone := (crank+bore)*(1.0+press*.55)+valve+casing
		var value := tanh(load_tone*.87+(press-.081)*.63+(buzz*.12 if drive else 0.0))
		bytes.encode_s16(i*2,roundi(value*21000.0))
	return bytes

static func _effect(cue: StringName) -> PackedByteArray:
	var duration := .73 if cue==&"start" else (.52 if cue==&"stop" else .33)
	var frames := roundi(float(RATE)*duration)
	var bytes := PackedByteArray()
	bytes.resize(frames*2)
	var rng := RandomNumberGenerator.new()
	rng.seed = 13831
	var pressure := 0.0
	var phase := 0.0
	var previous := 0.0
	for i in frames:
		var t := float(i)/float(RATE)
		var n := rng.randf_range(-1.0,1.0)
		previous = lerpf(previous,n,.22)
		var v := 0.0
		match cue:
			&"start":
				var starter := (sin(TAU*(73.0*t+15.0*t*t))*.17 + previous*.26)
				starter *= smoothstep(0.0,.025,t)*(1.0-smoothstep(.14,.32,t))
				var power := smoothstep(.12,.37,t)*(1.0-smoothstep(.47,.73,t))
				phase += lerpf(16.0,37.0,smoothstep(.11,.61,t))/RATE
				pressure = lerpf(pressure,pow(1.0-fposmod(phase,1.0),13.0),.27)
				v=starter + (sin(TAU*phase*2.0)*.26+sin(TAU*phase*4.0)*.15+(pressure-.071)*.52+previous*.18)*power
			&"stop":
				phase += maxf(7.0,26.0-41.0*t)/RATE
				v = (sin(TAU*phase*2.0)*.42+sin(TAU*phase*4.0)*.17+previous*.24)*exp(-t*12.0)
				v += sin(TAU*t*597.0)*exp(-absf(t-.112)*85.0)*.10
			_:
				var bump := (sin(TAU*(71.0*t-76.0*t*t))*.52+sin(TAU*t*122.0)*.24)*exp(-t*23.0)
				var scrape := (previous*.57+(n-previous)*.13)*exp(-t*21.0)
				var clack := sin(TAU*t*405.0)*.20*exp(-absf(t-.022)*76.0)
				v = bump+scrape+clack
		var envelope := smoothstep(0.0,.007,t)*(1.0-smoothstep(duration-.07,duration,t))
		bytes.encode_s16(i*2,roundi(clampf(v*envelope,-1.0,1.0)*28000.0))
	return bytes
