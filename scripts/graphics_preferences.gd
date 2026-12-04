extends RefCounted
## Only presentation settings, persisted independently from campaign data.
const KEYS := [&"resolution",&"distance",&"shadows",&"mirrors",&"camera_motion"]
const DEFAULTS := {&"resolution":0,&"distance":0,&"shadows":0,&"mirrors":1,&"camera_motion":1}
const LIMITS := {&"resolution":4,&"distance":3,&"shadows":2,&"mirrors":1,&"camera_motion":1}
const SCALES := [1.0,.60,.75,.90,1.0]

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
