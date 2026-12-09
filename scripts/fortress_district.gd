extends RefCounted
const SignFit := preload("res://scripts/physical_sign_fit.gd")
## Shieldworks districts are built in tile-sized blocks; all solid parts are
## generated from the same poses and dimensions as the instanced architecture.
const CHAMFER := preload("res://scripts/field_chamfer.gd")
const FIELD_FINISH = preload("res://shaders/field_surfaces.gdshader")
const SURFACES := preload("res://scripts/surface_catalog.gd")
const Road := preload("res://scripts/frontier_road.gd")
const SIDE: float = 1609.344 * sqrt(0.125)
const EDGE: float = 5.0
const CLEAR_AXIS := 11.5
const EAST_PLAZA_FORT := 16
const EAST_PLAZA_MARK := Vector2(-387.31,6829.65)
# The short parcel between the main avenue and the service alley cannot
# fit a standard high-rise lot. Use separated islands, not a new wall.
const EAST_PLAZA_ISLANDS := [
	Vector2(-464.0,6830.0),Vector2(-442.0,6840.0),
	Vector2(-400.0,6840.0),Vector2(-380.0,6830.0),
]
const ROAD_EDGE_GATE_BUFFER := 12.0
const ROAD_EDGE_ALLEY_BUFFER := 6.5
const STORY := 4.65
const STAIR_RADIUS_X := 4.35
const STAIR_END := 8.10
const ROOF_GUARD_MASK := 16 # Gameplay-only; player/projectile/sight masks exclude it.
const HULL := 0
const PANEL := 1
const FRAME := 2
const FLOOR := 3
const STRIPE := 4
const LAMP := 5
const SERVICE := 6
const NAMES := ["BARRACKS","MOTOR POOL","COMMAND","FIELD HOSPITAL","PUMP HOUSE","ORDNANCE LOCKER"]
const BRICK := 7
const CAST := 8
const GLASS := 9
const SIGNAGE := 10
const FIRED := 11
const SOOTED := 12
const TERRA := 13
const SLATE := 14
const SOLAR := 15
const CANVAS := 16
const FLUTED := 17
const COLORS := ["#57666c","#60594c","#303940","#495255","#a79675","#a9d1c8","#6c796e","#72574d","#88867a","#34545f","#a97557",
	"#845e50","#614e49","#79534b","#465464","#415364","#897359","#4d6b71"]
const MATERIAL_KEYS := {
	GLASS:&"glass_weathered", FLOOR:&"road_aggregate", CAST:&"cinder_block",
	BRICK:&"brick_mineral", FRAME:&"galvanized", SERVICE:&"verdigris_copper",
	FIRED:&"brick_fired", SOOTED:&"brick_sooted", TERRA:&"terracotta_roof",
	SLATE:&"slate_shingles", SOLAR:&"solar_cell_grid", CANVAS:&"woven_canvas", FLUTED:&"fluted_glass"
}

# Decorative alternatives travel in the existing facade, awning and glass
# draws. INSTANCE_CUSTOM selects the scan without allocating extra batches.
const VARIANTS := {BRICK:[FIRED,SOOTED], PANEL:[TERRA,SLATE,SOLAR,CANVAS], GLASS:[FLUTED]}
static var _unit_meshes: Array[Mesh] = []
var _root: Node3D
var _defer_solids := false
var _origin: Vector2
var _terrain: Callable
var _parts: Array = _empty_buckets()

static func _empty_buckets() -> Array:
	var buckets: Array = []
	for _i in COLORS.size():
		buckets.append([])
	return buckets
var _colliders := []
var _roof_guards := []
var _basis := Basis.IDENTITY
var _at := Vector3.ZERO
var _road: SurfaceTool
var _road_faces := 0
var _road_y := .045
var _arterial: MeshInstance3D

static func build_bounds(tile_origin: Vector2, tile_extent: Vector2, center: Vector2) -> Rect2:
	var min_p := center - Vector2.ONE * (SIDE * 0.5 - EDGE)
	var max_p := center + Vector2.ONE * (SIDE * 0.5 - EDGE)
	return Rect2(tile_origin,tile_extent).intersection(Rect2(min_p,max_p-min_p))

## The same block plan drives collision and defender locations. Reserve
## building-like 30–50 m masses bounded by bike-width service alleys, not
## each structure centered in a mostly-empty global-grid quarter.
static func _lots(area: Rect2,center: Vector2,plan: int) -> Array[Dictionary]:
	var lots: Array[Dictionary] = []
	var middle := area.get_center()
	for cell in 4:
		var near_x := cell%2==0
		var near_y := cell<2
		var lo := Vector2(area.position.x+4.1 if near_x else middle.x+4.1,
			area.position.y+4.1 if near_y else middle.y+4.1)
		var hi := Vector2(middle.x-4.1 if near_x else area.end.x-4.1,
			middle.y-4.1 if near_y else area.end.y-4.1)
		# Trim only the portion actually crossing a gate street; don't eliminate
		# a whole block because an avenue runs down one corner of its parcel.
		var mx := (hi.x+lo.x)*0.5
		var my := (hi.y+lo.y)*0.5
		if mx<center.x:
			hi.x = minf(hi.x,center.x-CLEAR_AXIS)
		else:
			lo.x = maxf(lo.x,center.x+CLEAR_AXIS)
		if my<center.y:
			hi.y = minf(hi.y,center.y-CLEAR_AXIS)
		else:
			lo.y = maxf(lo.y,center.y+CLEAR_AXIS)
		var dims := hi-lo
		if dims.x<18.0 or dims.y<27.0:
			continue
		var kind := posmod(plan*5+cell*3+int(dims.x),NAMES.size())
		var style := posmod(plan*5+cell,6)
		var tallest: int = [20,12,6,25,9,4][style]
		var stories := (25 if style==3 else clampi(tallest+posmod(plan+cell,3)-1,4,25)) if dims.x>=30 and dims.y>=35 else 4+posmod(plan+cell,2)
		var w := minf(dims.x-0.9,float([48,35,52,33,43,53][style])+posmod(plan+cell*2,3)*1.7)
		var depth := minf(dims.y-4.2,float([42,53,32,48,48,37][style])-posmod(plan*2+cell,3)*1.2)
		var bias := Vector2((1.0 if cell%2==0 else -1.0)*maxf(0.0,(dims.x-w)*.29),
			(1.0 if near_y else -1.0)*maxf(0.0,(dims.y-depth)*.19))
		lots.append({"at":(lo+hi)*.5+bias,"w":w,"d":depth,"yaw":PI if near_y else 0.0,
			"kind":kind,"stories":stories,"plan":plan,"style":style})
	return lots

static func _plan(tile_origin: Vector2, site_index: int) -> int:
	return posmod(floori(tile_origin.x/128.0)*5+floori(tile_origin.y/128.0)*7+site_index*3,11)

static func _deck_height(lot: Dictionary, ground: Callable) -> float:
	var at: Vector2 = lot.at
	var h: float = ground.call(at)
	for sx: float in [-1.0,1.0]:
		for sy: float in [-1.0,1.0]:
			h = maxf(h,float(ground.call(at+Vector2(sx*float(lot.w)*.49,sy*float(lot.d)*.49))))
	return h+.045

static func _tier(lot: Dictionary, deck: int) -> Vector2:
	var shape := Vector2(lot.w,lot.d)
	match int(lot.style):
		0:
			if deck>=6: shape *= Vector2(.82,.87)
			if deck>=15: shape *= Vector2(.80,.81)
		1:
			if deck>=3: shape *= Vector2(.83,.68)
		3:
			if deck>=4: shape *= Vector2(.80,.90)
			if deck>=14: shape *= Vector2(.85,.90)
			if deck>=21: shape *= Vector2(.88,.91)
		4:
			if deck>=2: shape *= Vector2(.88,.82)
	return shape.max(Vector2(17.0,21.2))

# Foundation and upper masses, exact footprints (one visual-only static
# proxy per tier). x/z are map coordinates; y is actual deck height.
static func skyline_layout(tile_origin: Vector2,tile_extent: Vector2,site_center: Vector2,
		site_index: int,ground: Callable) -> Array[Dictionary]:
	var result: Array[Dictionary] = []
	var area := build_bounds(tile_origin,tile_extent,site_center)
	for lot: Dictionary in _lots(area,site_center,_plan(tile_origin,site_index)):
		var at: Vector2 = lot.at
		var h := _deck_height(lot,ground)
		var start := 0
		var dims := _tier(lot,0)
		for tier in range(1,int(lot.stories)+1):
			if tier==int(lot.stories) or _tier(lot,tier)!=dims:
				result.append({"at":Vector3(at.x,h+start*STORY,at.y),"size":Vector3(dims.x,(tier-start)*STORY,dims.y),
					"color":Color(COLORS[_building_paint(int(lot.style),start)])})
				start = tier
				dims = _tier(lot,tier)
	return result

static func _building_paint(style: int,level: int) -> int:
	match style:
		0: return CAST if level<2 else HULL
		1: return FRAME if level<2 else GLASS
		2: return BRICK
		3: return CAST if level<3 else GLASS
		4: return PANEL if level<2 else HULL
		_: return BRICK if level<2 else CAST

static func skyline_boxes(tile_origin: Vector2,tile_extent: Vector2,site_center: Vector2,
		site_index: int,ground: Callable) -> Array[Vector4]:
	var out: Array[Vector4] = []
	var area := build_bounds(tile_origin,tile_extent,site_center)
	for lot: Dictionary in _lots(area,site_center,_plan(tile_origin,site_index)):
		var at: Vector2 = lot.at
		out.append(Vector4(at.x,_deck_height(lot,ground),at.y,float(lot.stories)*STORY))
	return out

static func _garrison_street(area: Rect2,site_center: Vector2) -> Array[Vector2]:
	var mid := area.get_center()
	var result: Array[Vector2] = []
	# Combat from both sides of each service alley. Avoid all rectangle lots
	# and the gate/relay blocking objects by holding near the through lanes.
	for n in 10:
		var fraction := (float(n)+1.0)/11.0
		for a: Vector2 in [Vector2(mid.x-2.1,lerpf(area.position.y,area.end.y,fraction)),
			Vector2(mid.x+2.1,lerpf(area.position.y,area.end.y,fraction)),
			Vector2(lerpf(area.position.x,area.end.x,fraction),mid.y-2.1),
			Vector2(lerpf(area.position.x,area.end.x,fraction),mid.y+2.1)]:
			if a.distance_squared_to(site_center)<25.0 or a.distance_squared_to(site_center+Vector2(0,-30.0))<11.0:
				continue
			var crowded := false
			for item: Vector2 in result:
				if item.distance_squared_to(a)<2.5:
					crowded = true
					break
			if not crowded:
				result.append(a)
	return result

# Keep fixed patrols in the sampled service-alley lanes. Lower indoor
# sockets can share the ground height but must not adopt a street route.
static func street_patrol_end(tile_origin: Vector2,tile_extent: Vector2,site_center: Vector2,spawn: Vector2) -> Vector2:
	var area := build_bounds(tile_origin,tile_extent,site_center)
	if area.size.x<16.0 or area.size.y<16.0 or not _garrison_street(area,site_center).has(spawn):
		return Vector2.INF
	var mid := area.get_center()
	var along := Vector2.DOWN if absf(absf(spawn.x-mid.x)-2.1)<.002 else Vector2.RIGHT
	var inward := 1.0 if (mid-spawn).dot(along)>=0.0 else -1.0
	# Check the full straight segment against the same two reserved spaces
	# protected by the spawn planner, not just its final point.
	for length: float in [3.6,2.4,1.6]:
		for direction: float in [inward,-inward]:
			var travel := along*direction*length
			var end := spawn+travel
			if not area.grow(-1.5).has_point(end):
				continue
			var clear := true
			for reserved: Vector2 in [site_center,site_center+Vector2(0,-30.0)]:
				var nearest := spawn+travel*clampf((reserved-spawn).dot(travel)/travel.length_squared(),0.0,1.0)
				var gap := 25.0 if reserved==site_center else 11.0
				if nearest.distance_squared_to(reserved)<gap:
					clear = false
					break
			if clear:
				return end
	return Vector2.INF


static func garrison_capacity(tile_origin: Vector2,tile_extent: Vector2,site_center: Vector2,site_index: int) -> int:
	var area := build_bounds(tile_origin,tile_extent,site_center)
	if area.size.x<16.0 or area.size.y<16.0:
		return 0
	var capacity := _garrison_street(area,site_center).size()
	# Each deterministic building floor contributes ten slots. Neither
	# rotation nor interleaving changes how many are available to plan.
	for lot: Dictionary in _lots(area,site_center,_plan(tile_origin,site_index)):
		capacity += 10*maxi(0,int(lot.stories))
	return capacity

static func garrison_sockets(tile_origin: Vector2,tile_extent: Vector2,site_center: Vector2,
		site_index: int,ground: Callable) -> Array[Vector3]:
	var area := build_bounds(tile_origin,tile_extent,site_center)
	var result: Array[Vector3] = []
	if area.size.x<16.0 or area.size.y<16.0:
		return result
	var indoor: Array[Vector3] = []
	var upper: Array[Vector3] = []
	var deck_pools: Array[Array] = []
	for spot: Vector2 in _garrison_street(area,site_center):
		result.append(Vector3(spot.x,float(ground.call(spot)),spot.y))
	for lot: Dictionary in _lots(area,site_center,_plan(tile_origin,site_index)):
		var at: Vector2 = lot.at
		var h := _deck_height(lot,ground)
		var levels: Array[Array] = []
		for deck in int(lot.stories):
			var level_points: Array[Vector3] = []
			var dims := _tier(lot,deck)
			var width := dims.x
			var depth := dims.y
			var y := h+float(deck)*STORY
			for offset: Vector2 in [Vector2(-width*.33,0),Vector2(width*.33,0),Vector2(-width*.33,-depth*.26),
				Vector2(width*.33,depth*.26),Vector2(-width*.33,depth*.26),Vector2(width*.33,-depth*.26),
				Vector2(-width*.37,-depth*.37),Vector2(width*.37,depth*.37),Vector2(-width*.37,depth*.37),
				Vector2(width*.37,-depth*.37)]:
				var p := at+offset
				var slot := Vector3(p.x,y,p.y)
				if deck==0:
					indoor.append(slot)
				else:
					level_points.append(slot)
			if not level_points.is_empty():
				levels.append(level_points)
		# Spread the first socket pass vertically before selecting all slots.
		var reordered: Array[Array] = []
		var lo := 0
		var hi := levels.size()-1
		while lo<=hi:
			reordered.append(levels[lo])
			if lo!=hi:
				reordered.append(levels[hi])
			lo += 1
			hi -= 1
		deck_pools.append(reordered)
	var longest := 0
	for pool: Array in deck_pools:
		longest = maxi(longest,pool.size())
	for slot in 10:
		for level in longest:
			for pool: Array in deck_pools:
				if level<pool.size():
					upper.append(pool[level][(slot+level)%pool[level].size()])
	# The streamer selects a prefix per tile, so mix floors into the first
	# slots instead of using the street pool before visiting any interiors.
	var street := result.duplicate()
	result.clear()
	var shifting := posmod(site_index*13+floori(tile_origin.x/128.0)*11+floori(tile_origin.y/128.0)*17,87)
	if not indoor.is_empty():
		var offset := posmod(shifting,indoor.size())
		for k in offset:
			indoor.append(indoor.pop_front())
	var max_count := maxi(maxi(street.size(),indoor.size()),upper.size())
	for j in max_count:
		for sockets: Array in [street,upper,indoor]:
			if j<sockets.size():
				result.append(sockets[j])
	return result

# Only reserved sockets participate in live streaming. Preserve the
# authored street/upper/indoor interleave without constructing unused floors.
static func reserved_garrison_sockets(tile_origin: Vector2,tile_extent: Vector2,site_center: Vector2,
		site_index: int,ground: Callable,reserve: int) -> Array[Vector3]:
	var result: Array[Vector3] = []
	var area := build_bounds(tile_origin,tile_extent,site_center)
	if reserve<=0 or area.size.x<16.0 or area.size.y<16.0:
		return result
	var street := _garrison_street(area,site_center)
	var lots := _lots(area,site_center,_plan(tile_origin,site_index))
	var floor_y := PackedFloat64Array()
	var longest := 0
	for lot: Dictionary in lots:
		floor_y.append(_deck_height(lot,ground))
		longest = maxi(longest,int(lot.stories)-1)
	var inside_count := lots.size()*10
	var shift := posmod(site_index*13+floori(tile_origin.x/128.0)*11+floori(tile_origin.y/128.0)*17,87)
	# The old upper pool cycles lots within each alternating low/high story
	# before advancing the slot, so only walk it as far as the reserve needs.
	var upper_slot := 0
	var upper_level := 0
	var upper_lot := 0
	for j in reserve:
		if j<street.size() and result.size()<reserve:
			var spot := street[j]
			result.append(Vector3(spot.x,float(ground.call(spot)),spot.y))
		while longest>0 and upper_slot<10 and result.size()<reserve:
			var lot_index := upper_lot
			var level := upper_level
			var slot := upper_slot
			upper_lot += 1
			if upper_lot>=lots.size():
				upper_lot = 0
				upper_level += 1
				if upper_level>=longest:
					upper_level = 0
					upper_slot += 1
			var lot := lots[lot_index]
			var levels := int(lot.stories)-1
			if level>=levels:
				continue
			@warning_ignore("integer_division")
			var deck := 1+level/2 if level%2==0 else levels-level/2
			result.append(_garrison_lot_socket(lot,floor_y[lot_index],deck,(slot+level)%10))
			break
		if j<inside_count and result.size()<reserve:
			var rotated := posmod(j+shift,inside_count)
			@warning_ignore("integer_division")
			var lot_index := rotated/10
			result.append(_garrison_lot_socket(lots[lot_index],floor_y[lot_index],0,rotated%10))
		if result.size()>=reserve or (j>=street.size() and (longest==0 or upper_slot>=10) and j>=inside_count):
			break
	return result

static func _garrison_lot_socket(lot: Dictionary,floor_y: float,deck: int,slot: int) -> Vector3:
	const X := [-.33,.33,-.33,.33,-.33,.33,-.37,.37,-.37,.37]
	const Z := [0.,0.,-.26,.26,.26,-.26,-.37,.37,.37,-.37]
	var dims := _tier(lot,deck)
	var p: Vector2 = lot.at+Vector2(dims.x*X[slot],dims.y*Z[slot])
	return Vector3(p.x,floor_y+float(deck)*STORY,p.y)

static func spawn_points(tile_origin: Vector2,tile_extent: Vector2,center: Vector2,site_index: int) -> Array[Vector2]:
	var result: Array[Vector2] = []
	for p in garrison_sockets(tile_origin,tile_extent,center,site_index,func(_v: Vector2)->float:return 0.0):
		result.append(Vector2(p.x,p.z))
	return result

func build(holder: Node3D,tile_origin: Vector2,tile_extent: Vector2,site_center: Vector2,site_index: int,ground: Callable,defer_solids: bool=false) -> void:
	var area := build_bounds(tile_origin,tile_extent,site_center)
	_origin = tile_origin
	_terrain = ground
	_defer_solids = defer_solids
	var lots_fit := area.size.x>=16.0 and area.size.y>=16.0
	_arterial = _through_roads(Rect2(tile_origin,tile_extent),site_center)
	if not lots_fit and not is_instance_valid(_arterial):
		return
	_root = Node3D.new()
	_root.name = "FortressDistrict"
	holder.add_child(_root)
	if is_instance_valid(_arterial):
		_root.add_child(_arterial)
	if not lots_fit:
		return
	var plan := _plan(tile_origin,site_index)
	var focus := area.get_center()
	_road = SurfaceTool.new()
	_road.begin(Mesh.PRIMITIVE_TRIANGLES)
	# The gate approaches are through roads, not visibly wider lots or
	# loose paving. Service alleys remain an unmarked, narrower surface.
	_service_paving(Rect2(Vector2(focus.x-3.7,area.position.y),Vector2(7.4,area.size.y)),site_center)
	_service_paving(Rect2(Vector2(area.position.x,focus.y-3.7),Vector2(area.size.x,7.4)),site_center)
	var lots := _lots(area,site_center,plan)
	_street_details(area,site_center,plan)
	_east_plaza_infill(area,site_center,site_index,lots)
	var coverage := 0.0
	var high := 0
	var stairs: Array = []
	var bridge_pairs: Array = []
	for i in lots.size():
		var a: Dictionary = lots[i]
		for j in range(i+1,lots.size()):
			var b: Dictionary = lots[j]
			var pa: Vector2 = a.at
			var pb: Vector2 = b.at
			if absf(pa.y-pb.y)>15 or pb.x<=pa.x or posmod(i+plan,3)==2:
				continue
			var cap_a := _tier(a,int(a.stories)-1)
			var cap_b := _tier(b,int(b.stories)-1)
			var overlap_start := maxf(pa.y-cap_a.y*.5,pb.y-cap_b.y*.5)
			var overlap_end := minf(pa.y+cap_a.y*.5,pb.y+cap_b.y*.5)
			if overlap_end-overlap_start<9.0:
				continue
			var z := (overlap_start+overlap_end)*.5
			var low := Vector2(pa.x+cap_a.x*.5,z)
			var high_side := Vector2(pb.x-cap_b.x*.5,z)
			var ay := _deck_height(a,ground)+float(a.stories)*STORY
			var by := _deck_height(b,ground)+float(b.stories)*STORY
			if high_side.x-low.x<5.0 or absf(by-ay)>(high_side.x-low.x)*.39:
				continue
			a["east_link"] = (pa.y-z)*cos(float(a.yaw))
			b["west_link"] = (pb.y-z)*cos(float(b.yaw))
			bridge_pairs.append([Vector3(low.x,ay,low.y),Vector3(high_side.x,by,high_side.y)])
	for lot: Dictionary in lots:
		_building(lot)
		coverage += float(lot.w)*float(lot.d)
		high = maxi(high,int(lot.stories))
		var at: Vector2 = lot.at
		stairs.append([at,_deck_height(lot,ground),lot.yaw,lot.stories])
	for link: Array in bridge_pairs:
		_roof_link(link[0],link[1])
	_root.set_meta(&"fortress_bridges",bridge_pairs)
	_root.set_meta(&"fortress_coverage",coverage/maxf(1.0,area.get_area()))
	_root.set_meta(&"fortress_story_count",high)
	_root.set_meta(&"fortress_stairs",stairs)
	_flush()

func _set_pose(map: Vector2,yaw: float,height: float) -> void:
	_basis = Basis(Vector3.UP,yaw)
	var offset := map - _origin
	_at = Vector3(offset.x,height,-offset.y)

func _sample(local: Vector3) -> float:
	var p := _at + _basis * local
	return float(_terrain.call(_origin+Vector2(p.x,-p.z)))

func _building(lot: Dictionary) -> void:
	var h := _deck_height(lot,_terrain)
	_set_pose(lot.at, lot.yaw,h)
	var w: float = lot.w
	var d: float = lot.d
	var stories: int = lot.stories
	var kind: int = lot.kind
	var variant: int = lot.plan
	var wall_h := float(stories)*STORY
	var style: int = lot.style
	var paint: int = {0:FIRED,2:SOOTED}.get(style,_building_paint(style,0))
	_box(Vector3(0,-.82,0),Vector3(w,1.64,d),FLOOR)
	for side: float in [-1.0,1.0]:
		_box(Vector3(side*w*.5,STORY*.5-.25,0),Vector3(.55,STORY+.50,d),paint)
		for front: float in [-1.0,1.0]:
			_box(Vector3(side*(w*.5-.56),STORY*.5,front*(d*.5+.018)),Vector3(1.14,STORY+.08,.81),FRAME,false)
	for front: float in [-1.0,1.0]:
		var entrance_w := minf(5.4,w*.24)
		var span := (w-entrance_w)*.5
		for side: float in [-1.0,1.0]:
			_box(Vector3(side*(entrance_w*.5+span*.5),1.84,front*d*.5),Vector3(span,4.36,.48),paint)
		_box(Vector3(0,4.04,front*d*.5),Vector3(entrance_w,1.25,.54),FRAME)
		var end := Vector3(0,0,front*(d*.5+3.05))
		end.y = _sample(end)-h-.075
		_ramp(end,Vector3(0,.045,front*(d*.5-.14)),entrance_w*.89)
		_box(Vector3(0,3.40,front*(d*.5+.31)),Vector3(entrance_w*.90,.13,.32),LAMP,false)
	for floor_number in range(1,stories+1):
		var y := STORY*float(floor_number)
		var below := _tier(lot,floor_number-1)
		_platform(below.x,below.y,y)
		if floor_number>=stories:
			continue
		var dims := _tier(lot,floor_number)
		var finish := _building_paint(style,floor_number)
		var fascia := CAST if style in [0,2,5] else FRAME
		for front: float in [-1.0,1.0]:
			var z := front*dims.y*.50
			var offset := front*.22
			_box(Vector3(0,y+.64,z),Vector3(dims.x,1.28,.50),finish)
			_box(Vector3(0,y+4.03,z),Vector3(dims.x,1.24,.50),finish)
			if style==1:
				_box(Vector3(0,y+2.50,z),Vector3(dims.x,2.4,.29),GLASS,false)
			else:
				for rib in (7 if style in [0,2,5] else 4):
					var x := (float(rib)/(6.0 if style in [0,2,5] else 3.0)-.5)*dims.x*.87
					_box(Vector3(x,y+2.39,z),Vector3(.56 if style==2 else 1.08,2.30,.65),fascia,rib%3==1)
			if floor_number%3==1 or not below.is_equal_approx(dims):
				# One raised lintel band per three-storey bay, not a bright
				# horizontal line across every individual parking-garage slit.
				var width := dims.x*(.90 if style in [2,5] else .70)
				_box(Vector3(0,y+1.20,z+offset),Vector3(width,.25,.78),fascia,false)
			if style in [1,3] and floor_number%3==1:
				var jamb := dims.x*(.22 if style==3 else -.22)
				_box(Vector3(jamb,y+3.60,z+offset),Vector3(dims.x*.19,.11,.56),SIGNAGE,false)
		for side: float in [-1.0,1.0]:
			_box(Vector3(side*dims.x*.5,y+STORY*.5,0),Vector3(.54,STORY,dims.y),finish)
			if floor_number%3==1 or not below.is_equal_approx(dims):
				_box(Vector3(side*(dims.x*.5+.23),y,dims.y*.01),Vector3(.77,.36,dims.y+.44),fascia,false)
		if not below.is_equal_approx(dims):
			# The narrower tier leaves the previous exterior ledges open to
			# players. Clip guards on just those strips, not the whole floor.
			var dw := (below.x-dims.x)*.5
			var dd := (below.y-dims.y)*.5
			for side: float in [-1.0,1.0]:
				if dw>0.18:
					_guard_roof(Vector3(side*(dims.x*.5+dw*.5),y+.03,0),Vector3(dw,2.6,below.y))
				if dd>0.18:
					_guard_roof(Vector3(0,y+.03,side*(dims.y*.5+dd*.5)),Vector3(dims.x,2.6,dd))
			for side: float in [-1.0,1.0]:
				_box(Vector3(side*below.x*.496,y+.48,0),Vector3(.26,.96,below.y),fascia)
				_box(Vector3(0,y+.48,side*below.y*.496),Vector3(below.x,.96,.26),fascia)
	_side_elevations(lot)
	for n in stories:
		var axis := 1.0 if n%2==0 else -1.0
		var lane := -2.17 if n%2==0 else 2.17
		var y := STORY*float(n)
		var a := Vector3(lane,y,axis*(STAIR_END+.11))
		var b := Vector3(lane,y+STORY,-axis*(STAIR_END+.11))
		_ramp(a,b,3.65)
		# Paint each flight's leading edge; leave turn landings fully walkable.
		_ramp_rail(a+Vector3(1.80,.85,0),b+Vector3(1.80,.85,0))
		_box(Vector3(lane,y+.25,axis*(STAIR_END+.62)),Vector3(.20,.52,.20),LAMP,false)
	var crown := _tier(lot,stories-1)
	var podium_w := w
	var podium_d := d
	w = crown.x
	d = crown.y
	_guard_roof(Vector3(0,wall_h+.03,0),Vector3(w,3.5,d))
	for front: float in [-1.0,1.0]:
		_box(Vector3(0,wall_h+.65,front*d*.50),Vector3(w,1.30,.42),paint)
	for side: float in [-1.0,1.0]:
		var world_side := side*cos(float(lot.yaw))
		var link_z: float = lot.get("east_link",INF) if world_side>0.0 else lot.get("west_link",INF)
		if link_z!=INF:
			for wing: float in [-1.0,1.0]:
				var cover := d*.5 - 2.30 - link_z*wing
				_box(Vector3(side*w*.50,wall_h+.65,link_z+wing*(2.30+cover*.5)),Vector3(.43,1.30,cover),paint)
		else:
			_box(Vector3(side*w*.50,wall_h+.65,0),Vector3(.43,1.30,d),paint)
		_box(Vector3(side*w*.46,wall_h+1.28,0),Vector3(.38,.14,d*.93),STRIPE,false)
	# Chiller stacks, antenna or a stepped machine-room distinguish roofline
	# profiles without burying entire usable rooftops beneath cosmetic shells.
	if kind in [0,3]:
		for i in 3:
			var x := w*.39 - i*2.0
			_box(Vector3(x,wall_h+.79,d*.36),Vector3(1.30,1.58,2.1),SERVICE)
			_box(Vector3(x,wall_h+1.60,d*.36),Vector3(1.52,.22,2.18),FRAME,false)
	elif kind in [1,4]:
		_box(Vector3(w*.26,wall_h+1.66,-d*.38),Vector3(w*.32,3.32,3.4),SERVICE)
		_box(Vector3(w*.26,wall_h+3.38,-d*.38),Vector3(w*.35,.23,3.7),STRIPE,false)
	else:
		_box(Vector3(-w*.40,wall_h+3.8,d*.39),Vector3(.66,7.6,.66),FRAME)
		_box(Vector3(-w*.40,wall_h+7.4,d*.39),Vector3(4.6,.26,.59),LAMP,false)
		for i in 3:
			_box(Vector3(-w*.4+(i-1)*2,wall_h+6.6,d*.39),Vector3(.17,1.64,.22),STRIPE,false)
	for street_side: float in [-1.0,1.0]:
		var service_z := street_side*podium_d*.5
		_street_frontage(podium_w,service_z,street_side,style)
		if style in [0,3,4]:
			_box(Vector3(podium_w*.36,5.65,service_z+street_side*.67),Vector3(1.8,6.9,.70),FRAME,false)
			_box(Vector3(podium_w*.36,5.70,service_z+street_side*1.05),Vector3(.26,5.8,.12),SIGNAGE,false)
	# Keep architectural frontage, but no decorative written address.

## Street-level dressing is backed by existing masonry. The two sides of
## each actual entrance read as one occupied address: a clerk's window, a
## service shutter or field utility panels, not another set of open doors.
func _street_frontage(w: float,z: float,front: float,style: int) -> void:
	var civic := style in [0,1,3]
	var freight := style in [2,5]
	var awning_width := w*(.34 if civic else .28)
	var awning_depth := 2.20 if civic else 1.62
	var roof_color: int = [TERRA,SOLAR,SLATE,CANVAS,SLATE,SOLAR][style]
	var face_color := (FLUTED if style==3 else GLASS) if civic else (FLOOR if freight else PANEL)
	var tilt := Basis(Vector3.RIGHT,front*(.13 if civic else .21))
	for side: float in [-1.0,1.0]:
		var lane := side*w*.306
		var face_w := awning_width*(.79 if civic else .87)
		var face_h := 1.20 if civic else (1.73 if freight else 1.45)
		var mid_y := 1.55 if civic else 1.42
		# Shallow bronze/black framing against the opaque wall. The backing
		# and brushed face stay within reach of the actual collider face.
		_box(Vector3(lane,mid_y,z+front*.241),Vector3(face_w+.19,face_h+.20,.13),FRAME,false)
		_box(Vector3(lane,mid_y,z+front*.32),Vector3(face_w,face_h,.055),face_color,false)
		if civic:
			_box(Vector3(lane,mid_y-face_h*.46,z+front*.35),Vector3(face_w+.15,.09,.13),STRIPE,false)
			_box(Vector3(lane-side*face_w*.18,mid_y,z+front*.357),Vector3(.086,face_h,.08),FRAME,false)
		elif freight:
			for rail: float in [-.31,0.0,.31]:
				_box(Vector3(lane,mid_y+rail*face_h,z+front*.355),Vector3(face_w*.962,.052,.052),FRAME,false)
		else:
			_box(Vector3(lane-side*face_w*.27,mid_y,z+front*.374),Vector3(.13,face_h*.82,.10),STRIPE,false)
			_box(Vector3(lane+side*face_w*.19,mid_y+.15,z+front*.356),Vector3(face_w*.30,.10,.08),SIGNAGE,false)
		var canopy_at := Vector3(lane,3.31,z+front*awning_depth*.45)
		_box(canopy_at,Vector3(awning_width,.19,awning_depth),roof_color,false,tilt)
		var edge := canopy_at+tilt*Vector3(0,0,front*awning_depth*.48)
		_box(edge,Vector3(awning_width,.22,.16),FRAME,false)
		_box(edge+Vector3(side*awning_width*.30,-.116,0),Vector3(awning_width*.31,.043,.075),STRIPE,false)

## Long panels anchor the height of the occupied towers to their podiums.
## Each ends at a real setback. Flanking strips sit against the solid side
## wall; they never bridge entrances, ramps, or playable upper-floor gaps.
func _side_elevations(lot: Dictionary) -> void:
	var stories: int = lot.stories
	var style: int = lot.style
	var first := 1
	while first<stories:
		var dims := _tier(lot,first)
		var last := first+1
		while last<stories and _tier(lot,last).is_equal_approx(dims):
			last += 1
		var section_h := (last-first)*STORY
		var mid_y := (first+last)*STORY*.5
		var mass := dims.y*(.36 if style in [1,3] else .26)
		var spine := dims.y*float([-.21,.21,-.16,.15,.0,.23][style])
		var relief := GLASS if style in [0,1,3,4] else FRAME
		for side: float in [-1.0,1.0]:
			# A thin continuous back skin hides the sky pinholes where two
			# independently bevelled levels meet without touching their solids.
			_box(Vector3(side*(dims.x*.5+.16),mid_y,0),Vector3(.13,section_h+.015,dims.y-.045),_building_paint(style,first),false)
			_box(Vector3(side*(dims.x*.5+.19),mid_y,spine),Vector3(.42,section_h-.19,mass),FRAME,false)
			_box(Vector3(side*(dims.x*.5+.38),mid_y,spine),Vector3(.30,section_h-.62,mass*.76),relief,false)
			if last-first>=3:
				var edge := spine+mass*.46
				_box(Vector3(side*(dims.x*.5+.42),mid_y+.05,edge),Vector3(.32,section_h-.75,.31),SERVICE,false)
		first = last

func _street_details(area: Rect2,center: Vector2,plan: int) -> void:
	var midpoint := area.get_center()
	# Paired sidewalk utility posts and junction markings at the lot edges;
	# never occupy the 23 m gate axis or the sampled garrison lanes.
	for j in 7:
		var row := (j+1)/8.0
		for q: Vector2 in [Vector2(midpoint.x-4.02,lerpf(area.position.y,area.end.y,row)),
			Vector2(lerpf(area.position.x,area.end.x,row),midpoint.y+4.02)]:
			if absf(q.x-center.x)<CLEAR_AXIS+1.0 or absf(q.y-center.y)<CLEAR_AXIS+1.0:
				continue
			if posmod(j+plan,3)==0:
				_set_pose(q,0.0,float(_terrain.call(q)))
				_box(Vector3(0,1.7,0),Vector3(.20,3.4,.20),FRAME,false)
				_box(Vector3(.31,3.31,0),Vector3(.72,.22,.25),LAMP,false)
			elif posmod(j+plan,3)==1:
				_set_pose(q,0.0,float(_terrain.call(q)))
				_box(Vector3(0,.23,0),Vector3(.65,.46,.65),SERVICE,false)
	_road_y = .21
	if area.size.x>48 and area.size.y>48:
		for street: float in [-1.0,1.0]:
			for j in 5:
				var q := midpoint + Vector2((j-2)*.95,street*4.6)
				_pave(q-Vector2(.23,.62),q+Vector2(.23,.62),Color("#a08f70"))

func _east_plaza_infill(area: Rect2,center: Vector2,site_index: int,lots: Array[Dictionary]) -> void:
	if site_index!=EAST_PLAZA_FORT or not area.has_point(EAST_PLAZA_MARK):
		return
	const FOOTPRINT := Vector2(6.6,3.8)
	var islands: Array[Rect2] = []
	for i in EAST_PLAZA_ISLANDS.size():
		var q: Vector2 = EAST_PLAZA_ISLANDS[i]
		var bounds := Rect2(q-FOOTPRINT*.5,FOOTPRINT)
		var padded := bounds.grow(.45)
		var mid := area.get_center()
		if not area.grow(-4.0).encloses(padded):
			continue
		if (absf(q.x-center.x)<CLEAR_AXIS+FOOTPRINT.x*.5 or absf(q.y-center.y)<CLEAR_AXIS+FOOTPRINT.y*.5
			or absf(q.x-mid.x)<4.1+FOOTPRINT.x*.5+.45 or absf(q.y-mid.y)<4.1+FOOTPRINT.y*.5+.45):
			continue
		var free := true
		for lot: Dictionary in lots:
			var size := Vector2(lot.w,lot.d)
			if padded.intersects(Rect2(Vector2(lot.at)-size*.5,size).grow(2.0)):
				free = false
				break
		if not free:
			continue
		var low := float(_terrain.call(q))
		var high := low
		for x: float in [-1.0,1.0]:
			for z: float in [-1.0,1.0]:
				var ground := float(_terrain.call(q+FOOTPRINT*.5*Vector2(x,z)))
				low = minf(low,ground)
				high = maxf(high,ground)
		if high-low>2.0:
			continue
		_set_pose(q,0.0,high)
		var skirt := high-low+.53
		_box(Vector3(0,.32-skirt*.5,0),Vector3(6.5,skirt,3.7),CAST)
		_box(Vector3(0,.45,0),Vector3(6.6,.26,3.8),FRAME)
		if i%2==0:
			_box(Vector3(0,1.29,0),Vector3(4.9,1.42,1.62),SERVICE)
			_box(Vector3(0,2.07,0),Vector3(5.05,.18,1.76),FRAME)
			_box(Vector3(0,1.72,.82),Vector3(3.8,.12,.04),STRIPE,false)
		else:
			_box(Vector3(-1.67,.90,0),Vector3(.92,.67,2.92),PANEL)
			_box(Vector3(1.67,.90,0),Vector3(.92,.67,2.92),PANEL)
			_box(Vector3(0,.69,0),Vector3(2.2,.23,1.35),BRICK,false)
		islands.append(bounds)
	_root.set_meta(&"east_plaza_islands",islands)

func _roof_link(a: Vector3,b: Vector3) -> void:
	_set_pose(_origin,0.0,0.0)
	var from := Vector3(a.x-_origin.x,a.y,_origin.y-a.z)
	var to := Vector3(b.x-_origin.x,b.y,_origin.y-b.z)
	var slope := atan2(to.y-from.y,to.x-from.x)
	var axis := Basis(Vector3.BACK,slope)
	var distance := from.distance_to(to)
	var center := (from+to)*.5
	_box(center-axis.y*.21,Vector3(distance+.18,.42,4.35),FLOOR,true,axis)
	_guard_roof(center+axis.y*.03,Vector3(distance+.18,3.1,4.35),axis)
	for s: float in [-1.0,1.0]:
		_box(center+Vector3(0,.68,s*2.12),Vector3(distance+.17,1.30,.25),FRAME,true,axis)
		_box(center+Vector3(0,1.31,s*2.11),Vector3(distance+.19,.12,.26),LAMP,false,axis)

func _platform(w: float,d: float,y: float) -> void:
	var side_span := w*.5-STAIR_RADIUS_X
	var end_span := d*.5-STAIR_END
	for side: float in [-1.0,1.0]:
		_box(Vector3(side*(STAIR_RADIUS_X+side_span*.5),y-.19,0),Vector3(side_span,.38,d),FLOOR)
		_box(Vector3(0,y-.19,side*(STAIR_END+end_span*.5)),Vector3(STAIR_RADIUS_X*2,.38,end_span),FLOOR)
		_box(Vector3(side*STAIR_RADIUS_X,y+.52,0),Vector3(.17,1.04,(STAIR_END*2)-3.4),FRAME)
		_box(Vector3(side*STAIR_RADIUS_X,y+1.06,0),Vector3(.21,.09,(STAIR_END*2)-3.4),STRIPE,false)

func _ramp(a: Vector3,b: Vector3,width: float) -> void:
	var delta := b-a
	var axis := Vector3(0,0,-1) if delta.z<0.0 else Vector3(0,0,1)
	var angle := -atan2(delta.y,absf(delta.z))*axis.z
	var tilt := Basis(Vector3.RIGHT,angle)
	var at := (a+b)*.5 - tilt.y*.19
	_box(at,Vector3(width,.38,delta.length()+.12),FLOOR,true,tilt)
	for side: float in [-1.0,1.0]:
		_box(at+Vector3(side*width*.5,0,0)+tilt.y*.24,Vector3(.11,.06,delta.length()),STRIPE,false,tilt)

func _ramp_rail(a: Vector3,b: Vector3) -> void:
	var delta := b-a
	var angle := -atan2(delta.y,absf(delta.z))*signf(delta.z)
	_box((a+b)*.5,Vector3(.24,.26,delta.length()),FRAME,true,Basis(Vector3.RIGHT,angle))

func _service_paving(area: Rect2, center: Vector2) -> void:
	# The carrier keeps the same elevation/material through intersections;
	# alleys meet its shoulder, rather than overlap it coplanarly.
	var half := Road.HALF_WIDTH
	for x: Vector2 in [Vector2(area.position.x,minf(area.end.x,center.x-half)),Vector2(maxf(area.position.x,center.x+half),area.end.x)]:
		for y: Vector2 in [Vector2(area.position.y,minf(area.end.y,center.y-half)),Vector2(maxf(area.position.y,center.y+half),area.end.y)]:
			_pave(Vector2(x.x,y.x),Vector2(x.y,y.y),Color("#424646"))

# Do not draw an edge across flush service alleys, the core crossing or gates.
static func _arterial_edge_clear(lo: Vector2,hi: Vector2,center: Vector2,area: Rect2,along_x: bool) -> bool:
	if area.size.x<16.0 or area.size.y<16.0:
		return false
	var start := (lo.x-center.x) if along_x else (lo.y-center.y)
	var end := (hi.x-center.x) if along_x else (hi.y-center.y)
	var limit := SIDE*.5-ROAD_EDGE_GATE_BUFFER
	if maxf(absf(start),absf(end))>=limit or (start<CLEAR_AXIS and end> -CLEAR_AXIS):
		return false
	var alley := area.get_center()-center
	var across := alley.y if along_x else alley.x
	var crossing := alley.x if along_x else alley.y
	# A 7.4m-wide parallel alley can share the asphalt's edge. The
	# crossing buffer includes the painted strips in _street_details.
	return absf(across)>Road.HALF_WIDTH+3.7+.30 and (
		end<crossing-ROAD_EDGE_ALLEY_BUFFER or start>crossing+ROAD_EDGE_ALLEY_BUFFER)

func _through_roads(tile: Rect2,center: Vector2,draw_relief: bool=true) -> MeshInstance3D:
	var road := SurfaceTool.new()
	road.begin(Mesh.PRIMITIVE_TRIANGLES)
	var count := 0
	var step := tile.size/16.0
	if step.x<=.0001 or step.y<=.0001:
		return null
	var ground_cache: Dictionary = {}
	var district := build_bounds(tile.position,tile.size,center)
	for line: Array in Road.fort_arterials(center,SIDE):
		var mark: bool = line[5]
		var stripe := Road.footprint(line)
		var axis: Vector2 = line[1]-line[0]
		var along_x := absf(axis.x)>absf(axis.y)
		if not Road.overlaps(stripe,tile.position,tile.end):
			continue
		var lo := Vector2i(((Vector2(stripe.lower)-tile.position)/step).floor()).clamp(Vector2i.ZERO,Vector2i.ONE*15)
		var hi := Vector2i(((Vector2(stripe.upper)-tile.position)/step).floor()).clamp(Vector2i.ZERO,Vector2i.ONE*15)
		for y in range(lo.y,hi.y+1):
			for x in range(lo.x,hi.x+1):
				var start := tile.position+Vector2(x,y)*step
				var right := start+Vector2(step.x,0)
				var rear := start+Vector2(0,step.y)
				var far := start+step
				for point: Vector2 in [start,right,rear,far]:
					if not ground_cache.has(point):
						ground_cache[point] = float(_terrain.call(point))
				var lip := draw_relief and mark and _arterial_edge_clear(start,far,center,district,along_x)
				count += Road.emit_triangle(road,stripe,PackedVector2Array([start,rear,right]),
					Vector3(ground_cache[start],ground_cache[rear],ground_cache[right]),_origin,Road.DRAW_BIAS,mark,lip)
				count += Road.emit_triangle(road,stripe,PackedVector2Array([rear,far,right]),
					Vector3(ground_cache[rear],ground_cache[far],ground_cache[right]),_origin,Road.DRAW_BIAS,mark,lip)
	return Road.mesh_instance(road,"DistrictThroughRoad") if count>0 else null

func _pave(a: Vector2,b: Vector2,c: Color) -> void:
	if a.x>=b.x or a.y>=b.y:
		return
	var size := b-a
	var seg_x := maxi(1,ceili(size.x/8.0))
	var seg_y := maxi(1,ceili(size.y/8.0))
	var along := Vector2.DOWN if size.y>=size.x else Vector2.RIGHT
	var center := (a+b)*.5
	var coating := Color(0.0,0.0,1.0) if c.r>0.50 else Color.BLACK
	for j in seg_y:
		for i in seg_x:
			var nw := a+Vector2((b.x-a.x)*i/seg_x,(b.y-a.y)*j/seg_y)
			var se := a+Vector2((b.x-a.x)*(i+1)/seg_x,(b.y-a.y)*(j+1)/seg_y)
			var ne := Vector2(se.x,nw.y)
			var sw := Vector2(nw.x,se.y)
			for p: Vector2 in [nw,sw,ne,sw,se,ne]:
				var local := p-_origin
				_road.set_uv(Vector2((p-center).dot(along.orthogonal()),p.dot(along)))
				_road.set_color(coating)
				_road.add_vertex(Vector3(local.x,float(_terrain.call(p))+_road_y,-local.y))
				_road_faces += 1

func _sign(at: Vector3,words: String,pixel: float,safe_area: Vector2) -> void:
	var sign := Label3D.new()
	sign.position = _at+_basis*at
	sign.rotation.y = _basis.get_euler().y
	sign.text = words
	sign.pixel_size = pixel
	sign.font_size = 37
	sign.modulate = Color("#d8f2e7")
	sign.outline_size = 3
	sign.visibility_range_end = 65.0
	SignFit.fit(sign,safe_area)
	_root.add_child(sign)

func _guard_roof(deck: Vector3,size: Vector3,orientation: Basis=Basis.IDENTITY) -> void:
	var pose := Transform3D(_basis*orientation,_at+_basis*(deck+orientation.y*size.y*.5))
	_roof_guards.append([size,pose])

func _box(p: Vector3,dims: Vector3,type: int,solid: bool=true,basis: Basis=Basis.IDENTITY) -> void:
	var rotated := _basis*basis
	var aligned := _at+_basis*p
	_parts[type].append(Transform3D(rotated.scaled_local(dims),aligned))
	if solid:
		_colliders.append([dims,Transform3D(rotated,aligned)])

func _flush() -> void:
	if _unit_meshes.is_empty():
		for i in range(FIRED):
			var asset: Mesh = CHAMFER.make(0.013 if i==FRAME else 0.009) if i in [HULL,PANEL,FRAME,CAST,BRICK] else BoxMesh.new()
			if asset is BoxMesh:
				asset.size = Vector3.ONE
			if i in [LAMP,SIGNAGE,STRIPE]:
				var light := StandardMaterial3D.new()
				light.albedo_color = Color(COLORS[i])
				light.roughness = 0.63
				light.emission_enabled = i != STRIPE
				light.emission = light.albedo_color
				light.emission_energy_multiplier = 0.61
				asset.surface_set_material(0,light)
			else:
				var finish := ShaderMaterial.new()
				finish.shader = FIELD_FINISH
				var key: StringName = MATERIAL_KEYS.get(i,&"chipped_enamel")
				SURFACES.finish(finish,key,.45,.41 if VARIANTS.has(i) else .36)
				finish.set_shader_parameter(&"paint",Color.WHITE if VARIANTS.has(i) else Color(COLORS[i]))
				finish.set_shader_parameter(&"district_variants",VARIANTS.has(i))
				finish.set_shader_parameter(&"instanced_color",VARIANTS.has(i))
				finish.set_shader_parameter(&"architectural_scale",.32 if i in [HULL,PANEL,FRAME,CAST,BRICK] else (.45 if i==GLASS else 1.0))
				finish.set_shader_parameter(&"finish", 3 if i==GLASS else (4 if i==FLOOR else (1 if i in [CAST,BRICK] else 0)))
				asset.surface_set_material(0,finish)
			_unit_meshes.append(asset)
	if _road_faces>0:
		_road.generate_normals()
		var deck := MeshInstance3D.new()
		deck.name = "DistrictPaving"
		deck.mesh = _road.commit()
		deck.material_override = Road.material()
		deck.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		_root.add_child(deck)
	for i in range(FIRED):
		var types: Array = [i]
		types.append_array(VARIANTS.get(i,[]))
		var instances := 0
		for style: int in types:
			instances+=_parts[style].size()
		if instances==0:
			continue
		var mesh := MultiMesh.new()
		mesh.transform_format = MultiMesh.TRANSFORM_3D
		mesh.mesh = _unit_meshes[i]
		mesh.use_colors = VARIANTS.has(i)
		mesh.use_custom_data = VARIANTS.has(i)
		mesh.instance_count = instances
		var n := 0
		for style: int in types:
			var id: int = SURFACES.id(MATERIAL_KEYS.get(style,&"chipped_enamel"))
			for pose: Transform3D in _parts[style]:
				mesh.set_instance_transform(n,pose)
				if mesh.use_custom_data:
					mesh.set_instance_custom_data(n,Color(float(id+1)/255.0,1.0 if style!=i else 0.0,0.0,1.0))
					mesh.set_instance_color(n,Color(COLORS[style]))
				n+=1
		var batch := MultiMeshInstance3D.new()
		batch.multimesh = mesh
		batch.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		_root.add_child(batch)
	_root.set_meta(&"fortress_shape_count",_colliders.size())
	_root.set_meta(&"fortress_shapes",_colliders)
	_root.set_meta(&"fortress_guard_roof_shapes",_roof_guards)
	if not _defer_solids:
		set_solid(_root,true)

static func set_solid(district: Node3D,enabled: bool) -> void:
	var existing := district.get_node_or_null("FortressArchitecture") as StaticBody3D
	if is_instance_valid(existing):
		existing.collision_layer = 1 if enabled else 0
		var roof := district.get_node_or_null("FortressGuardRoofBounds") as StaticBody3D
		if is_instance_valid(roof):
			roof.collision_layer = ROOF_GUARD_MASK if enabled else 0
		return
	if not enabled:
		return
	var solid := StaticBody3D.new()
	solid.name = "FortressArchitecture"
	solid.set_meta(&"crackshot_surface_id",SURFACES.id(&"cinder_block"))
	solid.collision_layer = 1
	solid.collision_mask = 0
	var shapes: Array = district.get_meta(&"fortress_shapes",[])
	# A single tree of static triangle bounds rather than hundreds of
	# registered shape objects for each high-rise tile in the live ring.
	var faces := PackedVector3Array()
	faces.resize(shapes.size()*36)
	var cursor := 0
	const CORNERS := [Vector3(-1,-1,-1),Vector3(1,-1,-1),Vector3(-1,1,-1),Vector3(1,1,-1),
		Vector3(-1,-1,1),Vector3(1,-1,1),Vector3(-1,1,1),Vector3(1,1,1)]
	const TRIANGLES := [0,2,1,1,2,3,4,5,6,5,7,6,0,4,2,4,6,2,1,3,5,3,7,5,2,6,3,3,6,7,0,1,4,1,5,4]
	var vertices: Array[Vector3] = []
	vertices.resize(8)
	for part: Array in shapes:
		var half: Vector3 = part[0]*.5
		var pose: Transform3D = part[1]
		for i in 8:
			vertices[i] = pose*(half*CORNERS[i])
		for i: int in TRIANGLES:
			faces[cursor] = vertices[i]
			cursor += 1
	var mesh := ConcavePolygonShape3D.new()
	mesh.set_faces(faces)
	mesh.backface_collision = true
	var shape := CollisionShape3D.new()
	shape.shape = mesh
	solid.add_child(shape)
	district.add_child(solid)
	var marked: Array = district.get_meta(&"fortress_guard_roof_shapes",[])
	if not marked.is_empty():
		var barrier := StaticBody3D.new()
		barrier.name = "FortressGuardRoofBounds"
		barrier.collision_layer = ROOF_GUARD_MASK
		barrier.collision_mask = 0
		for part: Array in marked:
			var fit := CollisionShape3D.new()
			var box := BoxShape3D.new()
			box.size = part[0]
			fit.shape = box
			fit.transform = part[1]
			barrier.add_child(fit)
		district.add_child(barrier)
