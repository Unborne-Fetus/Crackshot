extends RefCounted
## One service-road cross section, material and UV convention for the world.
const SHADER := preload("res://shaders/frontier_road.gdshader")
const HALF_WIDTH := 5.15
const SHOULDER_START := 4.32
const DRAW_BIAS := .075
const PAINT_PERIOD := 10.0
const NEUTRAL_BASE := Color("#424646")

static var _material: ShaderMaterial

static func material() -> ShaderMaterial:
	if not is_instance_valid(_material):
		_material = ShaderMaterial.new()
		_material.shader = SHADER
		_material.set_shader_parameter(&"shoulder_start",SHOULDER_START)
		_material.set_shader_parameter(&"road_half_width",HALF_WIDTH)
		_material.set_shader_parameter(&"paint_period",PAINT_PERIOD)
	return _material

static func miter(a: Vector2,b: Vector2) -> Vector2:
	var common := (a+b).normalized()
	return common/maxf(common.dot(a),.67) if not common.is_zero_approx() else a

static func fort_arterials(center: Vector2,side: float) -> Array[Array]:
	var result: Array[Array] = []
	for span: Array in [
		[center+Vector2.UP*side*.5,center+Vector2.UP*HALF_WIDTH,Vector2.LEFT,true],
		[center+Vector2.UP*HALF_WIDTH,center+Vector2.DOWN*HALF_WIDTH,Vector2.LEFT,false],
		[center+Vector2.DOWN*HALF_WIDTH,center+Vector2.DOWN*side*.5,Vector2.LEFT,true],
		[center+Vector2.LEFT*side*.5,center+Vector2.LEFT*HALF_WIDTH,Vector2.UP,true],
		[center+Vector2.RIGHT*HALF_WIDTH,center+Vector2.RIGHT*side*.5,Vector2.UP,true],
	]:
		var a: Vector2 = span[0]
		var b: Vector2 = span[1]
		result.append([a,b,span[2],span[2],a.dot((b-a).normalized()),span[3]])
	return result

static func footprint(line: Array, half_width: float=HALF_WIDTH) -> Dictionary:
	var a: Vector2 = line[0]
	var b: Vector2 = line[1]
	var start_cross: Vector2 = line[2]
	var end_cross: Vector2 = line[3]
	var points := PackedVector2Array([a-start_cross*half_width,b-end_cross*half_width,
		b+end_cross*half_width,a+start_cross*half_width])
	var lower := points[0]
	var upper := lower
	for point: Vector2 in points:
		lower = lower.min(point)
		upper = upper.max(point)
	return {"line":line,"outline":points,"lower":lower,"upper":upper,"half_width":half_width}

static func uv_at(line: Array,p: Vector2) -> Vector2:
	var a: Vector2 = line[0]
	var b: Vector2 = line[1]
	var start_cross: Vector2 = line[2]
	var end_cross: Vector2 = line[3]
	# Distances from the two actually-mitered cross sections agree at the
	# join even when the strip turns: both neighbour strips use identical UVs.
	var start_d := absf((p-a).cross(start_cross.normalized()))
	var end_d := absf((p-b).cross(end_cross.normalized()))
	var t := start_d/maxf(start_d+end_d,.0001)
	var cross := start_cross.lerp(end_cross,t)
	var lateral := (p-a.lerp(b,t)).dot(cross)/maxf(cross.length_squared(),.001)
	var direction := float(line[6]) if line.size()>6 else 1.0
	return Vector2(lateral,float(line[4])+a.distance_to(b)*t*direction)

static func overlaps(strip: Dictionary, lo: Vector2, hi: Vector2) -> bool:
	var lower: Vector2 = strip.lower
	var upper: Vector2 = strip.upper
	return lower.x<=hi.x and upper.x>=lo.x and lower.y<=hi.y and upper.y>=lo.y

static func emit_triangle(surface: SurfaceTool,strip: Dictionary,triangle: PackedVector2Array,
		heights: Vector3,origin: Vector2,lift: float=DRAW_BIAS,markings: bool=true) -> int:
	var points: PackedVector2Array = strip.outline
	for i in 3:
		var a := triangle[i]
		var edge := triangle[(i+1)%3]-a
		var clipped := PackedVector2Array()
		for j in points.size():
			var p := points[j]
			var q := points[(j+1)%points.size()]
			var first := edge.cross(p-a)
			var second := edge.cross(q-a)
			if first<=0.00001:
				clipped.append(p)
			if (first<0.0)!=(second<0.0):
				clipped.append(p.lerp(q,first/(first-second)))
		points = clipped
		if points.size()<3:
			return 0
	var head := triangle[0]
	var ba := triangle[1]-head
	var ca := triangle[2]-head
	var cross := ba.cross(ca)
	if absf(cross)<.00005:
		return 0
	var count := 0
	for i in range(1,points.size()-1):
		var a := points[0]
		var b := points[i]
		var c := points[i+1]
		var turn := (b-a).cross(c-a)
		if absf(turn)<.00005:
			continue
		for p: Vector2 in [a,b,c] if turn<0.0 else [a,c,b]:
			var relative := p-head
			var u := relative.cross(ca)/cross
			var v := ba.cross(relative)/cross
			var h := heights.x+(heights.y-heights.x)*u+(heights.z-heights.x)*v
			_vertex(surface,p,h+lift,origin,uv_at(strip.line,p),markings)
			count += 1
	return count

static func flat_segment(surface: SurfaceTool,line: Array,origin: Vector2,ha: float,hb: float) -> void:
	var ground := footprint(line)
	var points: PackedVector2Array = ground.outline
	if (points[1]-points[0]).cross(points[2]-points[0])<0.0:
		for index: int in [0,1,2,0,2,3]:
			_vertex(surface,points[index],ha+DRAW_BIAS if index in [0,3] else hb+DRAW_BIAS,origin,uv_at(line,points[index]),true)
	else:
		for index: int in [0,2,1,0,3,2]:
			_vertex(surface,points[index],ha+DRAW_BIAS if index in [0,3] else hb+DRAW_BIAS,origin,uv_at(line,points[index]),true)

static func mesh_instance(surface: SurfaceTool,instance_name: String) -> MeshInstance3D:
	surface.generate_normals()
	var deck := MeshInstance3D.new()
	deck.name = instance_name
	deck.mesh = surface.commit()
	deck.material_override = material()
	deck.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	return deck

static func _vertex(surface: SurfaceTool,p: Vector2,y: float,origin: Vector2,uv: Vector2,markings: bool) -> void:
	var at := p-origin
	surface.set_uv(uv)
	surface.set_color(Color(1.0,0.0,0.0) if markings else Color.BLACK)
	surface.add_vertex(Vector3(at.x,y,-at.y))
