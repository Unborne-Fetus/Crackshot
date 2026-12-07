extends SceneTree
const World:=preload("res://scripts/open_world.gd")
const Towers:=preload("res://scripts/waypoint_towers.gd")
const Player:=preload("res://scripts/player.gd")
var failed:=0

func _initialize() -> void:
	call_deferred("_run")

func check(ok:bool,note:String) -> void:
	if not ok:
		failed+=1
		printerr("GHOSTLIGHT ORE HOIST FAIL: ",note)

func _ticks(n:int) -> void:
	for i in n:
		await physics_frame

func _wait_floor(towers:Towers) -> void:
	for i in 420:
		if not towers._ghost_hoist.moving:
			break
		await physics_frame
	await _ticks(4)

func _run() -> void:
	for action:StringName in [&"move_forward",&"move_back",&"move_left",&"move_right",&"jump",&"sprint",&"run",&"crouch"]:
		if not InputMap.has_action(action):
			InputMap.add_action(action)
	var world:=World.new()
	root.add_child(world)
	var towers:=Towers.new()
	root.add_child(towers)
	towers.setup(world)
	var row:Dictionary=towers._items[Towers.GHOSTLIGHT]
	var center:=towers._center(row)
	var full:=towers.summit_height(row)
	towers.update_view(center+Vector3(0,0,1750),true)
	var proxy:=towers.get_node_or_null("GhostlightDistantSilhouette") as Node3D
	check(is_instance_valid(proxy) and proxy.visible and not towers._live.has(Towers.GHOSTLIGHT),"hostile silhouette is visible at 1.75 km without live tower physics")
	if is_instance_valid(proxy):
		check(proxy.has_node("HostileCrownVane") and proxy.has_node("DistantOreCage") and proxy.find_children("*","CollisionObject3D",true,false).is_empty(),"distant hostile vane has no extra collider")
	towers.update_view(center,true)
	var tower:StaticBody3D=towers._live[Towers.GHOSTLIGHT]
	check(not proxy.visible and tower.has_node("GhostlightOreCage") and tower.has_node("HostileCrownVane"),"local architecture replaces the lightweight proxy")
	for fixture:String in ["RelayLadder","LadderRungs","RelaySign","RelaySignBack","ConsoleLamp","LandingStripe"]:
		check(not tower.has_node(fixture),"specifically reported object removed: "+fixture)
	check(tower.has_node("SummitArena") and tower.has_node("SummitChallenge"),"summit challenge remains discoverable")
	check(towers.nearest_command_guide(towers._access_point(row)).get("hoist",false),"boss approach targets the ore hoist instead of the ladder")
	var car:=tower.get_node("GhostlightOreCage") as AnimatableBody3D
	var platform:=car.get_node("RivetedPlatform") as MeshInstance3D
	var envelope:=platform.get_aabb()
	envelope.position+=car.position
	for key: String in ["ApronBack","ApronFront","ApronLeft","ApronRight"]:
		var apron:=tower.get_node(key) as MeshInstance3D
		var solid:=apron.get_aabb()
		solid.position+=apron.position
		check(not solid.intersects(envelope) and absf(solid.end.y-envelope.end.y)<.002,
			"cage floor fits its physical lower pocket without intersecting "+key)
	check(tower.has_node("SummitCageThreshold") and car.has_node("OreRideLever") and tower.has_node("SummitCallLever"),
		"arrival seam and physical ride/call handles are installed")
	var front:CollisionShape3D=towers._ghost_hoist.front_door.guard
	var back:CollisionShape3D=towers._ghost_hoist.back_door.guard
	var actor:=Player.new()
	root.add_child(actor)
	actor.relocate_player(center+Vector3(0,Towers.PAD_TOP+.04,Towers.HOIST_Z))
	await _ticks(8)
	check(actor.is_on_floor() and towers.hoist_prompt(actor.global_position).contains("summit"),"grounded player boards at the marked approach")
	check(front.disabled and not back.disabled,"lower apron entrance is open and rear travel wall is physically closed")
	check(towers.use_ghost_hoist(actor) and towers.carrying_hoist_rider(),"grounded player starts actual up ride")
	var dock_y:=car.position.y
	await _ticks(9)
	check(is_equal_approx(car.position.y,dock_y) and float((towers._ghost_hoist.front_door.art as Node3D).scale.y)>.06
		and float((towers._ghost_hoist.front_door.art as Node3D).scale.y)<.95 and absf((towers._ghost_hoist.lever as Node3D).rotation.z)>.10,
		"ride lever animates, then the visible wall closes while the cage is still at the dock")
	await _ticks(86)
	check(not front.disabled and not back.disabled,"both cage doors physically close before travel")
	check(actor.lift_passenger and actor.global_position.y>center.y+7.0 and actor.global_position.y<center.y+full-7.0,"cage carries the player continuously between real floor heights")
	check(not world.command_arena_active() and towers.unlocked_ids().is_empty(),"no premature boss or unlock in transit")
	await _wait_floor(towers)
	check(not actor.lift_passenger and actor.is_on_floor() and absf(actor.global_position.y-center.y-full)<.10,"top dock supports and releases the actual player")
	check(not front.disabled and back.disabled,"only the back wall opens into the summit")
	var crest:=actor.global_position
	Input.action_press(&"move_forward")
	for i in 95:
		await physics_frame
		if world.command_arena_active():
			break
	Input.action_release(&"move_forward")
	check(world.command_arena_active() and world.active_relay_room()==towers._roofs[Towers.GHOSTLIGHT],"walking off the ore cage and through the unmodified threshold starts the summit")
	var boss:CharacterBody3D=world._commander
	if is_instance_valid(boss):
		boss._arena_stage=2
		boss._arena_exposed=1.0
		boss.take_damage(100000.0)
		await _ticks(4)
	check(towers.pending_ids().has(Towers.GHOSTLIGHT) and not towers.unlocked_ids().has(Towers.GHOSTLIGHT) and not world.command_arena_active(),
		"defeating the guard leaves a persistent terminal opportunity and real exit")
	actor.relocate_player(crest)
	await _ticks(8)
	check(towers.use_ghost_hoist(actor),"grounded player returns in the same cage")
	await _wait_floor(towers)
	check(actor.is_on_floor() and absf(actor.global_position.y-center.y-Towers.PAD_TOP)<.10,"down ride releases a grounded player at the apron")
	# Summon the unoccupied cage from the opposite floor. Both physical
	# gates close during the trip, and the called car never steals a rider.
	actor.relocate_player(center+Vector3(0,full+.04,8.55))
	await _ticks(8)
	check(actor.is_on_floor() and towers.hoist_prompt(actor.global_position).begins_with("Call"),
		"a grounded player outside the upper shaft can safely call the absent cage")
	check(towers.use_ghost_hoist(actor) and not actor.lift_passenger,"an opposite-end call dispatches an empty cage")
	await _ticks(3)
	check(towers._ghost_hoist.lower.collision_layer==1 and towers._ghost_hoist.upper.collision_layer==1,
		"neither open shaft can be entered during empty travel")
	await _wait_floor(towers)
	check(towers._ghost_hoist.upper.collision_layer==0 and towers._ghost_hoist.lower.collision_layer==1,
		"only the arrived end opens after an empty call")
	# Other relays remain ladders and old checkpoint migration remains an
	# apron recovery, not a teleport to the fight.
	var legacy:Dictionary=towers._items[&"basin_relay_24"]
	towers.update_view(towers._access_point(legacy),true)
	check(towers._live[&"basin_relay_24"].has_node("RelayLadder"),"other relays retain their existing ladder")
	towers.update_view(center+Vector3(0,0,1750),true)
	var far_cage:=proxy.get_node("DistantOreCage") as Node3D
	check(proxy.visible and absf(far_cage.position.y+Towers.HOIST_SIZE.y*.5-full)<.01,
		"far cage remains at the last dock instead of vanishing or moving to the apron")
	towers.update_view(center,true)
	check(towers._ghost_hoist.top and absf((towers._ghost_hoist.car as Node3D).position.y-far_cage.position.y)<.01,
		"streaming through the distance boundary keeps the parked cage aligned")

	check(towers.recover_interior_checkpoint(center+Vector3(0,20,10)).distance_to(towers._access_point(row))<.1,"pre-hoist checkpoints recover to the ground")
	if failed==0:
		print("CRACKSHOT GHOSTLIGHT ORE HOIST PASS: marked relay, distant hostile silhouette, full grounded round trip and real summit unlock")
	quit(int(failed>0))
