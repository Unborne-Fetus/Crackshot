extends Node3D
## A small in-world CRT. The reel is an optional local/packaged resource.
const PHENOLIC := preload("res://shaders/pod_tv_phenolic.gdshader")
const DEFAULT_REEL := "res://art/pod_tv/western_loop.ogv"
const SIZE := Vector2i(320,240)
const RANGE_SQUARED := 100.0
const AUDIO_NEAR_METERS := 1.35
const AUDIO_FAR_METERS := 6.0
const AUDIO_NEAR_DB := -18.0
const AUDIO_OFF_DB := -80.0
const LOOK_BOOST_DB := 3.0
const MUSIC_DUCK_DB := 5.0
const MUSIC_FOCUS_MUTE_DB := -80.0
const SPEAKER_POINT := Vector3(.188,-.074,-.164)
const PAN_STRENGTH := .82
const SCREEN_SIGHT_POINT := Vector3(-.047,0,-.189)
var _player: VideoStreamPlayer
var _display: SubViewport
var _music_duck: AudioEffectAmplify
var _speaker_pan: AudioEffectPanner
var _speaker_bus: StringName
var _clock := 0.0
var _look_boost := 0.0

var _presentation_enabled := true
var _time_frozen := false
var _within_viewing_range := false

func _ready() -> void:
	var shell := _cabinet_finish(Color("#302c27"),.43)
	var back := _finish(Color("#161615"),.64)
	var trim := _finish(Color("#c2a67e"),.35,.48)
	var face := _cabinet_finish(Color("#38312b"),.52)
	var dark := _finish(Color("#0b0c0a"),.72)
	var steel := _finish(Color("#777269"),.39,.54)
	var amber := _finish(Color("#a76f31"),.4)
	_box("PodWallMount",Vector3(-.237,0,.075),Vector3(.286,.085,.102),back)
	var rear_profile: Array[Vector4] = [
		Vector4(.410,.285,.052,.207),Vector4(.477,.340,.057,.158),
		Vector4(.513,.371,.057,.045)]
	var cabinet_profile: Array[Vector4] = [
		Vector4(.513,.371,.057,.045),Vector4(.551,.394,.064,-.079),
		Vector4(.538,.379,.058,-.129),Vector4(.513,.354,.052,-.149)]
	_rounded("RearShell",Vector3.ZERO,rear_profile,back,true,INF,true)
	_rounded("PhenolicCabinet",Vector3.ZERO,cabinet_profile,shell,true)
	_add_cabinet_collision(rear_profile+cabinet_profile)
	_rounded("BrushedBronzeBand",Vector3.ZERO,[
		Vector4(.518,.357,.053,-.141),Vector4(.511,.350,.051,-.155),
		Vector4(.492,.331,.048,-.159)],trim,false)
	_rounded("InsetFace",Vector3.ZERO,[
		Vector4(.505,.345,.050,-.153),Vector4(.489,.329,.044,-.160)],face,true)
	_rounded("ShadowedCRTMask",Vector3(-.047,0,0),[
		Vector4(.377,.291,.035,-.165),Vector4(.360,.274,.032,-.174),
		Vector4(.335,.25125,.028,-.174)],dark,false)
	var material := _finish(Color("#151517"),.28)
	material.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	# The center bows out of the rounded corners. UVs remain linear so the
	# reel keeps its aspect ratio and lettering does not wrap around the bezel.
	_rounded("CRTScreen",Vector3(-.047,0,0),[
		Vector4(.337,.25275,.027,-.175),Vector4(.254,.1905,.019,-.180),
		Vector4(.150,.1125,.012,-.185)],material,true,-.188)
	_dial("ChannelKnob",Vector3(.190,.092,-.163),.027,.023,steel,dark)
	_dial("VolumeKnob",Vector3(.190,.024,-.163),.016,.016,steel,dark)
	for i in 6:
		var y := -.039-float(i)*.014
		_box("SpeakerGrille",Vector3(.188,y,-.164),Vector3(.070,.006,.005),dark)
	_dial("PowerJewel",Vector3(.190,-.138,-.163),.005,.006,amber,amber)
	for i in 5:
		_box("RearVent",Vector3(.228,.025+float(i)*.020,.079),Vector3(.008,.009,.073),dark)
	if not ResourceLoader.exists(DEFAULT_REEL,"VideoStream"):
		return
	var reel := ResourceLoader.load(DEFAULT_REEL,"VideoStream") as VideoStream
	if reel==null:
		return
	_display = SubViewport.new()
	_display.name = "CRTVideoViewport"
	_display.size = SIZE
	_display.disable_3d = true
	_display.render_target_update_mode = SubViewport.UPDATE_DISABLED
	_display.gui_disable_input = true
	add_child(_display)
	_player = VideoStreamPlayer.new()
	_player.name = "WesternLoop"
	_player.stream = reel
	_player.loop = true
	_player.volume_db = AUDIO_OFF_DB
	_create_speaker_bus()
	_player.bus = _speaker_bus
	_player.expand = true
	_player.size = Vector2(SIZE)
	_player.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_display.add_child(_player)
	material.albedo_color = Color("#e0e0e0")
	material.albedo_texture = _display.get_texture()

func _process(delta: float) -> void:
	if not is_instance_valid(_player) or not _presentation_enabled or _time_frozen:
		_step_music_duck(delta,0.0)
		return
	var eye := get_viewport().get_camera_3d()
	var distance_squared := global_position.distance_squared_to(eye.global_position) if eye!=null else INF
	# Fade by distance on the effects bus; the picture stays on farther
	# away than the audio carries. Smooth each gain change to avoid steps.
	if eye!=null and _speaker_pan!=null:
		var bearing := eye.global_position.direction_to(to_global(SPEAKER_POINT))
		var goal := bearing.dot(eye.global_basis.x.normalized())*PAN_STRENGTH
		_speaker_pan.pan=lerpf(_speaker_pan.pan,goal,1.0-exp(-delta*18.0))
	var target := reel_volume_at_distance(sqrt(distance_squared))
	if target>AUDIO_OFF_DB:
		target += _look_boost
	_player.volume_db = target if target<=AUDIO_OFF_DB else lerpf(_player.volume_db,target,1.0-exp(-delta*13.0))
	var duck := 0.0
	if _player.is_playing() and not _player.paused and target>AUDIO_OFF_DB and _reel_audio_enabled():
		var focus := clampf(_look_boost/LOOK_BOOST_DB,0.0,1.0)
		var distance := sqrt(distance_squared)
		var proximity := 1.0-smoothstep(AUDIO_NEAR_METERS,AUDIO_FAR_METERS,distance)
		var focus_in_range := focus*(1.0-smoothstep(AUDIO_FAR_METERS-.6,AUDIO_FAR_METERS,distance))
		duck = lerpf(-MUSIC_DUCK_DB*proximity,MUSIC_FOCUS_MUTE_DB,focus_in_range)
	_step_music_duck(delta,duck)
	_clock += delta
	if _clock<.20:
		return
	_clock = 0.0
	set_reel_active(distance_squared<RANGE_SQUARED)

func _reel_audio_enabled() -> bool:
	var sfx := AudioServer.get_bus_index(&"SFX")
	return sfx>=0 and not AudioServer.is_bus_mute(sfx) and not AudioServer.is_bus_mute(0)

# Separate temporary gain from the player's persistent Music slider value.
func _step_music_duck(delta: float, goal: float) -> void:
	if _music_duck==null:
		if goal>-.01:
			return
		var music := AudioServer.get_bus_index(&"Music")
		if music<0:
			return
		_music_duck = AudioEffectAmplify.new()
		AudioServer.add_bus_effect(music,_music_duck)
	var rate := 10.0 if goal<_music_duck.volume_db else 8.5
	_music_duck.volume_db = lerpf(_music_duck.volume_db,goal,1.0-exp(-delta*rate))
	if goal==MUSIC_FOCUS_MUTE_DB and _music_duck.volume_db<goal+.2:
		_music_duck.volume_db = goal
	if goal==0.0 and _music_duck.volume_db>-.03:
		_remove_music_duck()

func _remove_music_duck() -> void:
	if _music_duck==null:
		return
	var music := AudioServer.get_bus_index(&"Music")
	if music>=0:
		for i in AudioServer.get_bus_effect_count(music):
			if AudioServer.get_bus_effect(music,i)==_music_duck:
				AudioServer.remove_bus_effect(music,i)
				break
	_music_duck = null

func _create_speaker_bus() -> void:
	# Use the video's own audio clock and send only this speaker through
	# a dedicated directional stage ahead of the existing effects slider.
	var index := AudioServer.bus_count
	AudioServer.add_bus()
	_speaker_bus = StringName("CRTSpeaker%d"%get_instance_id())
	AudioServer.set_bus_name(index,_speaker_bus)
	AudioServer.set_bus_send(index,&"SFX")
	_speaker_pan=AudioEffectPanner.new()
	AudioServer.add_bus_effect(index,_speaker_pan)

func _exit_tree() -> void:
	_remove_music_duck()
	if _speaker_pan!=null:
		var index := AudioServer.get_bus_index(_speaker_bus)
		if index>0:
			AudioServer.remove_bus(index)
		_speaker_pan=null

func _physics_process(_delta: float) -> void:
	_look_boost = 0.0
	if not is_instance_valid(_player) or not _presentation_enabled or _time_frozen:
		return
	var eye := get_viewport().get_camera_3d()
	if eye==null or global_position.distance_squared_to(eye.global_position)>=AUDIO_FAR_METERS*AUDIO_FAR_METERS:
		return
	var sight_point := to_global(SCREEN_SIGHT_POINT)
	var toward := eye.global_position.direction_to(sight_point)
	var angle := (-eye.global_basis.z.normalized()).dot(toward)
	var weight := smoothstep(.82,.98,angle)
	if weight<=0.0:
		return
	var ignore: Array[RID] = []
	var ancestor := eye.get_parent()
	while ancestor!=null:
		if ancestor is CollisionObject3D:
			ignore.append((ancestor as CollisionObject3D).get_rid())
			break
		ancestor = ancestor.get_parent()
	var sight := PhysicsRayQueryParameters3D.create(eye.global_position,sight_point,1,ignore)
	# Looking through the cabinet or a wall should not focus the real screen.
	if get_world_3d().direct_space_state.intersect_ray(sight).is_empty():
		_look_boost = LOOK_BOOST_DB*weight

static func reel_volume_at_distance(distance: float) -> float:
	if distance>=AUDIO_FAR_METERS:
		return AUDIO_OFF_DB
	var amplitude := 1.0-smoothstep(AUDIO_NEAR_METERS,AUDIO_FAR_METERS,distance)
	return maxf(AUDIO_OFF_DB,AUDIO_NEAR_DB+linear_to_db(maxf(amplitude,.0008)))

# Crackshot's own pause menu doesn't pause the SceneTree. Accept its
# presentation flag explicitly and also honor a real tree pause.
func set_presentation_enabled(enabled: bool) -> void:
	if enabled == _presentation_enabled:
		return
	_presentation_enabled = enabled
	_clock = 0.0
	_look_boost = 0.0
	if not enabled and is_instance_valid(_player):
		_player.volume_db = AUDIO_OFF_DB
	if enabled:
		# Re-evaluate the live camera after a menu/fast travel before resuming.
		var eye := get_viewport().get_camera_3d()
		_within_viewing_range = eye!=null and global_position.distance_squared_to(eye.global_position)<RANGE_SQUARED
	_update_playback()

# The frozen world stops this node's own tick. Explicitly release its
# temporary audio effect and hold the decoder on the last rendered frame.
func set_time_frozen(frozen: bool) -> void:
	if frozen == _time_frozen:
		return
	_time_frozen = frozen
	if frozen:
		_look_boost = 0.0
		if is_instance_valid(_player):
			_player.volume_db = AUDIO_OFF_DB
		_remove_music_duck()
	_update_playback()

func _notification(what: int) -> void:
	if what == NOTIFICATION_PAUSED or what == NOTIFICATION_UNPAUSED:
		_update_playback()

func set_reel_active(active: bool) -> void:
	_within_viewing_range = active
	_update_playback()

func _update_playback() -> void:
	if not is_instance_valid(_player):
		return
	var active := _within_viewing_range and _presentation_enabled and not _time_frozen and not get_tree().paused
	if active and not _player.is_playing():
		_player.play()
	_player.paused = not active
	_display.render_target_update_mode = SubViewport.UPDATE_ALWAYS if active else SubViewport.UPDATE_DISABLED

func _add_cabinet_collision(specs: Array[Vector4]) -> void:
	var body := StaticBody3D.new()
	body.name = "CabinetBody"
	body.collision_mask = 0
	var shape := ConvexPolygonShape3D.new()
	var points := PackedVector3Array()
	for ring in specs:
		points.append_array(_outline(ring))
	shape.points = points
	var collider := CollisionShape3D.new()
	collider.shape = shape
	body.add_child(collider)
	add_child(body)

func _cabinet_finish(tint: Color, roughness: float) -> ShaderMaterial:
	var skin := ShaderMaterial.new()
	skin.shader = PHENOLIC
	skin.set_shader_parameter(&"base_tint",tint)
	skin.set_shader_parameter(&"base_roughness",roughness)
	return skin

func _finish(tint: Color, roughness: float, metallic := 0.0) -> StandardMaterial3D:
	var skin := StandardMaterial3D.new()
	skin.albedo_color = tint
	skin.roughness = roughness
	skin.metallic = metallic
	return skin

func _part(label: String, at: Vector3, mesh: Mesh, skin: Material) -> MeshInstance3D:
	var part := MeshInstance3D.new()
	part.name = label
	part.position = at
	part.mesh = mesh
	part.material_override = skin
	part.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	add_child(part,true)
	return part

func _box(label: String, at: Vector3, extent: Vector3, skin: Material) -> void:
	var mesh := BoxMesh.new()
	mesh.size = extent
	_part(label,at,mesh,skin)

func _dial(label: String, at: Vector3, radius: float, depth: float, skin: Material, indicator: Material) -> void:
	var mesh := CylinderMesh.new()
	mesh.top_radius = radius*.82
	mesh.bottom_radius = radius
	mesh.height = depth
	mesh.radial_segments = 20
	var knob := _part(label,at+Vector3(0,0,-depth*.5),mesh,skin)
	knob.rotation.x = -PI*.5
	if skin!=indicator:
		_box("DialIndex",at+Vector3(0,radius*.36,-depth),Vector3(.003,radius*.44,.002),indicator)

func _outline(ring: Vector4) -> PackedVector3Array:
	var points := PackedVector3Array()
	for corner in 4:
		var turn := corner*PI*.5
		var diagonal := turn+PI*.25
		var center := Vector2(signf(cos(diagonal))*(ring.x*.5-ring.z),signf(sin(diagonal))*(ring.y*.5-ring.z))
		for step in 5:
			var p := center+Vector2.from_angle(turn+float(step)*PI/8.0)*ring.z
			points.append(Vector3(p.x,p.y,ring.w))
	return points

func _rounded(label: String, at: Vector3, specs: Array[Vector4], skin: Material, cap: bool, front: float = INF, seal_back: bool = false) -> void:
	var surface := SurfaceTool.new()
	surface.begin(Mesh.PRIMITIVE_TRIANGLES)
	var frame := Vector2(specs[0].x,specs[0].y)
	var previous := _outline(specs[0])
	if seal_back:
		# This is the real outward rear face, not the cap at the case seam.
		# Reverse the front-cap winding so it renders with ordinary back-face culling.
		var center := Vector3(0,0,specs[0].w)
		for i in previous.size():
			_vertex(surface,center,frame)
			_vertex(surface,previous[(i+1)%previous.size()],frame)
			_vertex(surface,previous[i],frame)
	for index in range(1,specs.size()):
		var ring := _outline(specs[index])
		for i in ring.size():
			var j := (i+1)%ring.size()
			for vertex: Vector3 in [previous[i],previous[j],ring[j],previous[i],ring[j],ring[i]]:
				_vertex(surface,vertex,frame)
		previous = ring
	if cap:
		for i in previous.size():
			_vertex(surface,Vector3(0,0,specs[-1].w if is_inf(front) else front),frame)
			_vertex(surface,previous[i],frame)
			_vertex(surface,previous[(i+1)%previous.size()],frame)
	surface.index()
	surface.generate_normals()
	_part(label,at,surface.commit(),skin)

func _vertex(surface: SurfaceTool, point: Vector3, frame: Vector2) -> void:
	surface.set_uv(Vector2(.5-point.x/frame.x,.5-point.y/frame.y))
	surface.add_vertex(point)
