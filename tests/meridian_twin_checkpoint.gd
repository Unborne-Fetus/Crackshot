extends SceneTree
const GAME := preload("res://main.tscn")
const SAVE := preload("res://scripts/campaign_save.gd")
const TWIN := preload("res://scripts/meridian_twin_keels.gd")
var failures := 0

func _initialize() -> void:
	call_deferred("_run")

func _check(ok: bool, context: String) -> void:
	if not ok:
		failures+=1
		printerr("TWIN KEELS CHECKPOINT FAIL: ",context)

func _fixture(file: String) -> Node:
	var game := GAME.instantiate()
	game.campaign_save_path=file
	game.reward_save_path=file+".rewards"
	game.audio_settings_path=file+".audio"
	root.add_child(game)
	return game

func _grounded_destination(game: Node, target: Vector3) -> bool:
	var ray := PhysicsRayQueryParameters3D.create(target+Vector3.UP*.19,target-Vector3.UP*.24,1,[game.player.get_rid()])
	var hit: Dictionary = game.player.get_world_3d().direct_space_state.intersect_ray(ray)
	return not hit.is_empty() and game.arena.open_world.base._new_hub.is_ancestor_of(hit.collider) and hit.normal.y>.75

func _run() -> void:
	var file := "user://twin-keel-continue-%s.cfg" % Time.get_ticks_usec()
	var game := _fixture(file)
	var base: Node3D = game.arena.open_world.base
	var old_spot := base.to_global(Vector3(108.,37.075,0.))
	var old_body := {"position":old_spot,"health":77.0,"weapon":2,"ammo":[7,8,3,2],
		"fort_layout_epoch":game.arena.open_world.FORT_LAYOUT_EPOCH,"meridian_ramp_epoch":1}
	_check(SAVE.write(file,old_body),"isolated pre-v334 oval fixture could save")
	game.free()
	game = _fixture(file)
	for _i in 5:
		await physics_frame
	game.play_button.pressed.emit()
	base=game.arena.open_world.base
	var hub: Node3D=base._new_hub
	var expected := Vector3(TWIN.ROAD_OUTER-2.0,TWIN.TRACK_Y+.055,0)
	var landing: Vector3 = game.player.global_position
	var local := hub.to_local(landing)
	_check(Vector2(local.x,local.z).distance_to(Vector2(expected.x,expected.z))<.03 and absf(local.y-(expected.y+.06))<.10,
		"Continue remaps the exact old oval end onto the new physical ring")
	_check(game.player.health==77.0 and game.arsenal.magazines[2]==3,"real resume preserves health and saved weapon ammunition")
	game._apply_capture_state(1.0,true)
	for _i in 12:
		await physics_frame
	_check(game.player.is_on_floor() and absf(hub.to_local(game.player.global_position).y-TWIN.TRACK_Y)<.24,
		"the relocated actor stands on real solid asphalt")
	for pair: Array in [
		# Top straight is inside the old broad room rescue footprint.
		[Vector3(0,37.055,-60),Vector3(0,TWIN.TRACK_Y+.055,-60)],
		# First circular ring (v334) extends beyond the old oval's turn.
		[Vector3(60,37.055,0),Vector3(60,TWIN.TRACK_Y+.055,0)],
		# Old upper lift/pit has no matching moving-car landing in a cold boot.
		[Vector3(13,37.055,-21.95),Vector3(-76,TWIN.TRACK_Y+.055,0)]
	]:
		var previous: Vector3 = pair[0]
		var wanted: Vector3=pair[1]
		game._campaign=old_body.duplicate()
		game._campaign.position=base.to_global(previous)
		var mapped: Vector3=game._campaign_landing()
		_check(hub.to_local(mapped).distance_to(wanted)<.045 and _grounded_destination(game,mapped),
			"the previous supported track/upper pit maps onto safe live collision: "+str(previous))
	for spot: Vector3 in [
		# Unsupported by both prior road shapes, or feet above/below the road band.
		base.to_global(Vector3(108,37.075,65)),
		base.to_global(Vector3(108,38.055,0)),
		base.to_global(Vector3(108,36.50,0)),
		hub.to_global(Vector3(0,11.055,0)),
		hub.to_global(hub.dry_ramp_foot().lerp(TWIN.ARRIVAL_THRESHOLD,.39)+Vector3.UP*.055)
	]:
		_check(not game._recover_legacy_meridian_oval(spot).is_finite(),
			"legacy track migrator does not consume open space, bridge or road: "+str(spot))
	for legal: Vector3 in [
		hub.to_global(Vector3(50,25.055,28)),
		hub.to_global(Vector3(0,11.055,0)),
		hub.to_global(hub.dry_ramp_foot().lerp(TWIN.ARRIVAL_THRESHOLD,.39)+Vector3.UP*.055)
	]:
		game._campaign=old_body.duplicate()
		game._campaign.position=legal
		game._campaign.meridian_ramp_epoch=base.CHECKPOINT_EPOCH
		game._campaign.meridian_rooms_epoch=game.ARENA.MERIDIAN_ROOMS_EPOCH
		_check(_grounded_destination(game,legal) and game._campaign_landing().distance_to(legal)<.02,
			"supported current-epoch checkpoint is never remapped")
	# A stamped checkpoint cannot activate the old track path, regardless
	# of whether its numbers happen to match the historical road.
	game._campaign.position=old_spot
	for epoch: int in [3,game.ARENA.MERIDIAN_ROOMS_EPOCH,game.ARENA.MERIDIAN_ROOMS_EPOCH+1]:
		game._campaign.meridian_rooms_epoch=epoch
		_check(game._campaign_landing().distance_to(old_spot)<.02,
			"historic cutover and future room epochs cannot repeat legacy track projection: "+str(epoch))
	game.free()
	SAVE.clear([file,file+".rewards",file+".audio"])
	if failures==0:
		print("CRACKSHOT TWIN KEELS CHECKPOINT PASS: old oval and upper pit continue grounded, live track/bridge/ramp unchanged")
	quit(int(failures>0))
