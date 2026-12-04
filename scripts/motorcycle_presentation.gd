extends Node3D
## Player-foot mounted art. Local −Z is forward. Presentation alone never
## steers, accelerates, changes collision masks, or applies damage.
const BODY_CLOTH := preload("res://scripts/suit_sleeve.gd")
const SOFT_MESH := preload("res://scripts/soft_limb_mesh.gd")
const BIKESOUND := preload("res://scripts/motorcycle_audio.gd")
const PLAYER := preload("res://scripts/player.gd")
const MPS_TO_MPH := 2.23693629
const MOTION_LAYER := 20
const MIRROR_INTERVAL := .16
const MIRROR_GLASS := preload("res://shaders/motorcycle_mirror.gdshader")

var _assembly: Node3D
var _fork: Node3D
var _front_rim: Node3D
var _rear_rim: Node3D
var _needle: Node3D
var _speed_display: Label3D
var _last_mph := -1
var _mirrors: Array[MeshInstance3D] = []
var _rear_view: SubViewport
var _rear_camera: Camera3D
var _mirror_countdown := 0.0
var _mirrors_enabled := true
var _rider_wrists: Array[Node3D] = []
var _rider_forearms: Array[Node3D] = []
var _rider_upper_arms: Array[Node3D] = []
var _rider_continuous_sleeves: Array[MeshInstance3D] = []
var _rider_spine: Node3D
var _rider_hips: MeshInstance3D
var _rider_trousers: Array[MeshInstance3D] = []
var _rider_hips_joints: Array[Node3D] = []
var _rider_shoulders: Array[Node3D] = []
var _rider_boots: Array[Node3D] = []
var _rider_ankles: Array[Marker3D] = []
var _rider_feet: Array[Marker3D] = []
var _peg_contacts: Array[Marker3D] = []
var _pose_tuck := 0.0
var _idle: AudioStreamPlayer
var _drive: AudioStreamPlayer
var _transition: AudioStreamPlayer
var _impacts: AudioStreamPlayer
var _mounted := false
var _audio := true
var _speed := 0.0
var _rpm := 0.0
var _impact_dip := 0.0
var _back_angle := 0.0
var _front_angle := 0.0
var _mesh_cache: Dictionary = {}

func _ready() -> void:
	name = "MotorcyclePresentation"
	_build_chassis()
	_idle = _audio_player("EngineIdle")
	_drive = _audio_player("EngineLoad")
	_transition = _audio_player("IgnitionAndStop")
	_impacts = _audio_player("ImpactAudio")
	hide()

func set_mounted(enabled: bool,audible: bool=true) -> void:
	if _mounted==enabled:
		return
	_mounted=enabled
	visible=enabled
	if not enabled and get_parent() is PLAYER:
		position = Vector3.ZERO
	_speed=0.0
	_pose_tuck=0.0
	_rpm=0.0
	_impact_dip=0.0
	_assembly.rotation.z=0.0
	_assembly.position=Vector3.ZERO
	_fork.rotation.y=0.0
	_needle.rotation.y=-.96
	_set_speed_readout(0.0)
	_pose_rider_arms()
	if enabled and _mirrors_enabled:
		_setup_rear_view()
		_mirror_countdown=0.0
	elif is_instance_valid(_rear_view):
		_rear_view.render_target_update_mode=SubViewport.UPDATE_DISABLED
	_transition.stop()
	_impacts.stop()
	if not enabled:
		_idle.stop()
		_drive.stop()
	if audible and _audio:
		_one_shot(_transition,&"start" if enabled else &"stop",-12.0)

func update_ride(delta: float,speed_fraction: float,throttle: float,steering: float,audio_enabled: bool=true) -> void:
	_audio=audio_enabled
	if not _audio:
		_idle.stop()
		_drive.stop()
		_transition.stop()
		_impacts.stop()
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
	_set_speed_readout(speed)
	_tick_mirrors(delta,audio_enabled)
	_impact_dip=maxf(0.0,_impact_dip-delta*2.8)
	# The rider sees the tank and bars bank without forcing camera motion.
	_assembly.rotation.z = lerpf(_assembly.rotation.z,turn*.24*smoothstep(.08,.74,_speed),1.0-exp(-8.8*delta))
	_assembly.position.z = -.064*_impact_dip
	_fork.rotation.y = lerpf(_fork.rotation.y,-turn*lerpf(.42,.21,_speed),1.0-exp(-10.0*delta))
	_pose_rider_arms()
	_needle.rotation.y = -.96+_speed*2.40
	_front_angle=fposmod(_front_angle+speed*PLAYER.MOTORCYCLE_SPEED*delta/.333,TAU)
	_back_angle=fposmod(_back_angle+speed*PLAYER.MOTORCYCLE_SPEED*delta/.334,TAU)
	_front_rim.rotation.x=_front_angle
	_rear_rim.rotation.x=_back_angle
	if _audio:
		_start_loop(_idle,&"idle")
		_start_loop(_drive,&"drive")
		var load_mix := clampf(_speed*.72+load*.37,0.0,1.0)
		_rpm=lerpf(_rpm,load_mix,1.0-exp(-5.8*delta))
		var duck := .48*_impact_dip
		_idle.pitch_scale=.91+_rpm*.54
		_drive.pitch_scale=.82+_rpm*.74
		_idle.volume_db=lerpf(-14.5,-25.0,_rpm)-duck*16.0
		_drive.volume_db=lerpf(-51.0,-15.0,_rpm)-duck*12.0

func ram_impact() -> void:
	if not _mounted:
		return
	_impact_dip=1.0
	if _audio:
		_one_shot(_impacts,&"ram",-7.0)

func _audio_player(label: String) -> AudioStreamPlayer:
	var node := AudioStreamPlayer.new()
	node.name = label
	add_child(node)
	return node

func _one_shot(node: AudioStreamPlayer,key: StringName,level: float) -> void:
	node.stream=BIKESOUND.clip(key)
	node.volume_db=level
	node.play()

func _start_loop(node: AudioStreamPlayer,key: StringName) -> void:
	if not node.playing:
		node.stream=BIKESOUND.clip(key)
		node.volume_db=-52.0
		node.play()

func _build_chassis() -> void:
	_assembly = _joint(self,"Chassis",Vector3.ZERO)
	var lacquer := _paint("#45786e",.36,.36)
	var lacquer_dark := _paint("#324f50",.52,.42)
	var anodized := _paint("#a6bdb5",.64,.36)
	var rim := _paint("#586366",.68,.49)
	var gunmetal := _paint("#242d31",.48,.61)
	var rubber := _paint("#222629",.02,.89)
	var tread := _paint("#30383b",.02,.79)
	var hide := _paint("#242b31",.01,.86)
	var stitch := _paint("#697677",.02,.90)
	var flightcloth := _paint("#303e3d",.03,.89)
	var brass := _paint("#c29456",.60,.49)
	var glow := _paint("#962d39",.14,.46,Color("#ff5968"),.42)
	var lens := _paint("#c1d6c2",.28,.30,Color("#e3ffd2"),.44)
	var cyan := _paint("#69a8a2",.29,.45,Color("#8af9e6"),.42)
	# Curved tapered tank and saddle. X/Y half-extents retain the shoulder
	# shape as the body narrows towards the front triple clamp.
	_loft(_assembly,"FuelTank",[
		Vector4(-.21,1.035,.113,.089),
		Vector4(-.32,1.071,.205,.142),
		Vector4(-.50,1.131,.245,.144),
		Vector4(-.72,1.131,.232,.133),
		Vector4(-.91,1.101,.157,.100),
		Vector4(-1.00,1.078,.088,.070)],lacquer)
	_loft(_assembly,"RiderSaddle",[
		Vector4(-.29,.922,.093,.055),
		Vector4(-.12,.910,.135,.055),
		Vector4(.21,.936,.158,.052),
		Vector4(.48,.973,.135,.056),
		Vector4(.67,1.012,.078,.038)],hide)
	_loft(_assembly,"TailFairing",[
		Vector4(.18,.847,.110,.086),Vector4(.38,.868,.147,.094),
		Vector4(.66,.921,.099,.064),Vector4(.77,.928,.068,.043)],lacquer_dark)
	_rod(_assembly,"TankCap",Vector3(0,1.253,-.59),Vector3(0,1.294,-.59),.058,.053,anodized)
	_rod(_assembly,"TankCapInset",Vector3(0,1.288,-.59),Vector3(0,1.301,-.59),.038,.037,gunmetal)
	_box(_assembly,"TailLamp",Vector3(0,.932,.763),Vector3(.132,.048,.039),glow)
	# Cradle and two finned engine cylinders.
	for side: float in [-1.0,1.0]:
		var mid := Vector3(side*.193,.545,-.22)
		_rod(_assembly,"Trellis",Vector3(side*.19,.90,-.71),mid,.038,.033,lacquer_dark)
		_rod(_assembly,"TrellisLower",mid,Vector3(side*.14,.72,.39),.036,.031,lacquer_dark)
		_rod(_assembly,"UpperFrame",Vector3(side*.14,.81,.37),Vector3(side*.16,1.00,-.72),.032,.034,gunmetal)
		_rod(_assembly,"RearSwingArm",Vector3(side*.14,.57,-.04),Vector3(side*.136,.334,.65),.042,.040,rim)
		_rod(_assembly,"RearDamper",Vector3(side*.124,.84,.34),Vector3(side*.127,.48,.50),.046,.032,anodized)
		_rod(_assembly,"FootPeg",Vector3(side*.165,.53,.13),Vector3(side*.284,.53,.13),.026,.024,rubber)
		_box(_assembly,"TankGraphics",Vector3(side*.213,1.153,-.604),Vector3(.019,.013,.290),brass,Vector3(0,side*-.13,0))
		_box(_assembly,"SaddleStitch",Vector3(side*.127,.948,-.01),Vector3(.009,.008,.21),stitch)
	_box(_assembly,"Crankcase",Vector3(0,.535,-.27),Vector3(.304,.23,.46),gunmetal,Vector3(-.08,0,0))
	for idx in 5:
		var y := .622+idx*.030
		_box(_assembly,"CylinderCoolingFin",Vector3(0,y,-.290+float(idx)*-.019),Vector3(.287-float(idx)*.008,.014,.27),rim)
	_rod(_assembly,"ExhaustHeader",Vector3(.182,.68,-.40),Vector3(.216,.51,-.09),.039,.038,rim)
	_rod(_assembly,"ExhaustPipe",Vector3(.215,.51,-.10),Vector3(.218,.527,.36),.039,.039,rim)
	_rod(_assembly,"ExhaustMuffler",Vector3(.218,.525,.30),Vector3(.224,.642,.72),.063,.059,gunmetal)
	_rod(_assembly,"ExhaustOutlet",Vector3(.224,.635,.698),Vector3(.226,.651,.75),.044,.047,rubber)
	_rear_rim=_wheel(_assembly,"RearWheel",Vector3(0,.334,.65),.334,.168,rubber,tread,rim,anodized)
	var front := Vector3(0,.333,-1.27)
	_fork = _joint(_assembly,"SteerableFront",Vector3(0,1.06,-.90))
	var axle := front-_fork.position
	_front_rim=_wheel(_fork,"FrontWheel",axle,.333,.115,rubber,tread,rim,anodized)
	for side: float in [-1,1]:
		var up := Vector3(side*.13,.088,-.026)
		var low := axle+Vector3(side*.118,0,0)
		_rod(_fork,"ForkOuter",up,low.lerp(up,.38),.042,.044,anodized)
		_rod(_fork,"ForkInner",low.lerp(up,.42),low,.027,.031,brass)
	_rod(_fork,"ForkCrown",Vector3(-.155,.062,-.035),Vector3(.155,.062,-.035),.047,.047,gunmetal)
	# Real front mudguard follows the arc of the wheel.
	_fender(_fork,axle+.008*Vector3.UP,.363,.165,lacquer)
	_fender(_assembly,Vector3(0,.357,.65),.359,.18,lacquer_dark)
	_rod(_fork,"HeadlampHousing",Vector3(0,.094,-.224),Vector3(0,.124,-.362),.114,.095,gunmetal)
	_rod(_fork,"HeadlampLens",Vector3(0,.123,-.345),Vector3(0,.127,-.375),.087,.081,lens)
	_rod(_fork,"HandlebarCross",Vector3(-.189,.171,.024),Vector3(.189,.171,.024),.027,.027,gunmetal)
	for side: float in [-1.0,1.0]:
		var wrist := Vector3(side*.29,.196,.073)
		var tip := Vector3(side*.486,.208,.155)
		_rod(_fork,"HandlebarRise",Vector3(side*.107,.151,-.008),wrist,.025,.025,anodized)
		_rod(_fork,"HandlebarGrip",wrist,tip,.035,.036,rubber)
		_rod(_fork,"BarEndWeight",tip.lerp(wrist,.06),tip+(tip-wrist)*.11,.037,.034,anodized)
		# The brake/clutch lever is a separate silhouette beyond the grip.
		_rod(_fork,"LeverHinge",wrist+Vector3(0,.010,-.010),wrist+Vector3(0,.004,-.076),.020,.015,gunmetal)
		_rod(_fork,"LeverBlade",wrist+Vector3(0,.003,-.072),tip+Vector3(-side*.025,-.002,-.087),.010,.009,anodized)
		var center := wrist.lerp(tip,.55)
		var guide := _joint(_fork,"LeftGripContact" if side<0.0 else "RightGripContact",center)
		var along := (tip-wrist).normalized()*side
		var across := along.cross(Vector3.UP).normalized()
		guide.basis = Basis(along,across.cross(along),across)
		_rider_wrists.append(_gloved_grip(guide,side,hide,stitch))
		_rider_forearms.append(_joint(_assembly,"RiderForearmContact",Vector3.ZERO))
		_rider_upper_arms.append(_joint(_assembly,"RiderUpperArmContact",Vector3.ZERO))
	_build_rider(flightcloth,hide,stitch)
	_add_mirror(-1.0,gunmetal,anodized)
	_add_mirror(1.0,gunmetal,anodized)
	var cluster := _joint(_fork,"InstrumentCluster",Vector3(0,.224,-.070))
	# Positive tilt points the face up and back at the rider instead of
	# looking away along the fender. Black recess and monochrome type keep
	# the number readable in daylight, shade, and tunnel lighting.
	cluster.rotation.x = .93
	_rod(cluster,"DialHousing",Vector3(0,-.024,0),Vector3(0,.027,0),.121,.125,gunmetal)
	_rod(cluster,"DialBezel",Vector3(0,.024,0),Vector3(0,.034,0),.124,.121,anodized)
	_rod(cluster,"DialFace",Vector3(0,.034,0),Vector3(0,.038,0),.113,.113,rubber)
	for i in 9:
		var at := float(i)/8.0
		var bearing := lerpf(-.96,1.44,at)
		var radial := Vector3(-sin(bearing),0,-cos(bearing))
		_rod(cluster,"GaugeGraduation",radial*.087+Vector3.UP*.041,radial*(.103 if i%2==0 else .096)+Vector3.UP*.041,.003,.003,lens)
	_needle = _joint(cluster,"SpeedNeedle",Vector3(0,.047,-.011))
	_needle.rotation.y=-.96
	_box(_needle,"Needle",Vector3(0,0,-.043),Vector3(.006,.004,.064),glow)
	_rod(cluster,"NeedleHub",Vector3(0,.042,-.011),Vector3(0,.052,-.011),.010,.010,brass)
	_speed_display = _cluster_text(cluster,"SpeedReadout","000",Vector3(0,.045,.050),.00174,38,Color("#d1ffed"))
	_cluster_text(cluster,"SpeedUnits","MPH",Vector3(0,.044,.086),.00082,30,Color("#9bbbb0"))
	_mark_bike_visuals(_assembly)
	_pose_rider_arms()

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

func _add_mirror(side: float,metal: Material,trim: Material) -> void:
	var base := Vector3(side*.245,.177,.043)
	var joint := Vector3(side*.433,.402,.038)
	_rod(_fork,"MirrorStay",base,joint,.012,.010,trim)
	var pod := _joint(_fork,"LeftMirror" if side<0 else "RightMirror",joint+Vector3(side*.064,.016,0))
	pod.rotation=Vector3(-.31,-side*.18,side*.11)
	_part(pod,"MirrorHousing",_mirror_profile(Vector2(.124,.071),.015),metal,Vector3(0,0,-.009))
	_part(pod,"MirrorTrim",_mirror_profile(Vector2(.116,.062),.011),trim,Vector3.ZERO)
	# Trim is a solid disk. Put the live inset on the rider-facing
	# side, not behind the rim's face plane.
	var face := _part(pod,"RearViewGlass",_mirror_profile(Vector2(.106,.052),.0085),null,Vector3(0,0,.006))
	var glass := ShaderMaterial.new()
	glass.shader=MIRROR_GLASS
	glass.set_shader_parameter("side_offset",side*.24)
	face.material_override=glass
	_mirrors.append(face)

func _mirror_profile(half: Vector2,z: float) -> Mesh:
	var canvas := SurfaceTool.new()
	canvas.begin(Mesh.PRIMITIVE_TRIANGLES)
	var outline := [Vector2(-.87,-1),Vector2(.81,-1),Vector2(1,-.62),Vector2(1,.56),
		Vector2(.79,1),Vector2(-.78,1),Vector2(-1,.58),Vector2(-1,-.58)]
	for i in outline.size():
		for point: Vector2 in [Vector2.ZERO,outline[(i+1)%outline.size()],outline[i]]:
			canvas.set_uv(point*.5+Vector2(.5,.5))
			canvas.set_normal(Vector3.BACK)
			canvas.add_vertex(Vector3(point.x*half.x,point.y*half.y,z))
	return canvas.commit()

func _mark_bike_visuals(branch: Node) -> void:
	if branch is VisualInstance3D:
		(branch as VisualInstance3D).layers=1<<(MOTION_LAYER-1)
	for child: Node in branch.get_children():
		_mark_bike_visuals(child)

func _setup_rear_view() -> void:
	if is_instance_valid(_rear_view):
		return
	# Two crops of one rear-facing camera: one small render pass instead of
	# rendering the entire world twice. Ignore the bike/reflective surfaces.
	_rear_view=SubViewport.new()
	_rear_view.name="RearViewFeed"
	_rear_view.size=Vector2i(248,84)
	_rear_view.disable_3d=false
	_rear_view.render_target_update_mode=SubViewport.UPDATE_DISABLED
	_rear_view.world_3d=get_viewport().world_3d
	add_child(_rear_view)
	_rear_camera=Camera3D.new()
	_rear_camera.name="RearViewCamera"
	_rear_camera.keep_aspect=Camera3D.KEEP_WIDTH
	_rear_camera.fov=105.0
	_rear_camera.near=.14
	_rear_camera.far=132.0
	_rear_camera.set_cull_mask_value(MOTION_LAYER,false)
	_rear_view.add_child(_rear_camera)
	_rear_camera.make_current()
	for face: MeshInstance3D in _mirrors:
		(face.material_override as ShaderMaterial).set_shader_parameter("rear_view",_rear_view.get_texture())
		face.material_override.set_shader_parameter("feed_enabled",true)

func set_mirrors_enabled(enabled: bool) -> void:
	if enabled==_mirrors_enabled:
		return
	_mirrors_enabled = enabled
	_mirror_countdown = 0.0
	if not enabled and is_instance_valid(_rear_view):
		_rear_view.render_target_update_mode = SubViewport.UPDATE_DISABLED
	for face: MeshInstance3D in _mirrors:
		face.material_override.set_shader_parameter("feed_enabled",enabled and is_instance_valid(_rear_view))

func _tick_mirrors(delta: float,enabled: bool) -> void:
	if _mirrors_enabled and enabled and not is_instance_valid(_rear_view):
		_setup_rear_view()
	if not is_instance_valid(_rear_view) or not enabled or not _mirrors_enabled:
		if is_instance_valid(_rear_view):
			_rear_view.render_target_update_mode=SubViewport.UPDATE_DISABLED
		return
	_mirror_countdown-=delta
	if _mirror_countdown>0.0:
		return
	_mirror_countdown=MIRROR_INTERVAL
	var at := to_global(Vector3(0,1.48,.53))
	_rear_camera.look_at_from_position(at,at+global_basis.z*9.0+Vector3.DOWN*.36,Vector3.UP)
	_rear_view.render_target_update_mode=SubViewport.UPDATE_ONCE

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

func _build_rider(cloth: StandardMaterial3D,glove: StandardMaterial3D,seam: StandardMaterial3D) -> void:
	# A seated, headless first-person suit. Leave the face and camera
	# collision clear; pelvis goes on the saddle instead of floating.
	var rider := _joint(_assembly,"SeatedRider",Vector3.ZERO)
	_rider_spine=_joint(rider,"RiderSpine",Vector3(0,1.017,.132))
	var torso_rows := [
		[Vector3(0,-.068,.014),.111,.090],[Vector3(0,-.029,.008),.153,.106],
		[Vector3(0,.058,0),.162,.104],[Vector3(0,.154,-.015),.151,.102],
		[Vector3(0,.246,-.026),.168,.111],[Vector3(0,.342,-.034),.192,.110],
		[Vector3(0,.414,-.039),.175,.092],[Vector3(0,.460,-.041),.087,.076]]
	var jacket := cloth.duplicate() as StandardMaterial3D
	jacket.albedo_color=BODY_CLOTH.CLOTH
	var trousers := cloth.duplicate() as StandardMaterial3D
	trousers.albedo_color=Color("#454940")
	_part(_rider_spine,"RiderJacket",SOFT_MESH.sweep(torso_rows,16),jacket,Vector3.ZERO)
	var zip := SOFT_MESH.sweep([
		[Vector3(0,.035,-.107),.006,.005],[Vector3(0,.15,-.120),.006,.005],
		[Vector3(0,.28,-.140),.006,.005],[Vector3(0,.398,-.132),.005,.004]],7)
	_part(_rider_spine,"JacketFrontSeam",zip,glove,Vector3.ZERO)
	_rider_hips=_part(rider,"RiderSeatAndHips",SOFT_MESH.sweep([
		[Vector3(0,.915,.174),.116,.091],[Vector3(0,.954,.158),.164,.113],
		[Vector3(0,1.005,.132),.183,.119],[Vector3(0,1.048,.123),.164,.109],
		[Vector3(0,1.095,.115),.139,.085]],16),trousers,Vector3.ZERO)
	for side: float in [-1.0,1.0]:
		var tag := "Left" if side<0.0 else "Right"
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
	jacket.albedo_texture=BODY_CLOTH.textile
	for probe in _rider_forearms+_rider_upper_arms:
		probe.hide()

func _pose_rider_arms() -> void:
	if not is_instance_valid(_rider_spine):
		return
	# Speed brings the torso forward over the tank. The suspension and
	# rotation still belong to the chassis; nothing moves the rider camera.
	_rider_spine.rotation = Vector3(lerpf(-.105,-.47,_pose_tuck),-.15*_fork.rotation.y,-.16*_assembly.rotation.z)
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

func _pose_sleeve(node: Node3D, a: Vector3, b: Vector3) -> void:
	node.position = (a+b)*.5
	var direction := b-a
	node.basis = Basis(Quaternion(Vector3.UP,direction.normalized())).scaled_local(Vector3(1,direction.length(),1))

func _wheel(parent: Node3D,label: String,at: Vector3,radius: float,width: float,tire: Material,blocks: Material,metal: Material,hub: Material) -> Node3D:
	var pivot := _joint(parent,label,at)
	var rubber := TorusMesh.new()
	rubber.inner_radius=radius-width*.59
	rubber.outer_radius=radius
	rubber.rings=28
	rubber.ring_segments=12
	var tread := _part(pivot,"RubberTire",rubber,tire,Vector3.ZERO)
	tread.rotation.z=PI*.5
	tread.scale.y=width/(rubber.outer_radius-rubber.inner_radius)
	for side: float in [-1,1]:
		var flange := TorusMesh.new()
		flange.inner_radius=radius*.715
		flange.outer_radius=radius*.802
		flange.rings=24
		flange.ring_segments=6
		_part(pivot,"AlloyRimFlange",flange,metal,Vector3(side*width*.36,0,0)).rotation.z=PI*.5
	_rod(pivot,"Axle",Vector3(-.14,0,0),Vector3(.14,0,0),.066,.066,hub)
	_rod(pivot,"BrakingDisc",Vector3(-width*.65,0,0),Vector3(-width*.50,0,0),.142,.142,metal)
	for i in 7:
		var a := TAU*float(i)/7.0
		var at_edge := Vector3(0,sin(a)*radius*.74,cos(a)*radius*.74)
		var at_hub := Vector3(0,sin(a+.31)*.049,cos(a+.31)*.049)
		_rod(pivot,"CastSpoke",at_hub,at_edge,.023,.010,metal)
	# Radial tread blocks are one multimesh draw instead of dozens of nodes.
	var mesh := BoxMesh.new()
	mesh.size=Vector3(width*.73,.013,.044)
	mesh.material=blocks
	var tread_blocks := MultiMesh.new()
	tread_blocks.transform_format=MultiMesh.TRANSFORM_3D
	tread_blocks.mesh=mesh
	tread_blocks.instance_count=22
	for i in 22:
		var a := TAU*float(i)/22.0
		var basis := Basis(Vector3.RIGHT,a)*Basis(Vector3.UP,(1.0 if i%2==0 else -1.0)*.34)
		tread_blocks.set_instance_transform(i,Transform3D(basis,Vector3(0,cos(a),sin(a))*(radius-.002)))
	var pattern := MultiMeshInstance3D.new()
	pattern.name="TrailTread"
	pattern.multimesh=tread_blocks
	pattern.cast_shadow=GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	pivot.add_child(pattern)
	return pivot

func _fender(parent: Node3D,center: Vector3,radius: float,width: float,paint: Material) -> void:
	var surface := SurfaceTool.new()
	surface.begin(Mesh.PRIMITIVE_TRIANGLES)
	for i in 12:
		var a := lerpf(-.93,1.23,float(i)/12.0)
		var b := lerpf(-.93,1.23,float(i+1)/12.0)
		for side: float in [-1,1]:
			var pa := center+Vector3(0,cos(a)*radius,sin(a)*radius)
			var pb := center+Vector3(0,cos(b)*radius,sin(b)*radius)
			var qa := pa+Vector3(side*width*.5,-.034,0)
			var qb := pb+Vector3(side*width*.5,-.034,0)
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
