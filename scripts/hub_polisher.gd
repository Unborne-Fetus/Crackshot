extends Node3D
## Cosmetic first-person orbital polisher, created only on first use.
const Chamfer := preload("res://scripts/field_chamfer.gd")
const Cloth := preload("res://scripts/cleaning_cloth.gd")
const Contacts := preload("res://scripts/marshal_contact_parts.gd")
const FIBER_SHADER := preload("res://shaders/hub_polisher_bristles.gdshader")
const FIBER_RINGS := [24,32,40,52,60,68,76,84]
## Average bristle tip is here relative to housing. Small overlap gives
## bristles compression rather than a hover gap against the real surface.
const BRUSH_CONTACT := Vector3(0,-.091,-.075)
var model_artist: RefCounted
var _disc: Node3D
var _wiper: Node3D
var _cloth: MeshInstance3D
var _last_cloth := Vector3.INF
var _last_brush := Vector3.INF
var _last_contact_seconds := -1.0
var _right_glove: Node3D
var _left_glove: Node3D
var _sleeves: Array[Node3D] = []
var _marshal_sleeves: Array[MeshInstance3D] = []
var _fibers: ShaderMaterial
var _body_batches: Dictionary = {}
var _head_batches: Dictionary = {}

func _paint(color: Color, roughness: float, metallic: float) -> StandardMaterial3D:
	var m := StandardMaterial3D.new()
	m.albedo_color = color
	m.roughness = roughness
	m.metallic = metallic
	return m

func _add(batches: Dictionary,mesh: Mesh, m: Material, offset: Vector3, euler: Vector3 = Vector3.ZERO) -> void:
	if not batches.has(m):
		var layer:=SurfaceTool.new()
		layer.begin(Mesh.PRIMITIVE_TRIANGLES)
		layer.set_material(m)
		batches[m]=layer
	(batches[m] as SurfaceTool).append_from(mesh,0,Transform3D(Basis.from_euler(euler),offset))

func _mesh(parent: Node3D, name_at: String, mesh: Mesh) -> MeshInstance3D:
	var node := MeshInstance3D.new()
	node.name = name_at
	node.mesh = mesh
	node.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	parent.add_child(node)
	return node

func _bake(parent: Node3D,name_at: String,batches: Dictionary) -> void:
	var merged:=ArrayMesh.new()
	for layer: SurfaceTool in batches.values():
		layer.commit(merged)
	_mesh(parent,name_at,merged)
	batches.clear()

func _box(batches: Dictionary,size: Vector3, radius: float,m: Material, at: Vector3,euler: Vector3 = Vector3.ZERO) -> void:
	_add(batches,Chamfer.make_sized(size,radius),m,at,euler)

func _drum(batches: Dictionary,top: float,bottom: float,height: float,m: Material,at: Vector3,segments: int = 40) -> void:
	var drum:=CylinderMesh.new()
	drum.top_radius=top
	drum.bottom_radius=bottom
	drum.height=height
	drum.radial_segments=segments
	drum.rings=0
	_add(batches,drum,m,at)

func _ready() -> void:
	var black:=_paint(Color("#222c34"),.66,.22)
	var steel:=_paint(Color("#798890"),.34,.84)
	var copper:=_paint(Color("#a06639"),.38,.66)
	var rubber:=_paint(Color("#11191d"),.79,.03)
	var safety:=_paint(Color("#d8a64f"),.5,.22)
	_box(_body_batches,Vector3(.080,.081,.239),.016,black,Vector3(0,.039,.088))
	_box(_body_batches,Vector3(.079,.055,.121),.015,rubber,Vector3(0,.044,.14))
	_box(_body_batches,Vector3(.091,.083,.042),.013,steel,Vector3(0,.046,.203))
	_box(_body_batches,Vector3(.060,.019,.048),.007,safety,Vector3(0,.081,.091))
	for i in 7:
		var z:= .095+i*.013
		for side: float in [-1.,1.]:
			_box(_body_batches,Vector3(.008,.045,.008),.002,rubber,Vector3(side*.038,.046,z),Vector3(.16,0,0))
	# Continuous chamfered saddle joins the grip and round motor housing.
	_box(_body_batches,Vector3(.087,.063,.112),.018,black,Vector3(0,.039,-.027))
	_drum(_body_batches,.067,.088,.048,steel,Vector3(0,.063,-.075))
	_drum(_body_batches,.088,.111,.055,copper,Vector3(0,.020,-.075))
	_drum(_body_batches,.113,.121,.025,black,Vector3(0,-.017,-.075))
	_drum(_body_batches,.117,.122,.009,steel,Vector3(0,-.028,-.075))
	for i in 12:
		var angle:=TAU*i/12.
		var radial:=Vector3(cos(angle),0,sin(angle))
		_drum(_body_batches,.006,.007,.008,steel,Vector3(0,.047,-.075)+radial*.083,6)
		_box(_body_batches,Vector3(.013,.005,.029),.002,rubber,Vector3(0,.084,-.075)+radial*.048,Vector3(0,-angle+PI*.5,0))
	_bake(self,"MotorGripHousing",_body_batches)
	_disc=Node3D.new()
	_disc.name="RotatingBrush"
	add_child(_disc)
	_disc.position=Vector3(0,-.038,-.075)
	_drum(_head_batches,.116,.121,.019,black,Vector3(0,-.005,0))
	_drum(_head_batches,.122,.122,.006,steel,Vector3(0,-.015,0))
	_drum(_head_batches,.118,.113,.008,copper,Vector3(0,-.021,0))
	for i in 7:
		var angle:=TAU*float(i)/7.
		_box(_head_batches,Vector3(.014,.010,.018),.003,safety,Vector3(cos(angle)*.117,-.014,sin(angle)*.117),Vector3(0,-angle+PI*.5,0))
	_bake(_disc,"BrushCarrier",_head_batches)
	_build_fibers()
	_pose(0.0,0.0)
	if model_artist!=null:
		_build_hands()


func _build_fibers() -> void:
	var layer:=SurfaceTool.new()
	layer.begin(Mesh.PRIMITIVE_TRIANGLES)
	var rng:=RandomNumberGenerator.new()
	rng.seed=19637
	for ring in FIBER_RINGS.size():
		var count: int = FIBER_RINGS[ring]
		for i in count:
			var angle:=TAU*(float(i)+float(ring%2)*.5+rng.randf_range(-.15,.15))/count
			var r:=.028+.0123*ring+rng.randf_range(-.0019,.0019)
			var radial:=Vector3(cos(angle),0,sin(angle))
			var root:=radial*r+Vector3(0,-.022,0)
			var width:=rng.randf_range(.0009,.0016)
			var length:=rng.randf_range(.024,.037)
			var phase:=rng.randf()
			var nylon:=Color("#dcc9a0").lerp(Color("#8e6b40"),rng.randf()*.85)
			for edge in 3:
				var start_side:=Vector3(cos(TAU*edge/3.),0,sin(TAU*edge/3.))
				var next_side:=Vector3(cos(TAU*(edge+1)/3.),0,sin(TAU*(edge+1)/3.))
				var normal: Vector3 = (start_side+next_side).normalized()
				for section in 3:
					var t0:=float(section)/3.
					var t1:=float(section+1)/3.
					for corner: Vector2 in [Vector2(0,t0),Vector2(1,t0),Vector2(0,t1),Vector2(1,t0),Vector2(1,t1),Vector2(0,t1)]:
						var t:=corner.y
						var side:=start_side if corner.x==0.0 else next_side
						var point:=root+side*width*(1.-.42*t)+radial*.003*t*t+Vector3.DOWN*length*t
						layer.set_normal(normal)
						layer.set_color(nylon)
						layer.set_uv(Vector2(corner.x,t))
						layer.set_uv2(Vector2(angle,phase))
						layer.add_vertex(point)
	_fibers=ShaderMaterial.new()
	_fibers.shader=FIBER_SHADER
	layer.set_material(_fibers)
	_mesh(_disc,"IndividualNylonBristles",layer.commit())

func animate(seconds: float) -> void:
	_pose(seconds,1.0)

func _pose(seconds: float,contact: float) -> void:
	position=Vector3(.245+sin(seconds*13.)*.023,-.225+sin(seconds*21.)*.006,-.54)
	rotation=Vector3(.49,.05,-.34+sin(seconds*8.)*.052)
	_disc.rotation.y=seconds*16.
	_fibers.set_shader_parameter(&"polish_seconds",seconds)
	_fibers.set_shader_parameter(&"contact",contact)

func _build_hands() -> void:
	_right_glove = model_artist.build_field_glove(self,"PolisherRightGlove",false,false).node
	_right_glove.position = Vector3(.008,.073,.094)
	_right_glove.rotation = Vector3(-.11,0,-.20)
	_right_glove.show()
	_wiper = Node3D.new()
	_wiper.name = "ClothContact"
	add_child(_wiper)
	_cloth=Cloth.new()
	_cloth.live_contact=true
	_wiper.add_child(_cloth)
	_left_glove = model_artist.build_field_glove(_wiper,"ClothLeftGlove",true,true).node
	_left_glove.position=Vector3(.005,.069,.033)
	_left_glove.rotation=Vector3(-.10,-.19,.27)
	_left_glove.show()
	for i in 4:
		_sleeves.append(model_artist.build_suit_link(self,"PolisherSleeve%d"%i,i%2==1,false))
		var side := "Left" if i<2 else "Right"
		_marshal_sleeves.append(Contacts.create_part(side+("UpperArm" if i%2==0 else "Forearm"),self))

func _basis_on_surface(normal: Vector3, camera_forward: Vector3) -> Basis:
	# At a vertical surface the tool handle should point down toward
	# the wrist instead of rolling as view direction crosses the normal.
	var back := Vector3.DOWN.slide(normal) if absf(normal.y)<.18 else -camera_forward.slide(normal)
	if back.length_squared()<.0005:
		back = global_basis.z.slide(normal)
	if back.length_squared()<.0005:
		back = Vector3.BACK.slide(normal)
	back = back.normalized()
	return Basis(normal.cross(back).normalized(),normal,back)

func animate_contact(seconds: float,brush: Vector3,brush_up: Vector3,cloth: Vector3,cloth_up: Vector3,
		camera: Camera3D,shoulder_left: Vector3,shoulder_right: Vector3,engagement: float = 1.0) -> void:
	var lift := 1.0-clampf(engagement,0.0,1.0)
	brush += brush_up*.14*lift-camera.global_basis.y*.12*lift
	cloth += cloth_up*.14*lift-camera.global_basis.y*.12*lift
	var facing := -camera.global_basis.z
	var tool_axes := _basis_on_surface(brush_up,facing)
	global_transform = Transform3D(tool_axes,brush-tool_axes*BRUSH_CONTACT)
	var wipe_axes := _basis_on_surface(cloth_up,facing) * Basis(Vector3.UP,.12+sin(seconds*9.)*.24)
	_wiper.global_transform = Transform3D(wipe_axes,cloth+cloth_up*.001)
	_disc.rotation.y=seconds*16.0
	_fibers.set_shader_parameter(&"polish_seconds",seconds)
	_fibers.set_shader_parameter(&"contact",engagement)
	var dt := seconds-_last_contact_seconds
	var valid := dt>.0001 and dt<.16 and _last_brush.is_finite() and _last_cloth.is_finite()
	var brush_motion := tool_axes.inverse()*((brush-_last_brush)/dt) if valid else Vector3.ZERO
	var cloth_motion := wipe_axes.inverse()*((cloth-_last_cloth)/dt) if valid else Vector3.ZERO
	var drag := Vector2(brush_motion.x,brush_motion.z).limit_length(1.0)
	_fibers.set_shader_parameter(&"contact_shear",drag*.006)
	_cloth.call(&"set_contact",seconds,dt if valid else 0.0,Vector2(cloth_motion.x,cloth_motion.z),engagement,wipe_axes.inverse()*Vector3.DOWN)
	_last_contact_seconds=seconds
	_last_brush=brush
	_last_cloth=cloth
	_fit_sleeve(0,shoulder_left,_left_glove.to_global(Vector3(0,-.016,.075)),camera.global_basis.x*-.067)
	_fit_sleeve(2,shoulder_right,_right_glove.to_global(Vector3(0,-.016,.075)),camera.global_basis.x*.069)

func retract_tools(delta: float) -> void:
	position += Vector3(0,-.65,.24)*minf(delta,.18)
	_fibers.set_shader_parameter(&"contact",0.0)
	_fibers.set_shader_parameter(&"contact_shear",Vector2.ZERO)
	_cloth.call(&"set_contact",_last_contact_seconds,delta,Vector2.ZERO,0.0,_wiper.global_basis.inverse()*Vector3.DOWN)

func _fit_sleeve(side: int,base: Vector3,wrist: Vector3,flare: Vector3) -> void:
	var elbow:=base.lerp(wrist,.51)+Vector3.DOWN*.075+flare
	var imported := _marshal_sleeves.size()==4 and is_instance_valid(_marshal_sleeves[side]) and is_instance_valid(_marshal_sleeves[side+1])
	if imported:
		_sleeves[side].hide()
		_sleeves[side+1].hide()
		Contacts.fit_part(_marshal_sleeves[side],to_local(base),to_local(elbow),global_basis.inverse()*Vector3.FORWARD)
		Contacts.fit_part(_marshal_sleeves[side+1],to_local(elbow),to_local(wrist),global_basis.inverse()*Vector3.FORWARD)
	else:
		_fit_link(_sleeves[side],base,elbow)
		_fit_link(_sleeves[side+1],elbow,wrist)

func _fit_link(link: Node3D,start: Vector3,stop: Vector3) -> void:
	var v := stop-start
	if v.length_squared()<.00001:
		link.hide()
		return
	var up := v.normalized()
	var back := Vector3.BACK.slide(up)
	if back.length_squared()<.01:
		back=Vector3.RIGHT.slide(up)
	back=back.normalized()
	link.global_transform=Transform3D(Basis(up.cross(back),up,back).scaled_local(Vector3(1,v.length(),1)),(start+stop)*.5)
	link.show()
