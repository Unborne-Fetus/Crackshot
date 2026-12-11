extends Node3D

const ShipIdentity := preload("res://scripts/ship_identity.gd")
const FieldAudio := preload("res://scripts/field_audio.gd")
const TRAVEL_GUIDE := preload("res://shaders/workshop_lift_guide.gdshader")
## Opaque Meridian service cabin. Travel and player ownership belong to the caller.
## Local floor datum is y=0; the single doorway faces +Z on both landings.
const FRONT := 1.70
const CLEAR_HALF_WIDTH := 1.16
const INTERIOR_HALF_WIDTH := 1.80
const CLEAR_HEIGHT := 2.90
const OUTER_HALF_WIDTH := 2.59
const PORTAL_HEIGHT := 2.40
const DOOR_HALF_WIDTH := 1.17
const DOOR_TRAVEL := 1.23
const DOOR_SECONDS := .56
const CUE_NOMINAL_SECONDS := 3.0
const CUE_METER_WIDTH := .82
const CUE_SWEEPS_PER_SECOND := .64

var _wanted_open := false
var _door_fraction := 0.0
var _doors: Array[AnimatableBody3D] = []
var _status_text := "STANDING BY"
var _indicator: Label3D
var _door_indicator: Label3D
var _landing_indicator: Label3D
var _solid_shell: StaticBody3D
var _steel: StandardMaterial3D
var _wall: StandardMaterial3D
var _door: StandardMaterial3D
var _edge: StandardMaterial3D
var _floor: StandardMaterial3D
var _black: StandardMaterial3D
var _lamp: StandardMaterial3D
var _amber: StandardMaterial3D
var _travel_direction := 0
var _travel_elapsed := 0.0
var _travel_guides: Node3D
var _travel_finish: ShaderMaterial
var _travel_meter_fills: Array[MeshInstance3D] = []
var _travel_drive: AudioStreamPlayer3D
static var _drive_loop: AudioStreamWAV


func _ready() -> void:
	_make_materials()
	_solid_shell = StaticBody3D.new()
	_solid_shell.name = "CabinShell"
	_solid_shell.collision_layer = 1
	_solid_shell.collision_mask = 0
	add_child(_solid_shell)
	_build_shell()
	_build_trim()
	_build_travel_cue()
	for side: float in [-1.0,1.0]:
		_build_door(side)
	_apply_door_fraction()
	set_status(_status_text)
	_apply_travel_cue()


func board_point() -> Vector3:
	return to_global(Vector3(0.0,.035,.10))


func exit_point() -> Vector3:
	return to_global(Vector3(0.0,.035,FRONT+1.25))


func set_doors(open: bool) -> void:
	_wanted_open = open


func doors_fully_open() -> bool:
	return _door_fraction >= 1.0


func doors_fully_closed() -> bool:
	return _door_fraction <= 0.0


func set_status(status: String) -> void:
	_status_text = status
	if is_instance_valid(_landing_indicator):
		_landing_indicator.text = status
	_refresh_cabin_status()


# The caller can transfer the current elapsed time between the two
# stationary shells, so the guide motion doesn't restart at handoff.
func set_travel_cue(direction: int, elapsed: float=0.0) -> void:
	_travel_direction = clampi(direction,-1,1)
	_travel_elapsed = maxf(0.0,elapsed) if is_finite(elapsed) else 0.0
	if is_node_ready():
		_apply_travel_cue()


func _refresh_cabin_status() -> void:
	var message := _status_text
	if _travel_direction!=0:
		message = "ASCENDING" if _travel_direction>0 else "DESCENDING"
	if is_instance_valid(_indicator):
		_indicator.text = message
	if is_instance_valid(_door_indicator):
		_door_indicator.text = message


func _apply_travel_cue() -> void:
	var active := _travel_direction!=0
	_sync_travel_drive()
	_travel_guides.visible = active
	set_process(active)
	_refresh_cabin_status()
	if active:
		_update_travel_cue()


func _process(delta: float) -> void:
	_travel_elapsed += delta
	_update_travel_cue()
	if is_instance_valid(_travel_drive):
		_travel_drive.volume_db = _travel_drive_gain()


static func _drive_sample() -> AudioStreamWAV:
	if _drive_loop!=null:
		return _drive_loop
	const RATE := 24000
	var data := PackedByteArray()
	data.resize(RATE*2)
	# Integer components complete whole cycles at the loop boundary.
	# A soft higher motor whine carries on small speakers; the low tone
	# and lightly modulated sidebands give it the character of a load.
	for i in RATE:
		var phase := TAU*float(i)/float(RATE)
		var drive := .23*sin(76.*phase)+.16*sin(152.*phase)
		drive += (.09+.035*cos(3.*phase))*sin(237.*phase)
		drive += (.045+.020*cos(9.*phase))*sin(461.*phase)
		data.encode_s16(i*2,roundi(drive*32767.))
	_drive_loop = AudioStreamWAV.new()
	_drive_loop.format = AudioStreamWAV.FORMAT_16_BITS
	_drive_loop.mix_rate = RATE
	_drive_loop.loop_mode = AudioStreamWAV.LOOP_FORWARD
	_drive_loop.loop_end = RATE
	_drive_loop.data = data
	return _drive_loop


func _travel_drive_gain() -> float:
	return lerpf(-46.,-22.,smoothstep(0.,.28,_travel_elapsed))


func _sync_travel_drive() -> void:
	if _travel_direction==0:
		if is_instance_valid(_travel_drive):
			_travel_drive.stop()
		return
	if DisplayServer.get_name()=="headless" and not FieldAudio.allow_headless_preview:
		return
	if not is_instance_valid(_travel_drive):
		_travel_drive = AudioStreamPlayer3D.new()
		_travel_drive.name = "CabinTravelDrive"
		_travel_drive.bus = &"SFX"
		_travel_drive.position = Vector3(-1.38,2.52,-.92)
		_travel_drive.unit_size = 1.7
		_travel_drive.max_distance = 8.0
		_travel_drive.stream = _drive_sample()
		add_child(_travel_drive)
	var pitch := 1.06 if _travel_direction>0 else .94
	var pitch_changed := not is_equal_approx(_travel_drive.pitch_scale,pitch)
	_travel_drive.pitch_scale = pitch
	_travel_drive.volume_db = _travel_drive_gain()
	if not _travel_drive.playing or pitch_changed:
		# Use the carried cue clock rather than restarting at the new landing.
		_travel_drive.play(fposmod(_travel_elapsed*pitch,1.0))


func _update_travel_cue() -> void:
	# UV travels downward. The visual marks move opposite the cabin.
	_travel_finish.set_shader_parameter(&"guide_head",fposmod(.18+float(_travel_direction)*_travel_elapsed*CUE_SWEEPS_PER_SECOND,1.0))
	# This is an indicator of the timed ride, not a claim the room
	# finished loading. Hold short of the end until the doors release.
	var progress := clampf(_travel_elapsed/CUE_NOMINAL_SECONDS,.025,.96)
	for i in _travel_meter_fills.size():
		var fill := _travel_meter_fills[i]
		fill.scale.x = progress
		fill.position.x = (-1.0 if i==0 else 1.0)*CUE_METER_WIDTH*(1.0-progress)*.5


func _physics_process(delta: float) -> void:
	var next := move_toward(_door_fraction,1.0 if _wanted_open else 0.0,delta/DOOR_SECONDS)
	if next != _door_fraction:
		_door_fraction = next
		_apply_door_fraction()
		if next==0.0 or next==1.0:
			_play_door_latches(next==1.0)


func _play_door_latches(open: bool) -> void:
	# Both physical leaf stops emit independently as the listener turns or passes.
	for i in _doors.size():
		var at := _doors[i].to_global(Vector3(0.,.82,0.))
		var voice := FieldAudio.spatial(self,&"lift_latch",at,-20.0 if open else -18.0,9.5)
		if is_instance_valid(voice):
			voice.unit_size = 2.2
			voice.pitch_scale = .94 if i==0 else 1.06


func _apply_door_fraction() -> void:
	var shift := smoothstep(0.,1.,_door_fraction)*DOOR_TRAVEL
	for i in _doors.size():
		_doors[i].position.x = (-1.0 if i==0 else 1.0)*(DOOR_HALF_WIDTH*.5+shift)


func _make_materials() -> void:
	_steel = _material("#4b555d",.60,.36)
	_wall = _material("#343d42",.36,.56)
	_door = _material("#515c60",.53,.44)
	_edge = _material("#ad845b",.61,.42)
	_floor = _material("#44474a",.32,.67)
	_black = _material("#161e21",.19,.58)
	_lamp = _material("#aed9d2",.1,.48,.88)
	_amber = _material("#edb67b",.18,.54,.48)


func _material(hex: String, metal: float, rough: float, luminance := 0.) -> StandardMaterial3D:
	var result := StandardMaterial3D.new()
	result.albedo_color = Color(hex)
	result.metallic = metal
	result.roughness = rough
	# Both sides of the enclosed vehicle stay opaque in either hallway.
	result.cull_mode = BaseMaterial3D.CULL_DISABLED
	if luminance > 0.:
		result.emission_enabled = true
		result.emission = Color(hex)
		result.emission_energy_multiplier = luminance
	return result


func _solid(label: String, center: Vector3, size: Vector3, finish: Material) -> void:
	_box(_solid_shell,label,center,size,finish)
	var collider := CollisionShape3D.new()
	collider.name = label+"Collision"
	var shape := BoxShape3D.new()
	shape.size = size
	collider.shape = shape
	_solid_shell.add_child(collider)
	collider.position = center


func _box(parent: Node3D, label: String, center: Vector3, size: Vector3, finish: Material) -> MeshInstance3D:
	var visuals := MeshInstance3D.new()
	visuals.name = label
	var piece := BoxMesh.new()
	piece.size = size
	visuals.mesh = piece
	visuals.material_override = finish
	parent.add_child(visuals)
	visuals.position = center
	return visuals


func _build_shell() -> void:
	_solid("CabinFloor",Vector3(0,-.14,.02),Vector3(3.96,.28,3.91),_floor)
	_solid("CoveredRoof",Vector3(0,CLEAR_HEIGHT+.14,-.02),Vector3(3.96,.28,3.91),_steel)
	_solid("RearWall",Vector3(0,CLEAR_HEIGHT*.5,-1.79),Vector3(3.96,CLEAR_HEIGHT,.22),_wall)
	for side: float in [-1.0,1.0]:
		var label := "Port" if side<0.0 else "Starboard"
		_solid(label+"Wall",Vector3(side*(INTERIOR_HALF_WIDTH+.11),CLEAR_HEIGHT*.5,-.015),
			Vector3(.22,CLEAR_HEIGHT,3.58),_wall)
		# From either station, solid returns hide retracting panels outside
		# the walk opening. The actual doorway never becomes a side gap.
		var return_width := OUTER_HALF_WIDTH-CLEAR_HALF_WIDTH
		_solid(label+"DoorPocket",Vector3(side*(CLEAR_HALF_WIDTH+return_width*.5),CLEAR_HEIGHT*.5,FRONT+.17),
			Vector3(return_width,CLEAR_HEIGHT,.19),_steel)
		_box(self,label+"PocketCap",Vector3(side*(OUTER_HALF_WIDTH-.04),CLEAR_HEIGHT*.5,FRONT+.03),
			Vector3(.08,CLEAR_HEIGHT,.37),_black)
	_solid("PortalLintel",Vector3(0,(PORTAL_HEIGHT+CLEAR_HEIGHT)*.5,FRONT+.10),
		Vector3(CLEAR_HALF_WIDTH*2.,CLEAR_HEIGHT-PORTAL_HEIGHT,.4),_steel)


func _build_trim() -> void:
	_box(self,"RearInset",Vector3(0,1.77,-1.664),Vector3(2.82,1.17,.048),_black)
	_box(self,"RearInsetMargin",Vector3(0,2.37,-1.631),Vector3(2.86,.045,.046),_edge)
	_box(self,"RearInsetLight",Vector3(0,2.30,-1.629),Vector3(2.18,.036,.044),_lamp)
	_box(self,"RearBaseRail",Vector3(0,.19,-1.651),Vector3(3.6,.14,.058),_black)
	for side: float in [-1.0,1.0]:
		var label := "Port" if side<0.0 else "Starboard"
		_box(self,label+"HandRail",Vector3(side*1.70,1.05,-.06),Vector3(.083,.079,2.42),_edge)
		_box(self,label+"WaistBand",Vector3(side*1.784,1.05,-.04),Vector3(.037,.24,3.28),_black)
		_box(self,label+"UpperBand",Vector3(side*1.779,2.48,-.04),Vector3(.04,.076,3.27),_edge)
		_box(self,label+"CeilingLight",Vector3(side*1.06,2.867,-.22),Vector3(.21,.052,2.50),_lamp)
		_box(self,label+"DoorLiner",Vector3(side*1.203,1.20,FRONT+.277),Vector3(.086,2.40,.076),_edge)
		_box(self,label+"PortalLight",Vector3(side*1.25,2.29,FRONT+.279),Vector3(.068,.064,.047),_lamp)
	_box(self,"ThresholdBand",Vector3(0,.006,FRONT+.13),Vector3(2.25,.009,.17),_edge)
	_box(self,"HeaderLight",Vector3(0,2.426,FRONT+.315),Vector3(2.34,.038,.026),_lamp)
	_box(self,"ExteriorDisplayBack",Vector3(0,2.625,FRONT+.315),Vector3(1.68,.31,.048),_black)
	_text("CabinTitle",ShipIdentity.CAPS + "  /  WORKSHOP LIFT",Vector3(0,1.98,-1.588),37,.0033,Color("#bed7ce"))
	_indicator = _text("CabinDirection","",Vector3(0,1.64,-1.58),42,.0039,Color("#edb67b"))
	_landing_indicator = _text("LandingDirection","",Vector3(0,2.624,FRONT+.353),32,.00265,Color("#b8ded3"))
	_box(self,"InteriorDisplayBack",Vector3(0,2.53,FRONT-.12),Vector3(1.76,.24,.03),_black)
	_door_indicator = _text("DoorDirection","",Vector3(0,2.53,FRONT-.142),36,.00325,Color("#edb67b"))
	_door_indicator.rotation.y = PI
	# Emissive strips communicate the geometry even when the containing
	# world has night lighting. Keep the fill inside 3.5m and shadowless.
	var cabin_light := OmniLight3D.new()
	cabin_light.name = "CabinFill"
	cabin_light.position = Vector3(0,2.48,-.16)
	cabin_light.light_color = Color("#c5e6dc")
	cabin_light.light_energy = .63
	cabin_light.omni_range = 3.55
	cabin_light.shadow_enabled = false
	add_child(cabin_light)


func _build_travel_cue() -> void:
	_travel_guides = Node3D.new()
	_travel_guides.name = "CabinTravelCues"
	add_child(_travel_guides)
	_travel_finish = ShaderMaterial.new()
	_travel_finish.shader = TRAVEL_GUIDE
	var rail := QuadMesh.new()
	rail.size = Vector2(.075,1.96)
	# The slim front and rear pairs are in the side reveals, not on
	# the sliding leaves. There are no new collision objects or lights.
	for side: float in [-1.0,1.0]:
		for facing_front: bool in [false,true]:
			var panel := MeshInstance3D.new()
			panel.name = ("DoorGuide" if facing_front else "RearGuide")+("Left" if side<0.0 else "Right")
			panel.mesh = rail
			panel.material_override = _travel_finish
			panel.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
			panel.position = Vector3(side*1.50,1.38,1.758 if facing_front else -1.661)
			panel.rotation.y = PI if facing_front else 0.0
			_travel_guides.add_child(panel)
	var meter_finish := _material("#dba66d",0.,.68)
	meter_finish.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	for face: float in [1.0,-1.0]:
		var y := 1.405 if face>0.0 else 2.452
		var z := -1.603 if face>0.0 else FRONT-.140
		var slot := _box(_travel_guides,"TravelMeterTrack",Vector3(0,y,z),Vector3(CUE_METER_WIDTH,.019,.009),_edge)
		var fill := _box(_travel_guides,"TravelMeterFill",Vector3(0,y,z+face*.007),Vector3(CUE_METER_WIDTH,.012,.005),meter_finish)
		slot.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		fill.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		_travel_meter_fills.append(fill)


func _text(label: String, copy: String, center: Vector3, lettering: int, scale_px: float, ink: Color) -> Label3D:
	var item := Label3D.new()
	item.name = label
	item.text = copy
	item.position = center
	item.font_size = lettering
	item.pixel_size = scale_px
	item.modulate = ink
	item.outline_size = 0
	item.shaded = false
	add_child(item)
	return item


func _build_door(side: float) -> void:
	var leaf := AnimatableBody3D.new()
	leaf.name = "PortDoor" if side<0.0 else "StarboardDoor"
	leaf.collision_layer = 1
	leaf.collision_mask = 0
	leaf.sync_to_physics = false
	leaf.position = Vector3(side*DOOR_HALF_WIDTH*.5,PORTAL_HEIGHT*.5,FRONT+.035)
	add_child(leaf)
	_doors.append(leaf)
	var leaf_size := Vector3(DOOR_HALF_WIDTH,PORTAL_HEIGHT,.128)
	_box(leaf,"OpaqueLeaf",Vector3.ZERO,leaf_size,_door)
	var solid := CollisionShape3D.new()
	var proxy := BoxShape3D.new()
	proxy.size = leaf_size
	solid.shape = proxy
	leaf.add_child(solid)
	for face: float in [-1.0,1.0]:
		var suffix := "Interior" if face<0.0 else "Landing"
		_box(leaf,suffix+"BaseRail",Vector3(0,-.90,face*.072),Vector3(1.15,.28,.022),_black)
		_box(leaf,suffix+"Shoulder",Vector3(0,.79,face*.073),Vector3(1.15,.042,.023),_edge)
		_box(leaf,suffix+"SeamLight",Vector3(-side*.341,.61,face*.073),Vector3(.035,.30,.019),_amber)
