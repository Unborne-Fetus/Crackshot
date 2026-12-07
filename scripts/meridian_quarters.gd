extends Node3D
const SignFit := preload("res://scripts/physical_sign_fit.gd")
const WallMirrors := preload("res://scripts/atrium_wall_mirrors.gd")
var _wall_mirrors: Node3D
## Atrium furnishings in the former fixed seating band. Displays are read-only:
## campaign rewards remain the only source of truth and nothing here auto-equips.
const Chamfer := preload("res://scripts/field_chamfer.gd")
const Arsenal := preload("res://scripts/arsenal.gd")
const WeaponModels := preload("res://scripts/arsenal_models.gd")
const Gridline := preload("res://scripts/gridline_finish.gd")
const Opalite := preload("res://scripts/gridline_opalite.gd")
const Bike := preload("res://scripts/motorcycle_presentation.gd")
const DECK_Y := 9.0
const BED_X := -13.6
const ARMORY_X := -10.2
const ARMORY_Y := 9.65
const ARMORY_Z := 19.43
const BIKE_X := 8.2
# Only the earned Atrium showpiece is oversized. Keep the ridden and
# Workshop models on their authored scale and leave the berth footprint.
const SHOWCASE_BIKE_SCALE := 1.25
const LOCKER_X := 15.5
const WALL_Z := 14.6
const JUKEBOX_SITE := Vector3(-16.0,DECK_Y,19.43)
const SURVEY_TABLE := Vector3(-12.9,DECK_Y,-16.02)
const MUSEUM_HALF_OPENING := 1.34
const MUSEUM_CLEAR_HEIGHT := 3.18
const MUSEUM_THRESHOLD := -2.58
const MuseumHall := preload("res://scripts/meridian_museum.gd")
const MUSEUM_ENTRANCES := [MuseumHall.MATERIAL_ENTRANCE,MuseumHall.MODEL_ENTRANCE]
const GEAR := [
	&"minigun",&"rocket",&"grapple",&"impulse",&"glider",
	&"aegis",&"trailblazer",&"overdrive",&"medweave",&"phase"
]
# Collectible display plaques only: dimensions, chamfer, tint and abstract
# emblem. These never instantiate functional gear or alter reward logic.
const TOKEN_PROFILES := [
	[Vector2(.48,.24),.050,"#cda16b",0],
	[Vector2(.58,.19),.030,"#b85f53",1],
	[Vector2(.42,.28),.055,"#78bda6",2],
	[Vector2(.53,.22),.026,"#8aaadd",3],
	[Vector2(.60,.16),.036,"#ead4a3",4],
	[Vector2(.44,.27),.031,"#6da9b8",5],
	[Vector2(.55,.20),.049,"#ad8ccb",6],
	[Vector2(.50,.26),.054,"#de9b57",7],
	[Vector2(.45,.25),.023,"#a4c477",8],
	[Vector2(.56,.23),.041,"#9eacbf",9],
]
const WARM := Color("#f1b677")
var _frame: Material
var _metal: Material
var _rubber: Material
var _glass: Material
var _pod_glass: StandardMaterial3D
const POD_DOOR_SECONDS := .42
const POD_FACE := -.89
var _pod_doors: Array[Node3D] = []
var _pod_door_body: StaticBody3D
var _pod_open := 0.0
var _pod_target_open := false
var _charge_lens: StandardMaterial3D
var _display_light: StandardMaterial3D
var _locked_ink: StandardMaterial3D
var _accent: Material
var _rack: StaticBody3D
var _park: Node3D
var _bike: Node3D
var _slots: Dictionary = {}
var _static: Array[MeshInstance3D] = []
var _built := false

var _rebuilt_layout := false
var _museum_doors: Array[Vector3] = []

func build(carbon: Material = null, cobalt: Material = null, rebuilt_layout := false) -> void:
	if _built:
		return
	_built = true
	_rebuilt_layout=rebuilt_layout
	_museum_doors.assign([Vector3(-7.0,9,-110),Vector3(7.0,9,-110)] if rebuilt_layout else MUSEUM_ENTRANCES)
	name = "MeridianQuarters"
	_frame = _paint("#252e34",.72,.48)
	_metal = cobalt if cobalt!=null else _paint("#748583",.83,.34)
	_rubber = carbon if carbon!=null else _paint("#131c22",.13,.76)
	_glass = _paint("#162831",.46,.23)
	_pod_glass = _paint("#7dece695",.12,.20)
	_pod_glass.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	_pod_glass.cull_mode = BaseMaterial3D.CULL_DISABLED
	_charge_lens = _paint("#64e4db",.14,.25)
	_charge_lens.emission_enabled = true
	_charge_lens.emission = Color("#64d9d5")
	_charge_lens.emission_energy_multiplier = .58
	_display_light = _paint("#f2f5f3",.0,.48)
	_display_light.emission_enabled=true
	_display_light.emission=Color("#edf4ff")
	_display_light.emission_energy_multiplier=.85
	_locked_ink = _paint("#aeb9bf78",.05,.82)
	_locked_ink.transparency=BaseMaterial3D.TRANSPARENCY_ALPHA
	_locked_ink.shading_mode=BaseMaterial3D.SHADING_MODE_UNSHADED
	_accent = _paint("#b17742",.73,.38)
	_rack = StaticBody3D.new()
	_rack.name = "QuartersCollision"
	_rack.collision_mask = 0
	add_child(_rack)
	_build_bunk()
	_build_armory()
	_build_bike_berth()
	_build_gear_wall()
	_build_survey_table()
	_build_survey_service_detail()
	_build_jukebox()
	_build_museum_entrances()
	_wall_mirrors=WallMirrors.new()
	_wall_mirrors.name="AtriumWallMirrors"
	add_child(_wall_mirrors)
	_wall_mirrors.build()
	_batch_static_furniture()

func fit_mirrors_to_glazing(pane: MeshInstance3D) -> void:
	if not _rebuilt_layout or not is_instance_valid(pane) or not pane.mesh is BoxMesh:
		return
	var dimensions: Vector3 = (pane.mesh as BoxMesh).size
	var along := pane.global_basis.z.normalized()
	var inward := -pane.global_basis.x.normalized()
	var orientation := Basis(along,Vector3.UP,inward)
	var end_margin := maxf(0.0,dimensions.z*.5-WallMirrors.PANEL_SIZE.x*.5-.70)
	for i in 2:
		var mounting := _wall_mirrors.get_node("AtriumMirror%d" % i) as Node3D
		var center := pane.global_position+along*end_margin*(-1.0 if i==0 else 1.0)
		center.y=to_global(Vector3(0,11.05,0)).y
		# The .065 m frame sits directly against the interior glass face.
		center+=inward*(dimensions.x*.5+.0325+.012)
		mounting.global_transform=Transform3D(orientation,center)

func set_night_phase(amount: float) -> void:
	if not _built:
		return
	var warm := smoothstep(0.0,1.0,clampf(amount,0.0,1.0))
	_pod_glass.albedo_color = Color("#7dece695").lerp(Color("#ffc08195"),warm)
	_charge_lens.albedo_color = Color("#64e4db").lerp(Color("#ffbd7d"),warm)
	_charge_lens.emission = Color("#64d9d5").lerp(Color("#ffad62"),warm)
	_charge_lens.emission_energy_multiplier = lerpf(.58,.37,warm)
	# White reward case lighting remains white throughout the ordinary cycle.
	_display_light.albedo_color=Color("#f2f5f3")
	_display_light.emission=Color("#edf4ff")
	_display_light.emission_energy_multiplier=.85

func set_show_light(enabled:bool,phase:float,blend:float,night:float,red_mix:float,beat:float) -> void:
	if not _built:
		return
	set_night_phase(night)
	if not enabled:
		return
	var palette:=preload("res://scripts/party_palette.gd")
	var tint:=palette.tint(phase,.74).lerp(Color("#ff2424"),red_mix)
	for mat:StandardMaterial3D in [_charge_lens,_display_light]:
		mat.albedo_color=mat.albedo_color.lerp(tint,blend)
		mat.emission=mat.emission.lerp(tint,blend)
		mat.emission_energy_multiplier=lerpf(mat.emission_energy_multiplier,.85,blend)*beat

func sync_rewards(rewards: Dictionary) -> void:
	if not _built:
		return
	var earned := bool(rewards.get(&"motorcycle",false))
	if earned and not is_instance_valid(_bike):
		var bike := Bike.new()
		bike.parked_display = true
		# Center the enlarged wheelbase on the existing berth. In the
		# stand's sideways pose, original model -Z points toward -X.
		var center_x := -(Bike.FRONT_VISUAL_AXLE.z+Bike.REAR_VISUAL_AXLE.z)*.5*SHOWCASE_BIKE_SCALE
		bike.position = Vector3(center_x,.235,.0)
		bike.rotation.y = PI*.5
		_park.add_child(bike)
		bike.get_node("Chassis").scale = Vector3.ONE*SHOWCASE_BIKE_SCALE
		_bike = bike
		_build_parked_collision(bike)
	elif not earned and is_instance_valid(_bike):
		_bike.hide()
		var collision := _bike.get_node_or_null("ParkedMotorcycleCollision") as StaticBody3D
		if is_instance_valid(collision):
			collision.collision_layer = 0
		_bike.queue_free()
		_bike = null
	for id: StringName in _slots:
		var unlocked := bool(rewards.get(id,false))
		_slots[id].display.visible = unlocked
		_slots[id].placeholder.visible = not unlocked

func tick_display_mirror(delta: float,observer: Vector3,enabled: bool,_describing := false,quality := 1,smoothing := false,forward: Vector3=Vector3.ZERO) -> void:
	if is_instance_valid(_wall_mirrors):
		_wall_mirrors.set_quality(quality,smoothing)
		_wall_mirrors.tick(delta,observer,enabled,forward)
	if is_instance_valid(_bike):
		# A report editor keeps the camera visible, so preserve the same
		# bounded exhibit feed as during normal observation.
		_bike.set_mirror_quality(quality)
		_bike.tick_parked_mirrors(delta,observer,enabled)

func can_use_jukebox(world_point: Vector3) -> bool:
	var local := to_local(world_point)-JUKEBOX_SITE
	return _built and absf(local.x)<1.0 and absf(local.y)<.4 and local.z<-.48 and local.z>-2.35

func _build_jukebox() -> void:
	var cabinet := _zone("MeridianJukebox",JUKEBOX_SITE)
	_part(cabinet,"Cabinet",Vector3(0,.84,0),Vector3(1.03,1.68,.66),_frame,.11)
	_part(cabinet,"Face",Vector3(0,1.11,-.35),Vector3(.87,.91,.09),_metal,.07)
	_part(cabinet,"RecordWindow",Vector3(0,1.35,-.41),Vector3(.67,.39,.04),_glass,.04)
	_part(cabinet,"DisplayRail",Vector3(0,1.10,-.44),Vector3(.60,.037,.018),_charge_lens,.008)
	for row in 6:
		_part(cabinet,"SpeakerGrille",Vector3(0,.30+row*.075,-.355),Vector3(.70,.038,.046),_rubber,.008)
	for side: float in [-1.,1.]:
		_part(cabinet,"CabinetTrim",Vector3(side*.46,.84,-.35),Vector3(.035,1.47,.035),_accent,.008)
	SignFit.fit(_label(cabinet,"JUKEBOX",Vector3(0,1.58,-.44),.0038,WARM),Vector2(.81,.19))
	_solid(JUKEBOX_SITE+Vector3(0,.84,0),Vector3(1.03,1.68,.66))

func museum_at(world_point: Vector3) -> int:
	var at := to_local(world_point)
	for i in _museum_doors.size():
		var door: Vector3 = _museum_doors[i]
		if absf(at.y-door.y)<1.1 and absf(at.x-door.x)<1.8 and at.z>=door.z and at.z-door.z<2.8:
			return i
	return -1

func museum_corridor_at(world_point: Vector3) -> int:
	var at := to_local(world_point)
	for i in _museum_doors.size():
		var local: Vector3 = at-_museum_doors[i]
		if absf(local.x)<MUSEUM_HALF_OPENING and local.y>=-.30 and local.y<1.35 \
				and local.z<=.2 and local.z>-3.35:
			return i
	return -1

func museum_crossing_at(world_point: Vector3) -> int:
	var id := museum_corridor_at(world_point)
	if id>=0 and to_local(world_point).z<=_museum_doors[id].z+MUSEUM_THRESHOLD:
		return id
	return -1

func museum_return_feet(id: int) -> Vector3:
	return to_global(_museum_doors[id]+Vector3(0,.04,-.38))

func museum_return_motion(velocity: Vector3) -> Vector3:
	# Both return alcoves face +Z. Keep horizontal motion in the same
	# oriented doorway frame; never carry inward or vertical speed across.
	return global_basis*Vector3(velocity.x,0.,maxf(0.,velocity.z)).limit_length(11.)

func museum_hall_at(world_point: Vector3) -> bool:
	var p := to_local(world_point)
	if _rebuilt_layout:
		return AABB(Vector3(-18,8.8,-130),Vector3(38,10.7,118)).has_point(p)
	return MuseumHall.HALL_BOUNDS.has_point(p) or MuseumHall.FRONT_LANDING_BOUNDS.has_point(p)

func _build_museum_entrances() -> void:
	# The two public galleries use their original walk-through vestibules in the shared museum hall.
	# End cap is beyond the transfer threshold, so a disabled transition
	# (e.g. while a menu is open) can never drop the player off the station.
	for i in _museum_doors.size():
		var origin: Vector3 = _museum_doors[i]
		var portal := _zone("MaterialMuseumEntrance" if i==0 else "ModelMuseumEntrance",origin)
		var pieces := [
			["PassageDeck",Vector3(0,-.14,-1.70),Vector3(3.10,.28,3.72),_frame],
			["PassageRoof",Vector3(0,3.28,-1.70),Vector3(3.10,.20,3.72),_frame],
			["PassageEnd",Vector3(0,1.60,-3.60),Vector3(3.10,3.22,.20),_frame],
			["PassageLeft",Vector3(-1.45,1.60,-1.70),Vector3(.22,3.22,3.72),_metal],
			["PassageRight",Vector3(1.45,1.60,-1.70),Vector3(.22,3.22,3.72),_metal],
		]
		for spec: Array in pieces:
			_part(portal,spec[0],spec[1],spec[2],spec[3],.02)
			_solid(origin+spec[1],spec[2])
		for side: float in [-1.0,1.0]:
			_part(portal,"PassageGuide",Vector3(side*1.14,.011,-1.61),Vector3(.072,.022,3.26),_charge_lens,.008)
		_part(portal,"PassageHeader",Vector3(0,3.38,.04),Vector3(2.64,.37,.13),_frame,.028)
		var sign := _label(portal,"MATERIAL MUSEUM" if i==0 else "MODEL MUSEUM",Vector3(0,3.38,.125),.012,Color("#e7f5f0"))
		sign.rotation.y=0.0
		SignFit.fit(sign,Vector2(2.35,.24))
		# Five flush architectural details per vestibule. Use existing
		# materials so these remain in the established furniture batches.
		# The front frame is outside the walking aperture and above its head.
		for side: float in [-1.0,1.0]:
			_part(portal,"MuseumJambInlay",Vector3(side*1.45,1.62,.172),Vector3(.090,2.87,.025),_metal,.008)
			_part(portal,"MuseumJambCap",Vector3(side*1.45,3.19,.172),Vector3(.16,.085,.038),_accent,.010)
		_part(portal,"MuseumHeaderRule",Vector3(0,3.235,.122),Vector3(2.27,.028,.025),_accent,.005)

func _build_bunk() -> void:
	var p := Vector3(BED_X,DECK_Y,WALL_Z)
	var bunk := _zone("CrewBunk",p)
	# An enclosed, upright booth. Low shoes remain outside the clear footway.
	for face: float in [-1.0,1.0]:
		_part(bunk,"PodFooting",Vector3(face*1.06,.13,.17),Vector3(.32,.26,2.20),_frame,.075)
		_part(bunk,"PodHousing",Vector3(face*1.03,1.38,.17),Vector3(.32,2.70,2.15),_metal,.115)
		_part(bunk,"ChargeRail",Vector3(face*1.02,1.66,-.93),Vector3(.08,.95,.045),_charge_lens,.014)
		_part(bunk,"RecessedChargePanel",Vector3(face*1.02,1.25,-.925),Vector3(.22,1.88,.035),_frame,.036)
		for rung in 4:
			_part(bunk,"ChargeIndicator",Vector3(face*1.02,.57+float(rung)*.19,-.95),Vector3(.095,.064,.021),_charge_lens,.010)
		_part(bunk,"CornerCap",Vector3(face*1.06,2.46,-.94),Vector3(.22,.18,.044),_accent,.032)
		_solid(p+Vector3(face*1.04,1.35,.17),Vector3(.32,2.66,2.15))
		for y: float in [.33,.49,.65]:
			_part(bunk,"HeatVent",Vector3(face*1.192,y,.49),Vector3(.027,.083,.62),_glass,.010)
	_part(bunk,"ReactorBackplate",Vector3(0,1.35,1.15),Vector3(2.25,2.66,.25),_frame,.13)
	_part(bunk,"StandingCharger",Vector3(0,1.36,1.00),Vector3(1.40,2.13,.15),_rubber,.05)
	_part(bunk,"CoreStatus",Vector3(0,1.98,.91),Vector3(.52,.09,.035),_charge_lens,.012)
	for side: float in [-1.,1.]:
		_part(bunk,"BackrestSeam",Vector3(side*.63,1.36,.917),Vector3(.036,1.92,.016),_accent,.008)
		_part(bunk,"CanopyLight",Vector3(side*.63,2.565,.12),Vector3(.11,.018,1.53),_charge_lens,.005)
	_solid(p+Vector3(0,1.35,1.15),Vector3(2.25,2.66,.25))
	_part(bunk,"PodCap",Vector3(0,2.72,.14),Vector3(2.46,.27,2.24),_frame,.105)
	_solid(p+Vector3(0,2.72,.14),Vector3(2.44,.26,2.22))
	_part(bunk,"PodNameplate",Vector3(0,2.72,-.998),Vector3(1.48,.18,.044),_frame,.026)
	SignFit.fit(_label(bunk,"CHARGING POD",Vector3(0,2.72,-1.028),.0046,WARM),Vector2(1.33,.14))
	var portal := _zone("PodDoorPortal",Vector3(0,0,POD_FACE),bunk)
	_pod_door_body = StaticBody3D.new()
	_pod_door_body.name = "PodDoorCollision"
	_pod_door_body.collision_mask = 0
	portal.add_child(_pod_door_body)
	var collision := CollisionShape3D.new()
	var shape := BoxShape3D.new()
	shape.size = Vector3(1.77,2.47,.12)
	collision.shape = shape
	collision.position.y = 1.25
	_pod_door_body.add_child(collision)
	for side: float in [-1.0,1.0]:
		var leaf := _zone("PodDoorLeaf",Vector3(side*.89,0,0),portal)
		_pod_doors.append(leaf)
		_part(leaf,"DoorGlass",Vector3(-side*.445,1.29,0),Vector3(.87,2.34,.09),_pod_glass,.075,false)
		for y: float in [.19,2.39]:
			_part(leaf,"DoorSill",Vector3(-side*.445,y,0),Vector3(.89,.12,.16),_metal,.036,false)
		_part(leaf,"Seal",Vector3(-side*.845,1.29,-.02),Vector3(.071,2.22,.12),_frame,.025,false)

func can_rest(world_point: Vector3) -> bool:
	var p := to_local(world_point)-Vector3(BED_X,DECK_Y,WALL_Z)
	# No interaction through the observation rear wall or from upstairs.
	return _built and absf(p.y)<.38 and absf(p.x)<1.13 and p.z>-2.66 and p.z<.70

func pod_contains_feet(world_point: Vector3) -> bool:
	var p := to_local(world_point)-Vector3(BED_X,DECK_Y,WALL_Z)
	return _built and absf(p.y)<.40 and absf(p.x)<.85 and p.z>POD_FACE-.10 and p.z<.95

func inside_rest_pod(world_point: Vector3) -> bool:
	var p := to_local(world_point)-Vector3(BED_X,DECK_Y,WALL_Z)
	# The holder must clear the doorway with the entire player capsule.
	return _built and absf(p.y)<.32 and absf(p.x)<.45 and p.z>.29 and p.z<.54

func rest_needs_alignment(world_point: Vector3) -> bool:
	var p := to_local(world_point)-Vector3(BED_X,DECK_Y,WALL_Z)
	return p.z<POD_FACE-.25 and absf(p.x)>.035

func rest_entry_point(world_point: Vector3, align: bool) -> Vector3:
	var origin := Vector3(BED_X,DECK_Y,WALL_Z)
	var p := to_local(world_point)-origin
	return to_global(origin+Vector3(0,p.y,minf(p.z,-1.30) if align else .43))

func rest_door_yaw() -> float:
	var outward := -global_basis.z.normalized()
	return atan2(-outward.x,-outward.z)

func rest_exit_point(world_point: Vector3) -> Vector3:
	var origin := Vector3(BED_X,DECK_Y,WALL_Z)
	var p := to_local(world_point)-origin
	# Clear the full doorway by more than a player radius before returning
	# control. Preserve the actual floor height from the entry sequence.
	return to_global(origin+Vector3(0,p.y,POD_FACE-.75))

func pod_fully_closed() -> bool:
	return _pod_open<=0.0

func set_pod_open(value: bool) -> void:
	if _pod_target_open==value:
		return
	_pod_target_open = value
	if value:
		_pod_door_body.set_deferred("collision_layer",0)

func pod_fully_open() -> bool:
	return _pod_open>=1.0

func tick_pod_door(delta: float) -> void:
	var amount := move_toward(_pod_open,1.0 if _pod_target_open else 0.0,maxf(0.0,delta)/POD_DOOR_SECONDS)
	if is_equal_approx(amount,_pod_open):
		return
	_pod_open = amount
	for i in _pod_doors.size():
		var side := -1.0 if i==0 else 1.0
		_pod_doors[i].rotation.y = side*PI*.5*smoothstep(0.0,1.0,_pod_open)
	# Doorway collision exists only at the fully shut end of the animation.
	_pod_door_body.set_deferred("collision_layer",1 if is_zero_approx(_pod_open) else 0)

func _build_survey_table() -> void:
	# Empty bay between the rear glazing and diagonal walking space. Keep
	# this a low, wordless landmark rather than another interactive menu.
	var table := _zone("BasinSurveyTable",SURVEY_TABLE)
	for side: float in [-1.0,1.0]:
		var x := side*1.34
		_part(table,"SurfaceAnchor",Vector3(x,.095,0),Vector3(.46,.19,1.20),_frame,.061)
		_part(table,"Pedestal",Vector3(x,.50,0),Vector3(.37,.89,.46),_metal,.082)
		_part(table,"ServiceLine",Vector3(x,.57,.236),Vector3(.17,.36,.023),_accent,.010)
		_solid(SURVEY_TABLE+Vector3(x,.47,0),Vector3(.38,.92,.48))
	_part(table,"SurveyDesk",Vector3(0,1.00,0),Vector3(3.91,.30,1.55),_metal,.10)
	_part(table,"InsetScreen",Vector3(0,1.155,0),Vector3(3.49,.041,1.28),_glass,.019)
	for side: float in [-1.0,1.0]:
		_part(table,"PoweredRim",Vector3(side*1.79,1.17,0),Vector3(.035,.024,1.27),_charge_lens,.010)
	_solid(SURVEY_TABLE+Vector3(0,1.02,0),Vector3(3.87,.31,1.51))
	# Add non-interactive instrument details within the existing table's
	# plan. Keep the current collision shape and all surrounding aisles.
	var console := _zone("SurveyInstruments",Vector3(0,0,0),table)
	for side: float in [-1.,1.]:
		_part(console,"InstrumentBed",Vector3(side*1.53,1.20,.48),Vector3(.40,.065,.29),_frame,.018)
		for key in 3:
			_part(console,"SurveyKey",Vector3(side*1.53+(float(key)-1.)*.10,1.244,.49),Vector3(.064,.028,.10),_metal,.008)
		_part(console,"StatusLens",Vector3(side*1.53,1.244,.37),Vector3(.29,.021,.035),_charge_lens,.006)
	_part(console,"SurveyScale",Vector3(0,1.184,.59),Vector3(1.16,.015,.035),_accent,.004)
	for step in 9:
		_part(console,"ScaleTick",Vector3(-.52+.13*float(step),1.185,.56),Vector3(.015,.016,.055 if step%4==0 else .030),_metal,.003)
	# Two compact receiver housings occupy the unused rear corners of
	# the desk, inside its existing footprint and above the screen.
	var receivers := _zone("SurveyReceivers",Vector3.ZERO,table)
	for side: float in [-1.,1.]:
		var x := side*1.48
		_part(receivers,"ReceiverHousing",Vector3(x,1.235,-.43),Vector3(.42,.15,.32),_frame,.035)
		_part(receivers,"ReceiverFace",Vector3(x,1.312,-.43),Vector3(.36,.018,.25),_metal,.008)
		for i in 3:
			_part(receivers,"ReceiverVent",Vector3(x+.10*(float(i)-1.),1.324,-.46),Vector3(.036,.012,.13),_frame,.004)
		_part(receivers,"ReceiverIndicator",Vector3(x,1.324,-.32),Vector3(.23,.014,.033),_charge_lens,.005)
		_part(receivers,"ReceiverTrim",Vector3(x,1.24,-.266),Vector3(.31,.025,.013),_accent,.004)
	# A compact rear-edge instrument bridge leaves the contour display clear.
	# All ten pieces share the existing furniture materials and footprint.
	var bridge := _zone("SurveyInstrumentBridge",Vector3.ZERO,table)
	_part(bridge,"BridgeHousing",Vector3(0,1.22,-.675),Vector3(1.12,.14,.18),_frame,.025)
	_part(bridge,"BridgeFace",Vector3(0,1.296,-.675),Vector3(.96,.016,.14),_metal,.006)
	for i in 3:
		var x := float(i-1)*.29
		_part(bridge,"BridgeKey",Vector3(x,1.318,-.64),Vector3(.12,.028,.062),_frame,.008)
		_part(bridge,"BridgeStatus",Vector3(x,1.312,-.716),Vector3(.14,.016,.024),_charge_lens,.004)
	for side: float in [-1.,1.]:
		_part(bridge,"BridgeEndCap",Vector3(side*.53,1.255,-.675),Vector3(.035,.093,.15),_accent,.009)
	# Small layered contour polygons give the impression of a lit terrain
	# survey from the original camera without any new shaders or lights.
	var strokes: Array[SurfaceTool] = [SurfaceTool.new(),SurfaceTool.new()]
	for layer in strokes:
		layer.begin(Mesh.PRIMITIVE_TRIANGLES)
	_survey_contour(strokes,Vector2(-.65,-.07),Vector2(.82,.42),.14,.077)
	_survey_contour(strokes,Vector2(.66,.08),Vector2(.60,.38),1.26,.062)
	for i in strokes.size():
		var traces := MeshInstance3D.new()
		traces.name = "SurveyContourLayer%d"%i
		traces.mesh = strokes[i].commit()
		traces.material_override = _charge_lens if i==0 else _accent
		table.add_child(traces)
		_static.append(traces)

# Detail the previously plain desk pedestal and underside without adding
# furniture into the surrounding walking lanes or new material batches.
func _build_survey_service_detail() -> void:
	var table := get_node("BasinSurveyTable") as Node3D
	var detail := _zone("SurveyServiceDetails",Vector3.ZERO,table)
	for side: float in [-1.0,1.0]:
		var x := side*1.34
		_part(detail,"PedestalAccessPanel",Vector3(x,.48,.245),Vector3(.25,.40,.025),_frame,.018)
		_part(detail,"PedestalHandle",Vector3(x,.59,.268),Vector3(.12,.039,.035),_accent,.008)
		for i in 3:
			_part(detail,"PedestalVent",Vector3(x,.35+float(i)*.046,.263),Vector3(.17,.018,.015),_glass,.004)
		_part(detail,"PedestalStatus",Vector3(x,.68,.257),Vector3(.16,.019,.020),_charge_lens,.004)
		_part(detail,"DeskEdgeReinforcement",Vector3(side*1.66,.88,.68),Vector3(.45,.10,.075),_frame,.018)
		_part(detail,"DeskEdgeCap",Vector3(side*1.66,.88,.724),Vector3(.35,.048,.016),_accent,.006)
	for i in 5:
		var x := float(i-2)*.31
		_part(detail,"DeskServiceSlot",Vector3(x,.906,.759),Vector3(.24,.085,.018),_frame,.010)
		_part(detail,"DeskServiceLatch",Vector3(x,.916,.771),Vector3(.076,.022,.014),_metal,.004)

func _survey_contour(strokes: Array[SurfaceTool],center: Vector2,radius: Vector2,phase: float,rise: float) -> void:
	for tier in 4:
		var point_scale := 1.0-float(tier)*.21
		var height := 1.185+float(tier)*rise
		var previous := Vector3.ZERO
		var stroke := strokes[tier%strokes.size()]
		for k in 11:
			var azimuth := TAU*float(k)/10.0
			var jitter := 1.0+.15*cos(3.0*azimuth+phase)+.075*sin(2.0*azimuth-phase)
			var offset := Vector2(cos(azimuth),sin(azimuth))*radius*jitter*point_scale
			var point := Vector3(center.x+offset.x,height,center.y+offset.y)
			if k>0:
				var side := Vector3.UP.cross(point-previous).normalized()*.014
				for pos: Vector3 in [previous-side,previous+side,point+side,previous-side,point+side,point-side]:
					stroke.set_normal(Vector3.UP)
					stroke.add_vertex(pos)
			previous = point

func _build_armory() -> void:
	var p := Vector3(ARMORY_X,ARMORY_Y,ARMORY_Z)
	var wall := _zone("Armory",p)
	# Match the previous case envelope and collision footprint: two recessed
	# rows share one support backing, clear of the walkway and the window.
	_part(wall,"WallBacking",Vector3(0,1.04,.12),Vector3(6.34,1.88,.23),_frame,.07)
	for y: float in [.27,1.93]:
		_part(wall,"CaseEdge",Vector3(0,y,-.13),Vector3(6.36,.105,.43),_metal,.033)
	# Remove the projecting decorative middle shelf. The two rows retain
	# their original mounting plane and the case keeps its physical envelope.
	_part(wall,"RowDividerLight",Vector3(0,1.06,-.19),Vector3(6.22,.037,.025),_display_light,.008)
	_part(wall,"UpperCaseLight",Vector3(0,1.88,-.32),Vector3(6.22,.031,.034),_display_light,.007)
	_part(wall,"LowerCaseLight",Vector3(0,.32,-.32),Vector3(6.22,.031,.034),_display_light,.007)
	var artist := WeaponModels.new()
	for i in Arsenal.WEAPONS.size():
		var x := (float(i)-1.5)*1.54
		var issued := _zone("WeaponBay%d"%i,Vector3(x,.66,0),wall)
		var super_bay := _zone("SuperBay%d"%i,Vector3(x,1.48,0),wall)
		_build_weapon_display(issued,artist,i,false)
		_build_weapon_display(super_bay,artist,i,true)
	_solid(p+Vector3(0,1.02,-.09),Vector3(6.34,1.94,.66))

func _build_weapon_display(slot: Node3D,artist: RefCounted,index: int,enhanced: bool) -> void:
	_part(slot,"InsetPanel",Vector3(0,0,-.005),Vector3(1.46,.70,.10),_glass,.052)
	var spec: Dictionary = Arsenal.WEAPONS[index]
	var rig: Dictionary = artist.build(index,spec.name,spec.accent)
	var model: Node3D = rig.model
	slot.add_child(model)
	if index==1:
		Gridline.apply(rig)
		Opalite.new().install(rig)
	if enhanced:
		artist.apply_form(rig,1.0,0.0)
		if index==2:
			# Orient the genuine second Super sidearm alongside the first,
			# not behind it as it would be in a side-on first-person pose.
			rig.secondary.position = Vector3(.018,.13,.32)
			rig.secondary.rotation = Vector3(0,.07,.10)
	# The first-person form solver sets the root transform. Replace that
	# pose only after applying the kit so every display is a side profile.
	model.rotation = Vector3(0,PI*.5,0)
	model.position = Vector3.ZERO
	model.scale = Vector3.ONE
	rig.firing.hide()
	rig.offhand.hide()
	var display_name := ("SuperModel%d" if enhanced else "IssuedModel%d") % index
	var geometry := _bake_display_geometry(model,slot,display_name)
	var bounds := geometry.mesh.get_aabb()
	var fit := minf(1.12,minf(1.38/bounds.size.x,.62/bounds.size.y))
	geometry.scale = Vector3.ONE*fit
	geometry.position = Vector3(-bounds.get_center().x*fit,-bounds.get_center().y*fit,-.085-bounds.end.z*fit)
	geometry.visibility_range_end = 47.0

func _bake_display_geometry(model: Node3D, slot: Node3D, display_name: String) -> MeshInstance3D:
	var batches: Dictionary = {}
	var inverse := slot.global_transform.affine_inverse()
	for part: MeshInstance3D in model.find_children("*","MeshInstance3D",true,false):
		if not part.visible or not part.is_visible_in_tree() or part.mesh==null:
			continue
		var placement := inverse*part.global_transform
		for surface in part.mesh.get_surface_count():
			var paint := part.get_active_material(surface)
			if not batches.has(paint):
				var layer := SurfaceTool.new()
				layer.begin(Mesh.PRIMITIVE_TRIANGLES)
				layer.set_material(paint)
				batches[paint] = layer
			(batches[paint] as SurfaceTool).append_from(part.mesh,surface,placement)
	var merged := ArrayMesh.new()
	for layer: SurfaceTool in batches.values():
		layer.commit(merged)
	var display := MeshInstance3D.new()
	display.name = display_name
	display.mesh = merged
	display.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	slot.add_child(display)
	model.hide()
	model.queue_free()
	return display

func _build_bike_berth() -> void:
	# Keep the displayed bike clear of the taller rebuilt arrival jamb.
	var p := Vector3(BIKE_X,DECK_Y,-3.0 if _rebuilt_layout else WALL_Z-.20)
	_park = _zone("MotorcycleBerth",p)
	_part(_park,"Platform",Vector3(0,.11,0),Vector3(4.72,.22,2.12),_frame,.052)
	_part(_park,"DeckInset",Vector3(0,.217,0),Vector3(4.52,.031,1.94),_rubber,.014)
	for z in [-.83,.83]:
		_part(_park,"BerthStripes",Vector3(0,.237,z),Vector3(4.26,.022,.07),_accent,.009)
		for i in 7:
			_part(_park,"TieDown",Vector3(-1.95+float(i)*.65,.247,z),Vector3(.12,.026,.105),_metal,.012)
	_solid(p+Vector3(0,.11,0),Vector3(4.72,.22,2.12))

func _build_parked_collision(bike: Node3D) -> void:
	# The display is solid; the player's mounted bike never receives these
	# shapes. Approximate the silhouette without blocking air beside the tires.
	var body := StaticBody3D.new()
	body.name = "ParkedMotorcycleCollision"
	body.collision_mask = 0
	bike.add_child(body)
	for spec: Array in [
		[Bike.FRONT_VISUAL_AXLE,Vector3(.38,.63,.58)],
		[Bike.REAR_VISUAL_AXLE,Vector3(.47,.63,.58)],
		[Vector3(0,.62,-.40),Vector3(.64,.69,1.84)],
		[Vector3(0,1.08,-.92),Vector3(.84,.20,.34)]]:
		var shape := BoxShape3D.new()
		# Bake dimensions into each shape instead of scaling a physics node.
		shape.size = spec[1]*SHOWCASE_BIKE_SCALE
		var collider := CollisionShape3D.new()
		collider.shape = shape
		collider.position = spec[0]*SHOWCASE_BIKE_SCALE
		body.add_child(collider)

func _build_gear_wall() -> void:
	var p := Vector3(LOCKER_X,DECK_Y,WALL_Z+.36)
	var wall := _zone("GearDisplay",p)
	_part(wall,"Frame",Vector3(0,1.08,0),Vector3(6.88,2.14,.82),_frame,.12)
	_part(wall,"Header",Vector3(0,2.12,-.41),Vector3(6.92,.19,.09),_accent,.03)
	for y: float in [.25,1.10,1.96]:
		_part(wall,"RewardRowLight",Vector3(0,y,-.505),Vector3(6.60,.042,.029),_display_light,.010)
	for side: float in [-1.,1.]:
		_part(wall,"RewardBorderLight",Vector3(side*3.31,1.10,-.505),Vector3(.042,1.73,.029),_display_light,.010)
	for i in GEAR.size():
		var px := (float(i%5)-2.0)*1.31
		var py := 1.53-float(floori(float(i)/5.0))*.86
		var id: StringName = GEAR[i]
		var holder := _zone(String(id).capitalize()+"Display",Vector3(px,py,0),wall)
		_part(holder,"CaseSeat",Vector3(0,0,-.429),Vector3(1.18,.68,.12),_glass,.048)
		var item := _zone("EarnedItem",Vector3(0,-.028,-.54),holder)
		item.rotation.z = -.36
		_build_token(item,i)
		item.hide()
		var placeholder := _zone("LockedOutline",item.position,holder)
		placeholder.rotation=item.rotation
		_build_locked_outline(placeholder,i)
		_slots[id]={"display":item,"placeholder":placeholder}
	_solid(p+Vector3(0,1.07,-.055),Vector3(6.88,2.14,.93))

func _build_locked_outline(parent: Node3D,index: int) -> void:
	# A single thin, translucent border in the real reward module's
	# silhouette. No hidden unlocked model, extra collision or interaction.
	var profile: Array = TOKEN_PROFILES[index]
	var dimensions: Vector2 = profile[0]
	var width := dimensions.x
	var height := dimensions.y
	var thickness := .015
	var rim := SurfaceTool.new()
	rim.begin(Mesh.PRIMITIVE_TRIANGLES)
	rim.set_material(_locked_ink)
	for side: float in [-1.,1.]:
		rim.append_from(Chamfer.make_sized(Vector3(width,thickness,.011),.003),0,Transform3D(Basis.IDENTITY,Vector3(0,side*(height-thickness)*.5,-.061)))
		rim.append_from(Chamfer.make_sized(Vector3(thickness,height-thickness*2.0,.011),.003),0,Transform3D(Basis.IDENTITY,Vector3(side*(width-thickness)*.5,0,-.061)))
	var outline := MeshInstance3D.new()
	outline.name="Silhouette"
	outline.mesh=rim.commit()
	outline.cast_shadow=GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	parent.add_child(outline)

func _build_token(parent: Node3D,index: int) -> void:
	# Different profile, cut and finish for each compact reward cartridge.
	# These are physical display modules, not equippable copies or pickups.
	var profile: Array = TOKEN_PROFILES[index]
	var dimensions: Vector2 = profile[0]
	var width := dimensions.x
	var height := dimensions.y
	var finish := _paint(profile[2],.36,.46)
	var ink := _paint("#18242c",.15,.63)
	_part(parent,"RewardModule",Vector3.ZERO,Vector3(width,height,.097),_metal,float(profile[1]))
	_part(parent,"Inlay",Vector3(0,0,-.057),Vector3(width*.80,height*.65,.025),finish,.020)
	# Each plaque has its own abstract emblem. At most four small
	# decorative marks; no interactive parts or mechanical geometry.
	var strokes: Array
	match int(profile[3]):
		0: strokes=[[Vector2.ZERO,Vector2(.025,.094),.0],[Vector2.ZERO,Vector2(.094,.025),.0]]
		1: strokes=[[Vector2(-.040,0),Vector2(.024,.082),.0],[Vector2(.040,0),Vector2(.024,.082),.0]]
		2: strokes=[[Vector2(-.030,0),Vector2(.022,.080),-.65],[Vector2(.030,0),Vector2(.022,.080),.65]]
		3: strokes=[[Vector2.ZERO,Vector2(.085,.020),.72],[Vector2.ZERO,Vector2(.085,.020),-.72]]
		4: strokes=[[Vector2.ZERO,Vector2(.135,.020),.0],[Vector2(-.075,0),Vector2(.020,.055),.0],[Vector2(.075,0),Vector2(.020,.055),.0]]
		5: strokes=[[Vector2.ZERO,Vector2(.079,.079),.7854]]
		6: strokes=[[Vector2(-.060,0),Vector2(.025,.025),.0],[Vector2.ZERO,Vector2(.025,.025),.0],[Vector2(.060,0),Vector2(.025,.025),.0]]
		7: strokes=[[Vector2.ZERO,Vector2(.025,.105),.0],[Vector2(0,-.037),Vector2(.100,.020),.0],[Vector2(0,.037),Vector2(.100,.020),.0]]
		8: strokes=[[Vector2(-.032,0),Vector2(.020,.085),.48],[Vector2(.032,0),Vector2(.020,.085),.48]]
		_: strokes=[[Vector2.ZERO,Vector2(.110,.022),.0],[Vector2(0,.035),Vector2(.065,.022),.0],[Vector2(0,-.035),Vector2(.065,.022),.0]]
	for i in strokes.size():
		var stroke: Array = strokes[i]
		var at: Vector2 = stroke[0]
		var size: Vector2 = stroke[1]
		var mark := _part(parent,"IdentificationMark%d"%i,Vector3(at.x,at.y,-.076),Vector3(size.x,size.y,.012),ink,.006)
		mark.rotation.z=float(stroke[2])

func _zone(tag: String,at: Vector3,parent: Node3D=null) -> Node3D:
	var group := Node3D.new()
	group.name = tag
	group.position = at
	(parent if parent!=null else self).add_child(group,true)
	return group

func _part(parent: Node3D,tag: String,at: Vector3,size: Vector3,paint: Material,bevel: float,batch_static := true) -> MeshInstance3D:
	var view := MeshInstance3D.new()
	view.name = tag
	view.mesh = Chamfer.make_sized(size,bevel)
	view.material_override = paint
	view.position = at
	view.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	parent.add_child(view,true)
	if batch_static and parent.name!=&"EarnedItem":
		_static.append(view)
	return view

func _batch_static_furniture() -> void:
	var materials := {}
	var inverse := global_transform.affine_inverse()
	for part in _static:
		var paint := part.material_override
		if not materials.has(paint):
			var surface := SurfaceTool.new()
			surface.begin(Mesh.PRIMITIVE_TRIANGLES)
			surface.set_material(paint)
			materials[paint] = surface
		var batch: SurfaceTool = materials[paint]
		batch.append_from(part.mesh,0,inverse*part.global_transform)
		part.hide()
		part.queue_free()
	var mesh := ArrayMesh.new()
	for surface: SurfaceTool in materials.values():
		surface.commit(mesh)
	var batched := MeshInstance3D.new()
	batched.name = "FurnishingGeometry"
	batched.mesh = mesh
	batched.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	add_child(batched)
	_static.clear()

func _solid(at: Vector3,size: Vector3,roll := 0.0) -> void:
	var volume := CollisionShape3D.new()
	var block := BoxShape3D.new()
	block.size = size
	volume.shape = block
	volume.position = at
	volume.rotation.z = roll
	_rack.add_child(volume)

func _label(parent: Node3D,caption: String,at: Vector3,scale_px: float,tint: Color) -> Label3D:
	var sign := Label3D.new()
	sign.font_size=60
	sign.pixel_size=scale_px
	sign.outline_size=5
	sign.text=caption
	sign.modulate=tint
	sign.rotation.y=PI
	sign.position=at
	parent.add_child(sign)
	return sign

func _paint(hex: String,metal: float,rough: float) -> StandardMaterial3D:
	var material := StandardMaterial3D.new()
	material.albedo_color=Color(hex)
	material.metallic=metal
	material.roughness=rough
	return material
