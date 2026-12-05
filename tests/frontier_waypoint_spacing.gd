extends SceneTree
## Regression for the seven sparse follow-up relays, independent of roads.
const World = preload("res://scripts/open_world.gd")
const Frontier = preload("res://scripts/frontier_waypoints.gd")
const Friendly = preload("res://scripts/friendly_frontier.gd")
const Towers = preload("res://scripts/waypoint_towers.gd")
const FIRST_FOUR := {
	&"frontier_relay_farwash": Vector2(-8715,-3344),
	&"frontier_relay_sunspoke": Vector2(1286,-2933),
	&"frontier_relay_longnight": Vector2(-9126,14192),
	&"frontier_relay_glasswind": Vector2(8410,12274),
}
var _failures := 0

func _initialize() -> void:
	call_deferred("_run")

func _expect(ok: bool, message: String) -> void:
	if not ok:
		_failures += 1
		printerr("FRONTIER WAYPOINT SPACING FAIL: ",message)

func _run() -> void:
	var web := World.new()
	web.expansion_mode = 0
	root.add_child(web)
	var windows := World.new()
	windows.expansion_mode = 1
	root.add_child(windows)
	var web_relays := Towers.new()
	var win_relays := Towers.new()
	root.add_child(web_relays)
	root.add_child(win_relays)
	web_relays.setup(web)
	win_relays.setup(windows)
	_expect(Frontier.SITES.size()==11,"eleven frontier relays after adding seven")
	var seen: Dictionary = {}
	var separated: Array[Vector2] = []
	for row: Dictionary in Friendly.SITES:
		separated.append(row.position)
	for row: Dictionary in Frontier.SITES:
		var id: StringName = row.id
		var p: Vector2 = row.position
		_expect(not seen.has(id),"unique campaign key: %s" % id)
		seen[id] = true
		_expect(web_relays.get_title(id).is_empty() and win_relays.get_title(id)==row.title,"Windows-only destination %s" % id)
		_expect(windows.map_bounds().grow(-150.0).has_point(p) and not web.map_bounds().grow(350.0).has_point(p),
			"%s is safely within the new frontier band" % id)
		if FIRST_FOUR.has(id):
			_expect(p==FIRST_FOUR[id],"previous outer destination must not move: %s" % id)
		for previous: Vector2 in separated:
			_expect(p.distance_to(previous)>=1750.0,"no outer marker clusters near %s" % id)
		separated.append(p)
		_expect(not win_relays.landing(id).is_finite(),"locked tower may not grant travel: %s" % id)
		var low := INF
		var high := -INF
		for dx: float in [-5.2,0.0,5.2]:
			for dy: float in [-11.7,0.0,11.7]:
				var height := windows._rendered_height(p+Vector2(dx,dy))
				low = minf(low,height)
				high = maxf(high,height)
		_expect(low>World.WATER_LEVEL+2.0 and high-low<3.35,"dry, reachable support surface under %s" % id)
		if not FIRST_FOUR.has(id):
			var runtime: Dictionary = win_relays._items[id]
			var approach: Vector3 = win_relays._access_point(runtime)
			win_relays.update_view(approach,true)
			var live := win_relays._live.get(id) as Node3D
			_expect(is_instance_valid(live) and live.has_node("RelayLadder") and win_relays._live.size()==1,
				"nearby tower has a real ladder and bounded streaming: %s" % id)
	_expect(seen.size()==11,"all catalog records are independently addressable")
	win_relays.free()
	web_relays.free()
	windows.free()
	web.free()
	if _failures==0:
		print("CRACKSHOT FRONTIER WAYPOINT SPACING PASS")
	quit(int(_failures != 0))
