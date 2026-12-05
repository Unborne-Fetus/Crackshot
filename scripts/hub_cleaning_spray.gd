extends "res://scripts/hub_polisher.gd"
## Visual-only cleaning bottle. Retains the established contact, sleeve,
## wear-restoration and cloth interfaces without a rotating brush.
var _mist: MultiMeshInstance3D
var _trigger: Node3D
const DROPLETS := 36
const NOZZLE := Vector3(0,-.045,-.075)

func _ready() -> void:
	var shell := _paint(Color("#85c7c5"),.31,.08)
	var trim := _paint(Color("#e7e9df"),.48,.04)
	var dark := _paint(Color("#24343b"),.62,.10)
	_box(_body_batches,Vector3(.115,.17,.095),.035,shell,Vector3(0,.19,.045))
	_drum(_body_batches,.040,.054,.035,trim,Vector3(0,.097,.045),20)
	_box(_body_batches,Vector3(.082,.062,.145),.015,trim,Vector3(0,.051,-.004))
	_box(_body_batches,Vector3(.042,.047,.055),.009,dark,Vector3(0,.008,-.075))
	_box(_body_batches,Vector3(.073,.074,.007),.006,trim,Vector3(0,.19,-.004))
	_bake(self,"CleaningSprayBottle",_body_batches)
	_trigger = Node3D.new()
	_trigger.name = "SprayTrigger"
	_trigger.position = Vector3(0,.058,.085)
	add_child(_trigger)
	_box(_head_batches,Vector3(.033,.069,.022),.008,dark,Vector3(0,.031,0))
	_bake(_trigger,"TriggerLever",_head_batches)
	_mist = MultiMeshInstance3D.new()
	_mist.name = "CleaningMist"
	var drops := MultiMesh.new()
	drops.transform_format = MultiMesh.TRANSFORM_3D
	var bead := SphereMesh.new()
	bead.radius=.003
	bead.height=.006
	bead.radial_segments=6
	bead.rings=3
	var translucent := _paint(Color("#d7ffff68"),.20,.0)
	translucent.transparency=BaseMaterial3D.TRANSPARENCY_ALPHA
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

func _update_mist(seconds: float, strength: float, distance: float) -> void:
	_mist.multimesh.visible_instance_count=roundi(DROPLETS*clampf(strength,0.0,1.0))
	_trigger.rotation.x=.22*strength*pow(.5+.5*sin(seconds*15.0),2.0)
	for i in DROPLETS:
		var t := fposmod(seconds*2.6+float(i)*.61803399,1.0)
		var angle := float(i)*2.399963
		var radius := .075*t*sqrt(float(i%7+1)/7.0)
		var at := NOZZLE+Vector3(cos(angle)*radius,-distance*t,sin(angle)*radius)
		_mist.multimesh.set_instance_transform(i,Transform3D(Basis.IDENTITY.scaled(Vector3.ONE*(.7+.6*t)),at))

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
