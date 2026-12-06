extends RefCounted
## The paved service roads terminate outside Farlight's village pad.
## A matched pair of shoulder assemblies marks each authored approach.
const Land := preload("res://scripts/frontier_landscape.gd")
const SignFit := preload("res://scripts/physical_sign_fit.gd")
const SITE := Vector2(2250,8840)
const APPROACHES := [
	[Vector2(2292.178,8862.913),Vector2(-.87871,-.47735)],
	[Vector2(2215.187,8806.954),Vector2(.72527,.68846)],
]
const BOARD_X := 10.2
const INNER_CLEARANCE := 7.2
const COAL := Color("#2c343d")
const PANEL := Color("#35424b")
const IVORY := Color("#f1e5c6")
const TRACK_CLEARANCE := 5.55

## Remove only the span where the two signed approach corridors cross an
## outer fence. The projected cut includes oblique approaches and a bike's
## width; the remaining wall sections still use their matching colliders.
static func approach_openings(horizontal: bool,constant: float) -> Array[Vector2]:
	var openings: Array[Vector2] = []
	for entry: Array in APPROACHES:
		var offset: Vector2 = entry[0]-SITE
		var dir: Vector2 = entry[1]
		offset.y = -offset.y
		dir.y = -dir.y
		var cross := dir.y if horizontal else dir.x
		var station := (constant-(offset.y if horizontal else offset.x))/cross
		if station < -16.0 or station > 21.0:
			continue
		var center := (offset+dir*station).x if horizontal else (offset+dir*station).y
		var reach := TRACK_CLEARANCE/absf(cross)
		openings.append(Vector2(center-reach,center+reach))
	return openings

static func build(place: Node3D,ground: Callable) -> RefCounted:
	var land := Land.new()
	var west := Vector3(-9.3,0,0)
	west.y = ground.call(west)
	_pier(land,west)
	var east := Vector3(BOARD_X,0,0)
	east.y = ground.call(east)
	_pier(land,east)

	# Taper into the monument with two legs and a projecting sign spine.
	# They stay wholly on the shoulder; nothing crosses the carriageway.
	for side: float in [-1.0,1.0]:
		var foot := east+Vector3(side*1.77,0,-.31)
		foot.y = ground.call(foot)
		land.bar(foot-Vector3.UP*.16,east+Vector3(side*1.50,3.26,-.29),.28,Land.STEEL)
	var board := east+Vector3.UP*2.89
	land.part(board,Vector3(5.6,2.07,.34),0.0,COAL)
	land.part(board+Vector3(0,.02,.186),Vector3(5.32,1.85,.06),0.0,PANEL)
	land.part(board+Vector3(0,1.03,.24),Vector3(5.56,.12,.34),0.0,Land.BONE)
	land.part(board+Vector3(0,-.96,.24),Vector3(5.35,.065,.05),0.0,Land.TEAL,false,true)
	land.part(board+Vector3(-2.46,.01,.228),Vector3(.075,1.67,.06),0.0,Land.AMBER,false,true)
	_label(place,board+Vector3(.06,.48,.232),"FARLIGHT COLONY",34,IVORY,"ColonyName")
	_label(place,board+Vector3(.06,-.04,.232),"END OF PAVED ROAD",24,Color("#bceee9"),"PavementEnd")
	_label(place,board+Vector3(.06,-.53,.232),"SETTLEMENT TRACK AHEAD",20,IVORY,"TrackDirection")
	return land

static func _pier(land: RefCounted,at: Vector3) -> void:
	land.part(at+Vector3.UP*.18,Vector3(1.30,.53,1.05),0.0,COAL)
	land.part(at+Vector3.UP*.48,Vector3(.95,.31,.86),0.0,Land.SLATE)
	land.bar(at+Vector3(.28,.38,.02),at+Vector3(-.14,3.91,-.12),.57,Land.STEEL)
	land.bar(at+Vector3(-.38,.46,-.27),at+Vector3(-.11,2.64,-.12),.16,Land.BONE)
	land.part(at+Vector3(-.14,3.87,-.11),Vector3(.88,.40,.77),0.0,Land.SLATE)
	land.part(at+Vector3(-.14,3.86,.29),Vector3(.46,.135,.04),0.0,Land.TEAL,false,true)
	land.bar(at+Vector3(-.17,4.02,-.12),at+Vector3(-.38,4.72,-.17),.12,Land.STEEL)
	land.part(at+Vector3(-.38,4.72,-.17),Vector3(.14,.17,.14),0.0,Land.AMBER,false,true)

static func _label(parent: Node3D,at: Vector3,title: String,size: int,ink: Color,label_name: String) -> void:
	var label := Label3D.new()
	label.name = label_name
	label.text = title
	label.font_size = size
	label.pixel_size = .014
	label.outline_size = 4
	label.outline_modulate = Color("#182126")
	label.modulate = ink
	label.double_sided = false
	label.position = at
	# Three independent text rows stay inside the inset board and its accent stripe.
	SignFit.fit(label,Vector2(4.60,.46 if label_name=="ColonyName" else .40))
	parent.add_child(label)
