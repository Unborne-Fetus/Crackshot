extends SceneTree

const Atlas := preload("res://scripts/basin_atlas.gd")
const World := preload("res://scripts/open_world.gd")
const Route := preload("res://scripts/atlas_route.gd")
const Towers := preload("res://scripts/waypoint_towers.gd")
const Tunnel := preload("res://scripts/frontier_tunnels.gd")
var failures := 0
var travels: Array[StringName] = []

func _initialize() -> void:
	call_deferred("_run")

func expect(ok: bool, label: String) -> void:
	if not ok:
		failures += 1
		printerr("WAYPOINT ATLAS FAIL: ",label)

func key(code: Key) -> InputEventKey:
	var event := InputEventKey.new()
	event.physical_keycode = code
	event.pressed = true
	return event

func move_at(atlas: Control,point: Vector2) -> bool:
	var event := InputEventMouseMotion.new()
	event.relative = point-atlas._cursor
	return atlas.handle_atlas_input(event)

func click_at(atlas: Control, button := MOUSE_BUTTON_LEFT) -> bool:
	var event := InputEventMouseButton.new()
	event.button_index = button
	event.pressed = true
	return atlas.handle_atlas_input(event)

func _run() -> void:
	var world_road := preload("res://scripts/frontier_road.gd")
	var full_stroke: Vector2 = world_road.map_stroke(.04)
	var local_stroke: Vector2 = world_road.map_stroke(.38)
	var large_stroke: Vector2 = world_road.map_stroke(1.20,1.25)
	expect(is_equal_approx(full_stroke.x,2.25) and full_stroke.y>1.0 and full_stroke.y<full_stroke.x,
		"world atlas retains a legible two-tone road at subpixel physical scale")
	expect(is_equal_approx(local_stroke.x,2.0*world_road.HALF_WIDTH*.38) and local_stroke.y<local_stroke.x
		and local_stroke.y>full_stroke.y and large_stroke.x<=7.01,
		"local road width follows physical width within a bounded UI budget")
	expect(world_road.MAP_SHOULDER.get_luminance()-world_road.MAP_DECK.get_luminance()>.18,
		"mineral shoulders are distinguishable from the slate road deck")
	var first := PackedVector2Array([Vector2(0,0),Vector2(22,10),Vector2(100,10)])
	var last := PackedVector2Array([Vector2(105,15),Vector2(155,15),Vector2(180,25)])
	var roads := {Vector2i(0,1):first,Vector2i(1,2):last,
		Vector2i(0,2):PackedVector2Array([Vector2(0,0),Vector2(-90,-90),Vector2(180,25)])}
	var suggestion := Route.suggest(roads,Vector2(45,13),2,3)
	expect(suggestion.size()==2 and suggestion[0]==PackedVector2Array([Vector2(45,10),Vector2(100,10)])
		and suggestion[1]==last,"route joins at the nearest course and follows shorter authored road spans without drawing an invented connector")
	var toward_start := Route.suggest(roads,Vector2(45,13),0,3)
	expect(toward_start.size()==1 and toward_start[0]==PackedVector2Array([Vector2(45,10),Vector2(22,10),Vector2(0,0)]),
		"the same course can be previewed backwards toward the closer destination")
	expect(Route.suggest(roads,Vector2(45,13),3,4).is_empty(),"an isolated landmark does not generate a bogus road route")
	var near_tie := {Vector2i(0,1):PackedVector2Array([Vector2.ZERO,Vector2(100,0)]),
		Vector2i(2,1):PackedVector2Array([Vector2(0,.009),Vector2(1,.009)])}
	var pruned := Route.suggest_network(Route.build_network(near_tie,3),Vector2.ZERO,1)
	expect(pruned.size()==1 and pruned[0][0].is_equal_approx(Vector2(0,.009)),
		"culling preserves the shorter route when the nearest roads are within one cm")
	near_tie[Vector2i(2,1)] = PackedVector2Array([Vector2(0,.02),Vector2(1,.02)])
	pruned = Route.suggest_network(Route.build_network(near_tie,3),Vector2.ZERO,1)
	expect(pruned.size()==1 and pruned[0][0].is_zero_approx(),
		"culling keeps the nearest road when the shorter route lies outside the tie tolerance")
	var bent: Array[PackedVector2Array] = [PackedVector2Array([Vector2(0,0),Vector2(0,32),Vector2(32,32)]),
		PackedVector2Array([Vector2(74,54),Vector2(74,0)])]
	expect(Route.local_bearing(bent,Vector2.ZERO).is_equal_approx(Vector2(0,22)),
		"local HUD follows an initial road leg even if the final pin is directly east")
	expect(Route.local_bearing(bent,Vector2(23,8)).is_equal_approx(Vector2(-23,0)),
		"off-road position near the route points to the road edge")
	expect(Route.local_bearing(bent,Vector2(31,32)).is_zero_approx(),
		"local HUD drops to pin-only at the end of discontinuous pavement")
	expect(Route.local_bearing(bent,Vector2(32,-80)).is_zero_approx(),
		"an off-road position gets no invented route cue")
	var connected: Array[PackedVector2Array] = [
		PackedVector2Array([Vector2(0,0),Vector2(0,3)]),
		PackedVector2Array([Vector2(0,3),Vector2(40,3)])]
	expect(Route.local_bearing(connected,Vector2.ZERO).is_equal_approx(Vector2(19,3)),
		"an actual shared endpoint carries the cue around a turn")
	expect(Route.local_bearing(connected,Vector2(11,3)).is_equal_approx(Vector2(22,0))
		and connected[0].size()==2,
		"the cue follows the cached route after the turn without mutating its Atlas spans")
	var incomplete: Array[PackedVector2Array] = [
		connected[0],PackedVector2Array([Vector2(0,3.2),Vector2(40,3.2)])]
	expect(Route.local_bearing(incomplete,Vector2.ZERO).is_zero_approx(),
		"a close but disconnected road end never becomes a fictional guide")
	var atlas := Atlas.new()
	atlas.size = Vector2(1152,648)
	root.add_child(atlas)
	atlas.travel_requested.connect(func(id: StringName): travels.append(id))
	var online := {"id":&"online","title":"West Ridge","map":Vector2(-400,World.SIDE_METERS*0.5),"unlocked":true}
	var locked := {"id":&"locked","title":"East Ridge","map":Vector2(400,World.SIDE_METERS*0.5),"unlocked":false}
	var meridian_station:Dictionary={"id":&"meridian","title":"MERIDIAN ATRIUM","map":Vector2.ZERO,"unlocked":true}
	expect(atlas.is_meridian_marker(meridian_station) and not atlas.is_meridian_marker(online) and not atlas.is_meridian_marker(locked),"only Meridian uses the station silhouette")
	var outline:=atlas.meridian_outline(Vector2(20,30),8.0)
	expect(outline.size()==9 and outline[0]==outline[8] and is_equal_approx(outline[0].x,12.0),"shared twin-keel outline closes at expected map scale")
	atlas.set_waypoints([online,locked])
	atlas._fog.note_position(locked.map)
	atlas.hide()
	atlas.show()
	var online_px := atlas._waypoint_screen(online,atlas._map_rect())
	var locked_px := atlas._waypoint_screen(locked,atlas._map_rect())
	expect(move_at(atlas,locked_px) and click_at(atlas) and travels.is_empty(),"captured pointer or click is consumed without activating a locked tower")
	expect(atlas.navigation_pin.is_equal_approx(locked.map),"a locked waypoint click leaves a personal pin")
	var at := Vector3(0,0,World.NORTH-World.SIDE_METERS*.5)
	expect(atlas.navigation_hint(at,Vector3.FORWARD)=="PIN  /  RIGHT  /  0.25 MI","HUD shows relative direction and imperial distance")
	expect(atlas.navigation_hint(at+Vector3.RIGHT*400.0,Vector3.FORWARD)=="PIN  /  ARRIVED","HUD confirms arrival within 10 m")
	expect(move_at(atlas,online_px) and click_at(atlas) and travels==[&"online"],"captured cursor clicking the online tower emits its ID once")
	expect(atlas.handle_atlas_input(key(KEY_LEFT)) and atlas.handle_atlas_input(key(KEY_ENTER)) and travels==[&"online"],"keyboard navigates to locked tower without travel")
	expect(atlas.handle_atlas_input(key(KEY_RIGHT)) and atlas.handle_atlas_input(key(KEY_ENTER)) and travels==[&"online",&"online"],"keyboard can select a live tower")
	expect(atlas.handle_atlas_input(key(KEY_P)) and atlas.navigation_pin.is_equal_approx(online.map) and travels.size()==2,
		"keyboard can pin an online marker without fast travelling")
	expect(atlas.handle_atlas_input(key(KEY_BACKSPACE)) and not atlas.navigation_pin.is_finite(),"keyboard can clear a pin")
	var free_map := atlas._map_rect().get_center()+Vector2(58,91)
	expect(move_at(atlas,free_map) and click_at(atlas) and atlas.navigation_pin.is_finite(),"empty map ground can be pinned")
	expect(atlas._screen(atlas.navigation_pin,atlas._map_rect()).distance_to(free_map)<.01,"free pin round trips through atlas coordinates")
	expect(click_at(atlas) and not atlas.navigation_pin.is_finite(),"pressing the same point again clears it")
	expect(move_at(atlas,online_px) and click_at(atlas,MOUSE_BUTTON_RIGHT) and travels.size()==2 and atlas.navigation_pin.is_equal_approx(online.map),
		"right click sets an online marker as a pin without fast travelling")
	expect(not atlas.handle_atlas_input(key(KEY_M)) and not atlas.handle_atlas_input(key(KEY_ESCAPE)),"root owns toggle and Escape")
	var tower_goal := Vector2(402,World.SIDE_METERS*.5+10.0)
	locked["command_map"] = tower_goal
	atlas.set_waypoints([online,locked])
	atlas._pin_at(locked_px,1)
	expect(atlas._waypoints[1].boss and atlas.navigation_pin.is_equal_approx(tower_goal),
		"locked boss diamond pins the ladder apron, not a fictional ground boss")
	atlas.restore_pin({"map":online.map,"waypoint":online.id})
	atlas.size = Vector2(1550,720)
	expect(atlas._waypoint_at(atlas._waypoint_screen(locked,atlas._map_rect()))==1,"marker hit regions track resized map")
	var waypoint_pin := atlas.checkpoint_pin()
	atlas.restore_pin({})
	atlas.restore_pin(waypoint_pin)
	expect(atlas.navigation_pin.is_equal_approx(online.map) and atlas.navigation_pin_title=="West Ridge"
		and atlas._pinned_waypoint==&"online","waypoint pin restores its stable identity and label")
	atlas.restore_pin({"map":Vector2.INF,"site":23})
	expect(not atlas.navigation_pin.is_finite(),"non-finite recorded pin is ignored")
	atlas.restore_pin({"map":Vector2(World.SIDE_METERS,1.0),"site":23})
	expect(not atlas.navigation_pin.is_finite(),"pin recorded outside Basin bounds is ignored")
	var scout := Vector2(12.0,500.0)
	atlas.restore_pin({"map":scout,"site":23,"waypoint":&"missing"})
	expect(atlas.navigation_pin.is_equal_approx(scout) and atlas._pinned_site<0 and atlas.navigation_pin_title.is_empty(),
		"obsolete site identity falls back to the saved ground position")
	var terrain := World.new()
	root.add_child(terrain)
	atlas.terrain = terrain
	var desktop := atlas._map_rect()
	atlas._rebuild_routes(desktop)
	var points: PackedVector2Array = terrain._road_courseways[Vector2i(World.HUB_SITE,16)]
	var cinder: PackedVector2Array = terrain._road_courseways[Vector2i(World.HUB_SITE,11)]
	var cinder_entry := cinder[-1]-cinder[-2].direction_to(cinder[-1])*3.0
	var through_cinder := Route.suggest(terrain._road_courseways,cinder_entry,12,World.POIS.size())
	expect(through_cinder.size()>=2 and through_cinder[0][-1]==through_cinder[1][0]
		and Route.local_bearing(through_cinder,cinder_entry).length()>10.0,
		"the road cue survives the real Meridian–Cinder Nest junction toward Breathing Stones")
	var track := PackedVector2Array()
	for point: Vector2 in points:
		track.append(atlas._screen(point,desktop))
	expect(track.size()>3 and track in atlas._route_paths,"atlas follows actual Meridian curves instead of the old three straight points")
	for index: int in World.FORT_IDS:
		var bounds := terrain.fort_bounds(index)
		var area := atlas._screen_area(bounds,desktop)
		expect(area.has_area() and area.size.x>0.0 and area.size.y>0.0 and area.has_point(atlas._screen(bounds.get_center(),desktop)),
			"north-up transformed fortress has positive, correctly centered bounds")
	atlas.size = Vector2(320,568)
	var portrait := atlas._map_rect()
	atlas._rebuild_routes(portrait)
	expect(atlas._route_rect==portrait and track not in atlas._route_paths,"road projection follows portrait resize")
	atlas.size = Vector2(1152,2045)
	expect(atlas._map_rect().size.x>atlas.size.x*.85 and atlas._ui_scale()>2.5,
		"mobile width fills the logical portrait canvas instead of only half of it")
	var colony: Vector2 = World.POIS[23][1]
	atlas.note_exploration(terrain._world(colony,0.0))
	atlas.note_exploration(terrain._world(terrain.site_map(19),0.0))
	var nearby := {"id":&"nearby","title":"Farlight Relay","map":colony+Vector2(70,0),"unlocked":true}
	atlas.set_waypoints([online,nearby])
	var site_px := atlas._screen(colony,atlas._map_rect())
	var relay_px := atlas._waypoint_screen(nearby,atlas._map_rect())
	expect(atlas._pointer_target(site_px)==Vector2i(-1,23) and atlas._pointer_target(relay_px)==Vector2i(1,-1),
		"portrait landmark and relay remain individually selectable when their hit areas overlap")
	var tap := InputEventMouseButton.new()
	tap.button_index = MOUSE_BUTTON_LEFT
	tap.pressed = true
	tap.position = site_px+Vector2(2,3)
	atlas._gui_input(tap)
	expect(atlas.navigation_pin.is_equal_approx(colony) and atlas.navigation_pin_title=="Farlight Colony"
		and atlas._cursor==tap.position and travels.size()==2,"a first tap snaps a named landmark pin, never an accidental fast travel")
	atlas._update_route_preview(World.HUB_MAP,atlas._map_rect())
	expect(atlas._route_preview.size()>1,"a real Farlight pin previews actual Basin road spans from Meridian")
	# At desktop scale the old two-way label placement allowed Farlight's
	# caption to cover Molten Observatory's icon, and vice versa.
	atlas.size = Vector2(1152,750)
	var towers := Towers.new()
	towers.setup(terrain)
	atlas.set_waypoints(towers.records())
	var label_map := atlas._map_rect()
	var font := ThemeDB.fallback_font
	var coverage := atlas._label_obstacles(label_map,colony,1.0)
	var labels := atlas._site_labels(label_map,colony,font,1.0)
	var named: Array[int] = []
	for label: Dictionary in labels:
		var place: Rect2 = label["box"]
		named.append(label["site"])
		expect(label_map.encloses(place) and not coverage.any(func(zone: Rect2) -> bool: return zone.intersects(place)),
			"map label stays inside the map and clears markers, scale, and prior captions")
		coverage.append(place)
	expect(19 in named and 23 in named and World.HUB_SITE in named,
		"both formerly overlapping landmarks and Meridian still get captions")
	expect(atlas._pointer_target(atlas._screen(colony,label_map)).y==23,
		"relocating a printed name does not move its landmark hit test")
	atlas.set_waypoints([online,nearby])
	towers.free()
	atlas.size = Vector2(1152,2045)
	var local_road_hint := false
	for station: Vector2 in points:
		var route_at := terrain._world(station,terrain._rendered_height(station)+.05)
		if atlas.navigation_hint(route_at,Vector3.FORWARD,false).begins_with("ROAD  /  "):
			local_road_hint = true
			expect(not atlas.navigation_hint(route_at+Vector3.UP*12.0,Vector3.FORWARD,false).begins_with("ROAD"),
				"an elevated player does not get turn guidance for the surface road below")
			break
	expect(local_road_hint,"a real Basin route drives the road-specific HUD bearing")
	var bore_probe := Atlas.new()
	bore_probe.terrain = terrain
	root.add_child(bore_probe)
	bore_probe.restore_pin({"map":World.POIS[22][1],"site":22,"waypoint":&""})
	var matched_bores := 0
	for bore: Dictionary in terrain._tunnels:
		var middle := lerpf(bore.roof_first,bore.roof_last,.5)
		var deck := Tunnel.deck(bore,middle)
		var p: Vector2 = bore.a+bore.dir*middle
		var forward := Vector3(bore.dir.x,0,-bore.dir.y)
		if not bore_probe.navigation_hint(terrain._world(p,deck+.2),forward).begins_with("ROAD"):
			continue
		matched_bores += 1
		expect(bore_probe.navigation_hint(terrain._world(p,deck+2.0),forward).begins_with("ROAD")
			and bore_probe.navigation_hint(terrain._world(p,deck+Tunnel.ROOF_HEIGHT+.7),forward).begins_with("PIN")
			and bore_probe.navigation_hint(terrain._world(p,deck-9.0),forward).begins_with("PIN"),
			"a real bore keeps guidance on its floor or in a small jump, not on another level")
	expect(matched_bores>=8,"test exercises the authored routes through every Basin road bore")
	bore_probe.free()
	atlas._update_route_preview(colony+Vector2(12,0),atlas._map_rect())
	expect(atlas._route_preview.is_empty(),"arrival stops highlighting an unnecessary route")
	atlas._update_route_preview(World.HUB_MAP,atlas._map_rect())
	atlas._gui_input(tap)
	expect(not atlas.navigation_pin.is_finite() and atlas.navigation_pin_title.is_empty(),"tapping the landmark again clears its name and pin")
	atlas._update_route_preview(World.HUB_MAP,atlas._map_rect())
	expect(atlas._route_preview.is_empty(),"clearing the landmark removes its road preview")
	tap.position = relay_px
	atlas._gui_input(tap)
	expect(travels==[&"online",&"online",&"nearby"],"tapping the exact unlocked relay still travels")
	var wet := 0
	var false_pond := 0
	for batch in Atlas.MAP_SIZE:
		atlas._process(.016)
		if atlas._shaded_row>=Atlas.MAP_SIZE:
			break
	for pixel in atlas._water.size():
		var x := pixel%Atlas.MAP_SIZE
		var y := floori(float(pixel)/Atlas.MAP_SIZE)
		if atlas._elevation[pixel]<World.WATER_LEVEL:
			if atlas._water[pixel]>0:
				wet += 1
			else:
				false_pond += 1
				var h: float = atlas._elevation[pixel]
				var delta: Color = atlas._survey.get_pixel(x,y)-Atlas._survey_ink(h,atlas._biomes[pixel],true,h,h,h,h)
				expect(Vector3(delta.r,delta.g,delta.b).length()>.03,
					"low dry terrain does not use the water palette")
	expect(atlas._shaded_row==Atlas.MAP_SIZE and wet>0 and false_pond>0,
		"all rows complete progressively with both true water and corrected former false ponds")
	var face := Atlas._survey_ink(70,3,false,20,110,110,20)
	var reverse := Atlas._survey_ink(70,3,false,110,20,20,110)
	expect(face.get_luminance()>reverse.get_luminance()+.07,"directional relief distinguishes uphill and downhill faces")
	var plain := "A very long display name for a station jutting into the Western Sea"
	var fitted := atlas._fit_text(ThemeDB.fallback_font,plain,128.0,13)
	expect(fitted.ends_with("…") and ThemeDB.fallback_font.get_string_size(fitted,HORIZONTAL_ALIGNMENT_LEFT,-1,13).x<=128.0,
		"small-screen labels fit without extending off screen")
	atlas.hide()
	expect(not click_at(atlas) and travels.size()==3,"hidden atlas does not consume click")
	if failures==0:
		print("CRACKSHOT WAYPOINT ATLAS PASS: accurate courses, fortress footprints, responsive labels and input")
	quit(0 if failures==0 else 1)
