extends Node3D
## Camera-space glove for accepted relay actions only. No input, camera or
## character transforms, hitboxes, or save state belong to this presentation.
enum Action { SWIPE, TUNE, TRANSMIT }
const DURATIONS := [.62, .56, .42]
const REST := Vector3(-.36,-.48,-.36)
const REACH := Vector3(-.15,-.15,-.58)
var _actor: CharacterBody3D
var _action:=Action.SWIPE
var _elapsed:=0.0
var _hand: Node3D
var _digits: Array[Node3D]=[]
var _card: Node3D

func _ready() -> void:
	hide()
	set_process(false)
	_hand=Node3D.new()
	_hand.name="RelayGlove"
	add_child(_hand)
	var cloth:=_finish(Color("#342c26"),.91)
	var leather:=_finish(Color("#503a28"),.74)
	var pad:=_finish(Color("#241e1e"),.66)
	var brass:=_finish(Color("#956f46"),.42)
	var mint:=_finish(Color("#5bc7a3"),.37)
	_form(_hand,Vector3(0,-.145,.014),Vector3(.116,.31,.083),cloth)
	_form(_hand,Vector3(0,-.068,.008),Vector3(.129,.075,.09),leather)
	_form(_hand,Vector3(0,-.005,0),Vector3(.102,.105,.047),leather)
	_form(_hand,Vector3(.051,-.006,.006),Vector3(.053,.032,.036),pad).rotation.z=-.46
	for i in 4:
		var digit:=Node3D.new()
		digit.position=Vector3(-.037+.023*i,.036,0)
		_hand.add_child(digit)
		_digits.append(digit)
		var length:=[.044,.064,.070,.060][i] as float
		_form(digit,Vector3(0,length*.28,0),Vector3(.022,length*.72,.027),leather)
		_form(digit,Vector3(0,length*.75,-.004),Vector3(.019,length*.47,.025),pad).rotation.x=-.30
	_card=Node3D.new()
	_card.name="RelayKeycard"
	_card.position=Vector3(.045,.031,-.02)
	_card.rotation.z=-.18
	_hand.add_child(_card)
	_form(_card,Vector3.ZERO,Vector3(.090,.055,.007),pad,false)
	_form(_card,Vector3(.031,0,.004),Vector3(.009,.044,.002),mint,false)
	_form(_card,Vector3(-.018,.004,.004),Vector3(.026,.020,.002),brass,false)

func cue(actor:CharacterBody3D,action:Action) -> void:
	_actor=actor
	_action=action
	_elapsed=0.0
	_card.visible=action==Action.SWIPE
	_pose(0.0)
	show()
	set_process(true)

func clear() -> void:
	hide()
	set_process(false)

func _process(delta:float) -> void:
	if not is_instance_valid(_actor) or not _actor.active or _actor.health<=0.0 or _actor.motorcycle_active or _actor.lift_passenger:
		clear()
		return
	if _actor._report_pose_frozen:
		return
	_elapsed+=delta
	var phase:=_elapsed/float(DURATIONS[_action])
	if phase>=1.0:
		clear()
		return
	_pose(phase)

func _pose(phase:float) -> void:
	var reach:=smoothstep(0.0,.34,phase)*(1.0-smoothstep(.64,1.0,phase))
	var stroke:=smoothstep(.34,.59,phase)
	var tap:=smoothstep(.33,.47,phase)*(1.0-smoothstep(.48,.61,phase))
	_hand.position=REST.lerp(REACH,reach)
	_hand.rotation=Vector3(-.28, .09, -.31)
	match _action:
		Action.SWIPE:
			_hand.position+=Vector3(.29*stroke,.034*stroke,0)*reach
			_hand.rotation.z+=.53*stroke*reach
		Action.TUNE:
			_hand.position+=Vector3(.092,0,-.025)*reach
			_hand.rotation+=Vector3(-.13,.37,.76)*stroke*reach
		Action.TRANSMIT:
			_hand.position+=Vector3(.124,.019,-.077*tap)*reach
			_hand.rotation.x-=.25*tap
	for i in _digits.size():
		var curl:=.84 if _action==Action.SWIPE else (.73 if i!=3 else .13)
		if _action==Action.TUNE:
			curl=.52+.45*stroke
		_digits[i].rotation.x=-curl*reach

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
