extends SceneTree
## Exercises the restored Tutorial shutter on the actual game map.
const Game := preload("res://main.tscn")
const Arena := preload("res://scripts/arena.gd")
var failures := 0

func _initialize() -> void:
	call_deferred("_run")

func _check(ok: bool, message: String) -> void:
	if not ok:
		failures += 1
		printerr("CRACKSHOT TUTORIAL GARAGE FAIL: ",message)

func _crossing(hub: Node3D, player: CharacterBody3D, local_y: float, offset_z: float, bay_z := 60.0) -> Dictionary:
	var start := hub.to_global(Vector3(-85.8,local_y,bay_z+offset_z))
	var end := hub.to_global(Vector3(-88.2,local_y,bay_z+offset_z))
	return hub.get_world_3d().direct_space_state.intersect_ray(
		PhysicsRayQueryParameters3D.create(start,end,1,[player.get_rid()]))

func _run() -> void:
	var game := Game.instantiate()
	var stub := "user://qa_tutorial_garage_%d" % Time.get_ticks_usec()
	game.campaign_save_path = stub+".run"
	game.reward_save_path = stub+".rewards"
	game.graphics_settings_path = stub+".graphics"
	root.add_child(game)
	await process_frame
	var arena: Node3D = game.arena
	var player: CharacterBody3D = game.player
	var hub: Node3D = arena.open_world.base._new_hub
	var leaf: AnimatableBody3D = arena.tutorial_door
	_check(is_instance_valid(leaf) and leaf.name=="TutorialGarageShutter","normal startup builds the Tutorial shutter")
	if not is_instance_valid(leaf):
		game.free()
		quit(1)
		return
	game.set_physics_process(false)
	player.set_physics_process(false)
	arena._player = player
	player.relocate_player(hub.to_global(Vector3(-77.5,11.06,60.0)))
	for i in 2:
		await physics_frame
	_check(_crossing(hub,player,12.4,0.0).get("collider")==leaf,"closed door physically blocks the marked opening")

	player.relocate_player(hub.to_global(Vector3(-83.8,11.06,60.0)))
	for i in 22:
		await physics_frame
	_check(absf(leaf.position.y-4.88)<.02,"existing approach opener raises the leaf completely")
	for lane: float in [-4.4,0.0,4.4]:
		_check(_crossing(hub,player,12.4,lane).is_empty(),"full doorway remains walkable, lane %s"%lane)
		_check(_crossing(hub,player,14.05,lane).is_empty(),"raised leaf clears the upper opening, lane %s"%lane)
	var header := leaf.get_parent().get_node("TutorialGarageShutterHeader")
	_check(_crossing(hub,player,14.5,0.0).get("collider")==header,"fixed head conceals the raised door hardware")
	player.relocate_player(hub.to_global(Vector3(-90.2,11.06,60.0)))
	for i in 4:
		await physics_frame
	_check(_crossing(hub,player,12.4,0.0).is_empty(),"interior approach holds the same door open")
	_check(arena.zone_at(player.global_position)==Arena.RangeId.TUTORIAL,"arrival remains in the original Tutorial zone")

	player.relocate_player(hub.to_global(Vector3(-77.5,11.06,60.0)))
	for i in 150:
		await physics_frame
	_check(_crossing(hub,player,12.4,0.0).get("collider")==leaf,"shutter closes again after the visitor leaves")
	player.relocate_player(hub.to_global(Vector3(-83.8,11.06,60.0)))
	for i in 22:
		await physics_frame
	player.relocate_player(hub.to_global(Vector3(-77.5,11.06,60.0)))
	arena.reset_arena()
	for i in 2:
		await physics_frame
	_check(_crossing(hub,player,12.4,0.0).get("collider")==leaf,"arena reset restores the closed collision")
	await _check_target_practice(arena,hub,player)
	game.free()
	if failures==0:
		print("CRACKSHOT TUTORIAL GARAGE PASS: Tutorial and Target Practice physical doors, independent motion, close and reset")
	quit(int(failures!=0))

func _check_target_practice(arena: Node3D, hub: Node3D, player: CharacterBody3D) -> void:
	const Z := -35.0
	var mount := hub.get_node_or_null("PortTraining/TargetPracticeGarageShutterMount") as Node3D
	_check(is_instance_valid(mount) and absf(mount.position.z-Z)<.01,"new door is at marked Target Practice mouth")
	if not is_instance_valid(mount):
		return
	var leaf := mount.get_node_or_null("TargetPracticeGarageShutter") as AnimatableBody3D
	_check(is_instance_valid(leaf),"Target Practice has its own powered collision leaf")
	if not is_instance_valid(leaf):
		return
	player.relocate_player(hub.to_global(Vector3(-77.5,11.06,Z)))
	for i in 2:
		await physics_frame
	_check(_crossing(hub,player,12.4,0,Z).get("collider")==leaf,"new garage starts closed")
	# Approximate the recorded deck-side approach, north of this opening's center.
	player.relocate_player(hub.to_global(Vector3(-81.5,11.06,Z+1.7)))
	for i in 22:
		await physics_frame
	_check(absf(leaf.position.y-4.88)<.02,"marked approach fully raises this door")
	for lane: float in [-4.4,0.0,4.4]:
		_check(_crossing(hub,player,12.4,lane,Z).is_empty(),"new door opens physically across width")
		_check(_crossing(hub,player,14.05,lane,Z).is_empty(),"raised leaf clears upper opening")
	_check(absf(arena.tutorial_door.position.y-1.6)<.02,"second garage never moves the Tutorial door")
	player.relocate_player(hub.to_global(Vector3(-90.2,11.06,Z)))
	for i in 4:
		await physics_frame
	_check(_crossing(hub,player,12.4,0,Z).is_empty()
		and arena.zone_at(player.global_position)==Arena.RangeId.PLATES,"walk into the existing Target Practice zone")
	player.relocate_player(hub.to_global(Vector3(-77.5,11.06,Z)))
	for i in 150:
		await physics_frame
	_check(_crossing(hub,player,12.4,0,Z).get("collider")==leaf,"new door automatically closes once clear")
