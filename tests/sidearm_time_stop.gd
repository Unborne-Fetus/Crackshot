extends SceneTree

const RADIO_CATALOG := preload("res://scripts/field_radio_catalog.gd")
const FRONTIER_OUTPOSTS := preload("res://scripts/frontier_outposts.gd")
const GAME := preload("res://main.tscn")
const ARSENAL := preload("res://scripts/arsenal.gd")
const ARENA := preload("res://scripts/arena.gd")
const TIME_STOP := preload("res://scripts/sidearm_time_stop.gd")
const SAVE := preload("res://scripts/campaign_save.gd")
var failures := 0

class Witness extends StaticBody3D:
	var steps := 0
	var damage := 0.0
	func _physics_process(_delta: float) -> void:
		steps += 1
	func take_damage(amount: float) -> void:
		damage += amount

func _initialize() -> void:
	call_deferred("_run")

func check(value: bool, label: String) -> void:
	if not value:
		failures += 1
		printerr("CRACKSHOT SIDEARM TIME STOP FAIL: ",label)

func frames(count: int) -> void:
	for _i in count:
		await physics_frame

func _run() -> void:
	var game := GAME.instantiate()
	var profile := "user://qa_sidearm_time_stop_%d.run" % Time.get_ticks_usec()
	game.campaign_save_path = profile
	game.reward_save_path = profile + ".rewards"
	root.add_child(game)
	game._start(false)
	await frames(32)
	var arsenal := game.arsenal as ARSENAL
	var player: CharacterBody3D = game.player
	arsenal.select_weapon(2)
	await frames(12)
	var witness := Witness.new()
	witness.collision_layer = 2
	witness.collision_mask = 0
	var collider := CollisionShape3D.new()
	var box := BoxShape3D.new()
	box.size = Vector3(3.0,3.0,1.0)
	collider.shape = box
	witness.add_child(collider)
	game.arena.add_child(witness)
	var camera: Camera3D = player.get("camera")
	witness.global_position = camera.global_position-camera.global_basis.z*7.0
	await frames(3)
	var original_scale := Engine.time_scale
	var original_mode: int = game.arena.process_mode
	arsenal.super_charge = ARSENAL.SUPER_CHARGE_MAX
	check(arsenal.activate_super() and arsenal.get_status()["time_stop"],"earned sidearm Super starts Time Stop")
	await frames(3)
	var witness_steps := witness.steps
	var before := player.global_position
	Input.action_press(&"move_forward")
	await frames(12)
	Input.action_release(&"move_forward")
	check(player.global_position.distance_to(before)>.2 and player.is_on_floor(),"the player moves and stays on solid ground")
	check(witness.steps==witness_steps and Engine.time_scale==original_scale and not paused,
		"world physics stops without pausing the scene tree or global time")
	witness.global_position = camera.global_position-camera.global_basis.z*7.0
	await frames(2)
	var rounds: int = arsenal.magazines[2]
	check(rounds==6 and arsenal.fire_weapon() and is_equal_approx(witness.damage,31.0)
		and arsenal.magazines[2]==5 and witness.steps==witness_steps and arsenal.get_lock_points().is_empty(),
		"aimed manual round hits the frozen collider, uses ordinary ammo and does not auto-lock")
	await frames(16)
	check(arsenal.reload_weapon(),"ordinary reload is available while the world is stopped")
	await frames(48)
	check(arsenal.magazines[2]==5 and arsenal.get_status().reloading, "longer reload stays in progress through the close-up")
	await frames(76)
	check(arsenal.magazines[2]==6 and witness.steps==witness_steps,"reload finishes in player time only")
	arsenal.select_weapon(1)
	await frames(4)
	check(arsenal.slot==2 and witness.steps==witness_steps and arsenal.get_status()["time_stop"],
		"attempting to switch during Time Stop leaves the sidearm equipped and the world frozen")
	var remaining: float = arsenal.super_remaining
	game._pause(false)
	await frames(8)
	check(is_equal_approx(arsenal.super_remaining,remaining) and game.arena.process_mode==original_mode,
		"menu pause does not tick the Super or leave the world override latched")
	game._start(false)
	await frames(25)
	arsenal.tick_timers(arsenal.super_remaining+.02)
	await frames(4)
	check(not arsenal.get_status()["time_stop"] and game.arena.process_mode==original_mode and Engine.time_scale==original_scale,
		"expiry restores the original world mode and rate")
	await _check_weather_radio_hold(game,arsenal)
	await _check_held_salute(game,arsenal)
	_check_world_render_clocks(game)
	await _check_distant_basin(game,arsenal)
	await _check_marked_fort_surface_age(game,arsenal)
	await _check_outpost_empty_recall(game,arsenal)
	await _check_roof_retirement(game,arsenal)
	_check_removed_world_objects()
	game.free()
	SAVE.clear([profile,profile+".rewards"])
	if failures==0:
		print("CRACKSHOT SIDEARM TIME STOP PASS: frozen world, movement, ordinary aimed shots, reload, swapping, pause and expiry")
	quit(int(failures>0))

func _check_weather_radio_hold(game: Node, arsenal: ARSENAL) -> void:
	var weather: Node3D = game._basin_weather
	var eye: Vector3 = game.player.camera.global_position
	for _warm in 60:
		weather.tick(.1,eye,384.0,true,true)
	var phase: float = weather.phase
	var rain: float = weather.intensity
	var wet: float = weather.ground_wetness
	var rain_voice: AudioStreamPlayer = weather._rain_voice
	check(weather.visible and rain>.8 and is_instance_valid(weather._rain_voice),
		"the normal outdoor rain field and voice are active before freezing")
	arsenal.super_charge = ARSENAL.SUPER_CHARGE_MAX
	check(arsenal.activate_super(),"start Time Stop over an existing shower")
	game._sync_sidearm_time_stop()
	var radio: AudioStreamPlayer = game._utility_radio
	# Start the ordinary clear-weather transport using a bundled synthetic
	# loop as test audio. This exercises the live game's radio/sky logic
	# without depending on externally staged recordings.
	for i in RADIO_CATALOG.TRACKS.size():
		if RADIO_CATALOG.TRACKS[i][0]=="YMCA":
			radio.set("track_index",i)
			break
	radio.set("tuned",true)
	radio.stream = weather._rain_clip
	radio.play()
	game.arena.set_rain_overcast(.37)
	var overcast: float = game.arena._basin_overcast_target
	await frames(16)
	check(radio.call("rainbow_requested") and game._sidearm_time_stop.active,
		"the station has actually requested a change during gameplay freeze")
	check(weather.visible and is_equal_approx(weather.phase,phase)
		and is_equal_approx(weather.intensity,rain) and is_equal_approx(weather.ground_wetness,wet)
		and weather._rain_voice==rain_voice and rain_voice.stream_paused
		and is_equal_approx(game.arena._basin_overcast_target,overcast),
		"radio changes do not erase frozen rain, change its overcast, or discard the paused audio")
	arsenal.tick_timers(arsenal.super_remaining+.02)
	await frames(8)
	check(not game._sidearm_time_stop.active and not weather.visible and is_zero_approx(weather.intensity)
		and not weather._rain_voice.playing and is_zero_approx(game.arena._basin_overcast_target),
		"the ordinary party clears rain and overcast once time is moving again")
	radio.call("stop_station")
	await frames(3)


func _check_distant_basin(game: Node, arsenal: ARSENAL) -> void:
	# Let the normal terrain and encounter streamer activate an authored
	# outdoor band at a repeatable distance on both world layouts.
	var world: Node3D = game.arena.open_world
	var key: Vector2i = world.FRONTIER_BAND_CELLS.keys()[0]
	var roster: Array = world._frontier_patrol_for(key)
	var sockets: PackedVector2Array = roster[1]
	var site := sockets[0] + Vector2(65.0,0.0)
	game.player.relocate_player(world._world(site,world._rendered_height(site)+.17))
	game.arena.set_ai_active(true)
	await frames(95)
	check(game.current_range==ARENA.RangeId.WORLD and game.player.is_on_floor(),"reach the outdoor patrol on its real terrain")
	var patrol: CharacterBody3D
	for guard: CharacterBody3D in world.enemies:
		var gap: float = game.player.global_position.distance_to(guard.global_position)
		if guard.active and guard.enabled and gap>=50.0 and gap<=143.0:
			patrol = guard
			break
	check(is_instance_valid(patrol),"a real streamed patrol is already active at distance")
	if not is_instance_valid(patrol):
		return
	var warm_phase: float = patrol.phase
	await frames(18)
	check(not is_equal_approx(patrol.phase,warm_phase),"distant patrol is actually animating before the Super")
	var pin := site + Vector2(420.0,0.0)
	game.atlas.restore_pin({"map":pin})
	await frames(4)
	var beacon: MeshInstance3D = game._atlas_beacon
	check(is_instance_valid(beacon) and beacon.visible,"pin beacon is visible over 400 m away")
	var warm_clock: float = game.arena._environment_motion_seconds
	await frames(15)
	check(game.arena._environment_motion_seconds>warm_clock,"outdoor material clock advances first")
	arsenal.super_charge = ARSENAL.SUPER_CHARGE_MAX
	check(arsenal.activate_super(),"start Time Stop in the Basin")
	await frames(4)
	var frozen_clock: float = game.arena._environment_motion_seconds
	var frozen_pose: float = patrol.phase
	var frozen_at := patrol.global_position
	await frames(60)
	check(game._sidearm_time_stop.active and patrol.active and not patrol.can_process() and
		patrol.global_position.is_equal_approx(frozen_at) and is_equal_approx(patrol.phase,frozen_pose),
		"live distant patrol holds world transform and animation while stopped")
	check(is_equal_approx(game.arena._environment_motion_seconds,frozen_clock),"distant world materials hold their phase too")
	arsenal.tick_timers(arsenal.super_remaining+.02)
	await frames(17)
	check(patrol.can_process() and not is_equal_approx(patrol.phase,frozen_pose)
		and game.arena._environment_motion_seconds>frozen_clock,"distant actors and materials resume from the held state")

func _check_marked_fort_surface_age(game: Node, arsenal: ARSENAL) -> void:
	# Use the marked Basin street. Seed just before one of the wear
	# material's normal five-second updates to observe it during a Super.
	var world: Node3D = game.arena.open_world
	var marked: Vector2 = world._map(Vector3(-404.02,14.66,-6997.42))
	var site: Vector2 = marked-world.GHOSTLIGHT_WINDOWS_CENTER+world.site_map(world.GHOSTLIGHT_SITE)
	game.player.relocate_player(world._world(site,world._rendered_height(site)+.17))
	game.arena.set_ai_active(false)
	await frames(42)
	check(game.current_range==ARENA.RangeId.WORLD and game.player.is_on_floor() and world.fort_index_at(site)==world.GHOSTLIGHT_SITE,
		"the marked fort street is grounded and rendered")
	var age: RefCounted = game._surface_age
	var prev_seconds: float = age.seconds
	var prev_hub_seconds: float = age.hub_seconds
	age.restore(1799.5,1799.5)
	arsenal.super_charge = ARSENAL.SUPER_CHARGE_MAX
	check(arsenal.activate_super(),"start Time Stop shortly before the next fort material update")
	await frames(4)
	var held_seconds: float = age.seconds
	var held_factor: float = age.factor()
	var held_hub_seconds: float = age.hub_seconds
	await frames(60)
	check(game._sidearm_time_stop.active and is_equal_approx(age.seconds,held_seconds)
		and is_equal_approx(age.factor(),held_factor) and is_equal_approx(age.hub_seconds,held_hub_seconds),
		"the fort wear clock and visible material factor stay unchanged during Time Stop (%.3f to %.3f)"%[held_factor,age.factor()])
	arsenal.tick_timers(arsenal.super_remaining+.02)
	await frames(42)
	check(not game._sidearm_time_stop.active and age.seconds>held_seconds and age.factor()>held_factor,
		"the fort material progresses naturally after Time Stop")
	age.restore(prev_seconds,prev_hub_seconds)

func _check_outpost_empty_recall(game: Node, arsenal: ARSENAL) -> void:
	# Start an ordinary lower-dock recall with the cage parked upstairs.
	# Its tick is driven by Main, unlike the frozen actor physics above.
	var world: Node3D = game.arena.open_world
	var site: int = world.GHOSTLIGHT_SITE
	world._ensure_outpost_lift(site,true)
	var lift: Node3D = world._outpost_lift
	lift.abort()
	var apron := lift.to_global(Vector3(0,.2,-3.45))
	game.player.relocate_player(apron)
	world.update_view(apron,true)
	await frames(18)
	check(game.player.is_on_floor() and lift.prompt(game.player.global_position)=="Call command lift",
		"the actual Ghostlight outpost apron offers an empty-cage recall")
	if not game._use_command_lift() or not lift.transit() or lift.carrying():
		check(false,"normal interaction begins the call without boarding")
		return
	await frames(36)
	var warm_y: float = lift._cage.position.y
	check(warm_y<lift._rise-.15,"the empty cage actually descends before Time Stop")
	var far_point: Vector2 = world._map(apron)+Vector2(36,0)
	game.player.relocate_player(world._world(far_point,world._rendered_height(far_point)+.18))
	await frames(8)
	check(is_instance_valid(lift) and game.player.global_position.distance_to(lift.global_position)>30.0,
		"the active lift stays instantiated outside the immediate interaction distance")
	if not is_instance_valid(lift):
		return
	arsenal.super_charge = ARSENAL.SUPER_CHARGE_MAX
	check(arsenal.activate_super(),"start Time Stop while the distant empty lift is moving")
	game._sync_sidearm_time_stop()
	var held_y: float = lift._cage.position.y
	var held_elapsed: float = lift._elapsed
	await frames(64)
	check(game._sidearm_time_stop.active and is_equal_approx(lift._cage.position.y,held_y)
		and is_equal_approx(lift._elapsed,held_elapsed) and lift.transit() and not lift.carrying(),
		"both the empty cage and its trip clock hold throughout Time Stop")
	arsenal.tick_timers(arsenal.super_remaining+.02)
	await frames(42)
	check(not game._sidearm_time_stop.active and lift._cage.position.y<held_y-.2
		and lift._elapsed>held_elapsed,"the existing empty recall resumes without jumping phases")
	world._forget_outpost_lift()


func _check_roof_retirement(game: Node,arsenal: ARSENAL) -> void:
	var world: Node3D = game.arena.open_world
	var towers: Node3D = game.waypoint_towers
	var id: StringName = towers.GHOSTLIGHT
	if not world.legacy_overworld_structures:
		check(not towers._items.has(id), "retired Ghostlight relay stays absent in the live fortress layout")
		print("TIME STOP ROOF: retired relay absent in the live layout")
		return
	if not towers._items.has(id):
		check(false,"the explicit legacy fixture includes the Ghostlight relay")
		return
	var row: Dictionary = towers._items[id]
	towers.update_view(towers._center(row),true)
	var roof: Node3D = towers._roofs.get(id)
	check(is_instance_valid(roof),"the real Ghostlight roof loads")
	if not is_instance_valid(roof):
		return
	game.player.relocate_player(roof.to_global(Vector3(0,.20,31.2)))
	await frames(12)
	var started: bool = world.begin_relay_rooftop(roof,int(row.profile),float(row.health),func() -> void: pass)
	check(started,"open the actual Ghostlight rooftop encounter")
	if not started:
		return
	var guard: Node3D = world._commander
	guard.set("enabled",false)
	towers._defeated_pending[id] = true
	world.finish_relay_rooftop(roof.get_instance_id())
	check(not world.command_arena_active() and is_instance_valid(guard) and guard.visible
		and game.player.global_position.distance_to(guard.global_position)>35.0,"distant rooftop shell is visible after completion")
	arsenal.super_charge = ARSENAL.SUPER_CHARGE_MAX
	check(arsenal.activate_super(),"start Time Stop during the distant rooftop effect")
	game._sync_sidearm_time_stop()
	await frames(110)
	check(game._sidearm_time_stop.active and is_instance_valid(guard) and guard.visible and not guard.can_process(),
		"distant rooftop shell stays visible throughout stopped time")
	arsenal.tick_timers(arsenal.super_remaining+.02)
	await frames(18)
	check(not game._sidearm_time_stop.active and is_instance_valid(guard),"unfreezing resumes the remaining shell lifetime")
	await frames(94)
	var retired := not is_instance_valid(guard)
	check(retired,"shell still retires on the normal post-resume clock")
	if retired:
		print("TIME STOP ROOF: held and resumed the legacy relay shell")


func _check_removed_world_objects() -> void:
	var hold := TIME_STOP.new()
	var world := Node3D.new()
	root.add_child(world)
	var stable := StaticBody3D.new()
	var retired := RigidBody3D.new()
	var unload := Node3D.new()
	world.add_child(stable)
	world.add_child(retired)
	root.add_child(unload)
	hold.set_active(true,[world,unload])
	retired.free()
	unload.free()
	hold.set_active(false,[])
	check(stable.can_process() and stable.disable_mode==CollisionObject3D.DISABLE_MODE_REMOVE and
		hold._roots.is_empty() and hold._colliders.is_empty() and hold._rigid.is_empty(),
		"resume restores surviving objects and tolerates already unloaded tracked nodes")
	world.free()

func _check_world_render_clocks(game: Node) -> void:
	var ship: Node3D = game.arena.open_world.base
	var flame: ShaderMaterial = ship._materials[&"flame"]
	var shader_sources: Array[String] = [FRONTIER_OUTPOSTS.INDICATOR_CODE,flame.shader.code]
	for source: String in shader_sources:
		check(source.contains("global uniform float crackshot_basin_motion_seconds")
			and source.count("crackshot_basin_motion_seconds")>=2 and not source.contains("TIME"),
			"outpost indicators and ship plumes consume the world clock rather than renderer time")

func _check_held_salute(game: Node,arsenal: ARSENAL) -> void:
	var ship: Node3D = game.arena.open_world.base
	var flares: Array[MeshInstance3D] = []
	for display: Dictionary in ship._turrets:
		flares.append(display.sky_salute)
		display.beam.hide()
	check(flares.size()==2,"Providence 3 has its two normal decorative displays")
	if flares.size()!=2:
		return
	arsenal.super_charge = ARSENAL.SUPER_CHARGE_MAX
	check(arsenal.activate_super(),"start Time Stop while a real salute is about to hold")
	game._sync_sidearm_time_stop()
	# Present an ordinary cue on the real ship, independent of audio
	# transport timing. Now the regular game update owns its lifetime.
	ship._salute_number = 0
	ship.update_sentry_sky_salute(-1.0)
	ship.update_sentry_party(0.0,0.0)
	ship.update_sentry_sky_salute(.12)
	var left := flares[0].transform
	var right := flares[1].transform
	check(flares[0].visible and flares[1].visible,"the actual paired cue is visible before checking the hold")
	await frames(28)
	check(game._sidearm_time_stop.active and flares[0].visible and flares[1].visible
		and flares[0].transform.is_equal_approx(left) and flares[1].transform.is_equal_approx(right)
		and is_equal_approx(ship._salute_previous_age,.12),"paired flares hold instead of disappearing during Time Stop")
	arsenal.tick_timers(arsenal.super_remaining+.02)
	await frames(4)
	check(not flares[0].visible and not flares[1].visible,"after resume the idle radio clears both decorative flares")
