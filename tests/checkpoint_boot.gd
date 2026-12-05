extends SceneTree
const Game := preload("res://main.tscn")
const Base := preload("res://scripts/meridian_base.gd")
const Save := preload("res://scripts/campaign_save.gd")
const BURIED_CHECKPOINT := Vector3(-12.89,95.62,-5269.21)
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
	game.free()
	check(Save.clear([file,rewards]),"clear invalid checkpoint fixture")
	check(Save.write(file,{"position":BURIED_CHECKPOINT,"health":64.0,"ammo":[7,9,1,2]}),"create isolated embedded Meridian save")
	game = _fixture()
	for frame in 20:
		await physics_frame
	var safe: Vector3 = game.arena.open_world.spawn_at_base()
	check(game._checkpoint_in_meridian_hull(BURIED_CHECKPOINT+Vector3.UP*Base.FLIGHT_RISE),"fixture overlaps Meridian hull")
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
