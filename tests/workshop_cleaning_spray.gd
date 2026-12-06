extends SceneTree
const Gallery := preload("res://scripts/workshop_model_gallery.gd")
const Game := preload("res://main.tscn")
func _initialize() -> void:
	call_deferred("_run")
func _run() -> void:
	var gallery := Gallery.new()
	gallery._build_catalog()
	var entries := gallery.catalog.filter(func(row: Dictionary) -> bool: return row.id=="hub_polisher")
	var ok := entries.size()==1
	if ok:
		ok = entries[0].title=="Hub cleaning spray"
		var exhibit := Node3D.new()
		root.add_child(exhibit)
		gallery._build_asset(exhibit,entries[0].source,entries[0].variant)
		var bottle := exhibit.get_child(0)
		ok = ok and bottle.has_node("CleaningSprayBottle") and bottle.has_node("SprayTrigger")
		exhibit.queue_free()
	gallery.free()
	var game := Game.instantiate()
	ok = ok and game._gear_name(&"")=="Hub Cleaning Spray"
	game.free()
	await process_frame
	if ok:
		print("CRACKSHOT WORKSHOP CLEANING SPRAY PASS")
	else:
		printerr("CRACKSHOT WORKSHOP CLEANING SPRAY FAIL")
	quit(int(not ok))
