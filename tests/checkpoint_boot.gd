extends SceneTree
const Game := preload("res://main.tscn")
const Base := preload("res://scripts/meridian_base.gd")
const TwinKeels := preload("res://scripts/meridian_twin_keels.gd")
const Save := preload("res://scripts/campaign_save.gd")
const FAR_CHECKPOINT := Vector3(1517.74,9.13,-5789.66)
var failures := 0
var file := ""
var rewards := ""

func _initialize() -> void:
	call_deferred(&"_run")

func check(ok: bool,label: String) -> void:
	if not ok:
		failures += 1
		printerr("CHECKPOINT BOOT FAIL: ",label)

func _fixture() -> Node:
	var game := Game.instantiate()
	game.campaign_save_path = file
	game.reward_save_path = rewards
	game.audio_settings_path = file+".audio"
	root.add_child(game)
	return game

func _run() -> void:
	file = "user://test-checkpoint-boot-"+str(Time.get_ticks_usec())+".cfg"
	rewards = file+".rewards"
	check(Save.write(file,{"position":FAR_CHECKPOINT,"health":71.0}),"create isolated far checkpoint")
	var game := _fixture()
	for frame in 20:
		await physics_frame
	var world = game.arena.open_world
	var base: Vector2i = world._cell(world._map(world.spawn_at_base()))
	var target: Vector2i = world._cell(world._map(FAR_CHECKPOINT))
	check(game.play_button.text=="CONTINUE" and not game.playing and not game.player.active and world.base.visible,
		"far save still waits on the normal title screen")
	check(world._focus==target and world.colliders.has(target) and not world.chunks.has(base),
		"title keeps the saved collision ring warm, never streams distant Meridian")
	var prepared_collider: Node = world.colliders.get(target)
	game.play_button.pressed.emit()
	check(game.player.global_position.distance_to(FAR_CHECKPOINT)<.08 and game.player.health==71.0,
		"Continue restores exact far location and health")
	check(is_zero_approx(game.player.rotation.y) and world.colliders.get(target)==prepared_collider,
		"Continue preserves spawn heading and reuses staged physical collision")
	game._apply_capture_state(1.0,true)
	check(game.arena.is_physics_processing() and game.player.active,"capture reenables normal arena/actor physics")
	for frame in 20:
		await physics_frame
	check(game.player.is_on_floor() and absf(game.player.global_position.y-FAR_CHECKPOINT.y)<.25,
		"real player stands on checkpoint terrain after deployment (does not fall through)")
	game.free()
	# Empty and invalid saves continue to start in Meridian, not at an
	# out-of-bounds location. Both paths use the normal local collision.
	check(Save.clear([file,rewards]),"clear isolated fixture")
	game = _fixture()
	world = game.arena.open_world
	check(game.play_button.text=="NEW GAME" and world._focus==base and world.colliders.has(base),
		"fresh title warms the normal Meridian collision ring")
	game.play_button.pressed.emit()
	check(game.player.global_position.is_equal_approx(world.spawn_at_base()),"New Game still deploys at Meridian")
	game.free()
	check(Save.write(file,{"position":Vector3(99999,0,-99999)}),"create isolated out-of-bounds save")
	game = _fixture()
	world = game.arena.open_world
	check(world._focus==base and world.colliders.has(base),
		"unusable checkpoint prewarms the same Meridian fallback as Continue")
	game.play_button.pressed.emit()
	check(game.player.global_position.distance_to(world.spawn_at_base())<.08,"invalid save relocates safely to Meridian")
	# Find a genuine physical intersection in the current architectural
	# shell before writing a fully epoch-tagged checkpoint. Old solid
	# HoverStationCollision dimensions no longer describe this station.
	for frame in 8:
		await physics_frame
	var source_hub: Node3D = game.arena.open_world.base._new_hub
	var jamb := source_hub.get_node("StarboardArrival/RecessedPortalJambBody") as StaticBody3D
	var feet := jamb.to_global(Vector3(0.,11.07-jamb.position.y,0.))
	var capsule := CapsuleShape3D.new()
	capsule.radius=game.PLAYER.BODY_RADIUS*.92
	capsule.height=game.PLAYER.CROUCH_HEIGHT-.04
	var probe := PhysicsShapeQueryParameters3D.new()
	probe.shape=capsule
	probe.transform=Transform3D(Basis.IDENTITY,feet+Vector3.UP*(.07+capsule.height*.5))
	probe.collision_mask=1
	var overlap := false
	for hit: Dictionary in jamb.get_world_3d().direct_space_state.intersect_shape(probe,16):
		overlap = overlap or hit.collider==jamb
	check(overlap,"fixture independently intersects actual Twin Keels structural collision")
	var payload := {"position":feet,"health":64.0,"ammo":[7,9,1,2],
		"meridian_ramp_epoch":Base.CHECKPOINT_EPOCH,"meridian_rooms_epoch":game.ARENA.MERIDIAN_ROOMS_EPOCH,
		"fort_layout_epoch":game.arena.open_world.FORT_LAYOUT_EPOCH}
	var upper: Vector3 = TwinKeels.LIFT_TOP+Vector3(11.2,.055,0)
	var ramp: Vector3 = source_hub.dry_ramp_foot().lerp(TwinKeels.ARRIVAL_THRESHOLD,.43)+Vector3.UP*.055
	for row: Array in [
		["near the same wall",jamb.to_global(Vector3(.79,11.055-jamb.position.y,0))],
		["arrival deck",source_hub.to_global(Vector3(91.,11.055,79.))],
		["bridge floor",source_hub.to_global(Vector3(0.,11.055,0.))],
		["bridge-to-museum seam",source_hub.to_global(Vector3(68.,11.055,0.))],
		["uninterrupted sloped ramp",source_hub.to_global(ramp)],
		["docked lift carriage",source_hub.to_global(TwinKeels.LIFT_BOTTOM+Vector3.UP*.055)],
		["upper lift apron",source_hub.to_global(upper)],
	]:
		var legal: Vector3 = row[1]
		var floor_query := PhysicsRayQueryParameters3D.create(legal+Vector3.UP*.17,legal-Vector3.UP*.23,1,[game.player.get_rid()])
		var floor_hit := jamb.get_world_3d().direct_space_state.intersect_ray(floor_query)
		var floor_body := floor_hit.get("collider") as Node
		check(is_instance_valid(floor_body) and source_hub.is_ancestor_of(floor_body),"fixture has real support: "+str(row[0]))
		check(not game._checkpoint_in_meridian_hull(legal),"legitimate feet are not recovered: "+str(row[0]))
		var legal_payload := payload.duplicate()
		legal_payload.position=legal
		game._campaign=legal_payload
		check(game._campaign_landing().distance_to(legal)<.03,"checkpoint routing leaves legal feet unchanged: "+str(row[0]))
	game.free()
	check(Save.clear([file,rewards]),"clear invalid checkpoint fixture")
	check(Save.write(file,payload),"write current embedded Meridian position without legacy remaps")
	game = _fixture()
	for frame in 20:
		await physics_frame
	var safe: Vector3 = game.arena.open_world.spawn_at_base()
	check(game._campaign_landing().distance_to(feet)<.02,"fixture reaches the hull recovery stage unchanged")
	check(game._checkpoint_in_meridian_hull(feet),"live structural overlap is recognized for recovery")
	check(not game._checkpoint_in_meridian_hull(safe),"legal Atrium checkpoint is not rejected")
	game.play_button.pressed.emit()
	check(game.player.global_position.distance_to(safe)<.08,"embedded checkpoint recovers to the Atrium")
	check(game.player.health==64.0 and game.arsenal.magazines[0]==7,"recovery preserves saved health and magazine")
	game._apply_capture_state(1.0,true)
	for frame in 25:
		await physics_frame
	check(game.player.is_on_floor(),"recovered player stands on real Atrium collision")
	game.free()
	Save.clear([file,rewards])
	check(Save.write(file,{"position":safe-Vector3.UP*(Base.FLIGHT_RISE+.16),"health":57.0}),"legacy standing Atrium save")
	game = _fixture()
	game.play_button.pressed.emit()
	check(game.player.health==57.0,"loaded dock health is preserved")
	game._apply_capture_state(1.0,true)
	for frame in 15:
		await physics_frame
	check(game.player.is_on_floor() and game.player.global_position.distance_to(safe)<.28,
		"legacy dock checkpoint continues on the higher deck without changing campaign data")
	game._tick_autosave(100.0)
	var fresh := Save.read(file)
	check(int(fresh.get("meridian_ramp_epoch",0))==Base.CHECKPOINT_EPOCH and fresh.position.distance_to(safe)<.28,
		"the first new save stores the raised position and version, avoiding double lift")
	game._campaign = fresh
	check(game._campaign_landing()==fresh.position,"an epoch-tagged checkpoint cannot be moved again")
	game.free()
	Save.clear([file,rewards])
	check(Save.write(file,{"position":FAR_CHECKPOINT}),"reset fixture away from station")
	game = _fixture()
	var carrier: Node3D = game.arena.open_world.base
	var old_spot := Base.RAMP_TOP.lerp(Base.LEGACY_RAMP_FOOT,.82)
	var old_ramp: Vector3 = carrier.to_global(old_spot)-Vector3.UP*Base.FLIGHT_RISE
	var new_ramp: Vector3 = carrier.to_global(Base.RAMP_TOP.lerp(Base.RAMP_FOOT,.82))
	game._campaign = {"position":old_ramp,"health":68.0}
	game.play_button.pressed.emit()
	check(game.player.health==68.0,"loaded ramp health is preserved")
	game._apply_capture_state(1.0,true)
	for frame in 25:
		await physics_frame
	check(game.player.is_on_floor() and game.player.global_position.distance_to(new_ramp)<.25,
		"legacy ramp checkpoint maps to the equivalent progress on the extended incline")
	check(game._migrate_meridian_checkpoint(FAR_CHECKPOINT)==FAR_CHECKPOINT,"unrelated Basin ground is not moved by migration")
	var legacy_plaza: Vector3 = carrier.to_global(Vector3(-1,Base.RAMP_FOOT.y+.02,58.0))
	var retarget: Vector3 = carrier.to_local(game._migrate_meridian_checkpoint(legacy_plaza))
	check(retarget.z>Base.RAMP_APRON_END and is_equal_approx(retarget.x,-1.0),"old arrival under the new ramp migrates onto the connected level apron")
	game.free()
	Save.clear([file,rewards])
	if failures==0:
		print("CRACKSHOT CHECKPOINT BOOT PASS: far restart warms one collision ring while fresh and invalid saves deploy safely")
	quit(int(failures>0))
