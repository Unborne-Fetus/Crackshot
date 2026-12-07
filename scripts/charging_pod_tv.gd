extends Node3D
## A small in-world CRT. The reel is an optional local/packaged resource.
const DEFAULT_REEL := "res://art/pod_tv/western_loop.ogv"
const SIZE := Vector2i(320,240)
const RANGE_SQUARED := 100.0
const AUDIO_NEAR_METERS := 1.35
const AUDIO_FAR_METERS := 6.0
const AUDIO_NEAR_DB := -18.0
const AUDIO_OFF_DB := -80.0
var _player: VideoStreamPlayer
var _display: SubViewport
var _clock := 0.0

func _ready() -> void:
	_box("PodWallMount",Vector3(-.229,.0,.045),Vector3(.285,.075,.091),Color("#252527"))
	_box("CharcoalCabinet",Vector3(0,0,0),Vector3(.510,.367,.251),Color("#272629"))
	_box("CreamBezel",Vector3(-.028,.0,-.132),Vector3(.407,.312,.022),Color("#b9b7af"))
	_box("Dial",Vector3(.205,.092,-.136),Vector3(.038,.043,.030),Color("#86847c"))
	for i in 4:
		_box("SpeakerSlot",Vector3(.204,-.061-i*.018,-.134),Vector3(.055,.006,.011),Color("#09090a"))
	var material := StandardMaterial3D.new()
	material.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	material.albedo_color = Color("#151517")
	var glass := MeshInstance3D.new()
	glass.name = "CRTScreen"
	var screen := QuadMesh.new()
	screen.size = Vector2(.354,.2655)
	glass.mesh = screen
	glass.position = Vector3(-.028,0,-.145)
	glass.rotation.y = PI
	glass.material_override = material
	glass.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	add_child(glass)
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
	_player.bus = &"SFX"
	_player.expand = true
	_player.size = Vector2(SIZE)
	_player.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_display.add_child(_player)
	material.albedo_color = Color("#e0e0e0")
	material.albedo_texture = _display.get_texture()

func _process(delta: float) -> void:
	if not is_instance_valid(_player):
		return
	var eye := get_viewport().get_camera_3d()
	var distance_squared := global_position.distance_squared_to(eye.global_position) if eye!=null else INF
	# Fade by distance on the effects bus; the picture stays on farther
	# away than the audio carries. Smooth each gain change to avoid steps.
	var target := reel_volume_at_distance(sqrt(distance_squared))
	_player.volume_db = target if target<=AUDIO_OFF_DB else lerpf(_player.volume_db,target,1.0-exp(-delta*13.0))
	_clock += delta
	if _clock<.20:
		return
	_clock = 0.0
	set_reel_active(distance_squared<RANGE_SQUARED)

static func reel_volume_at_distance(distance: float) -> float:
	if distance>=AUDIO_FAR_METERS:
		return AUDIO_OFF_DB
	var amplitude := 1.0-smoothstep(AUDIO_NEAR_METERS,AUDIO_FAR_METERS,distance)
	return maxf(AUDIO_OFF_DB,AUDIO_NEAR_DB+linear_to_db(maxf(amplitude,.0008)))

func set_reel_active(active: bool) -> void:
	if not is_instance_valid(_player):
		return
	if active and not _player.is_playing():
		_player.play()
	_player.paused = not active
	_display.render_target_update_mode = SubViewport.UPDATE_ALWAYS if active else SubViewport.UPDATE_DISABLED

func _box(label: String,at: Vector3,extent: Vector3,tint: Color) -> void:
	var mesh := BoxMesh.new()
	mesh.size = extent
	var skin := StandardMaterial3D.new()
	skin.albedo_color = tint
	skin.roughness = .76
	var part := MeshInstance3D.new()
	part.name = label
	part.position = at
	part.mesh = mesh
	part.material_override = skin
	part.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	add_child(part,true)
