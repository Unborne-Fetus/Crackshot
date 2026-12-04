extends RefCounted
## Cut-and-cover galleries follow the road grade beneath the original skyline.
## The deck, portal, and canopy visuals use the same transforms as collision.
const Land = preload("res://scripts/frontier_landscape.gd")
const CUT_HALF := 13.0
const CUT_EDGE := 26.0
const ROOF_HEIGHT := 6.75
const WIDTH := 12.9
const APRON := 26.0
const STEP := 15.0
const ROCK := Color("#605969")
const ROAD := Color("#44434a")
const STEEL := Color("#515859")
const CONDUIT := Color("#26343a")
const REFLECTOR := Color("#ffd49e")
const MINERAL := Color("#686e63")
const OXIDE := Color("#835246")
const SIGNAL := Color("#73ddd0")
const LANE := Color("#f0b16b")

static func make(a: Vector2, b: Vector2, ha: float, hb: float, raw: Callable) -> Dictionary:
	var length := a.distance_to(b)
	var dir := (b-a)/length
	var roof_first := 16.0
	var roof_last := length-16.0
	for i in range(1, floori(length/STEP)):
		var t := float(i)*STEP
		if float(raw.call(a+dir*t)) > lerpf(ha,hb,t/length)+ROOF_HEIGHT+3.0:
			roof_first = t-STEP*0.45
			break
	for i in range(floori(length/STEP)-1,0,-1):
		var t := float(i)*STEP
		if float(raw.call(a+dir*t)) > lerpf(ha,hb,t/length)+ROOF_HEIGHT+3.0:
			roof_last = t+STEP*0.45
			break
	if roof_last-roof_first<32.0:
		return {}
	return {"a":a,"b":b,"dir":dir,"cross":dir.orthogonal(),"length":length,
		"ha":ha,"hb":hb,"roof_first":roof_first,"roof_last":roof_last}

static func coordinates(data: Dictionary,p: Vector2) -> Vector2:
	var delta: Vector2 = p-data.a
	return Vector2(delta.dot(data.dir),delta.dot(data.cross))

static func deck(data: Dictionary,distance: float) -> float:
	return lerpf(data.ha,data.hb,clampf(distance/float(data.length),0.0,1.0))

static func cut(data: Dictionary,p: Vector2,original: float) -> float:
	var pair := coordinates(data,p)
	var width := absf(pair.y)
	if width>CUT_EDGE or pair.x<-APRON or pair.x>float(data.length)+APRON:
		return original
	var strength := 1.0-smoothstep(CUT_HALF,CUT_EDGE,width)
	strength *= smoothstep(-APRON,-7.0,pair.x)
	strength *= 1.0-smoothstep(float(data.length)+7.0,float(data.length)+APRON,pair.x)
	return lerpf(original,deck(data,pair.x)-0.32,strength)

static func append_segment(land: RefCounted, rock: SurfaceTool, origin: Vector2, data: Dictionary, lo: float, hi: float, raw: Callable, ordinal: int, ground: Callable=Callable()) -> void:
	var a: Vector2 = data.a + data.dir*lo
	var b: Vector2 = data.a + data.dir*hi
	var from := Vector3(a.x-origin.x,deck(data,lo),origin.y-a.y)
	var to := Vector3(b.x-origin.x,deck(data,hi),origin.y-b.y)
	var axis := (to-from).normalized()
	var right := Vector3.UP.cross(axis).normalized()
	var up := axis.cross(right)
	var frame := Basis(right,up,axis)
	var middle := (from+to)*0.5
	var length := from.distance_to(to)+0.14
	land.put(middle-up*0.23,Vector3(WIDTH,0.46,length),frame,ROAD,true,false)
	for side: float in [-1.0,1.0]:
		land.put(middle+right*side*6.26+up*0.16,Vector3(0.30,0.33,length),frame,STEEL,true,false)
		land.put(middle+right*side*5.15+up*0.012,Vector3(0.11,0.021,length),frame,LANE,false,false)
	land.put(middle+up*0.017,Vector3(0.14,0.018,length*0.48),frame,LANE,false,false)
	if lo<float(data.roof_first)-0.01 or hi>float(data.roof_last)+0.01:
		return
	for side: float in [-1.0,1.0]:
		land.put(middle+right*side*6.60+up*(ROOF_HEIGHT*0.5),Vector3(0.83,ROOF_HEIGHT,length),frame,STEEL,true,false)
		land.put(middle+right*side*6.16+up*.42,Vector3(.11,.72,length),frame,CONDUIT,false,false)
		land.put(middle+right*side*6.12+up*.84,Vector3(.12,.10,length),frame,MINERAL,false,false)
		land.put(middle+right*side*6.09+up*4.81,Vector3(.15,.16,length),frame,CONDUIT,false,false)
		land.put(middle+right*side*6.19+up*5.06,Vector3(.12,.14,length),frame,OXIDE,false,false)
		land.put(middle+right*side*5.94+up*.64,Vector3(.11,.10,minf(length*.18,.85)),frame,REFLECTOR,false,true)
	land.put(middle+up*(ROOF_HEIGHT+0.26),Vector3(14.0,0.52,length),frame,STEEL,true,false)
	if ordinal%2==0 or absf(lo-float(data.roof_first))<0.05 or absf(hi-float(data.roof_last))<0.05:
		var rib := from if absf(lo-float(data.roof_first))<0.05 else (to if absf(hi-float(data.roof_last))<0.05 else middle)
		land.put(rib+up*(ROOF_HEIGHT-0.19),Vector3(14.2,0.46,1.15),frame,OXIDE,true,false)
		for side: float in [-1.0,1.0]:
			land.put(rib+right*side*6.18+up*3.25,Vector3(0.25,6.50,0.58),frame,OXIDE,true,false)
			land.put(rib+right*side*3.61+up*(ROOF_HEIGHT-0.43),Vector3(2.57,0.12,0.43),frame,CONDUIT,false,false)
			land.put(rib+right*side*3.61+up*(ROOF_HEIGHT-0.505),Vector3(2.22,0.034,0.21),frame,SIGNAL,false,true)
			var brace := frame*Basis(Vector3(0,0,1),side*0.649)
			land.put(rib+right*side*5.72+up*(ROOF_HEIGHT-0.68),Vector3(.32,1.52,.92),brace,MINERAL,false,false)
			if ordinal%4==0:
				# Brass service point: tight to the liner, outside the traffic lane.
				land.put(rib+right*side*5.97+up*1.28+axis*1.65,Vector3(.34,1.40,1.25),frame,OXIDE,false,false)
				land.put(rib+right*side*5.79+up*1.68+axis*1.65,Vector3(.07,.16,.76),frame,REFLECTOR,false,true)
	# Put back the mountain, but weld the outside edges to the live
	# terrain. The denser strip cannot span an entire slope as one giant
	# triangle, and the end retaining faces land above the real liner.
	_append_mountain_cap(rock,origin,data,lo,hi,raw,ground)

static func cap_height(data: Dictionary, distance: float, lateral: float, raw: Callable, ground: Callable) -> float:
	var p: Vector2 = data.a+data.dir*distance+data.cross*lateral
	var restored: float = float(raw.call(p))
	var contour: float = float(ground.call(p)) if ground.is_valid() else restored
	var width := absf(lateral)
	var crown := deck(data,distance)+ROOF_HEIGHT+0.58
	var near_portal := 1.0-smoothstep(0.0,20.0,minf(distance-float(data.roof_first),float(data.roof_last)-distance))
	# Match an engineered portal crown near each mouth rather than ending
	# an arbitrarily high black cliff immediately above the door.
	var natural := lerpf(restored,minf(restored,crown+3.6),near_portal)
	var center := maxf(natural,crown)
	var weight := 1.0-smoothstep(7.8,CUT_EDGE,width)
	# Edge is sunk just below the actual top triangles. There is no visible
	# coplanar overlap and the terrain owns collision immediately outside.
	return lerpf(contour-0.34,center,weight)

static func _append_mountain_cap(surface: SurfaceTool,origin: Vector2,data: Dictionary,lo: float,hi: float,
		raw: Callable,ground: Callable) -> void:
	var offsets := [-CUT_EDGE,-22.0,-18.0,-13.0,-8.0,-4.0,0.0,4.0,8.0,13.0,18.0,22.0,CUT_EDGE]
	var steps := maxi(1,ceili((hi-lo)/4.0))
	var rows: Array[PackedVector3Array] = []
	for i in steps+1:
		var d := lerpf(lo,hi,float(i)/float(steps))
		var row := PackedVector3Array()
		for lateral: float in offsets:
			var p: Vector2 = data.a+data.dir*d+data.cross*lateral-origin
			row.append(Vector3(p.x,cap_height(data,d,lateral,raw,ground),-p.y))
		rows.append(row)
	for i in steps:
		for j in offsets.size()-1:
			_top_face(surface,rows[i][j],rows[i+1][j],rows[i][j+1])
			_top_face(surface,rows[i][j+1],rows[i+1][j],rows[i+1][j+1])
		# Short buried return along the rim covers the worst case where
		# our diagonal crosses two differently sloped terrain triangles.
		for rim in [0,offsets.size()-1]:
			var a: Vector3 = rows[i][rim]
			var b: Vector3 = rows[i+1][rim]
			var d := -1.0 if rim==0 else 1.0
			var outward := Vector3(data.cross.x,0,-data.cross.y)*d
			var lowest := minf(a.y,b.y)-0.7
			if ground.is_valid():
				var between := (a+b)*.5
				lowest = minf(lowest,float(ground.call(origin+Vector2(between.x,-between.z)))-.36)
			var lower_a := Vector3(a.x,lowest,a.z)
			var lower_b := Vector3(b.x,lowest,b.z)
			_facing(surface,a,b,lower_a,outward)
			_facing(surface,b,lower_b,lower_a,outward)
	for element in [[0,lo,data.roof_first,-1],[steps,hi,data.roof_last,1]]:
		var end: float = element[1]
		if absf(end-float(element[2]))>0.012:
			continue
		var lip: PackedVector3Array = rows[int(element[0])]
		var outward := Vector3(data.dir.x,0.0,-data.dir.y)*float(element[3])
		for j in offsets.size()-1:
			var a := lip[j]
			var b := lip[j+1]
			var bottom_a := a
			var bottom_b := b
			bottom_a.y = _return_height(data,end,float(offsets[j]),a.y,ground,origin,a)
			bottom_b.y = _return_height(data,end,float(offsets[j+1]),b.y,ground,origin,b)
			_facing(surface,a,b,bottom_a,outward)
			_facing(surface,b,bottom_b,bottom_a,outward)

static func _return_height(data: Dictionary,end: float,lateral: float,top_y: float,ground: Callable,origin: Vector2,local: Vector3) -> float:
	# Only the span above the driving lane closes at roof height. Shoulders
	# tie back to terrain, while the carriageway and its full clearance stay open.
	var from_ground := float(ground.call(origin+Vector2(local.x,-local.z))) if ground.is_valid() else deck(data,end)-0.32
	var shoulder := smoothstep(7.3,15.5,absf(lateral))
	var bottom := lerpf(deck(data,end)+ROOF_HEIGHT+0.40,from_ground-0.11,shoulder)
	return minf(bottom,top_y-.025)

static func _top_face(surface: SurfaceTool,a: Vector3,b: Vector3,c: Vector3) -> void:
	_facing(surface,a,b,c,Vector3.UP)

static func _facing(surface: SurfaceTool,a: Vector3,b: Vector3,c: Vector3,normal: Vector3) -> void:
	var cross := (b-a).cross(c-a)
	if cross.length_squared()<0.000001:
		return
	var vertices := PackedVector3Array([a,c,b] if cross.dot(normal)>0.0 else [a,b,c])
	for p in vertices:
		surface.set_color(ROCK.lerp(Color("#777582"),clampf(p.y/310.0,0.0,0.38)))
		surface.add_vertex(p)
