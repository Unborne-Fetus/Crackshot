extends SceneTree

const GAME := preload("res://main.tscn")
var failures := 0

func _initialize() -> void:
	call_deferred("_run")

func _check(value: bool, message: String) -> void:
	if not value:
		failures+=1
		printerr("CRACKSHOT FIRST WAKE FAIL: ",message)

func _run() -> void:
	var game := GAME.instantiate()
	var suffix := str(Time.get_ticks_usec())
	var path := "user://first-wake-"+suffix+".cfg"
	game.campaign_save_path=path
	game.reward_save_path="user://first-wake-rewards-"+suffix+".cfg"
	root.add_child(game)
	current_scene=game
	await process_frame
	game._title_screen.buttons["PlayCampaign"].pressed.emit()
	_check(is_instance_valid(game._vr_intro) and game.playing and not game.hud.visible,"actual new title action starts isolated virtual practice")
	if not is_instance_valid(game._vr_intro):
		quit(1)
		return
	_check(not FileAccess.file_exists(path) and not game._save_campaign(false),"no virtual pose or progress is saved")
	game._pause(false)
	_check(not game.playing and game.subhead.text.contains("VIRTUAL PRACTICE") and not game.save_button.visible,"pause preserves the mandatory course and offers no save")
	game._return_to_title()
	_check(game._title_screen.is_visible_in_tree() and not is_instance_valid(game._vr_intro) and not FileAccess.file_exists(path),"cancel exits to New Game without a dangling save")
	game._title_screen.buttons["PlayCampaign"].pressed.emit()
	await physics_frame
	var room: Node3D = game._vr_intro
	_check(room.checkpoint==0 and not room.update_progress(room.to_global(Vector3(0,.04,-15)),false,false),"running straight to exit cannot bypass practice")
	game._pause(false)
	game.play_button.pressed.emit()
	_check(game._vr_intro==room and game.playing,"Resume reuses the same practice room")
	Input.action_press(&"move_forward")
	for i in 150:
		await physics_frame
		if game.player.global_position.z < -3.7:
			break
	_check(room.checkpoint==1 and not game.arsenal.active,"real movement crosses the first gate with combat disabled")
	Input.action_press(&"jump")
	for i in 160:
		await physics_frame
		if not is_instance_valid(game._vr_intro) or game._vr_departure:
			break
	Input.action_release(&"jump")
	Input.action_release(&"move_forward")
	var pod: Node3D = game._crew_quarters()
	_check(not is_instance_valid(game._vr_intro) and game._vr_departure and game._bunk_entry_phase==4 and pod.pod_contains_feet(game.player.global_position) and not FileAccess.file_exists(path),"real jump and exit lead to the original physical pod departure before saving")
	var initial_feet: Vector3=game.player.global_position
	for i in 180:
		await physics_frame
		if not game._vr_departure:
			break
	_check(not game._vr_departure and not pod.pod_contains_feet(game.player.global_position) and not game.player._finisher_locked,"scripted animated walk leaves the pod and unlocks player")
	_check(game.player.global_position.distance_to(initial_feet)>.8 and FileAccess.file_exists(path) and game._campaign.position.distance_to(game.player.global_position)<.25,"first durable checkpoint is outside the pod after walking")
	game._pause(false)
	game._return_to_title()
	_check(game._title_screen.buttons["PlayCampaign"].text.begins_with("CONTINUE"),"completed run returns to Continue")
	game._title_screen.buttons["PlayCampaign"].pressed.emit()
	_check(not is_instance_valid(game._vr_intro) and not game._vr_departure and game.playing,"existing saved game does not repeat onboarding")
	game.queue_free()
	await process_frame
	for ending: String in ["",".pending",".previous"]:
		DirAccess.remove_absolute(ProjectSettings.globalize_path(path+ending))
	if failures==0:
		print("CRACKSHOT FIRST WAKE PASS: mandatory training, pause/cancel, physical pod exit, durable checkpoint, no replay")
	quit(int(failures>0))
