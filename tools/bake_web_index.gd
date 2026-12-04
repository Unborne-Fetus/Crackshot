extends SceneTree
## Run before exporting Web. Tests compare the baked index to the procedural
## generator, including maps, roads, tunnels and defender socket counts.
const World := preload("res://scripts/open_world.gd")

func _initialize() -> void:
	call_deferred("_bake")

func _bake() -> void:
	var native := World.new()
	root.add_child(native)
	DirAccess.make_dir_recursive_absolute(ProjectSettings.globalize_path("res://generated"))
	var check := World.new()
	var ok := native.bake_web_index(World.WEB_INDEX_PATH) and check.load_web_index(World.WEB_INDEX_PATH)
	for key in World.WEB_INDEX_FIELDS:
		ok = ok and native.get(key)==check.get(key)
	check.free()
	if ok:
		print("CRACKSHOT WEB INDEX PASS: deterministic road, tunnel and fort data roundtrip")
	else:
		printerr("CRACKSHOT WEB INDEX FAIL: the packaged index diverges from the native world")
	quit(0 if ok else 1)
