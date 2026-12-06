extends RefCounted
## Build-time generated original foley. Walk = heel, weight, toe;
## climb = fingertip strike, grip, short scrub. No synthesis in the input path.
const Catalog := preload("res://scripts/surface_catalog.gd")
const RATE := 24000
const Pack := preload("res://art/surface_library/surface_foley.res")
const CACHE_LIMIT := 24
const TAKES := 4
static var _clips: Dictionary = {}
static var _latest: Array[int] = []

static func valid_id(id: int) -> bool:
	return id >= 0 and id < Catalog.IDS.size()

static func sample(id: int, climb: bool, take: int) -> AudioStreamWAV:
	return _sample(id,climb,take,false)

static func landing(id: int, take: int) -> AudioStreamWAV:
	return _sample(id,false,take,true)

static func _sample(id: int, climb: bool, take: int, is_landing: bool) -> AudioStreamWAV:
	if not valid_id(id):
		return null
	take = posmod(take,TAKES)
	var hash_id := ((Catalog.IDS.size()*2+id) if is_landing else (id*2+int(climb)))*TAKES+take
	if _clips.has(hash_id):
		_latest.erase(hash_id)
		_latest.append(hash_id)
		return _clips[hash_id]
	if Pack.ids != Catalog.IDS or hash_id>=Pack.cues.size():
		return null
	var clip := AudioStreamWAV.new()
	clip.format = AudioStreamWAV.FORMAT_IMA_ADPCM
	clip.mix_rate = RATE
	clip.stereo = false
	clip.data = Pack.cues[hash_id]
	_clips[hash_id] = clip
	_latest.append(hash_id)
	if _latest.size() > CACHE_LIMIT:
		_clips.erase(_latest.pop_front())
	return clip

# Original seamless fabric/grit scrape; one cached mono resource, independent
# of footsteps and gameplay noise events.
static var _slide_clip: AudioStreamWAV
static func slide_loop() -> AudioStreamWAV:
	if _slide_clip!=null:
		return _slide_clip
	const COUNT := 12000
	const EDGE := 600
	var rng := RandomNumberGenerator.new()
	rng.seed=18372
	var samples := PackedFloat32Array()
	samples.resize(COUNT+EDGE)
	var slow := 0.0
	var mid := 0.0
	for i in samples.size():
		var raw := rng.randf_range(-1.0,1.0)
		slow=lerpf(slow,raw,.03)
		mid=lerpf(mid,raw,.26)
		samples[i]=(mid-slow)*.62+(raw-mid)*.18
	var bytes := PackedByteArray()
	bytes.resize(COUNT*2)
	for i in COUNT:
		var value := samples[i]
		if i<EDGE:
			value=lerpf(samples[COUNT+i],value,smoothstep(0.0,float(EDGE),float(i)))
		bytes.encode_s16(i*2,roundi(clampf(value,-1.0,1.0)*32767.0))
	_slide_clip=AudioStreamWAV.new()
	_slide_clip.format=AudioStreamWAV.FORMAT_16_BITS
	_slide_clip.mix_rate=12000
	_slide_clip.loop_mode=AudioStreamWAV.LOOP_FORWARD
	_slide_clip.loop_end=COUNT
	_slide_clip.data=bytes
	return _slide_clip
