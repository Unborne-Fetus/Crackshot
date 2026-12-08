extends RefCounted
## Surveyed Windows-only relay locations on the same coordinates as the Basin.
## IDs are campaign keys. Keep them and the previously published Basin entries stable.
const SITES := [
	{"id":&"frontier_relay_farwash","title":"Farwash Tower","position":Vector2(-8715,-3344),"floors":16,"profile":2},
	{"id":&"frontier_relay_sunspoke","title":"Sunspoke Tower","position":Vector2(1286,-2933),"floors":20,"profile":5},
	{"id":&"frontier_relay_longnight","title":"Longnight Tower","position":Vector2(-9126,14192),"floors":24,"profile":8},
	{"id":&"frontier_relay_glasswind","title":"Glasswind Tower","position":Vector2(8410,12274),"floors":27,"profile":10},

	# Broad travel gaps between the frontier's settled routes; these are real
	# summit relays and use the same commander/unlock path as the original four.
	{"id":&"frontier_relay_saltglass","title":"Saltglass Tower","position":Vector2(-8480,-100),"floors":18,"profile":3},
	{"id":&"frontier_relay_marten","title":"Marten Tower","position":Vector2(-3670,-3265),"floors":20,"profile":7},
	{"id":&"frontier_relay_stillflint","title":"Stillflint Tower","position":Vector2(5650,-3910),"floors":24,"profile":0},
	{"id":&"frontier_relay_wakeridge","title":"Wakeridge Tower","position":Vector2(5870,8755),"floors":16,"profile":4},
	{"id":&"frontier_relay_dawnweft","title":"Dawnweft Tower","position":Vector2(4050,14050),"floors":29,"profile":6},
	{"id":&"frontier_relay_ironlace","title":"Ironlace Tower","position":Vector2(-5790,14615),"floors":22,"profile":9},
	{"id":&"frontier_relay_cinderwatch","title":"Cinderwatch Tower","position":Vector2(-9640,10500),"floors":26,"profile":1},
]

# Outer Windows scenery checks this for hundreds of cover samples per
# streamed tile. Register only bins that intersect an exclusion AABB;
# keep the collision-free radius itself exactly circular.
const FOUNDATION_RADIUS := 27.0
const FOUNDATION_CELL := 128.0
static var _foundation_bins: Dictionary[Vector2i, PackedVector2Array] = _index_foundations()

static func _foundation_cell(at: Vector2) -> Vector2i:
	return Vector2i((at/FOUNDATION_CELL).floor())

static func _index_foundations() -> Dictionary[Vector2i, PackedVector2Array]:
	var bins: Dictionary[Vector2i, PackedVector2Array] = {}
	var pad := Vector2.ONE*FOUNDATION_RADIUS
	for site: Dictionary in SITES:
		var center: Vector2 = site.position
		var lo := _foundation_cell(center-pad)
		var hi := _foundation_cell(center+pad)
		for y in range(lo.y,hi.y+1):
			for x in range(lo.x,hi.x+1):
				var key := Vector2i(x,y)
				var candidates: PackedVector2Array = bins.get_or_add(key,PackedVector2Array())
				candidates.append(center)
				bins[key] = candidates
	return bins

static func clears_foundation(at: Vector2) -> bool:
	var key := _foundation_cell(at)
	if _foundation_bins.has(key):
		for center: Vector2 in _foundation_bins[key]:
			if at.distance_squared_to(center)<FOUNDATION_RADIUS*FOUNDATION_RADIUS:
				return false
	return true
