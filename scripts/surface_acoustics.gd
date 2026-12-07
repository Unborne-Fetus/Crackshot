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

# Original seamless friction foley, independent of gameplay noise events.
# Share a bounded bank by acoustic material family rather than synthesizing
# a new loop whenever the player enters a different tile of the same finish.
const SLIDE_PROFILES := [
	Vector4(.03,.26,.62,.18), # untagged grit
	Vector4(.06,.58,.27,.48), # metal
	Vector4(.10,.67,.16,.50), # glass / ice
	Vector4(.025,.18,.78,.12), # timber
	Vector4(.035,.34,.43,.40), # stone / paving
	Vector4(.04,.42,.56,.32), # dry loose ground
	Vector4(.013,.12,.88,.07), # wet soft ground
	Vector4(.025,.16,.48,.08), # fabric
	Vector4(.04,.23,.65,.07), # rubber / resin
	Vector4(.06,.48,.34,.32), # snow / vegetation
	Vector4(.025,.47,.57,.43), # volcanic grit
]
static var _slide_clips: Dictionary = {}

static func slide_profile(id: int) -> int:
	if not valid_id(id):
		return 0
	var key: StringName = Catalog.IDS[id]
	match key:
		&"glacial_frost", &"frozen_mud", &"solar_cell_grid", &"porcelain_tile", &"ceramic_tile", &"celadon_enamel_tile", &"iridescent_prismite": return 2
		&"asphalt_wet", &"puddled_clay", &"swamp_silt", &"wet_tidal_sand", &"rutted_mud", &"mud_rock", &"tar_shale": return 6
		&"carbon_laminate", &"ribbed_rubber", &"rubber", &"layered_amber_resin": return 8
		&"wind_snow", &"snowy_rock", &"alien_sod", &"dry_thatch": return 9
	match Catalog.FAMILIES[id]:
		"Metals": return 1
		"Glass": return 2
		"Wood": return 3
		"Architecture", "Terrain", "Roof and utility": return 4
		"Ground": return 5
		"Fabric": return 7
		"Volcanic": return 10
	return 0

static func slide_loop(id: int = -1) -> AudioStreamWAV:
	var profile := slide_profile(id)
	if _slide_clips.has(profile):
		return _slide_clips[profile]
	var tone: Vector4 = SLIDE_PROFILES[profile]
	const COUNT := 12000
	const EDGE := 600
	var rng := RandomNumberGenerator.new()
	rng.seed=18372+profile*104729
	var samples := PackedFloat32Array()
	samples.resize(COUNT+EDGE)
	var slow := 0.0
	var mid := 0.0
	for i in samples.size():
		var raw := rng.randf_range(-1.0,1.0)
		slow=lerpf(slow,raw,tone.x)
		mid=lerpf(mid,raw,tone.y)
		samples[i]=(mid-slow)*tone.z+(raw-mid)*tone.w
	var bytes := PackedByteArray()
	bytes.resize(COUNT*2)
	for i in COUNT:
		var value := samples[i]
		if i<EDGE:
			value=lerpf(samples[COUNT+i],value,smoothstep(0.0,float(EDGE),float(i)))
		bytes.encode_s16(i*2,roundi(clampf(value,-1.0,1.0)*32767.0))
	var clip := AudioStreamWAV.new()
	clip.format=AudioStreamWAV.FORMAT_16_BITS
	clip.mix_rate=12000
	clip.loop_mode=AudioStreamWAV.LOOP_FORWARD
	clip.loop_end=COUNT
	clip.data=bytes
	_slide_clips[profile]=clip
	return clip
