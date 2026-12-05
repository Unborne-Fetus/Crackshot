extends Node3D
## Cosmetic first-person orbital polisher, created only on first use.
const Chamfer := preload("res://scripts/field_chamfer.gd")
const FIBER_SHADER := preload("res://shaders/hub_polisher_bristles.gdshader")
const FIBER_RINGS := [24,32,40,52,60,68,76,84]
var _disc: Node3D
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
