extends SceneTree

const Game := preload("res://main.tscn")
var failures := 0

func _initialize() -> void:
	call_deferred(&"_run")

func _check(ok: bool, label: String) -> void:
	if not ok:
		failures += 1
		printerr("MERIDIAN LIFT GUARD RETURN FAIL: ", label)

func _trace(hub: Node3D, player: CharacterBody3D, from: Vector3, to: Vector3) -> Dictionary:
	var ray := PhysicsRayQueryParameters3D.create(hub.to_global(from), hub.to_global(to), 1, [player.get_rid()])
	return hub.get_world_3d().direct_space_state.intersect_ray(ray)

func _run() -> void:
	var game := Game.instantiate()
	var token := "user://qa_lift_guard_returns_%s" % Time.get_ticks_usec()
	game.campaign_save_path = token + ".cfg"
	game.reward_save_path = token + ".rewards"
	game.graphics_settings_path = token + ".graphics"
	root.add_child(game)
	for i in 18:
		await process_frame
	game.play_button.pressed.emit()
	game._apply_capture_state(1.0, true)
	for i in 5:
		await physics_frame
	var base: Node3D = game.arena.open_world.base
	var hub: Node3D = base._new_hub
	var player: CharacterBody3D = game.player
	var shaft := hub.get_node("PortGlassLift")
	for y: float in [hub.DECK_Y, hub.TRACK_Y]:
		for side: float in [-1.0, 1.0]:
			for z: float in [4.16, 4.70, 5.23]:
				for height: float in [.18, .83, 1.65, 2.42]:
					var from := Vector3(-83.8, y+height, z*side)
					var to := from + Vector3.LEFT*1.46
					var hit := _trace(hub, player, from, to)
					var collider: Node = hit.get("collider")
					_check(collider!=null and shaft.is_ancestor_of(collider),
						"fixed frame blocks approach next to gate at %s, got %s" % [from, collider])
	# The player's own swept body must also stop, not merely a point ray.
	# A test-only move leaves the real actor at the validated safe spawn.
	var saved_pose := player.global_transform
	for y: float in [hub.DECK_Y, hub.TRACK_Y]:
		for z: float in [-4.65, 4.65]:
			player.global_position = hub.to_global(Vector3(-83.50, y+.11, z))
			var sweep := player.move_and_collide(hub.global_basis*Vector3.LEFT*2.0, true)
			var part: Node = sweep.get_collider() if sweep!=null else null
			_check(part!=null and String(part.name).begins_with("LiftGateSideReturnBody"),
				"actual player capsule cannot cross fixed return at %s / %s, got %s" % [y,z,part])
	player.global_transform = saved_pose
	for z: float in [-2.8, 0., 2.8]:
		var lower := Vector3(-83.8, hub.DECK_Y+1.5, z)
		var upper := Vector3(-83.8, hub.TRACK_Y+1.5, z)
		_check(_trace(hub,player,lower,lower+Vector3.LEFT*4.0).is_empty(), "docked car still has clear lower entry at %s" % z)
		_check(_trace(hub,player,upper,upper+Vector3.LEFT*4.0).get("collider") == shaft.get_node("UpperLiftGateBody"), "undocked upper gate stays solid at %s" % z)
	# The closed gate used to stop only a grounded player. Try an actual
	# airborne player capsule above both landing gates, not just rays
	# through the original aperture.
	var cabin := shaft.get_node("LiftCar") as AnimatableBody3D
	var moving_front := -INF
	for child in cabin.get_children():
		if child is CollisionShape3D and child.shape is BoxShape3D:
			moving_front = maxf(moving_front,cabin.position.x+child.position.x+child.shape.size.x*.5)
	for upper: bool in [true, false]:
		if not upper:
			hub.call_deferred(&"call_lift",true)
			await physics_frame
			for i in 255:
				if not hub.in_transit():
					break
				await physics_frame
			_check(not hub.in_transit() and absf(cabin.position.y-hub.TRACK_Y)<.25,
				"new transoms do not obstruct the real cabin's trip")
		var floor_y: float = hub.TRACK_Y if upper else hub.DECK_Y
		var name_prefix := "Upper" if upper else "Lower"
		var transom := shaft.get_node(name_prefix+"LiftFrontTransom") as MeshInstance3D
		var body := shaft.get_node(name_prefix+"LiftFrontTransomBody") as StaticBody3D
		var box := body.get_child(0) as CollisionShape3D
		_check(transom.position.is_equal_approx(body.position) and
			transom.mesh.size.is_equal_approx(box.shape.size),
			"airborne barrier matches the physical glazing")
		_check(transom.position.x-transom.mesh.size.x*.5>moving_front+.06,
			"glazing stays outboard of every cabin solid")
		for z: float in [-3.2,0.0,3.2]:
			for y: float in [2.60,3.25,4.70]:
				player.global_position = hub.to_global(Vector3(-83.7,floor_y+y,z))
				var stop := player.move_and_collide(hub.global_basis*Vector3.LEFT*3.0,true)
				var collider: Node = stop.get_collider() if stop!=null else null
				_check(collider==body,"airborne approach at %s / %s / %s must hit the fitted transom" % [name_prefix,y,z])
		player.global_transform = saved_pose
	for z: float in [-2.8, 0., 2.8]:
		var upper := Vector3(-83.8, hub.TRACK_Y+1.5, z)
		_check(_trace(hub,player,upper,upper+Vector3.LEFT*4.0).is_empty(), "open upper landing stays walkable at %s" % z)
	game.queue_free()
	await process_frame
	if failures==0:
		print("CRACKSHOT MERIDIAN LIFT GUARD RETURNS PASS: 48 side contacts, 22 capsule sweeps, both open mouths and safe cabin travel")
	quit(int(failures>0))
