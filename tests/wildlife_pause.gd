extends SceneTree
const Game = preload("res://main.tscn")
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
	game._pause(false)
	await ticks(65)
	expect(animal.global_transform.is_equal_approx(before) and is_equal_approx(animal._phase,phase),
		"real pause keeps both wildlife body and gait at the same moment")
	expect(game.wildlife._live.size()==count,"pause does not stream in or remove wildlife")
	game._start(true)
	game._apply_capture_state(1.0,true)
	await ticks(35)
	expect(not is_equal_approx(animal._phase,phase),"Resume continues the animal animation")
	phase = animal._phase
	before = animal.global_transform
	game._playtest.set_enabled(true)
	game._begin_playtest_marker()
	game._tick_playtest_marker_hold(game._playtest_marker_pressed+game.MARKER_HOLD_MS)
	await ticks(35)
	expect(game._playtest_marker_editor.visible and animal.global_transform.is_equal_approx(before) and is_equal_approx(animal._phase,phase),
		"the description editor also freezes wildlife while gameplay is suspended")
	game._finish_playtest_marker("Pause fixture",true)
	await ticks(20)
	expect(not is_equal_approx(animal._phase,phase),"closing the description resumes wildlife")
	game.queue_free()
	if failures==0:
		print("CRACKSHOT WILDLIFE PAUSE PASS: real pause, resume, and marked note editor preserve wildlife state")
	quit(0 if failures==0 else 1)
