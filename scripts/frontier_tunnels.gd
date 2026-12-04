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

static func append_segment(land: RefCounted, rock: SurfaceTool, origin: Vector2, data: Dictionary, lo: float, hi: float, raw: Callable, ordinal: int) -> void:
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
	# Resume the original, irregular mountain surface over the enclosed gallery.
	# This is visual-only; the lined ceiling below is solid from either side.
	var offsets := [-28.0,-18.5,-8.2,0.0,8.2,18.5,28.0]
	for k in offsets.size()-1:
		var u: float = offsets[k]
		var v: float = offsets[k+1]
		var points: Array[Vector2] = [a+data.cross*u,b+data.cross*u,a+data.cross*v,a+data.cross*v,b+data.cross*u,b+data.cross*v]
		for p: Vector2 in points:
			var pair := coordinates(data,p)
			var relief: float = float(raw.call(p))
			var mound := deck(data,pair.x)+ROOF_HEIGHT+0.62
			var blend := 1.0-smoothstep(8.0,25.0,absf(pair.y))
			var h := lerpf(relief,maxf(relief,mound),blend)
			var loc := p-origin
			rock.set_color(ROCK.lerp(Color("#777582"),clampf(h/310.0,0.0,0.38)))
			rock.add_vertex(Vector3(loc.x,h+0.065,-loc.y))
