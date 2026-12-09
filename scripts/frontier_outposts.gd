extends RefCounted
## Purpose-built frontier installations, built from shared materials in a few draws.
## Positions are in settlement-local world units, +Z toward the main approach.
## Every traversal surface is built with the same transform as its collision shape.

const SHELL := 0
const PANEL := 1
const DECK := 2
const FRAME := 3
const SIGNAL := 4
const SERVICE := 5
const HAZARD := 6
const CABLE := 7
const LANDMARK_Z := -33.0
const LANDMARK_DECK_DEPTH := 7.8
const LANDMARK_DECK_THICKNESS := .26
const LANDMARK_DECK_OFFSET := -.10
const ROUTE_RAMP_THICKNESS := .24
const FOUNDRY_PALETTE := {
	SHELL: Color("#693b38"), PANEL: Color("#9d4d43"), FRAME: Color("#282530"),
	SERVICE: Color("#a66d57"), HAZARD: Color("#e1ba84"),
}
# Paint classes shared by the existing shell/panel/service batches. At
# these four named villages the same prefabricated frames were painted to fit
# the locality. Leave traffic markings, lamps and structure steel consistent.
const BASE_FINISH := [
	Color("#334052"),Color("#6a435e"),Color("#414959"),Color("#192831"),
	Color.WHITE,Color("#bf7460"),Color("#e7bf86"),Color("#4f666b"),
]
const VILLAGE_PAINT_SLOTS := {SHELL: 0, PANEL: 1, SERVICE: 2}
const VILLAGE_PAINT := {
	"VESPER HIVE": [Color("#3e4057"), Color("#6a5879"), Color("#bd8a82")],
	"BRINE VAULT": [Color("#304951"), Color("#537972"), Color("#87a095")],
	"UMBER HARVEST": [Color("#53483b"), Color("#8d704c"), Color("#c7a06a")],
	"CINDER NEST": [Color("#483b3f"), Color("#815044"), Color("#b9775b")],
}
# Only the nine bays whose actual downhill corners were surveyed.
# Bit order: commons, quarters, mess, lab. Chapel stays on its own plan.
const SURVEYED_FOUNDATION_BAYS := {
	"VESPER HIVE": 0b0100,
	"BRINE VAULT": 0b1000,
	"UMBER HARVEST": 0b0101,
	"CINDER NEST": 0b0001,
	"TWIN VESICLES": 0b1111,
}
const ROOF_GUARD_MASK := preload("res://scripts/fortress_district.gd").ROOF_GUARD_MASK
const FarlightArrival := preload("res://scripts/farlight_arrival.gd")
const SignFit := preload("res://scripts/physical_sign_fit.gd")

const INDICATOR_CODE := """
shader_type spatial;
render_mode unshaded;
global uniform float crackshot_basin_motion_seconds;
varying vec3 world_at;
uniform vec4 lamp_color : source_color = vec4(0.8,0.4,0.8,1.0);
void vertex() {
	world_at = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz;
}
void fragment() {
	float phase = crackshot_basin_motion_seconds * 1.65 + world_at.x * 0.08 + world_at.y * 0.8 + world_at.z * 0.3;
	float flash = mix(0.64,1.38,smoothstep(-0.1,0.85,sin(phase)));
	ALBEDO = lamp_color.rgb * flash;
}
"""

static var _materials: Dictionary = {}
var _place: Node3D
var _boxes: Array = []
var _rounds: Array = []
var _colliders: Array = []
var _roof_guards: Array = []
var _height: Callable
var _geometry_height: Callable
var _road_clearance: Callable
var _surveyed_bays := 0
var _foundation_boxes: Array[Array] = []
var _tint: Color
var _oxide_chapel := false
var _paint_key := ""

func build(place: Node3D, index: int, title: String, kind: String, tint: Color, height_at_offset: Callable,
		geometry_height_at_offset := Callable(), road_at_offset := Callable()) -> void:
	_place = place
	_height = height_at_offset
	_geometry_height = geometry_height_at_offset if geometry_height_at_offset.is_valid() else height_at_offset
	_tint = tint
	_oxide_chapel = title=="VERMILLION CHAPEL"
	_paint_key = title if VILLAGE_PAINT.has(title) else ""
	_surveyed_bays = SURVEYED_FOUNDATION_BAYS.get(title,0)
	_road_clearance = road_at_offset
	for i in 8:
		_boxes.append([])
		_rounds.append([])
	var village := kind == "village"
	var variant := index % 3
	var farlight := title=="FARLIGHT COLONY"
	_roadwork(variant)
	_outline(village,farlight,title in ["CINDER NEST","TWIN VESICLES"])
	if _oxide_chapel:
		_chapel_gable()
	# Open yards and connected interiors rather than a ring of identical huts.
	var research := variant == 0
	var extraction := variant == 1
	_bay(Vector3(-22,0,10), Vector2(15,17), 5.6 if not extraction else 6.1, "REPAIR / 01" if not village else "COMMONS / 01", 1, true, (_surveyed_bays & 1)!=0)
	_bay(Vector3(20,0,15), Vector2(13,12), 4.3 if not research else 5.7, "AIRLOCK / 02" if not village else "QUARTERS / 02", -1, false, (_surveyed_bays & 2)!=0)
	_bay(Vector3(-20,0,-18), Vector2(15,15), 5.0 if not extraction else 6.7, "FREIGHT / 03" if not village else "MESS / 03", 1, extraction, _oxide_chapel or (_surveyed_bays & 4)!=0)
	# Leave the eastbound arrival track through the gap, not ending at the
	# side of the lab one bike length after the old perimeter.
	_bay(Vector3(22,0,-33 if farlight else -18), Vector2(15,13), 4.5 if not research else 6.7, "LAB / 04" if village else "CONTROL / 04", -1, true, (_surveyed_bays & 8)!=0)
	var service_center := Vector3(-14,0,-4)
	var stalls_center := Vector3(16,0,-3)
	if not research:
		service_center = Vector3(13,0,-3)
		stalls_center = Vector3(-15,0,-4)
	_market(stalls_center, variant, village)
	_utility(service_center, variant)
	_landmark(Vector3(0,0,LANDMARK_Z), variant, village)
	_upper_route(variant,title=="TWIN VESICLES")
	_supply_yard(Vector3(24,0,29), variant)
	_supply_yard(Vector3(-24,0,-31), (variant+1)%3)
	_visibility()
	_place.set_meta(&"frontier_layout",variant)
	_place.set_meta(&"frontier_collider_count",_colliders.size())
	_place.set_meta(&"frontier_spawn_offsets", [Vector2(0,25),Vector2(-6,13),Vector2(7,-13),Vector2(-8,-24)])
	_place = null
	_boxes.clear()
	_rounds.clear()
	_colliders.clear()
	_roof_guards.clear()
	_foundation_boxes.clear()

func _roadwork(variant: int) -> void:
	# Tile at true terrain elevation: painted lanes never create invisible walls.
	for i in 14:
		var z := -34.0 + i*5.0
		var y := _surface(0,z)
		_box(Vector3(6.4,0.08,4.9),Vector3(0,y+0.13,z),DECK,false)
		for side: float in [-1,1]:
			_box(Vector3(0.12,0.045,2.5),Vector3(side*2.75,y+0.20,z),HAZARD,false)
		for side: float in [-1,1]:
			var x := side*(9.0 + variant)
			if i % 3 == 1:
				_box(Vector3(0.15,2.45,0.15),Vector3(x,y+1.225,z),FRAME)
				_box(Vector3(0.45,0.28,1.23),Vector3(x,y+2.4,z),SIGNAL,false)
	for i in 12:
		var x := -28.0 + i*5.0
		var y := _surface(x,1)
		_box(Vector3(4.94,0.08,7.5),Vector3(x,y+0.14,1),DECK,false)

func _outline(village: bool,farlight: bool,southwest_access: bool) -> void:
	var z := 38.0
	var y := _surface(0,z)
	for side: float in [-1,1]:
		_box(Vector3(2.1,5.5,1.45),Vector3(side*5.25,y+2.75,z),PANEL)
		_box(Vector3(1.02,5.97,1.68),Vector3(side*5.52,y+3.0,z),FRAME)
		_box(Vector3(0.13,4.72,0.08),Vector3(side*4.73,y+2.55,z+0.86),SIGNAL,false)
		for j in 3:
			# This one section sits where the southwest road arrives in Cinder
			# and Twin Vesicles. Leave an actual opening and keep the adjacent
			# fence and its matching collision.
			if southwest_access and side<0.0 and j==2:
				continue
			var p := Vector3(side*(12.0+j*9.0),0,z)
			p.y = _surface(p.x,p.z) + 1.0
			if farlight and _farlight_wall(true,p.x,p.z,7.55,2.0,.84,SHELL):
				continue
			_box(Vector3(7.55,2.0,0.84),p,SHELL if village else PANEL)
			_box(Vector3(7.7,0.16,1.08),p+Vector3.UP,FRAME,false)
			for n in 2:
				_box(Vector3(0.39,2.33,1.06),p+Vector3((n-0.5)*6.8,0.16,0),FRAME,false)
		for j in 4:
			var p := Vector3(side*34.0,0,24.0-j*16.0)
			p.y = _surface(p.x,p.z)
			if j == 2:
				continue # Side gate.
			var wall_h := 1.52 if village else 2.4
			if farlight and _farlight_wall(false,p.z,p.x,11.4,wall_h,.63,SHELL):
				continue
			_box(Vector3(0.63,wall_h,11.4),p+Vector3.UP*wall_h*0.5,SHELL)
			_box(Vector3(0.92,0.14,11.7),p+Vector3.UP*wall_h,FRAME,false)
			_box(Vector3(0.21,0.31,0.71),p+Vector3.UP*(wall_h+0.15),SIGNAL,false)
	_box(Vector3(10.7,1.4,2.0),Vector3(0,y+5.43,z),PANEL)
	_box(Vector3(8.2,0.1,0.1),Vector3(0,y+5.8,z+1.02),SIGNAL,false)

func _chapel_gable() -> void:
	# The pitched enamel lintel is a small part of the village-wide
	# foundry palette. It sits on the old gate beam, never in the opening.
	var at := Vector3(0,_surface(0,38.0),38.0)
	for side: float in [-1.0,1.0]:
		var frame := Basis(Vector3.BACK,-side*.405)
		_box(Vector3(5.52,1.17,1.52),at+Vector3(side*2.53,7.065,-.24),PANEL,false,frame)
		_box(Vector3(5.56,.15,1.66),at+Vector3(side*2.53,7.72,-.24),HAZARD,false,frame)
		_box(Vector3(5.41,.14,1.70),at+Vector3(side*2.53,6.45,-.24),FRAME,false,frame)
		_box(Vector3(.42,1.86,.31),at+Vector3(side*4.75,6.36,.93),SERVICE,false)
	_box(Vector3(1.38,.67,1.78),at+Vector3(0,8.43,-.24),FRAME,false)
	_box(Vector3(.68,.71,.21),at+Vector3(0,7.75,.67),SIGNAL,false)

func _farlight_wall(horizontal: bool,center: float,axis: float,width: float,height: float,depth: float,finish: int) -> bool:
	var original := Vector2(center-width*.5,center+width*.5)
	var spans: Array[Vector2] = [original]
	for cut: Vector2 in FarlightArrival.approach_openings(horizontal,axis):
		var parts: Array[Vector2] = []
		for span: Vector2 in spans:
			if cut.x>=span.y or cut.y<=span.x:
				parts.append(span)
			else:
				if cut.x-span.x>.45:
					parts.append(Vector2(span.x,cut.x))
				if span.y-cut.y>.45:
					parts.append(Vector2(cut.y,span.y))
		spans = parts
	if spans==[original]:
		return false
	for span: Vector2 in spans:
		var middle := (span.x+span.y)*.5
		var length := span.y-span.x
		var x := middle if horizontal else axis
		var z := axis if horizontal else middle
		var base := Vector3(x,_surface(x,z),z)
		var wall_size := Vector3(length,height,depth) if horizontal else Vector3(depth,height,length)
		var cap_size := Vector3(length,.15,depth+.25) if horizontal else Vector3(depth+.25,.15,length)
		_box(wall_size,base+Vector3.UP*height*.5,finish)
		_box(cap_size,base+Vector3.UP*height,FRAME,false)
	return true

func _bay(anchor: Vector3, extent: Vector2, h: float, use: String, entry_side: float, through: bool,
		foundation := false) -> void:
	var a := anchor
	a.y = _surface(a.x,a.z) + 0.16
	var w := extent.x
	var d := extent.y
	_box(Vector3(w,0.36,d),a+Vector3.DOWN*0.12,DECK)
	if foundation:
		_slope_footings(a,w,d,a.y-.30)
	_box(Vector3(w+0.6,0.34,d+0.42),a+Vector3.UP*h,SHELL)
	_roof_guards.append([Vector3(w+0.6,3.10,d+0.42),a+Vector3.UP*(h+1.75)])
	_box(Vector3(w+0.55,0.24,0.55),a+Vector3(0,h+0.23,d*0.5),FRAME,false)
	for i in 3:
		var x := (i-1)*w*0.31
		_box(Vector3(w*0.18,0.38,d*0.71),a+Vector3(x,h+0.30,0),PANEL)
		_box(Vector3(w*0.08,0.052,d*0.62),a+Vector3(x,h+0.51,0),SERVICE,false)
	if h >= 6.65:
		# Approved access from the span: a broad rooftop platform with a
		# break in the rail rather than a decorative ledge to phase through.
		var near_side := -signf(a.x)
		_box(Vector3(3.2,0.34,2.7),a+Vector3(near_side*(w*0.5+1.05),h, d*0.5),DECK)
		_roof_guards.append([Vector3(3.2,3.10,2.7),a+Vector3(near_side*(w*0.5+1.05),h+1.75,d*0.5)])
		_box(Vector3(w,0.7,0.16),a+Vector3(0,h+0.52,-d*0.48),FRAME)
		_box(Vector3(0.16,0.7,d*0.91),a+Vector3(-near_side*w*0.48,h+0.52,0),FRAME)
		_box(Vector3(1.65,0.76,2.16),a+Vector3(-near_side*w*0.30,h+0.55,-d*0.20),SERVICE)
	# Front and back interleave solid headers and genuinely open doors.
	for face: float in [-1,1]:
		var opening := 4.25 if face > 0 or through else 0.0
		var end_width := (w-opening)*0.5
		for side: float in [-1,1]:
			_box(Vector3(end_width,h,0.35),a+Vector3(side*(opening+end_width)*0.5,h*0.5,face*d*0.5),PANEL)
			if opening > 0.0:
				_box(Vector3(0.28,3.0,0.36),a+Vector3(side*(opening*0.5+0.15),1.5,face*(d*0.5+0.21)),FRAME,false)
				_box(Vector3(0.07,2.0,0.05),a+Vector3(side*(opening*0.5+0.13),1.68,face*(d*0.5+0.42)),SIGNAL,false)
		if opening > 0.0:
			_box(Vector3(opening,h-3.0,0.35),a+Vector3(0,(h+3.0)*0.5,face*d*0.5),SHELL)
			_box(Vector3(3.6,0.08,1.2),a+Vector3(0,0.06,face*(d*0.5+0.49)),HAZARD,false)
	# Lane-facing service cutout affords short routes across the compound.
	for side: float in [-1,1]:
		var edge := side*w*0.5
		if side == entry_side:
			_box(Vector3(0.37,h,d*0.35),a+Vector3(edge,h*0.5,-d*0.325),SHELL)
			_box(Vector3(0.37,h,d*0.35),a+Vector3(edge,h*0.5,d*0.325),SHELL)
			_box(Vector3(0.37,h-2.65,d*0.3),a+Vector3(edge,(h+2.65)*0.5,0),PANEL)
		else:
			_box(Vector3(0.37,h,d),a+Vector3(edge,h*0.5,0),SHELL)
			for k in 4:
				_box(Vector3(0.28,h+0.16,0.26),a+Vector3(edge+side*0.26,h*0.5,(k-1.5)*d/4),FRAME,false)
	# Ceiling utility, route paint and outfitted service stations.
	_box(Vector3(0.28,0.24,d-1.0),a+Vector3(0,h-0.20,0),CABLE,false)
	for i in 4:
		_box(Vector3(1.6,0.07,0.27),a+Vector3(0,h-0.35,(i-1.5)*d/4),SIGNAL,false)
		_box(Vector3(0.14,0.035,1.10),a+Vector3(1.5,0.08,(i-1.5)*d/4),HAZARD,false)
	_bench(a+Vector3(-w*0.5+1.85,0,0.0),3.14)
	_cargo(a+Vector3(w*0.5-1.45,0,-d*0.28),Vector3(1.42,1.0,1.62),SERVICE)
	_cargo(a+Vector3(w*0.5-1.53,0,d*0.24),Vector3(1.5,1.25,1.1),PANEL)
	_cylinder(Vector3(0.30,0.87,0.30),a+Vector3(-w*0.5+1.3,0.44,d*0.24),SERVICE)
	_box(Vector3(0.46,1.31,0.80),a+Vector3(w*0.5-0.55,1.30,-d*0.38),FRAME,false)
	_box(Vector3(0.07,0.37,0.66),a+Vector3(w*0.5-0.82,1.54,-d*0.38),SIGNAL,false)
	if _oxide_chapel:
		# Thin fired-clay fascias sit on the original eave faces. Tie all
		# four different buildings to the gate without adding roof geometry
		# above the player's walkable plane or covering any entrance.
		for face: float in [-1.0,1.0]:
			_box(Vector3(w+.48,.44,.23),a+Vector3(0,h-.08,face*(d*.5+.24)),SERVICE,false)
			_box(Vector3(w+.43,.067,.12),a+Vector3(0,h-.32,face*(d*.5+.21)),HAZARD,false)
		for side: float in [-1.0,1.0]:
			_box(Vector3(.14,.44,d+.54),a+Vector3(side*(w*.5+.30),h-.08,0),SERVICE,false)
	# High-frequency trim doesn't get a collider. Full-height walls and cargo do.
	for i in 5:
		_box(Vector3(w*0.09,0.20,0.07),a+Vector3((i-2)*w*0.14,1.82,d*0.5+0.21),FRAME,false)

func _market(a: Vector3, variant: int, village: bool) -> void:
	var p := a
	p.y = _surface(p.x,p.z)
	var names := ["SPORE TEA","OXYGEN / EXCHANGE","SPOOL REPAIR"] if village else ["SALVAGE","SCRAP SORT","CHECK IN"]
	for i in 3:
		var v := p + Vector3((i-1)*4.0,0,i%2*1.2)
		_bench(v,0.0)
		for side: float in [-1,1]:
			_box(Vector3(0.13,2.8,0.13),v+Vector3(side*1.58,1.4,-0.87),FRAME)
		_box(Vector3(3.50,0.17,2.5),v+Vector3(0,2.82,-0.22),SERVICE if (i+variant)%2 == 0 else PANEL)
		_box(Vector3(3.28,0.13,0.08),v+Vector3(0,2.65,0.93),SIGNAL,false)

func _bench(a: Vector3, yaw: float) -> void:
	var basis := Basis(Vector3.UP,yaw)
	_box(Vector3(2.85,0.12,1.22),a+basis*Vector3(0,1.03,0),DECK,true,basis)
	for side: float in [-1,1]:
		_box(Vector3(0.16,0.97,0.94),a+basis*Vector3(side*1.19,0.49,0),FRAME,true,basis)
	_box(Vector3(1.0,0.19,0.49),a+basis*Vector3(-0.59,1.17,-0.05),SERVICE,false,basis)
	_box(Vector3(0.57,0.47,0.12),a+basis*Vector3(0.76,1.33,-0.33),FRAME,false,basis)
	_box(Vector3(0.51,0.36,0.04),a+basis*Vector3(0.76,1.36,-0.25),SIGNAL,false,basis)

func _utility(a: Vector3, variant: int) -> void:
	var p := a
	p.y = _surface(p.x,p.z)
	_box(Vector3(9.2,0.35,4.3),p+Vector3.DOWN*0.04,DECK)
	for i in 3:
		var v := p+Vector3((i-1)*2.6,0,0)
		_cylinder(Vector3(0.85,2.66,0.85),v+Vector3.UP*1.41,SERVICE if (i+variant)%2==0 else PANEL)
		for band: float in [0.38,1.39,2.48]:
			_cylinder(Vector3(0.9,0.15,0.9),v+Vector3.UP*band,FRAME,false)
		_box(Vector3(0.35,0.59,0.12),v+Vector3(0,1.53,0.83),SIGNAL,false)
		_pipe(v+Vector3.UP*2.68,v+Vector3(0,3.6,-1.15),0.18,CABLE,false)
	_pipe(p+Vector3(-4.6,3.6,-1.15),p+Vector3(4.6,3.6,-1.15),0.18,CABLE,false)
	_box(Vector3(8.8,0.27,0.32),p+Vector3(0,0.16,1.95),HAZARD,false)

func _supply_yard(a: Vector3, variant: int) -> void:
	var p := a
	p.y = _surface(p.x,p.z)
	for i in 5:
		var v := p+Vector3((i-2)*2.6,0,(i%2)*1.3)
		var size := Vector3(1.68,0.85+(i%3)*0.37,1.4)
		_cargo(v,size,PANEL if (i+variant)%2==0 else SERVICE)
		if i % 2 == 1:
			_cargo(v+Vector3(0,size.y,0),Vector3(1.44,0.72,1.25),SHELL)
	_box(Vector3(12.2,0.11,3.85),p+Vector3(0,0.058,0.61),DECK,false)

func _landmark(a: Vector3, variant: int, village: bool) -> void:
	var p := a
	p.y = _surface(p.x,p.z)
	match variant:
		0: # Communications station: harmonic loop perched over the control blocks.
			for side: float in [-1,1]:
				_pipe(p+Vector3(side*4.6,0,-2.6),p+Vector3(side*3.1,13,-2.6),0.51,FRAME,true)
				_pipe(p+Vector3(side*2.8,0,2.9),p+Vector3(side*3.1,13,-2.6),0.32,FRAME,true)
				_pipe(p+Vector3(side*4.9,4,-2.6),p+Vector3(-side*3.2,11.4,-2.6),0.18,CABLE,false)
			var hinge := p+Vector3(0,13.8,-2.6)
			_box(Vector3(7.5,0.6,1.15),hinge+Vector3.DOWN*1.17,FRAME)
			_rotor(hinge,3.1,true)
		1: # Reclamation plant: bundled vents and the largest stack of the trio.
			for i in 3:
				var v := p+Vector3((i-1)*3.4,0,-1.8+i%2*4.0)
				var h := 12.8 + (i%2)*4.5
				_cylinder(Vector3(1.65,h,1.65),v+Vector3.UP*h*0.5,FRAME,true)
				_cylinder(Vector3(1.83,0.45,1.83),v+Vector3.UP*(h-0.28),HAZARD,false)
				if _oxide_chapel:
					# Painted jackets leave the original, solid pressure tube
					# in place. Each flue gains a narrow matching eave collar.
					_cylinder(Vector3(1.71,h*.71,1.71),v+Vector3.UP*(h*.44),PANEL,false)
					_cylinder(Vector3(1.87,.22,1.87),v+Vector3.UP*(h*.81),SERVICE,false)
				for j in 8:
					var theta := TAU*float(j)/8
					_box(Vector3(0.14,1.14,0.12),v+Vector3(cos(theta)*1.62,h-1.18,sin(theta)*1.62),SIGNAL,false)
				_pipe(v+Vector3.UP*3.0,p+Vector3(0,3.0,-4.8),0.28,CABLE,false)
		_: # Salvage crane: an offset gantry and a suspended glow-cell.
			_box(Vector3(2.65,12.4,2.7),p+Vector3(-4.8,6.2,0),PANEL)
			_box(Vector3(15.5,0.78,2.1),p+Vector3(0.25,12.5,0),FRAME)
			_pipe(p+Vector3(-4.8,10.3,0),p+Vector3(6.8,13.14,0),0.26,CABLE,false)
			_pipe(p+Vector3(5.6,12.48,0),p+Vector3(5.6,8.05,0),0.10,FRAME,false)
			_rotor(p+Vector3(5.6,7.0,0),1.41,false)
	_box(Vector3(10.5,LANDMARK_DECK_THICKNESS,LANDMARK_DECK_DEPTH),p+Vector3.UP*LANDMARK_DECK_OFFSET,DECK)
	if _oxide_chapel:
		_slope_footings(p,10.5,7.8,p.y-.23)

func _slope_footings(anchor: Vector3, width: float, depth: float, underside: float) -> void:
	# Preserve the existing deck level and the passable space below it.
	# Corner sockets sit outside the central approach. Sample the actual
	# triangle terrain for each footprint so supports do not hang too.
	const PAD := .94
	for side: float in [-1.0,1.0]:
		for end: float in [-1.0,1.0]:
			var point := Vector2(anchor.x+side*width*.37,anchor.z+end*depth*.38)
			if not _oxide_chapel:
				# Move inward along the side of the same floor when the
				# nominal corner touches the site cross lane.
				var chosen := Vector2.INF
				for inset: float in [0.0,.75,1.50,2.25,3.0]:
					var probe := point-Vector2(0.0,inset*end)
					if _safe_foundation_pad(probe,PAD*.5):
						chosen = probe
						break
				if not chosen.is_finite():
					continue
				point = chosen
			var ground: float = _geometry_height.call(point)
			if underside-ground<.55:
				continue
			var lowest := ground
			for x: float in [-1.0,1.0]:
				for z: float in [-1.0,1.0]:
					lowest = minf(lowest,_geometry_height.call(point+Vector2(x,z)*PAD*.5))
			var foot := lowest-.20
			var top := underside+.055
			var height := top-foot
			_foundation_box(Vector3(.56,height,.56),Vector3(point.x,foot+height*.5,point.y),FRAME)
			_foundation_box(Vector3(PAD,.24,PAD),Vector3(point.x,top-.12,point.y),SERVICE)
			# A sloped shoulder can bury the uphill face of the footing.
			# This solid plinth reaches below the lowest corner by design.
			var plinth := ground+.18-foot
			_foundation_box(Vector3(PAD,plinth,PAD),Vector3(point.x,foot+plinth*.5,point.y),FRAME)

func _safe_foundation_pad(p: Vector2, half: float) -> bool:
	# The two authored yard lanes have no collision of their own.
	if absf(p.x)<3.2+half+.15 or (absf(p.x)<33.0 and absf(p.y-1.0)<3.75+half+.15):
		return false
	if _road_clearance.is_valid():
		for x: float in [-1.0,0.0,1.0]:
			for z: float in [-1.0,0.0,1.0]:
				if _road_clearance.call(p+Vector2(x,z)*(half+.08)):
					return false
	return true

func _foundation_box(size: Vector3, at: Vector3, category: int) -> void:
	_box(size,at,category,false)
	_foundation_boxes.append([size,at])

func _upper_route(variant: int, meet_reclamation_deck: bool) -> void:
	# One continuous route from the yard into a second-floor crossing. Ramps
	# and all real guardrails are solid; their edges and stripe inserts are not.
	var base := _surface(0,-9)
	var h := base + 6.75
	var crossing := Vector3(0,h,-9)
	_box(Vector3(38,0.32,4.0),crossing,DECK)
	for x: float in [-16,-7.2,7.3,16]:
		var foot := Vector3(x,_surface(x,-9),-9)
		_pipe(foot,Vector3(x,h,-9),0.42,FRAME,true)
		_pipe(foot+Vector3(2,3.1,0),Vector3(x,h,-9),0.15,CABLE,false)
	var north_breaks := [Vector2(3.40,6.60)]
	if variant == 0:
		north_breaks.append(Vector2(13.7,17.06))
	elif variant == 1:
		north_breaks.push_front(Vector2(-14.88,-11.52))
	_span_edge(crossing,-1.0,north_breaks)
	_span_edge(crossing,1.0,[Vector2(-6.53,-3.47)])
	for side: float in [-1,1]:
		for i in 11:
			_box(Vector3(1.0,0.04,0.10),crossing+Vector3((i-5)*3.1,0.186,side*1.60),SIGNAL,false)
	for side: float in [-1,1]:
		_box(Vector3(0.15,0.88,4.0),crossing+Vector3(side*18.96,0.58,0),FRAME)
	# Near ramp from south; opposite ramp and landing let the player descend
	# without reversing. Keep a full-height clear corridor below the bridge.
	var start := Vector3(-5.0,_surface(-5.0,10)-0.15,10)
	var end := Vector3(-5.0,h,-7)
	_ramp(start,end,2.95)
	# Opposite ramp runs clear of the control bay and utility yard.
	start = Vector3(5.0,h,-11)
	end = Vector3(5.0,_surface(5,-30)-0.15,-30)
	if meet_reclamation_deck:
		# Twin Vesicles' uphill deck extends into the old ground-aligned
		# ramp, leaving its solid 0.75 m face across the only exit.
		var deck_edge_z := LANDMARK_Z + LANDMARK_DECK_DEPTH*.5
		var deck_top := _surface(0.0,LANDMARK_Z)+LANDMARK_DECK_OFFSET+LANDMARK_DECK_THICKNESS*.5
		var grade := (deck_top-start.y)/absf(deck_edge_z-start.z)
		# Convert the ramp's normal half-thickness to a vertical offset
		# so the two walking surfaces meet, not their center planes.
		end = Vector3(5.0,deck_top-ROUTE_RAMP_THICKNESS*.5*sqrt(1.0+grade*grade),deck_edge_z)
	_ramp(start,end,3.03)
	if variant != 2:
		var x := 15.38 if variant == 0 else -13.2
		_box(Vector3(3.3,0.32,4.4),Vector3(x,h,-11.1),DECK)
		# This spur leads outside onto a bay roof; the upper circulation
		# deck itself stays usable by guards and players.
		_roof_guards.append([Vector3(3.3,3.1,2.25),Vector3(x,h+1.72,-12.2)])
		for side: float in [-1,1]:
			_box(Vector3(0.11,0.56,3.7),Vector3(x+side*1.55,h+0.42,-11.36),FRAME)

func _span_edge(crossing: Vector3, side: float, openings: Array) -> void:
	var cursor := -18.96
	var breaks := openings.duplicate()
	breaks.append(Vector2(18.96,18.96))
	for gap: Vector2 in breaks:
		var width := gap.x-cursor
		var pos := crossing+Vector3((cursor+gap.x)*0.5,0,side*1.90)
		_box(Vector3(width,0.87,0.15),pos+Vector3.UP*0.58,PANEL)
		_box(Vector3(width,0.09,0.14),pos+Vector3.UP*1.055,HAZARD,false)
		cursor = gap.y

func _ramp(a: Vector3, b: Vector3, width: float) -> void:
	var delta := b-a
	var z := delta.normalized()
	var x := Vector3.UP.cross(z).normalized()
	var y := z.cross(x).normalized()
	var basis := Basis(x,y,z)
	var length := delta.length()
	_box(Vector3(width,ROUTE_RAMP_THICKNESS,length+0.15),a.lerp(b,0.5),DECK,true,basis)
	for side: float in [-1,1]:
		_box(Vector3(0.10,0.63,length),a.lerp(b,0.5)+x*side*(width*0.5-0.05)+y*0.37,PANEL,true,basis)
	for i in 6:
		_box(Vector3(width*0.92,0.025,0.12),a.lerp(b,(i+1)/7.0)+y*0.129,HAZARD,false,basis)

func _cargo(a: Vector3, size: Vector3, face: int) -> void:
	_box(size,a+Vector3.UP*size.y*0.5,face)
	for side: float in [-1,1]:
		_box(Vector3(0.10,0.07,size.z*1.02),a+Vector3(side*size.x*0.34,size.y+0.025,0),FRAME,false)
		_box(Vector3(0.10,size.y*0.95,0.04),a+Vector3(side*size.x*0.34,size.y*0.50,size.z*0.5+0.02),FRAME,false)
	_box(Vector3(size.x*0.19,size.y*0.18,0.04),a+Vector3(0,size.y*0.56,size.z*0.5+0.02),SIGNAL,false)

class Servo extends Node3D:
	var vertical: bool
	var speed: float
	func _ready() -> void:
		# Settlement rotation is entirely cosmetic; no per-frame physics or probes.
		rotation.y = position.x * 1.07
	func _process(delta: float) -> void:
		if vertical:
			rotation.z = fposmod(rotation.z+delta*speed,TAU)
		else:
			rotation.y = fposmod(rotation.y+delta*speed,TAU)

func _rotor(p: Vector3, radius: float, vertical: bool) -> void:
	var carrier := Servo.new()
	carrier.name = "LiveMachinery"
	carrier.position = p
	carrier.vertical = vertical
	carrier.speed = 0.45 if vertical else 1.22
	_place.add_child(carrier)
	var antenna: Array = []
	var lights: Array = []
	for i in 12:
		var theta := TAU*float(i)/12.0
		var at := Vector3(cos(theta)*radius,sin(theta)*radius,0) if vertical else Vector3(cos(theta)*radius,0,sin(theta)*radius)
		var axis := Vector3.BACK if vertical else Vector3.UP
		var sign_angle := theta if vertical else -theta
		antenna.append(Transform3D(Basis(axis,sign_angle) * Basis.from_scale(Vector3(radius*0.09,radius*0.56 if vertical else radius*0.09,radius*0.09 if vertical else radius*0.56)),at))
		if i%3 == 0:
			lights.append(Transform3D(Basis.from_scale(Vector3.ONE*radius*0.15),at*(1.065)))
	_batch(carrier,"RotorFrame",_mesh(false,FRAME),antenna)
	_batch(carrier,"RotorIndicator",_mesh(false,SIGNAL),lights)

func _surface(x: float, z: float) -> float:
	return _height.call(Vector2(x,z))

func _box(size: Vector3, at: Vector3, category: int, solid: bool = true, basis: Basis = Basis.IDENTITY) -> void:
	_boxes[category].append(Transform3D(basis * Basis.from_scale(size),at))
	if solid:
		_colliders.append([false,size,Transform3D(basis,at)])

func _cylinder(size: Vector3, at: Vector3, category: int, solid: bool = true, basis: Basis = Basis.IDENTITY) -> void:
	_rounds[category].append(Transform3D(basis * Basis.from_scale(Vector3(size.x*2,size.y,size.z*2)),at))
	if solid:
		_colliders.append([true,size,Transform3D(basis,at)])

func _pipe(a: Vector3, b: Vector3, radius: float, category: int, solid: bool) -> void:
	var delta := b-a
	var basis := Basis(Quaternion(Vector3.UP,delta.normalized()))
	_cylinder(Vector3(radius,delta.length(),radius),a.lerp(b,0.5),category,solid,basis)

func _sign(at: Vector3, title: String, pixel_size: float, safe_area: Vector2) -> void:
	var label := Label3D.new()
	label.text = title
	label.position = at
	label.pixel_size = pixel_size
	label.font_size = 30 if title.length() > 18 else 34
	label.outline_size = 8
	label.modulate = Color("#fff3df")
	label.no_depth_test = false
	SignFit.fit(label,safe_area)
	_place.add_child(label)

func _mesh(cylinder: bool, category: int) -> Mesh:
	# Share meshes and palettes across all loaded locations; use one of five
	# tint buckets instead of producing unique material state each instance.
	var tint_key := _tint.to_html(false) if category == SIGNAL else "-"
	var oxide := _oxide_chapel and FOUNDRY_PALETTE.has(category)
	var paint_slot: int = VILLAGE_PAINT_SLOTS.get(category,-1)
	var finish_key := "chapel" if oxide else (_paint_key if paint_slot >= 0 else "")
	var key := "%s/%d/%s/%s" % [cylinder,category,tint_key,finish_key]
	if _materials.has(key):
		return _materials[key]
	var mesh: PrimitiveMesh
	if cylinder:
		var barrel := CylinderMesh.new()
		barrel.radial_segments = 12
		barrel.rings = 1
		barrel.height = 1.0
		mesh = barrel
	else:
		mesh = BoxMesh.new()
	if category == SIGNAL:
		var shader := Shader.new()
		shader.code = INDICATOR_CODE
		var lamp := ShaderMaterial.new()
		lamp.shader = shader
		lamp.set_shader_parameter("lamp_color",_tint.lightened(0.23))
		mesh.material = lamp
	else:
		var material := StandardMaterial3D.new()
		material.albedo_color = BASE_FINISH[category]
		if oxide:
			material.albedo_color = FOUNDRY_PALETTE[category]
		elif paint_slot>=0 and not _paint_key.is_empty():
			material.albedo_color = VILLAGE_PAINT[_paint_key][paint_slot]
		material.roughness = 0.69
		material.metallic = 0.22
		mesh.material = material
	_materials[key] = mesh
	return mesh

func _batch(parent: Node3D, title: String, mesh: Mesh, poses: Array) -> void:
	if poses.is_empty():
		return
	var batch := MultiMesh.new()
	batch.transform_format = MultiMesh.TRANSFORM_3D
	batch.mesh = mesh
	batch.instance_count = poses.size()
	for i in poses.size():
		batch.set_instance_transform(i,poses[i])
	var instance := MultiMeshInstance3D.new()
	instance.name = title
	instance.multimesh = batch
	instance.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	parent.add_child(instance)

func _visibility() -> void:
	for i in 8:
		_batch(_place,"Cladding%02d"%i,_mesh(false,i),_boxes[i])
		if not _rounds[i].is_empty():
			_batch(_place,"Equipment%02d"%i,_mesh(true,i),_rounds[i])
	var body := StaticBody3D.new()
	body.name = "FrontierCollision"
	body.collision_layer = 1
	body.collision_mask = 0
	_place.add_child(body)
	for item: Array in _colliders:
		var size: Vector3 = item[1]
		var shape: Shape3D
		if item[0]:
			var barrel := CylinderShape3D.new()
			barrel.height = size.y
			barrel.radius = size.x
			shape = barrel
		else:
			var box := BoxShape3D.new()
			box.size = size
			shape = box
		var collider := CollisionShape3D.new()
		collider.shape = shape
		collider.transform = item[2]
		body.add_child(collider)
	if not _foundation_boxes.is_empty():
		var foundation := StaticBody3D.new()
		foundation.name = "ChapelFoundations" if _oxide_chapel else "OutpostFoundations"
		foundation.collision_layer = 1
		foundation.collision_mask = 0
		for item: Array in _foundation_boxes:
			var solid := CollisionShape3D.new()
			var box := BoxShape3D.new()
			box.size = item[0]
			solid.shape = box
			solid.position = item[1]
			foundation.add_child(solid)
		_place.add_child(foundation)
	if not _roof_guards.is_empty():
		var exclusion := StaticBody3D.new()
		exclusion.name = "FrontierGuardRoofBounds"
		exclusion.collision_layer = ROOF_GUARD_MASK
		exclusion.collision_mask = 0
		for item: Array in _roof_guards:
			var bounds := BoxShape3D.new()
			bounds.size = item[0]
			var shape := CollisionShape3D.new()
			shape.shape = bounds
			shape.position = item[1]
			exclusion.add_child(shape)
		_place.add_child(exclusion)
