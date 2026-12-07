extends SceneTree
const Scene := preload("res://main.tscn")
const World := preload("res://scripts/open_world.gd")
const Names := ["Breakbeam","Gridline","Blondie's Gun","Longbreath"]
func _initialize() -> void:
	call_deferred("_run")
func _run() -> void:
	var game := Scene.instantiate()
	game.campaign_save_path = "user://display-names-test-%s.cfg" % Time.get_ticks_usec()
	root.add_child(game)
	await process_frame
	var good: bool = game.SLOT_LABELS==["BREAKBEAM","GRIDLINE","BLONDIE'S GUN","LONGBREATH"]
	for slot in Names.size():
		game.arsenal.select_weapon(slot)
		good = good and game.arsenal.get_status().weapon==Names[slot] and game.arsenal.WEAPONS[slot].name==Names[slot]
	good = good and World.COMMANDER_REWARDS[6]==&"motorcycle" and World.REWARD_NAMES[6]=="M-10.1011.11"
	good = good and World.MOTORCYCLE_DISPLAY_NAME==World.REWARD_NAMES[6]
	if good:
		print("CRACKSHOT FIELD DISPLAY NAMES PASS: names in slots and reward card; unchanged saved motorcycle key")
	else:
		printerr("CRACKSHOT FIELD DISPLAY NAMES FAIL")
	quit(int(not good))
