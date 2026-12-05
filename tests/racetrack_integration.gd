extends SceneTree
const Game := preload("res://main.tscn")
const Arena := preload("res://scripts/arena.gd")
const Deck := preload("res://scripts/meridian_racetrack.gd")
const Store := preload("res://scripts/campaign_save.gd")
const FILE := "user://qa_ft39_track.cfg"
var misses := 0

func _initialize() -> void:
	call_deferred("_run")

func check(value: bool,note: String) -> void:
	if not value:
		misses+=1
		printerr("RACETRACK GAME FAIL: ",note)

func tap(game: Node,key: Key) -> void:
	var pressed := InputEventKey.new()
	pressed.physical_keycode = key
	pressed.pressed = true
	game._input(pressed)

func settle(frames: int) -> void:
	for i in frames:
		await physics_frame

func _run() -> void:
	for suffix: String in ["",".previous",".pending"]:
		DirAccess.remove_absolute(FILE+suffix)
	var game := Game.instantiate()
	game.campaign_save_path=FILE
	game.reward_save_path="user://qa_ft39_track_rewards.cfg"
	root.add_child(game)
	await process_frame
	game.play_button.pressed.emit()
	await settle(5)
	var base: Node3D = game.arena.open_world.base
	var bike: CharacterBody3D = game.player
	var lower := base.to_global(Deck.LOWER+Vector3.UP*.12)
	var upper := base.to_global(Deck.UPPER+Vector3.UP*.12)
	game.player.relocate_player(lower)
	await settle(12)
	game._sync_zone()
	check(game.current_range==Arena.RangeId.ATRIUM and game._at_lift_station(),"marked lower lift is available in the atrium")
	game._tick_lift_hint(.3)
	check(game.lift_hint.text.begins_with("X /"),"the approach shows the keyboard lift action")
	tap(game,KEY_X)
	await settle(55)
	check(base.racetrack_lift_in_transit() and bike.global_position.y>lower.y+.6,"X physically carries the player up")
	var last_mix: float = game.arena.surface_portal_light_mix(bike.global_position,game.current_range)
	var last_ambient: float = game.arena._atmosphere.ambient_light_energy
	var max_mix_change := 0.0
	var max_ambient_change := 0.0
	var no_sky_flash := true
	for frame in 180:
		await settle(1)
		game._sync_zone()
		var mix: float = game.arena._applied_outdoor_mix
		var ambient: float = game.arena._atmosphere.ambient_light_energy
		max_mix_change = maxf(max_mix_change,absf(mix-last_mix))
		max_ambient_change = maxf(max_ambient_change,absf(ambient-last_ambient))
		last_mix = mix
		last_ambient = ambient
		no_sky_flash = no_sky_flash and game.arena._atmosphere.reflected_light_source==Environment.REFLECTION_SOURCE_DISABLED
	check(max_mix_change<.017 and max_ambient_change<.015 and no_sky_flash,
		"real occupied lift does not snap ambient or sky reflections as zone IDs change")
	game._pause(false)
	await settle(120)
	check(not bike.active and not base.racetrack_lift_in_transit(),"paused rider is not reactivated by the elevator")
	check(bike.global_position.distance_to(upper)<.25,"rider arrives at the upper landing")
	var protected: float = base.skyway_view_light_mix(bike.global_position)
	var outside: float = base.skyway_view_light_mix(upper+Vector3(0,0,-5.1))
	check(protected<1.0 and protected>.99 and outside>protected,
		"upper threshold finishes matching daylight as the rider goes through the doorway")
	check((Store.read(FILE).position as Vector3).y<lower.y+1.0,"mid-lift pause never writes a checkpoint in the shaft")
	game.play_button.pressed.emit()
	await settle(12)
	game._sync_zone()
	check(game.current_range==Arena.RangeId.RACETRACK,"upper floor maps to the racetrack HUD")
	check(game.arena.zone_enemies(Arena.RangeId.RACETRACK).size()==8,"racetrack keeps eight separate spaced ramming stations")
	game.commander_rewards[&"motorcycle"]=true
	game._select_reward(&"motorcycle")
	tap(game,KEY_V)
	await settle(4)
	check(bike.motorcycle_active and game.bike_view.visible and not game.arsenal.active,"V mounts the equipped bike on the track and blocks weapons")
	tap(game,KEY_V)
	await settle(5)
	check(not bike.motorcycle_active and not game.bike_view.visible,"V dismounts on the track")
	tap(game,KEY_X)
	await settle(315)
	check(not base.racetrack_lift_in_transit() and bike.global_position.distance_to(lower)<.25,"X also brings the rider back to the lower floor")
	game.free()
	for suffix: String in ["",".previous",".pending"]:
		DirAccess.remove_absolute(FILE+suffix)
	if misses==0:
		print("CRACKSHOT RACETRACK GAME PASS: elevator controls and pause safety, safe checkpoint, track HUD and motorcycle mounting")
	quit(int(misses>0))
