extends SceneTree
const Game = preload("res://main.tscn")
const Quarters = preload("res://scripts/meridian_quarters.gd")
const World = preload("res://scripts/open_world.gd")
const TwinKeels = preload("res://scripts/meridian_twin_keels.gd")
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

func enter_pod(game: Node, rooms: Node3D, interact: InputEventKey) -> void:
	game._input(interact)
	for i in 160:
		rooms.tick_pod_door(.05)
		game._tick_bunk_entry(.05)
		if game._bunk_rest_choice.visible:
			break
		await physics_frame

func leave_pod(game: Node, rooms: Node3D) -> void:
	rooms.tick_pod_door(.6)
	if game._bunk_rest_elapsed>=0.0:
		game._tick_bunk_rest(0.0)
	for i in 120:
		if not game._bunk_modal_active():
			break
		game._tick_bunk_entry(.05)
		if game._bunk_modal_active():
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
	var near_bed := rooms.to_global(Vector3(Quarters.BED_X,Quarters.DECK_Y+.02,Quarters.WALL_Z-2.0))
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
	# Drive the actual modal sequence manually, rather than teleporting
	# into the booth or pressing X again. Physics frames settle collisions.
	game.set_process(false)
	game.set_physics_process(false)
	game.player.set_physics_process(false)
	game.arena.set_physics_process(false)
	await enter_pod(game,rooms,interact)
	var standing_spot: Vector3 = game.player.global_position
	expect(game._bunk_rest_choice.visible and rooms.pod_fully_closed() and rooms.inside_rest_pod(standing_spot),"one input physically enters the booth, faces the door and opens the rest choice")
	game._bunk_rest_choice.get_node("DUSK").pressed.emit()
	rooms.tick_pod_door(.6)
	expect(game._bunk_eyelids.visible and game.player._finisher_locked and not game.arsenal.active and world._defeated.has("1000:1"),
		"rest starts an eyes-close sequence, locks movement and defers gameplay changes")
	var standing_eye: Vector3 = game.player.camera.global_position
	for i in 22:
		game._tick_bunk_rest(.05)
	expect(game.player.camera.global_position.is_equal_approx(standing_eye),
		"upright rest keeps the actual first-person eye inside the booth")
	expect(game.player.global_position.is_equal_approx(standing_spot) and not game._bunk_rest_applied,
		"the scene keeps standing collision in place and does not commit before blackout")
	game._tick_bunk_rest(game.BUNK_COMMIT_SECONDS-1.10+.02)
	expect(is_equal_approx(float(game._bunk_eyelids.material.get_shader_parameter(&"closure")),1.0),
		"time and encounters change only with the screen fully closed")
	expect(not world._defeated.has("1000:1") and world._defeated.has("%d:0"%World.COMMANDER_ID) and world._secured.has(0),
		"rest refreshes regular enemies and leaves commander victories and relays intact")
	expect(is_equal_approx(game.arena._basin_cycle_phase,19.0/24.0) and game.arena.basin_rest_target()=="DAWN",
		"chosen dusk reaches exactly 19:00")
	game._tick_bunk_rest(2.05)
	await leave_pod(game,rooms)
	var exit_point: Vector3 = rooms.rest_exit_point(standing_spot)
	expect(not game._bunk_eyelids.visible and not game.player._finisher_locked and game.hud.visible and rooms.pod_fully_open() and game.player.global_position.distance_to(exit_point)<.045,
		"door reopens, player walks clear, and normal controls and HUD return")
	await enter_pod(game,rooms,interact)
	expect(game._bunk_rest_choice.visible,"player can repeat the full entry sequence from the exit point")
	game._bunk_rest_choice.get_node("DAWN").pressed.emit()
	rooms.tick_pod_door(.6)
	game._tick_bunk_rest(game.BUNK_REST_SECONDS)
	await leave_pod(game,rooms)
	expect(is_equal_approx(game.arena._basin_cycle_phase,7.0/24.0) and game.player.global_position.distance_to(exit_point)<.045,
		"choosing dawn skips to 07:00 and the player physically exits again")
	game.set_process(true)
	game.set_physics_process(true)
	game.player.set_physics_process(true)
	game.arena.set_physics_process(true)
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
	expect(game._utility_radio._suspended,"opening the report editor suspends radio transport")
	expect(game._playtest_marker_editor.visible and animal.global_transform.is_equal_approx(before) and is_equal_approx(animal._phase,phase),
		"the description editor also freezes wildlife while gameplay is suspended")
	expect(game.arena._basin_clock==sky and game.arena._environment_motion_seconds==wind,
		"the description editor also holds the sky and wind/water phase")
	game._finish_playtest_marker("Pause fixture",true)
	await ticks(20)
	expect(not game._utility_radio._suspended,"closing the report editor resumes radio transport")
	expect(not is_equal_approx(animal._phase,phase),"closing the description resumes wildlife")
	expect(not is_equal_approx(game.arena._basin_clock,sky) and game.arena._environment_motion_seconds>wind,
		"leaving the description editor resumes the sky and environment phase")
	# A mark made while riding must retain the original snapshot even though
	# the paused actor is transported by the car while the editor is open.
	var track: Node3D = world.base._racetrack
	game.player.relocate_player(track.to_global(TwinKeels.LIFT_BOTTOM+Vector3.UP*.1))
	await ticks(14)
	expect(world.base.call_racetrack_lift(game.player) and track.in_transit(),"live actor boards the elevator")
	await ticks(45)
	game._playtest.set_enabled(false)
	game._playtest.set_enabled(true)
	game._begin_playtest_marker()
	var marked_ms: int = game._playtest_marker_pressed
	expect(marked_ms>=0,"a moving elevator accepts a fresh marker")
	game._tick_playtest_marker_hold(marked_ms+game.MARKER_HOLD_MS)
	var mark_position: Vector3 = game.player.global_position
	var lift_position: Vector3 = track._lift.position
	await ticks(30)
	expect(game._playtest_marker_editor.visible and not game.player.active,"held marker opens the editor in transit")
	expect(track._lift.position.y>lift_position.y and game.player.global_position.y>mark_position.y,
		"editor-suspended passenger remains with the moving car")
	game._finish_playtest_marker("Elevator note fixture",true)
	expect(game.player.active and not game._playtest_marker_editor.visible
		and game._playtest._important_notes.values().has("Elevator note fixture"),
		"described elevator marker is retained and movement resumes")
	await ticks(300)
	expect(not track.in_transit() and game.player.active
		and absf(track.to_local(game.player.global_position).y-TwinKeels.LIFT_TOP.y)<.25,
		"ride completes normally after a described mark")
	game.queue_free()
	if failures==0:
		print("CRACKSHOT WILDLIFE PAUSE PASS: real pause, resume, marked note editor, and elevator description lifecycle")
	quit(0 if failures==0 else 1)
