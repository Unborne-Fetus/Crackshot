extends Node3D
## Powered fortress entry, corresponding to the original cardinal aperture.
## Idle shutters are one collider and one instanced visual; only their body
## moves. Architectural skin and details remain in static draw batches.
const FINISH = preload("res://shaders/field_surfaces.gdshader")
const SURFACES := preload("res://scripts/surface_catalog.gd")
const SignFit := preload("res://scripts/physical_sign_fit.gd")
const OPEN_DEPTH := 14.0
const OPEN_HALF_WIDTH := 13.0
const HOLD := 1.65
const LEAF_BOTTOM := -0.74
const HEAD_CLEAR := 8.25
const LIFT_TRAVEL := HEAD_CLEAR-LEAF_BOTTOM+.38
const OPEN_RATE := 5.5
const CLOSE_RATE := .76
const PORTAL := "PRESSURE ENTRY"

const FACE := Color("#53596c")
const FRAME := Color("#333845")
const PANEL := Color("#66596b")
const DARK := Color("#1d262f")
const BRASS := Color("#a57246")
const STRIPE := Color("#d8a97c")
const GLYPH := Color("#b6d4d6")

static var _unit: BoxMesh
static var _grain: ShaderMaterial
static var _lights: Array[StandardMaterial3D] = []
var _leaf: AnimatableBody3D
var _frame: StaticBody3D
var _lights_mesh: MultiMeshInstance3D
var _player: Node3D
var _sweep: Area3D
var _extension := 0.0
var _drive_half_width := 0.0
var _hold := 0.0
var _light_state := -1
var _struct: Array = [[],[]]

func build(half_width:float,wall_height:float,sector:String) -> void:
	_drive_half_width = half_width-.85
	_frame=StaticBody3D.new()
	_frame.name="GateArmoredFrame"
	_frame.set_meta(&"crackshot_surface_id",SURFACES.id(&"meridian_enamel"))
	_frame.collision_layer=1
	_frame.collision_mask=0
	add_child(_frame)
	_leaf=AnimatableBody3D.new()
	_leaf.name="FortressLiftShutter"
	_leaf.set_meta(&"crackshot_surface_id",SURFACES.id(&"meridian_enamel"))
	_leaf.collision_layer=1
	_leaf.collision_mask=0
	_leaf.sync_to_physics=true
	add_child(_leaf)
	var w := half_width*2.0
	# The lintel begins exactly at the opening's visual edge. A tall
	# segmented hood fills the old gap without protruding onto the catwalk.
	_box(_frame,Vector3(0,(HEAD_CLEAR+wall_height)*.5,-.06),Vector3(w+.18,wall_height-HEAD_CLEAR,1.24),FACE,true)
	_box(_frame,Vector3(0,9.43,-.06),Vector3(w+.32,2.30,2.18),FRAME)
	_box(_frame,Vector3(0,8.46,0),Vector3(w-.42,.35,2.33),BRASS)
	for tier in 8:
		var y := lerpf(11.75,wall_height-1.4,float(tier)/7.0)
		for face: float in [-1.0,1.0]:
			_box(_frame,Vector3(0,y,face*.65),Vector3(w-.42,.19,.17),PANEL)
	# A large accordion pattern describes the enclosed upper lifting well.
	for bank: float in [-1.0,1.0]:
		for face: float in [-1.0,1.0]:
			_box(_frame,Vector3(bank*4.65,17.3,face*.66),Vector3(4.45,11.3,.21),FRAME)
			for row in 6:
				var y := 13.03+float(row)*1.63
				_box(_frame,Vector3(bank*4.65,y,face*.80),Vector3(3.95,.33,.16),PANEL)
				_box(_frame,Vector3(bank*4.65,y-.18,face*.90),Vector3(3.65,.065,.07),BRASS)
	var lamp_transforms: Array[Transform3D] = []
	for side:float in [-1.0,1.0]:
		# Chamfered shoulders visually continue into the parent wall.
		var x := side*(half_width-.36)
		_box(_frame,Vector3(x,4.06,0),Vector3(.77,8.99,2.18),FRAME,true)
		_box(_frame,Vector3(side*(half_width-.48),.70,0),Vector3(1.09,1.8,2.39),DARK)
		_box(_frame,Vector3(side*(half_width-.42),7.03,0),Vector3(1.04,1.65,2.26),PANEL)
		for face: float in [-1.0,1.0]:
			_box(_frame,Vector3(x,4.84,face*1.19),Vector3(.25,5.76,.22),BRASS)
			_box(_frame,Vector3(x,1.76,face*1.21),Vector3(.46,.58,.27),DARK)
			_box(_frame,Vector3(x,.86,face*1.28),Vector3(.38,.23,.12),STRIPE)
			for row in 3:
				lamp_transforms.append(Transform3D(Basis.from_scale(Vector3(.18,.48,.075)),
					Vector3(x,2.69+float(row)*.77,face*1.32)))
	for face:float in [-1.0,1.0]:
		_box(_frame,Vector3(0,9.18,face*1.16),Vector3(7.45,1.12,.14),DARK)
		_box(_frame,Vector3(0,8.69,face*1.245),Vector3(6.78,.076,.077),BRASS)
		_sign(sector+"   /   "+PORTAL,Vector3(0,9.22,face*1.259),face)
		for x:float in [-2.8,-1.4,0,1.4,2.8]:
			lamp_transforms.append(Transform3D(Basis.from_scale(Vector3(.81,.13,.08)),Vector3(x,8.5,face*1.24)))
	# One crisp physical shutter; ribbed plates and layered hazard strips are
	# flush details, not independent rigid bodies or overlapping colliders.
	var door_h := HEAD_CLEAR-LEAF_BOTTOM+.19
	var door_center := (HEAD_CLEAR+LEAF_BOTTOM+.19)*.5
	_box(_leaf,Vector3(0,door_center,0),Vector3(w-.88,door_h,.70),FACE,true)
	for face:float in [-1.0,1.0]:
		for row in 9:
			var y := .36+float(row)*.882
			_box(_leaf,Vector3(0,y,face*.38),Vector3(w-1.30,.16,.105),DARK)
			_box(_leaf,Vector3(0,y+.145,face*.43),Vector3(w-1.15,.12,.125),PANEL)
			for x:float in [-half_width*.67,-half_width*.33,half_width*.33,half_width*.67]:
				var offset := (.29 if row%2==0 else -.29)
				_box(_leaf,Vector3(x+offset,y+.46,face*.394),Vector3(.141,.46,.076),BRASS)
		_box(_leaf,Vector3(0,.80,face*.455),Vector3(w-1.11,.27,.13),DARK)
		_box(_leaf,Vector3(0,4.03,face*.445),Vector3(3.34,1.28,.12),DARK)
		for stripe in 16:
			var x := (float(stripe)-7.5)*.99
			var yaw := .45 if face>0.0 else -.45
			_box(_leaf,Vector3(x,.80,face*.534),Vector3(.49,.13,.068),STRIPE,false,Basis(Vector3.BACK,yaw))
		_box(_leaf,Vector3(0,4.66,face*.52),Vector3(3.11,.09,.065),BRASS)
		_box(_leaf,Vector3(0,3.43,face*.52),Vector3(3.11,.09,.065),BRASS)
	_flush(_frame,_struct[0],"RibbedFortressJamb")
	_flush(_leaf,_struct[1],"FortressLiftPlates")
	_lights_mesh=_lamps(lamp_transforms)
	_sweep=Area3D.new()
	_sweep.name="ClearanceSensor"
	_sweep.collision_layer=0
	_sweep.collision_mask=2 # Guards and wildlife; player handled analytically.
	_sweep.monitorable=false
	_sweep.position.y=(HEAD_CLEAR+LEAF_BOTTOM)*.5
	var trigger := CollisionShape3D.new()
	var zone := BoxShape3D.new()
	zone.size=Vector3(w-.95,HEAD_CLEAR-LEAF_BOTTOM,2.4)
	trigger.shape=zone
	_sweep.add_child(trigger)
	add_child(_sweep)
	_apply_lamps(0)

func _physics_process(delta: float) -> void:
	if not is_instance_valid(_leaf):
		return
	if not is_instance_valid(_player):
		_player=get_tree().get_first_node_in_group(&"player") as Node3D
	var sensor := false
	var clear := true
	if is_instance_valid(_player):
		var p := to_local(_player.global_position)
		var inside_height := p.y>-2.2 and p.y<HEAD_CLEAR+.4
		var approaching := inside_height and absf(p.x)<=OPEN_HALF_WIDTH and absf(p.z)<OPEN_DEPTH
		if inside_height and not approaching and _player.has_method(&"approaching_gate"):
			approaching = bool(_player.call(&"approaching_gate",global_basis,p,_drive_half_width))
		clear=not (inside_height and absf(p.x)<OPEN_HALF_WIDTH-.33 and absf(p.z)<2.35)
		sensor=approaching and (_player.get("active")!=false or not clear)
	if _extension>.005 and is_instance_valid(_sweep) and _sweep.has_overlapping_bodies():
		clear=false
	_hold=HOLD if sensor or not clear else maxf(0.0,_hold-delta)
	var goal:=1.0 if _hold>0.0 else 0.0
	var next:=move_toward(_extension,goal,delta*(OPEN_RATE if goal>0.0 else CLOSE_RATE))
	if not is_equal_approx(_extension,next):
		_extension=next
		_leaf.position.y=smoothstep(0.0,1.0,_extension)*LIFT_TRAVEL
	_apply_lamps(2 if _extension>=.999 else (1 if _extension>.001 else 0))

func _assets() -> void:
	if _unit != null:
		return
	_unit=BoxMesh.new()
	_grain=ShaderMaterial.new()
	_grain.shader=FINISH
	_grain.set_shader_parameter(&"finish",0)
	SURFACES.finish(_grain,&"meridian_enamel",.49,.41)
	_grain.set_shader_parameter(&"instanced_color",true)
	_unit.material=_grain
	for tint:Color in [Color("#fd9273"),Color("#eac384"),Color("#8beedb")]:
		var mat := StandardMaterial3D.new()
		mat.albedo_color=tint
		mat.emission_enabled=true
		mat.emission=tint
		mat.emission_energy_multiplier=.71
		_lights.append(mat)

func _box(parent:Node3D,p:Vector3,size:Vector3,color:Color,solid:=false,basis:=Basis.IDENTITY) -> void:
	var lane := 1 if parent==_leaf else 0
	_struct[lane].append([Transform3D(basis.scaled_local(size),p),color])
	if solid:
		var shape := CollisionShape3D.new()
		var block := BoxShape3D.new()
		block.size=size
		shape.shape=block
		shape.transform=Transform3D(basis,p)
		parent.add_child(shape)

func _flush(parent:Node3D,parts:Array,name_text:String) -> void:
	_assets()
	var multi := MultiMesh.new()
	multi.transform_format=MultiMesh.TRANSFORM_3D
	multi.use_colors=true
	multi.mesh=_unit
	multi.instance_count=parts.size()
	for i in parts.size():
		multi.set_instance_transform(i,parts[i][0])
		multi.set_instance_color(i,parts[i][1])
	var view := MultiMeshInstance3D.new()
	view.name=name_text
	view.multimesh=multi
	view.cast_shadow=GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	parent.add_child(view)
	parts.clear()

func _lamps(data:Array[Transform3D]) -> MultiMeshInstance3D:
	var multi := MultiMesh.new()
	multi.transform_format=MultiMesh.TRANSFORM_3D
	multi.mesh=_unit
	multi.instance_count=data.size()
	for i in data.size():
		multi.set_instance_transform(i,data[i])
	var view := MultiMeshInstance3D.new()
	view.name="FortressGateStatus"
	view.multimesh=multi
	view.cast_shadow=GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	_frame.add_child(view)
	return view

func _apply_lamps(status:int) -> void:
	if _light_state==status or not is_instance_valid(_lights_mesh):
		return
	_light_state=status
	_lights_mesh.material_override=_lights[status]

func _sign(text:String,p:Vector3,face:float) -> void:
	var label := Label3D.new()
	label.name="EntranceDesignation"
	label.text=text
	label.position=p
	label.rotation.y=PI if face<0.0 else 0.0
	label.font_size=74
	label.pixel_size=.0063
	label.modulate=GLYPH
	label.outline_modulate=Color("#0d1820")
	label.outline_size=4
	label.double_sided=false
	label.alpha_cut=Label3D.ALPHA_CUT_OPAQUE_PREPASS
	# The 7.45 x 1.12 fascia has a raised brass strip below the letters.
	SignFit.fit(label,Vector2(7.05,.82))
	_frame.add_child(label)
