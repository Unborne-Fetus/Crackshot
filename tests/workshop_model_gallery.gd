extends SceneTree

const Game = preload("res://main.tscn")
const Gallery = preload("res://scripts/workshop_model_gallery.gd")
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
	var gallery: CanvasLayer = game._workshop_gallery
	assert(gallery is Gallery)
	assert(not game.playing and not game.menu_card.visible and not game.started)
	assert(gallery._stage.own_world_3d and gallery._stage.world_3d != game.get_world_3d())

	var distinct := {}
	var families := {}
	for i in gallery.catalog.size():
		gallery.select_model(i)
		var entry: Dictionary = gallery.catalog[i]
		assert(not distinct.has(entry.id),entry.id)
		distinct[entry.id] = true
		families[entry.group] = true
		var payload: Node3D = gallery._asset
		assert(payload != null and gallery._orbit.get_child_count()==1)
		var bounds: AABB = gallery._bounds(payload,Transform3D.IDENTITY)
		assert(bounds.has_volume() and bounds.get_center().is_finite(),entry.id)
		if entry.id=="sugilite_cruiser":
			var bike: Node3D = payload.get_child(0)
			assert(bike.parked_display and bike.visible)
			assert(bike.find_children("*GripContact*","Node3D",true,false).all(func(node): return node.get_child_count()==0))
			assert(bike.find_children("*Rider*","MeshInstance3D",true,false).all(func(node): return node.name==&"RiderSaddle"))
			assert(bike.find_children("*","SubViewport",true,false).is_empty())
		assert(get_nodes_in_group(&"arena_enemy").size()==enemies)
		assert(get_nodes_in_group(&"basin_fauna").size()==wildlife)
		assert(game.player.global_position.is_equal_approx(origin))
		assert(not FileAccess.file_exists(State))
	assert(distinct.size()>=40 and families.size()==5)
	gallery._group.item_selected.emit(2)
	assert(gallery._index.item_count==3)
	var before: Vector3 = gallery._camera.position
	gallery._turn.value = 90.0
	assert(not gallery._camera.position.is_equal_approx(before))
	gallery._close_button.pressed.emit()
	await process_frame
	assert(not is_instance_valid(game._workshop_gallery) and game.menu_card.visible)
	assert(not game.playing and not game.started and not FileAccess.file_exists(State))
	game._workshop_button.pressed.emit()
	await process_frame
	assert(game.playing and game._surface_workshop.contains_position(game.player.global_position))
	game._pause(false)
	assert(game.player.global_position.is_equal_approx(origin))
	assert(not FileAccess.file_exists(State))
	print("CRACKSHOT WORKSHOP GALLERY PASS: ",distinct.size()," models, ",families.size()," families, one active preview, isolated visual world, no campaign writes")
	game.free()
	quit(0)
