extends SceneTree
## Invoke: godot --headless --path . --script res://tools/bake_slide_foley.gd
const Recipe := preload("res://tools/slide_foley_recipe.gd")
const SAVED := "res://art/surface_library/slide_foley.res"

func _initialize() -> void:
	# Use this resource only as an indexed library, never as a random voice.
	var pack := AudioStreamRandomizer.new()
	for profile in Recipe.SLIDE_PROFILES.size():
		pack.add_stream(profile,Recipe.build(profile))
	var result := ResourceSaver.save(pack,SAVED,ResourceSaver.FLAG_COMPRESS)
	if result!=OK:
		printerr("Slide foley bake failed: ",error_string(result))
	else:
		print("Slide foley bake: ",pack.streams_count," original friction loops")
	quit(0 if result==OK else 1)
