extends SceneTree

const Game = preload("res://main.tscn")
const Room = preload("res://scripts/workshop_model_room.gd")
const Save = preload("res://scripts/campaign_save.gd")
const Fauna = preload("res://scripts/basin_fauna_actor.gd")
const FaunaSpecies = preload("res://scripts/basin_fauna_species.gd")
const DISPLAY_TOTAL := 63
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
	assert(room._active_id==0,str(room.to_local(game.player.global_position)))
	assert(room._positions.size()==DISPLAY_TOTAL and room._mounts.size()==DISPLAY_TOTAL)
	var labels := room.get_children().filter(func(node): return node is Label3D)
	assert(labels.all(func(node): return not node.double_sided and not node.no_depth_test),"signs must never render mirror text through their backs")
	var header := labels.filter(func(node): return node.text=="SURFACE WORKSHOP / MODELS")
	assert(header.size()==1 and header[0].basis.z.is_equal_approx(Vector3.BACK),"the gallery header faces the arrival aisle only")
	for id in DISPLAY_TOTAL:
		var stand: Vector3 = room._positions[id]
		var display_name: String = String(room._factory.catalog[id].title).to_upper()
		var faces := labels.filter(func(node): return node.text==display_name and node.position.distance_to(stand+Vector3(0,2.9,0))<.2)
		assert(faces.size()==2 and faces[0].basis.z.dot(faces[1].basis.z)<-.99,"both walking directions get a correctly oriented plinth name")

	var batches := room.get_children().filter(func(node): return node is MultiMeshInstance3D)
	assert(batches.size()==7 and room.get_node("InspectionPlinths").multimesh.instance_count==DISPLAY_TOTAL)
	var real_plinth := room.get_node("InspectionPlinth0Body") as StaticBody3D
	assert(real_plinth!=null and real_plinth.get_child(0) is CollisionShape3D)

	assert(not game.navigation_hint.text.contains("NEXT"))
	_key(KEY_R,true)
	await process_frame
	_key(KEY_R,false)
	_key(KEY_I,true)
	await process_frame
	_key(KEY_I,false)
	assert(room._active_id==0,"keyboard does not page or swap fixed specimens")

	var distinct := {}
	var families := {}
	var max_loaded := 0
	var taxa := {}
	for id in room._positions.size():
		var stand: Vector3 = room._positions[id]
		var witness := room.to_global(stand+Vector3(0,.1,2.1))
		var resident_before := room._payloads.keys()
		room.update_case(witness)
		assert(room._active_id==id,str([id,room._active_id,stand]))
		var added := room._payloads.keys().filter(func(key): return key not in resident_before)
		assert(added.size()<=1)
		var entry: Dictionary = room._factory.catalog[id]
		var payload: Node3D = room._payloads[id]
		assert(not distinct.has(entry.id),entry.id)
		distinct[entry.id] = true
		families[entry.group] = true
		assert(payload != null and payload.get_parent()==room._mounts[id] and room.active_title()==entry.title)
		var bounds: AABB = room._factory._bounds(payload,Transform3D.IDENTITY)
		assert(bounds.has_volume() and bounds.get_center().is_finite(),entry.id)
		if entry.id=="sugilite_cruiser":
			var bike: Node3D = payload.get_child(0).get_child(0)
			assert(bike.parked_display and bike.visible)
			assert(bike.find_children("*GripContact*","Node3D",true,false).all(func(node): return node.get_child_count()==0))
			assert(bike.find_children("*Rider*","MeshInstance3D",true,false).all(func(node): return node.name==&"RiderSaddle"))
			assert(bike.find_children("*","SubViewport",true,false).is_empty())
		if entry.source==&"fauna":
			var animal: Fauna = payload.get_child(0).get_child(0)
			assert(animal.species==entry.variant and animal.species_name.to_lower()==String(entry.title).to_lower(),entry.id)
			assert(animal._rig!=null and not animal.is_physics_processing())
			assert(not animal.is_in_group(&"basin_fauna") and animal.collision_layer==0 and animal.collision_mask==0)
			assert(is_equal_approx(animal.rotation.y,deg_to_rad(29.0)) if entry.variant>=FaunaSpecies.FIRST else is_zero_approx(animal.rotation.y))
			taxa[animal.species] = true
		assert(get_nodes_in_group(&"arena_enemy").size()==enemies)
		assert(get_nodes_in_group(&"basin_fauna").size()==wildlife)
		assert(not FileAccess.file_exists(State))
		assert(room.contains_position(witness))
		max_loaded = maxi(max_loaded,room._payloads.size())
	for i in Room.MAX_VISIBLE:
		room.update_case(room.to_global(room._positions[12]+Vector3(0,.1,2.1)))
		max_loaded = maxi(max_loaded,room._payloads.size())
	assert(distinct.size()==DISPLAY_TOTAL and families.size()==5)
	assert(taxa.size()==20 and 0 in taxa and 19 in taxa)
	assert(room._payloads.has(11) and room._payloads.has(12))
	# Walk deeper into the extended wildlife hall with the real controller.
	var wildlife_z: float = room._sections[2]
	game.player.relocate_player(room.to_global(Vector3(0,.12,wildlife_z)))
	game.player.rotation.y = 0.0
	Input.action_press(&"move_forward")
	for _frame in 110:
		await physics_frame
	Input.action_release(&"move_forward")
	var walkway_position := room.to_local(game.player.global_position)
	assert(walkway_position.z<wildlife_z-6.0 and absf(walkway_position.x)<.1)
	assert(absf(walkway_position.y)<.08 and room.contains_position(game.player.global_position))
	assert(room._payloads.keys().any(func(id): return room._factory.catalog[id].source==&"fauna" and room._factory.catalog[id].variant>=FaunaSpecies.FIRST))

	assert(max_loaded>=4 and max_loaded<=Room.MAX_VISIBLE)
	room.update_case(room.entry_position())
	assert(room.active_title().is_empty() and not room._payloads.has(12))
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
	print("CRACKSHOT WORKSHOP GALLERY PASS: ",distinct.size()," fixed models, ",families.size()," walkable sections, bounded nearby streaming, no pagination or campaign writes")
	game.free()
	quit(0)

func _key(code: Key, pressed: bool) -> void:
	var event := InputEventKey.new()
	event.physical_keycode = code
	event.pressed = pressed
	Input.parse_input_event(event)
	Input.flush_buffered_events()
