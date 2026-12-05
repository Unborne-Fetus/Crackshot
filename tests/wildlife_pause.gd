extends SceneTree
const Game = preload("res://main.tscn")
const Quarters = preload("res://scripts/meridian_quarters.gd")
const World = preload("res://scripts/open_world.gd")
var failures := 0

func _initialize() -> void:
	call_deferred("_run")

func expect(ok: bool, label: String) -> void:
	if not ok:
		failures += 1
		printerr("WILDLIFE PAUSE FAIL: ",label)

func ticks(count: int) -> void:
	for i in count:
		await physics_frame

func _run() -> void:
	var game := Game.instantiate()
	game.campaign_save_path = "user://wildlife-pause-test-campaign.cfg"
	game.reward_save_path = "user://wildlife-pause-test-rewards.cfg"
	root.add_child(game)
	await process_frame
	game._start(true)
	game._apply_capture_state(1.0,true)
	var world = game.arena.open_world
	var rooms: Node3D = world.base._quarters
	var near_bed := rooms.to_global(Vector3(Quarters.BED_X,Quarters.DECK_Y,Quarters.WALL_Z-2.0))
	var outside_bed := rooms.to_global(Vector3(Quarters.BED_X,Quarters.DECK_Y,Quarters.WALL_Z+2.0))
	var interact := InputEventKey.new()
	interact.pressed = true
	interact.physical_keycode = KEY_X
	game.player.relocate_player(outside_bed)
	game.current_range = game.ARENA.RangeId.ATRIUM
	var original_sky: float = game.arena._basin_clock
	game._input(interact)
	expect(game.arena._basin_clock==original_sky,"X cannot rest from behind the bed or out of range")
	game.player.relocate_player(near_bed)
	game.arena._basin_clock=0.0
	expect(game._can_use_crew_bunk() and game.arena.basin_rest_target()=="DUSK","beds advertise rest at the reachable side")
	world._defeated["1000:1"] = true
	world._defeated["%d:0"%World.COMMANDER_ID] = true
	world._secured[0] = true
	game._input(interact)
	expect(game._bunk_eyelids.visible and game.player._finisher_locked and not game.arsenal.active and world._defeated.has("1000:1"),
		"rest starts an eyes-close sequence, locks movement and defers gameplay changes")
	var standing_eye: Vector3 = game.player.camera.global_position
	var pillow: Transform3D = rooms.rest_camera_pose(1.0)
	var prior_eye := standing_eye
	for i in range(1,23):
		game._tick_bunk_rest(.05)
		var eye: Vector3 = game.player.camera.global_position
		var trace := PhysicsRayQueryParameters3D.create(prior_eye,eye,1,[game.player.get_rid()])
		expect(game.player.get_world_3d().direct_space_state.intersect_ray(trace).is_empty(),
			"the animated eye does not pass through the bed or nearby collision")
		prior_eye = eye
	expect(prior_eye.distance_to(pillow.origin)<.035 and prior_eye.distance_to(standing_eye)>2.0
		and (-game.player.camera.global_basis.z).dot(-pillow.basis.z)>.99,
		"the first-person eye actually reaches the pillow and reclines toward the ceiling")
	expect(game.player.global_position==near_bed and not game._bunk_rest_applied,
		"the scene keeps standing collision in place and does not commit before blackout")
	game._tick_bunk_rest(game.BUNK_COMMIT_SECONDS-1.10+.02)
	expect(is_equal_approx(float(game._bunk_eyelids.material.get_shader_parameter(&"closure")),1.0),
		"time and encounters change only with the screen fully closed")
	expect(not world._defeated.has("1000:1") and world._defeated.has("%d:0"%World.COMMANDER_ID) and world._secured.has(0),
		"rest refreshes regular enemies and leaves commander victories and relays intact")
	expect(is_equal_approx(game.arena._basin_cycle_phase,19.0/24.0) and game.arena.basin_rest_target()=="DAWN",
		"pressing actual interact skips to dusk")
	game._input(interact)
	expect(is_equal_approx(game.arena._basin_cycle_phase,19.0/24.0),"a second press during rest can't skip again")
	game._tick_bunk_rest(game.BUNK_REST_SECONDS)
	expect(not game._bunk_eyelids.visible and not game.player._finisher_locked and game.hud.visible,
		"eyes reopen and normal controls and HUD return")
	game._input(interact)
	game._tick_bunk_rest(game.BUNK_REST_SECONDS)
	expect(is_equal_approx(game.arena._basin_cycle_phase,7.0/24.0) and game.player.global_position==near_bed,
		"resting at night skips to dawn without teleporting the player")
	var at_map := Vector2(2015,2920)
	var at: Vector3 = world._world(at_map,world._rendered_height(at_map))
	world.update_view(at,false)
	game.player.relocate_player(at)
	await ticks(25)
	var id := &"fauna_pause_fixture"
	var habitat: Vector3 = at+Vector3(10,0,-5)
	habitat.y = world._rendered_height(world._map(habitat))+.03
	game.wildlife._spawn({"id":id,"species":2},habitat)
	await ticks(50)
	var animal: CharacterBody3D = game.wildlife._live[id]
	var before: Transform3D = animal.global_transform
	var phase: float = animal._phase
	var count: int = game.wildlife._live.size()
	var sky: float = game.arena._basin_clock
	var wind: float = game.arena._environment_motion_seconds
	game._pause(false)
	await ticks(65)
	expect(animal.global_transform.is_equal_approx(before) and is_equal_approx(animal._phase,phase),
		"real pause keeps both wildlife body and gait at the same moment")
	expect(game.arena._basin_clock==sky and game.arena._environment_motion_seconds==wind,
		"pause holds both sky and wind/water on their exact previous frame")
	expect(game.wildlife._live.size()==count,"pause does not stream in or remove wildlife")
	game._start(true)
	game._apply_capture_state(1.0,true)
	await ticks(35)
	expect(not is_equal_approx(animal._phase,phase),"Resume continues the animal animation")
	expect(not is_equal_approx(game.arena._basin_clock,sky) and game.arena._environment_motion_seconds>wind,
		"resume advances the sky and shared wind/water phase again")
	sky = game.arena._basin_clock
	wind = game.arena._environment_motion_seconds
	phase = animal._phase
	before = animal.global_transform
	game._playtest.set_enabled(true)
	game._begin_playtest_marker()
	game._tick_playtest_marker_hold(game._playtest_marker_pressed+game.MARKER_HOLD_MS)
	await ticks(35)
	expect(game._playtest_marker_editor.visible and animal.global_transform.is_equal_approx(before) and is_equal_approx(animal._phase,phase),
		"the description editor also freezes wildlife while gameplay is suspended")
	expect(game.arena._basin_clock==sky and game.arena._environment_motion_seconds==wind,
		"the description editor also holds the sky and wind/water phase")
	game._finish_playtest_marker("Pause fixture",true)
	await ticks(20)
	expect(not is_equal_approx(animal._phase,phase),"closing the description resumes wildlife")
	expect(not is_equal_approx(game.arena._basin_clock,sky) and game.arena._environment_motion_seconds>wind,
		"leaving the description editor resumes the sky and environment phase")
	game.queue_free()
	if failures==0:
		print("CRACKSHOT WILDLIFE PAUSE PASS: real pause, resume, and marked note editor preserve wildlife state")
	quit(0 if failures==0 else 1)
