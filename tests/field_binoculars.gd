extends SceneTree
const Game := preload("res://main.tscn")
const Optics := preload("res://scripts/field_binoculars.gd")
var bad := 0

func _initialize() -> void:
	call_deferred("_run")

func check(ok: bool,note: String) -> void:
	if not ok:
		bad+=1
		printerr("BINOCULARS FAIL: "+note)

func key(game:Node,code:Key) -> void:
	var e:=InputEventKey.new()
	e.physical_keycode=code
	e.pressed=true
	game._input(e)

func _run() -> void:
	var game:=Game.instantiate()
	game.campaign_save_path="user://optics_campaign.cfg"
	game.reward_save_path="user://optics_rewards.cfg"
	root.add_child(game)
	for i in 3:
		await process_frame
	game._start(false)
	for i in 18:
		await process_frame
	check(game._can_use_binoculars(),"field equipment is available without unlock")
	var old_rifle: int=game.rifle_zoom_index
	var old_slot: int=game.arsenal.slot
	key(game,KEY_H)
	check(game._binoculars_active and game.arsenal.observing and not game.arsenal._view.visible
		and game.arsenal.input_suspended and not game.aimed,"H raises optics and hides all held weapon art")
	var start: float=game.player.aim_fov
	check(is_equal_approx(start,Optics.fov(game.player.base_fov,0)),"first mode uses 3x field of view")
	key(game,KEY_Z)
	check(game.player.aim_fov<start and game.rifle_zoom_index==old_rifle,"Z cycles independent optics, not the rifle")
	game.arsenal.select_weapon((old_slot+1)%4)
	game._tick_binoculars()
	check(not game._binoculars_active and not game.arsenal.observing and game.player.aim_fov==0.0,"swapping stows")
	key(game,KEY_H)
	game.player._set_motorcycle_active(true)
	game._tick_binoculars()
	check(not game._binoculars_active,"mounting stows")
	key(game,KEY_H)
	check(not game._binoculars_active,"cannot raise during vehicle travel")
	game.player._set_motorcycle_active(false)
	key(game,KEY_H)
	check(game._binoculars_active,"raising after dismount still works")
	game._pause(false)
	check(not game._binoculars_active and game.player.aim_fov==0.0 and not game.arsenal.observing,"pause clears the optic and its zoom")
	if bad==0:
		print("CRACKSHOT BINOCULARS PASS: independent 3/6/9x observation with clean equipment, ride, and menu transitions")
	quit(int(bad>0))
