extends SceneTree

const Elevator := preload("res://scripts/workshop_access_elevator.gd")
const FieldAudio := preload("res://scripts/field_audio.gd")
const STANDING_RADIUS := .34
const STANDING_HEIGHT := 1.82
var failures := 0
var _solid_checks := 0


func _initialize() -> void:
	call_deferred("_run")


func _check(ok: bool, what: String) -> void:
	if not ok:
		failures += 1
		printerr("WORKSHOP ACCESS ELEVATOR FAIL: ",what)


func _ray(cabin: Node3D, from: Vector3, to: Vector3) -> Dictionary:
	return root.world_3d.direct_space_state.intersect_ray(
		PhysicsRayQueryParameters3D.create(cabin.to_global(from),cabin.to_global(to),1))


func _assert_wall(cabin: Node3D, from: Vector3, to: Vector3, prefix: String) -> void:
	var hit := _ray(cabin,from,to)
	var owner: Node3D = hit.get("collider",null)
	_check(is_instance_valid(owner) and cabin.is_ancestor_of(owner)
		and str(owner.name).begins_with(prefix),"solid "+prefix+" from "+str(from)+" to "+str(to))
	_solid_checks += 1


func _assert_clear_walk(cabin: Node3D, from_z: float, to_z: float) -> void:
	var capsule := CapsuleShape3D.new()
	capsule.radius = STANDING_RADIUS
	capsule.height = STANDING_HEIGHT
	var query := PhysicsShapeQueryParameters3D.new()
	query.shape = capsule
	query.collision_mask = 1
	for x: float in [-.65,0.0,.65]:
		for step in 15:
			var at := Vector3(x,STANDING_HEIGHT*.5+.04,lerpf(from_z,to_z,step/14.0))
			query.transform = Transform3D(Basis.IDENTITY,cabin.to_global(at))
			_check(root.world_3d.direct_space_state.intersect_shape(query,1).is_empty(),
				"standing player clearance across the opening at "+str(at))


func _wait_door(cabin: Node3D, open: bool) -> void:
	for frame in 70:
		await physics_frame
		if cabin.doors_fully_open() if open else cabin.doors_fully_closed():
			await physics_frame
			return
	_check(false,"door reaches the full commanded endpoint")


func _check_latch_sources(cabin: Node3D,other: Node3D) -> void:
	var clip := FieldAudio.sample(&"lift_latch")
	var local_positions: Array[Vector3] = []
	_check(clip!=null and not clip.stereo,"mono cue supports spatial panning")
	for source: AudioStreamPlayer3D in cabin.find_children("*","AudioStreamPlayer3D",true,false):
		if source.stream!=clip:
			continue
		local_positions.append(cabin.to_local(source.global_position))
		_check(source.bus==&"SFX" and source.max_distance<10.0 and source.unit_size<3.0
			and source.is_in_group(&"field_audio_voice"),"leaf foley uses bounded normal spatial SFX")
		_check(source.global_position.distance_to(other.global_position)>source.max_distance,
			"one landing cannot be heard at the other cabin")
	_check(local_positions.size()==2,"one endpoint creates two leaf voices")
	if local_positions.size()==2:
		local_positions.sort_custom(func(a: Vector3,b: Vector3) -> bool: return a.x<b.x)
		for i in 2:
			_check(local_positions[i].is_equal_approx(cabin._doors[i].position+Vector3(0.,.82,0.)),
				"each voice is physically anchored to its rotated leaf")


func _check_travel_cues(top: Node3D,bottom: Node3D) -> void:
	var upper_pose := top.global_transform
	var lower_pose := bottom.global_transform
	for cabin: Node3D in [top,bottom]:
		_check(not cabin._travel_guides.visible and not cabin.is_processing(),"stationary idle cabins have no running travel cue")
		_check(cabin._travel_guides.get_child_count()==8 and cabin._travel_guides.find_children("*","CollisionObject3D",true,false).is_empty(),
			"front/rear guide pairs and progress indicators have no collision or shell edits")
	top.set_travel_cue(-1,.15)
	var drive := top.get_node_or_null("CabinTravelDrive") as AudioStreamPlayer3D
	_check(is_instance_valid(drive),"started cabin has a real positional motion source")
	if is_instance_valid(drive):
		var loop := drive.stream as AudioStreamWAV
		_check(loop!=null and not loop.stereo and loop.loop_mode==AudioStreamWAV.LOOP_FORWARD
			and loop.loop_end==loop.mix_rate and loop.data.size()==loop.mix_rate*2,
			"drive uses one cached second of seamless mono spatial sound")
		if loop!=null and loop.data.size()>=4:
			_check(absi(loop.data.decode_s16(loop.data.size()-2)-loop.data.decode_s16(0))<900
				and absi(loop.data.decode_s16(2)-loop.data.decode_s16(0))<900,
				"loop seam is at most one adjacent sample step")
		_check(drive.playing and drive.bus==&"SFX" and drive.pitch_scale<1. and drive.max_distance==8.
			and drive.position.is_equal_approx(Vector3(-1.38,2.52,-.92))
			and drive.global_position.distance_to(bottom.global_position)>drive.max_distance,
			"descending sound comes from the actual offset cabin motor, not the far landing")
	var before_down := float(top._travel_finish.get_shader_parameter(&"guide_head"))
	var width_before: float = top._travel_meter_fills[0].scale.x
	await process_frame
	await process_frame
	var down := float(top._travel_finish.get_shader_parameter(&"guide_head"))
	_check(top._travel_guides.visible and top.get_node("CabinDirection").text=="DESCENDING"
		and top.get_node("DoorDirection").text=="DESCENDING","downward travel reads both facing directions")
	_check(down<before_down and top._travel_meter_fills[0].scale.x>width_before,
		"downward travel moves the guide upward and advances the progress bar")
	var carried: float = top._travel_elapsed
	bottom.set_travel_cue(-1,carried)
	_check(is_equal_approx(float(bottom._travel_finish.get_shader_parameter(&"guide_head")),down)
		and is_equal_approx(bottom._travel_meter_fills[0].scale.x,top._travel_meter_fills[0].scale.x),
		"stationary handoff preserves both guide phase and progress")
	top.set_travel_cue(0)
	var lower_drive := bottom.get_node_or_null("CabinTravelDrive") as AudioStreamPlayer3D
	_check(is_instance_valid(drive) and is_instance_valid(lower_drive)
		and not drive.playing and lower_drive.playing and drive.stream==lower_drive.stream
		and is_equal_approx(lower_drive.volume_db,bottom._travel_drive_gain()),
		"handoff stops the old motor and preserves the active cabin drive envelope")
	bottom.set_status("ARRIVED BELOW")
	_check(bottom.get_node("DoorDirection").text=="DESCENDING","landing status doesn't erase the active cabin direction")
	bottom.set_travel_cue(0)
	_check(bottom.get_node("DoorDirection").text=="ARRIVED BELOW","arrival restores the exact station caption")
	bottom.set_travel_cue(1,.15)
	_check(is_instance_valid(lower_drive) and lower_drive.pitch_scale>1. and lower_drive.playing,
		"ascending is a slightly higher load from the same physical source")
	var before_up := float(bottom._travel_finish.get_shader_parameter(&"guide_head"))
	await process_frame
	await process_frame
	_check(float(bottom._travel_finish.get_shader_parameter(&"guide_head"))>before_up
		and bottom.get_node("DoorDirection").text=="ASCENDING","upward travel moves the guide downward and shows ascending")
	bottom.set_travel_cue(1,4.)
	_check(is_equal_approx(bottom._travel_meter_fills[0].scale.x,.96),"extra loading time does not overrun the bar")
	bottom.set_travel_cue(0)
	_check(is_instance_valid(lower_drive) and not lower_drive.playing,"doors never open over a lingering drive sound")
	_check(top.global_transform.is_equal_approx(upper_pose) and bottom.global_transform.is_equal_approx(lower_pose)
		and top.doors_fully_closed() and bottom.doors_fully_closed(),
		"neither visual travel mode moves a cabin or opens a door")
	_check(not top._travel_guides.visible and not bottom._travel_guides.visible
		and not top.is_processing() and not bottom.is_processing(),"arrival leaves both idle cues hidden and sleeping")


func _run() -> void:
	# Independent identical cabins at different station transforms.
	var top := Elevator.new()
	top.position = Vector3(21.6,14.2,-8.0)
	top.rotation.y = deg_to_rad(29.)
	top.set_status("DESCENT READY")
	root.add_child(top)
	var bottom := Elevator.new()
	bottom.position = top.position+Vector3.DOWN*80.
	bottom.rotation = top.rotation
	root.add_child(bottom)
	bottom.set_status("WORKSHOP LEVEL")
	await physics_frame
	await physics_frame

	_check((bottom.board_point()-top.board_point()).is_equal_approx(Vector3.DOWN*80.)
		and (bottom.exit_point()-top.exit_point()).is_equal_approx(Vector3.DOWN*80.),
		"station transfer preserves the boarding and doorway-relative feet coordinates")
	for cabin: Node3D in [top,bottom]:
		_check(cabin.doors_fully_closed() and not cabin.doors_fully_open(),"arrival cabin is enclosed")
		for y: float in [.12,1.0,1.8,2.34]:
			_assert_wall(cabin,Vector3(-.42,y,.10),Vector3(-.42,y,2.95),"PortDoor")
			_assert_wall(cabin,Vector3(.42,y,.10),Vector3(.42,y,2.95),"StarboardDoor")
		for x: float in [-1.4,0.0,1.4]:
			_assert_wall(cabin,Vector3(x,1.45,.1),Vector3(x,4.,.1),"CabinShell")
			_assert_wall(cabin,Vector3(x,1.45,.1),Vector3(x,-1.,.1),"CabinShell")
			_assert_wall(cabin,Vector3(x,1.45,.1),Vector3(x,1.45,-2.6),"CabinShell")
		for z: float in [-1.4,.0,1.4]:
			for side: float in [-1.,1.]:
				_assert_wall(cabin,Vector3(.0,1.45,z),Vector3(side*3.1,1.45,z),"CabinShell")
		var opaque := cabin.find_children("*","MeshInstance3D",true,false)
		_check(opaque.size()>=20,"built visible detailed cabin shell and doors")
		for item: MeshInstance3D in opaque:
			if cabin._travel_guides.is_ancestor_of(item):
				continue
			var mat := item.material_override as StandardMaterial3D
			_check(mat!=null and mat.transparency==BaseMaterial3D.TRANSPARENCY_DISABLED
				and is_equal_approx(mat.albedo_color.a,1.),"opaque finish: "+str(item.name))

	_check(top.get_node("CabinDirection").text=="DESCENT READY"
		and bottom.get_node("LandingDirection").text=="WORKSHOP LEVEL",
		"status written before/after ready appears on both actual signs")
	var saved_preview := FieldAudio.allow_headless_preview
	FieldAudio.allow_headless_preview = true
	await _check_travel_cues(top,bottom)
	_check(get_node_count_in_group(&"field_audio_voice")==0,"idle cabins have no latch voice")
	top.set_doors(true)
	_check(not top.doors_fully_open(),"opening is animated, not an instant collision toggle")
	await _wait_door(top,true)
	_check_latch_sources(top,bottom)
	_assert_clear_walk(top,-1.25,top.to_local(top.exit_point()).z)
	_check(bottom.doors_fully_closed(),"other station remains enclosed")
	top.set_status("MERIDIAN ARRIVAL")
	_check(top.get_node("CabinDirection").text=="MERIDIAN ARRIVAL"
		and top.get_node("LandingDirection").text=="MERIDIAN ARRIVAL","both panels show current station")
	top.set_doors(false)
	_check(not top.doors_fully_closed(),"closing is animated")
	await _wait_door(top,false)
	_check_latch_sources(top,bottom)
	_assert_wall(top,Vector3(-.21,1.42,.1),Vector3(-.21,1.42,2.95),"PortDoor")
	_assert_wall(top,Vector3(.21,1.42,.1),Vector3(.21,1.42,2.95),"StarboardDoor")
	bottom.set_doors(true)
	await _wait_door(bottom,true)
	_check_latch_sources(bottom,top)
	FieldAudio.allow_headless_preview = saved_preview
	_assert_clear_walk(bottom,-1.25,bottom.to_local(bottom.exit_point()).z)
	_check(top.doors_fully_closed(),"one cabin goes out of public use before the opposite one opens")

	if failures==0:
		print("CRACKSHOT WORKSHOP ACCESS ELEVATOR PASS: ",_solid_checks,
			" shell/door rays; two opaque landings, standing entry, solid doors, travel guides and directional drive")
	for frame in 28:
		await physics_frame
	top.queue_free()
	bottom.queue_free()
	await process_frame
	quit(int(failures>0))
