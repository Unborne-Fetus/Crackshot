extends SceneTree
const GAME := preload("res://main.tscn")
const SETTLEMENT := preload("res://scripts/friendly_frontier.gd")
const ARENA := preload("res://scripts/arena.gd")

func _initialize() -> void:
	call_deferred("_run")

func _run() -> void:
	var game = GAME.instantiate()
	game.campaign_save_path = "user://test_frontier_dialogue_no_campaign.cfg"
	game.reward_save_path = "user://test_frontier_dialogue_no_rewards.cfg"
	root.add_child(game)
	await process_frame
	game.set_process(false)
	game.arena.set_physics_process(false)
	game.player.set_physics_process(false)
	var world: Node3D = game.arena.open_world
	var site: Dictionary = SETTLEMENT.sites()[0]
	# The same scene uses its normal generated chunk and collider; the only
	# OS override is local to this disposable verification scene.
	world.expansion_mode = 0
	assert(world.map_area_sq_miles()==40 and not world.contains_position(world._world(site.position,0.0)))
	world.expansion_mode = 1
	assert(world.map_area_sq_miles()==160 and world.contains_position(world._world(site.position,0.0)))
	var key: Vector2i = world._cell(site.position)
	world._ensure_chunk(key)
	world._set_collision(key,true)
	await physics_frame
	await physics_frame
	var local := get_nodes_in_group(&"friendly_frontier_citizen")
	assert(local.size()==2,"one streamed settlement should have exactly two residents")
	var citizen: Node3D = local[0]
	assert(not citizen.is_in_group(&"arena_enemy"))
	var ground := PhysicsRayQueryParameters3D.create(citizen.global_position+Vector3.UP*.30,citizen.global_position-Vector3.UP*2.0,1)
	var walkable := world.get_world_3d().direct_space_state.intersect_ray(ground)
	assert(not walkable.is_empty() and absf(float(walkable.position.y)-citizen.global_position.y)<.6,"real resident deck is walkable")
	game.player.relocate_player(citizen.global_position+Vector3.RIGHT)
	game.player.active=true
	game.current_range=ARENA.RangeId.WORLD
	game.playing=true
	game.capture_confirmed=true
	game.hud.show()
	game._tick_frontier_dialogue(.24)
	assert(game._frontier_dialogue.visible and game._frontier_dialogue.text.contains("TALK TO"))
	var interact := InputEventKey.new()
	interact.pressed = true
	interact.physical_keycode = KEY_X
	game._input(interact)
	assert(game._frontier_dialogue.text.contains(String(citizen.get_meta(&"frontier_dialogue",""))))
	assert(game._frontier_dialogue_time>0.0)
	game.player.relocate_player(citizen.global_position+Vector3.RIGHT*20.0)
	assert(not game._talk_to_frontier_citizen(),"cannot activate a distant resident")
	game.atlas.show()
	game._tick_frontier_dialogue(.25)
	assert(not game._frontier_dialogue.visible,"Atlas clears the dialogue overlay")
	game.free()
	print("CRACKSHOT FRONTIER CITIZEN DIALOGUE PASS")
	quit()
