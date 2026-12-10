extends Node3D
## Player-foot mounted art. Local −Z is forward. Presentation alone never
## steers, accelerates, changes collision masks, or applies damage.
const BODY_CLOTH := preload("res://scripts/suit_sleeve.gd")
const Contacts := preload("res://scripts/marshal_contact_parts.gd")
const SOFT_MESH := preload("res://scripts/soft_limb_mesh.gd")
const BIKESOUND := preload("res://scripts/motorcycle_audio.gd")
const PLAYER := preload("res://scripts/player.gd")
const MPS_TO_MPH := 2.23693629
# The rider looks toward -Z. Sweeping from positive to negative yaw
# moves the needle clockwise from the rider’s left to their right.
const DIAL_ZERO := 1.44
const DIAL_FULL := -.96
const DIAL_PIVOT := Vector3(0,.047,-.011)
const DIAL_MAX_FRACTION := PLAYER.MOTORCYCLE_NITROUS_SPEED/PLAYER.MOTORCYCLE_SPEED
const MOTION_LAYER := 20 # Recursive glass only.
const BIKE_BODY_LAYER := 18 # Visible to the Atrium wall mirrors.
const MIRROR_INTERVAL := .22
const EXHIBIT_MIRROR_INTERVAL := .55
const EXHIBIT_MIRROR_RANGE := 6.5
const EXHIBIT_MIRROR_FADE_START := 4.5
# Preserve framing while leaving room to reproject foliage, road and
# sky between the same capped offscreen updates.
const MIRROR_CAPTURE_FOV := 116.0
const MIRROR_LOCAL_OFFSET := Vector3(0,1.52,.57)
const MIRROR_SIDE_OFFSET := .246
const MIRROR_SIZE := Vector2i(248,84)
const DESKTOP_MIRROR_SIZE := Vector2i(320,108)
const DESKTOP_MIRROR_MIN_INTERVAL := .110
const DESKTOP_MIRROR_IDLE_INTERVAL := .32
const DESKTOP_MIRROR_BLEND := .055
const MIRROR_BLEND_MAX_TRAVEL := 10.0
const MIRROR_BLEND_MIN_HEADING_DOT := .94
const MIRROR_CAPTURE_LEAD_SECONDS := .072
const MIRROR_CAPTURE_LEAD_MAX := 4.25
const MIRROR_CAPTURE_LEAD_START := 17.0
const MIRROR_CAPTURE_LEAD_FULL := 35.0
const MIRROR_GLASS := preload("res://shaders/motorcycle_mirror.gdshader")
const PYRITE := preload("res://shaders/motorcycle_pyrite.gdshader")
const CHASSIS_FINISH := preload("res://shaders/motorcycle_body_finish.gdshader")
const ROSEWOOD := preload("res://shaders/motorcycle_rosewood.gdshader")
const CARBON_WEAVE := preload("res://shaders/motorcycle_carbon_weave.gdshader")
const MOUNT_SECONDS := .32
const DISMOUNT_SECONDS := .26
const COMPACT_ART := Vector3(.56,.58,.38)
# These anchor only the cosmetic wheel nodes. Player physics retain their
# own fixed root, ground contacts, steering solution and camera.
const FRONT_VISUAL_AXLE := Vector3(0,.333,-1.57)
const REAR_VISUAL_AXLE := Vector3(0,.334,.81)

var _assembly: Node3D
var _fork: Node3D
var _front_rim: Node3D
var _rear_rim: Node3D
var _needle: Node3D
var _speed_display: Label3D
var _last_mph := -1
var _dial_fraction := 0.0
var _mirrors: Array[MeshInstance3D] = []
var _rear_view: SubViewport
var _rear_camera: Camera3D
var _rear_spare: SubViewport
var _rear_spare_camera: Camera3D
var _rear_previous_pose := Transform3D.IDENTITY
var _rear_blend_remaining := 0.0
var _mirror_countdown := 0.0
var _mirror_request_age := INF
var _view_live := false
var _exhibit_reflection_mix := 1.0
var _mirror_last_position := Vector3.INF
var _mirror_last_heading := Vector3.ZERO
var _mirror_motion_origin := Vector3.INF
var _mirror_motion_heading := Vector3.ZERO
var _mirror_capture := Transform3D.IDENTITY
var _mirror_parent_world: World3D
var _mirrors_enabled := true
var _high_mirrors := false
var _headlamp: SpotLight3D
var _rider_wrists: Array[Node3D] = []
var _rider_forearms: Array[Node3D] = []
var _rider_upper_arms: Array[Node3D] = []
var _rider_continuous_sleeves: Array[MeshInstance3D] = []
var _rider_spine: Node3D
var _rider_upper_shells: Array[MeshInstance3D] = []
const RIDER_SPINE_HOME := Vector3(0,1.017,.132)
const RIDER_EYE_CLEARANCE := .14
const RIDER_VIEW_NECK_HEIGHT := .19
const RIDER_VIEW_NECK_FORWARD := .045
const RIDER_VIEW_OBSTRUCTION_MARGIN := .085
const RIDER_VIEW_TORSO_FOLLOW_LIMIT := .80
const RIDER_VISUAL_DROP_LIMIT := .26
const RIDER_NECK_OVERLAP := .045
const RIDER_NECK_MESH_HEIGHT := .18
const RIDER_NECK_RADIUS := .067
const RIDER_NECK_EYE_OFFSET := .26
var _rider_neck: MeshInstance3D
var _reflection_neck: MeshInstance3D
var _helmet_neck_local := Vector3(0,-.18,.009)
var _reflection_helmet: Node3D
var _marshal_arm_parts: Array[MeshInstance3D] = []
var _marshal_leg_parts: Array[MeshInstance3D] = []
var _rider_hips: MeshInstance3D
var _rider_trousers: Array[MeshInstance3D] = []
var _rider_hips_joints: Array[Node3D] = []
var _rider_shoulders: Array[Node3D] = []
var _rider_boots: Array[Node3D] = []
var _rider_ankles: Array[Marker3D] = []
var _rider_feet: Array[Marker3D] = []
var _peg_contacts: Array[Marker3D] = []
var _pose_tuck := 0.0
var _terrain_up := Vector3.UP
var _idle: AudioStreamPlayer3D
var _drive: AudioStreamPlayer3D
var _show_growl: AudioStreamPlayer3D
var _transition: AudioStreamPlayer3D
var _impacts: AudioStreamPlayer3D
var _mounted := false
var _mount_remaining := 0.0
var _dismount_remaining := 0.0
var _audio := true
var _speed := 0.0
var _rpm := 0.0
var _show_engine_mix := 0.0
var _impact_dip := 0.0
var _back_angle := 0.0
var _front_angle := 0.0
var _mesh_cache: Dictionary = {}
# Allows the comparison fixture to instantiate the byte-exact original art.
var use_sugilite_finish := true
var parked_display := false

func _ready() -> void:
	name = "MotorcyclePresentation"
	_build_chassis()
	if parked_display:
		name = "ParkedMotorcycle"
		return
	_idle = _audio_player("EngineIdle",Vector3(.10,.56,.18))
	_drive = _audio_player("EngineLoad",Vector3(.10,.56,.18))
	_show_growl = _audio_player("ShowEngineResonance",Vector3(.31,.39,.75))
	_transition = _audio_player("IgnitionAndStop",Vector3(.10,.56,.18))
	_impacts = _audio_player("ImpactAudio",Vector3(0,.38,-1.12))
	hide()

func set_mounted(enabled: bool,audible: bool=true,animated: bool=false) -> void:
	if _mounted==enabled:
		return
	_mounted=enabled
	_mount_remaining=MOUNT_SECONDS if enabled and animated and audible else 0.0
	_dismount_remaining=DISMOUNT_SECONDS if not enabled and animated and audible else 0.0
	visible=enabled or _dismount_remaining>0.0
	if not enabled and _dismount_remaining<=0.0 and get_parent() is PLAYER:
		position = Vector3.ZERO
	_speed=0.0
	_pose_tuck=0.0
	_rpm=0.0
	_impact_dip=0.0
	_terrain_up = Vector3.UP
	_assembly.rotation=Vector3.ZERO
	_assembly.position=Vector3(.22,-.32,.08) if _mount_remaining>0.0 else Vector3.ZERO
	_assembly.scale=COMPACT_ART if _mount_remaining>0.0 else Vector3.ONE
	_fork.rotation.y=0.0
	_needle.rotation.y=DIAL_ZERO
	_dial_fraction=0.0
	_set_speed_readout(0.0)
	_pose_rider_arms()
	if enabled and _mirrors_enabled:
		_setup_rear_view()
		_mirror_countdown=0.0
	else:
		_idle_rear_view()
	_set_headlight(enabled and audible)
	_transition.stop()
	_impacts.stop()
	if not enabled:
		_idle.stop()
		_drive.stop()
		_show_growl.stop()
	if audible and _audio:
		_one_shot(_transition,&"start" if enabled else &"stop",-12.0)

func update_ride(delta: float,speed_fraction: float,throttle: float,steering: float,audio_enabled: bool=true,
		gameplay_override: Variant=null) -> void:
	var gameplay_enabled: bool = audio_enabled if gameplay_override==null else bool(gameplay_override)
	_audio=audio_enabled
	if not _audio:
		stop_audio()
	if not _mounted:
		return
	var rider := get_parent() as PLAYER
	if is_instance_valid(rider):
		position = rider.motorcycle_presentation_offset()
	delta=maxf(0.0,delta)
	var speed := clampf(speed_fraction,0.0,1.0)
	var load := clampf(throttle,0.0,1.0)
	var turn := clampf(steering,-1.0,1.0)
	_speed=lerpf(_speed,speed,1.0-exp(-11.0*delta))
	_pose_tuck=lerpf(_pose_tuck,smoothstep(.24,1.0,_speed),1.0-exp(-8.0*delta))
	var measured := maxf(0.0,speed_fraction)
	_set_speed_readout(measured)
	_dial_fraction=lerpf(_dial_fraction,clampf(measured/DIAL_MAX_FRACTION,0.0,1.0),1.0-exp(-11.0*delta))
	_tick_mirrors(delta,gameplay_enabled)
	_set_headlight(gameplay_enabled)
	_impact_dip=maxf(0.0,_impact_dip-delta*2.8)
	# The rider sees the tank and bars bank without forcing camera motion.
	var wanted_up := Vector3.UP
	if is_instance_valid(rider) and rider.is_on_floor():
		wanted_up = rider.global_basis.inverse()*rider.get_floor_normal()
	_terrain_up = _terrain_up.lerp(wanted_up,1.0-exp(-9.0*delta)).normalized()
	var slope_pitch := clampf(atan2(_terrain_up.z,_terrain_up.y),-.65,.65)
	var slope_roll := clampf(-atan2(_terrain_up.x,_terrain_up.y),-.65,.65)
	_assembly.rotation.x = slope_pitch
	var visual_roll := slope_roll+turn*.24*smoothstep(.08,.74,_speed)
	_assembly.rotation.z = lerpf(_assembly.rotation.z,visual_roll,1.0-exp(-8.0*delta))
	if gameplay_enabled:
		_mount_remaining=maxf(0.0,_mount_remaining-delta)
	var settle := smoothstep(0.0,MOUNT_SECONDS,_mount_remaining)
	_assembly.position=Vector3(.22,-.32,.08)*settle+Vector3(0,0,-.064*_impact_dip)
	# Fictional deployable art: length unfolds first, followed by the
	# chassis profile. This never changes the real controller or collision.
	_assembly.scale=Vector3(lerpf(1.,COMPACT_ART.x,settle),lerpf(1.,COMPACT_ART.y,settle),
		lerpf(1.,COMPACT_ART.z,settle*settle))
	_fork.rotation.y = lerpf(_fork.rotation.y,-turn*lerpf(.42,.21,_speed),1.0-exp(-10.0*delta))
	_pose_rider_arms()
	_needle.rotation.y = lerpf(DIAL_ZERO,DIAL_FULL,_dial_fraction)
	# Drive tire rotation from actual travel, not the positive speedometer
	# or the requested gear. The wheels keep rolling forward while braking.
	var rolling_speed := measured*PLAYER.MOTORCYCLE_SPEED
	if is_instance_valid(rider):
		var forward := -rider.global_basis.z
		var planar_forward := Vector2(forward.x,forward.z).normalized()
		rolling_speed = Vector2(rider.velocity.x,rider.velocity.z).dot(planar_forward)
	_front_angle=fposmod(_front_angle+rolling_speed*delta/.333,TAU)
	_back_angle=fposmod(_back_angle+rolling_speed*delta/.334,TAU)
	_front_rim.rotation.x=_front_angle
	_rear_rim.rotation.x=_back_angle
	if _audio:
		_start_loop(_idle,&"idle")
		_start_loop(_drive,&"drive")
		var load_mix := clampf(_speed*.72+load*.37,0.0,1.0)
		_rpm=lerpf(_rpm,load_mix,1.0-exp(-5.8*delta))
		var duck := .48*_impact_dip
		var mix:=_show_engine_mix
		_idle.pitch_scale=(.91+_rpm*.54)*lerpf(1.0,.82,mix)
		_drive.pitch_scale=(.82+_rpm*.74)*lerpf(1.0,.86,mix)
		_idle.volume_db=lerpf(-14.5,-25.0,_rpm)-duck*16.0+mix*4.0
		_drive.volume_db=lerpf(-51.0,-15.0,_rpm)-duck*12.0+mix*6.0
		_update_show_growl(mix,duck)

# A low-register layer of the original fictional sound, using the
# already cached idle recording. No new synthesis or sample allocation.
func _update_show_growl(mix:float,duck:float) -> void:
	if not is_instance_valid(_show_growl):
		return
	if not _mounted or not _audio or mix<=.015:
		_show_growl.stop()
		return
	_start_loop(_show_growl,&"idle")
	_show_growl.pitch_scale=lerpf(.59,.82,_rpm)
	# Keep the additional layer below the main engines and on SFX.
	_show_growl.volume_db=lerpf(-26.0,-22.0,_rpm)+linear_to_db(maxf(.001,mix))-duck*12.0

func tick_dismount_visual(delta: float,enabled: bool) -> void:
	# A brief art-only transition; it never delays the on-foot controller.
	if _mounted or _dismount_remaining<=0.0:
		return
	_dismount_remaining=maxf(0.0,_dismount_remaining-maxf(0.0,delta)) if enabled else 0.0
	var release := 1.0-smoothstep(0.0,DISMOUNT_SECONDS,_dismount_remaining)
	_assembly.position=Vector3(.31,-.47,.14)*release
	_assembly.rotation.z=-.13*release
	_assembly.scale=Vector3.ONE.lerp(COMPACT_ART,release)
	if _dismount_remaining<=0.0:
		hide()
		_assembly.position=Vector3.ZERO
		_assembly.rotation=Vector3.ZERO
		_assembly.scale=Vector3.ONE
		if get_parent() is PLAYER:
			position=Vector3.ZERO

func ram_impact() -> void:
	if not _mounted:
		return
	_impact_dip=1.0
	if _audio:
		_one_shot(_impacts,&"ram",-7.0)

# Menus can suspend the game before its next bike tick, including
# after dismount. Silence only these live SFX, not any preview audio.
func stop_audio() -> void:
	if parked_display:
		return
	_idle.stop()
	_drive.stop()
	_show_growl.stop()
	_transition.stop()
	_impacts.stop()

func _audio_player(label: String, at: Vector3) -> AudioStreamPlayer3D:
	var node := AudioStreamPlayer3D.new()
	node.bus = &"SFX"
	node.name = label
	node.position=at
	node.unit_size=3.0
	node.max_distance=36.0
	_assembly.add_child(node)
	return node

func _one_shot(node: AudioStreamPlayer3D,key: StringName,level: float) -> void:
	node.stream=BIKESOUND.clip(key)
	node.volume_db=level
	node.play()

func _start_loop(node: AudioStreamPlayer3D,key: StringName) -> void:
	if not node.playing:
		node.stream=BIKESOUND.clip(key)
		node.volume_db=-52.0
		node.play()

func _build_chassis() -> void:
	_assembly = _joint(self,"Chassis",Vector3.ZERO)
	var factory_lacquer := _paint("#45786e",.36,.36)
	var factory_dark := _paint("#324f50",.52,.42)
	var dial_trim := _paint("#a6bdb5",.64,.36)
	var factory_rim := _paint("#586366",.68,.49)
	var dial_housing := _paint("#242d31",.48,.61)
	var lacquer: Material = _chassis_finish(true,1.0,.222) if use_sugilite_finish else factory_lacquer
	var lacquer_dark: Material = _chassis_finish(true,.76,.243) if use_sugilite_finish else factory_dark
	var anodized: Material = _chassis_finish(false,1.0,.269) if use_sugilite_finish else dial_trim
	var rim: Material = _chassis_finish(false,.81,.342) if use_sugilite_finish else factory_rim
	var gunmetal: Material = _chassis_finish(false,.51,.414) if use_sugilite_finish else dial_housing
	var rubber := _paint("#222629",.02,.89)
	var tread := _paint("#222629",.02,.89)
	var wheel_zinc := _paint("#a4b0b2",.88,.32)
	var wheel_carbon := ShaderMaterial.new()
	wheel_carbon.shader=CARBON_WEAVE
	var hide := _paint("#242b31",.01,.86)
	var stitch := _paint("#697677",.02,.90)
	var flightcloth := _paint("#303e3d",.03,.89)
	var brass := _paint("#c29456",.60,.49)
	var exterior_trim: Material = anodized if use_sugilite_finish else brass
	var glow := _paint("#962d39",.14,.46,Color("#ff5968"),.42)
	var lens := _paint("#c1d6c2",.28,.30,Color("#e3ffd2"),.44)
	var cyan := _paint("#69a8a2",.29,.45,Color("#8af9e6"),.42)
	var smoked_steel: Material = _chassis_finish(false,.26,.46) if use_sugilite_finish else dial_housing
	var saddle := _paint("#674734",.01,.77)
	_build_bobber_body(lacquer,lacquer_dark,saddle,smoked_steel,gunmetal,rim,anodized,
		rubber,stitch,glow,exterior_trim)
	_rear_rim=_wheel(_assembly,"RearWheel",REAR_VISUAL_AXLE,.334,.253,rubber,tread,wheel_carbon,wheel_zinc)
	var front := FRONT_VISUAL_AXLE
	_fork = _joint(_assembly,"SteerableFront",Vector3(0,1.06,-.90))
	var axle := front-_fork.position
	_front_rim=_wheel(_fork,"FrontWheel",axle,.333,.204,rubber,tread,wheel_carbon,wheel_zinc)
	for side: float in [-1,1]:
		var up := Vector3(side*.168,.103,.026)
		var low := axle+Vector3(side*.150,0,0)
		_rod(_fork,"ForkOuter",up,low.lerp(up,.39),.062,.063,smoked_steel)
		_rod(_fork,"ForkInner",low.lerp(up,.44),low,.043,.045,anodized)
	# Longer raked stanchions stay linked to the original steerable pivot.
	# A modest lower bridge ties the wider reach together visibly.
	var bridge_y := axle.y*.55+.036
	var bridge_z := axle.z*.55+.045
	_rod(_fork,"RakeBridge",Vector3(-.141,bridge_y,bridge_z),Vector3(.141,bridge_y,bridge_z),
		.031,.031,gunmetal)
	_rod(_fork,"ForkCrown",Vector3(-.201,.080,.012),Vector3(.201,.080,.012),.055,.055,smoked_steel)
	# Real front mudguard follows the arc of the wheel.
	_fender(_fork,axle+.006*Vector3.UP,.371,.239,lacquer,-1.01,1.10,.048)
	_fender(_assembly,REAR_VISUAL_AXLE+.001*Vector3.UP,.374,.286,lacquer_dark,-.93,1.15,.056)
	# Between the crown and headlamp shell so the cutaway side view
	# shows an actual mounted lamp rather than a floating cylinder.
	for side: float in [-1.0,1.0]:
		_rod(_fork,"HeadlampStay",Vector3(side*.103,.077,.004),Vector3(side*.061,.109,-.255),.021,.017,smoked_steel)
	_rod(_fork,"HeadlampHousing",Vector3(0,.104,-.230),Vector3(0,.124,-.355),.100,.090,smoked_steel)
	_rod(_fork,"HeadlampLens",Vector3(0,.123,-.349),Vector3(0,.127,-.375),.078,.075,lens)
	if not parked_display:
		_build_headlight()
	_rod(_fork,"HandlebarCross",Vector3(-.189,.171,.024),Vector3(.189,.171,.024),.027,.027,gunmetal)
	var bar_panels := _rosewood_finish(1.08)
	bar_panels.set_shader_parameter(&"turned_stock",true)
	_rosewood_sleeve("RosewoodCrossSleeve",Vector3(-.189,.171,.024),Vector3(.189,.171,.024),.027,.027,.007,bar_panels)
	for side: float in [-1.0,1.0]:
		var wrist := Vector3(side*.29,.196,.073)
		var tip := Vector3(side*.486,.208,.155)
		_rod(_fork,"HandlebarRise",Vector3(side*.107,.151,-.008),wrist,.025,.025,anodized)
		_rod(_fork,"HandlebarGrip",wrist,tip,.035,.036,rubber)
		_rod(_fork,"BarEndWeight",tip.lerp(wrist,.06),tip+(tip-wrist)*.11,.037,.034,anodized)
		# The brake/clutch lever is a separate silhouette beyond the grip.
		_rod(_fork,"LeverHinge",wrist+Vector3(0,.010,-.010),wrist+Vector3(0,.004,-.076),.020,.015,gunmetal)
		_rod(_fork,"LeverBlade",wrist+Vector3(0,.003,-.072),tip+Vector3(-side*.025,-.002,-.087),.010,.009,anodized)
		_rosewood_sleeve("RosewoodRiseSleeve",Vector3(side*.107,.151,-.008),wrist,.025,.025,.006,bar_panels)
		_rosewood_sleeve("RosewoodGripSleeve",wrist,tip,.035,.036,.004,bar_panels)
		_rosewood_sleeve("RosewoodEndSleeve",tip.lerp(wrist,.06),tip+(tip-wrist)*.11,.037,.034,.004,bar_panels)
		_rosewood_sleeve("RosewoodLeverSleeve",wrist+Vector3(0,.003,-.072),
			tip+Vector3(-side*.025,-.002,-.087),.010,.009,.003,bar_panels)
		var center := wrist.lerp(tip,.55)
		var guide := _joint(_fork,"LeftGripContact" if side<0.0 else "RightGripContact",center)
		var along := (tip-wrist).normalized()*side
		var across := along.cross(Vector3.UP).normalized()
		guide.basis = Basis(along,across.cross(along),across)
		if not parked_display:
			var marshal_hand := _paint("#42483e",.53,.51)
			var marshal_knuckle := _paint("#b78550",.69,.43)
			_rider_wrists.append(_gloved_grip(guide,side,marshal_hand,marshal_knuckle))
			_rider_forearms.append(_joint(_assembly,"RiderForearmContact",Vector3.ZERO))
			_rider_upper_arms.append(_joint(_assembly,"RiderUpperArmContact",Vector3.ZERO))
	if not parked_display:
		_build_rider(flightcloth,hide,stitch)
	var pyrite_housing := _pyrite(false)
	var pyrite_bezel := _pyrite(true)
	_add_mirror(-1.0,pyrite_housing,pyrite_bezel,anodized)
	_add_mirror(1.0,pyrite_housing,pyrite_bezel,anodized)
	var cluster := _joint(_fork,"InstrumentCluster",Vector3(0,.224,-.070))
	# Positive tilt points the face up and back at the rider instead of
	# looking away along the fender. Black recess and monochrome type keep
	# the number readable in daylight, shade, and tunnel lighting.
	cluster.rotation.x = .93
	_rod(cluster,"DialHousing",Vector3(0,-.024,0),Vector3(0,.027,0),.121,.125,dial_housing)
	_rod(cluster,"DialBezel",Vector3(0,.024,0),Vector3(0,.034,0),.124,.121,dial_trim)
	_rod(cluster,"DialFace",Vector3(0,.034,0),Vector3(0,.038,0),.113,.113,rubber)
	for i in 9:
		var at := float(i)/8.0
		var bearing := lerpf(DIAL_ZERO,DIAL_FULL,at)
		var radial := Vector3(-sin(bearing),0,-cos(bearing))
		_rod(cluster,"GaugeGraduation",Vector3(0,.041,DIAL_PIVOT.z)+radial*.081,Vector3(0,.041,DIAL_PIVOT.z)+radial*(.099 if i%2==0 else .090),.003,.003,lens)
	_needle = _joint(cluster,"SpeedNeedle",DIAL_PIVOT)
	_needle.rotation.y=DIAL_ZERO
	_box(_needle,"Needle",Vector3(0,0,-.043),Vector3(.006,.004,.064),glow)
	_rod(cluster,"NeedleHub",Vector3(0,.042,-.011),Vector3(0,.052,-.011),.010,.010,brass)
	_speed_display = _cluster_text(cluster,"SpeedReadout","000",Vector3(0,.045,.050),.00174,38,Color("#d1ffed"))
	_cluster_text(cluster,"SpeedUnits","MPH",Vector3(0,.044,.086),.00082,30,Color("#9bbbb0"))
	if not parked_display:
		_mark_bike_visuals(_assembly)
		_pose_rider_arms()

func _build_bobber_body(stone: Material,shade: Material,saddle: Material,
		dark_steel: Material,block: Material,milled: Material,bright: Material,
		rubber: Material,seam: Material,red_light: Material,badge: Material) -> void:
	# A high teardrop crown falls toward the open steering head. Rear
	# lower edge and short pinched nose let the frame read beside the tank.
	var tank_rings := [
		Vector4(-.104,1.022,.088,.073),
		Vector4(-.286,1.081,.187,.126),
		Vector4(-.464,1.157,.268,.169),
		Vector4(-.665,1.190,.306,.174),
		Vector4(-.828,1.156,.245,.137),
		Vector4(-.970,1.111,.137,.092),
		Vector4(-1.120,1.047,.042,.047)]
	_loft(_assembly,"FuelTank",tank_rings,stone)
	_rod(_assembly,"TankCap",Vector3(0,1.343,-.658),Vector3(0,1.383,-.658),.060,.056,bright)
	_rod(_assembly,"TankCapInset",Vector3(0,1.381,-.658),Vector3(0,1.393,-.658),.041,.041,dark_steel)
	# The original rider's pelvis remains seated at y=.915-.985 and the
	# short saddle kicks up only at the tail; it never moves the rider rig.
	_loft(_assembly,"SaddleSubframe",[
		Vector4(-.21,.901,.073,.036),Vector4(-.1,.894,.140,.040),
		Vector4(.10,.890,.172,.040),Vector4(.27,.935,.150,.041),
		Vector4(.36,.961,.089,.038)],dark_steel)
	# Keep the rider on the original leather and chassis below it. This
	# shallow shaped wooden pan is separate, visible under the leather edge.
	var rosewood := _rosewood_finish(1.0)
	_loft(_assembly,"RosewoodSaddlePan",[
		Vector4(-.213,.909,.075,.013),Vector4(-.115,.910,.150,.016),
		Vector4(.04,.909,.181,.018),Vector4(.204,.929,.175,.018),
		Vector4(.302,.957,.137,.017),Vector4(.359,.972,.075,.014)],rosewood)
	_loft(_assembly,"RiderSaddle",[
		Vector4(-.217,.922,.065,.027),Vector4(-.11,.924,.125,.035),
		Vector4(.05,.927,.155,.034),Vector4(.20,.943,.153,.034),
		Vector4(.304,.974,.123,.028),Vector4(.363,.986,.059,.021)],saddle)
	var tail_rings := [
		Vector4(.34,.820,.113,.063),Vector4(.49,.804,.145,.054),
		Vector4(.67,.783,.109,.052),Vector4(.782,.749,.068,.033)]
	_loft(_assembly,"TailFairing",tail_rings,shade)
	_box(_assembly,"TailLamp",Vector3(0,.755,.784),Vector3(.127,.032,.031),red_light)
	for side: float in [-1.0,1.0]:
		_side_panel(side,stone,rosewood)
		_rosewood_shoulder("RosewoodTankPlate",tank_rings,side,
			[Vector4(1.05,1.17,1.24,0),Vector4(2.0,.61,1.87,0),Vector4(3.0,.47,1.99,0),
			Vector4(4.0,.58,1.89,0),Vector4(4.92,1.05,1.40,0)],rosewood)
		_rosewood_shoulder("RosewoodTailPlate",tail_rings,side,
			[Vector4(.22,.27,.66,0),Vector4(1.0,.22,1.89,0),
			Vector4(2.0,.29,1.64,0),Vector4(2.65,.53,.95,0)],rosewood)
		var mid := Vector3(side*.198,.452,-.336)
		_rod(_assembly,"CradleFront",Vector3(side*.165,1.033,-.973),mid,.061,.053,dark_steel)
		_rod(_assembly,"CradleLower",mid,Vector3(side*.168,.486,.311),.053,.045,dark_steel)
		_rod(_assembly,"UpperFrame",Vector3(side*.146,.854,.491),Vector3(side*.184,1.028,-.864),.046,.048,dark_steel)
		_rod(_assembly,"RearSwingArm",Vector3(side*.184,.483,.118),REAR_VISUAL_AXLE+Vector3(side*.179,0,0),.063,.055,dark_steel)
		_rod(_assembly,"RearDamper",Vector3(side*.152,.777,.392),Vector3(side*.153,.442,.682),.047,.034,block)
		_rod(_assembly,"FenderStay",Vector3(side*.209,.414,.749),Vector3(side*.136,.659,.704),.020,.018,dark_steel)
		_rod(_assembly,"FootPeg",Vector3(side*.165,.53,.13),Vector3(side*.284,.53,.13),.026,.024,rubber)
		_box(_assembly,"TankGraphics",Vector3(side*.295,1.189,-.695),Vector3(.016,.012,.159),badge,Vector3(0,side*-.18,0))
		_rod(_assembly,"SaddleStitch",Vector3(side*.112,.938,-.053),Vector3(side*.142,.957,.199),.0045,.0045,seam)
	_engine_block(dark_steel,block,milled)

func _side_panel(side:float,stone: Material,wood: Material) -> void:
	## One low-poly sculpted cover per side with an angular leading edge.
	var shape := SurfaceTool.new()
	shape.begin(Mesh.PRIMITIVE_TRIANGLES)
	var points := [
		Vector3(side*.172,.885,-.148),Vector3(side*.186,.879,.290),
		Vector3(side*.194,.659,.105),Vector3(side*.194,.700,-.114)]
	var dome := Vector3(side*.247,.809,.089)
	for i in 4:
		var next := (i+1)%4
		var tri := [points[i],dome,points[next]] if side>0.0 else [points[i],points[next],dome]
		for vertex: Vector3 in tri:
			shape.add_vertex(vertex)
	shape.generate_normals()
	_part(_assembly,"SugiliteSideCover",shape.commit(),stone,Vector3.ZERO)
	# Route the small inlay inside the existing top facet, not through its
	# chamfer or out across the painted hide. It hugs the actual triangle.
	var anchor_a: Vector3 = points[0]
	var anchor_b: Vector3 = points[1]
	var feature := PackedVector3Array()
	var normal := (anchor_b-anchor_a).cross(dome-anchor_a).normalized()
	if normal.x*side<0.0:
		normal=-normal
	for param: Vector2 in [Vector2(.09,.42),Vector2(.19,.17),Vector2(.78,.17),Vector2(.90,.43),Vector2(.78,.73),Vector2(.20,.73)]:
		feature.append(anchor_a.lerp(anchor_b,param.x).lerp(dome,param.y))
	var center := Vector3.ZERO
	for vertex: Vector3 in feature:
		center+=vertex/float(feature.size())
	var outer := PackedVector3Array()
	var crown := PackedVector3Array()
	var base := PackedVector3Array()
	for vertex: Vector3 in feature:
		base.append(vertex+normal*.0045)
		outer.append(vertex+normal*.011)
		crown.append(vertex.lerp(center,.11)+normal*.016)
	var plate := SurfaceTool.new()
	plate.begin(Mesh.PRIMITIVE_TRIANGLES)
	for i in feature.size():
		var n := (i+1)%feature.size()
		_wood_face(plate,center+normal*.016,crown[i],crown[n],normal)
		_wood_face(plate,center+normal*.0045,base[n],base[i],-normal)
		var edge := (feature[i]+feature[n])*.5-center
		_wood_quad(plate,crown[i],crown[n],outer[i],outer[n],edge+normal*.4)
		_wood_quad(plate,outer[i],outer[n],base[i],base[n],edge)
	_part(_assembly,"RosewoodSidePlate",plate.commit(),wood,Vector3.ZERO)


func _wood_face(out: SurfaceTool,a: Vector3,b: Vector3,c: Vector3,towards: Vector3) -> void:
	# Godot faces use clockwise winding; explicit normals keep bevels crisp.
	var n := (c-a).cross(b-a).normalized()
	if n.dot(towards)<0.0:
		n=-n
		for vertex: Vector3 in [a,c,b]:
			out.set_normal(n)
			out.add_vertex(vertex)
	else:
		for vertex: Vector3 in [a,b,c]:
			out.set_normal(n)
			out.add_vertex(vertex)

func _wood_quad(out: SurfaceTool,a: Vector3,b: Vector3,c: Vector3,d: Vector3,towards: Vector3) -> void:
	_wood_face(out,a,b,c,towards)
	_wood_face(out,c,b,d,towards)

func _shoulder_point(rings: Array,row: float,slot: float,side: float,clearance: float) -> Vector3:
	var i := mini(floori(row),rings.size()-2)
	var t := row-float(i)
	var a: Vector4 = rings[i]
	var b: Vector4 = rings[i+1]
	# Angles are evaluated on the loft's actual planar facets, not on an
	# imagined inflated ellipse. Caps sit above the original, continuous tank.
	var j := floorf(slot)
	var f := slot-j
	var u := j*TAU/14.0
	var v := (j+1.0)*TAU/14.0
	var p := _ellipse(a,u).lerp(_ellipse(a,v),f).lerp(_ellipse(b,u).lerp(_ellipse(b,v),f),t)
	var lift := Vector3(cos(slot*TAU/14.0),sin(slot*TAU/14.0),0)*clearance
	return Vector3(side*(p.x+lift.x),p.y+lift.y,p.z)

func _rosewood_shoulder(label: String,rings: Array,side: float,sections: Array[Vector4],wood: Material) -> void:
	# Four cross samples at the front, rear and along every underlying hull
	# ring. Crown and underside have a separate stepped bevel on all edges.
	var surface := SurfaceTool.new()
	surface.begin(Mesh.PRIMITIVE_TRIANGLES)
	var lower: Array[PackedVector3Array] = []
	var bevel: Array[PackedVector3Array] = []
	var crown: Array[PackedVector3Array] = []
	for i in sections.size():
		var r := sections[i]
		var slot_full := PackedVector3Array()
		var slot_edge := PackedVector3Array()
		var slot_top := PackedVector3Array()
		for j in 5:
			var t := float(j)*.25
			var slot := lerpf(r.y,r.z,t)
			var inset := minf(.084,(r.z-r.y)*.32)
			var inset_row := r.x + (.054 if i==0 else (-.054 if i==sections.size()-1 else 0.0))
			slot_full.append(_shoulder_point(rings,r.x,slot,side,.009))
			slot_edge.append(_shoulder_point(rings,r.x,slot,side,.018))
			slot_top.append(_shoulder_point(rings,inset_row,lerpf(r.y+inset,r.z-inset,t),side,.026))
		lower.append(slot_full)
		bevel.append(slot_edge)
		crown.append(slot_top)
	var up := Vector3(side*.67,.74,0)
	for i in sections.size()-1:
		for j in 4:
			_wood_quad(surface,crown[i][j],crown[i][j+1],crown[i+1][j],crown[i+1][j+1],up)
			_wood_quad(surface,lower[i][j],lower[i][j+1],lower[i+1][j],lower[i+1][j+1],-up)
		for j in [0,4]:
			var out := Vector3(side*.68,-.66,0) if j==0 else Vector3(-side*.58,.82,0)
			_wood_quad(surface,crown[i][j],crown[i+1][j],bevel[i][j],bevel[i+1][j],out+up*.25)
			_wood_quad(surface,bevel[i][j],bevel[i+1][j],lower[i][j],lower[i+1][j],out)
	for i in [0,sections.size()-1]:
		var out := Vector3(0,0,signf(rings[0].x-rings[-1].x)*(1.0 if i==0 else -1.0))
		for j in 4:
			_wood_quad(surface,crown[i][j],crown[i][j+1],bevel[i][j],bevel[i][j+1],out+up*.25)
			_wood_quad(surface,bevel[i][j],bevel[i][j+1],lower[i][j],lower[i][j+1],out)
	_part(_assembly,label,surface.commit(),wood,Vector3.ZERO)

func _rosewood_sleeve(label: String,a: Vector3,b: Vector3,r1: float,r2: float,thickness: float,wood: Material) -> void:
	# Actual add-on two-piece clamshell. Narrow breaks reveal the core
	# rod, with the original hand anchor and all control parts untouched.
	var surface := SurfaceTool.new()
	surface.begin(Mesh.PRIMITIVE_TRIANGLES)
	var length := a.distance_to(b)
	for half in 2:
		var rings: Array[PackedVector3Array]=[]
		for row in 6:
			var t: float = [.022,.022,.070,.930,.978,.978][row]
			var offset: float = [0.0,.64,1.0,1.0,.64,0.0][row]
			var y := (t-.5)*length
			var radius := lerpf(r1,r2,t)+.0006+thickness*offset
			var ring := PackedVector3Array()
			for j in 7:
				var angle := PI*half + .062 + (PI-.124)*float(j)/6.0
				ring.append(Vector3(cos(angle)*radius,y,sin(angle)*radius))
			rings.append(ring)
		for row in 5:
			for j in 6:
				var outward := Vector3(rings[row][j].x,0,rings[row][j].z).normalized()
				if row==0 or row==4:
					outward=Vector3.DOWN if row==0 else Vector3.UP
				_wood_quad(surface,rings[row][j],rings[row][j+1],rings[row+1][j],rings[row+1][j+1],outward)
		for j in [0,6]:
			var rib := rings[3][j]
			var tangent := Vector3(-rib.z,0,rib.x).normalized()*(1.0 if j==6 else -1.0)
			for pair: Vector2i in [Vector2i(0,1),Vector2i(1,2),Vector2i(2,3),Vector2i(3,4),Vector2i(4,5)]:
				# Inner seam caps meet the hidden original cylinder.
				var x := rings[pair.x][j]
				var y := rings[pair.y][j]
				var x_inner := Vector3(x.x*.89,x.y,x.z*.89)
				var y_inner := Vector3(y.x*.89,y.y,y.z*.89)
				_wood_quad(surface,x,y,x_inner,y_inner,tangent)
	var sleeve := _part(_fork,label,surface.commit(),wood,(a+b)*.5)
	sleeve.basis=Basis(Quaternion(Vector3.UP,(b-a).normalized()))


func _engine_block(dark_steel: Material,body:Material,edge:Material) -> void:
	# Stylized V silhouette in profile, independent of the player's movement.
	# Layered finishes give the fin edges and round center a separate read.
	var pivot := Vector3(0,.531,-.304)
	_rod(_assembly,"LowerEngineCase",Vector3(-.204,.525,-.288),Vector3(.204,.525,-.288),
		.181,.176,dark_steel)
	for lobe in 2:
		var sign_z := -1.0 if lobe==0 else 1.0
		var direction := Vector3(0,.875,sign_z*.49).normalized()
		var length := .317
		var hub := pivot+direction*.081+Vector3(0,0,sign_z*.023)
		_rod(_assembly,"VeeCylinderBarrel",hub,hub+direction*length,.128,.104,body)
		var roll := atan2(direction.z,direction.y)
		for k in 5:
			var t := .060 + float(k)*.043
			var w := .336 - float(k)*.012
			_box(_assembly,"VeeCoolingFin",hub+direction*t,Vector3(w,.023,.228),edge,Vector3(roll,0,0))
		_box(_assembly,"RockerCover",hub+direction*.319,Vector3(.348,.082,.183),dark_steel,Vector3(roll,0,0))
		_box(_assembly,"RockerCap",hub+direction*.357,Vector3(.292,.025,.151),edge,Vector3(roll,0,0))
	for side: float in [-1.0,1.0]:
		_rod(_assembly,"VeeCenterCover",Vector3(side*.156,.657,-.332),Vector3(side*.248,.657,-.332),.171,.165,dark_steel)
		_rod(_assembly,"VeeCoverBand",Vector3(side*.248,.657,-.332),Vector3(side*.267,.657,-.332),.165,.157,edge)
		_rod(_assembly,"VeeCoverFace",Vector3(side*.263,.657,-.332),Vector3(side*.281,.657,-.332),.139,.137,body)
		_rod(_assembly,"VeeCoverCenter",Vector3(side*.279,.657,-.332),Vector3(side*.289,.657,-.332),.049,.046,dark_steel)
	# Paired low sweeps read clearly past the case, then terminate near the
	# same rear axle position. All elements are draw meshes, not colliders.
	for route in 2:
		var height := .307+float(route)*.119
		var inlet := Vector3(.149,.703,-.549+float(route)*.383)
		var knee := Vector3(.286,height+.088,-.455+float(route)*.420)
		var sweep := Vector3(.318,height,-.195+float(route)*.368)
		var outlet := Vector3(.340,height+.014,.788+float(route)*.020)
		_rod(_assembly,"SweepHeader",inlet,knee,.038,.035,body)
		_rod(_assembly,"SweepBend",knee,sweep,.043,.049,body)
		_rod(_assembly,"TwinExhaust",sweep,outlet,.059,.061,dark_steel)
		_rod(_assembly,"TwinExhaustRing",outlet-Vector3.BACK*.031,outlet+Vector3.BACK*.015,.061,.061,edge)
		_rod(_assembly,"TwinExhaustOutlet",outlet+Vector3.BACK*.012,outlet+Vector3.BACK*.023,.047,.047,dark_steel)

func _cluster_text(parent: Node3D,label: String,copy: String,at: Vector3,size: float,points: int,ink: Color) -> Label3D:
	var glyph := Label3D.new()
	glyph.name=label
	glyph.text=copy
	glyph.position=at
	glyph.rotation.x=-PI*.5
	glyph.pixel_size=size
	glyph.font_size=points
	glyph.modulate=ink
	glyph.outline_size=0
	glyph.no_depth_test=false
	parent.add_child(glyph)
	return glyph

func _set_speed_readout(fraction: float) -> void:
	var mph := roundi(fraction*PLAYER.MOTORCYCLE_SPEED*MPS_TO_MPH)
	if mph!=_last_mph:
		_last_mph=mph
		_speed_display.text="%03d"%mph

func _pyrite(bezel: bool) -> ShaderMaterial:
	var material := ShaderMaterial.new()
	material.shader = PYRITE
	material.set_shader_parameter(&"bezel",bezel)
	return material

func _build_headlight() -> void:
	# The lens is still a mesh. This projector lights real surfaces, does
	# not cast a second set of shadows, and uses only ordinary world geometry.
	_headlamp = SpotLight3D.new()
	_headlamp.name = "HeadlampProjector"
	_headlamp.position = Vector3(0,.125,-.396)
	_headlamp.rotation.x = -.18
	_headlamp.light_color = Color("#fff0ce")
	_headlamp.light_energy = 10.0
	_headlamp.spot_range = 64.0
	_headlamp.spot_angle = 29.0
	_headlamp.spot_angle_attenuation = 1.58
	_headlamp.spot_attenuation = 1.05
	_headlamp.light_cull_mask = 1
	_headlamp.shadow_enabled = false
	_headlamp.hide()
	_fork.add_child(_headlamp)

func set_show_engine_mix(strength:float) -> void:
	_show_engine_mix=clampf(strength,0.0,1.0)

func set_party_headlight(phase:float,strength:float,red:bool=false,red_mix:float=-1.0) -> void:
	if is_instance_valid(_headlamp):
		var palette:=preload("res://scripts/party_palette.gd")
		var tint:=palette.tint(phase,.85).lerp(Color("#ff2424"),smoothstep(0.0,1.0,red_mix if red_mix>=0.0 else float(red)))
		_headlamp.light_color=Color("#fff0ce").lerp(tint,smoothstep(0.0,1.0,strength))

func _set_headlight(on: bool) -> void:
	if is_instance_valid(_headlamp) and _headlamp.visible != on:
		_headlamp.visible = on

func _add_mirror(side: float,metal: Material,trim: Material,stay: Material) -> void:
	var base := Vector3(side*.245,.177,.043)
	var joint := Vector3(side*.433,.402,.038)
	var side_name := "Left" if side<0 else "Right"
	var pod := _joint(_fork,side_name+"Mirror",joint+Vector3(side*.064,.016,0))
	pod.rotation=Vector3(-.31,-side*.18,side*.11)
	# Fasten the stalk to the road-facing back, below the inset. The
	# old endpoint stopped inside the lower rider-facing glass outline.
	var socket_local := Vector3(-side*.056,-.052,-.024)
	var socket := pod.transform*socket_local
	_rod(_fork,"MirrorStay"+side_name,base,socket,.012,.009,stay)
	_part(pod,"MirrorHousing",_mirror_profile(Vector2(.130,.076),.006,.029),metal,Vector3.ZERO)
	_part(pod,"MirrorTrim",_mirror_profile(Vector2(.119,.065),.011,.008),trim,Vector3.ZERO)
	# Trim is a solid disk. Put the live inset on the rider-facing
	# side, not behind the rim's face plane.
	var face := _part(pod,"RearViewGlass",_mirror_profile(Vector2(.106,.052),.0085),null,Vector3(0,0,.006))
	var glass := ShaderMaterial.new()
	# Both parked and ridden glass must be excluded from every reflection.
	face.layers=1<<(MOTION_LAYER-1)
	glass.shader=MIRROR_GLASS
	# The reversed camera sees the rider's physical left on screen
	# right. Use that half for the left mirror, then flip it in glass.
	glass.set_shader_parameter("side_offset",-side*MIRROR_SIDE_OFFSET)
	face.material_override=glass
	_mirrors.append(face)

func _mirror_profile(half: Vector2,z: float,depth: float=0.0) -> Mesh:
	var canvas := SurfaceTool.new()
	canvas.begin(Mesh.PRIMITIVE_TRIANGLES)
	var outline := [Vector2(-.87,-1),Vector2(.81,-1),Vector2(1,-.62),Vector2(1,.56),
		Vector2(.79,1),Vector2(-.78,1),Vector2(-1,.58),Vector2(-1,-.58)]
	for i in outline.size():
		for point: Vector2 in [Vector2.ZERO,outline[(i+1)%outline.size()],outline[i]]:
			canvas.set_uv(point*.5+Vector2(.5,.5))
			canvas.set_normal(Vector3.BACK)
			canvas.add_vertex(Vector3(point.x*half.x,point.y*half.y,z))
		if depth>0.0:
			var a: Vector2 = outline[i]
			var b: Vector2 = outline[(i+1)%outline.size()]
			var normal := Vector3((b-a).y, -(b-a).x,0).normalized()
			var vertices := [Vector3(a.x*half.x,a.y*half.y,z),Vector3(b.x*half.x,b.y*half.y,z),
				Vector3(b.x*half.x*.89,b.y*half.y*.83,z-depth),Vector3(a.x*half.x*.89,a.y*half.y*.83,z-depth)]
			for corner: int in [0,1,2,0,2,3]:
				var point: Vector3 = vertices[corner]
				canvas.set_uv(Vector2(point.x/half.x*.5+.5,point.y/half.y*.5+.5))
				canvas.set_normal(normal)
				canvas.add_vertex(point)
	return canvas.commit()

func _mark_bike_visuals(branch: Node) -> void:
	if branch is VisualInstance3D:
		var is_glass := branch is MeshInstance3D and _mirrors.has(branch as MeshInstance3D)
		var layer := MOTION_LAYER if is_glass else BIKE_BODY_LAYER
		# The fitted neck is a sibling of the helmet, in assembly space.
		# Preserve its reflection-only layer through the recursive assignment.
		if branch==_reflection_neck or (is_instance_valid(_reflection_helmet) and _reflection_helmet.is_ancestor_of(branch)):
			layer=PLAYER.LOWER_SUIT.REFLECTION_HEAD_LAYER
		(branch as VisualInstance3D).layers=1<<(layer-1)
	for child: Node in branch.get_children():
		_mark_bike_visuals(child)

func _mirror_uses_web_budget() -> bool:
	return OS.has_feature("web")

func _setup_rear_view() -> void:
	if is_instance_valid(_rear_view):
		return
	# Only one scene pass per request, shared by both mirrors. The desktop
	# standby retains the last image for handoff and never renders alongside
	# the active target. Web keeps the original single low-cost texture.
	var sharp := _high_mirrors and not _mirror_uses_web_budget()
	_rear_view = _new_rear_target("RearViewFeed",DESKTOP_MIRROR_SIZE if sharp else MIRROR_SIZE)
	_rear_camera = _rear_view.get_camera_3d()
	if not parked_display and not _mirror_uses_web_budget():
		_rear_spare = _new_rear_target("RearViewStandby",_rear_view.size)
		_rear_spare_camera = _rear_spare.get_camera_3d()
	_share_rear_world()
	_bind_rear_glass()

func _new_rear_target(label: String,size_: Vector2i) -> SubViewport:
	var target := SubViewport.new()
	target.name = label
	target.size = size_
	target.render_target_clear_mode = SubViewport.CLEAR_MODE_ALWAYS
	target.render_target_update_mode = SubViewport.UPDATE_DISABLED
	target.positional_shadow_atlas_size = 0
	add_child(target)
	var camera := Camera3D.new()
	camera.name = "RearViewCamera"
	camera.keep_aspect = Camera3D.KEEP_WIDTH
	camera.fov = MIRROR_CAPTURE_FOV
	camera.near = .16
	camera.far = 156.0
	camera.set_cull_mask_value(MOTION_LAYER,false)
	# Keep the local bike out of its own rear feed, while allowing the
	# separate Atrium capture to see the mounted body and chassis.
	camera.set_cull_mask_value(BIKE_BODY_LAYER,false)
	camera.set_cull_mask_value(PLAYER.LOWER_SUIT.REFLECTION_HEAD_LAYER,false)
	target.add_child(camera)
	camera.make_current()
	return target

func _share_rear_world() -> void:
	var live_world := get_world_3d()
	if is_instance_valid(live_world) and _mirror_parent_world != live_world:
		_mirror_parent_world = live_world
		_rear_view.world_3d = live_world
		if is_instance_valid(_rear_spare):
			_rear_spare.world_3d = live_world
		_idle_rear_view()

func _bind_rear_glass() -> void:
	for face: MeshInstance3D in _mirrors:
		var glass := face.material_override as ShaderMaterial
		glass.set_shader_parameter(&"rear_view",_rear_view.get_texture())
		if is_instance_valid(_rear_spare):
			glass.set_shader_parameter(&"previous_view",_rear_spare.get_texture())
		glass.set_shader_parameter(&"filter_rear_edges",not _mirror_uses_web_budget())

func _swap_rear_targets() -> void:
	_rear_view.render_target_update_mode = SubViewport.UPDATE_DISABLED
	var saved_view := _rear_view
	var saved_camera := _rear_camera
	_rear_view = _rear_spare
	_rear_camera = _rear_spare_camera
	_rear_spare = saved_view
	_rear_spare_camera = saved_camera
	_bind_rear_glass()

func _enable_glass(enabled: bool) -> void:
	if _view_live == enabled:
		return
	_view_live = enabled
	for face: MeshInstance3D in _mirrors:
		face.material_override.set_shader_parameter(&"feed_enabled",enabled)

static func exhibit_reflection_weight(distance: float) -> float:
	return 1.0-smoothstep(EXHIBIT_MIRROR_FADE_START,EXHIBIT_MIRROR_RANGE,distance)

func _set_exhibit_reflection_mix(value: float) -> void:
	if is_equal_approx(_exhibit_reflection_mix,value):
		return
	_exhibit_reflection_mix=value
	for face: MeshInstance3D in _mirrors:
		face.material_override.set_shader_parameter(&"exhibit_reflection_mix",value)

func _idle_rear_view() -> void:
	_enable_glass(false)
	if parked_display:
		_set_exhibit_reflection_mix(0.0)
	_mirror_countdown = 0.0
	_mirror_request_age = INF
	_mirror_last_position = Vector3.INF
	_mirror_motion_origin = Vector3.INF
	_mirror_motion_heading = Vector3.ZERO
	_rear_blend_remaining = 0.0
	if is_instance_valid(_rear_view):
		_rear_view.render_target_update_mode = SubViewport.UPDATE_DISABLED
	if is_instance_valid(_rear_spare):
		_rear_spare.render_target_update_mode = SubViewport.UPDATE_DISABLED

func set_mirrors_enabled(enabled: bool) -> void:
	if enabled == _mirrors_enabled:
		return
	_mirrors_enabled = enabled
	_idle_rear_view()

func set_mirror_quality(value: int) -> void:
	var sharp := value==2 and not _mirror_uses_web_budget()
	if sharp!=_high_mirrors:
		_high_mirrors = sharp
		_idle_rear_view()
		for target: SubViewport in [_rear_view,_rear_spare]:
			if is_instance_valid(target):
				target.queue_free()
		_rear_view = null
		_rear_camera = null
		_rear_spare = null
		_rear_spare_camera = null
		_mirror_parent_world = null
	set_mirrors_enabled(value!=0)

func tick_parked_mirrors(delta: float,observer: Vector3,enabled: bool) -> void:
	# Exhibit-only, explicitly driven by the active game room; no audio,
	# physics, rider or independent processing on the preview model.
	if not parked_display or not is_instance_valid(_assembly):
		return
	var distance := observer.distance_to(global_position)
	if not enabled or not _mirrors_enabled or not is_visible_in_tree() or distance>=EXHIBIT_MIRROR_RANGE:
		if is_instance_valid(_rear_view):
			_idle_rear_view()
		return
	if not is_instance_valid(_rear_view):
		_setup_rear_view()
	_share_rear_world()
	_set_exhibit_reflection_mix(exhibit_reflection_weight(distance))
	_mirror_countdown-=maxf(delta,0.0)
	if _mirror_countdown>0.0:
		return
	var pose := _assembly.global_transform
	var rear := pose.basis.z.normalized()
	var at := pose*MIRROR_LOCAL_OFFSET
	var current := Transform3D(Basis.looking_at(rear*9.0+Vector3.DOWN*.62),at)
	_mirror_capture=current
	_rear_camera.global_transform=current
	_mirror_countdown=EXHIBIT_MIRROR_INTERVAL
	_rear_view.render_target_update_mode=SubViewport.UPDATE_ONCE
	_project_rear_view(current)
	_enable_glass(true)

func _tick_mirrors(delta: float,enabled: bool) -> void:
	if not enabled or not _mirrors_enabled:
		_idle_rear_view()
		return
	if not is_instance_valid(_rear_view):
		_setup_rear_view()
	_share_rear_world()
	# Request no more than a small fixed number of rear passes. Statically
	# refresh to reflect world motion as well as promoting refresh on turns.
	var web := _mirror_uses_web_budget()
	var sharp := _high_mirrors and not web
	_mirror_request_age += delta
	_mirror_countdown -= delta
	_rear_blend_remaining = maxf(0.0,_rear_blend_remaining-delta)
	var at := to_global(MIRROR_LOCAL_OFFSET)
	var rear := Vector3(global_basis.z.x,0.0,global_basis.z.z).normalized()
	var lead := Vector3.ZERO if web else _mirror_capture_lead(at,rear,delta)
	var shifted := at.distance_squared_to(_mirror_last_position)>5.6
	var turned := rear.dot(_mirror_last_heading)<.998
	var floor_interval := DESKTOP_MIRROR_MIN_INTERVAL if sharp else (.090 if web else .065)
	# Use chassis heading, not freelook. Between captures the glass
	# projects the current view rays into the last image instead of
	# displaying a frozen frame until the next full scene pass.
	var current := Transform3D(Basis.looking_at(rear*9.0+Vector3.DOWN*.62),at)
	if _mirror_countdown>0.0 and (_mirror_request_age<floor_interval or not (shifted or turned)):
		_project_rear_view(current)
		return
	# On a badly delayed frame the two pictures are already far apart:
	# favor the fresh view rather than extend a stale image by another frame.
	if is_instance_valid(_rear_spare) and _view_live:
		_rear_previous_pose = _mirror_capture
		_swap_rear_targets()
		var contiguous := delta<=DESKTOP_MIRROR_BLEND \
			and at.distance_squared_to(_mirror_last_position)<=MIRROR_BLEND_MAX_TRAVEL*MIRROR_BLEND_MAX_TRAVEL \
			and rear.dot(_mirror_last_heading)>=MIRROR_BLEND_MIN_HEADING_DOT
		_rear_blend_remaining = DESKTOP_MIRROR_BLEND if contiguous else 0.0
	_mirror_countdown = DESKTOP_MIRROR_IDLE_INTERVAL if sharp else MIRROR_INTERVAL
	_mirror_request_age = 0.0
	_mirror_last_position = at
	_mirror_last_heading = rear
	_mirror_capture = Transform3D(current.basis,current.origin+lead)
	_rear_camera.global_transform = _mirror_capture
	_rear_view.render_target_update_mode = SubViewport.UPDATE_ONCE
	_project_rear_view(current)
	_enable_glass(true)

func _mirror_capture_lead(at: Vector3,rear: Vector3,delta: float) -> Vector3:
	var previous := _mirror_motion_origin
	var previous_heading := _mirror_motion_heading
	_mirror_motion_origin = at
	_mirror_motion_heading = rear
	var step := at-previous
	if not previous.is_finite() or delta<=.001 or delta>=.050 or step.length_squared()>16.0 or rear.dot(previous_heading)<.993:
		return Vector3.ZERO
	var forward_speed := (step/delta).dot(-rear)
	if forward_speed<=MIRROR_CAPTURE_LEAD_START:
		return Vector3.ZERO
	# A rear-facing camera advanced a few metres along the ride already
	# contains ground that will otherwise move behind the old pinhole.
	# Reproject from the real rider pose, not the advanced render camera.
	var gain := smoothstep(MIRROR_CAPTURE_LEAD_START,MIRROR_CAPTURE_LEAD_FULL,forward_speed)
	return -rear*(minf(MIRROR_CAPTURE_LEAD_MAX,forward_speed*MIRROR_CAPTURE_LEAD_SECONDS)*gain)

func _project_rear_view(current: Transform3D) -> void:
	var to_capture := _mirror_capture.affine_inverse()*current
	var up := Vector3(current.basis.x.y,current.basis.y.y,current.basis.z.y)
	var old_weight := _rear_blend_remaining/DESKTOP_MIRROR_BLEND
	var old_transform := _rear_previous_pose.affine_inverse()*current if old_weight>0.0 else Transform3D.IDENTITY
	for face: MeshInstance3D in _mirrors:
		var glass := face.material_override as ShaderMaterial
		glass.set_shader_parameter(&"ray_to_capture",to_capture.basis)
		glass.set_shader_parameter(&"origin_to_capture",to_capture.origin)
		glass.set_shader_parameter(&"world_up_ray",up)
		if is_instance_valid(_rear_spare):
			glass.set_shader_parameter(&"previous_weight",old_weight)
			if old_weight>0.0:
				glass.set_shader_parameter(&"previous_basis",old_transform.basis)
				glass.set_shader_parameter(&"previous_origin",old_transform.origin)

func _gloved_grip(parent: Node3D,side: float,paint: Material,pad: Material) -> Node3D:
	var palm := _joint(parent,"RiderGlove",Vector3(0,.034,.008))
	var glove := SphereMesh.new()
	glove.radial_segments=14
	glove.rings=7
	_part(palm,"Palm",glove,paint,Vector3.ZERO).scale=Vector3(.102,.060,.116)
	_box(palm,"KnucklePad",Vector3(0,.026,-.015),Vector3(.080,.018,.057),pad,Vector3(-.24,0,0))
	for digit in 4:
		var x := (float(digit)-1.5)*.023
		_rod(palm,"FlexedFinger",Vector3(x,.005,-.026),Vector3(x,-.018,-.059),.011,.010,paint)
		_rod(palm,"CurledFinger",Vector3(x,-.016,-.057),Vector3(x,-.043,-.046),.010,.008,paint)
	_rod(palm,"HookedThumb",Vector3(-side*.037,-.020,.028),Vector3(-side*.042,-.049,-.015),.018,.013,paint)
	var wrist := _joint(palm,"SleeveWrist",Vector3(0,-.008,.064))
	_rod(palm,"GloveCuff",Vector3(0,-.008,.038),wrist.position,.047,.051,paint)
	return wrist

const HipAccessory := preload("res://scripts/player_holster.gd")

func _build_rider(cloth: StandardMaterial3D,glove: StandardMaterial3D,seam: StandardMaterial3D) -> void:
	# A seated, headless first-person suit. Leave the face and camera
	# collision clear; pelvis goes on the saddle instead of floating.
	var rider := _joint(_assembly,"SeatedRider",Vector3.ZERO)
	HipAccessory.attach(rider,Transform3D(Basis(Vector3.RIGHT,-.68),Vector3(.227,1.047,.127)))
	_rider_spine=_joint(rider,"RiderSpine",RIDER_SPINE_HOME)
	var torso_rows := [
		[Vector3(0,-.068,.014),.111,.090],[Vector3(0,-.029,.008),.153,.106],
		[Vector3(0,.058,0),.162,.104],[Vector3(0,.154,-.015),.151,.102],
		[Vector3(0,.246,-.026),.168,.111],[Vector3(0,.342,-.034),.192,.110],
		[Vector3(0,.414,-.039),.175,.092],[Vector3(0,.460,-.041),.087,.076]]
	var jacket := cloth.duplicate() as StandardMaterial3D
	jacket.albedo_color=Contacts.GRAPHITE
	var trousers := cloth.duplicate() as StandardMaterial3D
	trousers.albedo_color=Contacts.GRAPHITE
	var old_jacket := _part(_rider_spine,"RiderJacket",SOFT_MESH.sweep(torso_rows,16),jacket,Vector3.ZERO)
	_rider_upper_shells.append(old_jacket)
	var chest := Contacts.create_part("Chest", _rider_spine)
	if is_instance_valid(chest):
		chest.position = Vector3(0,.144,0)
		chest.show()
		old_jacket.hide()
		_rider_upper_shells.append(chest)
	# Flexible padded collar bridges the imported chest and the headless
	# first-person neckline. It follows the same spine pose, never the camera.
	var collar := SOFT_MESH.sweep([
		[Vector3(0,.398,-.039),.103,.086],
		[Vector3(0,.438,-.029),.094,.079],
		[Vector3(0,.477,-.018),.078,.069],
		[Vector3(0,.491,-.012),.070,.062]],16)
	_rider_upper_shells.append(_part(_rider_spine,"RiderPaddedCollar",collar,jacket,Vector3.ZERO))
	# Small flexible garment insert joins collar to the rendered neck line
	# when the chassis banks. It is headless and never intersects the eye.
	# A capped fabric tube keeps its full cross-section at both joins;
	# the old capsule tapered to a point even when its endpoints met.
	var neck := CylinderMesh.new()
	neck.top_radius=RIDER_NECK_RADIUS
	neck.bottom_radius=RIDER_NECK_RADIUS
	neck.height=RIDER_NECK_MESH_HEIGHT
	neck.radial_segments=16
	_rider_neck=_part(_assembly,"RiderNeckInsert",neck,jacket,Vector3.ZERO)
	_rider_neck.hide()
	# Reflections use the same tube fitted directly to imported head geometry.
	_reflection_neck=_part(_assembly,"MountedReflectionNeck",neck,jacket,Vector3.ZERO)
	_reflection_neck.layers=1<<(PLAYER.LOWER_SUIT.REFLECTION_HEAD_LAYER-1)
	_reflection_neck.cast_shadow=GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	_reflection_neck.hide()
	var zip := SOFT_MESH.sweep([
		[Vector3(0,.035,-.107),.006,.005],[Vector3(0,.15,-.120),.006,.005],
		[Vector3(0,.28,-.140),.006,.005],[Vector3(0,.398,-.132),.005,.004]],7)
	var old_seam := _part(_rider_spine,"JacketFrontSeam",zip,glove,Vector3.ZERO)
	if is_instance_valid(chest):
		old_seam.hide()
	_rider_hips=_part(rider,"RiderSeatAndHips",SOFT_MESH.sweep([
		[Vector3(0,.915,.174),.116,.091],[Vector3(0,.954,.158),.164,.113],
		[Vector3(0,1.005,.132),.183,.119],[Vector3(0,1.048,.123),.164,.109],
		[Vector3(0,1.095,.115),.139,.085]],16),trousers,Vector3.ZERO)
	var pelvis := Contacts.create_part("Pelvis", rider)
	if is_instance_valid(pelvis):
		pelvis.position = Vector3(0,1.017,.132)
		pelvis.show()
		_rider_hips.hide()
	for side: float in [-1.0,1.0]:
		var tag := "Left" if side<0.0 else "Right"
		_marshal_arm_parts.append(Contacts.create_part(tag+"UpperArm", _assembly))
		_marshal_arm_parts.append(Contacts.create_part(tag+"Forearm", _assembly))
		_rider_shoulders.append(_joint(_rider_spine,tag+"RiderShoulder",Vector3(side*.054,.329,-.034)))
		var sleeve := BODY_CLOTH.new()
		sleeve.name=tag+"RiderSleeve"
		_assembly.add_child(sleeve)
		_rider_continuous_sleeves.append(sleeve)
		var hip := _joint(rider,tag+"RiderHip",Vector3(side*.123,1.017,.130))
		_rider_hips_joints.append(hip)
		var boot := _joint(rider,tag+"RiderBoot",Vector3(side*.245,.571,.137))
		_rider_boots.append(boot)
		boot.rotation.y = -side*.11
		var sole := SOFT_MESH.sweep([
			[Vector3(0,-.022,.117),.030,.013],[Vector3(0,-.025,.092),.047,.020],
			[Vector3(0,-.029,.020),.049,.020],[Vector3(0,-.028,-.064),.053,.021],
			[Vector3(0,-.025,-.122),.047,.020],[Vector3(0,-.022,-.142),.025,.014]],12)
		_part(boot,"BootSole",sole,glove,Vector3.ZERO)
		var upper := SOFT_MESH.sweep([
			[Vector3(0,.014,.111),.033,.023],[Vector3(0,.030,.072),.045,.050],
			[Vector3(0,.039,.016),.048,.063],[Vector3(0,.014,-.051),.053,.037],
			[Vector3(0,.001,-.104),.049,.026],[Vector3(0,-.004,-.137),.027,.017]],12)
		_part(boot,"BootUpper",upper,glove,Vector3.ZERO)
		_rod(boot,"ElasticAnkle",Vector3(0,.028,.046),Vector3(0,.111,.021),.047,.044,seam)
		var ankle := Marker3D.new()
		ankle.name="BootCuffJoint"
		ankle.position=Vector3(0,.106,.023)
		boot.add_child(ankle)
		_rider_ankles.append(ankle)
		var foot := Marker3D.new()
		foot.name="BootFootContact"
		foot.position=boot.to_local(rider.to_global(Vector3(side*.245,.540,.130)))
		boot.add_child(foot)
		_rider_feet.append(foot)
		var peg := Marker3D.new()
		peg.name=tag+"PegContact"
		peg.position=Vector3(side*.245,.540,.130)
		_assembly.add_child(peg)
		_peg_contacts.append(peg)
		var heel := rider.to_local(ankle.global_position)
		var pant_rows := [
			[hip.position,.074,.074],[Vector3(side*.184,.996,-.025),.091,.079],
			[Vector3(side*.271,.948,-.188),.084,.075],[Vector3(side*.308,.872,-.264),.080,.072],
			[Vector3(side*.302,.817,-.255),.075,.069],[Vector3(side*.279,.765,-.184),.063,.059],
			[Vector3(side*.265,.724,-.085),.058,.052],[Vector3(side*.254,.695,.033),.054,.046],
			[heel,.042,.040]]
		_rider_trousers.append(_part(rider,tag+"SeatedLeg",SOFT_MESH.sweep(pant_rows,14),trousers,Vector3.ZERO))
		var thigh := Contacts.create_part(tag+"Thigh", rider)
		var shin := Contacts.create_part(tag+"Shin", rider)
		_marshal_leg_parts.append(thigh)
		_marshal_leg_parts.append(shin)
		if is_instance_valid(thigh) and is_instance_valid(shin):
			var knee := Vector3(side*.308,.845,-.264)
			Contacts.fit_part(thigh, hip.position, knee)
			Contacts.fit_part(shin, knee, heel)
			_rider_trousers[-1].hide()
		var foot_shell := Contacts.create_part(tag+"Foot", boot)
		if is_instance_valid(foot_shell):
			# Keep the real peg marker and authored boot orientation unchanged.
			foot_shell.position = Vector3(0,.092,-.007)
			foot_shell.show()
			for name in ["BootSole", "BootUpper", "ElasticAnkle"]:
				var old := boot.get_node_or_null(name) as Node3D
				if is_instance_valid(old):
					old.hide()
	jacket.albedo_texture=BODY_CLOTH.textile
	for probe in _rider_forearms+_rider_upper_arms:
		probe.hide()

func _pose_rider_arms() -> void:
	if not is_instance_valid(_rider_spine):
		return
	# Speed brings the torso forward over the tank. The suspension and
	# rotation still belong to the chassis; nothing moves the rider camera.
	_rider_spine.position=RIDER_SPINE_HOME
	_rider_spine.rotation = Vector3(lerpf(-.105,-.34,_pose_tuck),-.15*_fork.rotation.y,-.12*_assembly.rotation.z)
	_fit_seated_eye_clearance()
	_refit_rider_contacts()

func _refit_rider_contacts() -> void:
	_sync_reflection_helmet()
	_sync_rider_neck()
	for i in _rider_wrists.size():
		var side := -1.0 if i==0 else 1.0
		var wrist := _assembly.to_local(_rider_wrists[i].global_position)
		var shoulder := _assembly.to_local(_rider_shoulders[i].global_position)
		var elbow := shoulder.lerp(wrist,.54)+Vector3(side*lerpf(.097,.068,_pose_tuck),-.118,.056)
		_pose_sleeve(_rider_forearms[i],elbow,wrist)
		_pose_sleeve(_rider_upper_arms[i],shoulder,elbow)
		var cuff := _assembly.to_local(_rider_wrists[i].to_global(Vector3(0,0,-.020)))
		# Start inside the jacket wall, then raise the shoulder in one
		# soft curve. Its unrendered end stays inside the torso even at
		# a steep look-down angle under a fast bank.
		var shoulder_cap := shoulder+Vector3(side*.175,.051,-.081)
		_rider_continuous_sleeves[i].pose(shoulder,shoulder_cap.lerp(elbow,.25),
			elbow.lerp(cuff,.25),cuff,.073)
		if _marshal_arm_parts.size() == 4:
			var upper := _marshal_arm_parts[i*2]
			var lower := _marshal_arm_parts[i*2+1]
			if is_instance_valid(upper) and is_instance_valid(lower):
				Contacts.fit_part(upper, shoulder, elbow)
				Contacts.fit_part(lower, elbow, cuff)
				_rider_continuous_sleeves[i].hide()

func seat_mounted_view() -> bool:
	# Start from the same interpolated player sample as the bike, then seat
	# the rendered eye on the actual banked collar. The camera keeps the
	# player's free-look orientation; this does not move the physics body.
	var rider := get_parent() as PLAYER
	if not _mounted or _mount_remaining>0.0 or not is_instance_valid(rider) or not is_instance_valid(rider.camera):
		return false
	var eye := rider.camera.global_position
	var collar := _rider_spine.to_global(Vector3(0,.446,-.025))
	var up := _rider_spine.global_basis.y.normalized()
	var forward := -_rider_spine.global_basis.z.normalized()
	var neck_eye := collar+up*RIDER_VIEW_NECK_HEIGHT+forward*RIDER_VIEW_NECK_FORWARD
	# Keep the small natural eye movement when the seated pose already
	# aligns, and correct only the excess drift from slope and bank.
	var delta := eye-neck_eye
	var height := delta.dot(up)
	var lateral := delta-up*height
	var target := neck_eye+up*clampf(height,-.025,.060)+lateral.limit_length(.115)
	var travel := target-eye
	if travel.length_squared()<.000001:
		return false
	# Don't put the eye through nearby terrain, a wall or an obstacle just
	# to reach the authored pose. The primary geometry can still be viewed
	# from the unobstructed side, and neither the collider nor yaw changes.
	var query := PhysicsRayQueryParameters3D.create(eye,target,rider.collision_mask,[rider.get_rid()])
	query.hit_from_inside=true
	var hit := get_world_3d().direct_space_state.intersect_ray(query)
	if not hit.is_empty():
		var advanced: float = (Vector3(hit["position"])-eye).dot(travel.normalized())
		target=eye+travel.normalized()*clampf(advanced-RIDER_VIEW_OBSTRUCTION_MARGIN,0.0,travel.length())
	rider.camera.global_position=target
	if not hit.is_empty() and (target-collar-up*RIDER_VIEW_NECK_HEIGHT).length()>.14:
		# At a wall or steep bank the safe eye cannot reach the nominal
		# anchor. Lean the upper body around its seated pelvis instead of
		# leaving the head floating or passing the eye through the wall.
		var toward_eye := target-_rider_spine.global_position
		if toward_eye.length_squared()>.06:
			var aligned := toward_eye.normalized()
			var turn := up.angle_to(aligned)
			if turn>.001 and up.dot(aligned)>-.98:
				var swing := Quaternion(up,aligned)
				var partial := Quaternion.IDENTITY.slerp(swing,minf(RIDER_VIEW_TORSO_FOLLOW_LIMIT/turn,1.0))
				_rider_spine.global_basis=Basis(partial)*_rider_spine.global_basis
				_refit_rider_contacts()
	return true

func _upper_shell_height() -> float:
	# Mesh bounds include the imported armor, not just joint locations.
	var top := -INF
	for shell: MeshInstance3D in _rider_upper_shells:
		if not is_instance_valid(shell) or not shell.visible:
			continue
		var bounds := shell.get_aabb()
		for corner in 8:
			top=maxf(top,shell.to_global(bounds.get_endpoint(corner)).y)
	return top

func _fit_seated_eye_clearance() -> void:
	var rider := get_parent() as PLAYER
	if not _mounted or not is_instance_valid(rider) or not is_instance_valid(rider.camera) or _mount_remaining>0.0:
		return
	# A banked cosmetic chassis can lift the imported upper shell into
	# the independently interpolated view. Move only the visual spine,
	# down into the seated pelvis, then refit sleeves to unchanged grips.
	var excess := _upper_shell_height()-(rider.camera.global_position.y-RIDER_EYE_CLEARANCE)
	var drop := clampf(excess,0.0,RIDER_VISUAL_DROP_LIMIT)
	_rider_spine.position-=(_rider_spine.get_parent() as Node3D).global_basis.inverse()*(Vector3.UP*drop)

func _sync_rider_neck() -> void:
	if not is_instance_valid(_rider_neck):
		return
	var rider := get_parent() as PLAYER
	if not _mounted or not is_instance_valid(rider) or not is_instance_valid(rider.camera) or _mount_remaining>0.0:
		_rider_neck.hide()
		_reflection_neck.hide()
		return
	var start := _rider_spine.to_global(Vector3(0,.446,-.025))
	# The first-person eye is not an anatomical attachment. A tube
	# stretched to it can intrude into the view on slopes and banking.
	# The visible collar remains; the fitted connector belongs to mirrors.
	_rider_neck.hide()
	# Reflected helmets have a mesh-derived neck seat, not a guessed fixed
	# eye offset. The additional connector is excluded from the primary eye.
	if is_instance_valid(_reflection_helmet) and _reflection_helmet.visible:
		_fit_neck_tube(_reflection_neck,start,_reflection_helmet.to_global(_helmet_neck_local))
	else:
		_reflection_neck.hide()

func _fit_neck_tube(tube: MeshInstance3D,start: Vector3,finish: Vector3) -> void:
	var a := _assembly.to_local(start)
	var b := _assembly.to_local(finish)
	var span := b-a
	if not span.is_finite():
		tube.hide()
		return
	var axis := span.normalized() if span.length_squared()>.000001 else Vector3.UP
	var fitted_length := span.length()+2.0*RIDER_NECK_OVERLAP
	tube.position=(a+b)*.5
	tube.basis=Basis(Quaternion(Vector3.UP,axis)).scaled_local(Vector3(1.0,fitted_length/RIDER_NECK_MESH_HEIGHT,1.0))
	tube.show()

func _sync_reflection_helmet() -> void:
	var rider := get_parent() as PLAYER
	if not _mounted or not is_instance_valid(rider) or not is_instance_valid(rider.camera) or _mount_remaining>0.0:
		if is_instance_valid(_reflection_helmet):
			_reflection_helmet.hide()
		return
	if not is_instance_valid(_reflection_helmet):
		var skin: Node3D = rider.first_person_rig()
		if not is_instance_valid(skin) or not is_instance_valid(skin._reflection_head):
			return
		# Share the same three immutable helmet meshes and materials as the
		# on-foot reflection. No extra skeleton, physics body or animation.
		_reflection_helmet=Node3D.new()
		_reflection_helmet.name="MountedReflectionHelmet"
		_assembly.add_child(_reflection_helmet)
		for source: MeshInstance3D in skin._reflection_head.get_children():
			var piece := MeshInstance3D.new()
			piece.mesh=source.mesh
			piece.material_override=source.material_override
			piece.layers=source.layers
			piece.cast_shadow=GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
			_reflection_helmet.add_child(piece)
		# Use vertices within the lowest narrow ring, rather than the
		# helmet's overall width or a fixed offset. Compute once per model.
		var low := INF
		for piece: MeshInstance3D in _reflection_helmet.get_children():
			low=minf(low,piece.mesh.get_aabb().position.y)
		var sum := Vector3.ZERO
		var count := 0
		for piece: MeshInstance3D in _reflection_helmet.get_children():
			for surface in piece.mesh.get_surface_count():
				var points: PackedVector3Array = piece.mesh.surface_get_arrays(surface)[Mesh.ARRAY_VERTEX]
				for point in points:
					if point.y<=low+.025:
						sum+=point
						count+=1
		if count>0:
			_helmet_neck_local=sum/float(count)
	# Match the anatomical collar axis, not world up. A world-upright
	# helmet on a pitched or banked torso can expose the side of the seam
	# even when the center points still meet. Project look direction onto
	# the collar plane and use the spine direction for near-vertical views.
	var up := _rider_spine.global_basis.y.normalized()
	var forward := -rider.camera.global_basis.z
	forward -= up*forward.dot(up)
	if forward.length_squared()<.001:
		forward=-_rider_spine.global_basis.z
	var z := -forward.normalized()
	var x := up.cross(z).normalized()
	var helmet_basis := Basis(x,up,z).orthonormalized()
	var collar := _rider_spine.to_global(Vector3(0,.446,-.025))
	var seat := collar+up*.045
	_reflection_helmet.global_transform=Transform3D(helmet_basis,seat-helmet_basis*_helmet_neck_local)
	_reflection_helmet.show()

func _pose_sleeve(node: Node3D, a: Vector3, b: Vector3) -> void:
	node.position = (a+b)*.5
	var direction := b-a
	node.basis = Basis(Quaternion(Vector3.UP,direction.normalized())).scaled_local(Vector3(1,direction.length(),1))

func _wheel(parent: Node3D,label: String,at: Vector3,radius: float,width: float,tire: Material,_blocks: Material,metal: Material,hub: Material) -> Node3D:
	var pivot := _joint(parent,label,at)
	var rubber := TorusMesh.new()
	rubber.inner_radius=radius-width*.59
	rubber.outer_radius=radius
	rubber.rings=48
	rubber.ring_segments=16
	var tread := _part(pivot,"RubberTire",rubber,tire,Vector3.ZERO)
	tread.rotation.z=PI*.5
	tread.scale.y=width/(rubber.outer_radius-rubber.inner_radius)
	for side: float in [-1,1]:
		var flange := TorusMesh.new()
		flange.inner_radius=radius*.701
		flange.outer_radius=radius*.822
		flange.rings=24
		flange.ring_segments=6
		_part(pivot,"AlloyRimFlange",flange,metal,Vector3(side*width*.36,0,0)).rotation.z=PI*.5
	_rod(pivot,"Axle",Vector3(-.14,0,0),Vector3(.14,0,0),.066,.066,hub)
	_rod(pivot,"BrakingDisc",Vector3(-width*.65,0,0),Vector3(-width*.50,0,0),.142,.142,hub)
	for i in 7:
		var a := TAU*float(i)/7.0
		var at_edge := Vector3(0,sin(a)*radius*.74,cos(a)*radius*.74)
		var at_hub := Vector3(0,sin(a+.31)*.049,cos(a+.31)*.049)
		var fork_at := at_hub.lerp(at_edge,.60)
		var partner := Vector3(0,sin(a+.17)*radius*.74,cos(a+.17)*radius*.74)
		_rod(pivot,"CastSpoke",at_hub,at_edge,.029,.017,hub)
		_rod(pivot,"CastSpokeFork",fork_at,partner,.018,.013,hub)
	# Smooth road tire surface; remove raised trail lugs from the visual wheel.
	return pivot

func _fender(parent: Node3D,center: Vector3,radius: float,width: float,paint: Material,begin: float,end: float,edge_drop: float) -> void:
	var surface := SurfaceTool.new()
	surface.begin(Mesh.PRIMITIVE_TRIANGLES)
	for i in 12:
		var a := lerpf(begin,end,float(i)/12.0)
		var b := lerpf(begin,end,float(i+1)/12.0)
		for side: float in [-1,1]:
			var pa := center+Vector3(0,cos(a)*radius,sin(a)*radius)
			var pb := center+Vector3(0,cos(b)*radius,sin(b)*radius)
			var qa := pa+Vector3(side*width*.5,-edge_drop,0)
			var qb := pb+Vector3(side*width*.5,-edge_drop,0)
			var points := [pa,pb,qa,pb,qb,qa] if side<0 else [pa,qa,pb,pb,qa,qb]
			for p: Vector3 in points:
				surface.add_vertex(p)
	surface.generate_normals()
	_part(parent,"ContouredMudguard",surface.commit(),paint,Vector3.ZERO)

func _loft(parent: Node3D,label: String,rings: Array,paint: Material) -> MeshInstance3D:
	var surface := SurfaceTool.new()
	surface.begin(Mesh.PRIMITIVE_TRIANGLES)
	const N := 14
	for i in range(-1,rings.size()):
		var a: Vector4=rings[maxi(i,0)]
		var b: Vector4=rings[mini(i+1,rings.size()-1)]
		if i<0: a=Vector4(b.x,b.y,0.0,0.0)
		if i==rings.size()-1: b=Vector4(a.x,a.y,0.0,0.0)
		for j in N:
			var t := TAU*float(j)/float(N)
			var u := TAU*float(j+1)/float(N)
			var q := [_ellipse(a,t),_ellipse(a,u),_ellipse(b,t),_ellipse(b,u)]
			var indices := [0,1,2,2,1,3] if float(rings[-1].x)<float(rings[0].x) else [0,2,1,2,3,1]
			for idx: int in indices:
				surface.add_vertex(q[idx])
	surface.generate_normals()
	surface.index()
	return _part(parent,label,surface.commit(),paint,Vector3.ZERO)

func _ellipse(r: Vector4,angle: float) -> Vector3:
	return Vector3(cos(angle)*r.z,r.y+sin(angle)*r.w,r.x)

func _joint(parent: Node3D,label: String,at: Vector3) -> Node3D:
	var node := Node3D.new()
	node.name=label
	node.position=at
	parent.add_child(node)
	return node

func _part(parent: Node3D,label: String,mesh: Mesh,material: Material,at: Vector3) -> MeshInstance3D:
	var node := MeshInstance3D.new()
	node.name=label
	node.mesh=mesh
	node.material_override=material
	node.position=at
	node.cast_shadow=GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	parent.add_child(node,true)
	return node

func _box(parent: Node3D,label: String,at: Vector3,size: Vector3,material: Material,rot := Vector3.ZERO) -> void:
	var key := Vector4(size.x,size.y,size.z,1.0)
	if not _mesh_cache.has(key):
		var mesh := BoxMesh.new()
		mesh.size=size
		_mesh_cache[key]=mesh
	_part(parent,label,_mesh_cache[key],material,at).rotation=rot

func _rod(parent: Node3D,label: String,a: Vector3,b: Vector3,r1: float,r2: float,material: Material) -> void:
	var key := Vector4(r1,r2,0,2)
	if not _mesh_cache.has(key):
		var mesh := CylinderMesh.new()
		mesh.bottom_radius=r1
		mesh.top_radius=r2
		mesh.height=1.0
		mesh.radial_segments=10
		mesh.rings=1
		_mesh_cache[key]=mesh
	var d := b-a
	var node := _part(parent,label,_mesh_cache[key],material,(a+b)*.5)
	node.basis=Basis(Quaternion(Vector3.UP,d.normalized())).scaled_local(Vector3(1.0,d.length(),1.0))

func _rosewood_finish(value:float) -> ShaderMaterial:
	var material:=ShaderMaterial.new()
	material.shader=ROSEWOOD
	material.set_shader_parameter(&"finish_value",value)
	return material

func _chassis_finish(stone: bool,value: float,rough: float) -> ShaderMaterial:
	var material := ShaderMaterial.new()
	material.shader=CHASSIS_FINISH
	material.set_shader_parameter(&"sugilite",stone)
	material.set_shader_parameter(&"finish_value",value)
	material.set_shader_parameter(&"polish_roughness",rough)
	return material

func _paint(html: String,metal: float,rough: float,emission := Color.BLACK,energy := 0.0) -> StandardMaterial3D:
	var mat := StandardMaterial3D.new()
	mat.albedo_color=Color(html)
	mat.metallic=metal
	mat.roughness=rough
	if energy>0.0:
		mat.emission_enabled=true
		mat.emission=emission
		mat.emission_energy_multiplier=energy
	return mat
