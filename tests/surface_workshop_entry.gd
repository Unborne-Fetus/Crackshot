extends SceneTree

const Game = preload("res://main.tscn")
const Catalog = preload("res://scripts/surface_catalog.gd")
const Save = preload("res://scripts/campaign_save.gd")
const State := "user://qa_surface_workshop_entry.cfg"

func _initialize() -> void:
	call_deferred("_run")

func _run() -> void:
	assert(Save.clear([State,State+".rewards"]))
	var game: Node3D = Game.instantiate()
	game.campaign_save_path=State
	game.reward_save_path=State+".rewards"
	root.add_child(game)
	await process_frame
	assert(not game.started and not game.playing)
	var starting_feet: Vector3=game.player.global_position
	var age: int=game._surface_age.checkpoint()
	for channel: String in ["albedo","orm","normal","emission"]:
		var atlas: Texture2D=load(Catalog.ATLAS_PATH+"atlas_"+channel+".png")
		assert(atlas.get_size()==Vector2(1024,1280) and atlas.get_image().has_mipmaps())
	assert(game.get_node_or_null("CanvasLayer")!=null or is_instance_valid(game._workshop_button))
	game._workshop_button.pressed.emit()
	await process_frame
	assert(game._surface_workshop.contains_position(game.player.global_position))
	await physics_frame
	assert(game.playing and not game.arsenal.active and not game.arena.is_physics_processing())
	assert(not game._save_campaign(false) and not FileAccess.file_exists(State))
	game._pause(false)
	assert(not game.started and not game.playing and not is_instance_valid(game._surface_workshop))
	assert(game.player.global_position.is_equal_approx(starting_feet),str(game.player.global_position))
	assert(not FileAccess.file_exists(State) and game._surface_age.checkpoint()==age)
	game.free()
	assert(Save.clear([State,State+".rewards"]))
	print("CRACKSHOT WORKSHOP ENTRY PASS: all atlases mipmapped, real menu entry, return and no campaign write")
	quit(0)
