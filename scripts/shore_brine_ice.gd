extends RefCounted
## Small decorative outcrop on the dry bank of the northern Basin lake.
## One transparent draw; the land surface and collision are unmodified.
const ICE_SHADER := preload("res://shaders/shore_brine_ice.gdshader")
const Fractures := preload("res://art/shore_brine_ice_fractures.png")
const ANCHOR := Vector2(1187.8,364.2)
const FACETS := 10
const SHARDS := [
	Vector4(0.0,0.0,0.85,1.12), Vector4(-1.34,-0.10,0.46,0.49),
	Vector4(-0.79,0.43,0.33,0.61), Vector4(0.74,-1.03,0.48,0.34),
	Vector4(1.52,-0.62,0.23,0.16), Vector4(-1.99,-0.22,0.19,0.18),
]

static func build(holder: Node3D, origin: Vector2, ground: Callable) -> void:
	var draw := SurfaceTool.new()
	draw.begin(Mesh.PRIMITIVE_TRIANGLES)
	draw.set_smooth_group(-1)
	for i in SHARDS.size():
		var spec: Vector4 = SHARDS[i]
		_shard(draw,ANCHOR+Vector2(spec.x,spec.y),origin,spec.z,spec.w,i,ground)
	draw.generate_normals()
	var ice := MeshInstance3D.new()
	ice.name = "IntegratedBrineIce"
	ice.mesh = draw.commit()
	ice.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	var material := ShaderMaterial.new()
	material.shader = ICE_SHADER
	material.set_shader_parameter(&"fractures",Fractures)
	# Water at priority -2 remains visible behind the outcrop.
	material.render_priority = -1
	ice.material_override = material
	holder.add_child(ice)

static func _shard(draw: SurfaceTool, center: Vector2, origin: Vector2,
		radius: float, height: float, seed: int, ground: Callable) -> void:
	var positions: Array[PackedVector3Array] = []
	var colors: Array[Color] = [Color(0,0,0),Color(0.075,0.95,0),Color(0.34,1,0),Color(0.77,1,0)]
	var foot: float = ground.call(center)
	var push := Vector2(0.14,-0.10)*radius
	for band in range(4):
		var ring := PackedVector3Array()
		for j in FACETS:
			var phi := TAU*float(j)/FACETS
			var section := Vector2.from_angle(phi+seed*0.74)
			var chipped := 1.0+sin(float(j)*4.49+seed*2.17)*0.12+cos(float(j)*2.07-seed)*0.08
			var reach := radius*float([1.24,0.99,0.88,0.54][band])*chipped
			var point := center + section*Vector2(1.0,0.72)*reach + push*float(band)/3.0
			var floor: float = ground.call(point)
			var rise := float([-0.115,0.026,0.23,0.78][band])
			var y := floor + rise
			if band>=2:
				y = maxf(floor+0.025,lerpf(floor,foot,0.62)+rise*height + sin(phi*2.0+seed)*0.052*height)
			ring.append(Vector3(point.x-origin.x,y,origin.y-point.y))
		positions.append(ring)
	var top_point := center + push*1.6
	var top := Vector3(top_point.x-origin.x, foot+height, origin.y-top_point.y)
	for j in FACETS:
		var k := (j+1)%FACETS
		var u := float(j)/FACETS + float(seed)*0.17
		var v := float(j+1)/FACETS + float(seed)*0.17
		for b in range(3):
			# Ground is sampled through the rendered terrain lattice.
			_vertex(draw,positions[b][j],colors[b],u)
			_vertex(draw,positions[b+1][j],colors[b+1],u)
			_vertex(draw,positions[b][k],colors[b],v)
			_vertex(draw,positions[b][k],colors[b],v)
			_vertex(draw,positions[b+1][j],colors[b+1],u)
			_vertex(draw,positions[b+1][k],colors[b+1],v)
		_vertex(draw,positions[3][j],colors[3],u)
		_vertex(draw,top,Color(1,1,0),(u+v)*0.5)
		_vertex(draw,positions[3][k],colors[3],v)

static func _vertex(draw: SurfaceTool, at: Vector3, ink: Color, u: float) -> void:
	draw.set_color(ink)
	draw.set_uv(Vector2(u,ink.r))
	draw.add_vertex(at)
