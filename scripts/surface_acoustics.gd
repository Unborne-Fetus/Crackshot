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
