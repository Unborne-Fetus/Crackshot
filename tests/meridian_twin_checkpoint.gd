extends SceneTree
const GAME := preload("res://main.tscn")
const SAVE := preload("res://scripts/campaign_save.gd")

func _initialize() -> void:
	call_deferred("_run")

func _fixture(file: String) -> Node:
	var game := GAME.instantiate()
	game.campaign_save_path = file
	game.reward_save_path = file+".rewards"
	game.audio_settings_path = file+".audio"
	root.add_child(game)
	return game

func _run() -> void:
	var file := "user://twin-keel-continue-%s.cfg" % Time.get_ticks_usec()
	var game := _fixture(file)
	var base: Node3D = game.arena.open_world.base
	var old_spot := base.to_global(Vector3(108.0,37.075,0))
	var old_body := {"position":old_spot,"health":77.0,"weapon":2,"ammo":[7,8,3,2],
		"fort_layout_epoch":game.arena.open_world.FORT_LAYOUT_EPOCH,"meridian_ramp_epoch":base.CHECKPOINT_EPOCH}
	if not SAVE.write(file,old_body):
		printerr("TWIN KEELS CHECKPOINT FAIL: legacy fixture could not save")
		quit(1)
		return
	game.free()
	game = _fixture(file)
	for _i in 5:
		await physics_frame
	game.play_button.pressed.emit()
	base = game.arena.open_world.base
	var landing: Vector3 = game.player.global_position
	var local := base.to_local(landing)
	var on_ring := Vector2(local.x,local.z).distance_to(Vector2(64,0))<.025 and absf(local.y-37.12)<.11
	var preserved: bool = game.player.health==77.0 and game.arsenal.magazines[2]==3
	game._apply_capture_state(1.0,true)
	for _i in 12:
		await physics_frame
	var grounded: bool = game.player.is_on_floor() and absf(base.to_local(game.player.global_position).y-37.0)<.25
	game.free()
	SAVE.clear([file,file+".rewards",file+".audio"])
	if not on_ring or not preserved or not grounded:
		printerr("TWIN KEELS CHECKPOINT FAIL: remapped=%s health/ammo=%s grounded=%s at=%s expected=%s" % [on_ring,preserved,grounded,landing,old_spot])
		quit(1)
		return
	print("CRACKSHOT TWIN KEELS CHECKPOINT PASS: old oval save continues grounded on round track")
	quit()
