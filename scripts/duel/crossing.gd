extends Node3D
## The playable street is bounded by the porches and two cattle fences.
const RYE := preload("res://art/Rye-Regular.ttf")
const WOOD := Color("70392b")
const EDGE := Color("351f22")
const TRIM := Color("df9c55")
var rng := RandomNumberGenerator.new()
var paints := {}

func _ready() -> void:
	rng.seed = 481
	var world := WorldEnvironment.new()
	var env := Environment.new()
	world.environment = env
	env.background_mode = Environment.BG_SKY
	env.sky = Sky.new()
	var sky := ShaderMaterial.new()
	sky.shader = preload("res://shaders/duel_sky.gdshader")
	env.sky.sky_material = sky
	env.ambient_light_source = Environment.AMBIENT_SOURCE_COLOR
	env.ambient_light_color = Color("ffd5be")
	env.ambient_light_energy = .75
	env.fog_enabled = true
	env.fog_light_color = Color("ffad75")
	env.fog_density = .013
	env.fog_sky_affect = .04
	add_child(world)
	var sun := DirectionalLight3D.new()
	sun.rotation_degrees = Vector3(-19,158,0)
	sun.light_color = Color("ffe2af")
	sun.light_energy = 1.48
	sun.shadow_enabled = true
	sun.directional_shadow_max_distance = 41
	add_child(sun)
	var rim := DirectionalLight3D.new()
	rim.rotation_degrees = Vector3(-32,50,0)
	rim.light_color = Color("ffe5cc")
	rim.light_energy = .54
	add_child(rim)
	var ground := _box(Vector3(0,-.1,0),Vector3(180,.2,180),WOOD)
	var sand := ShaderMaterial.new()
	sand.shader = preload("res://shaders/duel_ground.gdshader")
	sand.set_shader_parameter("sand",preload("res://art/wilderness_ground/sand_relief.png"))
	ground.material_override = sand
	_wall(Vector3(0,-.2,0),Vector3(40,.4,40))
	for side in [-1,1]:
		_wall(Vector3(side*6.1,5,0),Vector3(.4,10,25))
		_wall(Vector3(0,5,side*11.8),Vector3(13,10,.4))
		for i in 7:
			_box(Vector3(i*2-6, .6,side*11.85),Vector3(.14,1.2,.14),WOOD)
		for y in [.4,.92]:
			_box(Vector3(0,y,side*11.9),Vector3(12,.14,.09),WOOD)
		for i in 3:
			_store(side,(i-1)*8.,["SALOON","BANK","STABLES","HOTEL","POST","TRADING"][i+3 if side>0 else i])
		for z in [-16.,16.]:
			_pole(side*4.8,z)
			_cactus(Vector3(side*3,0,z*1.3),1.2)
			_cactus(Vector3(side*7,0,z*1.1),.8)
	for i in 36:
		var a := TAU*i/36.
		var center := Vector3(sin(a),0,cos(a))*rng.randf_range(49,68)
		var h := rng.randf_range(5.,24.)
		if absf(center.x)<31:
			h *= .38
		for j in 3:
			var radius := rng.randf_range(6.,13.)
			var pos := center+Vector3(rng.randf_range(-6,6),0,rng.randf_range(-6,6))
			_column(pos,radius,h,Color("964538"),.73)
			_column(pos,radius*1.4,h*.42,Color("ae593d"),.61)
			_column(pos+Vector3.UP*h*.91,radius*.82,h*.09,Color("713337"),.98)
			h *= .76
	for i in 140:
		var p := Vector3(rng.randf_range(4.3,5.95)*(-1 if rng.randf()<.5 else 1),0,rng.randf_range(-11,11))
		var r := rng.randf_range(.035,.14)
		_column(p,r,r*.8,Color("ae6740"),.48)

func _wall(at: Vector3, size: Vector3) -> void:
	var body := StaticBody3D.new()
	var shape := CollisionShape3D.new()
	shape.shape = BoxShape3D.new()
	shape.shape.size = size
	body.add_child(shape)
	body.position = at
	body.set_meta("step_surface",&"grit" if at.y<0 else &"wood")
	add_child(body)

func _piece(mesh: Mesh, at: Vector3, color: Color) -> MeshInstance3D:
	var piece := MeshInstance3D.new()
	piece.mesh = mesh
	piece.position = at
	if not paints.has(color):
		var paint := StandardMaterial3D.new()
		paint.albedo_color = color
		paints[color] = paint
	piece.material_override = paints[color]
	add_child(piece)
	return piece

func _box(at: Vector3, size: Vector3, color: Color) -> MeshInstance3D:
	var mesh := BoxMesh.new()
	mesh.size = size
	return _piece(mesh,at,color)

func _column(at: Vector3, r: float, h: float, color: Color, taper := 1.) -> void:
	var mesh := CylinderMesh.new()
	mesh.radial_segments = 8
	mesh.bottom_radius = r
	mesh.top_radius = r*taper
	mesh.height = h
	_piece(mesh,at+Vector3.UP*h*.5,color)

func _store(side: int, z: float, title: String) -> void:
	var h := rng.randf_range(4.2,6.4)
	var paint: Color = [Color("396067"),Color("98482e"),Color("b87344")][int(z/8)+1]
	_box(Vector3(side*10,h*.5,z),Vector3(4,h,7.6),paint)
	_box(Vector3(side*7,.16,z),Vector3(2,.32,7.7),WOOD)
	for y in [.38,2.85,h-.15,h]:
		_box(Vector3(side*7.91,y,z),Vector3(.24,.12,7.68),TRIM)
	for k in [-1,1]:
		for dz in [1.3,3.64]:
			_box(Vector3(side*6.14,1.49,z+k*dz),Vector3(.15,3,.15),WOOD)
		var x := side*7.95
		_box(Vector3(x,1.55,z+k*2.4),Vector3(.14,1.5,1.62),EDGE)
		for y in [.8,1.55,2.3]:
			_box(Vector3(x-side*.08,y,z+k*2.4),Vector3(.09,.075,1.72),TRIM)
		_box(Vector3(x-side*.08,1.55,z+k*2.4),Vector3(.09,1.56,.07),TRIM)
	_box(Vector3(side*7.92,1.45,z),Vector3(.18,2.32,1.66),EDGE)
	_box(Vector3(side*7,2.9,z),Vector3(2.5,.16,7.9),WOOD).rotation.z = side*.13
	_box(Vector3(side*7.85,3.65,z),Vector3(.22,1.1,5.5),EDGE)
	var sign := Label3D.new()
	sign.text = title
	sign.font = RYE
	sign.font_size = 96
	sign.pixel_size = .008
	sign.modulate = Color("ffd591")
	sign.position = Vector3(side*7.72,3.65,z)
	sign.rotation.y = -side*PI/2
	add_child(sign)

func _pole(x: float,z: float) -> void:
	_box(Vector3(x,3,z),Vector3(.17,6,.17),EDGE)
	for y in [5.,5.6]:
		_box(Vector3(x,y,z),Vector3(2,.12,.12),EDGE)
		if x<0:
			for i in 12:
				var a := Vector3(x+.8*i,y-.46*sin(PI*i/12),z)
				var b := Vector3(x+.8*(i+1),y-.46*sin(PI*(i+1)/12),z)
				_box((a+b)*.5,Vector3(a.distance_to(b),.023,.023),EDGE).rotation.z = atan2(b.y-a.y,.8)

func _cactus(at: Vector3, scale_factor: float) -> void:
	var color := Color("395548")
	var s := scale_factor
	_column(at,.19*s,3.2*s,color,.74)
	for side in [-1,1]:
		var p := at+Vector3(0,1.35+.29*side,0)*s
		_box(p+Vector3.RIGHT*side*.3*s,Vector3(.64,.24,.24)*s,color)
		_column(p+Vector3.RIGHT*side*.59*s,.15*s,s,color,.8)
