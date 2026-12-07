extends SceneTree
const Base := preload("res://scripts/meridian_base.gd")
const TV := preload("res://scripts/charging_pod_tv.gd")
var failed := 0

func _initialize() -> void:
	call_deferred("_run")

func _check(ok: bool, detail: String) -> void:
	if not ok:
		printerr("CHARGING POD TV FAIL: ",detail)
		failed += 1

func _run() -> void:
	var base := Base.new()
	root.add_child(base)
	base.build(Callable())
	await process_frame
	var bunk := base._quarters.get_node("CrewBunk") as Node3D
	var television := bunk.get_node_or_null("ExteriorTelevision") as Node3D
	_check(television!=null,"real charging pod has the exterior TV")
	if television==null:
		quit(1)
		return
	_check(television.position.x>1.2 and television.has_node("PodWallMount"),"outside housing with a flush wall mount")
	_check(television.find_children("*","CollisionObject3D",true,false).is_empty(),"pod entry and interaction are unchanged")
	var screen := television.get_node("CRTScreen") as MeshInstance3D
	_check(is_equal_approx((screen.mesh as QuadMesh).size.aspect(),4.0/3.0),"screen is a small four-by-three CRT")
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
			_check(video.bus==&"SFX","TV follows the effects slider, not the jukebox bus")
			var eye := Camera3D.new()
			root.add_child(eye)
			eye.global_position = television.global_position+Vector3(0,0,1.)
			eye.make_current()
			for i in 55:
				await process_frame
			_check(video.is_playing() and video.volume_db>TV.AUDIO_NEAR_DB-1.0,"nearby listener hears a quiet reel")
			eye.global_position = television.global_position+Vector3(0,0,3.8)
			for i in 55:
				await process_frame
			_check(video.is_playing() and video.volume_db<TV.AUDIO_NEAR_DB-3.0 and video.volume_db>TV.AUDIO_OFF_DB,
				"midrange TV remains on but sounds quieter")
			eye.global_position = television.global_position+Vector3(0,0,7.8)
			for i in 22:
				await process_frame
			_check(video.is_playing() and video.volume_db==TV.AUDIO_OFF_DB,"outside hearing radius the picture can still run")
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
	if failed==0:
		print("CRACKSHOT CHARGING POD TV PASS: exterior placement, optional reel and collision-free mount")
	quit(int(failed>0))
