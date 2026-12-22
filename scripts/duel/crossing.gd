extends Node3D
## Environment shared by the five stages. Static scenery is instanced by
## district and primitive, so a whole storefront costs a handful of draws.
const RYE := preload("res://art/Rye-Regular.ttf")
const WOOD := Color("794432")
const EDGE := Color("32272c")
const TRIM := Color("dbab6e")
const IRON := Color("424047")
const AMBER := Color("ffab4c")
const SAND := preload("res://art/wilderness_ground/sand_relief.png")
const GRAVEL := preload("res://art/wilderness_ground/gravel_relief.png")
const LIGHT := [
	# sky, horizon, bloom, mist, sun, ambient, direction, energy, lamp, clouds
	["284865","ffc27d","ff8c46","f9ab79","ffcf91","bbc3df",Vector3(.24,.215,-1.),1.65,.34,.54],
	["185184","f3e0ba","ffe2b4","efc296","fff0c6","b1d4fc",Vector3(-.4,.62,-1.),1.83,.06,.28],
	["060f29","466d94","4b6bb3","364a72","89b9ff","577bba",Vector3(-.24,.31,-1.),.85,1.42,.21],
	["222e42","a49789","828ba3","736f79","c9d2f7","96a5b3",Vector3(-.36,.48,-1.),.64,1.03,1.16],
	["37224f","ff8054","ff4323","d66b64","ffa456","aba7d2",Vector3(.05,.171,-1.),1.65,.96,.55],
]
var rng := RandomNumberGenerator.new()
var env := Environment.new()
var sky := ShaderMaterial.new()
var sand := ShaderMaterial.new()
var finish := ShaderMaterial.new()
var sun := DirectionalLight3D.new()
var rim := DirectionalLight3D.new()
var town := Node3D.new()
var rail := Node3D.new()
var dust := CPUParticles3D.new()
var freight := Node3D.new()
var rotor := Node3D.new()
var motes := CPUParticles3D.new()
var rain := CPUParticles3D.new()
var lamps: Array[OmniLight3D] = []
var batches := {}
var stage := 0
var quality := 1
var still := false
var breeze := 0.

func _ready() -> void:
	rng.seed = 481
	var world := WorldEnvironment.new()
	world.environment = env
	env.background_mode = Environment.BG_SKY
	env.sky = Sky.new()
	sky.shader = preload("res://shaders/duel_sky.gdshader")
	sky.set_shader_parameter("clouds",preload("res://art/basin_cloud_detail.png"))
	env.sky.sky_material = sky
	env.ambient_light_source = Environment.AMBIENT_SOURCE_COLOR
	env.ambient_light_energy = .63
	env.fog_enabled = true
	env.fog_sky_affect = .02
	add_child(world)
	add_child(sun)
	sun.directional_shadow_max_distance = 37
	sun.directional_shadow_mode = DirectionalLight3D.SHADOW_PARALLEL_2_SPLITS
	sun.shadow_bias = .044
	sun.shadow_normal_bias = 1.
	rim.rotation_degrees = Vector3(-28,55,0)
	add_child(rim)
	finish.shader = preload("res://shaders/duel_street.gdshader")
	finish.set_shader_parameter("grain",GRAVEL)
	finish.set_shader_parameter("timber",preload("res://art/quickdraw/weathered_plank_siding_Diffuse.jpg"))
	finish.set_shader_parameter("timber_n",preload("res://art/quickdraw/weathered_plank_siding_nor_gl.jpg"))
	finish.set_shader_parameter("timber_r",preload("res://art/quickdraw/weathered_plank_siding_Rough.jpg"))
	finish.set_shader_parameter("iron",preload("res://art/quickdraw/rusty_metal_02_Diffuse.jpg"))
	finish.set_shader_parameter("iron_n",preload("res://art/quickdraw/rusty_metal_02_nor_gl.jpg"))
	finish.set_shader_parameter("iron_r",preload("res://art/quickdraw/rusty_metal_02_Rough.jpg"))
	finish.set_shader_parameter("cliff",preload("res://art/quickdraw/rock_face_Diffuse.jpg"))
	finish.set_shader_parameter("cliff_n",preload("res://art/quickdraw/rock_face_nor_gl.jpg"))
	var ground := MeshInstance3D.new()
	var plane := PlaneMesh.new()
	plane.size = Vector2(200,200)
	ground.mesh = plane
	sand.shader = preload("res://shaders/duel_ground.gdshader")
	sand.set_shader_parameter("sand",SAND)
	sand.set_shader_parameter("hardpan",preload("res://art/quickdraw/cracked_red_ground_Diffuse.jpg"))
	sand.set_shader_parameter("hardpan_n",preload("res://art/quickdraw/cracked_red_ground_nor_gl.jpg"))
	sand.set_shader_parameter("shingle",preload("res://art/quickdraw/dry_ground_rocks_Diffuse.jpg"))
	sand.set_shader_parameter("shingle_n",preload("res://art/quickdraw/dry_ground_rocks_nor_gl.jpg"))
	sand.set_shader_parameter("gravel",GRAVEL)
	ground.material_override = sand
	add_child(ground)
	_wall(Vector3(0,-.2,0),Vector3(44,.4,44))
	add_child(town)
	add_child(rail)
	for side in [-1,1]:
		_wall(Vector3(side*6.15,6,0),Vector3(.4,12,25))
		_wall(Vector3(0,6,side*11.85),Vector3(13,12,.4))
		for i in 7:
			_box(Vector3(i*2-6, .6,side*11.85),Vector3(.14,1.2,.14),WOOD)
		for y in [.39,.93]:
			_box(Vector3(0,y,side*11.9),Vector3(12,.126,.09),WOOD)
		for i in 3:
			_barrel(Vector3(side*6.38,0,i*7.-8.6))
			_crate(Vector3(side*6.47,0,i*7.-7.6))
		for i in 32:
			var at := Vector3(side*rng.randf_range(4.6,6.1),0,rng.randf_range(-11,11))
			_tuft(at,rng.randf_range(.13,.42))
		for i in 28:
			_tuft(Vector3(rng.randf_range(-14,14),0,side*rng.randf_range(12.5,24)),rng.randf_range(.25,.8))
		for i in 95:
			var p := Vector3(side*rng.randf_range(3.6,5.93),0,rng.randf_range(-11,11))
			var r := rng.randf_range(.02,.101)
			_column(p,r,r*.84,Color("926246"),.48,2)
		for z in [-16.,16.]:
			_pole(side*5.45,z)
			_cactus(Vector3(side*3.9,0,z*1.3),rng.randf_range(.78,1.36))
			_cactus(Vector3(side*8,0,z*1.1),.8)
	_mountains()
	_water_tower(Vector3(9.,0,-23.))
	_windmill(Vector3(-7.7,0,-20.))
	_flush(self)
	for side in [-1,1]:
		for i in 3:
			_store(side,(i-1)*8.,["SALOON","BANK","STABLES","HOTEL","POST","TRADING"][i+3 if side>0 else i])
	_wagon(Vector3(-4.1,0,-14.7))
	_flush(town)
	_yard()
	_flush(rail)
	_train()
	_particles(motes,200,Color(1.,.83,.59,.62),Vector3(.014,.014,.014),Vector3(.96,.08,.1),1.45,6.)
	_particles(rain,1750,Color(.74,.88,1.,.32),Vector3(.009,.24,.009),Vector3(.16,-1.,.01),14.,1.)
	_drifting_sand()
	apply(0,1,false)

func apply(index: int, detail: int, reduced_motion: bool) -> void:
	stage = index
	quality = detail
	still = reduced_motion
	var l: Array = LIGHT[index]
	var night := index==2
	var wet := index==3
	rail.visible = index in [1,3]
	town.visible = not rail.visible
	sky.set_shader_parameter("zenith",Color(l[0]))
	sky.set_shader_parameter("horizon",Color(l[1]))
	sky.set_shader_parameter("glow",Color(l[2]))
	sky.set_shader_parameter("disc",l[6])
	sky.set_shader_parameter("night",1. if night else 0.)
	sky.set_shader_parameter("cloud_cover",l[9])
	env.fog_light_color = Color(l[3])
	env.fog_density = .024 if wet else (.014 if night else .009)
	env.ambient_light_color = Color(l[5])
	env.ambient_light_energy = .83 if night else .63
	sun.light_color = Color(l[4])
	sun.light_energy = l[7]
	sun.look_at(-Vector3(l[6]))
	sun.shadow_enabled = detail>0
	rim.light_color = Color("ffd2a3") if not wet else Color("b9d7ef")
	rim.light_energy = .68 if night else .36
	finish.set_shader_parameter("lamps",l[8])
	finish.set_shader_parameter("rain",1. if wet else 0.)
	sand.set_shader_parameter("rain",1. if wet else 0.)
	for lamp in lamps:
		lamp.visible = detail>0
		lamp.light_energy = l[8]*2.
	dust.visible = detail>0 and not wet and not still
	dust.emitting = dust.visible
	dust.color = Color(l[3],.16 if night else .29)
	motes.emitting = not wet and detail>0 and not still
	rain.emitting = wet and not still
	motes.visible = motes.emitting
	rain.visible = rain.emitting
	get_viewport().msaa_3d = [Viewport.MSAA_DISABLED,Viewport.MSAA_2X,Viewport.MSAA_4X][detail]

func _process(delta: float) -> void:
	if not still:
		breeze += delta
		finish.set_shader_parameter("wind",breeze)
		freight.position.x = 33.-fposmod(breeze*4.4+11.,85.)
		if stage==3:
			sand.set_shader_parameter("wind",breeze)
		rotor.rotate_z(delta*(.32 if stage!=3 else 1.16))

func _drifting_sand() -> void:
	var sheet := QuadMesh.new()
	sheet.size = Vector2(3.4,.48)
	var paint := StandardMaterial3D.new()
	paint.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	paint.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	paint.billboard_mode = BaseMaterial3D.BILLBOARD_FIXED_Y
	paint.albedo_texture = preload("res://scripts/duel/impact.gd").haze()
	paint.vertex_color_use_as_albedo = true
	sheet.material = paint
	dust.mesh = sheet
	dust.position = Vector3(-8.,.16,-8.)
	dust.amount = 42
	dust.lifetime = 5.5
	dust.preprocess = 5.
	dust.emission_shape = CPUParticles3D.EMISSION_SHAPE_BOX
	dust.emission_box_extents = Vector3(1.,.1,7.)
	dust.gravity = Vector3.ZERO
	dust.direction = Vector3.RIGHT
	dust.initial_velocity_min = 2.84
	dust.initial_velocity_max = 4.
	dust.scale_amount_min = .62
	dust.scale_amount_max = 1.65
	dust.spread = 1.4
	dust.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	add_child(dust)

func _particles(node: CPUParticles3D, count: int, color: Color, size: Vector3, dir: Vector3, speed: float, life: float) -> void:
	var mesh := BoxMesh.new()
	mesh.size = size
	var mat := StandardMaterial3D.new()
	mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	mat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	mat.albedo_color = color
	mesh.material = mat
	node.mesh = mesh
	node.amount = count
	node.lifetime = life
	node.emission_shape = CPUParticles3D.EMISSION_SHAPE_BOX
	node.emission_box_extents = Vector3(9.,2.6,12.)
	node.position = Vector3(-3.,8. if dir.y<0. else 1.7,0.)
	node.gravity = Vector3.ZERO
	node.direction = dir
	node.initial_velocity_min = speed*.75
	node.initial_velocity_max = speed
	node.spread = 1. if dir.y<0. else 13.
	node.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	node.preprocess = life*.7
	add_child(node)

func _wall(at: Vector3, size: Vector3) -> void:
	var body := StaticBody3D.new()
	var shape := CollisionShape3D.new()
	shape.shape = BoxShape3D.new()
	shape.shape.size = size
	body.add_child(shape)
	body.position = at
	body.set_meta("step_surface",&"grit" if at.y<0 else &"wood")
	add_child(body)

func _add(key: int, at: Vector3, size: Vector3, rot: Vector3, color: Color, surface: int) -> void:
	if not batches.has(key):
		batches[key] = []
	batches[key].append([Transform3D(Basis.from_euler(rot).scaled_local(size),at),Color(color.r,color.g,color.b,surface)])

func _box(at: Vector3, size: Vector3, color: Color, rot := Vector3.ZERO, surface := 0) -> void:
	_add(-1,at,size,rot,color,surface)

func _column(at: Vector3, r: float, h: float, color: Color, taper := 1., surface := 0) -> void:
	_add(roundi(taper*20.),at+Vector3.UP*h*.5,Vector3(r,h,r),Vector3.ZERO,color,surface)

func _flush(parent: Node3D) -> void:
	for key in batches:
		var mesh := MultiMesh.new()
		mesh.transform_format = MultiMesh.TRANSFORM_3D
		mesh.use_custom_data = true
		if key==-1:
			mesh.mesh = BoxMesh.new()
		else:
			var cylinder := CylinderMesh.new()
			cylinder.radial_segments = 12
			cylinder.bottom_radius = 1.
			cylinder.top_radius = key*.05
			cylinder.height = 1.
			mesh.mesh = cylinder
		mesh.instance_count = batches[key].size()
		for i in mesh.instance_count:
			var entry: Array = batches[key][i]
			mesh.set_instance_transform(i,entry[0])
			mesh.set_instance_custom_data(i,entry[1])
		var node := MultiMeshInstance3D.new()
		node.multimesh = mesh
		node.material_override = finish
		parent.add_child(node)
	batches.clear()

func _mountains() -> void:
	for i in 47:
		var a := TAU*i/47.
		var center := Vector3(sin(a),0,cos(a))*rng.randf_range(44,74)
		var h := rng.randf_range(8.,22.)
		if absf(center.x)<19:
			h *= .44
		var r := rng.randf_range(4.,10.)
		_column(center,r*1.8,h*.39,Color("aa6348"),.57,2)
		for j in 9:
			var pos := center+Vector3(rng.randf_range(-r,r),0,rng.randf_range(-r,r))
			var radius := rng.randf_range(.22,.59)*r
			var peak := h*rng.randf_range(.48,1.07)
			_column(pos,radius,peak,Color("914833"),.64,2)
			_column(pos+Vector3.UP*peak*.9,radius*.73,.11*peak,Color("673944"),.93,2)
			_column(pos,radius*1.67,peak*.56,Color("bb6a42"),.61,2)

func _store(side: int,z: float,title: String) -> void:
	var high := title in ["HOTEL","BANK","STABLES"]
	var h := 6.6 if high else 4.64
	var x := side*7.98
	var paint: Color = [Color("386068"),Color("904332"),Color("bb8954")][int(z/8)+1]
	_box(Vector3(side*10,h*.5,z),Vector3(4,h,7.6),paint)
	_box(Vector3(side*7.16,.16,z),Vector3(1.72,.32,7.7),WOOD)
	for y in [.4,2.75,h-.22,h]:
		_box(Vector3(x-side*.07,y,z),Vector3(.27,.14,7.68),TRIM)
	for k in [-1,1]:
		for dz in [1.3,3.64]:
			_box(Vector3(side*6.23,1.49,z+k*dz),Vector3(.16,3,.16),WOOD)
			_box(Vector3(side*6.23,2.42,z+k*(dz-.27)),Vector3(.13,.75,.13),WOOD,Vector3(k*.79,0,0))
			_box(Vector3(side*6.23,.52,z+k*dz),Vector3(.23,.55,.23),EDGE)
		_box(Vector3(x-side*.07,h*.5,z+3.68*k),Vector3(.2,h,.19),TRIM)
		for floor_id in range(2 if high else 1):
			var y := 1.56+floor_id*3.43
			var center := Vector3(x,y,z+k*2.42)
			_box(center,Vector3(.12,1.77,1.8),EDGE)
			_box(center-Vector3.RIGHT*.08*side,Vector3(.04,1.5,1.53),Color("c77136") if k>0 or high else Color("24313d"),Vector3.ZERO,3 if k>0 or high else 1)
			for dy in [-.78,0.,.78]:
				_box(center+Vector3(-side*.14,dy,0),Vector3(.12,.078,1.82),WOOD)
			for offset in [-.77,-.25,.25,.77]:
				_box(center+Vector3(-side*.13,0,offset),Vector3(.1,1.62,.064),EDGE)
			_box(center+Vector3(-side*.17,-.91,0),Vector3(.33,.12,2.),TRIM)
	_box(Vector3(x,1.45,z),Vector3(.18,2.32,1.66),EDGE)
	for k in [-1,1]:
		_box(Vector3(x-side*.12,1.42,z+.38*k),Vector3(.1,2.18,.71),WOOD)
		_box(Vector3(x-side*.185,1.38,z+.13*k),Vector3(.08,.19,.06),TRIM)
	_box(Vector3(side*7.05,2.92,z),Vector3(2.41,.18,7.85),WOOD,Vector3(0,0,side*.105))
	_box(Vector3(side*5.97,2.81,z),Vector3(.13,.22,7.89),EDGE)
	_box(Vector3(side*7.85,3.68,z),Vector3(.22,1.1,5.53),EDGE)
	for y in [3.16,4.21]:
		_box(Vector3(side*7.71,y,z),Vector3(.1,.067,5.6),TRIM)
	_box(Vector3(side*8.21,h+.15,z),Vector3(1,.14,7.93),WOOD)
	_box(Vector3(side*8.01,h+.29,z),Vector3(.5,.13,6.94),EDGE)
	_box(Vector3(side*8.07,h+.54,z),Vector3(.39,.43,3.8),paint)
	_sign(town,title,Vector3(side*7.69,3.69,z),side,.008)
	_lantern(Vector3(side*6.54,2.26,z-.96),town)

func _sign(parent: Node3D, title: String, at: Vector3, side: int, pixel: float) -> void:
	var sign := Label3D.new()
	sign.text = title
	sign.font = RYE
	sign.font_size = 96
	sign.pixel_size = pixel
	sign.modulate = Color("ffda95")
	sign.position = at
	sign.rotation.y = -side*PI/2
	parent.add_child(sign)

func _lantern(at: Vector3, parent: Node3D) -> void:
	_column(at,.105,.28,AMBER,1.,3)
	for y in [-.045,.28]:
		_column(at+Vector3.UP*y,.145,.055,EDGE,.78,1)
	_column(at+Vector3.UP*.33,.025,.36,IRON,1.,1)
	var light := OmniLight3D.new()
	light.position = at+Vector3.UP*.145
	light.light_color = AMBER
	light.omni_range = 4.6
	lamps.append(light)
	parent.add_child(light)

func _barrel(at: Vector3) -> void:
	_column(at,.34,.47,WOOD,1.14)
	_column(at+Vector3.UP*.47,.389,.47,WOOD,.88)
	for y in [.04,.25,.67,.88]:
		_column(at+Vector3.UP*y,.366 if y<.2 or y>.8 else .39,.045,IRON,1.,1)

func _crate(at: Vector3) -> void:
	_box(at+Vector3.UP*.44,Vector3(.87,.88,.88),WOOD)
	for k in [-1,1]:
		for y in [.07,.79]:
			_box(at+Vector3(k*.439,y,0),Vector3(.05,.097,.9),TRIM)
		_box(at+Vector3(k*.44,.44,0),Vector3(.05,.107,1.08),TRIM,Vector3(.74,0,0))

func _tuft(at: Vector3, h: float) -> void:
	for i in 9:
		var angle := TAU*i/9.
		var out := Vector3(sin(angle),0,cos(angle))
		var blade := h*rng.randf_range(.53,1.4)
		_box(at+out*blade*.26+Vector3.UP*blade*.32,Vector3(blade*.1,blade,.014),Color("9e773f") if i%2==0 else Color("79713e"),Vector3(rng.randf_range(.12,1.19),angle,0),4)

func _pole(x: float,z: float) -> void:
	_box(Vector3(x,2.86,z),Vector3(.17,5.72,.17),EDGE)
	for y in [4.85,5.44]:
		_box(Vector3(x,y,z),Vector3(2,.12,.12),EDGE)
		for dx in [-.87,.87]:
			_column(Vector3(x+dx,y,z),.073,.22,IRON,1.,1)
		if x<0:
			for i in 16:
				var a := Vector3(x+.682*i,y+.14-.71*sin(PI*i/16),z)
				var b := Vector3(x+.682*(i+1),y+.14-.71*sin(PI*(i+1)/16),z)
				_box((a+b)*.5,Vector3(a.distance_to(b),.031,.031),EDGE,Vector3(0,0,atan2(b.y-a.y,.682)))

func _cactus(at: Vector3, s: float) -> void:
	var color := Color("395548")
	_column(at,.19*s,3.2*s,color,.74,2)
	for side in [-1,1]:
		var p := at+Vector3(0,1.35+.29*side,0)*s
		_box(p+Vector3.RIGHT*side*.3*s,Vector3(.64,.24,.24)*s,color,Vector3.ZERO,2)
		_column(p+Vector3.RIGHT*side*.59*s,.15*s,s,color,.8,2)

func _water_tower(p: Vector3) -> void:
	for x in [-1,1]:
		for z in [-1,1]:
			_box(p+Vector3(x*1.28,3.,z*1.28),Vector3(.27,6.,.27),WOOD)
		for y in [1.6,4.42]:
			_box(p+Vector3(0,y,x*1.28),Vector3(.19,3.79,.2),WOOD,Vector3(0,0,x*.74))
	_box(p+Vector3.UP*6.,Vector3(4.65,.28,4.65),WOOD)
	_column(p+Vector3.UP*6.,2.08,3.34,WOOD)
	for i in 5:
		_column(p+Vector3.UP*(6.26+i*.71),2.13,.085,IRON,1.,1)
	_column(p+Vector3.UP*9.34,2.3,1.13,EDGE,.05,1)

func _windmill(p: Vector3) -> void:
	for side in [-1,1]:
		_box(p+Vector3(.61*side,3.88,0),Vector3(.145,7.94,.17),EDGE,Vector3(0,0,.123*side))
	for i in 6:
		_box(p+Vector3(0,1.+i,0),Vector3(2.-.21*i,.095,.14),WOOD)
	rotor.position = p+Vector3(0,7.81,.24)
	add_child(rotor)
	for i in 14:
		var a := TAU*i/14.
		var vane := MeshInstance3D.new()
		var blade := BoxMesh.new()
		blade.size = Vector3(.26,1.45,.036)
		vane.mesh = blade
		var mat := StandardMaterial3D.new()
		mat.albedo_color = Color("8c6555")
		vane.material_override = mat
		vane.position = Vector3(-sin(a),cos(a),0)*1.08
		vane.rotation = Vector3(0,.47,a)
		rotor.add_child(vane)

func _yard() -> void:
	for side in [-1,1]:
		for z in [-6.,4.]:
			var car := Vector3(side*8.6,0,z)
			_box(car+Vector3.UP*2.32,Vector3(3.,3.16,9.6),Color("8c3a29") if z<0 else Color("476473"))
			for dz in [-4.56,-1.75,1.75,4.56]:
				_box(car+Vector3(-side*1.55,2.32,dz),Vector3(.16,3.4,.19),IRON,Vector3.ZERO,1)
				_column(car+Vector3(-side,.02,dz),.45,.75,EDGE,1.,1)
			_box(car+Vector3(-side*1.55,2.3,0),Vector3(.13,3.2,3.3),WOOD)
			_box(car+Vector3(0,4.,0),Vector3(3.42,.22,9.95),IRON,Vector3.ZERO,1)
			_sign(rail,"PACIFIC",car+Vector3(-side*1.65,2.32,0),side,.006)
			_lantern(car+Vector3(-side*2.,2.8,1.92),rail)
		for i in 6:
			_box(Vector3(side*6.16,.5,-10.+i*4.),Vector3(.16,1.,.16),WOOD)
		_box(Vector3(side*6.18,.83,0),Vector3(.15,.14,23.),WOOD)
	for i in 15:
		_box(Vector3(i*2.-14.,3.5,-30.),Vector3(.45,7.,.44),WOOD)
		_box(Vector3(i*2.-14.,5.,-30.),Vector3(.24,4.2,.22),WOOD,Vector3(0,0,.52))
	_box(Vector3(0,7.,-30.),Vector3(38,.51,2.),EDGE)

# Keep arcade props in the same material batches and weather as the street.
func barricade(crate: Node3D) -> void:
	for plank in 7:
		_box(Vector3(0,plank*.2+.1,0),Vector3(1.85,.192,.78),Color("975538").darkened(.048*(plank%3)))
	for edge in [-1,1]:
		_box(Vector3(edge*.816,.71,0),Vector3(.124,1.43,.84),EDGE)
		_box(Vector3(0,.712,.405*edge),Vector3(1.92,.121,.04),TRIM,Vector3(0,0,.64))
		for y in [.084,1.33]:
			_box(Vector3(0,y,.434*edge),Vector3(1.85,.13,.072),WOOD)
			_add(20,Vector3(edge*.82,y,.485),Vector3(.035,.036,.035),Vector3(PI*.5,0,0),IRON,1)
			_box(Vector3(edge*.91,y,0),Vector3(.05,.12,.89),IRON,Vector3.ZERO,1)
	_flush(crate)

func range_frame(frame: Node3D) -> void:
	for side in [-1,1]:
		var post := Vector3(side*4.61,0,0.)
		_box(post+Vector3.UP*2.16,Vector3(.2,4.32,.21),WOOD)
		_box(post+Vector3.UP*.41,Vector3(.29,.82,.28),EDGE)
		_box(post+Vector3(-side*.35,3.74,0),Vector3(.15,1.05,.15),WOOD,Vector3(0,0,-side*.8))
		for y in [.7,3.44,4.13]:
			_box(post+Vector3.UP*y,Vector3(.27,.12,.33),IRON,Vector3.ZERO,1)
	_box(Vector3(0,4.14,0),Vector3(10.,.24,.23),EDGE)
	_box(Vector3(0,4.2,.13),Vector3(9.9,.044,.034),TRIM)
	_box(Vector3(0,4.,-.06),Vector3(9.2,.083,.1),IRON,Vector3.ZERO,1)
	for i in 17:
		_add(20,Vector3((i-8)*.54,4.1,.126),Vector3(.025,.027,.025),Vector3(PI*.5,0,0),TRIM,1)
	_flush(frame)

func _wheel(at: Vector3, radius: float) -> void:
	for i in 20:
		var angle := TAU*i/20.
		var ray := Vector3(sin(angle),-cos(angle),0)
		_box(at+ray*radius,Vector3(radius*.324,.066,.125),EDGE,Vector3(0,0,angle))
		if i%2==0:
			_box(at+ray*radius*.5,Vector3(.033,radius,.063),TRIM,Vector3(0,0,angle))
	_add(20,at,Vector3(.107,.23,.107),Vector3(PI*.5,0,0),IRON,1)

func _wagon(at: Vector3) -> void:
	_box(at+Vector3.UP*.79,Vector3(3.,.29,1.46),EDGE)
	for side in [-1,1]:
		var deck := at+Vector3(0,0,side*.71)
		for i in 4:
			_box(deck+Vector3.UP*(.99+i*.166),Vector3(3.,.159,.1),WOOD)
		for x in [-1.29,-.63,.63,1.29]:
			_box(deck+Vector3(x,1.17,side*.066),Vector3(.091,.78,.06),IRON,Vector3.ZERO,1)
		_wheel(deck+Vector3(-.98,.66,side*.2),.64)
		_wheel(deck+Vector3(1.,.48,side*.2),.46)
		_box(deck+Vector3(2.35,.5,0),Vector3(2.61,.085,.093),WOOD,Vector3(0,0,-.31))
	_barrel(at+Vector3(-.71,.91,0))
	_crate(at+Vector3(.4,.91,0))

func _train() -> void:
	rail.add_child(freight)
	freight.position = Vector3(22.,7.27,-30.)
	for i in 4:
		var at := Vector3(i*6.8,0,0)
		_box(at+Vector3.UP*.63,Vector3(6.72,.31,2.1),EDGE)
		for axle in [-2.38,-1.46,1.46,2.38]:
			_add(20,at+Vector3(axle,.42,.85),Vector3(.43,.21,.43),Vector3(PI*.5,0,0),IRON,1)
		if i==0:
			_add(20,Vector3(-.86,1.66,0),Vector3(.94,4.71,.94),Vector3(0,0,PI*.5),IRON,1)
			_column(Vector3(-2.34,2.32,0),.31,1.62,EDGE,1.55,1)
			_box(Vector3(2.11,1.94,0),Vector3(2.22,2.6,2.),EDGE)
			_box(Vector3(2.11,2.31,1.),Vector3(1.48,.89,.045),AMBER,Vector3.ZERO,3)
		else:
			_box(at+Vector3.UP*1.97,Vector3(6.52,2.45,2.),WOOD if i!=2 else IRON)
			for j in 6:
				_box(at+Vector3(-2.6+j*1.04,2.34,1.01),Vector3(.77,.82,.05),AMBER,Vector3.ZERO,3)
		_box(at+Vector3(2.1 if i==0 else 0.,3.27,0),Vector3(2.71 if i==0 else 6.65,.19,2.26),EDGE)
	_flush(freight)
