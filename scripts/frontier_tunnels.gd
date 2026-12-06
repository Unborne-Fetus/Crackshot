extends RefCounted
## Cut-and-cover galleries follow the road grade beneath the original skyline.
## The deck, portal, and canopy visuals use the same transforms as collision.
const Land = preload("res://scripts/frontier_landscape.gd")
const Roadway = preload("res://scripts/frontier_road.gd")
const DECK_EXTENSION := 19.0
const CUT_HALF := 17.0
const CUT_EDGE := 37.0
const ROOF_HEIGHT := 6.75
const WIDTH := 12.9
const APRON := 52.0
const STEP := 15.0
const ROCK := Color("#605969")
const STEEL := Color("#515859")
const CONDUIT := Color("#26343a")
const REFLECTOR := Color("#ffd49e")
const MINERAL := Color("#686e63")
const OXIDE := Color("#835246")
const SIGNAL := Color("#73ddd0")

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

static func cut_weight(data: Dictionary,pair: Vector2) -> float:
	var width := absf(pair.y)
	var total := float(data.length)
	if width>CUT_EDGE or pair.x<-APRON or pair.x>total+APRON:
		return 0.0
	# Cover the whole eight-meter lattice footprint, even diagonally.
	var strength := 1.0-smoothstep(CUT_HALF,CUT_EDGE,width)
	strength *= smoothstep(-APRON,-32.0,pair.x)
	return strength*(1.0-smoothstep(total+32.0,total+APRON,pair.x))

static func cut_sample(data: Dictionary,pair: Vector2,original: float,strength: float) -> float:
	var total := float(data.length)
	var first := float(data.roof_first)
	var last := float(data.roof_last)
	var under_slab := smoothstep(first-.15,first+8.0,pair.x)*(1.0-smoothstep(last-8.0,last+.15,pair.x))
	# Near a convex change from level to graded deck, a heightfield triangle
	# can straddle both grades and rise through the asphalt. The independently
	# solid deck owns the driving surface at those two grade breaks; the
	# transition back to flush ground keeps the outer road weld unchanged.
	var slope := (float(data.hb)-float(data.ha))/total
	var start_relief := maxf(0.0,slope)*4.25*(1.0-smoothstep(4.5,11.0,absf(pair.x)))
	var end_relief := maxf(0.0,-slope)*4.25*(1.0-smoothstep(4.5,11.0,absf(pair.x-total)))
	return lerpf(original,deck(data,pair.x)-.30*under_slab-maxf(start_relief,end_relief),strength)

static func cut(data: Dictionary,p: Vector2,original: float) -> float:
	var pair := coordinates(data,p)
	var strength := cut_weight(data,pair)
	return cut_sample(data,pair,original,strength) if strength>0.0 else original

static func _edge_gain(data: Dictionary,distance: float) -> float:
	var remaining := float(data.length)+DECK_EXTENSION-distance
	return lerpf(.05,1.0,smoothstep(0.0,DECK_EXTENSION,minf(distance+DECK_EXTENSION,remaining)))

static func append_segment(land: RefCounted, rock: SurfaceTool, origin: Vector2, data: Dictionary, lo: float, hi: float, raw: Callable, ordinal: int, ground: Callable=Callable(), roadway: SurfaceTool=null, tint: Callable=Callable()) -> void:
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
	# The exposed approach has only the canonical asphalt on dirt, not a
	# second visible deck/curb or an invisible barrier in its shoulder.
	# Retain full structural support and utility gutters within the liner.
	var covered := lo>=float(data.roof_first)-.01 and hi<=float(data.roof_last)+.01
	var solid_width := WIDTH if covered else Roadway.HALF_WIDTH*2.0
	land.solids.append([frame,middle-up*0.23,Vector3(solid_width,0.46,length)])
	if is_instance_valid(roadway):
		var cross: Vector2 = data.cross
		var direction := float(data.get("road_sign",1.0))
		var station := float(data.get("road_station",Vector2(data.a).dot(Vector2(data.dir))))+lo*direction
		# Use the ordinary asphalt's shallow visual edge; taper at the two
		# outer welds and share the same gain across adjacent segment ends.
		var start_gain := _edge_gain(data,lo)
		var end_gain := _edge_gain(data,hi)
		Roadway.flat_segment(roadway,[a,b,cross,cross,station,false,direction],origin,from.y,to.y,true,start_gain,end_gain)
	if not covered:
		return
	var gutter := WIDTH*.5-Roadway.HALF_WIDTH
	for side: float in [-1.0,1.0]:
		land.put(middle+right*side*(Roadway.HALF_WIDTH+gutter*.5)-up*.265,
			Vector3(gutter,.39,length),frame,Roadway.NEUTRAL_BASE,false,false)
		land.put(middle+right*side*6.26+up*0.16,Vector3(0.30,0.33,length),frame,STEEL,true,false)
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
	_append_mountain_cap(rock,origin,data,lo,hi,raw,ground,tint)

static func cap_height(data: Dictionary, distance: float, lateral: float, raw: Callable, ground: Callable) -> float:
	var p: Vector2 = data.a+data.dir*distance+data.cross*lateral
	var width := absf(lateral)
	var weight := 1.0-smoothstep(6.8,CUT_EDGE-2.65,width)
	if weight<0.00001 and ground.is_valid():
		return float(ground.call(p))-.34
	var restored: float = float(raw.call(p))
	var contour: float = float(ground.call(p)) if ground.is_valid() else restored
	var crown := deck(data,distance)+ROOF_HEIGHT+0.58
	var near_portal := 1.0-smoothstep(0.0,32.0,minf(distance-float(data.roof_first),float(data.roof_last)-distance))
	# Match an engineered portal crown near each mouth rather than ending
	# an arbitrarily high black cliff immediately above the door.
	var natural := lerpf(restored,minf(restored,crown+2.10),near_portal)
	var center := maxf(natural,crown)
	# Edge is sunk just below the actual top triangles. There is no visible
	# coplanar overlap and the terrain owns collision immediately outside.
	return lerpf(contour-0.34,center,weight)

static func _append_mountain_cap(surface: SurfaceTool, origin: Vector2, data: Dictionary, lo: float, hi: float,
		raw: Callable, ground: Callable, tint: Callable) -> void:
	var offsets := [-CUT_EDGE,-31.0,-26.0,-21.0,-16.0,-12.3,-9.1,-7.0,0.0,7.0,9.1,12.3,16.0,21.0,26.0,31.0,CUT_EDGE]
	var steps := maxi(1,ceili((hi-lo)/3.83))
	var rows: Array[PackedVector3Array] = []
	var normals: Array[PackedVector3Array] = []
	var map_forward := Vector3(data.dir.x,0.0,-data.dir.y)
	var map_across := Vector3(data.cross.x,0.0,-data.cross.y)
	for i in steps+1:
		var d := lerpf(lo,hi,float(i)/float(steps))
		var row := PackedVector3Array()
		for lateral: float in offsets:
			var p: Vector2 = data.a+data.dir*d+data.cross*lateral-origin
			row.append(Vector3(p.x,cap_height(data,d,lateral,raw,ground),-p.y))
		rows.append(row)
	var row_step := (hi-lo)/float(steps)
	for i in steps+1:
		var shade := PackedVector3Array()
		var d := lerpf(lo,hi,float(i)/float(steps))
		for j in offsets.size():
			var left := maxi(0,j-1)
			var right := mini(offsets.size()-1,j+1)
			var dy := (rows[i][right].y-rows[i][left].y)/float(offsets[right]-offsets[left])
			# Interior derivatives reuse the lattice; only a split segment's
			# end needs exact global samples so normals match its neighbor.
			var dx := (rows[mini(steps,i+1)][j].y-rows[maxi(0,i-1)][j].y)/maxf(row_step*2.0,0.001)
			if i==0 or i==steps:
				var lateral := float(offsets[j])
				dx = (cap_height(data,d+.45,lateral,raw,ground)-cap_height(data,d-.45,lateral,raw,ground))/.90
			var n := (Vector3.UP-map_forward*dx-map_across*dy).normalized()
			# Match the live terrain lighting where the cap sinks into it.
			# The cap is geometrically continuous, but a different normal
			# makes the buried rim look like a black split at grazing angles.
			var is_mouth := absf(d-float(data.roof_first))<.012 or absf(d-float(data.roof_last))<.012
			if ground.is_valid() and absf(offsets[j])>18.0 and is_mouth:
				var p: Vector3 = rows[i][j]
				var q := origin+Vector2(p.x,-p.z)
				var floor_y: float = ground.call(q)
				var merge := 1.0-smoothstep(.21,3.8,absf(p.y-floor_y))
				n = n.lerp(_ground_axis(ground,q),merge).normalized()
			shade.append(n)
		normals.append(shade)
	for i in steps:
		for j in offsets.size()-1:
			_face(surface,origin,rows[i][j],rows[i+1][j],rows[i][j+1],Vector3.UP,tint,
				PackedVector3Array([normals[i][j],normals[i+1][j],normals[i][j+1]]))
			_face(surface,origin,rows[i][j+1],rows[i+1][j],rows[i+1][j+1],Vector3.UP,tint,
				PackedVector3Array([normals[i][j+1],normals[i+1][j],normals[i+1][j+1]]))
		# The full terrain sheet is always rendered beneath this saddle.
		# Do not add a thin vertical skirt on its outboard edge: it makes
		# a dark line where the two surfaces are seen at a grazing angle.
	for element in [[0,lo,data.roof_first,-1],[steps,hi,data.roof_last,1]]:
		var end: float = element[1]
		if absf(end-float(element[2]))>0.012:
			continue
		var index: int = element[0]
		var outward := map_forward*float(element[3])
		_mouth_shoulder(surface,origin,data,end,rows[index],normals[index],offsets,ground,outward,tint)

static func _mouth_shoulder(surface: SurfaceTool, origin: Vector2, data: Dictionary, end: float,
		lip: PackedVector3Array, lip_normals: PackedVector3Array, offsets: Array,
		ground: Callable, outward: Vector3, tint: Callable) -> void:
	# The center has real steel cover at the mouth. The slopes to either
	# side are ground-supported saddles, not a canopy hanging over a cut.
	# Cross rows share chainage across each side. Warping every column
	# independently let a ray see up under an open diagonal edge.
	var liner := deck(data,end)+ROOF_HEIGHT+.34
	var axis := Vector3(data.cross.x,0.0,-data.cross.y)
	var facing := (outward*.54+Vector3.UP*.85).normalized()
	var short_depth := .62
	for j in offsets.size()-1:
		if maxf(absf(offsets[j]),absf(offsets[j+1]))>7.01:
			continue
		var a := lip[j]
		var b := lip[j+1]
		var low_a := a+outward*short_depth
		var low_b := b+outward*short_depth
		low_a.y = minf(a.y-.04,liner)
		low_b.y = minf(b.y-.04,liner)
		_face(surface,origin,a,b,low_a,facing,tint,PackedVector3Array([lip_normals[j],lip_normals[j+1],facing]))
		_face(surface,origin,b,low_b,low_a,facing,tint,PackedVector3Array([lip_normals[j+1],facing,facing]))
	const REACH := [0.0,.62,2.35,4.38,7.2,10.5,14.55,19.25,25.3]
	for side: float in [-1.0,1.0]:
		var columns: Array[int] = []
		for j in offsets.size():
			if offsets[j]*side>=6.99:
				columns.append(j)
		if side<0.0:
			columns.reverse()
		var rows: Array[PackedVector3Array] = []
		var normals: Array[PackedVector3Array] = []
		var toes := PackedVector3Array()
		for d: float in REACH:
			var vertices := PackedVector3Array()
			var shade := PackedVector3Array()
			for j: int in columns:
				var at := lip[j]+outward*d
				var q := origin+Vector2(at.x,-at.z)
				var start := origin+Vector2(lip[j].x,-lip[j].z)
				var soil_y := float(ground.call(q)) if ground.is_valid() else deck(data,end)-.32
				var from_y := float(ground.call(start)) if ground.is_valid() else soil_y
				var rise := lip[j].y-from_y
				var lateral := absf(offsets[j])
				var taper := lerpf(7.6,25.3,smoothstep(7.0,17.0,lateral))
				at.y = soil_y+rise*(1.0-smoothstep(0.0,taper,d))-.45*smoothstep(taper*.54,taper,d)
				if d==short_depth and lateral<7.01:
					at.y = minf(lip[j].y-.04,liner)
				if is_zero_approx(d):
					at.y = lip[j].y
				var n := lip_normals[j]
				if ground.is_valid() and d>0.001 and at.y>soil_y-.33:
					var contact := 1.0-smoothstep(.09,2.7,absf(at.y-soil_y))
					n = n.lerp(_ground_axis(ground,q),maxf(contact*.99,smoothstep(1.0,taper,d)*.92)).normalized()
				vertices.append(at)
				shade.append(n)
				if j==columns[0]:
					# Rounded, seated toe closes the narrow space between
					# the edge of the ridge and the same continuous earth.
					var toe := at-axis*side*.97
					var qtoe := origin+Vector2(toe.x,-toe.z)
					toe.y = float(ground.call(qtoe))-.44 if ground.is_valid() else soil_y-.44
					toes.append(toe)
			rows.append(vertices)
			normals.append(shade)
		for i in rows.size()-1:
			for j in columns.size()-1:
				var a := rows[i][j]
				var b := rows[i][j+1]
				var c := rows[i+1][j]
				var d := rows[i+1][j+1]
				_face(surface,origin,a,b,c,Vector3.UP,tint,PackedVector3Array([normals[i][j],normals[i][j+1],normals[i+1][j]]))
				_face(surface,origin,b,d,c,Vector3.UP,tint,PackedVector3Array([normals[i][j+1],normals[i+1][j+1],normals[i+1][j]]))
			# The actual structural jamb already owns the opening at the
			# first row; the return begins directly under the outer shoulder.
			var a := rows[i][0]
			var c := rows[i+1][0]
			var crushed := (-axis*side*.73+Vector3.UP*.68).normalized()
			_face(surface,origin,toes[i],a,toes[i+1],crushed,tint,PackedVector3Array([crushed,normals[i][0],crushed]))
			_face(surface,origin,a,c,toes[i+1],crushed,tint,PackedVector3Array([normals[i][0],normals[i+1][0],crushed]))

static func _ground_axis(ground: Callable, q: Vector2) -> Vector3:
	const D := 5.6
	var dx := float(ground.call(q+Vector2(D,0)))-float(ground.call(q-Vector2(D,0)))
	var dy := float(ground.call(q+Vector2(0,D)))-float(ground.call(q-Vector2(0,D)))
	return Vector3(-dx,D*2.0,dy).normalized()

static func _face(surface: SurfaceTool,origin: Vector2,a: Vector3,b: Vector3,c: Vector3,desired: Vector3,
		tint: Callable,normals: PackedVector3Array=PackedVector3Array()) -> void:
	var raw := (b-a).cross(c-a)
	if raw.length_squared()<0.000001:
		return
	var vertices := [a,b,c]
	var indices := [0,2,1] if raw.dot(desired)>0.0 else [0,1,2]
	var face := raw.normalized() if raw.dot(desired)>0.0 else -raw.normalized()
	for i: int in indices:
		var p: Vector3 = vertices[i]
		var color := Color(tint.call(origin+Vector2(p.x,-p.z),p.y)) if tint.is_valid() else ROCK
		surface.set_color(color)
		surface.set_normal(normals[i] if normals.size()==3 else face)
		surface.add_vertex(p)
