extends Node3D
## Camera-space glove for accepted relay actions only. No input, camera or
## character transforms, hitboxes, or save state belong to this presentation.
enum Action { SWIPE, TUNE, TRANSMIT }
const DURATIONS := [.62, .56, .42]
const REST := [Vector3(-.30,-.28,-.47),Vector3(.30,-.29,-.47)]
const EXIT_SECONDS := .24
const POSE_IN_SECONDS := .17
var _hands: Array[Node3D] = []
var _fingers: Array[Array] = []
var _entry: Array[Transform3D] = []
var _exit: Array[Transform3D] = []
var _leaving := false
var _idle_clock := 0.0
var _control: Node3D
var _actor: CharacterBody3D
var _action:=Action.SWIPE
var _elapsed:=0.0
var _hand: Node3D
var _digits: Array[Node3D]=[]
var _card: Node3D

func _ready() -> void:
	hide()
	set_process(false)
	var cloth:=_finish(Color("#342c26"),.91)
	var leather:=_finish(Color("#503a28"),.74)
	var pad:=_finish(Color("#241e1e"),.66)
	var brass:=_finish(Color("#956f46"),.42)
	var mint:=_finish(Color("#5bc7a3"),.37)
	for side in 2:
		var hand := Node3D.new()
		hand.name = "RelayLeftGlove" if side==0 else "RelayRightGlove"
		add_child(hand)
		_hands.append(hand)
		var geometry := Node3D.new()
		geometry.scale.x = 1.0 if side==0 else -1.0
		hand.add_child(geometry)
		_form(geometry,Vector3(0,-.145,.014),Vector3(.116,.31,.083),cloth)
		_form(geometry,Vector3(0,-.068,.008),Vector3(.129,.075,.09),leather)
		_form(geometry,Vector3(0,-.005,0),Vector3(.102,.105,.047),leather)
		_form(geometry,Vector3(.051,-.006,.006),Vector3(.053,.032,.036),pad).rotation.z=-.46
		var fingers: Array[Node3D] = []
		for i in 4:
			var digit:=Node3D.new()
			digit.position=Vector3(-.037+.023*i,.036,0)
			geometry.add_child(digit)
			fingers.append(digit)
			var length:=[.044,.064,.070,.060][i] as float
			_form(digit,Vector3(0,length*.28,0),Vector3(.022,length*.72,.027),leather)
			_form(digit,Vector3(0,length*.75,-.004),Vector3(.019,length*.47,.025),pad).rotation.x=-.30
		_fingers.append(fingers)
		if side==1:
			_card=Node3D.new()
			_card.name="RelayKeycard"
			_card.position=Vector3(.045,.031,-.02)
			_card.rotation.z=-.18
			geometry.add_child(_card)
	_form(_card,Vector3.ZERO,Vector3(.090,.055,.007),pad,false)
	_form(_card,Vector3(.031,0,.004),Vector3(.009,.044,.002),mint,false)
	_form(_card,Vector3(-.018,.004,.004),Vector3(.026,.020,.002),brass,false)

func cue(actor:CharacterBody3D,action:Action,control: Node3D) -> void:
	_actor=actor
	_action=action
	_control=control
	_elapsed=0.0
	_leaving=false
	_entry.clear()
	if not visible:
		_idle_clock=0.0
	for side in 2:
		_entry.append(_hands[side].transform if visible else _stowed(side))
	var active := 0 if action==Action.TUNE else 1
	_hand=_hands[active]
	_digits.assign(_fingers[active])
	_card.visible=action==Action.SWIPE
	_pose(0.0)
	show()
	set_process(true)

func finish() -> void:
	if not visible or _leaving:
		return
	_leaving=true
	_elapsed=0.0
	_exit.clear()
	for hand in _hands:
		_exit.append(hand.transform)

func clear() -> void:
	_leaving=false
	hide()
	set_process(false)

func _process(delta:float) -> void:
	if not is_instance_valid(_actor) or not _actor.active or _actor.health<=0.0 or _actor.motorcycle_active or _actor.lift_passenger:
		clear()
		return
	if _actor._report_pose_frozen:
		return
	_elapsed+=delta
	_idle_clock+=delta
	if _leaving:
		for side in 2:
			_hands[side].transform = _exit[side].interpolate_with(_stowed(side),smoothstep(0.0,EXIT_SECONDS,_elapsed))
		if _elapsed>=EXIT_SECONDS:
			clear()
		return
	var phase := minf(1.0,_elapsed/float(DURATIONS[_action]))
	if phase>=.91:
		_card.hide()
	_pose(phase)

func _stowed(side:int) -> Transform3D:
	return Transform3D(Basis.IDENTITY,REST[side]+Vector3(0,-.28,.02))

func _control_reach(side:int) -> Vector3:
	var neutral := Vector3(-.24 if side==0 else .22,-.20,-.61)
	if not is_instance_valid(_control):
		return neutral
	var target := to_local(_control.global_position)
	if target.z>-.19:
		return neutral
	var projected := target*(neutral.z/target.z)
	# Follow the visible control without pulling the wrist out of frame.
	return Vector3(clampf(projected.x,-.43,.43),clampf(projected.y-.056,-.36,.07),neutral.z)

func _pose(phase:float) -> void:
	var reach:=smoothstep(0.0,.34,phase)*(1.0-smoothstep(.64,1.0,phase))
	var stroke:=smoothstep(.34,.59,phase)
	var tap:=smoothstep(.33,.47,phase)*(1.0-smoothstep(.48,.61,phase))
	var active := 0 if _action==Action.TUNE else 1
	var blend := smoothstep(0.0,POSE_IN_SECONDS,phase*float(DURATIONS[_action]))
	for side in 2:
		var hand := _hands[side]
		var at: Vector3 = REST[side]+Vector3(0,.012,.005)*(.5+.5*sin(_idle_clock*3.0+side*.55))
		var angles := Vector3(-.28,.09,-.31 if side==0 else .31)
		if side==active:
			at=at.lerp(_control_reach(side),reach)
			match _action:
				Action.SWIPE:
					at+=Vector3(.29*(stroke-.72),.023*stroke,0)*reach
					angles.z+=.53*stroke*reach
				Action.TUNE:
					at+=Vector3(.020,0,-.025)*reach
					angles+=Vector3(-.13,.37,.76)*stroke*reach
				Action.TRANSMIT:
					at+=Vector3(.024,.013,-.077*tap)*reach
					angles.x-=.25*tap
		hand.transform=_entry[side].interpolate_with(Transform3D(Basis.from_euler(angles),at),blend)
		for i in _fingers[side].size():
			var curl := .20
			if side==active:
				curl=.84 if _action==Action.SWIPE else (.73 if i!=3 else .13)
				if _action==Action.TUNE:
					curl=.52+.45*stroke
			_fingers[side][i].rotation.x=-lerpf(.18,curl,reach if side==active else .0)

func _finish(color:Color,roughness:float) -> StandardMaterial3D:
	var mat:=StandardMaterial3D.new()
	mat.albedo_color=color
	mat.roughness=roughness
	# Local dim ambient fill keeps the glove visible in a dark cabinet's shadow.
	mat.emission_enabled=true
	mat.emission=color
	mat.emission_energy_multiplier=.23
	return mat

func _form(parent:Node3D,at:Vector3,size:Vector3,mat:Material,round_form:=true) -> MeshInstance3D:
	var part:=MeshInstance3D.new()
	if round_form:
		var shape:=SphereMesh.new()
		shape.radius=.5
		shape.height=1.0
		shape.radial_segments=12
		shape.rings=6
		part.mesh=shape
		part.scale=size
	else:
		var shape:=BoxMesh.new()
		shape.size=size
		part.mesh=shape
	part.position=at
	part.material_override=mat
	part.cast_shadow=GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	parent.add_child(part)
	return part
