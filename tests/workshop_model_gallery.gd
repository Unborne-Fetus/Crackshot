extends SceneTree

const Game = preload("res://main.tscn")
const Room = preload("res://scripts/workshop_model_room.gd")
const Save = preload("res://scripts/campaign_save.gd")
const State := "user://qa_workshop_gallery.cfg"

func _initialize() -> void:
	call_deferred("_run")

func _run() -> void:
	assert(Save.clear([State,State+".rewards"]))
	var game := Game.instantiate()
	game.campaign_save_path = State
	game.reward_save_path = State+".rewards"
	root.add_child(game)
	await process_frame
	var origin: Vector3 = game.player.global_position
	var enemies := get_nodes_in_group(&"arena_enemy").size()
	var wildlife := get_nodes_in_group(&"basin_fauna").size()
	game._workshop_models_button.pressed.emit()
	var room: Room = game._surface_workshop
	assert(room != null and room.workshop_context()=="Surface Workshop / Models")
	assert(game.playing and not game.menu.visible)
	assert(not game.arsenal.active and not game.arena.is_physics_processing())
	assert(room.contains_position(game.player.global_position))
	for _frame in 5:
		await physics_frame
	var feet: Vector3 = game.player.global_position
	var space := room.get_world_3d().direct_space_state
	var deck_hit := space.intersect_ray(PhysicsRayQueryParameters3D.create(feet+Vector3.UP,feet-Vector3.UP,1,[game.player.get_rid()]))
	assert(not deck_hit.is_empty() and absf(deck_hit.position.y-Room.ROOM_ORIGIN.y)<.02)
	var wall_hit := space.intersect_ray(PhysicsRayQueryParameters3D.create(feet+Vector3.UP,feet+Vector3.UP+Vector3.RIGHT*12,1,[game.player.get_rid()]))
	assert(not wall_hit.is_empty() and absf(wall_hit.position.x-Room.HALF_WIDTH)<.05)
	# Use the real player controller to navigate from the spawn to the first case.
	assert(game.capture_confirmed and game.player.active)
	game.player.rotation.y = 0.0
	Input.action_press(&"move_forward")
	for _frame in 20:
		await physics_frame
	Input.action_release(&"move_forward")
	Input.action_press(&"move_left")
	for _frame in 40:
		await physics_frame
	Input.action_release(&"move_left")
	assert(game.player.global_position.distance_to(feet)>3.0,str(game.player.global_position))
	assert(room.contains_position(game.player.global_position))
	room.update_case(game.player.global_position)
	assert(room._active_case==0,str(room.to_local(game.player.global_position)))
	var first_model: int = room._active_id
	_key(KEY_R,true)
	await process_frame
	await process_frame
	assert(room._active_id!=first_model,"R should advance the current inspection case")
	_key(KEY_R,false)
	_key(KEY_I,true)
	await process_frame
	await process_frame
	assert(room._active_id==first_model,"I should return to the previous model")
	_key(KEY_I,false)

	var distinct := {}
	var families := {}
	for family in Room.STANDS.size():
		var stand: Vector3 = Room.STANDS[family]
		var witness := room.to_global(stand+Vector3(0,.1,2.1))
		room.update_case(witness)
		for _model in room._indices[family].size():
			var entry: Dictionary = room._factory.catalog[room._active_id]
			assert(not distinct.has(entry.id),entry.id)
			distinct[entry.id] = true
			families[entry.group] = true
			var payload: Node3D = room._display
			assert(payload != null and room.active_title()==entry.title)
			for i in room._mounts.size():
				assert(room._mounts[i].get_child_count()==(1 if i==family else 0))
			var bounds: AABB = room._factory._bounds(payload,Transform3D.IDENTITY)
			assert(bounds.has_volume() and bounds.get_center().is_finite(),entry.id)
			if entry.id=="sugilite_cruiser":
				var bike: Node3D = payload.get_child(0).get_child(0)
				assert(bike.parked_display and bike.visible)
				assert(bike.find_children("*GripContact*","Node3D",true,false).all(func(node): return node.get_child_count()==0))
				assert(bike.find_children("*Rider*","MeshInstance3D",true,false).all(func(node): return node.name==&"RiderSaddle"))
				assert(bike.find_children("*","SubViewport",true,false).is_empty())
			assert(get_nodes_in_group(&"arena_enemy").size()==enemies)
			assert(get_nodes_in_group(&"basin_fauna").size()==wildlife)
			assert(not FileAccess.file_exists(State))
			room.update_case(witness,1)
		var original: int = room._active_id
		room.update_case(witness,-1)
		assert(room._active_id!=original)
		room.update_case(witness,1)
		assert(room._active_id==original)
	assert(distinct.size()==46 and families.size()==5)
	room.update_case(room.entry_position())
	assert(room._display==null)
	assert(not game._save_campaign(false) and not FileAccess.file_exists(State))
	_key(KEY_ESCAPE,true)
	await process_frame
	_key(KEY_ESCAPE,false)
	assert(not is_instance_valid(room) and game.menu_card.visible)
	assert(not game.playing and not game.started and not FileAccess.file_exists(State))
	assert(game.player.global_position.is_equal_approx(origin))
	game._workshop_button.pressed.emit()
	await process_frame
	assert(game.playing and game._surface_workshop.contains_position(game.player.global_position))
	game._pause(false)
	assert(game.player.global_position.is_equal_approx(origin))
	assert(not FileAccess.file_exists(State))
	print("CRACKSHOT WORKSHOP GALLERY PASS: ",distinct.size()," models, ",families.size()," physical cases, one active preview, walkable with collisions, no campaign writes")
	game.free()
	quit(0)

func _key(code: Key, pressed: bool) -> void:
	var event := InputEventKey.new()
	event.physical_keycode = code
	event.pressed = pressed
	Input.parse_input_event(event)
	Input.flush_buffered_events()
