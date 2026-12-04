extends SceneTree
const Map = preload("res://scripts/hud_minimap.gd")
const World = preload("res://scripts/open_world.gd")
const Game = preload("res://main.tscn")
const Arena = preload("res://scripts/arena.gd")
var failures := 0

func _initialize() -> void:
	call_deferred("_run")

func check(ok: bool, topic: String) -> void:
	if not ok:
		failures += 1
		printerr("MINIMAP FAIL: ",topic)

func _run() -> void:
	check(Map.map_offset(Vector2(0,240),Vector2.ZERO,74).is_equal_approx(Vector2(0,-74)),"north stays at the top")
	check(Map.map_offset(Vector2(120,0),Vector2.ZERO,74).is_equal_approx(Vector2(37,0)),"east stays right at the correct scale")
	var crossing := Map.clip_line(Vector2(-100,0),Vector2(100,0),74)
	check(crossing.size()==2 and crossing[0].is_equal_approx(Vector2(-74,0)) and crossing[1].is_equal_approx(Vector2(74,0)),
		"a crossing road is clipped exactly at the rim")
	check(Map.clip_line(Vector2(-100,80),Vector2(100,80),74).is_empty(),"out-of-range roads never get drawn")
	var game := Game.instantiate()
	game.campaign_save_path = "user://minimap-test-campaign.cfg"
	game.reward_save_path = "user://minimap-test-rewards.cfg"
	root.add_child(game)
	await process_frame
	check(not game.minimap.visible,"title screen hides minimap")
	game._start(true)
	game._apply_capture_state(1.0,true)
	game._update_atlas()
	check(game.minimap.visible and game.minimap.mouse_filter==Control.MOUSE_FILTER_IGNORE,"minimap appears in Meridian without blocking controls")
	await process_frame
	await process_frame
	var world = game.arena.open_world
	var route: PackedVector2Array = world._road_courseways[Vector2i(World.HUB_SITE,16)]
	var sample: Vector2 = route[route.size()/2]
	game.minimap._cache_roads(sample)
	var cached: PackedVector2Array = game.minimap._road_lines
	check(cached.size()>=2 and cached.size()%2==0,"minimap loads real road segments near the world position")
	game.minimap._cache_roads(sample+Vector2.ONE)
	check(game.minimap._road_center.is_equal_approx(sample) and game.minimap._road_lines==cached,"small movement does not rebuild road cache")
	game._set_atlas_open(true)
	game._update_atlas()
	check(not game.minimap.visible,"full atlas suppresses the duplicate HUD map")
	game._set_atlas_open(false)
	game._update_atlas()
	check(game.minimap.visible,"closing the atlas restores the HUD map")
	game.current_range = Arena.RangeId.WORLD
	var here: Vector2 = world._map(game.player.global_position)
	game.atlas.navigation_pin = here+Vector2(400,0)
	game.atlas.navigation_pin_title = "Farlight Colony"
	game.player.rotation.y = -PI*.5
	game.player.camera.global_basis = Basis.IDENTITY
	game._update_atlas()
	check(game.navigation_title.visible and game.navigation_title.text=="FARLIGHT COLONY"
		and game.navigation_hint.text=="RIGHT  /  0.25 MI","walking guidance uses camera heading and shows the named destination")
	game._layout_navigation_for(Vector2(1152,2045))
	check(game.navigation_title.get_theme_font_size("font_size")>=32
		and game.navigation_hint.get_theme_font_size("font_size")>=34,"portrait navigation text scales with the logical canvas")
	game._layout_navigation_for(Vector2(1152,648))
	check(game.navigation_hint.get_theme_font_size("font_size")==14,"landscape restores compact guidance")
	game.player._set_motorcycle_active(true)
	game.player.camera.global_basis = Basis.IDENTITY
	game._update_atlas()
	check(game.navigation_hint.text=="AHEAD  /  0.25 MI","riding guidance follows the bike when free look faces another direction")
	game.gear_wheel.show()
	game._update_atlas()
	check(not game.navigation_title.visible and not game.navigation_hint.visible and not game.minimap.visible,
		"gear selection suppresses the full navigation overlay")
	game.gear_wheel.hide()
	game.player._set_motorcycle_active(false)
	game.atlas._clear_pin()
	game._update_atlas()
	check(not game.navigation_title.visible and not game.navigation_hint.visible,"clearing a pin removes both lines")
	# Pin an actual site and start on an authored road. The HUD prefix
	# should match the same world-space result the full-screen Atlas uses.
	var colony: Vector2 = World.POIS[23][1]
	game.atlas._pin_at(game.atlas._screen(colony,game.atlas._map_rect()),-1,23)
	game.minimap._cache_route(sample)
	var local: PackedVector2Array = game.minimap._route_lines.duplicate()
	check(local.size()>=2 and local.size()%2==0,"named pin highlights nearby real roads")
	var full: Array[PackedVector2Array] = game.atlas.road_preview_for(sample)
	var full_points := 0
	var indexed_segments := {}
	for path: PackedVector2Array in full:
		full_points += 2*(path.size()-1)
		for i in range(1,path.size()):
			indexed_segments[Vector4(path[i-1].x,path[i-1].y,path[i].x,path[i].y)] = true
	var connected := 0
	for i in range(0,local.size(),2):
		connected += int(indexed_segments.has(Vector4(local[i].x,local[i].y,local[i+1].x,local[i+1].y)))
	check(full_points>local.size() and connected*2==local.size(),"minimap clips the shared route, with no fabricated link")
	var guide: PackedVector2Array = game.minimap._visible_segments(local,sample,Vector2.ZERO,74)
	var safe := not guide.is_empty()
	for point: Vector2 in guide:
		safe = safe and point.length()<=71.51
	check(safe,"highlight stays inside minimap rim")
	var revision: int = game.atlas.road_preview_revision
	game.atlas._update_route_preview(sample,Rect2(0,0,500,500))
	game.minimap._cache_route(sample+Vector2.ONE)
	check(game.atlas.road_preview_revision==revision and game.minimap._route_lines==local,
		"opening or resizing Atlas and small motion do not recompute routing")
	game.minimap._cache_route(colony+Vector2(10,0))
	check(game.minimap._route_lines.is_empty(),"arrival stops highlighting the route")
	game.minimap._cache_route(sample)
	check(not game.minimap._route_lines.is_empty(),"moving back outside the arrival zone restores the route")
	game.atlas._clear_pin()
	game.minimap._cache_route(sample)
	check(game.minimap._route_lines.is_empty(),"clearing the pin clears the local route immediately")
	game._pause(false)
	game._update_atlas()
	check(not game.minimap.is_visible_in_tree(),"pausing hides minimap")
	game.queue_free()
	if failures==0:
		print("CRACKSHOT MINIMAP PASS: round clipping, north-up scale, cached real road segments, and HUD mode integration")
	quit(0 if failures==0 else 1)
