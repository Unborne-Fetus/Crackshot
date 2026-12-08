extends SceneTree
const Game := preload("res://main.tscn")
const World := preload("res://scripts/open_world.gd")
const Save := preload("res://scripts/campaign_save.gd")
const CLOSE := 65.0
var failures := 0

func _initialize() -> void:
	call_deferred("_run")

func _run() -> void:
	var file := "user://fort-visibility-"+str(Time.get_ticks_usec())+".cfg"
	var locator := World.new()
	root.add_child(locator)
	var point := locator.site_map(0)+Vector2(0,-93)
	var checkpoint := locator._world(point,locator._rendered_height(point)+.08)
	locator.free()
	_check(Save.write(file,{"position":checkpoint,"health":81.0}),"isolated checkpoint created")
	var game := Game.instantiate()
	game.campaign_save_path=file
	game.reward_save_path=file+".rewards"
	game.audio_settings_path=file+".audio"
	root.add_child(game)
	var enter_campaign: Button = game._title_screen.buttons["PlayCampaign"]
	var waiting: bool=enter_campaign.disabled
	for i in 50: await physics_frame
	_check(waiting and game.play_button.text=="CONTINUE" and not enter_campaign.disabled and not game.playing,
		"normal title is interactive only after the spawn view is ready")
	var world: Node=game.arena.open_world
	var before: Dictionary=_visible_close(world,checkpoint)
	var nearest:=INF
	for unit: CharacterBody3D in before.values():
		nearest=minf(nearest,unit.global_position.distance_to(checkpoint))
		_check(not unit.active,"staged guard cannot attack behind title")
	enter_campaign.pressed.emit()
	_check(game.player.global_position.distance_to(checkpoint)<.09 and game.player.health==81.0,
		"actual Continue restores the unchanged checkpoint")
	game._apply_capture_state(1.0,true)
	var newcomers := {}
	for i in 45:
		await physics_frame
		var visible: Dictionary=_visible_close(world,checkpoint)
		for id: String in visible:
			if not before.has(id):
				newcomers[id]=true
	print("FORTRESS CHECKPOINT VISIBILITY near staged=",before.size()," nearest distance m=",nearest,
		" post-reveal nearby appearances=",newcomers.size())
	_check(nearest>World.FORT_SPAWN_CLEARANCE and nearest<46.0,
		"authored nearby hazard is staged, not hidden, removed, or moved")
	_check(newcomers.is_empty(),"no cold-garrison pop-in after previously covered Continue view is exposed")
	game.free()
	Save.clear([file,file+".rewards",file+".audio"])
	if failures==0: print("CRACKSHOT FORTRESS CHECKPOINT VISIBILITY PASS")
	quit(mini(1,failures))

func _visible_close(world: Node,at:Vector3)->Dictionary:
	var result: Dictionary={}
	var eye:=at+Vector3.UP*1.62
	for key: String in world._fort_live:
		var actor: CharacterBody3D=world._fort_live[key]
		if not is_instance_valid(actor) or not actor.visible or actor.global_position.distance_to(at)>CLOSE:
			continue
		if world.get_world_3d().direct_space_state.intersect_ray(PhysicsRayQueryParameters3D.create(eye,actor.aim_point(),1)).is_empty():
			result[key]=actor
	return result

func _check(ok:bool,what:String)->void:
	if not ok:
		failures+=1
		printerr("FORTRESS CHECKPOINT VISIBILITY FAIL: ",what)
