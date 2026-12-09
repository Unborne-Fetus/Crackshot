extends SceneTree
const Game := preload("res://main.tscn")
const Arena := preload("res://scripts/arena.gd")
const Store := preload("res://scripts/campaign_save.gd")
const Sounds := preload("res://scripts/field_audio.gd")
const Ambience := preload("res://scripts/world_ambience.gd")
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

func _bed_audible(bed: Ambience, scene: int, minimum: float) -> bool:
	for lane: Dictionary in bed._lanes:
		if lane.scene==scene and lane.voice.playing and lane.voice.stream==bed._clips.get(scene) and lane.gain>minimum:
			return true
	return false

func _roof_contact(player: CharacterBody3D) -> Object:
	var eye: Vector3 = player.camera.global_position
	var cast := PhysicsRayQueryParameters3D.create(eye,eye+Vector3.UP*36.0,1,[player.get_rid()])
	return player.get_world_3d().direct_space_state.intersect_ray(cast).get("collider")

func _track_walk_bed(game: Node3D, hub: Node3D, bed: Ambience, towards_cover: bool) -> void:
	var player: CharacterBody3D = game.player
	player.rotation.y=hub.global_rotation.y
	var action := &"move_right" if towards_cover else &"move_left"
	var target := -56.0 if towards_cover else -69.0
	var overlap_ticks := 0
	var audible := true
	var walking := true
	var settle_ticks := 0
	Input.action_press(action)
	for i in 225:
		await physics_frame
		var outside := _bed_audible(bed,Ambience.Zone.BASIN,.16)
		var indoor := _bed_audible(bed,Ambience.Zone.INTERIOR,.16)
		audible=audible and (outside or indoor)
		overlap_ticks+=int(outside and indoor)
		var x: float = hub.to_local(player.global_position).x
		if walking and ((x>=target if towards_cover else x<=target) or i>=179):
			Input.action_release(action)
			walking=false
		if not walking:
			settle_ticks+=1
			# Include cold indoor preparation after movement stops: the old
			# ambience must carry until the new voice actually starts.
			if settle_ticks>=45:
				break
	Input.action_release(action)
	print("TRACK PORTAL MIX: towards cover=",towards_cover,", overlap ticks=",overlap_ticks,", uninterrupted=",audible)
	check(overlap_ticks>0 and audible,"walking the open portal crossfades two live voices rather than dropping the old bed")
	check(player.is_on_floor() and game.current_range==Arena.RangeId.RACETRACK,"walking the portal stays grounded in the actual track zone")

func _check_track_ambience(game: Node3D, hub: Node3D) -> void:
	if not is_instance_valid(game.ambience):
		game.ambience=Ambience.new()
		game.add_child(game.ambience)
	var bed: Ambience = game.ambience
	var rider: CharacterBody3D = game.player
	var dome: StaticBody3D = hub._track_dome_body
	var approach: Vector3 = hub.to_global(Vector3(-71.0,hub.TRACK_Y+.1,0.0))
	rider.relocate_player(approach)
	game._sync_zone()
	await settle(60)
	check(_roof_contact(rider)!=dome and _bed_audible(bed,Ambience.Zone.BASIN,.98),"uncovered approach still plays original Basin wind")
	await _track_walk_bed(game,hub,bed,true)
	print("TRACK AMBIENCE: roof=",_roof_contact(rider)==dome,", lane=",bed._audible_scene,", outside gain present=",_bed_audible(bed,Ambience.Zone.BASIN,.98))
	check(_roof_contact(rider)==dome and _bed_audible(bed,Ambience.Zone.INTERIOR,.98)
		and not _bed_audible(bed,Ambience.Zone.BASIN,0.0),"closed glazed roof uses the indoor loop, not outside Basin wind")
	# Temporarily drive just the ordinary mixer entry point: main's show
	# clock otherwise closes the manually retracted roof on the next tick.
	# No song/score is started just to supply an open collision state.
	game.set_process(false)
	hub._update_track_dome(1.0)
	game._tick_world_ambience(false)
	await settle(60)
	check(_roof_contact(rider)!=dome and _bed_audible(bed,Ambience.Zone.BASIN,.98),"retracted canopy at the same physical lane restores full Basin wind")
	hub._update_track_dome(0.0)
	game.set_process(true)
	await settle(60)
	check(_roof_contact(rider)==dome and _bed_audible(bed,Ambience.Zone.INTERIOR,.98),"reclosing the same canopy restores the indoor loop")
	game._jukebox_ambience=Ambience.Zone.BASIN
	await settle(60)
	check(_bed_audible(bed,Ambience.Zone.BASIN,.98),"explicit environmental selection still overrides the indoor automatic bed")
	var selected_voice: AudioStreamPlayer
	for lane: Dictionary in bed._lanes:
		if lane.scene==Ambience.Zone.BASIN and lane.voice.playing:
			selected_voice=lane.voice
	game._playtest.set_enabled(true)
	game._begin_playtest_marker()
	var marked: int = game._playtest_marker_pressed
	game._tick_playtest_marker_hold(marked+game.MARKER_HOLD_MS)
	await settle(4)
	check(game._playtest_marker_editor.visible and is_instance_valid(selected_voice) and selected_voice.stream_paused,
		"the normal report editor freezes the already-active environmental voice")
	game._finish_playtest_marker("",true,true)
	game._playtest.set_enabled(false)
	game._jukebox_ambience=-1
	await settle(60)
	check(_bed_audible(bed,Ambience.Zone.INTERIOR,.98),"closing the report restores the correct automatic bed")
	await _track_walk_bed(game,hub,bed,false)
	check(_roof_contact(rider)!=dome and _bed_audible(bed,Ambience.Zone.BASIN,.98)
		and not _bed_audible(bed,Ambience.Zone.INTERIOR,0.0),"returning to the real uncovered apron restores only Basin wind")

func _run() -> void:
	var file := "user://qa_twin_keel_ride_%d.cfg" % Time.get_ticks_usec()
	var game := Game.instantiate()
	game.campaign_save_path=file
	game.reward_save_path=file+".rewards"
	root.add_child(game)
	await process_frame
	game.play_button.pressed.emit()
	game._apply_capture_state(1.0,true)
	await settle(5)
	var base: Node3D = game.arena.open_world.base
	var hub: Node3D = base._new_hub
	var rider: CharacterBody3D = game.player
	var carriage := hub.get_node("PortGlassLift/LiftCar") as AnimatableBody3D
	var audio_ticks: Array[bool] = []
	Sounds.allow_headless_preview=true
	hub.lift_arrived.connect(func(top: bool) -> void:
		var cue := carriage.get_node_or_null(^"lift_arrived") as AudioStreamPlayer3D
		if is_instance_valid(cue) and cue.bus==&"SFX" and not cue.stream.data.is_empty() and is_equal_approx(cue.max_distance,13.0):
			audio_ticks.append(top))
	var boarding := Vector3(-88.65,11.10,.50)
	var lower := hub.to_global(boarding)
	rider.relocate_player(lower)
	await settle(12)
	game._sync_zone()
	check(game.current_range==Arena.RangeId.ATRIUM and game._at_lift_station() and rider.is_on_floor(),
		"marked lower lift is a grounded, available atrium boarding point")
	game._tick_lift_hint(.3)
	var lower_prompt: String = base.racetrack_lift_prompt(rider.global_position)
	check(game.lift_hint.visible and lower_prompt.begins_with("Ride ")
		and game.lift_hint.text=="[ X ]   "+lower_prompt,"the approach renders the keyboard X glyph and actual lower lift action")
	var initial_health: float = rider.health
	var local_start := carriage.to_local(rider.global_position)
	tap(game,KEY_X)
	await settle(55)
	check(base.racetrack_lift_in_transit() and rider.global_position.y>lower.y+.6,
		"X physically carries the player up")
	check(audio_ticks.is_empty(),"lift does not chime during closed transit")
	game._touch_map_button()
	check(not game.atlas.visible,"touch Map cannot start travel in a moving lift")
	check(game.arsenal.active and game.arsenal.inspect_weapon(),
		"normal held equipment can be inspected in the moving lift")
	rider.rotation.y = hub.global_rotation.y
	Input.action_press(&"move_right")
	Input.action_press(&"move_back")
	Input.action_press(&"jump")
	await settle(23)
	Input.action_release(&"move_right")
	Input.action_release(&"move_back")
	Input.action_release(&"jump")
	var walked_offset:=carriage.to_local(rider.global_position)
	var expected_step:float=hub.LIFT_WALK_SPEED*23.0/60.0/sqrt(2.0)
	var moved:=walked_offset-local_start
	check(rider.active and absf(moved.x-expected_step)<.16 and absf(moved.z-expected_step)<.16
		and absf(walked_offset.y-.29)<.04 and absf(walked_offset.x)<=hub.LIFT_WALK_LIMIT.x
		and absf(walked_offset.z)<=hub.LIFT_WALK_LIMIT.y,
		"diagonal input walks inside the cabin while jump cannot lift the passenger off the floor")
	# A description can be opened on a moving lift without stopping
	# or teleporting the carriage. The original report sample stays intact.
	game._playtest.set_enabled(true)
	game._begin_playtest_marker()
	var marked:int=game._playtest_marker_pressed
	var before_editor_y:float=rider.global_position.y
	var editor_offset:=carriage.to_local(rider.global_position)
	game._tick_playtest_marker_hold(marked+game.MARKER_HOLD_MS)
	check(marked>=0 and game._playtest_marker_editor.visible and game._playtest_marker_lift_view and not rider.active,"moving lift opens report editor without active input")
	var last_editor_y:=before_editor_y
	var smooth_ride:=true
	var last_step:=Engine.get_physics_frames()
	for frame in 12:
		# A display frame can contain multiple physics ticks. Pair this
		# distance bound with one actual physics tick, not a render frame.
		await physics_frame
		var step:=Engine.get_physics_frames()
		var y:float=rider.global_position.y
		smooth_ride=smooth_ride and step==last_step+1 and y>=last_editor_y-.005 and y-last_editor_y<.20
		last_editor_y=y
		last_step=step
	check(smooth_ride and rider.global_position.y>before_editor_y+.2 and carriage.to_local(rider.global_position).distance_to(editor_offset)<.05,"description editor preserves continuous lift motion and rider offset")
	check(game._playtest.pending_important(marked),"original mark remains pending while carriage moves")
	game._finish_playtest_marker("",true,true)
	check(not game._playtest_marker_editor.visible and rider.active and not game._playtest_marker_lift_view,"closing editor restores controls without relocating rider")
	game._playtest.set_enabled(false)
	var before_pause := carriage.to_local(rider.global_position)
	var before_y := rider.global_position.y
	game._pause(false)
	await settle(16)
	check(not rider.active and rider.global_position.y>before_y+.30
		and carriage.to_local(rider.global_position).distance_to(before_pause)<.05,
		"pausing preserves safe offset while the lift continues")
	var saved: Dictionary = Store.read(file)
	check(not saved.is_empty() and (saved.position as Vector3).y<lower.y+1.0,
		"mid-ride pause doesn't save a checkpoint suspended in the shaft")
	game.play_button.pressed.emit()
	await settle(7)
	check(rider.active and base.racetrack_lift_in_transit(),"resuming re-enables the rider without moving them off the platform")
	game._sync_zone()
	var last_mix: float = game.arena._applied_outdoor_mix
	var last_ambient: float = game.arena._atmosphere.ambient_light_energy
	var max_mix_change := 0.0
	var max_ambient_change := 0.0
	var no_sky_flash := true
	for frame in 98:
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
		"occupied lift preserves a gradual ambient and reflection transition")
	game._pause(false)
	await settle(60)
	check(not rider.active and not base.racetrack_lift_in_transit(),"docking does not reactivate a paused rider")
	check(carriage.to_local(rider.global_position).distance_to(walked_offset)<.08
		and absf(hub.to_local(rider.global_position).y-hub.TRACK_Y)<.12
		and is_equal_approx(rider.health,initial_health),
		"upper arrival preserves the new walking offset, floor datum and health")
	check(audio_ticks==[true],"upper doors-open arrival plays one local SFX cue")
	game.play_button.pressed.emit()
	game._apply_capture_state(1.0,true)
	await settle(12)
	game._sync_zone()
	check(game.current_range==Arena.RangeId.RACETRACK and rider.is_on_floor(),"the grounded upper floor has the racetrack HUD")
	check(game.arena.zone_enemies(Arena.RangeId.RACETRACK).size()==8,"eight separate ramming stations remain")
	game.commander_rewards[&"motorcycle"]=true
	game._select_reward(&"motorcycle")
	tap(game,KEY_V)
	await settle(4)
	check(not rider.motorcycle_active and not game.bike_view.visible,"cannot mount on the docked lift")
	var upper_on_car := rider.global_position
	rider.rotation.y = hub.global_rotation.y
	Input.action_press(&"move_right")
	var grounded := true
	for i in 140:
		await settle(1)
		grounded = grounded and rider.is_on_floor()
		if hub.to_local(rider.global_position).x> -77.5:
			break
	Input.action_release(&"move_right")
	await settle(3)
	game._sync_zone()
	check(grounded and hub.to_local(rider.global_position).x>-78.4 and
		game.current_range==Arena.RangeId.RACETRACK and not game._at_lift_station(),
		"normal movement resumes after docking and crosses the real upper seam onto the open apron")
	tap(game,KEY_V)
	await settle(4)
	check(rider.motorcycle_active and game.bike_view.visible and not game.arsenal.active,
		"V mounts on the racetrack and blocks held equipment")
	# Exercise the actual input transition before braking or a physics tick
	# can obscure the retained world velocity.
	var pre_exit_velocity:=Vector3(18.0,0.0,-24.0)
	rider.velocity=pre_exit_velocity
	tap(game,KEY_V)
	check(not rider.motorcycle_active and rider.velocity.is_equal_approx(pre_exit_velocity*.5),
		"manual dismount retains exactly half the incoming travel vector")
	await settle(5)
	check(not rider.motorcycle_active,"V dismounts the motorcycle")
	await settle(24)
	check(not game.bike_view.visible and game.bike_view._assembly.scale.is_equal_approx(Vector3.ONE),
		"motorcycle reveal resets after dismount")
	await _check_track_ambience(game,hub)
	rider.relocate_player(upper_on_car+Vector3.UP*.04)
	await settle(12)
	game._sync_zone()
	var descending_offset:=carriage.to_local(rider.global_position)
	tap(game,KEY_X)
	await settle(90)
	Input.action_press(&"jump")
	await settle(10)
	Input.action_release(&"jump")
	check(base.racetrack_lift_in_transit() and carriage.to_local(rider.global_position).distance_to(descending_offset)<.12,
		"jumping during descent cannot eject or move the passenger from their new boarding offset")
	await settle(155)
	game._sync_zone()
	check(not base.racetrack_lift_in_transit() and carriage.to_local(rider.global_position).distance_to(descending_offset)<.12
		and absf(hub.to_local(rider.global_position).y-hub.DECK_Y)<.12
		and is_equal_approx(rider.health,initial_health)
		and game.current_range==Arena.RangeId.ATRIUM and rider.is_on_floor(),
		"X returns the rider safely to the lower floor with their new offset and health")
	check(audio_ticks==[true,false],"lower doors-open arrival plays one local SFX cue")
	# Call an empty car from below, then put the actual controller behind the
	# gate (e.g. after entering by another side). The stationary lower deck
	# must not be used to push a capsule through the hull.
	var waiting := hub.to_global(Vector3(-81.20,11.10,0))
	rider.relocate_player(waiting)
	await settle(10)
	await hub.call_lift(true)
	await settle(5)
	tap(game,KEY_X)
	await settle(55)
	var before_hold_audio:=audio_ticks.size()
	rider.relocate_player(lower)
	await settle(185)
	var held_car_y := carriage.global_position.y
	var capsule_node := rider.get_node("BodyCapsule") as CollisionShape3D
	var head_y := capsule_node.global_position.y + (capsule_node.shape as CapsuleShape3D).height*.5
	check(base.racetrack_lift_in_transit() and held_car_y-.24>head_y+.05,
		"an empty descending lift holds before its underside reaches the player")
	check(rider.is_on_floor() and rider.global_position.distance_to(lower)<.30
		and is_equal_approx(initial_health,rider.health) and hub.prompt(rider.global_position)=="Clear the elevator bay",
		"obstruction stays grounded and unharmed with a clear lift prompt")
	await settle(20)
	check(is_equal_approx(held_car_y,carriage.global_position.y) and not hub._lower_warning.visible,
		"lift waits while the sweep remains occupied and leaves the escape gate open")
	check(audio_ticks.size()==before_hold_audio,"obstructed lift does not signal a clear arrival")
	rider.rotation.y = hub.global_rotation.y
	Input.action_press(&"move_right")
	for i in 100:
		await settle(1)
		if hub.to_local(rider.global_position).x>-81.6:
			break
	Input.action_release(&"move_right")
	await settle(80)
	check(hub.to_local(rider.global_position).x>-81.8 and not base.racetrack_lift_in_transit()
		and absf(carriage.global_position.y-lower.y+.34)<.15,
		"player can walk out and the lift returns to the atrium automatically")
	check(audio_ticks.size()==before_hold_audio+1 and not audio_ticks[-1],"clearing the bay plays a cue only after the delayed doors reopen")
	# Exercise the current carrier's actual arrival zone with an already
	# mounted controller. Reposition without simulating a long Basin ride.
	var ramp_at:=hub.to_global(Vector3(91.0,hub.DECK_Y+.10,96.5))
	rider.relocate_player(ramp_at)
	game.current_range=Arena.RangeId.WORLD
	game._hub_gear_override=false
	game._select_reward(&"motorcycle")
	rider._set_motorcycle_active(true)
	game._tick_bike_view(.016)
	check(game.arena.zone_at(ramp_at)==Arena.RangeId.EXTERIOR and rider.motorcycle_active and game._bike_visual_active,
		"arrival fixture starts mounted in the actual ramp footprint")
	game._sync_zone()
	game._tick_bike_view(.016)
	check(game.current_range==Arena.RangeId.EXTERIOR and not rider.motorcycle_active and not game._bike_visual_active,
		"entering the arrival ramp starts the existing motorcycle dismount transition")
	game._sync_zone()
	check(not rider.motorcycle_active,"the same ramp zone does not remount the rider")
	Sounds.allow_headless_preview=false
	game.free()
	Store.clear([file,file+".rewards"])
	if misses==0:
		print("CRACKSHOT RACETRACK GAME PASS: actual Twin Keels elevator controls, supported landings, clear swept descent, pause and checkpoint safety, lighting, and motorcycle mounting")
	quit(int(misses>0))
