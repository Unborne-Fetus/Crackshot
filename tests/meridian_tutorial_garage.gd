extends SceneTree
## Exercises the restored Tutorial shutter on the actual game map.
const Game := preload("res://main.tscn")
const Arena := preload("res://scripts/arena.gd")
const FieldAudio := preload("res://scripts/field_audio.gd")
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
	_check(arena.tutorial_door==null and not hub.has_node("PortTraining/TutorialGarageShutterMount"),"marked Tutorial shutter removed")
	game.set_physics_process(false)
	player.set_physics_process(false)
	arena._player = player
	player.relocate_player(hub.to_global(Vector3(-83.8,11.06,60.0)))
	for i in 2:
		await physics_frame
	for lane: float in [-1.4,0.0,1.4]:
		_check(_crossing(hub,player,12.4,lane).is_empty(),"Tutorial pedestrian opening clear")
		_check(_crossing(hub,player,14.05,lane).is_empty(),"no hidden raised leaf")
	for lane:float in [-4.4,4.4]:
		var pane:=_crossing(hub,player,12.4,lane)
		_check(not pane.is_empty() and String(pane.collider.name).begins_with("TutorialPortalGlass"),"marked side opening has fixed solid glazing")
	_check(_crossing(hub,player,15.5,0.0).get("collider")==hub.get_node("PortTraining/TutorialPortalTransomBody"),"transom seals above pedestrian opening")
	_check(_crossing(hub,player,17.21,0.0).get("collider")==hub.get_node("PortTraining/TutorialLintelBody"),"original lintel remains")
	player.relocate_player(hub.to_global(Vector3(-77.5,11.06,-35.0)))
	for i in 2:
		await physics_frame
	FieldAudio.allow_headless_preview = true
	arena.set_environment_motion_active(true)
	await _check_target_practice(arena,hub,player)
	await _check_side_garage(hub,player)
	FieldAudio.allow_headless_preview = false
	game.free()
	if failures==0:
		print("CRACKSHOT TUTORIAL GARAGE PASS: Tutorial open; Target Practice clean steel shutter, independent motion, close and reset")
	quit(int(failures!=0))

func _check_target_practice(arena: Node3D, hub: Node3D, player: CharacterBody3D) -> void:
	const Z := -35.0
	var mount := hub.get_node_or_null("PortTraining/TargetPracticeGarageShutterMount") as Node3D
	_check(is_instance_valid(mount) and absf(mount.position.z-Z)<.01,"new door is at marked Target Practice mouth")
	if not is_instance_valid(mount):
		return
	var header:=mount.get_node("TargetPracticeGarageShutterHeader") as StaticBody3D
	var upper:=mount.get_node("TargetPracticeGarageShutterUpperClosure") as StaticBody3D
	for fixed:StaticBody3D in [header,upper]:
		var finish:=fixed.find_children("*","MeshInstance3D",false,false)
		_check(finish.size()==1 and finish[0].material_override==arena.mats["garage_clean_steel"],"fixed garage trim uses clean shutter steel")
		if finish.size()==1:
			var visual:=finish[0] as MeshInstance3D
			var solid:=fixed.get_child(0) as CollisionShape3D
			_check((visual.mesh as BoxMesh).size.is_equal_approx((solid.shape as BoxShape3D).size),"fixed garage trim collision matches its visible dimensions")
	var cap:=hub.get_node("PortTraining/SentryFoundryLintelCapBody") as StaticBody3D
	var cap_shape:BoxShape3D=(cap.get_child(0) as CollisionShape3D).shape
	var upper_shape:BoxShape3D=(upper.get_child(0) as CollisionShape3D).shape
	_check(upper_shape.size.z-cap_shape.size.x>=.039,"clean upper trim projects past the structural cap without coplanar surfaces")
	for lane:float in [-4.0,0.0,4.0]:
		_check(_crossing(hub,player,17.65,lane,Z).get("collider")==upper,"upper closure seals the seam between lintel and roof")
	var leaf := mount.get_node_or_null("TargetPracticeGarageShutter") as AnimatableBody3D
	_check(is_instance_valid(leaf),"Target Practice has its own powered collision leaf")
	if not is_instance_valid(leaf):
		return
	var panels:=leaf.find_children("*","MeshInstance3D",false,false)
	_check(panels.size()==10 and panels[0].material_override==arena.mats["garage_clean_steel"],"clean steel leaf and accent geometry")
	player.relocate_player(hub.to_global(Vector3(-77.5,11.06,Z)))
	for i in 2:
		await physics_frame
	_check(_crossing(hub,player,12.4,0,Z).get("collider")==leaf,"new garage starts closed")
	# Approximate the recorded deck-side approach, north of this opening's center.
	player.relocate_player(hub.to_global(Vector3(-81.5,11.06,Z+1.7)))
	await _wait_door_stop(leaf,4.88,24)
	_check_stop_audio(leaf,true)
	await physics_frame
	_check(absf(leaf.position.y-4.88)<.02,"marked approach fully raises this door")
	for lane: float in [-4.4,0.0,4.4]:
		_check(_crossing(hub,player,12.4,lane,Z).is_empty(),"new door opens physically across width")
		_check(_crossing(hub,player,14.05,lane,Z).is_empty(),"raised leaf clears upper opening")
	_check(arena.tutorial_door==null,"Target Practice remains independent")
	player.relocate_player(hub.to_global(Vector3(-90.2,11.06,Z)))
	for i in 4:
		await physics_frame
	_check(_crossing(hub,player,12.4,0,Z).is_empty()
		and arena.zone_at(player.global_position)==Arena.RangeId.PLATES,"walk into the existing Target Practice zone")
	player.relocate_player(hub.to_global(Vector3(-77.5,11.06,Z)))
	await _wait_door_stop(leaf,1.60,155)
	_check_stop_audio(leaf,false)
	await physics_frame
	_check(_crossing(hub,player,12.4,0,Z).get("collider")==leaf,"new door automatically closes once clear")

func _wait_door_stop(leaf: AnimatableBody3D,height: float,limit: int) -> void:
	# Observe the cue on the same tick as the stop, before its short
	# lifetime expires on slower hosts.
	for _i in limit:
		await physics_frame
		if is_equal_approx(leaf.position.y,height) and _i>1:
			return

func _check_stop_audio(leaf: AnimatableBody3D,open: bool) -> void:
	var voices := leaf.find_children("*","AudioStreamPlayer3D",false,false)
	_check(voices.size()==1,"garage emits exactly one nearby spatial cue at the "+("open" if open else "closed")+" stop")
	if voices.size()!=1:
		return
	var voice := voices[0] as AudioStreamPlayer3D
	_check(voice.stream==FieldAudio.sample(&"lift_latch") and voice.bus==&"SFX" and voice.max_distance<=16.0
		and voice.global_position.distance_to(leaf.to_global(Vector3(0,-1.55,0)))<.03,
		"sound is on the actual moving leaf, near its stop, and uses effects volume")
	_check(voice.pitch_scale>1.0 if open else voice.pitch_scale<1.0,"open and closed stops sound different")


func _side_crossing(hub:Node3D,player:CharacterBody3D,x:float,y:float) -> Dictionary:
	return hub.get_world_3d().direct_space_state.intersect_ray(PhysicsRayQueryParameters3D.create(
		hub.to_global(Vector3(x,y,22.75)),hub.to_global(Vector3(x,y,25.5)),1,[player.get_rid()]))

func _check_side_garage(hub:Node3D,player:CharacterBody3D) -> void:
	var mount:=hub.get_node_or_null("PortTraining/CenterBaySideGarageShutterMount") as Node3D
	_check(is_instance_valid(mount),"marked opaque side wall has its own garage opening")
	if not is_instance_valid(mount):
		return
	var leaf:=mount.get_node("CenterBaySideGarageShutter") as AnimatableBody3D
	_check(mount.position.is_equal_approx(Vector3(-100,11,24)),"exact reported center-bay side wall; not the existing front glazing")
	_check(_side_crossing(hub,player,-100,12.4).get("collider")==leaf,"local aisle starts with a solid shutter")
	_check(str(_side_crossing(hub,player,-107,12.4).get("collider")).contains("CenterBaySideGaragePier"),"the surrounding solid wall stays")
	_check(_side_crossing(hub,player,-100,17.1).get("collider")==mount.get_node("CenterBaySideGarageShutterHeader"),"header closes all the way to the ceiling")
	player.relocate_player(hub.to_global(Vector3(-100.2,11.06,20.6)))
	await _wait_door_stop(leaf,4.88,25)
	_check_stop_audio(leaf,true)
	await physics_frame
	for x:float in [-104.4,-100.0,-95.6]:
		_check(_side_crossing(hub,player,x,12.4).is_empty(),"aisle side opens across all usable lanes")
		_check(_side_crossing(hub,player,x,14.05).is_empty(),"the raised leaf clears full entrance height")
	player.relocate_player(hub.to_global(Vector3(-101.7,11.06,26.4)))
	for i in 4:
		await physics_frame
	_check(_side_crossing(hub,player,-100,12.4).is_empty(),"door remains open for the return trip")
	_check(hub.has_node("PortTraining/SharedRoomEntryInfillBody"),"independent glazed entrance remains intact")
