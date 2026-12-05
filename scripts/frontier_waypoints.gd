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

static func clears_foundation(at: Vector2) -> bool:
	for site: Dictionary in SITES:
		if at.distance_squared_to(site.position) < 27.0 * 27.0:
			return false
	return true
