extends RefCounted
## Surveyed Windows-only relay locations on the same coordinates as the Basin.
## IDs are campaign keys. Keep them and the previously published Basin entries stable.
const SITES := [
	{"id":&"frontier_relay_farwash","title":"Farwash Tower","position":Vector2(-8715,-3344),"floors":16,"profile":2},
	{"id":&"frontier_relay_sunspoke","title":"Sunspoke Tower","position":Vector2(1286,-2933),"floors":20,"profile":5},
	{"id":&"frontier_relay_longnight","title":"Longnight Tower","position":Vector2(-9126,14192),"floors":24,"profile":8},
	{"id":&"frontier_relay_glasswind","title":"Glasswind Tower","position":Vector2(8410,12274),"floors":27,"profile":10},
]

static func clears_foundation(at: Vector2) -> bool:
	for site: Dictionary in SITES:
		if at.distance_squared_to(site.position) < 27.0 * 27.0:
			return false
	return true
