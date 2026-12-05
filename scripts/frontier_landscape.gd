extends RefCounted
## Interstitial destinations, not decoration. Each rail/worksite has a silhouette
## and ground-level cover; one material palette is shared by all streamed cells.
const STEEL := Color("#343c48")
const SLATE := Color("#526370")
const OXIDE := Color("#854d3f")
const BONE := Color("#9e916f")
const TARMAC := Color("#433e40")
const AMBER := Color("#ffb75d")
const TEAL := Color("#5ce6de")
# Stable corridor fixture ordinal. This is the lone wind-monitoring relay
# on the western flats, not a silhouette stamped on every traffic frame.
const WEST_WIND_RELAY_ID := 11
const EAST_BRINE_LOOM_ID := 42
const LOOM_ENAMEL := Color("#b3c3be")
const LOOM_BRASS := Color("#af5b41")
const VANE_BONE := Color("#d9c098")
const VANE_OXIDE := Color("#9a5546")
const TYPE_NAMES := ["RELAY CROSSING", "CARGO WRECK", "PUMP TERRACE", "FIELD STATION"]

var groups: Array = [[], []]
var tints: Array = [[], []]
var solids: Array = []

func build_feature(at: Vector3, forward: Vector2, kind: int, seed: int, sample: Callable, marker_shoulder: float = 6.3) -> void:
	var axis := Vector3(forward.x,0,-forward.y)
	var cross := axis.cross(Vector3.UP)
	var yaw := atan2(-axis.z,axis.x)
	var tint := TEAL if seed % 3 == 0 else AMBER
	match kind:
		0:
			# Elevated ribbon relay spanning the route without obstructing it.
			for lane: float in [-1.0,1.0]:
				var loc: Vector3 = at+cross*lane*12.0
				loc.y = sample.call(loc)
				var top := Vector3(loc.x,maxf(at.y,loc.y)+12.2,loc.z)
				bar(loc-Vector3.UP*0.6,top,1.45,STEEL,true)
				bar(loc+axis*4.8,top,0.42,SLATE,true)
				part(loc+Vector3.UP*0.54,Vector3(3.4,1.4,3.4),yaw,OXIDE,true)
				part(top+Vector3.UP*0.56,Vector3(0.6,1.15,0.6),yaw,tint,false,true)
				if seed==WEST_WIND_RELAY_ID:
					_wind_relay_crown(top,axis,cross*lane,lane>0.0)
			bar(at-cross*12.0+Vector3.UP*11.5,at+cross*12.0+Vector3.UP*11.5,0.95,SLATE,true)
			bar(at-cross*11.8+Vector3.UP*10.96,at+cross*11.8+Vector3.UP*10.96,0.14,tint,false,true)
		1:
			# Split cargo train: alternating exposed bays and broken monorail.
			for i in 3:
				var loc := at+cross*(15.0+3.1*i)+axis*(float(i-1)*10.0)
				loc.y = sample.call(loc)
				var rot := yaw + (i-1)*0.32
				part(loc+Vector3.UP*0.74,Vector3(8.4,1.6,3.8),rot,STEEL,true)
				for lane: float in [-1.0,1.0]:
					var a := Vector3(cos(rot),0,-sin(rot))
					var n := a.cross(Vector3.UP)
					part(loc+n*lane*1.75+Vector3.UP*1.96,Vector3(8.4,1.55,0.3),rot,OXIDE,true)
					part(loc+n*lane*1.92+Vector3.UP*2.65,Vector3(7.7,0.12,0.15),rot,BONE)
				if i!=1:
					part(loc+Vector3.UP*3.0,Vector3(8.4,0.32,3.82),rot,SLATE,true)
				part(loc+axis*3.9+Vector3.UP*2.12,Vector3(0.23,0.24,0.58),rot,tint,false,true)
			bar(at+cross*16.5-axis*18+Vector3.UP*6.5,at+cross*16.5+axis*4+Vector3.UP*6.5,0.42,SLATE,true)
		2:
			# Terraced heat exchanger with oversized liquid pipes and shelter.
			for i in 3:
				var loc := at-cross*(16.0+float(i%2)*5.0)+axis*(i-1)*7.0
				loc.y = sample.call(loc)
				part(loc+Vector3.UP*0.79,Vector3(5.8,1.7,4.3),yaw,OXIDE,true)
				part(loc+Vector3.UP*2.0,Vector3(5.4,0.65,4.0),yaw,STEEL,true)
				bar(loc+Vector3.UP*1.8,loc+Vector3.UP*(6.1+float(i)*1.6),1.25,SLATE,true)
				bar(loc+Vector3.UP*(5.9+float(i)*1.6),loc+Vector3.UP*(5.9+float(i)*1.6)+cross*3.3,0.88,SLATE,true)
				part(loc+cross*3.0+Vector3.UP*(5.44+float(i)*1.6),Vector3(1.6,0.11,0.74),yaw,tint,false,true)
				if seed==EAST_BRINE_LOOM_ID and i==2:
					_brine_loom(loc+Vector3.UP*9.18,axis,-cross)
			part(at-cross*10.8+axis*4.8+Vector3.UP*0.40,Vector3(4.0,0.9,1.2),yaw,STEEL,true)
		_:
			# Service island: accessible waiting shelter, signage and climbing blocks.
			var loc := at+cross*12.4
			loc.y = sample.call(loc)
			part(loc+Vector3.UP*0.05,Vector3(9.6,0.28,6.2),yaw,SLATE,true)
			part(loc+cross*2.7+Vector3.UP*1.65,Vector3(9.6,3.0,0.32),yaw,OXIDE,true)
			part(loc+Vector3.UP*3.1,Vector3(9.6,0.40,6.2),yaw,STEEL,true)
			for s: float in [-1.0,1.0]:
				part(loc+axis*s*4.35-cross*2.5+Vector3.UP*1.65,Vector3(0.34,3.0,0.34),yaw,SLATE,true)
			part(loc+axis*3.88+cross*1.6+Vector3.UP*0.71,Vector3(2.1,1.22,1.23),yaw,BONE,true)
			part(loc-cross*3.04+Vector3.UP*2.92,Vector3(8.8,0.14,0.20),yaw,tint,false,true)
			var mast := loc+cross*4.0-axis*6.0
			mast.y = sample.call(mast)
			bar(mast,mast+Vector3.UP*9.0,0.34,STEEL,true)
			part(mast+Vector3.UP*8.1,Vector3(3.1,0.68,1.0),yaw,tint,false,true)
	for i in 4:
		var marker := at+axis*float(i*9-14)-cross*marker_shoulder
		marker.y = sample.call(marker)
		part(marker+Vector3.UP*0.28,Vector3(0.18,0.68,0.20),yaw,STEEL)
		part(marker+Vector3.UP*0.64,Vector3(0.17,0.12,0.20),yaw,tint,false,true)

func _wind_relay_crown(top: Vector3, road_axis: Vector3, outside: Vector3, main: bool) -> void:
	# The route sweeps over open flats here. Two permanently asymmetric
	# sail profiles give either approach a recognizable horizon bearing.
	# These are slim instrument housings tied to the existing tall post,
	# well outside the lane, not traversable surfaces or new collision.
	var base := top-Vector3.UP*2.8
	var crown := top+outside*(3.8 if main else 2.1)+Vector3.UP*(5.2 if main else 2.9)
	var axis := base.direction_to(crown)
	var frame := Basis(axis.cross(road_axis).normalized(),axis,road_axis)
	var length := base.distance_to(crown)
	var middle := (base+crown)*0.5
	var width := 2.25 if main else 1.55
	put(middle,Vector3(width,length,.36),frame,STEEL,false,false)
	put(middle+frame.x*.21+road_axis*.02,Vector3(width*.70,length*.94,.43),frame,VANE_OXIDE,false,false)
	put(middle-frame.x*(width*.38),Vector3(.23,length*.96,.42),frame,VANE_BONE,false,false)
	var tip := crown-axis*.56
	put(tip+road_axis*.229,Vector3(width*.55,.14,.045),frame,TEAL,false,true)
	put(tip-road_axis*.229,Vector3(width*.55,.14,.045),frame,TEAL,false,true)
	if main:
		var tip_rib := crown-outside*.89-Vector3.UP*.93
		bar(top+Vector3.UP*.22,tip_rib,.21,SLATE)

func _brine_loom(riser: Vector3, route: Vector3, outside: Vector3) -> void:
	# One closed-loop cold trap on the eastern salt route. The tilted coil
	# reads as a ring from both roadway approaches, attached to the existing
	# tallest pump. All new parts ride high over its shoulder, not the lane.
	var across := (outside*.94+route*.342).normalized()
	var normal := across.cross(Vector3.UP).normalized()
	var rise := (Vector3.UP*.982+normal*.188).normalized()
	var center := riser+Vector3.UP*8.8+outside*1.8
	var rim := PackedVector3Array()
	const SEGMENTS := 24
	for i in SEGMENTS:
		var phase := float(i)*TAU/float(SEGMENTS)
		rim.append(center+across*cos(phase)*6.25+rise*sin(phase)*7.2)
	for i in SEGMENTS:
		var a := rim[i]
		var b := rim[(i+1)%SEGMENTS]
		bar(a,b,.69,LOOM_ENAMEL if i in [3,4,5,12,13,14,20,21] else SLATE)
		if i%3==1:
			var shoulder := a.lerp(b,.48)
			bar(shoulder-normal*.54,shoulder+normal*.54,.81,LOOM_BRASS)
	# A partial inner return pipe and four thick condenser fins give the
	# open circle a distinct asymmetric, industrial profile.
	var return_at := func(i: int) -> Vector3:
		var phase := float(i)*TAU/float(SEGMENTS)
		return center+across*cos(phase)*4.63+rise*sin(phase)*5.39+normal*.62
	for i in range(11,20):
		var a: Vector3 = return_at.call(i)
		var b: Vector3 = return_at.call(i+1)
		bar(a,b,.57,LOOM_BRASS)
		if i%2==1:
			bar(a,rim[i],.45,LOOM_ENAMEL)

	# Its braces converge on the existing buried plumbing. The thermal
	# throat inside the coil leaves plenty of negative space in the skyline.
	bar(riser,rim[17],.68,STEEL)
	bar(riser,rim[20],.60,STEEL)
	var throat := center-rise*1.05
	for i: int in [1,9,16]:
		bar(rim[i],throat,.36,STEEL)
	var frame := Basis(across,rise,across.cross(rise).normalized())
	put(throat,Vector3(2.35,1.9,1.25),frame,LOOM_BRASS,false,false)
	for face: float in [-1.0,1.0]:
		put(throat+frame.z*face*.66,Vector3(1.62,.13,.072),frame,TEAL,false,true)

func build_hub(at: Vector3) -> void:
	# Meridian Exchange: keep the open arrival promenade, its lane
	# markers, and the signed frame; no outlying built-up yard.
	# One main slab keeps the old footprint without overlapping identical tops
	# at every paved module seam. Wings abut the main slab's outside edge.
	# Recess the drive surface into the graded plaza. A 19.5 cm vertical
	# rim used to snag the motorcycle when entering from either side.
	const PAVEMENT_CENTER_Y := -0.110
	const PAVEMENT_MARK_Y := 0.024
	part(at+Vector3(0,PAVEMENT_CENTER_Y,9.0),Vector3(10.8,0.24,120.02),0,TARMAC,true)
	for i in 12:
		var z := 64.0-float(i)*10.0
		part(at+Vector3(-4.7,PAVEMENT_MARK_Y,z),Vector3(0.11,0.025,9.2),0,AMBER,false,true)
		part(at+Vector3(4.7,PAVEMENT_MARK_Y,z),Vector3(0.11,0.025,9.2),0,AMBER,false,true)
	for side: float in [-1.0,1.0]:
		for i in 5:
			var z := 54.0-float(i)*18.0
			part(at+Vector3(side*6.4,1.49,z),Vector3(0.21,3.08,0.20),0,STEEL,true)
			part(at+Vector3(side*6.03,3.03,z),Vector3(1.10,0.16,0.32),0,TEAL,false,true)
	for side: float in [-1.0,1.0]:
		# Keep the existing turnouts and usable surface on both shoulders;
		# the edge meets the main slab and does not stand proud of terrain.
		part(at+Vector3(side*7.1,PAVEMENT_CENTER_Y,-21.0),Vector3(3.37,.24,25.0),0,TARMAC,true)
		for z: float in [-31.5,-26.2,-21.0,-15.8,-10.5]:
			part(at+Vector3(side*8.29,PAVEMENT_MARK_Y,z),Vector3(.12,.025,2.2),0,AMBER,false,true)
		part(at+Vector3(side*11.9,PAVEMENT_CENTER_Y,14.0),Vector3(13.0,0.24,4.8),0,TARMAC,true)
		part(at+Vector3(side*11.9,PAVEMENT_CENTER_Y,-36.0),Vector3(13.0,0.24,4.8),0,TARMAC,true)
	# Visible arrival frame on the open end facing the tower.
	for side: float in [-1.0,1.0]:
		bar(at+Vector3(side*5.6,0,66),at+Vector3(side*4.3,6.2,66),0.7,STEEL,true)
		bar(at+Vector3(side*4.3,6.2,66),at+Vector3(side*0.65,7.0,66),0.48,OXIDE,true)
		bar(at+Vector3(side*4.2,5.95,66.33),at+Vector3(side*0.55,6.76,66.33),0.15,TEAL,false,true)

func bar(a: Vector3,b: Vector3,width: float,tint: Color,solid: bool=false,glow: bool=false) -> void:
	var v := b-a
	if v.length_squared() < 0.0001:
		return
	var basis := Basis(Quaternion(Vector3.UP,v.normalized()))
	put((a+b)*0.5,Vector3(width,v.length(),width),basis,tint,solid,glow)

func part(at: Vector3,extent: Vector3,yaw: float,tint: Color,solid: bool=false,glow: bool=false) -> void:
	put(at,extent,Basis(Vector3.UP,yaw),tint,solid,glow)

func put(at: Vector3,extent: Vector3,basis: Basis,tint: Color,solid: bool,glow: bool) -> void:
	var i := int(glow)
	groups[i].append(Transform3D(basis.scaled_local(extent),at))
	tints[i].append(tint)
	if solid:
		solids.append([basis,at,extent])
