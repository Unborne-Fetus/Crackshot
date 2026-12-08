extends SceneTree
const Game := preload("res://main.tscn")
const World := preload("res://scripts/open_world.gd")
const Save := preload("res://scripts/campaign_save.gd")
var failures := 0

func _initialize() -> void:
	call_deferred("_run")

func _run() -> void:
	var file := "user://ghostlight-epoch-"+str(Time.get_ticks_usec())+".cfg"
	var defeated_id := "%d:0"%(World.COMMANDER_ID+World.GHOSTLIGHT_SITE)
	var former := Vector3(34.0,70.0,World.NORTH-World.GHOSTLIGHT_PREVIOUS_WINDOWS_CENTER.y)
	_check(Save.write(file,{"position":former,"health":61.0,"ammo":[4,7,2,4],
		"defeated":{defeated_id:true},"waypoints":[&"basin_relay_16"],"fort_layout_epoch":World.FORT_LAYOUT_EPOCH}),
		"write a modern checkpoint from the former relocated fortress")
	var game := Game.instantiate()
	game._world_layout_override=1
	game.campaign_save_path=file
	game.reward_save_path=file+".rewards"
	game.audio_settings_path=file+".audio"
	root.add_child(game)
	var world: Node=game.arena.open_world
	_check(world.windows_expansion_enabled() and world.map_area_sq_miles()==160,
		"test builds the actual expanded Windows layout even on a non-Windows runner")
	for i in 40:
		if not game.play_button.disabled:
			break
		await process_frame
	var landing:Vector3=world.relocate_previous_ghostlight_checkpoint(former)
	_check(game.play_button.text=="CONTINUE" and game._campaign_landing().distance_to(landing)<.02,
		"title resumes from the migrated fortress entrance")
	game.play_button.pressed.emit()
	_check(game.player.global_position.distance_to(landing)<.10,"Continue uses the real safe approach")
	_check(game.player.health==61.0 and game.arsenal.magazines[0]==4 and world._defeated.get(defeated_id,false)
		and game.waypoint_towers.unlocked_ids().has(&"basin_relay_16"),"health, ammo, defeat, and relay data survive")
	game._apply_capture_state(1.0,true)
	for i in 16:
		await physics_frame
	_check(game.player.is_on_floor(),"normal player collision holds at the migration site")
	_check(game._save_campaign(false),"normal checkpoint save writes current epoch")
	var record := Save.read(file)
	_check(int(record.get("ghostlight_layout_epoch",0))==World.GHOSTLIGHT_LAYOUT_EPOCH,
		"subsequent saves never migrate twice")
	var saved_position: Vector3=record.position
	_check(game._campaign_landing().distance_to(saved_position)<.02,"current checkpoint position is not moved again")
	print("GHOSTLIGHT MODERN CONTINUE old map=",world._map(former)," recovered map=",world._map(landing),
		" grounded=",game.player.is_on_floor()," save epoch=",record.get("ghostlight_layout_epoch",0))
	game.free()
	Save.clear([file,file+".rewards",file+".audio"])
	if failures==0: print("CRACKSHOT GHOSTLIGHT WINDOWS CONTINUE PASS")
	quit(mini(1,failures))

func _check(ok:bool,what:String)->void:
	if not ok:
		failures+=1
		printerr("GHOSTLIGHT WINDOWS CONTINUE FAIL: ",what)
