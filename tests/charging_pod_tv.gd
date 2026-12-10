extends SceneTree
const Game := preload("res://main.tscn")
const Player := preload("res://scripts/player.gd")
const TV := preload("res://scripts/charging_pod_tv.gd")
var failed := 0

func _initialize() -> void:
	call_deferred("_run")

func _check(ok: bool, detail: String) -> void:
	if not ok:
		printerr("CHARGING POD TV FAIL: ",detail)
		failed += 1

func _run() -> void:
	var game := Game.instantiate()
	game.campaign_save_path = "user://tv-pause-qa-%d.cfg"%OS.get_process_id()
	game.reward_save_path = game.campaign_save_path+".rewards"
	root.add_child(game)
	await process_frame
	var quarters: Node3D = game._crew_quarters()
	var bunk := quarters.get_node("CrewBunk") as Node3D
	game._start(false)
	game._apply_capture_state(1.,true)
	game.player.relocate_player(bunk.to_global(Vector3(1.4,.08,-1.59)))
	game.player.set_physics_process(false)
	var television := bunk.get_node_or_null("ExteriorTelevision") as Node3D
	_check(television!=null,"real charging pod has the exterior TV")
	if television==null:
		quit(1)
		return
	_check(television.position.x>1.2 and television.has_node("PodWallMount"),"outside housing with a flush wall mount")
	var body := television.get_node("CabinetBody") as StaticBody3D
	var profiles: Array[Node] = television.find_children("*","CollisionObject3D",true,false)
	_check(profiles.size()==1 and profiles[0]==body,"only the CRT cabinet has collision")
	quarters.set_pod_open(true)
	await physics_frame
	await physics_frame
	var space := root.world_3d.direct_space_state
	var cabinet_ray := PhysicsRayQueryParameters3D.create(television.to_global(Vector3(0,0,-.28)),television.to_global(Vector3(0,0,.09)))
	_check(space.intersect_ray(cabinet_ray).get("collider")==body,"the solid follows the TV case on approach")
	var capsule := CapsuleShape3D.new()
	capsule.height = Player.STAND_HEIGHT
	capsule.radius = Player.BODY_RADIUS
	var query := PhysicsShapeQueryParameters3D.new()
	query.shape = capsule
	query.collision_mask = 1
	query.exclude = [game.player.get_rid()]
	for x: float in [0.0,.42,-.42]:
		for z: float in [-1.67,-1.20,-.9,-.59,.15,.43]:
			query.transform = Transform3D(bunk.global_basis,bunk.to_global(Vector3(x,Player.STAND_HEIGHT*.5+.08,z)))
			_check(space.intersect_shape(query).is_empty(),"standing capsule fits the open pod approach at %.2f, %.2f"%[x,z])
	var rear := television.get_node("RearShell") as MeshInstance3D
	var skin := rear.material_override as StandardMaterial3D
	var rear_faces := rear.mesh.get_faces()
	var tested := 0
	for x in [-.15,-.08,0.0,.08,.15]:
		for y in [-.096,-.045,0.0,.045,.096]:
			# Test front-face visibility on the authored mesh, not just the
			# convex collision hull (which filled the hole even before the fix).
			var seen := false
			for i in range(0,rear_faces.size(),3):
				var a := rear_faces[i]
				var b := rear_faces[i+1]
				var c := rear_faces[i+2]
				if minf(a.z,minf(b.z,c.z))<.206 or (b-a).cross(c-a).z>=0.0:
					continue
				if Geometry3D.ray_intersects_triangle(Vector3(x,y,.30),Vector3(0,0,-1),a,b,c)!=null:
					seen = true
					break
			if seen:
				tested += 1
	_check(tested==25 and skin.transparency==BaseMaterial3D.TRANSPARENCY_DISABLED
		and skin.cull_mode==BaseMaterial3D.CULL_BACK,"opaque outward CRT backing covers the whole visible rear without double-sided rendering")
	var cabinet := television.get_node("PhenolicCabinet") as MeshInstance3D
	var inset := television.get_node("InsetFace") as MeshInstance3D
	var cabinet_finish := cabinet.material_override as ShaderMaterial
	var inset_finish := inset.material_override as ShaderMaterial
	_check(cabinet_finish!=null and inset_finish!=null and cabinet_finish.shader==inset_finish.shader
		and cabinet_finish.next_pass==null and inset_finish.next_pass==null,
		"cabinet and inset share single-pass phenolic finish")
	var screen := television.get_node("CRTScreen") as MeshInstance3D
	_check(screen.material_override is StandardMaterial3D,"finish leaves the CRT video material unchanged")
	var bounds := screen.mesh.get_aabb()
	_check(is_equal_approx(bounds.size.x/bounds.size.y,4.0/3.0) and bounds.size.z>.01,
		"rounded four-by-three CRT glass has real curvature")
	_check((television.get_node("PhenolicCabinet") as MeshInstance3D).mesh.get_aabb().size.z>.18
		and television.has_node("BrushedBronzeBand") and television.has_node("ChannelKnob") and television.has_node("VolumeKnob"),
		"deep cabinet, metal trim and distinct dials are actual geometry")
	_check(TV.reel_volume_at_distance(1.0)==TV.AUDIO_NEAR_DB
		and TV.reel_volume_at_distance(3.0)<TV.AUDIO_NEAR_DB
		and TV.reel_volume_at_distance(5.0)<TV.reel_volume_at_distance(3.0)
		and TV.reel_volume_at_distance(6.0)==TV.AUDIO_OFF_DB,
		"quiet close volume fades monotonically to silence by six meters")
	var supplied := ResourceLoader.exists(TV.DEFAULT_REEL,"VideoStream")
	if OS.get_environment("CRACKSHOT_TV_REQUIRE_REEL")=="1":
		_check(supplied,"the final package contains the full TV reel")
	if supplied:
		var video: VideoStreamPlayer = television._player
		_check(is_instance_valid(video) and video.loop,"actual optional reel loads and repeats")
		if is_instance_valid(video):
			var speaker_bus := AudioServer.get_bus_index(video.bus)
			_check(speaker_bus>0 and AudioServer.get_bus_send(speaker_bus)==&"SFX",
				"the positional TV speaker still follows the effects slider")
			var speaker := television._speaker_pan as AudioEffectPanner
			_check(speaker!=null,"live TV has a stereo speaker effect")
			var music_bus := AudioServer.get_bus_index(&"Music")
			var base_music_db := AudioServer.get_bus_volume_db(music_bus)
			var player_music_db := linear_to_db(.70)
			AudioServer.set_bus_volume_db(music_bus,player_music_db)
			var original_effects := AudioServer.get_bus_effect_count(music_bus)
			var eye := Camera3D.new()
			root.add_child(eye)
			var screen_point: Vector3 = television.to_global(TV.SCREEN_SIGHT_POINT)
			eye.global_position = television.to_global(Vector3(0,0,-1.0))
			eye.make_current()
			eye.look_at(eye.global_position+(eye.global_position-screen_point))
			for i in 55:
				await process_frame
			_check(video.is_playing() and absf(video.volume_db-TV.AUDIO_NEAR_DB)<1.0,"nearby listener hears a quiet reel")
			var away := video.volume_db
			var speaker_point: Vector3=television.to_global(TV.SPEAKER_POINT)
			var forward := eye.global_position.direction_to(speaker_point)
			for sign_value: float in [-1.0,1.0]:
				eye.look_at(eye.global_position+forward.rotated(Vector3.UP,sign_value*PI*.5))
				for i in 30:
					await process_frame
				_check(speaker!=null and speaker.pan*sign_value>.65,
					"turning reverses the real speaker pan without moving the camera")
			eye.look_at(eye.global_position+(eye.global_position-screen_point))
			_check(television._music_duck!=null and television._music_duck.volume_db < -4.5
				and AudioServer.get_bus_effect_count(music_bus)==original_effects+1
				and is_equal_approx(AudioServer.get_bus_volume_db(music_bus),player_music_db),
				"audible TV ducks Music by about 5 dB without changing the player's Music setting")
			eye.look_at(screen_point)
			for i in 40:
				await process_frame
			var focused := video.volume_db
			_check(focused-away>2.0 and focused-away<3.5,"at the same distance, looking directly at the screen modestly boosts gain")
			_check(television._music_duck!=null and television._music_duck.volume_db <= TV.MUSIC_FOCUS_MUTE_DB+.15
				and is_equal_approx(AudioServer.get_bus_volume_db(music_bus),player_music_db),
				"looking directly at the screen silences the soundtrack without changing the Music slider")
			var blocker := StaticBody3D.new()
			bunk.add_child(blocker)
			blocker.global_position = eye.global_position.lerp(screen_point,.50)
			var occlusion := CollisionShape3D.new()
			var obstruction := BoxShape3D.new()
			obstruction.size = Vector3(.3,.3,.08)
			occlusion.shape = obstruction
			blocker.add_child(occlusion)
			for i in 40:
				await process_frame
			_check(is_equal_approx(video.volume_db,away) or absf(video.volume_db-away)<.20,
				"occlusion kills the focus boost without muting the nearby reel")
			_check(television._music_duck!=null and television._music_duck.volume_db > -5.8,
				"occlusion releases the focus-only music fade back to the proximity duck")
			blocker.queue_free()
			eye.global_position = television.global_position+Vector3(0,0,3.8)
			for i in 55:
				await process_frame
			_check(video.is_playing() and video.volume_db<TV.AUDIO_NEAR_DB-3.0 and video.volume_db>TV.AUDIO_OFF_DB,
				"midrange TV remains on but sounds quieter")
			_check(television._music_duck!=null and television._music_duck.volume_db>-4.1
				and television._music_duck.volume_db<-.5,"midrange TV gently releases some Music ducking")
			eye.global_position = television.to_global(Vector3(0,0,-7.8))
			eye.look_at(screen_point)
			for i in 22:
				await process_frame
			_check(video.is_playing() and video.volume_db==TV.AUDIO_OFF_DB,"outside hearing radius the picture can still run")
			for i in 60:
				await process_frame
			_check(television._music_duck==null and AudioServer.get_bus_effect_count(music_bus)==original_effects,
				"leaving hearing range fully restores the Music bus without accumulating effects")
			eye.global_position = television.global_position+Vector3(0,0,1.)
			for i in 35:
				await process_frame
			var escape := InputEventKey.new()
			escape.keycode = KEY_ESCAPE
			escape.physical_keycode = KEY_ESCAPE
			escape.pressed = true
			game._unhandled_input(escape)
			await process_frame
			await process_frame
			var paused_at := video.stream_position
			_check(not game.playing and game.menu_card.visible and video.paused and video.volume_db==TV.AUDIO_OFF_DB,
				"real Escape menu immediately freezes the reel and silences it")
			for i in 80:
				await process_frame
			_check(is_equal_approx(video.stream_position,paused_at),"paused decoder position does not move")
			_check(television._music_duck==null and is_equal_approx(AudioServer.get_bus_volume_db(music_bus),player_music_db),
				"pause fades away the duck while preserving the Music setting")
			game.play_button.pressed.emit()
			game._apply_capture_state(1.,true)
			for i in 32:
				await process_frame
			_check(game.playing and not video.paused and video.stream_position>paused_at and video.volume_db>TV.AUDIO_NEAR_DB-1.0,
				"real Resume advances from the same frame and restores quiet near audio")
			_check(television._music_duck!=null and television._music_duck.volume_db < -4.5,
				"resuming restores the near-TV Music duck")
			game.arsenal.select_weapon(2)
			game.arsenal.super_remaining = 6.0
			await process_frame
			await process_frame
			var stopped_at := video.stream_position
			_check(game._sidearm_time_stop.active and video.paused and video.volume_db==TV.AUDIO_OFF_DB
				and television._display.render_target_update_mode==SubViewport.UPDATE_DISABLED,
				"Time Stop holds the last CRT frame and silences its reel")
			for i in 24:
				await process_frame
			_check(is_equal_approx(video.stream_position,stopped_at)
				and AudioServer.get_bus_effect_count(music_bus)==original_effects
				and is_equal_approx(AudioServer.get_bus_volume_db(music_bus),player_music_db),
				"the decoder stays frozen without leaving a temporary Music effect")
			game.arsenal.super_remaining = 0.0
			for i in 32:
				await process_frame
			_check(not game._sidearm_time_stop.active and not video.paused
				and video.stream_position>stopped_at and video.volume_db>TV.AUDIO_OFF_DB,
				"the quiet TV resumes its original playback after Time Stop")
			AudioServer.set_bus_volume_db(music_bus,base_music_db)
			eye.queue_free()
			television.set_process(false)
			television.set_reel_active(true)
			for i in 85:
				await process_frame
			_check(video.is_playing() and video.stream_position>.4,"the packaged video decoder advances playback")
			_check((screen.material_override as StandardMaterial3D).albedo_texture==television._display.get_texture(),
				"real viewport video is bound to the in-world CRT")
			if OS.get_environment("CRACKSHOT_TV_TEST_LOOP")=="1":
				var previous := video.stream_position
				var wrapped := false
				for i in 180:
					await process_frame
					var current := video.stream_position
					wrapped = wrapped or previous-current>.5
					previous = current
				_check(wrapped and video.is_playing(),"short Theora reel actually restarts at EOF")
			television.set_reel_active(false)
			_check(video.paused and television._display.render_target_update_mode==SubViewport.UPDATE_DISABLED,"out-of-range video is paused")
	else:
		_check(television.get_node_or_null("CRTVideoViewport")==null and (screen.material_override as StandardMaterial3D).albedo_texture==null,
			"a release without licensed media keeps a dark screen and no decoder")
	var save_path: String = game.campaign_save_path
	game.free()
	for path in [save_path,save_path+".rewards"]:
		if FileAccess.file_exists(path):
			DirAccess.remove_absolute(path)
	if failed==0:
		print("CRACKSHOT CHARGING POD TV PASS: curved cabinet, pod clearance, proximity, focus gain, music duck and real menu pause/resume")
	quit(int(failed>0))
