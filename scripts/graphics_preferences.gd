extends RefCounted
## Only presentation settings, persisted independently from campaign data.
const KEYS := [&"resolution",&"distance",&"shadows",&"mirrors",&"ground_foliage",&"edge_smoothing",&"camera_motion",&"frame_limit",&"visual_style"]
const DEFAULTS := {&"resolution":0,&"distance":0,&"shadows":0,&"mirrors":1,&"ground_foliage":0,&"edge_smoothing":0,&"camera_motion":1,&"frame_limit":0,&"visual_style":0}
const LIMITS := {&"resolution":4,&"distance":3,&"shadows":2,&"mirrors":2,&"ground_foliage":2,&"edge_smoothing":1,&"camera_motion":1,&"frame_limit":3,&"visual_style":1}
const FRAME_LIMITS := [0,30,60,120]
const SCALES := [1.0,.60,.75,.90,1.0]
const PROFILE_NAMES := ["Automatic","Performance","Balanced","Detail","Custom"]
const CUSTOM_PROFILE := 4
const RENDER_KEYS := [&"resolution",&"distance",&"shadows",&"mirrors",&"ground_foliage"]

static func profile(id: int,native_windows: bool) -> Dictionary:
	# Keep camera motion, the frame cap, and desktop anti-aliasing independent.
	match id:
		0: return {&"resolution":0,&"distance":0,&"shadows":0,&"mirrors":1,&"ground_foliage":0}
		1: return {&"resolution":2,&"distance":1,&"shadows":1,&"mirrors":0,&"ground_foliage":2}
		2: return {&"resolution":3,&"distance":2,&"shadows":0,&"mirrors":1,&"ground_foliage":1}
		3: return {&"resolution":4,&"distance":3 if native_windows else 2,&"shadows":2,&"mirrors":1,&"ground_foliage":0}
	return {}

static func matching_profile(options: Dictionary,native_windows: bool) -> int:
	for i in CUSTOM_PROFILE:
		var values := profile(i,native_windows)
		var matched := true
		for key: StringName in RENDER_KEYS:
			if normalize(key,options.get(key,DEFAULTS[key]))!=int(values[key]):
				matched = false
				break
		if matched:
			return i
	return CUSTOM_PROFILE

static func normalize(key: StringName,value: Variant) -> int:
	var fallback := int(DEFAULTS.get(key,0))
	if not (value is int) or not LIMITS.has(key):
		return fallback
	return int(value) if int(value)>=0 and int(value)<=int(LIMITS[key]) else fallback

static func read(path: String) -> Dictionary:
	var config := ConfigFile.new()
	var result := DEFAULTS.duplicate()
	if config.load(path)==OK:
		for key: StringName in KEYS:
			result[key] = normalize(key,config.get_value(&"graphics",key,DEFAULTS[key]))
	return result

static func write(path: String, options: Dictionary) -> bool:
	var config := ConfigFile.new()
	for key: StringName in KEYS:
		config.set_value(&"graphics",key,normalize(key,options.get(key,DEFAULTS[key])))
	return config.save(path)==OK

static func horizon_radius(index: int,native_windows: bool) -> int:
	match index:
		1: return 1
		2: return 2
		_: return 6 if native_windows else 2

static func outdoor_clip(index: int,native_windows: bool) -> float:
	match index:
		1: return 1760.0
		2: return 2900.0
		_: return 8700.0 if native_windows else 2900.0

static func frame_limit(index: int, browser: bool) -> int:
	return 0 if browser else FRAME_LIMITS[normalize(&"frame_limit",index)]
