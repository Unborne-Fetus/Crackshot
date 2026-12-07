extends Node3D
## Permanent low-cost settlement landmarks do not depend on streamed chunks.
const BEAM := preload("res://assets/party_searchlight.gdshader")
const PALETTE := preload("res://scripts/party_palette.gd")
const HEIGHT := 3480.0
const CELEBRATION := preload("res://assets/party_celebration.gdshader")
const FLIGHT_END := .23
# Match the production shader's zero-alpha tail exactly.
const BURST_VISIBLE_END := .9769
const CYCLE_SECONDS := 5.5
const SETTLEMENT_BURST_HEIGHT := 610.0
const MERIDIAN_BURST_HEIGHT := 240.0
const SETTLEMENT_BURST_WIDTH := 340.0
const MERIDIAN_BURST_WIDTH := 195.0
const SHOW_CULL_MARGIN := 50000.0
# Beyond the 48 m physical light range, keep the visible distant beam
# without spending renderer or transform updates on the local spotlight.
const LOCAL_LIGHT_MARGIN := 24.0
var celebrations:Array[MeshInstance3D]=[]
var meridian_celebrations:Array[MeshInstance3D]=[]
var _settlement_launches:Array[Vector3]=[]
var _meridian_launches:Array[Vector3]=[]
var beams:Array[MeshInstance3D]=[]
var origins:Array[Vector3]=[]
var heads:Array[MeshInstance3D]=[]
var spots:Array[SpotLight3D]=[]
var sweep:=0.0
var _active:=false
var _last_phase:float=-1.0
var _last_gain:float=-1.0
var _last_clip:float=-1.0
var _last_observer:=Vector3.INF
var _settlement_volleys:Array[int]=[]
var _meridian_volleys:Array[int]=[]
var _settlement_settled:Array[bool]=[]
var _meridian_settled:Array[bool]=[]

func build(points:Array[Vector3],meridian_points:Array[Vector3]=[]) -> void:
	var shape:=CylinderMesh.new()
	shape.height=HEIGHT
	shape.bottom_radius=.85
	shape.top_radius=75.0
	shape.radial_segments=24
	shape.cap_top=false
	shape.cap_bottom=false
	var housing:=CylinderMesh.new()
	housing.height=1.25
	housing.top_radius=1.12
	housing.bottom_radius=1.42
	var steel:=StandardMaterial3D.new()
	steel.albedo_color=Color("#41474a")
	steel.metallic=.65
	housing.material=steel
	var coast_quad:=QuadMesh.new()
	coast_quad.size=Vector2.ONE*SETTLEMENT_BURST_WIDTH
	var ship_quad:=QuadMesh.new()
	ship_quad.size=Vector2.ONE*MERIDIAN_BURST_WIDTH
	_settlement_launches.assign(points)
	_meridian_launches.assign(meridian_points)
	_settlement_volleys.resize(points.size())
	_meridian_volleys.resize(meridian_points.size())
	_settlement_volleys.fill(-2147483648)
	_meridian_volleys.fill(-2147483648)
	_settlement_settled.resize(points.size())
	_meridian_settled.resize(meridian_points.size())
	_settlement_settled.fill(false)
	_meridian_settled.fill(false)
	for point in meridian_points:
		meridian_celebrations.append(_make_celebration(ship_quad,point,"MeridianFirework"))
	for point in points:
		celebrations.append(_make_celebration(coast_quad,point,"SettlementCelebration"))
		for side:float in [-1.0,1.0]:
			var origin:=point+Vector3(side*8.0,0.0,0.0)
			var head:=MeshInstance3D.new()
			head.mesh=housing
			add_child(head)
			head.position=origin
			heads.append(head)
			var beam:=MeshInstance3D.new()
			beam.mesh=shape
			var mat:=ShaderMaterial.new()
			mat.shader=BEAM
			mat.set_shader_parameter(&"beam_length",HEIGHT)
			beam.material_override=mat
			beam.extra_cull_margin=50000.0
			beam.cast_shadow=GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
			add_child(beam)
			beam.position=origin+Vector3.UP*HEIGHT*.5
			beam.hide()
			beams.append(beam)
			origins.append(origin)
			var spot:=SpotLight3D.new()
			spot.spot_range=48.0
			spot.spot_angle=55.0
			spot.shadow_enabled=false
			spot.light_energy=0.0
			add_child(spot)
			spot.position=origin
			spot.rotation.x=-PI*.5
			spot.hide()
			spots.append(spot)

func _make_celebration(quad:QuadMesh,point:Vector3,label:String) -> MeshInstance3D:
	var display:=MeshInstance3D.new()
	display.name=label
	display.mesh=quad
	display.extra_cull_margin=SHOW_CULL_MARGIN
	var sparkle:=ShaderMaterial.new()
	sparkle.shader=CELEBRATION
	sparkle.set_shader_parameter(&"effect_width",(quad.size.x))
	sparkle.set_shader_parameter(&"remote_min_angle",.052 if label=="MeridianFirework" else .05)
	display.material_override=sparkle
	display.cast_shadow=GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	add_child(display,true)
	display.position=point
	display.hide()
	return display

func _firework_tick(displays:Array[MeshInstance3D],launches:Array[Vector3],phase:float,gain:float,height:float,beat_offset:float,index_stride:float,clip:float,volleys:Array[int],settled:Array[bool],gain_changed:bool,clip_changed:bool,phase_changed:bool,motion_changed:bool) -> void:
	for i in displays.size():
		var display:=displays[i]
		var slot:=sweep/CYCLE_SECONDS+float(i)*index_stride+beat_offset
		var volley:=floori(slot)
		var flight:=fposmod(slot,1.0)
		var pattern:=posmod(i+volley,4)
		var mat:=display.material_override as ShaderMaterial
		var volley_changed:=volleys[i]!=volley
		if motion_changed:
			var at_apex:=flight>=FLIGHT_END
			# Do not even recompute the settled position each frame. A new
			# volley, restart or return from the rising phase invalidates it.
			if not at_apex or not settled[i] or volley_changed or not _active:
				var climb:=clampf(flight/FLIGHT_END,0.0,1.0)
				var rise:=1.0-(1.0-climb)*(1.0-climb)
				var position_now:=launches[i]+Vector3.UP*(8.0+height*lerpf(.87,1.13,float(posmod(i+volley*2,5))*.25)*rise)
				if display.position!=position_now:
					display.position=position_now
			settled[i]=at_apex
			mat.set_shader_parameter(&"progress",flight)
		if volley_changed:
			volleys[i]=volley
			mat.set_shader_parameter(&"burst_style",pattern)
			mat.set_shader_parameter(&"burst_scale",lerpf(.86,1.13,float(posmod(i*2+volley,5))*.25))
		if clip_changed:
			mat.set_shader_parameter(&"effect_view_far",maxf(clip,0.0))
		if phase_changed or volley_changed:
			mat.set_shader_parameter(&"tint",PALETTE.tint(phase+float(i)*.14+beat_offset+float(pattern)*.09,.75))
		if gain_changed:
			mat.set_shader_parameter(&"gain",gain)
		# The shader already discards this tail. Removing its draw call
		# preserves the next volley and all visible phases.
		var visible_now:=flight<BURST_VISIBLE_END
		if display.visible!=visible_now:
			display.visible=visible_now

func tick(phase:float,strength:float,delta:float,clip:float,observer:=Vector3.INF) -> void:
	var gain:=smoothstep(0.0,1.0,strength)
	if gain<=0.0:
		if not _active:
			return
		_active=false
		_last_phase=-1.0
		_last_gain=-1.0
		_last_clip=-1.0
		_last_observer=Vector3.INF
		for display in celebrations:
			display.hide()
		for display in meridian_celebrations:
			display.hide()
		sweep=0.0
		for i in beams.size():
			beams[i].hide()
			spots[i].hide()
		return
	var elapsed:=clampf(delta,0.0,.1)
	var gain_changed:=not _active or gain!=_last_gain
	var clip_changed:=not _active or clip!=_last_clip
	var phase_changed:=not _active or phase!=_last_phase
	var motion_changed:=not _active or elapsed>0.0
	var observer_changed:=observer!=_last_observer
	if not motion_changed and not gain_changed and not clip_changed and not phase_changed and not observer_changed:
		return
	sweep+=elapsed
	_firework_tick(celebrations,_settlement_launches,phase,gain,SETTLEMENT_BURST_HEIGHT,0.0,.19,clip,_settlement_volleys,_settlement_settled,gain_changed,clip_changed,phase_changed,motion_changed)
	_firework_tick(meridian_celebrations,_meridian_launches,phase,gain,MERIDIAN_BURST_HEIGHT,.04,1.0/3.0,clip,_meridian_volleys,_meridian_settled,gain_changed,clip_changed,phase_changed,motion_changed)
	for i in beams.size():
		var beam:=beams[i]
		var mat:=beam.material_override as ShaderMaterial
		if motion_changed:
			var angle:=sweep*(1.08+float(i%5)*.13)+float(i)*2.399963
			var direction:=Vector3(.45*sin(angle),1.0,.43*cos(angle*.83)).normalized()
			var orientation:=Basis(Quaternion(Vector3.UP,direction))
			beam.transform=Transform3D(orientation,origins[i]+direction*HEIGHT*.5)
			heads[i].basis=orientation

		if phase_changed:
			var tint:=PALETTE.tint(phase+float(i%6)/6.0,.86)
			mat.set_shader_parameter(&"beam_tint",tint)

		if gain_changed:
			mat.set_shader_parameter(&"party_gain",gain)
		if clip_changed:
			mat.set_shader_parameter(&"beam_view_far",clip)
		if not _active:
			beam.show()
		var spot:=spots[i]
		var influence:=spot.spot_range+LOCAL_LIGHT_MARGIN
		var local_light:=not observer.is_finite() or observer.distance_squared_to(origins[i])<=influence*influence
		if local_light:
			var waking:=not spot.visible
			if motion_changed or waking:
				# Godot spotlights emit along local -Z; recover the exact beam pose.
				spot.basis=Basis(Quaternion(Vector3.FORWARD,beam.basis.y))
			if phase_changed or waking:
				spot.light_color=PALETTE.tint(phase+float(i%6)/6.0,.86)
			if gain_changed or waking:
				spot.light_energy=5.0*gain
			if waking:
				spot.show()
		elif spot.visible:
			spot.hide()
			spot.light_energy=0.0
	_active=true
	_last_phase=phase
	_last_gain=gain
	_last_clip=clip
	_last_observer=observer
