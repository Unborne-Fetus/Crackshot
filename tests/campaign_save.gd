extends SceneTree

const GAME := preload("res://main.tscn")
const Save := preload("res://scripts/campaign_save.gd")
const FILE := "user://qa_campaign_26.cfg"
var failures := 0

func _initialize() -> void:
	call_deferred("_run")

func expect(ok: bool,label: String) -> void:
	if not ok:
		failures += 1
		printerr("CAMPAIGN SAVE FAIL: ",label)

func clean() -> void:
	for path in [FILE,FILE+".pending",FILE+".previous"]:
		DirAccess.remove_absolute(path)

func fixture():
	var game = GAME.instantiate()
	game.campaign_save_path = FILE
	root.add_child(game)
	return game

func _run() -> void:
	clean()
	var game = fixture()
	await process_frame
	expect(game.play_button.text=="DEPLOY AT BASE","empty title shows new deployment")
	expect(not InputMap.has_action(&"return_base"),"old shortcut is unbound")
	game._start(false)
	game._apply_capture_state(1.0,true)
	var world = game.arena.open_world
	var records: Array = game.waypoint_towers.records()
	expect(records.size()>=4,"multiple authored towers are installed in the world")
	var earned: StringName = records[0].id
	var locked: StringName = records[1].id
	var before: Vector3 = game.player.global_position
	var map_key := InputEventKey.new()
	map_key.physical_keycode = KEY_M
	map_key.pressed = true
	game._input(map_key)
	expect(game.atlas.visible and game.arsenal.input_suspended,"M opens the atlas from inside Meridian and suspends weapons")
	game._atlas_travel(locked)
	expect(game.player.global_position.is_equal_approx(before) and game.atlas.visible,"locked tower cannot move the player")
	game.waypoint_towers.set_unlocked([earned])
	game._update_atlas_waypoints()
	game.player.health = 66.0
	game.player.shield_kills = 3
	game.arsenal.select_weapon(2)
	game.arsenal.magazines[2] = 7
	world._secured[3] = true
	world._defeated["910:4"] = true
	game.wildlife.set_defeated([&"fauna_52_40_06"])
	game._atlas_travel(earned)
	var landing: Vector3 = game.waypoint_towers.landing(earned)
	expect(not game.atlas.visible and game.player.global_position.is_equal_approx(landing),"unlocked marker travels to its base and closes map")
	expect(game.player.health==66.0 and game.arsenal.magazines[2]==7,"travel does not refill health or ammunition")
	game._pause(false)
	game.save_button.pressed.emit()
	expect(not Save.read(FILE).is_empty() and game.subhead.text=="CHECKPOINT SAVED","Pause Save Game writes a checkpoint")
	game.free()
	game = fixture()
	await process_frame
	expect(game.play_button.text=="CONTINUE","fresh launch offers Continue")
	game._start(true)
	expect(game.player.global_position.distance_to(landing)<0.15 and game.player.health==66.0 and game.player.shield_kills==3,"Continue restores the real position, health and charge")
	expect(game.arsenal.slot==2 and game.arsenal.magazines[2]==7,"Continue restores equipped slot and ammunition")
	expect(earned in game.waypoint_towers.unlocked_ids() and locked not in game.waypoint_towers.unlocked_ids(),"tower victories persist without unlocking others")
	expect(game.arena.open_world.is_secured(3) and game.arena.open_world._defeated.has("910:4"),"garrison progress survives a cold scene load")
	expect(&"fauna_52_40_06" in game.wildlife.defeated_ids(),"wildlife state survives the same checkpoint")
	game._apply_capture_state(1.0,true)
	game._set_atlas_open(true)
	game._atlas_travel(&"meridian")
	expect(game.player.global_position.is_equal_approx(game.arena.open_world.spawn_at_base()),"Meridian return works through the map")
	game.free()
	clean()
	if failures==0:
		print("CRACKSHOT CAMPAIGN SAVE PASS: local Continue, waypoint persistence, map-only travel, no refill")
	quit(0 if failures==0 else 1)
