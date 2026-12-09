extends RefCounted
## One service-road cross section, material and UV convention for the world.
const SHADER := preload("res://shaders/frontier_road.gdshader")
const SURFACES := preload("res://scripts/surface_catalog.gd")
const HALF_WIDTH := 5.15
const SHOULDER_START := 4.32
const DRAW_BIAS := .075
const EDGE_LIP_WIDTH := .22
const EDGE_LIP_HEIGHT := .065
const EDGE_LIP_INNER_LIFT := .008
const PAINT_PERIOD := 10.0 # Existing junction chainage cadence; now shared by mineral guides.
const MERIDIAN_FINISH_LENGTH := 28.8
const NEUTRAL_BASE := Color("#424646")

# Map stroke shares the road's actual cross section and neutral deck tint.
# Whole-Basin scale cannot resolve a ten-metre road, so retain a readable
# minimum; on local maps the gray deck expands inside the mineral shoulders.
const MAP_SHOULDER := Color("#b7ab95")
const MAP_DECK := Color("#515559")

static func map_stroke(pixels_per_metre: float, ui_scale: float = 1.0) -> Vector2:
	var minimum := 2.25*ui_scale
	var maximum := 5.6*ui_scale
	var shoulder := clampf(2.0*HALF_WIDTH*pixels_per_metre,minimum,maximum)
	var deck := minf(shoulder*SHOULDER_START/HALF_WIDTH,shoulder-.92*ui_scale)
	return Vector2(shoulder,deck)

static var _material: ShaderMaterial

static func material() -> ShaderMaterial:
	if not is_instance_valid(_material):
		_material = ShaderMaterial.new()
		_material.shader = SHADER
		SURFACES.finish(_material,&"orchid_vein_slate",.45,.34)
		_material.set_shader_parameter(&"surface_shoulder_material_id",SURFACES.id(&"shale_gravel"))
		_material.set_shader_parameter(&"shoulder_start",SHOULDER_START)
		_material.set_shader_parameter(&"road_half_width",HALF_WIDTH)
		_material.set_shader_parameter(&"beacon_period",PAINT_PERIOD)
		_material.set_shader_parameter(&"pavement_character",1.0)
		_material.set_shader_parameter(&"promenade_aggregate",1.0)
		# The cyan directional glyphs are retired; minerals, shoulders and city thresholds remain.
		_material.set_shader_parameter(&"guide_strength",0.0)
		_material.set_shader_parameter(&"shoulder_detail",.65)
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

static func _piece(strip: Dictionary,points: PackedVector2Array,junction: bool=false) -> Dictionary:
	var lower := points[0]
	var upper := lower
	for point: Vector2 in points:
		lower = lower.min(point)
		upper = upper.max(point)
	var result: Dictionary = {"line":strip.line,"outline":points,"lower":lower,"upper":upper,
		"half_width":strip.half_width,"markings":strip.get("markings",true),"junction":junction or strip.get("junction",false)}
	if strip.has("terminal_y"):
		result["terminal_y"] = strip["terminal_y"]
	return result

static func rounded_terminal(strip: Dictionary) -> Dictionary:
	var line: Array = strip.line
	var a: Vector2 = line[0]
	var b: Vector2 = line[1]
	var distance := a.distance_to(b)
	if distance<.10:
		return strip
	var cross_a: Vector2 = line[2]
	var cross_b: Vector2 = line[3]
	var width: float = strip.half_width
	var base: PackedVector2Array = strip.outline
	var cap_start := 1.0-minf(2.4/distance,.45)
	var outline := PackedVector2Array([base[0]])
	for i in range(8):
		var theta := PI*.5*float(i)/8.0
		var t := lerpf(cap_start,1.0,sin(theta))
		outline.append(a.lerp(b,t)-cross_a.lerp(cross_b,t)*(width*cos(theta)))
	outline.append(b)
	for i in range(7,-1,-1):
		var theta := PI*.5*float(i)/8.0
		var t := lerpf(cap_start,1.0,sin(theta))
		outline.append(a.lerp(b,t)+cross_a.lerp(cross_b,t)*(width*cos(theta)))
	outline.append(base[3])
	var result := _piece(strip,outline)
	result["terminal_y"] = b.y
	return result

# Each live terrain triangle has a single finished pathway layer. Stable road-index
# order owns overlaps; neutral pavement in genuinely shared areas suppresses
# the old zebra flicker and markings cutting through another lane.
static func disjoint_pavement(strips: Array[Dictionary]) -> Array[Dictionary]:
	var result: Array[Dictionary] = []
	for i in strips.size():
		var strip: Dictionary = strips[i]
		var pieces: Array[Dictionary] = [strip]
		for j in strips.size():
			if j==i or pieces.is_empty():
				continue
			var other: Dictionary = strips[j]
			if not overlaps(strip,other.lower,other.upper):
				continue
			var shared := j>i and not _same_lane(strip,other)
			if j>i and not shared:
				continue
			var next: Array[Dictionary] = []
			for piece: Dictionary in pieces:
				if (shared and piece.get("junction",false)) or not overlaps(piece,other.lower,other.upper):
					next.append(piece)
					continue
				var split := _partition(piece.outline,other.outline)
				var meeting: PackedVector2Array = split[1]
				if _area_twice(meeting)<.0003:
					next.append(piece)
					continue
				for outside: PackedVector2Array in split[0]:
					next.append(_piece(piece,outside))
				if shared:
					next.append(_piece(piece,meeting,true))
			pieces = next
		result.append_array(pieces)
	return result

static func _same_lane(a: Dictionary,b: Dictionary) -> bool:
	var anchor: Vector2 = a.line[0]
	var heading := anchor.direction_to(a.line[1])
	var other_a: Vector2 = b.line[0]
	var other_b: Vector2 = b.line[1]
	return absf((other_a-anchor).cross(heading))<.12 and absf((other_b-anchor).cross(heading))<.12

static func _partition(subject: PackedVector2Array,mask: PackedVector2Array) -> Array:
	var outside: Array[PackedVector2Array] = []
	var remainder := subject
	var winding := -1.0 if (mask[1]-mask[0]).cross(mask[2]-mask[0])>0.0 else 1.0
	for i in mask.size():
		var start := mask[i]
		var edge := (mask[(i+1)%mask.size()]-start)*winding
		var piece := _half_plane(remainder,start,-edge)
		if _area_twice(piece)>.0003:
			outside.append(piece)
		remainder = _half_plane(remainder,start,edge)
		if remainder.size()<3:
			break
	return [outside,remainder]

static func _half_plane(points: PackedVector2Array,start: Vector2,edge: Vector2) -> PackedVector2Array:
	var clipped := PackedVector2Array()
	for i in points.size():
		var p := points[i]
		var q := points[(i+1)%points.size()]
		var a := edge.cross(p-start)
		var b := edge.cross(q-start)
		if a<=0.0:
			clipped.append(p)
		if (a<0.0 and b>0.0) or (a>0.0 and b<0.0):
			clipped.append(p.lerp(q,a/(a-b)))
	return clipped

static func _area_twice(points: PackedVector2Array) -> float:
	var area := 0.0
	for i in range(1,points.size()-1):
		area += (points[i]-points[0]).cross(points[i+1]-points[0])
	return absf(area)

# This fixed diagonal belongs to the authored strip, not the streamed
# terrain triangles. An affine UV on either half survives both LOD meshes.
static func _uv_corners(line: Array, width: float) -> PackedVector2Array:
	var a: Vector2 = line[0]
	var b: Vector2 = line[1]
	var start: Vector2 = line[2] * width
	var finish: Vector2 = line[3] * width
	return PackedVector2Array([a-start,b-finish,b+finish,a+start])

static func _uv_in_half(line: Array,points: PackedVector2Array,p: Vector2,width: float,near_side: bool) -> Vector2:
	var diagonal := points[2]-points[0]
	var edge := points[1 if near_side else 3]-points[0]
	var relative := p-points[0]
	var area := diagonal.cross(edge)
	var stride := Vector2(line[0]).distance_to(line[1])*(float(line[6]) if line.size()>6 else 1.0)
	if absf(area)<.0001:
		return Vector2(0.0,float(line[4]))
	var edge_u := diagonal.cross(relative)/area
	var diagonal_u := relative.cross(edge)/area
	var travel := diagonal_u+edge_u if near_side else diagonal_u
	var lane := diagonal_u if near_side else diagonal_u+edge_u
	return Vector2(width*(lane*2.0-1.0),float(line[4])+stride*travel)

static func uv_at(line: Array,p: Vector2,width: float=HALF_WIDTH) -> Vector2:
	var points := _uv_corners(line,width)
	var diagonal := points[2]-points[0]
	var near_side := diagonal.cross(p-points[0])*diagonal.cross(points[1]-points[0])>=0.0
	return _uv_in_half(line,points,p,width,near_side)

# Each land route carries one advertised road grade. Near and horizon
# meshes tessellate the surface differently but share this shading frame.
# Zero is reserved for surfaces with no authored grade (e.g. separate rims).
static func grade_shading_uv(line: Array) -> Vector2:
	if line.size()<9:
		return Vector2.ZERO
	var span:Vector2 = line[1]-line[0]
	var length := span.length()
	if length<.01:
		return Vector2.ZERO
	var rise := clampf((float(line[8])-float(line[7]))/length,-.45,.45)
	var direction := span/length
	var normal := Vector3(-rise*direction.x,1.0,rise*direction.y).normalized()
	return Vector2(normal.x,normal.z)*.5+Vector2(.5,.5)

static func overlaps(strip: Dictionary, lo: Vector2, hi: Vector2) -> bool:
	var lower: Vector2 = strip.lower
	var upper: Vector2 = strip.upper
	return lower.x<=hi.x and upper.x>=lo.x and lower.y<=hi.y and upper.y>=lo.y

static func emit_triangle(surface: SurfaceTool,strip: Dictionary,triangle: PackedVector2Array,
		heights: Vector3,origin: Vector2,lift: float=DRAW_BIAS,markings: bool=true,lip: bool=false) -> int:
	var points: PackedVector2Array = strip.outline
	var junction: bool = strip.get("junction",false)
	var center_only: bool = strip.get("junction_center",false)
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
	var grade_uv := grade_shading_uv(strip.line)
	var width: float = strip.half_width
	var corners := _uv_corners(strip.line,width)
	var cut := corners[2]-corners[0]
	# Parallel cross sections are already affine across the whole quad.
	# Only split curved or tapered strips that can have a real UV kink.
	var needs_split := (Vector2(strip.line[2])-Vector2(strip.line[3])).length_squared()>.0000001
	var halves: Array[PackedVector2Array] = [points]
	if needs_split:
		var near_cut := cut if cut.cross(corners[1]-corners[0])<0.0 else -cut
		halves = [_half_plane(points,corners[0],near_cut),_half_plane(points,corners[0],-near_cut)]
		if halves[0].size()<3 and halves[1].size()<3:
			return 0
	for half: int in halves.size():
		var part := halves[half]
		for i in range(1,part.size()-1):
			var a := part[0]
			var b := part[i]
			var c := part[i+1]
			var turn := (b-a).cross(c-a)
			if absf(turn)<.00005:
				continue
			for p: Vector2 in [a,b,c] if turn<0.0 else [a,c,b]:
				var relative := p-head
				var u := relative.cross(ca)/cross
				var v := ba.cross(relative)/cross
				var h := heights.x+(heights.y-heights.x)*u+(heights.z-heights.x)*v
				var finish := _meridian_finish(strip,p)
				_vertex(surface,p,_finished_road_y(strip,p,h+lift,lift),origin,
					_uv_in_half(strip.line,corners,p,width,half==0),
					markings and (not junction or center_only),junction,finish,grade_uv)
				count += 1
	if lip and not junction and count>0 and not strip.has("terminal_y"):
		# Only vertices on the authored longitudinal boundaries qualify.
		# Terrain diagonals, tile boundaries, and segment caps are not rims.
		var outline: PackedVector2Array = strip.outline
		var line: Array = strip.line
		for side: int in [-1,1]:
			var start := outline[0 if side<0 else 3]
			var edge := outline[1 if side<0 else 2]-start
			var length := edge.length()
			if length<.05:
				continue
			for i in points.size():
				var p := points[i]
				var q := points[(i+1)%points.size()]
				if p.distance_squared_to(q)<.001 or absf(edge.cross(p-start))>.012*length or absf(edge.cross(q-start))>.012*length:
					continue
				var tp := clampf((p-start).dot(edge)/(length*length),0.0,1.0)
				var tq := clampf((q-start).dot(edge)/(length*length),0.0,1.0)
				var start_cross: Vector2 = line[2]
				var end_cross: Vector2 = line[3]
				var pin := p-start_cross.lerp(end_cross,tp)*(side*EDGE_LIP_WIDTH)
				var qin := q-start_cross.lerp(end_cross,tq)*(side*EDGE_LIP_WIDTH)
				var hp := _road_plane_y(p-head,ba,ca,cross,heights)+lift
				var hq := _road_plane_y(q-head,ba,ca,cross,heights)+lift
				count += _edge_lip(surface,line,p,q,pin,qin,
					_finished_road_y(strip,p,hp),_finished_road_y(strip,q,hq),origin,
					1.0,1.0,_meridian_finish(strip,p),_meridian_finish(strip,q))
	return count

static func _meridian_finish(strip: Dictionary,point: Vector2) -> float:
	if not strip.has("meridian_join"):
		return 0.0
	var start: Vector2 = strip.meridian_join
	return 1.0-smoothstep(0.0,MERIDIAN_FINISH_LENGTH,point.y-start.x)

static func _finished_road_y(strip: Dictionary,point: Vector2,road_y: float,lift: float=DRAW_BIAS) -> float:
	if strip.has("terminal_y"):
		var finish: float = strip.terminal_y
		return road_y-maxf(0.0,lift-.025)*smoothstep(finish-9.0,finish-.50,point.y)
	if not strip.has("meridian_join"):
		return road_y
	var start: Vector2 = strip.meridian_join
	return lerpf(start.y,road_y,smoothstep(0.0,7.0,point.y-start.x))

static func _road_plane_y(at: Vector2,ba: Vector2,ca: Vector2,cross: float,heights: Vector3) -> float:
	return heights.x+(heights.y-heights.x)*at.cross(ca)/cross+(heights.z-heights.x)*ba.cross(at)/cross

static func _edge_lip(surface: SurfaceTool,line: Array,p: Vector2,q: Vector2,pin: Vector2,qin: Vector2,
		hp: float,hq: float,origin: Vector2,start_gain: float=1.0,end_gain: float=1.0,
		start_finish: float=0.0,end_finish: float=0.0) -> int:
	# The cap stays inside the original road footprint. Keeping the inset
	# at its edge station's elevation joins cleanly across terrain tiles:
	# both sides compute the same endpoint, even on a different triangle.
	var join := PackedVector2Array([p,q,p.lerp(pin,.35),q.lerp(qin,.35),pin,qin])
	var height := PackedFloat32Array([
		hp+.006*start_gain,hq+.006*end_gain,
		hp+EDGE_LIP_HEIGHT*start_gain,hq+EDGE_LIP_HEIGHT*end_gain,
		hp+EDGE_LIP_INNER_LIFT*start_gain,hq+EDGE_LIP_INNER_LIFT*end_gain,
		hp-.012*start_gain,hq-.012*end_gain])
	var inward_is_right := (q-p).cross(pin-p)<0.0
	var winding := [0,1,2,2,1,3,2,3,4,4,3,5,6,7,0,0,7,1] if inward_is_right 		else [0,2,1,2,3,1,2,4,3,4,5,3,6,0,7,0,1,7]
	for i: int in winding:
		var point := join[i if i<6 else i-6]
		_vertex(surface,point,height[i],origin,uv_at(line,point),false,false,start_finish if i%2==0 else end_finish)
	return winding.size()

# The central promenade is a level slab rather than terrain-clipped road.
# Use the identical shoulder profile, with shallow fades at the ramp and
# network joins. No additional physical edge or roadway height is introduced.
static func append_apron_edges(surface: SurfaceTool,low: Vector3,high: Vector3) -> void:
	var length := high.z-low.z
	if length<=.01:
		return
	var taper := minf(.75,length*.25)
	var stations := PackedFloat32Array([0.0,taper,length-taper,length])
	var gains := PackedFloat32Array([.05,1.0,1.0,.05])
	var center_x := (low.x+high.x)*.5
	var a := Vector2(center_x,-low.z)
	var b := Vector2(center_x,-high.z)
	var line := [a,b,Vector2.RIGHT,Vector2.RIGHT,low.z]
	for side: float in [-1.0,1.0]:
		var x := low.x if side<0.0 else high.x
		var inset := Vector2(side*EDGE_LIP_WIDTH,0)
		for i in range(3):
			var p := Vector2(x,-low.z-stations[i])
			var q := Vector2(x,-low.z-stations[i+1])
			_edge_lip(surface,line,p,q,p-inset,q-inset,low.y,high.y,Vector2.ZERO,gains[i],gains[i+1],1.0,1.0)

static func flat_segment(surface: SurfaceTool,line: Array,origin: Vector2,ha: float,hb: float,
		shoulder_relief: bool=false,start_gain: float=1.0,end_gain: float=1.0) -> void:
	var ground := footprint(line)
	var points: PackedVector2Array = ground.outline
	if (points[1]-points[0]).cross(points[2]-points[0])<0.0:
		for index: int in [0,1,2,0,2,3]:
			_vertex(surface,points[index],ha+DRAW_BIAS if index in [0,3] else hb+DRAW_BIAS,origin,uv_at(line,points[index]),true)
	else:
		for index: int in [0,2,1,0,3,2]:
			_vertex(surface,points[index],ha+DRAW_BIAS if index in [0,3] else hb+DRAW_BIAS,origin,uv_at(line,points[index]),true)

	if shoulder_relief:
		var a: Vector2 = line[0]
		var b: Vector2 = line[1]
		var across_a: Vector2 = line[2]
		var across_b: Vector2 = line[3]
		for side: float in [-1.0,1.0]:
			var p := a+across_a*HALF_WIDTH*side
			var q := b+across_b*HALF_WIDTH*side
			_edge_lip(surface,line,p,q,p-across_a*EDGE_LIP_WIDTH*side,q-across_b*EDGE_LIP_WIDTH*side,
				ha+DRAW_BIAS,hb+DRAW_BIAS,origin,start_gain,end_gain)

static func mesh_instance(surface: SurfaceTool,instance_name: String) -> MeshInstance3D:
	surface.generate_normals()
	var deck := MeshInstance3D.new()
	deck.name = instance_name
	deck.mesh = surface.commit()
	deck.material_override = material()
	deck.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	return deck

static func _vertex(surface: SurfaceTool,p: Vector2,y: float,origin: Vector2,uv: Vector2,markings: bool,
		junction: bool=false,meridian_finish: float=0.0,grade_uv := Vector2.ZERO) -> void:
	var at := p-origin
	surface.set_uv(uv)
	surface.set_uv2(grade_uv)
	surface.set_color(Color(float(markings),float(junction),0.0,1.0-meridian_finish))
	surface.add_vertex(Vector3(at.x,y,-at.y))
