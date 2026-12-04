extends RefCounted
## A local checkpoint, with an atomic replacement and one recovery copy.
const FORMAT := 1

static func read(path: String) -> Dictionary:
	for candidate in [path,path+".previous"]:
		var config := ConfigFile.new()
		if config.load(candidate)!=OK or config.get_value(&"run",&"format",0)!=FORMAT:
			continue
		var data: Variant = config.get_value(&"run",&"checkpoint",{})
		if data is Dictionary and data.get("position") is Vector3 and (data.position as Vector3).is_finite():
			return data
	return {}

static func write(path: String,data: Dictionary) -> bool:
	var pending := path+".pending"
	var previous := path+".previous"
	var config := ConfigFile.new()
	config.set_value(&"run",&"format",FORMAT)
	config.set_value(&"run",&"checkpoint",data)
	if config.save(pending)!=OK:
		return false
	if FileAccess.file_exists(path):
		if FileAccess.file_exists(previous):
			DirAccess.remove_absolute(previous)
		if DirAccess.rename_absolute(path,previous)!=OK:
			DirAccess.remove_absolute(pending)
			return false
	if DirAccess.rename_absolute(pending,path)==OK:
		return true
	if FileAccess.file_exists(previous):
		DirAccess.rename_absolute(previous,path)
	return false

static func as_dictionary(value: Variant) -> Dictionary:
	return value.duplicate(true) if value is Dictionary else {}

static func number(value: Variant,fallback: float) -> float:
	if (value is int or value is float) and is_finite(float(value)):
		return float(value)
	return fallback
