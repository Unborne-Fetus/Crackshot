extends RefCounted
const CitizenMotion := preload("res://scripts/frontier_citizen_motion.gd")
const SignFit := preload("res://scripts/physical_sign_fit.gd")
const SURFACES := preload("res://scripts/surface_catalog.gd")
const FIELD_FINISH := preload("res://shaders/field_surfaces.gdshader")
# Material type, architectural seam weight, atlas mix and tiles/metre.
const STRUCTURAL_FINISHES := {
	&"deck": [&"streaked_slabs",4,.35,.66,.48],
	&"footing": [&"galvanized",0,.12,.60,.82],
	&"ramp": [&"milled_steel",0,.18,.60,.76],
	&"post": [&"meridian_oxide",0,.10,.55,.83],
	&"roof": [&"chipped_enamel",0,.38,.60,.56],
	&"wall": [&"meridian_enamel",0,.32,.55,.65],
	&"plaque": [&"meridian_steel",0,.10,.40,.72],
}
# Local repair materials on the existing destination-sign architecture.
# Structural parts stay at the same coordinates and use the shared field
# shader; paint is broad enough to read independently of the close atlas.
# [deck paint, back wall paint, structural post paint, deck, wall, canopy atlas]
const SITE_FINISHES := {
	"coppercross": [Color("#766255"),Color("#896252"),Color("#594541"),&"rose_ash_terrazite",&"patinated_bronze",&"chipped_enamel"],
	"lantern": [Color("#586e68"),Color("#5b8175"),Color("#41534b"),&"cobble_dry",&"painted_wood",&"slate_shingles"],
	"rainwell": [Color("#677257"),Color("#527c65"),Color("#485e48"),&"cobble_mossed",&"celadon_enamel_tile",&"verdigris_copper"],
	"mossbell": [Color("#77745a"),Color("#80734e"),Color("#575941"),&"streaked_slabs",&"knotty_timber",&"dry_thatch"],
	"windlace": [Color("#5c6e82"),Color("#506f90"),Color("#40596e"),&"concrete",&"meridian_enamel",&"weld_tint_steel"],
	"brasswater": [Color("#786959"),Color("#846b55"),Color("#604e44"),&"road_aggregate",&"cracked_iron_clay",&"patinated_bronze"],
	"stoneweft": [Color("#6d6375"),Color("#806c88"),Color("#584b60"),&"veined_stone",&"milled_steel",&"slate_shingles"],
}
const DIALOGUE_SIGN_AREA := Vector2(5.96,.80)
const ARRIVAL_SIGN_AREA := Vector2(5.36,1.32)
## Windows frontier settlements. World coordinates stay on the legacy atlas grid.
## A site belongs to exactly one terrain chunk and leaves with that chunk.

const SITES := [
	{"id":"coppercross","name":"Coppercross Relay","position":Vector2(6450,3000),"description":"A free radio station and survey post.","role":"Relay Keeper","dialogue":"If a radio is working out here, someone worked to keep it that way.","accent":Color("#e8ad59"),"canopy":Color("#784934")},
	{"id":"lantern","name":"Lantern Rest","position":Vector2(-6250,8900),"description":"An independent waystation on the western trail.","role":"Waystation Host","dialogue":"If you need a place to catch your breath, the lamp stays lit.","accent":Color("#80c2ad"),"canopy":Color("#395f54")},
	{"id":"rainwell","name":"Rainwell Cooperative","position":Vector2(700,12000),"description":"An off-grid greenhouse and water cooperative.","role":"Water Tender","dialogue":"We share the well. Leave a little for whoever rides up after you.","accent":Color("#a5c975"),"canopy":Color("#587444")},
	{"id":"mossbell","name":"Mossbell Exchange","position":Vector2(-8167,5150),"description":"A small seed and salvage exchange on the west shelf.","role":"Seed Broker","dialogue":"Bring back a seed, not a flower. We can grow the rest here.","accent":Color("#b9ca65"),"canopy":Color("#4d5d37")},
	{"id":"windlace","name":"Windlace Observatory","position":Vector2(9369,5150),"description":"Independent observers track the weather on the eastern shelf.","role":"Wind Watcher","dialogue":"Watch the vanes. When they stop, the gust is already on its way.","accent":Color("#8cc8dd"),"canopy":Color("#395366")},
	{"id":"brasswater","name":"Brasswater Shelter","position":Vector2(8821,-3481),"description":"A tiny rain shelter on the southeastern rim.","role":"Shelter Host","dialogue":"Hang your coat on the warm side. The rain comes in sideways.","accent":Color("#d69e72"),"canopy":Color("#6a5142")},
	{"id":"stoneweft","name":"Stoneweft Camp","position":Vector2(-1317,13096),"description":"A northern camp that shares fuel and spare tools.","role":"Camp Machinist","dialogue":"Most things are only one good repair away from lasting another year.","accent":Color("#c1a0dd"),"canopy":Color("#534662")},
]
# Directions are settlement-local (+Z toward the deck's south face).
# These five approaches physically blocked ordinary walking in the streamed basin.
const REPAIRED_APPROACHES := {
	"coppercross": [Vector2.RIGHT],
	"lantern": [Vector2.UP,Vector2.LEFT],
	"rainwell": [Vector2.UP],
	"stoneweft": [Vector2.UP],
}
# [old face, flat corner landing in local x/z, surveyed shelf toe].
const SHELF_APPROACHES := {
	"coppercross": [Vector2.UP,Vector2(6.8,-8.25),Vector2(24.0,-14.0)],
	"rainwell": [Vector2.DOWN,Vector2(8.0,8.25),Vector2(24.5,10.2)],
}
const RADIUS := 34.0
const STEEL := Color("#596263")
const DARK := Color("#2a3738")
const LIGHT := Color("#ebe1c4")

static func sites() -> Array:
	return SITES.duplicate(true)

static func clears_foundation(at: Vector2) -> bool:
	for site: Dictionary in SITES:
		if at.distance_squared_to(site.position) < 32.0 * 32.0:
			return false
	return true

static func nearest_site(p: Vector2, radius: float = RADIUS) -> Dictionary:
	var best := radius * radius
	var result: Dictionary = {}
	for row: Dictionary in SITES:
		var center: Vector2 = row["position"]
		var distance := p.distance_squared_to(center)
		if distance < best:
			best = distance
			result = row
	return result.duplicate(true)

static func build_chunk(holder: Node3D, origin: Vector2, extent: Vector2, ground: Callable) -> void:
	var rect := Rect2(origin, extent)
	for row: Dictionary in SITES:
		var p: Vector2 = row["position"]
		if rect.has_point(p):
			load("res://scripts/friendly_frontier.gd").new()._build(holder, origin, ground, row)

# Shared immutable palette and primitive resources survive chunk eviction.
# Bound the variable-dimension cache; unique slopes need not remain resident.
const PRIMITIVE_CACHE_LIMIT := 192
static var _materials: Dictionary = {}
static var _box_meshes: Dictionary = {}
static var _capsule_meshes: Dictionary = {}

static func _box_geometry(size: Vector3) -> BoxMesh:
	if _box_meshes.has(size):
		return _box_meshes[size] as BoxMesh
	var shape := BoxMesh.new()
	shape.size = size
	if _box_meshes.size()<PRIMITIVE_CACHE_LIMIT:
		_box_meshes[size]=shape
	return shape

static func _capsule_geometry(radius: float,height: float) -> CapsuleMesh:
	var key := Vector2(radius,height)
	if _capsule_meshes.has(key):
		return _capsule_meshes[key] as CapsuleMesh
	var mesh := CapsuleMesh.new()
	mesh.radius = radius
	mesh.height = height
	mesh.radial_segments = 8
	mesh.rings = 3
	if _capsule_meshes.size()<PRIMITIVE_CACHE_LIMIT:
		_capsule_meshes[key]=mesh
	return mesh

func _build(holder: Node3D, origin: Vector2, ground: Callable, row: Dictionary) -> void:
	var p: Vector2 = row["position"]
	var h := float(ground.call(p))
	for corner: Vector2 in [Vector2(-11,-7),Vector2(11,-7),Vector2(-11,7),Vector2(11,7)]:
		h = maxf(h,float(ground.call(p+corner)))
	# Keep uncovered ground traversable, with a dry deck on legs and four approaches.
	var site := Node3D.new()
	site.name = row["id"]
	site.set_meta(&"frontier_site_id",row["id"])
	holder.add_child(site)
	site.position = Vector3(p.x-origin.x,h+0.45,origin.y-p.y)
	var accent: Color = row["accent"]
	var canopy: Color = row["canopy"]
	var finish: Array = SITE_FINISHES[row["id"]]
	_box(site,Vector3(0,-0.18,0),Vector3(22.5,0.35,14.5),finish[0],true,false,&"deck",finish[3])
	for x: float in [-10.5,10.5]:
		for z: float in [-6.6,6.6]:
			var base := float(ground.call(p+Vector2(x,-z))) - site.position.y
			var footing := _box(site,Vector3(x,base*0.5,z),Vector3(0.44,maxf(-base,0.45),0.44),DARK,true,false,&"footing")
			footing.set_meta(&"settlement_footing",true)
	for direction: Vector2 in [Vector2.UP,Vector2.DOWN,Vector2.LEFT,Vector2.RIGHT]:
		if row.id=="rainwell" and direction==Vector2.LEFT:
			_build_rainwell_west_switchback(site,p,ground)
			continue
		var shelf_route: Array = SHELF_APPROACHES.get(row.id,[])
		if not shelf_route.is_empty() and direction==shelf_route[0]:
			_fit_shelf_approach(site,p,shelf_route,ground)
			continue
		if direction in REPAIRED_APPROACHES.get(row.id,[]):
			_fit_grounded_ramp(site,p,direction,ground)
			continue
		var half_length := 7.1 if direction.x == 0.0 else 11.1
		var end_dist := half_length + 7.0
		var end_y := float(ground.call(p+Vector2(direction.x,-direction.y)*end_dist)) - site.position.y + 0.07
		var begin := Vector3(direction.x*half_length,0.0,direction.y*half_length)
		var end := Vector3(direction.x*end_dist,end_y,direction.y*end_dist)
		var ramp := _box(site,(begin+end)*0.5-Vector3(0,0.11,0),Vector3(2.8,0.23,begin.distance_to(end)+0.17),STEEL,true,false,&"ramp")
		ramp.look_at(ramp.global_position + (end-begin).normalized(),Vector3.UP)
	# Open-sided pavilion, signage readable on both approaches, plus local landmark.
	for x: float in [-7.0,-1.0]:
		for z: float in [-5.0,0.0]:
			_box(site,Vector3(x,1.5,z),Vector3(0.26,3.0,0.26),finish[2],true,false,&"post")
	_box(site,Vector3(-4,3,-2.5),Vector3(6.9,0.22,5.9),canopy,true,false,&"roof",finish[5])
	_box(site,Vector3(-4,1.1,-4.8),Vector3(6.2,2.2,0.18),finish[1],true,false,&"wall",finish[4])
	# The canopy name is now mounted to a shallow fascia under the front
	# roof edge, not suspended in the open pavilion.
	var fascia := _box(site,Vector3(-4,2.56,.39),Vector3(5.66,.66,.16),DARK)
	fascia.name = "PavilionFascia"
	var header := _label(site,Vector3(-4,2.56,.49),row["name"],accent,40,.012)
	header.name = "PavilionName"
	SignFit.fit(header,Vector2(5.34,.45))
	var dialogue_sign := _label(site,Vector3(-4,1.71,-4.68),row["dialogue"],LIGHT,25,0.0074)
	dialogue_sign.name = "PavilionMessage"
	# Wrap long lines at their intended size instead of shrinking the
	# single-line text to a scale that's unreadable from the public aisle.
	dialogue_sign.width = (DIALOGUE_SIGN_AREA.x-.40)/dialogue_sign.pixel_size
	dialogue_sign.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	dialogue_sign.line_spacing = 2.0
	SignFit.fit(dialogue_sign,DIALOGUE_SIGN_AREA)
	# The outward-facing plaque is centered and clear of its backplate.
	var front := _label(site,Vector3(0,2.1,-6.75),row["name"],accent,35,0.010)
	front.name = "ArrivalName"
	front.rotation.y = PI
	SignFit.fit(front,ARRIVAL_SIGN_AREA)
	_box(site,Vector3(0,2.1,-6.65),Vector3(5.6,1.6,0.15),DARK,false,false,&"plaque")
	_citizen(site,Vector3(-4.8,0,-1.7),row["role"],accent,canopy,row["dialogue"])
	_citizen(site,Vector3(6.0,0,3.5),"Free Settler",accent,DARK,"No patrols here. Just people keeping the lamps on.")
	match String(row["id"]):
		"coppercross":
			_box(site,Vector3(7,3,-3),Vector3(0.26,6,0.26),STEEL,true)
			for y: float in [4.8,5.8]:
				_box(site,Vector3(7,y,-3),Vector3(3,0.10,0.12),accent)
				_box(site,Vector3(7,y,-3),Vector3(0.12,0.10,2.2),STEEL)
		"lantern":
			for z: float in [-3.0,4.4]:
				var post := _box(site,Vector3(8.5,1.6,z),Vector3(0.17,3.2,0.17),DARK,true)
				post.set_meta(&"lantern_support",true)
				_box(site,Vector3(8.5,3,z),Vector3(0.55,0.6,0.55),accent,false,true)
		"rainwell":
			for x: float in [4.4,7.8]:
				_box(site,Vector3(x,0.45,-3.1),Vector3(2.2,0.9,4.2),STEEL,true)
				for z: float in [-4.4,-3.0,-1.7]:
					_capsule(site,Vector3(x,1.05,z),0.38,0.68,accent)
		"mossbell":
			for z: float in [-5.0,-2.2,.6]:
				_box(site,Vector3(6.7,.36,z),Vector3(3.3,.72,1.45),DARK,true)
				for x: float in [5.6,6.7,7.8]:
					_capsule(site,Vector3(x,.92,z),.22,.68,accent)
		"windlace":
			_box(site,Vector3(7.3,2.1,-3.5),Vector3(.32,4.2,.32),STEEL,true)
			for i in 3:
				var vane := _box(site,Vector3(7.3,3.3+.62*i,-3.5),Vector3(2.8,.16,.65),accent)
				vane.rotation.y=float(i)*.84
		"brasswater":
			for x: float in [4.1,8.9]:
				_box(site,Vector3(x,1.4,-4.7),Vector3(.22,2.8,.22),STEEL,true)
			var awning := _box(site,Vector3(6.5,2.8,-3.5),Vector3(5.1,.27,4.5),canopy,true)
			awning.name = "BrasswaterAwning"
			awning.rotation.x = -.14
			_box(site,Vector3(6.5,.30,-4.7),Vector3(4.2,.60,.85),STEEL,true)
		"stoneweft":
			_box(site,Vector3(6.4,.49,-3.9),Vector3(3.8,.98,1.55),STEEL,true)
			_box(site,Vector3(7.9,1.12,-4.12),Vector3(.72,.29,.70),accent)
			for x: float in [5.7,6.45,7.2]:
				_box(site,Vector3(x,1.08,-4.0),Vector3(.17,.20,.80),DARK)
	for x: float in [-9.0,9.0]:
		_box(site,Vector3(x,0.10,5.9),Vector3(2.0,0.2,0.14),accent)

func _build_rainwell_west_switchback(site: Node3D,origin: Vector2,ground: Callable) -> void:
	const TOP := -.005
	const THICKNESS := .27
	const HALF_LANDING := 1.7
	# Three parallel flights on the existing west shoulder, rather than a
	# long exposed ramp across the gully. Each 180-degree turn has a level
	# landing at its true finished height.
	var deck := Vector3(-9.4,TOP,5.35)
	var upper := Vector3(-13.70,TOP,deck.z)
	var lower := Vector3(-22.30,0.,-10.50)
	lower.y = float(ground.call(origin+Vector2(lower.x,-lower.z)))-site.position.y-.07
	var first_run := 16.60-HALF_LANDING*2.0
	var second_run := 17.70-HALF_LANDING*2.0
	var third_run := 16.95-HALF_LANDING
	var sum := first_run+second_run+third_run
	var y1 := lerpf(TOP,lower.y,first_run/sum)
	var y2 := lerpf(TOP,lower.y,(first_run+second_run)/sum)
	var a := Vector3(upper.x,y1,-11.25)
	var b := Vector3(-18.0,y1,a.z)
	var c := Vector3(b.x,y2,6.45)
	var d := Vector3(lower.x,y2,c.z)
	var steps := PackedVector3Array([deck,upper,a,b,c,d,lower])
	_box(site,Vector3(-12.81,TOP-THICKNESS*.5,upper.z),Vector3(5.18,THICKNESS,3.4),DARK,true).name = "WestSwitchbackEntry"
	for y: float in [.47,.88]:
		_box(site,Vector3(-13.26,TOP+y,upper.z+1.64),Vector3(4.18,.11,.12),DARK,true)
		_box(site,upper+Vector3(-1.64,y,0),Vector3(.12,.11,3.38),DARK,true)
	for i in [2,4]:
		var p := steps[i]
		var q := steps[i+1]
		var medial := p.lerp(q,.5)
		var width := absf(p.x-q.x)
		_box(site,medial-Vector3.UP*THICKNESS*.5,Vector3(width+3.4,THICKNESS,3.4),DARK,true).name = "WestSwitchbackTurn"
		for y: float in [.47,.88]:
			_box(site,medial+Vector3(0.,y,signf(p.z)*1.64),Vector3(width+3.38,.11,.12),DARK,true)
			_box(site,medial+Vector3(0.,y,-signf(p.z)*1.64),Vector3(width-2.82,.11,.12),DARK,true)
			_box(site,p+Vector3(1.64,y,0.),Vector3(.12,.11,3.38),DARK,true)
			_box(site,q+Vector3(-1.64,y,0.),Vector3(.12,.11,3.38),DARK,true)
	for i in [1,3,5]:
		var start := steps[i]
		var finish := steps[i+1]
		var sign_z := signf(finish.z-start.z)
		start.z += sign_z*HALF_LANDING
		if i!=5:
			finish.z -= sign_z*HALF_LANDING
		var ramp := _build_west_flight(site,origin,start,finish,ground)
		if i==1:
			ramp.name = "RainwellWestSwitchback"
			ramp.set_meta(&"walking_route",steps)


func _build_west_flight(site: Node3D,origin: Vector2,start: Vector3,finish: Vector3,ground: Callable) -> MeshInstance3D:
	const THICKNESS := .27
	var along := (finish-start).normalized()
	var side := Vector3.UP.cross(along).normalized()
	var normal := along.cross(side).normalized()
	var span := start.distance_to(finish)
	var axes := Basis(side,normal,along)
	var middle := start.lerp(finish,.5)
	var ramp := _box(site,middle-normal*THICKNESS*.5,Vector3(2.8,THICKNESS,span+.14),STEEL,true,false,&"ramp")
	ramp.basis = axes
	for offset: float in [-1.31,1.31]:
		for y: float in [.47,.88]:
			var rail := _box(site,middle+side*offset+Vector3.UP*y,Vector3(.12,.13,span-1.35),DARK,true)
			rail.basis = axes
		for weight: float in [.13,.47,.82]:
			_box(site,start.lerp(finish,weight)+side*offset+Vector3.UP*.44,Vector3(.12,.88,.12),DARK,true)
	for weight: float in [.08,.31,.64,.91]:
		var step := start.lerp(finish,weight)
		var bed := float(ground.call(origin+Vector2(step.x,-step.z)))-site.position.y-.18
		var top := step.y-.22
		if top-bed>.55:
			_box(site,Vector3(step.x,(bed+top)*.5,step.z),Vector3(.49,top-bed,.49),DARK,true).name = "WestSwitchbackPier"
	return ramp


func _fit_shelf_approach(site: Node3D, origin: Vector2, route: Array, ground: Callable) -> void:
	const DECK_TOP := -.005
	const THICKNESS := .27
	var mid: Vector2 = route[1]
	var toe: Vector2 = route[2]
	var path := (toe-mid).normalized()
	var welded := mid+path*(1.70/maxf(absf(path.x),absf(path.y)))
	var center := Vector3(mid.x,DECK_TOP,mid.y)
	var start := Vector3(welded.x,DECK_TOP,welded.y)
	var end_ground := float(ground.call(origin+Vector2(toe.x,-toe.y)))-site.position.y
	var end := Vector3(toe.x,end_ground-.065,toe.y)
	# A flat turning landing joins the original face; the flight then
	# follows the nearby shelf, not the foot of the gully straight ahead.
	var landing := _box(site,center-Vector3.UP*THICKNESS*.5,Vector3(3.4,THICKNESS,3.4),DARK,true)
	landing.name = "ShelfTurnLanding"
	for y: float in [.47,.88]:
		_box(site,center+Vector3(0,y,signf(mid.y)*1.64),Vector3(3.39,.11,.12),DARK,true)
		_box(site,center+Vector3(-1.64,y,0),Vector3(.12,.11,3.39),DARK,true)
	var along := (end-start).normalized()
	var side := Vector3.UP.cross(along).normalized()
	var normal := along.cross(side).normalized()
	var span := start.distance_to(end)
	var axes := Basis(side,normal,along)
	var ramp := _box(site,start.lerp(end,.5)-normal*THICKNESS*.5,Vector3(2.8,THICKNESS,span+.13),
		STEEL,true,false,&"ramp")
	ramp.name = "SupportedShelfRamp"
	ramp.basis = axes
	ramp.set_meta(&"walking_route",PackedVector3Array([center,start,end]))
	for offset: float in [-1.31,1.31]:
		var rail := _box(site,start.lerp(end,.5)+side*offset+Vector3.UP*.80,Vector3(.12,.15,span-2.35),DARK,true)
		rail.basis = axes
		for weight: float in [.20,.47,.74]:
			var step := start.lerp(end,weight)+side*offset
			var rail_post := _box(site,step+Vector3.UP*.40,Vector3(.12,.80,.12),DARK,true)
			rail_post.name = "ShelfGuardPost"
	for weight: float in [.06,.32,.58,.82]:
		var step := start.lerp(end,weight)
		var bed := float(ground.call(origin+Vector2(step.x,-step.z)))-site.position.y-.18
		var top := step.y-.21
		if top-bed>.55:
			var pier := _box(site,Vector3(step.x,(bed+top)*.5,step.z),Vector3(.42,top-bed,.42),DARK,true)
			pier.name = "ShelfRampPier"


func _fit_grounded_ramp(site: Node3D, origin: Vector2, direction: Vector2, ground: Callable) -> void:
	const DECK_TOP := -.005
	const THICKNESS := .23
	const MAX_GRADE := .57
	var edge := 7.25 if direction.x==0.0 else 11.25
	var mapside := Vector2(direction.x,-direction.y)
	var surface := func(distance: float) -> float:
		return float(ground.call(origin+mapside*distance))-site.position.y
	var reach := edge+7.0
	var toe_height := float(surface.call(reach))-.07
	# Survey the same terrain triangles used for collisions. On the
	# falling shoulders, reach a footing before committing the incline.
	for i in range(0,12):
		reach = edge+7.0+float(i)
		toe_height = float(surface.call(reach))-.07
		var departure_rise := absf(float(surface.call(reach+1.8))-(toe_height+.07))
		if absf(toe_height-DECK_TOP) <= (reach-edge)*MAX_GRADE and departure_rise < .88:
			break
	var begin := Vector3(direction.x*edge,DECK_TOP,direction.y*edge)
	var end := Vector3(direction.x*reach,toe_height,direction.y*reach)
	var along := (end-begin).normalized()
	var side := Vector3.UP.cross(along).normalized()
	var normal := along.cross(side).normalized()
	var ramp := _box(site,begin.lerp(end,.5)-normal*THICKNESS*.5,
		Vector3(2.8,THICKNESS,begin.distance_to(end)+.16),STEEL,true,false,&"ramp")
	ramp.basis = Basis(side,normal,along)
	ramp.set_meta(&"surveyed_access",true)
	# Keep the long spans supported without putting a new column across
	# the deck approach or flattening the underlying landscape.
	for i in range(4,floori(reach-edge)-3,8):
		var walk_at := begin.lerp(end,float(i)/(reach-edge))
		var ground_at := float(surface.call(edge+float(i)))-.25
		var top := walk_at.y-.15
		var height := top-ground_at
		if height<.75:
			continue
		var post := _box(site,Vector3(walk_at.x,ground_at+height*.5,walk_at.z),
			Vector3(.40,height,.40),DARK,true)
		post.name = "RampPier"


func _citizen(site: Node3D, at: Vector3, title: String, accent: Color, suit: Color, dialogue: String) -> void:
	var npc := Node3D.new()
	npc.name = title.validate_node_name()
	npc.add_to_group(&"friendly_frontier_citizen")
	npc.set_meta(&"non_hostile",true)
	npc.set_meta(&"frontier_speaker",title)
	npc.set_meta(&"frontier_dialogue",dialogue)
	site.add_child(npc)
	npc.position = at
	_capsule(npc,Vector3(0,1.2,0),0.29,0.70,suit)
	for x: float in [-0.16,0.16]:
		_capsule(npc,Vector3(x,0.43,0),0.095,0.78,DARK)
	for x: float in [-0.34,0.34]:
		_capsule(npc,Vector3(x,1.16,0),0.085,0.62,suit).rotation.z = signf(x)*0.16
	var head := CitizenMotion.new()
	head.name = &"AttentionPivot"
	npc.add_child(head)
	head.position.y = 1.62
	_capsule(head,Vector3(0,0.15,0),0.19,0.37,STEEL)
	_box(head,Vector3(0,0.16,0.171),Vector3(0.26,0.063,0.06),accent,false,true)
	_box(npc,Vector3(-0.07,1.37,0.258),Vector3(0.11,0.13,0.03),accent)
	_label(npc,Vector3(0,2.14,0),title,LIGHT,28,0.009).billboard = BaseMaterial3D.BILLBOARD_ENABLED

func _mat(color: Color, lit: bool) -> StandardMaterial3D:
	var key := Vector4(color.r,color.g,color.b,1.0 if lit else 0.0)
	if not _materials.has(key):
		var material := StandardMaterial3D.new()
		material.albedo_color = color
		material.roughness = 0.76
		if lit:
			material.emission_enabled = true
			material.emission = color
			material.emission_energy_multiplier = 0.72
		_materials[key] = material
	return _materials[key]

func _mesh(parent: Node3D, at: Vector3, shape: PrimitiveMesh, color: Color, lit: bool = false) -> MeshInstance3D:
	var mi := MeshInstance3D.new()
	mi.mesh = shape
	mi.material_override = _mat(color,lit)
	mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	parent.add_child(mi)
	mi.position = at
	return mi

func _structure_material(color: Color, profile: StringName, variant: StringName) -> ShaderMaterial:
	var key := "%s/%s/%s"%[profile,variant,color.to_html()]
	if not _materials.has(key):
		var spec: Array = STRUCTURAL_FINISHES[profile]
		var material := ShaderMaterial.new()
		material.shader = FIELD_FINISH
		material.set_shader_parameter(&"paint",color)
		material.set_shader_parameter(&"finish",int(spec[1]))
		material.set_shader_parameter(&"architectural_scale",float(spec[2]))
		SURFACES.finish(material,spec[0] if variant==&"" else variant,float(spec[3]),float(spec[4]))
		_materials[key]=material
	return _materials[key] as ShaderMaterial

func _box(parent: Node3D, at: Vector3, size: Vector3, color: Color, collides: bool = false, lit: bool = false, profile: StringName = &"", variant: StringName = &"") -> MeshInstance3D:
	var shape := _box_geometry(size)
	# Avoid constructing a plain fallback material before replacing it.
	var mi: MeshInstance3D
	if STRUCTURAL_FINISHES.has(profile) and not lit:
		mi = MeshInstance3D.new()
		mi.mesh = shape
		mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		parent.add_child(mi)
		mi.position = at
	else:
		mi = _mesh(parent,at,shape,color,lit)
	if STRUCTURAL_FINISHES.has(profile) and not lit:
		mi.material_override=_structure_material(color,profile,variant)
		mi.set_meta(&"structure_finish",profile)
	if collides:
		var body := StaticBody3D.new()
		var hit := CollisionShape3D.new()
		var bounds := BoxShape3D.new()
		bounds.size = size
		hit.shape = bounds
		body.add_child(hit)
		mi.add_child(body)
	return mi

func _capsule(parent: Node3D, at: Vector3, radius: float, height: float, color: Color) -> MeshInstance3D:
	return _mesh(parent,at,_capsule_geometry(radius,height),color)

func _label(parent: Node3D, at: Vector3, caption: String, color: Color, px: int, scale_per_px: float) -> Label3D:
	var label := Label3D.new()
	label.text = caption
	label.font_size = px
	label.pixel_size = scale_per_px
	label.modulate = color
	label.outline_size = 3
	label.no_depth_test = false
	parent.add_child(label)
	label.position = at
	return label
