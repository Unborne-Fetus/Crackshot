extends SceneTree
## Regenerate the authored Basin sound-effect loop after changing its recipe.
## godot --headless --path . --script res://tools/bake_basin_wind.gd
const Ambience := preload("res://scripts/world_ambience.gd")

func _initialize() -> void:
	var wind: AudioStreamWAV = Ambience.render_bed(Ambience.Zone.BASIN)
	var result := ResourceSaver.save(wind, Ambience.BASIN_WIND_PATH, ResourceSaver.FLAG_COMPRESS)
	if result != OK:
		push_error("Cannot save Basin wind: %s" % error_string(result))
	quit(0 if result == OK else 1)
