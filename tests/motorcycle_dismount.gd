extends SceneTree
## Isolated avatar state transition, with no level simulation or input replay.
const Rider := preload("res://scripts/player.gd")
var failures := 0

func _initialize() -> void:
	_run.call_deferred()

func _check(ok:bool, label:String) -> void:
	if not ok:
		failures+=1
		printerr("CRACKSHOT MOTORCYCLE DISMOUNT FAIL: ",label)

func _run() -> void:
	var avatar:=Rider.new()
	root.add_child(avatar)
	avatar.set_physics_process(false)
	avatar.set_process(false)
	avatar.set_traversal_mode(&"motorcycle")
	for layer_present:bool in [false,true]:
		avatar.set_collision_mask_value(Rider.MOTORCYCLE_ENEMY_LAYER,layer_present)
		var original_mask:=avatar.collision_mask
		for sample:Vector3 in [Vector3.ZERO,Vector3(4.0,0,-2.0),Vector3(-2.0,1.0,3.0)]:
			avatar._set_motorcycle_active(true)
			avatar.velocity=sample
			_check(avatar.use_traversal() and not avatar.motorcycle_active,
				"requested avatar transition completes")
			_check(avatar.velocity.is_equal_approx(sample*.5),
				"requested transition retains exactly half of the world vector: "+str(sample))
			_check(avatar.collision_mask==original_mask,"original avatar mask restored")
		avatar._set_motorcycle_active(true)
		avatar.velocity=Vector3(4,0,2)
		avatar.set_traversal_mode(&"")
		_check(not avatar.motorcycle_active and avatar.velocity==Vector3.ZERO,
			"forced mode change still resets velocity")
		_check(avatar.collision_mask==original_mask,"forced transition restores original mask")
		avatar.set_traversal_mode(&"motorcycle")
	avatar.queue_free()
	await process_frame
	if failures==0:
		print("CRACKSHOT MOTORCYCLE DISMOUNT PASS: half world vector, stationary transition, forced reset and mask restoration")
	quit(int(failures>0))
