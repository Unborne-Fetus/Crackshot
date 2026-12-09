extends SceneTree
const SleevePreview := preload("res://tests/sleeve_preview_regression.gd")
const LadderPitch := preload("res://tests/ladder_pitch_regression.gd")
const NavigationFit := preload("res://tests/navigation_fit_regression.gd")
const RewardRegression := preload("res://tests/reward_notice_regression.gd")
const SelectorRegression := preload("res://tests/selector_traversal_regression.gd")
const Map = preload("res://scripts/hud_minimap.gd")
const World = preload("res://scripts/open_world.gd")
const Bore = preload("res://scripts/frontier_tunnels.gd")
const Game = preload("res://main.tscn")
const Arena = preload("res://scripts/arena.gd")
var failures := 0

func _initialize() -> void:
	call_deferred("_run")

func check(ok: bool, topic: String) -> void:
	if not ok:
		failures += 1
		printerr("MINIMAP FAIL: ",topic)

func _station_line_distance(lines:PackedVector2Array,point:Vector2) -> float:
	var distance:=INF
	for i in range(0,lines.size(),2):
		distance=minf(distance,Geometry2D.get_closest_point_to_segment(point,lines[i],lines[i+1]).distance_to(point))
	return distance

func _verify_bore_overlay(minimap: Control,world: Node3D) -> void:
	var verified := 0
	for bore: Dictionary in world._tunnels:
		var lo: float = bore.roof_first
		var hi: float = bore.roof_last
		var center: Vector2 = bore.a+bore.dir*lerpf(lo,hi,.5)
		var deck := Bore.deck(bore,lerpf(lo,hi,.5))
		var other: Dictionary = minimap._bore_on_other_level(center,deck+Bore.ROOF_HEIGHT+1.0)
		check(not other.is_empty() and not minimap._bore_on_other_level(center,deck-10.0).is_empty(),
			"roof and below-deck positions select the buried layer")
		check(minimap._bore_on_other_level(center,deck).is_empty()
			and minimap._bore_on_other_level(center,deck+3.0).is_empty(),"deck and normal hops keep the road guide")
		if other.is_empty():
			continue
		var actual := PackedVector2Array()
		for route: PackedVector2Array in world._road_courseways.values():
			for i in range(1,route.size()):
				var a := route[i-1]
				var b := route[i]
				if absf(a.direction_to(b).dot(bore.dir))>.999 and center.distance_to(
					Geometry2D.get_closest_point_to_segment(center,a,b))<.03:
					actual.append(a)
					actual.append(b)
		var on_deck: PackedVector2Array = minimap._visible_segments(actual,center,Vector2.ZERO,74.0)
		var on_roof: PackedVector2Array = minimap._visible_segments(actual,center,Vector2.ZERO,74.0,other)
		check(not on_deck.is_empty() and on_roof!=on_deck,"actual indexed span looks different above its roof")
		for i in range(0,on_roof.size(),2):
			var map_px := (on_roof[i]+on_roof[i+1])*.5
			var world_at := center+Vector2(map_px.x,-map_px.y)*(Map.RANGE_M/74.0)
			var station := Bore.coordinates(bore,world_at).x
			check(station<=lo+.02 or station>=hi-.02,"no highlighted stretch under the roof")
		var open_a: Vector2 = bore.a+bore.dir*(lo-3.0)
		var open_b: Vector2 = bore.a+bore.dir*(hi+3.0)
		var forward: PackedVector2Array = Map._highlight_spans(open_a,open_b,other)
		var reverse: PackedVector2Array = Map._highlight_spans(open_b,open_a,other)
		check(forward.size()==4 and reverse.size()==4 and forward[0].is_equal_approx(reverse[3])
			and forward[1].is_equal_approx(reverse[2]) and forward[2].is_equal_approx(reverse[1])
			and forward[3].is_equal_approx(reverse[0]),"both road approaches remain in either route direction")
		check(Map._highlight_spans(center-bore.cross*30.0,center+bore.cross*30.0,other).size()==2,
			"crossing surface road remains visible")
		verified+=1
	check(verified==world._tunnels.size() and verified>=8,"every Basin bore exercises the HUD overlay")


func _run() -> void:
	SleevePreview.check_preview(root,check)
	check(Map.map_offset(Vector2(0,240),Vector2.ZERO,74).is_equal_approx(Vector2(0,-74)),"north stays at the top")
	check(Map.map_offset(Vector2(120,0),Vector2.ZERO,74).is_equal_approx(Vector2(37,0)),"east stays right at the correct scale")
	var outline := Map.district_outline(Vector2(20,40),10.0)
	check(outline.size()==8 and outline[0].is_equal_approx(Vector2(10,50)) and outline[7].is_equal_approx(outline[0]),"district footprint uses actual center and half-width")
	for i in range(0,outline.size(),2):
		check(is_equal_approx(outline[i].distance_to(outline[i+1]),20.0),"district perimeter edges have true width")
	check(Map.pin_edge_direction(Vector2(12,0),74).is_zero_approx() and Map.pin_edge_direction(Vector2(120,0),74)==Vector2.RIGHT,"only distant destinations receive a rim direction marker")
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
	SelectorRegression.check_traversal(game,check)
	var ladder := Marker3D.new()
	game.add_child(ladder)
	LadderPitch.check_pitch(ladder,check)
	ladder.free()
	RewardRegression.check_notices(game,check)
	await process_frame
	await process_frame
	check((game.touch_mode and game.minimap.offset_top>=34.0) or
		(not game.touch_mode and game.minimap.offset_top<30.0 and game.minimap.anchor_right==1.0),
		"desktop minimap keeps its upper margin; touch keeps the frame meter clear")
	game._layout_minimap_for(Vector2(390,844),true)
	var frame_meter := game.hud.get_node("FrameMeter") as Label
	check(game.minimap.offset_top>=frame_meter.position.y+frame_meter.size.y,
		"portrait minimap does not overlap the actual frame meter")
	game._layout_minimap()
	check(not game.hud.has_node("ScorePanel") and not game.score_label.is_visible_in_tree(),
		"in-play upper corner no longer shows the status plaque")
	var build_stamp := game.menu_card.get_node_or_null("PauseBuildStamp") as Label
	check(game.score_label.get_parent()==game.menu_card and build_stamp!=null and build_stamp.text.contains(game.version),
		"pause still shows field status and running version")
	var world = game.arena.open_world
	game.minimap._cache_station()
	var station_lines:Array[PackedVector2Array]=game.minimap._station_lines
	check(station_lines.size()==7,"minimap maps both hulls, bridge, both arrivals and two track rings")
	if station_lines.size()==7:
		check(station_lines[0].size()==20 and station_lines[1].size()==20,"eight-sided hull outlines preserve both split passage edges")
		check(station_lines[2].size()==4 and station_lines[3].size()==4,"two-sided bridge and approach")
		check(station_lines[4].size()==4,"port ramp has two edges and no apron marking")
		check(station_lines[5].size()==256 and station_lines[6].size()==252,"inner track rail stays closed and outer rail omits two open access chords")
		var hub:Node3D=world.base._new_hub
		var origin:Vector2=world._map(hub.global_position)
		var passages: Array[Array] = [
			[0,Vector3(-91,12,96),Vector3.BACK,5.8,"port ramp"],
			[1,Vector3(91,12,96),Vector3.BACK,5.8,"starboard ramp"],
			[0,Vector3(-66,12,0),Vector3.RIGHT,4.3,"port skybridge"],
			[1,Vector3(66,12,0),Vector3.RIGHT,4.3,"starboard skybridge"],
			[6,Vector3(-64,25.65,0),Vector3.RIGHT,3.0,"lift-to-track entry"],
		]
		for entry in passages:
			var at:Vector3=entry[1]
			var axis:Vector3=entry[2]
			var query:=PhysicsRayQueryParameters3D.create(hub.to_global(at-axis*.65),hub.to_global(at+axis*.65),1,[game.player.get_rid()])
			check(hub.get_world_3d().direct_space_state.intersect_ray(query).is_empty(),String(entry[4])+" is a physical passage")
			var at_map:Vector2=world._map(hub.to_global(at))
			check(_station_line_distance(station_lines[entry[0]],at_map)>float(entry[3]),
				String(entry[4])+" is not drawn closed on the minimap")
		var bridge_outline:PackedVector2Array=station_lines[2]
		for i in range(0,bridge_outline.size(),2):
			var side:float=-1.0 if i==0 else 1.0
			check(bridge_outline[i].distance_to(world._map(hub.to_global(Vector3(-67.02,0,side*4.38))))<.01 and bridge_outline[i+1].distance_to(world._map(hub.to_global(Vector3(71.89,0,side*4.38))))<.01,"bridge outline spans both real glazing necks to their doorway edges")
		var starboard_outline:PackedVector2Array=station_lines[3]
		check(absf(starboard_outline[0].distance_to(starboard_outline[2])-11.0)<.01 and absf(starboard_outline[1].distance_to(starboard_outline[3])-11.0)<.01,"starboard outline matches the actual eleven-meter paved lane at both ends")
		var lane:=hub.get_node("StarboardArrival/SlopingArrivalLane") as MeshInstance3D
		var mapped_vertices:=PackedVector2Array()
		for vertex:Vector3 in lane.mesh.get_faces():
			mapped_vertices.append(world._map(lane.to_global(vertex)))
		for endpoint:Vector2 in starboard_outline:
			var matched:=false
			for vertex:Vector2 in mapped_vertices:
				matched=matched or endpoint.distance_to(vertex)<.01
			check(matched,"starboard map endpoint matches a real pavement vertex")
		var port_outline:PackedVector2Array=station_lines[4]
		check(port_outline[0].is_equal_approx(world._map(hub.to_global(hub.PORT_RAMP_THRESHOLD+Vector3.LEFT*5.5))) and port_outline[1].is_equal_approx(world._map(hub.to_global(hub.PORT_RAMP_FOOT+Vector3.LEFT*5.5))),"port arrival outline uses actual threshold and ramp foot")
		check(port_outline.size()==4 and absf(port_outline[1].distance_to(port_outline[3])-11.0)<.01,"port outline stops where the two real pavement edges end")
		check(absf(station_lines[6][0].distance_to(origin)-64.0)<.01,"track mapped to actual world radius")
		var clipped:PackedVector2Array=game.minimap._visible_segments(station_lines[6],origin+Vector2(220,0),Vector2.ZERO,74)
		for point:Vector2 in clipped:
			check(point.length()<=71.51,"station linework obeys round clipping")
	var show_hub:Node3D=world.base._new_hub
	check(game.atlas.meridian_show_kind()==0,"no show badge during normal play")
	show_hub.set_underside_rainbow(true,.1)
	check(game.atlas.meridian_show_kind()==1,"YMCA map badge follows globe payload")
	show_hub.set_underside_rainbow(false,.1,true)
	check(game.atlas.meridian_show_kind()==2,"Kickstart map badge follows motorcycle payload")
	for i in 30:
		show_hub.set_underside_rainbow(false,.1,false)
	check(game.atlas.meridian_show_kind()==0,"ordinary map marker restores after show")
	_verify_bore_overlay(game.minimap,world)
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
	Input.action_press(&"move_forward")
	Input.action_press(&"move_left")
	Input.action_press(&"move_back")
	check(game.player._walking_input()==Vector2(0,-1) and game.player._bike_throttle()==1.0,
		"W keeps walking/riding forward on the atlas; map pan keys do not steer the player")
	Input.action_release(&"move_forward")
	check(game.player._walking_input()==Vector2.ZERO and game.player._bike_throttle()==0.0
		and game.arsenal.input_suspended,"releasing W or selecting map controls never fires or latches movement")
	Input.action_release(&"move_left")
	Input.action_release(&"move_back")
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
	NavigationFit.check_layout(game,check)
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
	var graph: Dictionary = game.atlas._road_network
	game.minimap._cache_route(sample+Vector2(72,0))
	check(game.atlas.road_preview_revision>revision and not graph.is_empty() and is_same(graph,game.atlas._road_network),
		"moving far enough refreshes routing without rebuilding the static road graph")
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
