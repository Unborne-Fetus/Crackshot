extends SceneTree

const GAME := preload("res://main.tscn")
const ARENA := preload("res://scripts/arena.gd")

func _initialize() -> void:
	call_deferred("_run")

func _run() -> void:
	# Just under a second of ordinary dry weather is sufficient to prepare
	# the clip without creating a playing voice. A cold first shower is
	# no longer visible for 42 frames before the rain can make a sound.
	var dry_weather := preload("res://scripts/basin_weather.gd").new()
	root.add_child(dry_weather)
	for i in 48:
		dry_weather.tick(1.0/60.0,Vector3.ZERO,260.0,true,false)
	assert(not is_instance_valid(dry_weather._rain_voice),"dry prewarm does not allocate any voice")
	dry_weather.tick(0.25,Vector3.ZERO,350.0,true,false)
	assert(dry_weather.visible and is_instance_valid(dry_weather._rain_voice) and dry_weather._rain_voice.playing,"first natural shower starts the prepared rain stream on the same tick as the visual")
	# The same roof flag is driven by the actual tunnel geometry in the
	# tunnel_ambience suite. Keep visibility immediate, but gain continuous.
	dry_weather.tick(2.0,Vector3.ZERO,350.0,true,false)
	var rain_voice: AudioStreamPlayer = dry_weather._rain_voice
	var rain_clip := rain_voice.stream
	var full_volume := rain_voice.volume_db
	var ground_before: float = dry_weather.ground_wetness
	dry_weather.tick(.03,Vector3.ZERO,350.0,true,false,false,false,true)
	assert(not dry_weather.visible and rain_voice.playing and rain_voice.stream==rain_clip and
		rain_voice.volume_db<full_volume and rain_voice.volume_db>full_volume-5.0,
		"crossing under the bore roof hides drops immediately and fades rather than cutting the loop")
	var sheltered_volume := rain_voice.volume_db
	dry_weather.tick(.11,Vector3.ZERO,350.0,true,false,true,false,true)
	assert(rain_voice.stream_paused and rain_voice.volume_db==sheltered_volume,"report pause freezes an in-progress roof fade")
	dry_weather.tick(.015,Vector3.ZERO,350.0,true,false)
	assert(dry_weather.visible and not rain_voice.stream_paused and rain_voice.stream==rain_clip and
		rain_voice.volume_db>sheltered_volume and rain_voice.volume_db<full_volume,
		"briefly crossing back reverses the same voice's gain ramp without a hard restart")
	dry_weather.tick(.15,Vector3.ZERO,350.0,true,false,false,false,true)
	assert(not rain_voice.playing and not dry_weather.visible and dry_weather.ground_wetness>=ground_before,
		"full shelter silences the rain voice while exterior wetness continues")
	dry_weather.tick(.03,Vector3.ZERO,350.0,true,false)
	assert(rain_voice.playing and rain_voice.stream==rain_clip and rain_voice.volume_db<full_volume-6.0 and
		rain_voice.volume_db>full_volume-18.0,"emerging starts the same loop at reduced gain")
	dry_weather.tick(.12,Vector3.ZERO,350.0,true,false)
	assert(is_equal_approx(rain_voice.volume_db,full_volume),"normal outside rain settles to the exact original gain")
	dry_weather.queue_free()
	await process_frame
	var game := GAME.instantiate()
	var path := "user://pause-weather-%d" % Time.get_ticks_usec()
	game.campaign_save_path = path+".cfg"
	game.reward_save_path = path+"-rewards.cfg"
	game.audio_settings_path = path+"-audio.cfg"
	root.add_child(game)
	await process_frame
	game._start(false)
	var world: Node3D = game.arena.open_world
	var base: Vector3 = world.spawn_at_base()
	var place := Vector2(base.x+620.0,base.z+520.0)
	game.player.relocate_player(Vector3(place.x,world.height_at(place)+.04,place.y))
	game._apply_capture_state(1.0,true)
	game._sync_zone()
	assert(game.current_range==ARENA.RangeId.WORLD and game.arena._applied_outdoor_mix>.95)
	game.arena._basin_clock = 380.0
	game.arena._sync_basin_sky()
	var weather: Node3D = game._basin_weather
	weather.tick(2.0,game.player.camera.global_position,380.0,true,true)
	for i in 48:
		if is_instance_valid(weather._rain_voice) and weather._rain_voice.stream!=null:
			break
		weather.tick(.015,game.player.camera.global_position,380.0,true,true)
	assert(weather.visible and weather.intensity>.9 and weather._rain_voice.playing)
	game.arena.set_rain_overcast(weather.intensity)
	game.arena._sync_basin_sky()
	game._pause(false)
	var start := Vector4(weather.intensity,weather.ground_wetness,weather.phase,game.arena._basin_clock)
	var sky: Sky = game.arena._atmosphere.sky
	var overcast: float = game.arena._basin_overcast_target
	for i in 12:
		await process_frame
	var paused := Vector4(weather.intensity,weather.ground_wetness,weather.phase,game.arena._basin_clock)
	assert(start.is_equal_approx(paused) and weather.visible and weather._rain_voice.stream_paused,"real Pause keeps rain visible, preserves the exact sky clock, and suspends rain audio")
	assert(game.arena._atmosphere.sky==sky and is_equal_approx(game.arena._basin_overcast_target,overcast))
	game._start(false)
	# A first frame can precede capture confirmation; that frame cannot clear the shower.
	game._process(0.016)
	assert(weather.visible and weather.intensity>.9,"waiting for mouse capture doesn't reset the shower")
	game._apply_capture_state(1.0,true)
	for i in 3:
		await process_frame
	assert(weather.visible and weather.phase>start.z and not weather._rain_voice.stream_paused,"resume continues the existing shower")
	game._pause(false)
	game._return_to_title()
	for i in 4:
		await process_frame
	assert(not weather.visible and not weather._rain_voice.playing,"returning to the title clears scene-local weather")
	game.queue_free()
	await process_frame
	print("CRACKSHOT PAUSE WEATHER PASS: real pause, sky and rain continuity, and return to title cleanup")
	quit()
