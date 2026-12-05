extends SceneTree

const Arena := preload("res://scripts/arena.gd")

const GAME := preload("res://main.tscn")
const Save := preload("res://scripts/campaign_save.gd")
const World := preload("res://scripts/open_world.gd")
const FILE := "user://qa_campaign_38.cfg"
const REWARD := "user://qa_campaign_38_rewards.cfg"
const SETTINGS := "user://qa_campaign_38_settings.cfg"
var failures := 0

class TitleUpdateProbe extends Node:
	var asked := false
	var saved: Dictionary = {}
	func apply_after_return_to_title(enabled: bool) -> bool:
		asked = enabled
		saved = Save.read(FILE)
		return enabled

func _initialize() -> void:
	call_deferred("_run")

func expect(ok: bool,label: String) -> void:
	if not ok:
		failures += 1
		printerr("CAMPAIGN SAVE FAIL: ",label)

func clean() -> void:
	for path in [FILE,FILE+".pending",FILE+".previous",REWARD,SETTINGS]:
		DirAccess.remove_absolute(path)

func fixture():
	var game = GAME.instantiate()
	game.campaign_save_path = FILE
	game.reward_save_path = REWARD
	game.audio_settings_path = SETTINGS
	root.add_child(game)
	return game

func _run() -> void:
	clean()
	var game = fixture()
	await process_frame
	expect(game.play_button.text=="NEW GAME","empty title shows new deployment")
	expect(not InputMap.has_action(&"return_base"),"old shortcut is unbound")
	expect(game.clear_save_button.visible and game.clear_save_button.disabled,"empty title cannot erase nonexistent progress")
	for btn in game.menu.find_children("*","Button",true,false):
		expect(btn.text not in ["RESTART AT BASE","RESET ENCOUNTERS","RESET TARGETS"],"obsolete restart and encounter buttons are absent")

	game.play_button.pressed.emit()
	game._apply_capture_state(1.0,true)
	expect(not Save.read(FILE).is_empty(),"new deployment establishes an automatic checkpoint")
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
	var colony: Vector2 = World.POIS[23][1]
	var site_pointer: Vector2 = game.atlas._screen(colony,game.atlas._map_rect())
	game.atlas._pointer_action(site_pointer,true)
	expect(game.atlas.navigation_pin.is_equal_approx(colony) and Save.read(FILE).get("atlas_pin",{}).get("site")==23,
		"placing a named pin checkpoints it immediately, without leaving the map")
	game.waypoint_towers.set_unlocked([earned])
	game._update_atlas_waypoints()
	game.player.health = 66.0
	game.player.shield_kills = 3
	game.arsenal.super_charge = 60
	game.arsenal.select_weapon(2)
	game.arsenal.magazines[2] = 7
	world._secured[3] = true
	world._defeated["910:4"] = true
	game.wildlife.set_defeated([&"fauna_52_40_06"])
	await game._atlas_travel(earned)
	var landing: Vector3 = game.waypoint_towers.landing(earned)
	expect(not game.atlas.visible and game.player.global_position.is_equal_approx(landing),"unlocked marker travels to its base and closes map")
	expect(game.player.health==66.0 and game.arsenal.magazines[2]==7,"travel does not refill health or ammunition")
	game._pause(false)
	var paused := Save.read(FILE)
	expect(paused.health==66.0 and paused.waypoints.has(earned),"pausing autosaves without pressing Save Now")
	var update_probe := TitleUpdateProbe.new()
	game.add_child(update_probe)
	game._windows_updater = update_probe
	game._auto_update_at_title = true
	game._save_settings()
	expect(not update_probe.asked,"pausing does not interrupt play or reopen the game")
	game.main_menu_button.pressed.emit()
	expect(update_probe.asked and update_probe.saved.health==66.0 and update_probe.saved.waypoints.has(earned),
		"opts in to handoff only at the Main Menu with a committed checkpoint")
	expect(game.play_button.text=="CONTINUE" and game.clear_save_button.visible,"pause can return to the separate start menu")
	game.clear_save_button.pressed.emit()
	expect(game.clear_card.visible and FileAccess.file_exists(FILE),"Clear Save asks for confirmation without deleting anything")
	game._clear_cancel.pressed.emit()
	expect(not game.clear_card.visible and not Save.read(FILE).is_empty(),"cancel protects current progress")
	game.free()
	game = fixture()
	await process_frame
	expect(game.play_button.text=="CONTINUE","fresh launch offers Continue")
	expect(game._auto_update_at_title,"automatic title install preference survives a launch")
	game._start(true)
	expect(game.player.global_position.distance_to(landing)<0.15 and game.player.health==66.0 and game.player.shield_kills==3,"Continue restores the real position, health and charge")
	expect(game.arsenal.slot==2 and game.arsenal.magazines[2]==7 and game.arsenal.super_charge==60,"Continue restores equipped slot, ammunition, and earned Super charge")
	expect(earned in game.waypoint_towers.unlocked_ids() and locked not in game.waypoint_towers.unlocked_ids(),"tower victories persist without unlocking others")
	expect(game.arena.open_world.is_secured(3) and game.arena.open_world._defeated.has("910:4"),"garrison progress survives a cold scene load")
	expect(&"fauna_52_40_06" in game.wildlife.defeated_ids(),"wildlife state survives the same checkpoint")
	expect(game.atlas.navigation_pin.is_equal_approx(colony) and game.atlas.navigation_pin_title=="Farlight Colony"
		and game.atlas._pinned_site==23,"cold Continue restores the named destination and authored-road route")
	game._apply_capture_state(1.0,true)
	game._set_atlas_open(true)
	var before_cancel: Vector3 = game.player.global_position
	var streamed_world = game.arena.open_world
	var base_cell: Vector2i = streamed_world._cell(streamed_world._map(streamed_world.spawn_at_base()))
	var already_resident: Array = streamed_world.chunks.keys()
	game._atlas_travel(&"meridian")
	expect(game.atlas.travel_loading and game.player.global_position.is_equal_approx(before_cancel),"cold travel holds current location while preparing landing")
	await process_frame
	game._pause(false)
	await process_frame
	await process_frame
	expect(not game.atlas.travel_loading and game.player.global_position.is_equal_approx(before_cancel),"pausing during preparation cancels without moving player")
	for key: Vector2i in streamed_world.chunks:
		var offset := (key-base_cell).abs()
		if maxi(offset.x,offset.y)<=1:
			expect(key in already_resident,"canceled landing does not keep staged destination tiles resident")
	game._start(true)
	game._apply_capture_state(1.0,true)
	game._set_atlas_open(true)
	await game._atlas_travel(&"meridian")
	expect(game.player.global_position.is_equal_approx(game.arena.open_world.spawn_at_base()),"Meridian return works through the map")
	for i in 16:
		await physics_frame
	# Reproduce the marked dead end of the east tutorial. M then Enter
	# should use the unlocked Atlas waypoint instead of a new shortcut.
	var mark: Vector3 = game.arena.tutorial_room.to_global(Vector3(.50,-.04,Arena.TUTORIAL_END_Z+6.26))
	game.player.relocate_player(mark)
	game._sync_zone()
	game._apply_capture_state(1.0,true)
	var original_shutter: Node3D = game.arena.tutorial_door
	var sign: Label3D = game.arena.tutorial_room.get_node_or_null("TutorialReturnSign") as Label3D
	expect(sign!=null and sign.text.contains("MERIDIAN ATRIUM"),"the marked end has a clear map return sign")
	game.player.health = 63.0
	game.player._regen_wait = 90.0
	game._input(map_key)
	expect(game.atlas.visible and game.player.global_position.is_equal_approx(mark),
		"opening the end-of-tutorial map alone cannot move the player")
	var confirm := InputEventKey.new()
	confirm.physical_keycode = KEY_ENTER
	confirm.pressed = true
	game._input(confirm)
	expect(game.atlas.visible and not game.atlas.travel_loading and not game.atlas.travel_blocked_hint.is_empty(),
		"Atlas cannot teleport out of an uncleared live-fire drill and explains why")
	for guard: CharacterBody3D in game.arena.tutorial_enemies:
		if guard.enabled:
			guard.take_quiet_damage(1000000.0)
	game._input(confirm)
	for frame in 90:
		if not game.atlas.visible and not game.atlas.travel_loading:
			break
		await process_frame
	expect(not game.atlas.visible and game.player.global_position.distance_to(game.arena.open_world.spawn_at_base())<.25,
		"from the marked end M then Enter uses the real Meridian map return")
	expect(is_equal_approx(game.player.health,63.0) and game.arsenal.magazines[2]==7
		and game.arena.open_world.is_secured(3) and original_shutter==game.arena.tutorial_door,
		"the tutorial map return preserves health, magazines and campaign progress, without replacing its gate")
	game._input(map_key)
	expect(game.atlas.visible and game.atlas._keyboard_selection<0,
		"the ordinary Atlas still opens without a selected waypoint elsewhere")
	var unpin := InputEventKey.new()
	unpin.physical_keycode = KEY_BACKSPACE
	unpin.pressed = true
	game._input(unpin)
	expect(not game.atlas.navigation_pin.is_finite() and Save.read(FILE).get("atlas_pin",null)=={},
		"clearing a pin persists immediately and cannot reappear after another update")
	game._set_atlas_open(false)
	game.player.health=73.0
	game._tick_autosave(game.AUTOSAVE_INTERVAL+.01)
	expect(Save.read(FILE).health==73.0,"elapsed active time autosaves without pausing or pressing a button")
	game.commander_rewards[&"motorcycle"]=true
	game._save_rewards()
	var settings := ConfigFile.new()
	settings.set_value("audio","master",47)
	expect(settings.save(SETTINGS)==OK,"preserved settings fixture exists")
	# Exercise the production scene swap and a stale recovery copy, rather
	# than deleting an actual user save or just changing the menu label.
	current_scene=game
	game._pause(false)
	game.main_menu_button.pressed.emit()
	expect(FileAccess.file_exists(FILE+".previous") and FileAccess.file_exists(REWARD),"clear fixture has reward and recovery files")
	game.clear_save_button.pressed.emit()
	game.clear_card.get_node("ConfirmClearProgress").pressed.emit()
	for i in 4:
		await process_frame
	var fresh := current_scene
	expect(is_instance_valid(fresh) and fresh!=game,"confirmed clear builds a fresh scene")
	expect(not FileAccess.file_exists(FILE) and not FileAccess.file_exists(FILE+".previous") and not FileAccess.file_exists(REWARD),
		"confirmed clear removes the primary, backup and commander rewards")
	expect(FileAccess.file_exists(SETTINGS),"clear preserves preferences")
	if is_instance_valid(fresh) and fresh!=game:
		expect(fresh.play_button.text=="NEW GAME" and fresh.commander_rewards.is_empty()
			and fresh.waypoint_towers.unlocked_ids().is_empty(),"fresh scene has no prior rewards or waypoint state")
		current_scene=null
		fresh.free()
	clean()
	if failures==0:
		print("CRACKSHOT CAMPAIGN SAVE PASS: title, autosave, Continue, isolated clear, waypoint persistence and no refill")
	quit(0 if failures==0 else 1)
