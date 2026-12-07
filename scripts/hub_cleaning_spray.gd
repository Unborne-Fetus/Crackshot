extends "res://scripts/hub_polisher.gd"
## Visual-only cleaning bottle. Retains the established contact, sleeve,
## wear-restoration and cloth interfaces without a rotating brush.
var _mist: MultiMeshInstance3D
var _trigger: Node3D
const DROPLETS := 64
const NOZZLE := Vector3(0,-.045,-.075)
const TRIGGER_PIVOT := Vector3(0,.058,.085)
const TRIGGER_MAX_ANGLE := .22
static var _mist_texture: ImageTexture

static func mist_texture() -> ImageTexture:
	if _mist_texture!=null:
		return _mist_texture
	var soft := Image.create(64,64,false,Image.FORMAT_RGBA8)
	for y in 64:
		for x in 64:
			var radius := (Vector2(x+.5,y+.5)/32.0-Vector2.ONE).length()
			var alpha := exp(-5.5*radius*radius)*(1.0-smoothstep(.65,1.0,radius))
			soft.set_pixel(x,y,Color(1.0,1.0,1.0,alpha))
	soft.generate_mipmaps()
	_mist_texture=ImageTexture.create_from_image(soft)
	return _mist_texture

func _ready() -> void:
	var shell := _paint(Color("#85c7c5"),.31,.08)
	var trim := _paint(Color("#e7e9df"),.48,.04)
	var dark := _paint(Color("#24343b"),.62,.10)
	_box(_body_batches,Vector3(.115,.17,.095),.035,shell,Vector3(0,.19,.045))
	_drum(_body_batches,.040,.054,.035,trim,Vector3(0,.097,.045),20)
	_box(_body_batches,Vector3(.082,.062,.145),.015,trim,Vector3(0,.051,-.004))
	# Fit the reservoir, collar, head, outlet and hinge together with
	# deliberate solid insertion. The mist outlet remains unchanged.
	_box(_body_batches,Vector3(.064,.038,.065),.008,trim,Vector3(0,.084,.045))
	_box(_body_batches,Vector3(.052,.032,.052),.006,trim,Vector3(0,.031,-.068))
	_box(_body_batches,Vector3(.042,.047,.055),.009,dark,Vector3(0,.008,-.075))
	_box(_body_batches,Vector3(.036,.024,.036),.005,dark,Vector3(0,-.023,-.075))
	# Fixed hinge support extends from the pump head to the moving pivot.
	_box(_body_batches,Vector3(.050,.031,.054),.005,trim,Vector3(0,.058,.066))
	for side:float in [-1.0,1.0]:
		_box(_body_batches,Vector3(.010,.029,.028),.003,dark,TRIGGER_PIVOT+Vector3(side*.021,0,0))
	_box(_body_batches,Vector3(.073,.074,.007),.006,trim,Vector3(0,.19,-.004))
	var label_ink := _paint(Color("#4b8586"),.63,.0)
	for row in 3:
		_box(_body_batches,Vector3(.044-.006*row,.004,.002),.001,label_ink,Vector3(0,.205-.014*row,-.009))
	for side: float in [-1.,1.]:
		_box(_body_batches,Vector3(.005,.102,.016),.002,trim,Vector3(side*.054,.185,.062))
	_bake(self,"CleaningSprayBottle",_body_batches)
	_trigger = Node3D.new()
	_trigger.name = "SprayTrigger"
	_trigger.position = TRIGGER_PIVOT
	add_child(_trigger)
	# The lever has a round hinge pin through the fixed support cheeks.
	var pin:=CylinderMesh.new()
	pin.top_radius=.011
	pin.bottom_radius=.011
	pin.height=.046
	pin.radial_segments=16
	pin.rings=0
	_add(_head_batches,pin,dark,Vector3.ZERO,Vector3(0,0,PI*.5))
	_box(_head_batches,Vector3(.033,.069,.022),.008,dark,Vector3(0,.031,0))
	_bake(_trigger,"TriggerLever",_head_batches)
	_mist = MultiMeshInstance3D.new()
	_mist.name = "CleaningMist"
	var drops := MultiMesh.new()
	drops.transform_format = MultiMesh.TRANSFORM_3D
	drops.use_colors=true
	var bead := QuadMesh.new()
	bead.size=Vector2(.015,.015)
	var translucent := _paint(Color("#d7ffff"),.20,.0)
	translucent.albedo_texture=mist_texture()
	translucent.texture_filter=BaseMaterial3D.TEXTURE_FILTER_LINEAR_WITH_MIPMAPS
	translucent.vertex_color_use_as_albedo=true
	translucent.shading_mode=BaseMaterial3D.SHADING_MODE_UNSHADED
	translucent.billboard_mode=BaseMaterial3D.BILLBOARD_ENABLED
	translucent.transparency=BaseMaterial3D.TRANSPARENCY_ALPHA
	translucent.depth_draw_mode=BaseMaterial3D.DEPTH_DRAW_DISABLED
	bead.material=translucent
	drops.mesh=bead
	drops.instance_count=DROPLETS
	drops.visible_instance_count=0
	_mist.multimesh=drops
	_mist.cast_shadow=GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	add_child(_mist)
	if model_artist!=null:
		_build_hands()
		_right_glove.position=Vector3(.008,.11,.105)

static func mist_sample(t:float,radial:float,angle:float,amount:float,distance:float) -> Vector4:
	var radius:=.055*t*sqrt(radial)
	var fade:=smoothstep(0.,.14,t)*(1.-smoothstep(.62,1.,t))
	return Vector4(cos(angle)*radius,-distance*t,sin(angle)*radius,fade*.50*amount)

func _update_mist(seconds: float, strength: float, distance: float) -> void:
	var amount := clampf(strength,0.0,1.0)
	var count := roundi(DROPLETS*amount)
	_mist.multimesh.visible_instance_count=count
	_trigger.rotation.x=TRIGGER_MAX_ANGLE*amount*pow(.5+.5*sin(seconds*15.0),2.0)
	# Hidden instances need no transform or color writes. Newly visible
	# instances are initialized by the same loop before this frame renders.
	for i in count:
		var t := fposmod(seconds*2.6+float(i)*.61803399,1.0)
		var radial_sample := fposmod(float(i)*.754877666+.11,1.0)
		var sample:=mist_sample(t,radial_sample,float(i)*2.399963,amount,distance)
		var at := NOZZLE+Vector3(sample.x,sample.y,sample.z)
		var size := (.42+.8*t)*lerpf(.83,1.17,radial_sample)
		_mist.multimesh.set_instance_transform(i,Transform3D(Basis.IDENTITY.scaled(Vector3.ONE*size),at))
		_mist.multimesh.set_instance_color(i,Color(1.,1.,1.,sample.w))

func animate_contact(seconds: float,brush: Vector3,brush_up: Vector3,cloth: Vector3,cloth_up: Vector3,
		camera: Camera3D,shoulder_left: Vector3,shoulder_right: Vector3,engagement: float = 1.0) -> void:
	var lift := 1.0-clampf(engagement,0.0,1.0)
	var facing := -camera.global_basis.z
	var axes := _basis_on_surface(brush_up,facing)
	# The bottle stays away from the surface; the mist ends at the validated contact.
	var gap := .18+.07*lift
	global_transform=Transform3D(axes,brush-axes*NOZZLE+brush_up*gap)
	var wipe_axes := _basis_on_surface(cloth_up,facing)*Basis(Vector3.UP,.12+sin(seconds*9.0)*.24)
	_wiper.global_transform=Transform3D(wipe_axes,cloth+cloth_up*(.001+.14*lift))
	var dt := seconds-_last_contact_seconds
	var valid := dt>.0001 and dt<.16 and _last_cloth.is_finite()
	var motion := wipe_axes.inverse()*((cloth-_last_cloth)/dt) if valid else Vector3.ZERO
	_cloth.call(&"set_contact",seconds,dt if valid else 0.0,Vector2(motion.x,motion.z),engagement,wipe_axes.inverse()*Vector3.DOWN)
	_update_mist(seconds,engagement,gap)
	_last_contact_seconds=seconds
	_last_cloth=cloth
	_fit_sleeve(0,shoulder_left,_left_glove.to_global(Vector3(0,-.016,.075)),camera.global_basis.x*-.067)
	_fit_sleeve(2,shoulder_right,_right_glove.to_global(Vector3(0,-.016,.075)),camera.global_basis.x*.069)

func retract_tools(delta: float) -> void:
	position += Vector3(0,-.65,.24)*minf(delta,.18)
	_update_mist(_last_contact_seconds,0.0,.18)
	_cloth.call(&"set_contact",_last_contact_seconds,delta,Vector2.ZERO,0.0,_wiper.global_basis.inverse()*Vector3.DOWN)
