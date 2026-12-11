extends Control
## Interactive field map rendered from the actual basin's elevation sampler.

signal travel_requested(id: StringName)
signal pin_changed
signal practice_marker_tapped
var practice_touch_map := false
const World = preload("res://scripts/open_world.gd")
const Road = preload("res://scripts/frontier_road.gd")
const RoadRoute = preload("res://scripts/atlas_route.gd")
const Fog = preload("res://scripts/atlas_fog.gd")
var _fog := Fog.new()
const MAP_SIZE := 96
const MAP_SAMPLE_BUDGET_US := 2600
const MAP_SAMPLE_BLOCK := 8
const INK := Color("#ece9fd")
const BOSS_INK := Color("#ffc45c")
const AQUA := Color("#8ef4de")
const GRID := Color("#cfbddf37")
const AMBER := Color("#ffd575")
const ANOMALY := Color("#ef9dfa")
const TOWER_LOCKED := Color("#d5c6aa")
const TOWER_ONLINE := Color("#96ffe9")
const MERIDIAN_INK := Color("#ffd575")
const WAYPOINT_RADIUS := 15.0
const FRIENDLY_INK := Color("#9bd7a5")
const SITE_RADIUS := 10.0
const PIN := Color("#fa8fea")

var terrain: Node3D
var actor: Node3D
var _survey: Image
var _texture: ImageTexture
var _row := 0
var _column := 0
var _shaded_row := 0
var _elevation := PackedFloat32Array()
var _water := PackedByteArray()
var _biomes := PackedByteArray()
var _waypoints: Array[Dictionary] = []
var main_fortress: Node3D
var _cursor := Vector2.ZERO
var _last_layout_map := Rect2()
var _keyboard_selection := -1
var _use_virtual_cursor := false
var _route_rect := Rect2()
var _indexed_route_count := -1
var _route_paths: Array[PackedVector2Array] = []
var _last_draw_position := Vector3.INF
var _last_draw_forward := Vector3.INF
var _show_badge_after := 0
var _last_show_kind := 0
var navigation_pin := Vector2.INF
var navigation_pin_title := ""
var _pinned_site := -1
var _pinned_waypoint := &""
var _route_preview_site := -2
var _route_preview_origin := Vector2.INF
var _route_preview_rect := Rect2()
var _route_preview_drawn_revision := -1
var road_preview_revision := 0
var _world_route_preview: Array[PackedVector2Array] = []
var _route_preview_count := -1
var _road_network: Dictionary = {}
var _road_network_terrain: Node3D
var _road_network_count := -1
var _route_preview_near := false
var _route_preview: Array[PackedVector2Array] = []
var travel_loading := false
var travel_blocked_hint := ""


func set_waypoints(points: Array) -> void:
	var selected_id: StringName = _waypoints[_keyboard_selection]["id"] if _keyboard_selection>=0 and _keyboard_selection<_waypoints.size() else &""
	_waypoints.clear()
	_keyboard_selection = -1
	var mapped := points.duplicate()
	if is_instance_valid(terrain) and terrain.has_method(&"windows_expansion_enabled") and terrain.windows_expansion_enabled() and terrain.legacy_overworld_structures:
		for site: Dictionary in preload("res://scripts/friendly_frontier.gd").sites():
			mapped.append({"id":StringName("friendly_"+String(site.id)),"title":site.name,"map":site.position,
				"friendly":true,"description":site.description})
	for raw: Variant in mapped:
		if not raw is Dictionary or not raw.get("map") is Vector2:
			continue
		var id := StringName(raw.get("id",&""))
		var position_on_map: Vector2 = raw["map"]
		var command_map: Variant = raw.get("command_map")
		var summon: bool = command_map is Vector2 and command_map.is_finite() and not raw.get("unlocked",false)
		if id==&"" or not position_on_map.is_finite():
			continue
		if id==selected_id:
			_keyboard_selection = _waypoints.size()
		_waypoints.append({"id":id,"map":position_on_map,"title":str(raw.get("title",id)),"unlocked":bool(raw.get("unlocked",false)),"boss":summon,"pin_map":command_map if summon else position_on_map,
			"friendly":bool(raw.get("friendly",false)),"description":str(raw.get("description",""))})
	_seed_friendly_fog()
	refresh_completed_surveys()
	queue_redraw()


func _seed_friendly_fog() -> void:
	var places: Array[Vector2] = [_site_map(World.HUB_SITE)]
	for i in World.POIS.size():
		if World.POIS[i][2]=="village":
			places.append(_site_map(i))
	for waypoint: Dictionary in _waypoints:
		if waypoint.friendly:
			places.append(waypoint.map)
	_fog.seed_known_places(places)

func restore_exploration(record: Variant) -> void:
	_fog.restore(record)
	refresh_completed_surveys()
	queue_redraw()

func refresh_completed_surveys() -> void:
	var changed := false
	var bounds := _map_bounds()
	for waypoint: Dictionary in _waypoints:
		if waypoint.unlocked and not waypoint.friendly and not is_meridian_marker(waypoint) and bounds.has_point(waypoint.map):
			changed = _fog.reveal_survey(waypoint.map) or changed
	if is_instance_valid(terrain):
		for index in World.POIS.size():
			if terrain.is_secured(index):
				var center := _site_map(index)
				if bounds.has_point(center):
					changed = _fog.reveal_survey(center) or changed
	if changed:
		queue_redraw()

func checkpoint_exploration() -> PackedByteArray:
	return _fog.checkpoint()

func note_exploration(world_position: Vector3) -> void:
	if not world_position.is_finite():
		return
	var at := Vector2(world_position.x,World.NORTH-world_position.z)
	if _map_bounds().has_point(at) and _fog.note_position(at) and visible:
		queue_redraw()

func _known_site(index: int) -> bool:
	if is_instance_valid(terrain) and not terrain.overworld_site_visible(index):
		return false
	return index==World.HUB_SITE or World.POIS[index][2]=="village" or _fog.is_explored(_site_map(index))

func _known_waypoint(waypoint: Dictionary) -> bool:
	return waypoint.unlocked or waypoint.friendly or is_meridian_marker(waypoint) or _fog.is_explored(waypoint.map)

func _step_visible_waypoint(direction: int) -> void:
	var index := _keyboard_selection
	if index<0 and direction<0:
		index=0
	for _i in _waypoints.size():
		index=posmod(index+direction,_waypoints.size())
		if _known_waypoint(_waypoints[index]):
			_keyboard_selection=index
			return
	_keyboard_selection=-1


func has_practice_waypoint_focus() -> bool:
	return (_keyboard_selection>=0 and _keyboard_selection<_waypoints.size()) or _waypoint_at(_cursor)>=0


func focus_unlocked_waypoint(id: StringName) -> void:
	for index in _waypoints.size():
		var point := _waypoints[index]
		if point.id==id and point.unlocked:
			_keyboard_selection = index
			_use_virtual_cursor = true
			_cursor = _waypoint_screen(point,_map_rect())
			queue_redraw()
			return


func _ready() -> void:
	mouse_filter = Control.MOUSE_FILTER_STOP
	visibility_changed.connect(_reset_pointer)
	texture_filter = CanvasItem.TEXTURE_FILTER_LINEAR
	_survey = Image.create_empty(MAP_SIZE, MAP_SIZE, false, Image.FORMAT_RGB8)
	_survey.fill(Color("#292539"))
	_texture = ImageTexture.create_from_image(_survey)
	_elevation.resize(MAP_SIZE*MAP_SIZE)
	_water.resize(MAP_SIZE*MAP_SIZE)
	_biomes.resize(MAP_SIZE*MAP_SIZE)

func _reset_pointer() -> void:
	_keyboard_selection = -1
	_use_virtual_cursor = true
	_last_layout_map = _map_rect()
	_cursor = _last_layout_map.get_center()
	queue_redraw()

func _restore_cursor_after_layout(prior_size: Vector2) -> void:
	var next_map := _map_rect()
	if _last_layout_map.size.x > 0.0 and next_map.size.x > 0.0 and _last_layout_map.grow(.01).has_point(_cursor):
		var uv := (_cursor-_last_layout_map.position)/_last_layout_map.size
		_cursor = next_map.position+uv.clamp(Vector2.ZERO,Vector2.ONE)*next_map.size
	else:
		_cursor = _cursor/prior_size.max(Vector2.ONE)*size
	_cursor = _cursor.clamp(Vector2.ZERO,size)
	_last_layout_map = next_map

func _ui_scale() -> float:
	# Canvas Items retains a wide reference viewport in portrait. Scale the
	# atlas within that canvas rather than shrinking it to a tiny centered card.
	return clampf(size.x/410.0,1.0,3.0) if size.y>size.x else 1.0


func _map_bounds() -> Rect2:
	if is_instance_valid(terrain) and terrain.has_method(&"map_bounds"):
		return terrain.map_bounds()
	return Rect2(-World.HALF,0,World.SIDE_METERS,World.SIDE_METERS)

func _map_rect() -> Rect2:
	var s := _ui_scale()
	var side := maxf(0.0,minf(size.y-150.0*s,minf(size.x-42.0*s,575.0*s)))
	return Rect2(Vector2((size.x-side)*0.5,(size.y-side)*0.5-3.0),Vector2.ONE*side)


func _waypoint_screen(point: Dictionary,map: Rect2) -> Vector2:
	var at: Vector2 = point["map"]
	return _screen(at.clamp(_map_bounds().position,_map_bounds().end),map)


func _waypoint_at(position_in_overlay: Vector2) -> int:
	var map := _map_rect()
	var radius := WAYPOINT_RADIUS*_ui_scale()
	if map.size.x<=0.0 or not map.grow(radius).has_point(position_in_overlay):
		return -1
	var distance := radius*radius
	var nearest := -1
	for index in _waypoints.size():
		if not _known_waypoint(_waypoints[index]):
			continue
		var d := position_in_overlay.distance_squared_to(_waypoint_screen(_waypoints[index],map))
		if d<distance:
			nearest = index
			distance = d
	return nearest


func _activate_waypoint(index: int) -> void:
	if index>=0 and index<_waypoints.size() and _waypoints[index]["unlocked"]:
		travel_requested.emit(_waypoints[index]["id"])

func _site_map(site: int) -> Vector2:
	return terrain.site_map(site) if is_instance_valid(terrain) else World.layout_site(site,false)

func _lift_map(site: int) -> Vector2:
	return _site_map(site)+World.COMMAND_LIFT_OFFSET


func _pointer_target(pointer: Vector2) -> Vector2i:
	var map := _map_rect()
	var waypoint := _waypoint_at(pointer)
	if map.size.x<=0.0 or not map.has_point(pointer):
		return Vector2i(waypoint,-1)
	var radius := _ui_scale()*SITE_RADIUS
	var nearest_at := radius*radius
	if waypoint>=0:
		nearest_at = minf(nearest_at,pointer.distance_squared_to(_waypoint_screen(_waypoints[waypoint],map))-.01)
	var site := -1
	for i in World.POIS.size():
		if not _known_site(i):
			continue
		var distance := pointer.distance_squared_to(_screen(_site_map(i),map))
		if distance<nearest_at:
			site = i
			nearest_at = distance
	# A visually closer site must not activate an overlapping relay by
	# accident. Ties still go to the explicitly drawn travel marker.
	return Vector2i(-1,site) if site>=0 else Vector2i(waypoint,-1)


func _map_point(screen_position: Vector2, map: Rect2) -> Vector2:
	var uv := (screen_position-map.position)/map.size
	var bounds := _map_bounds()
	return bounds.position+Vector2(uv.x,1.0-uv.y)*bounds.size


func _pin_at(pointer: Vector2,waypoint := -1,site := -1) -> void:
	var map := _map_rect()
	if map.size.x<=0.0 or (not map.has_point(pointer) and waypoint<0 and site<0):
		return
	var destination := _map_point(pointer,map)
	var title := ""
	var waypoint_id := &""
	if waypoint>=0:
		destination = _waypoints[waypoint]["pin_map"]
		title = _waypoints[waypoint]["title"]
		waypoint_id = _waypoints[waypoint]["id"]
	elif site>=0:
		destination = _site_map(site)
		title = str(World.POIS[site][0]).capitalize()
		if _site_has_boss(site):
			destination = _lift_map(site)
			title += " / Boss Lift"
	var clear_radius := 1.0 if not title.is_empty() else _map_bounds().size.x/map.size.x*8.0*_ui_scale()
	if navigation_pin.distance_to(destination)<clear_radius:
		_clear_pin()
		return
	navigation_pin = destination
	navigation_pin_title = title
	_pinned_site = site
	_pinned_waypoint = waypoint_id
	queue_redraw()
	pin_changed.emit()

func _clear_pin() -> void:
	var changed := navigation_pin.is_finite()
	restore_pin({})
	if changed:
		pin_changed.emit()

func checkpoint_pin() -> Dictionary:
	if not navigation_pin.is_finite():
		return {}
	return {"map":navigation_pin,"site":_pinned_site,"waypoint":_pinned_waypoint}

func restore_pin(record: Variant) -> void:
	navigation_pin = Vector2.INF
	navigation_pin_title = ""
	_pinned_site = -1
	_pinned_waypoint = &""
	queue_redraw()
	if not record is Dictionary or not record.get("map") is Vector2:
		return
	var at: Vector2 = record["map"]
	var bounds := _map_bounds()
	if not at.is_finite() or at!=at.clamp(bounds.position,bounds.end):
		return
	navigation_pin = at
	var waypoint: Variant = record.get("waypoint")
	if (waypoint is StringName or waypoint is String) and not str(waypoint).is_empty():
		for point: Dictionary in _waypoints:
			if point.id==waypoint:
				navigation_pin = point.pin_map
				navigation_pin_title = point.title
				_pinned_waypoint = point.id
				return
	var site: Variant = record.get("site")
	if site is int and site>=0 and site<World.POIS.size() and (not is_instance_valid(terrain) or terrain.overworld_site_visible(site)):
		var location: Array = World.POIS[site]
		# Rebind a named, stable site only if its recorded point matches a
		# real old or new marker. Arbitrary freeform pins stay where placed.
		var active := _site_map(site)
		var matched_lift: bool = site in World.FORT_IDS and (
			at.distance_to(_lift_map(site))<1.0 or at.distance_to(World.command_lift_map(site))<1.0)
		if at.distance_to(active)<1.0 or at.distance_to(location[1])<1.0 or matched_lift:
			navigation_pin = _lift_map(site) if _site_has_boss(site) else active
			navigation_pin_title = str(location[0]).capitalize()+(" / Boss Lift" if _site_has_boss(site) else "")
			_pinned_site = site

func _site_has_boss(site: int) -> bool:
	return site in World.FORT_IDS and is_instance_valid(terrain) and terrain.commander_pending(site)


func _pointer_action(pointer: Vector2, pin_only: bool) -> void:
	var target := _pointer_target(pointer)
	if not pin_only and target.x>=0 and _waypoints[target.x]["unlocked"]:
		_activate_waypoint(target.x)
	else:
		_pin_at(pointer,target.x,target.y)


func navigation_hint(world_position: Vector3,forward: Vector3,show_pin_label := true) -> String:
	if not navigation_pin.is_finite():
		return ""
	var at := Vector2(world_position.x,World.NORTH-world_position.z)
	var offset := navigation_pin-at
	var distance := offset.length()
	var prefix := "PIN  /  " if show_pin_label else ""
	if distance<10.0:
		return prefix+"ARRIVED"
	if _pinned_site>=0 and is_instance_valid(terrain):
		var on_same_level := func(on_route: Vector2) -> bool:
			return terrain.road_guidance_matches_height(on_route,world_position.y)
		var road := RoadRoute.local_bearing(road_preview_for(at),at,on_same_level)
		if road.length_squared()>1.0:
			offset = road
			prefix = "ROAD  /  "
	return prefix+relative_direction(offset,forward,distance)

static func relative_direction(offset: Vector2,forward: Vector3,distance: float) -> String:
	var heading := Vector2(forward.x,-forward.z).normalized()
	var bearing := atan2(-heading.cross(offset),heading.dot(offset))
	var sector := posmod(roundi(bearing/(PI/4.0)),8)
	const DIRECTIONS := ["AHEAD","AHEAD RIGHT","RIGHT","BEHIND RIGHT","BEHIND","BEHIND LEFT","LEFT","AHEAD LEFT"]
	var extent := "%.0f FT" % (distance*3.28084) if distance<161.0 else "%.2f MI" % (distance/1609.344)
	return "%s  /  %s" % [DIRECTIONS[sector],extent]


func _gui_input(event: InputEvent) -> void:
	if not is_visible_in_tree():
		return
	if travel_loading:
		accept_event()
		return
	if event is InputEventMouseMotion:
		_use_virtual_cursor = false
		_cursor = event.position
		_keyboard_selection = -1
		queue_redraw()
	elif event is InputEventMouseButton:
		accept_event()
		if event.pressed and event.button_index in [MOUSE_BUTTON_LEFT,MOUSE_BUTTON_RIGHT]:
			_use_virtual_cursor = false
			_keyboard_selection = -1
			_cursor = event.position
			if practice_touch_map:
				if event.button_index==MOUSE_BUTTON_LEFT and _waypoint_at(_cursor)>=0:
					practice_marker_tapped.emit()
				queue_redraw()
				return
			_pointer_action(event.position,event.button_index==MOUSE_BUTTON_RIGHT)


func handle_atlas_input(event: InputEvent) -> bool:
	if not is_visible_in_tree():
		return false
	if travel_loading:
		return true
	if practice_touch_map:
		return true
	# Relative motion moves an in-game pointer without disrupting Web pointer lock.
	if event is InputEventMouseMotion:
		_use_virtual_cursor = true
		if event.relative.is_finite() and absf(event.relative.x)<360 and absf(event.relative.y)<240:
			_cursor = (_cursor+event.relative/scale.max(Vector2.ONE*.001)).clamp(Vector2.ZERO,size)
		_keyboard_selection = -1
		queue_redraw()
		return true
	if event is InputEventMouseButton:
		if event.pressed and event.button_index in [MOUSE_BUTTON_LEFT,MOUSE_BUTTON_RIGHT]:
			_pointer_action(_cursor,event.button_index==MOUSE_BUTTON_RIGHT)
		return true
	if event is InputEventKey and event.pressed and not event.echo and not _waypoints.is_empty():
		match event.physical_keycode:
			KEY_LEFT,KEY_UP:
				_step_visible_waypoint(-1)
			KEY_RIGHT,KEY_DOWN:
				_step_visible_waypoint(1)
			KEY_ENTER,KEY_KP_ENTER:
				if _keyboard_selection>=0:
					if _waypoints[_keyboard_selection]["unlocked"]:
						_activate_waypoint(_keyboard_selection)
					else:
						_pin_at(_cursor,_keyboard_selection)
			KEY_P:
				if _keyboard_selection>=0:
					_pin_at(_cursor,_keyboard_selection)
				else:
					_pointer_action(_cursor,true)
			KEY_BACKSPACE:
				_clear_pin()
			_:
				return false
		queue_redraw()
		return true
	return false


func _process(_delta: float) -> void:
	if not visible or not is_instance_valid(terrain) or not terrain.initialized:
		return
	var show_kind:=meridian_show_kind()
	var now:=Time.get_ticks_msec()
	if show_kind!=_last_show_kind or (show_kind!=0 and now>=_show_badge_after):
		_last_show_kind=show_kind
		_show_badge_after=now+48
		queue_redraw()
	# Sample each grid point only once. Paint rows as soon as their southern
	# neighbor exists so the tactile relief fills in progressively on Web.
	if _row < MAP_SIZE:
		_sample_survey(Time.get_ticks_usec()+MAP_SAMPLE_BUDGET_US)
		var shade_through := MAP_SIZE if _row==MAP_SIZE else _row-1
		if shade_through>_shaded_row:
			for y in range(_shaded_row,shade_through):
				for x in MAP_SIZE:
					var pixel := y*MAP_SIZE+x
					var h := _elevation[pixel]
					var n := _ground_elevation(x,y-1,h)
					var s := _ground_elevation(x,y+1,h)
					var e := _ground_elevation(x+1,y,h)
					var w := _ground_elevation(x-1,y,h)
					var adjacent_n := _biomes[maxi(y-1,0)*MAP_SIZE+x]
					var adjacent_s := _biomes[mini(y+1,MAP_SIZE-1)*MAP_SIZE+x]
					_survey.set_pixel(x,y,_survey_ink(h,_biomes[pixel],_water[pixel]>0,n,s,e,w,adjacent_n,adjacent_s))
			_shaded_row = shade_through
			_texture.update(_survey)
			queue_redraw()
			return
	if is_instance_valid(actor) and (actor.global_position.distance_squared_to(_last_draw_position)>4.0
			or actor.global_basis.z.distance_squared_to(_last_draw_forward)>.0025
			or _indexed_route_count!=terrain._road_courseways.size()):
		queue_redraw()

func _sample_survey(until: int) -> void:
	# A row may span many expensive relief cells. Retain the column cursor
	# and check the wall-clock budget between small blocks, not whole rows.
	# Only completed rows may be shaded because the southern neighbor is
	# used for relief and biome feathering.
	var bounds := _map_bounds()
	var last_row := mini(_row+6,MAP_SIZE)
	while _row<last_row:
		var stop_column := mini(_column+MAP_SAMPLE_BLOCK,MAP_SIZE)
		while _column<stop_column:
			var p := bounds.position+Vector2(float(_column)/(MAP_SIZE-1),1.0-float(_row)/(MAP_SIZE-1))*bounds.size
			var pixel := _row*MAP_SIZE+_column
			var h: float = terrain.height_at(p)
			_elevation[pixel] = h
			_biomes[pixel] = terrain.biome_at(p)
			# Low dry valleys used to be painted as bright, false ponds.
			_water[pixel] = int(h<World.WATER_LEVEL and terrain._water_depth(p,terrain._cell(p))>0.0)
			_column += 1
		if _column==MAP_SIZE:
			_row += 1
			_column = 0
		if Time.get_ticks_usec()>=until:
			break

func _ground_elevation(x: int,y: int,fallback: float) -> float:
	var pixel := clampi(y,0,MAP_SIZE-1)*MAP_SIZE+clampi(x,0,MAP_SIZE-1)
	return fallback if _water[pixel]>0 else _elevation[pixel]

static func _survey_ink(h: float,biome: int,water: bool,north: float,south: float,east: float,west: float,above: int=-1,below: int=-1) -> Color:
	if water:
		# A narrow lighter shelf in the actual sampled shoreline depth. Keep
		# the deepest water dark so road and waypoint inks remain separate.
		var depth := maxf(0.0,World.WATER_LEVEL-h)
		var water_ink := Color("#4c7781").lerp(Color("#243e56"),smoothstep(0.0,9.0,depth))
		return water_ink.lerp(Color("#8fc7be"),(1.0-smoothstep(0.0,3.6,depth))*.42)
	var elevation_mix := smoothstep(0.0,190.0,h)
	var terrain_color: Color = World.BIOME_BASE[biome].lerp(World.BIOME_HIGH[biome],elevation_mix)
	# Landscape province labels still use the precise region, but the
	# color at the joining pixels blends instead of looking like a stripe.
	if above>=0 and above!=biome:
		terrain_color = terrain_color.lerp(World.BIOME_BASE[above].lerp(World.BIOME_HIGH[above],elevation_mix),.26)
	if below>=0 and below!=biome:
		terrain_color = terrain_color.lerp(World.BIOME_BASE[below].lerp(World.BIOME_HIGH[below],elevation_mix),.26)
	var tone := terrain_color.get_luminance()
	terrain_color = Color(tone,tone,tone).lerp(terrain_color,.55)
	terrain_color = terrain_color.lerp(Color("#aba39e"),smoothstep(140.0,390.0,h)*.57)
	# Tinted northwestern relief rather than a gray brightness change.
	# The existing four samples are enough; no additional terrain lookups.
	var relief := clampf((south-north+east-west)/185.0,-.38,.38)
	var ink := terrain_color.lerp(Color("#233048"),-relief*.74) if relief<0.0 else terrain_color.lerp(Color("#dbc7a7"),relief*.42)
	# Low-contrast elevation contours are a wash, never hard isolines at
	# this scale. Fade away on flats and undersampled cliff walls.
	if h>=70.0:
		var slope := maxf(absf(east-west),absf(south-north))*.5
		var band := absf(fposmod(h+46.0,92.0)-46.0)
		var coverage := (1.0-smoothstep(3.0,14.0,band))*smoothstep(7.0,26.0,slope)*(1.0-smoothstep(28.0,65.0,slope))
		ink = ink.lerp(Color("#dbbb96"),coverage*.17)
	return ink

func _screen(p: Vector2, map: Rect2) -> Vector2:
	var bounds := _map_bounds()
	var uv := (p-bounds.position)/bounds.size
	return map.position+Vector2(uv.x,1.0-uv.y)*map.size

func _screen_area(bounds: Rect2, map: Rect2) -> Rect2:
	# The world map is north-up, so its Y axis reverses on screen.
	var corner := _screen(bounds.position,map)
	return Rect2(corner,_screen(bounds.end,map)-corner).abs()

func _rebuild_routes(map: Rect2) -> void:
	_route_rect = map
	_indexed_route_count = terrain._road_courseways.size()
	_route_paths.clear()
	for route: PackedVector2Array in terrain._road_courseways.values():
		if route.size()<2:
			continue
		var line := PackedVector2Array()
		for point: Vector2 in route:
			line.append(_screen(point,map))
		_route_paths.append(line)
	# This separate boulevard joins the elevated station's exit to the
	# authored route network; there is no road under the floating hub.
	var outlet := World.HUB_MAP+World.HUB_ROAD_OUTLET
	_route_paths.append(PackedVector2Array([_screen(outlet,map),_screen(outlet+Vector2(0.0,72.0),map)]))

func road_preview_for(player_at: Vector2) -> Array[PackedVector2Array]:
	var count: int = terrain._road_courseways.size()
	var near := player_at.distance_squared_to(navigation_pin)<30.0*30.0
	var goal := _pinned_site if _pinned_site>=0 else int(terrain.highway_road_goal(_pinned_waypoint))
	if _road_network_terrain!=terrain:
		_road_network_terrain = terrain
		_road_network_count = -1
		_route_preview_site = -2
	if _route_preview_site==goal and _route_preview_count==count and near==_route_preview_near \
			and (goal<0 or player_at.distance_squared_to(_route_preview_origin)<65.0*65.0):
		return _world_route_preview
	_route_preview_site = goal
	_route_preview_origin = player_at
	_route_preview_count = count
	_route_preview_near = near
	road_preview_revision += 1
	if goal<0 or near:
		_world_route_preview = []
	else:
		if _road_network_count!=count:
			var input: Dictionary = terrain.road_network_inputs()
			_road_network = RoadRoute.build_network(input.roads,input.count)
			_road_network_count = count
		_world_route_preview = RoadRoute.suggest_network(_road_network,player_at,goal)
	return _world_route_preview

func _update_route_preview(player_at: Vector2,map: Rect2) -> void:
	var routes := road_preview_for(player_at)
	if _route_preview_drawn_revision==road_preview_revision and _route_preview_rect==map:
		return
	_route_preview_drawn_revision = road_preview_revision
	_route_preview_rect = map
	_route_preview.clear()
	for route: PackedVector2Array in routes:
		var line := PackedVector2Array()
		for p: Vector2 in route:
			line.append(_screen(p,map))
		_route_preview.append(line)

static func _fit_text(font: Font, label: String, width: float, point_size: int) -> String:
	if font.get_string_size(label,HORIZONTAL_ALIGNMENT_LEFT,-1,point_size).x<=width:
		return label
	var shortened := label
	while not shortened.is_empty():
		shortened = shortened.left(-1)
		var candidate := shortened.strip_edges()+"…"
		if font.get_string_size(candidate,HORIZONTAL_ALIGNMENT_LEFT,-1,point_size).x<=width:
			return candidate
	return ""

func _label_obstacles(map: Rect2,player_at: Vector2,ui: float) -> Array[Rect2]:
	var blocked: Array[Rect2] = []
	for id in World.POIS.size():
		if not _known_site(id):
			continue
		blocked.append(Rect2(_screen(_site_map(id),map)-Vector2.ONE*9.0*ui,Vector2.ONE*18.0*ui))
	for point: Dictionary in _waypoints:
		if not _known_waypoint(point):
			continue
		blocked.append(Rect2(_waypoint_screen(point,map)-Vector2.ONE*11.5*ui,Vector2.ONE*23.0*ui))
	var player := player_at.clamp(_map_bounds().position,_map_bounds().end)
	blocked.append(Rect2(_screen(player,map)-Vector2.ONE*11.0*ui,Vector2.ONE*22.0*ui))
	if navigation_pin.is_finite():
		var pin := _screen(navigation_pin,map)
		blocked.append(Rect2(pin+Vector2(-8,-17)*ui,Vector2(46,26)*ui) if pin.x<map.end.x-34*ui
			else Rect2(pin+Vector2(-34,-17)*ui,Vector2(43,26)*ui))
	# North indicator and imperial scale stay readable, including coastal labels.
	blocked.append(Rect2(map.end.x-28.0*ui,map.position.y+8.0*ui,25.0*ui,23.0*ui))
	var mile := map.size.x*1609.344/_map_bounds().size.x
	blocked.append(Rect2(map.end.x-mile-16.0*ui,map.end.y-40.0*ui,mile+9.0*ui,31.0*ui))
	return blocked


func _site_labels(map: Rect2,player_at: Vector2,font: Font,ui: float) -> Array[Dictionary]:
	var labels: Array[Dictionary] = []
	if map.size.x/ui<500.0:
		return labels
	var usable := map.grow(-4.0)
	var blocked := _label_obstacles(map,player_at,ui)
	var sources: Array[int] = []
	for index in World.POIS.size():
		if not _known_site(index):
			continue
		var data: Array = World.POIS[index]
		if index==World.HUB_SITE or data[2]=="village" or player_at.distance_squared_to(_site_map(index))<1300.0*1300.0:
			sources.append(index)
	sources.sort_custom(func(a: int,b: int) -> bool:
		if a==World.HUB_SITE or b==World.HUB_SITE:
			return a==World.HUB_SITE and b!=World.HUB_SITE
		var first := player_at.distance_squared_to(_site_map(a))
		var second := player_at.distance_squared_to(_site_map(b))
		return a<b if first==second else first<second)
	var ascent := font.get_ascent(11)
	var height := font.get_height(11)
	for index: int in sources:
		var site: Array = World.POIS[index]
		var center := _screen(_site_map(index),map)
		var caption := str(site[0]).capitalize()
		var w := font.get_string_size(caption,HORIZONTAL_ALIGNMENT_LEFT,-1,11).x
		var right := Vector2(15,-height*.5)
		var left := Vector2(-w-15,-height*.5)
		var prefer_right := center.x<map.get_center().x
		var offsets: Array[Vector2] = [right if prefer_right else left,left if prefer_right else right]
		offsets.append_array([Vector2(-w*.5,-height-15),Vector2(-w*.5,15),
			Vector2(11,-height-12),Vector2(-w-11,-height-12),Vector2(11,12),Vector2(-w-11,12),
			Vector2(-w*.5,-height-29),Vector2(-w*.5,29),Vector2(-w*.28,-height-34),Vector2(-w*.75,31)])
		for offset in offsets:
			var caption_box := Rect2(center+offset,Vector2(w,height)).grow(3.0)
			if not usable.encloses(caption_box) or blocked.any(func(zone: Rect2) -> bool: return zone.intersects(caption_box)):
				continue
			labels.append({"site":index,"text":caption,"point":center+offset+Vector2(0,ascent),"box":caption_box,"center":center})
			blocked.append(caption_box)
			break
	return labels


func _draw() -> void:
	if not is_instance_valid(terrain) or not is_instance_valid(actor) or size.y < 230.0 or size.x < 80.0:
		return
	_last_draw_position = actor.global_position
	_last_draw_forward = actor.global_basis.z
	var map := _map_rect()
	var side := map.size.x
	var ui := _ui_scale()
	var player_at := Vector2(actor.global_position.x,World.NORTH-actor.global_position.z)
	var target := Vector2i(_keyboard_selection,-1) if _keyboard_selection>=0 else _pointer_target(_cursor)
	draw_rect(Rect2(Vector2.ZERO, size), Color("#09141d8e"))
	draw_rect(map.grow(10), Color("#101f28"))
	draw_texture_rect(_texture, map, false)
	draw_rect(map, AQUA.darkened(0.4), false, 1.5)
	var font := ThemeDB.fallback_font
	var footer_left := maxf(8.0,map.position.x-9.0)
	var region := ""
	if side/ui>=420.0:
		region = World.REGION_NAMES[int(terrain.biome_at(player_at))]
	var header := header_layout(map,size.x,font,ui,region)
	draw_string(font,Vector2(footer_left,map.position.y-22.0*ui),header.title,HORIZONTAL_ALIGNMENT_LEFT,-1,header.title_size,INK)
	if not String(header.region).is_empty():
		draw_string(font,Vector2(header.region_left,map.position.y-22.0*ui),header.region,
			HORIZONTAL_ALIGNMENT_LEFT,-1,header.region_size,ANOMALY)
	for i in range(1, 8):
		var d := side * i / 8.0
		draw_line(map.position + Vector2(d, 0), map.position + Vector2(d, side), GRID, 1.0)
		draw_line(map.position + Vector2(0, d), map.position + Vector2(side, d), GRID, 1.0)
	if _route_rect!=map or _indexed_route_count!=terrain._road_courseways.size():
		_rebuild_routes(map)
	var mapped_road := Road.map_stroke(side/_map_bounds().size.x,ui)
	# Draw both shoulders first so connecting roads join as one roadbed.
	# Tunnels and route hints keep their separate ink on top.
	for line: PackedVector2Array in _route_paths:
		draw_polyline(line,Road.MAP_SHOULDER,mapped_road.x,true)
	for line: PackedVector2Array in _route_paths:
		draw_polyline(line,Road.MAP_DECK,mapped_road.y,true)
	for index: int in World.FORT_IDS:
		if not terrain.legacy_overworld_structures:
			break
		var area := _screen_area(terrain.fort_bounds(index),map)
		draw_rect(area,Color("#9b654a41"))
		draw_rect(area,AMBER.darkened(0.27),false,1.45*ui)
		for gate: Vector2 in [Vector2(area.get_center().x,area.position.y),Vector2(area.get_center().x,area.end.y),
			Vector2(area.position.x,area.get_center().y),Vector2(area.end.x,area.get_center().y)]:
			draw_circle(gate,2.0*ui,INK,true,-1,true)
	for bore: Dictionary in terrain._tunnels:
		var entrance := _screen(bore.a,map)
		var exit := _screen(bore.b,map)
		draw_dashed_line(entrance,exit,Color("#9de6e0"),2.0*ui,3.0*ui,true,true)
		draw_circle(entrance,2.2*ui,AQUA,true,-1,true)
		draw_circle(exit,2.2*ui,AQUA,true,-1,true)
	# Hide unexplored terrain, roads, tunnels and fort outlines together.
	# Keep deliberate navigation pins and their route on top for tracking.
	draw_texture_rect_region(_fog.overlay(),map,_fog.texture_region(_map_bounds()))
	if is_instance_valid(main_fortress):
		_draw_fortress_objective(map,ui,font)
	draw_rect(map, AQUA.darkened(0.4), false, 1.5)
	_update_route_preview(player_at,map)
	for line: PackedVector2Array in _route_preview:
		draw_polyline(line,Color("#342147d8"),5.0*ui,true)
		draw_polyline(line,PIN,2.25*ui,true)
	var nearest := ""
	var nearest_distance := INF
	for index in World.POIS.size():
		if not _known_site(index):
			continue
		var data: Array = World.POIS[index]
		var at := _site_map(index)
		var center := _screen(at, map)
		var is_village: bool = data[2] == "village"
		var is_anomaly: bool = data[2] == "anomaly"
		if index==target.y:
			draw_arc(center,8.5*ui,0,TAU,24,INK,1.4*ui,true)
		draw_circle(center,6.1*ui,Color("#12212a"),true,-1,true)
		if index == World.HUB_SITE:
			draw_circle(center,8.4*ui,Color("#142229"),true,-1,true)
			draw_arc(center,7.0*ui,0,TAU,24,AQUA,1.5*ui,true)
			draw_line(center+Vector2(-3,0)*ui,center+Vector2(3,0)*ui,AQUA,1.5*ui,true)
			draw_line(center+Vector2(0,-3)*ui,center+Vector2(0,3)*ui,AQUA,1.5*ui,true)
		elif _site_has_boss(index):
			var pennant := PackedVector2Array([center+Vector2(0,-8)*ui,center+Vector2(8,0)*ui,
				center+Vector2(0,8)*ui,center+Vector2(-8,0)*ui])
			draw_colored_polygon(pennant,BOSS_INK)
			draw_circle(center,2.4*ui,Color("#142129"),true,-1,true)
		elif terrain.is_secured(index):
			draw_circle(center,4.0*ui,Color("#b1facc"),true,-1,true)
		elif is_village:
			draw_circle(center,3.8*ui,AQUA,true,-1,true)
		elif is_anomaly:
			draw_colored_polygon(PackedVector2Array([center+Vector2(0,-4)*ui,center+Vector2(-4,3)*ui,center+Vector2(4,3)*ui]),ANOMALY)
		else:
			draw_set_transform(center,PI*.25,Vector2.ONE*ui)
			draw_rect(Rect2(-3.0, -3.0, 6.0, 6.0), AMBER)
			draw_set_transform(Vector2.ZERO)
		var distance := at.distance_to(player_at)
		if distance < nearest_distance:
			nearest_distance = distance
			nearest = data[0].capitalize()
	for label: Dictionary in _site_labels(map,player_at,font,ui):
		var anchor: Vector2 = label.center
		var box: Rect2 = label.box
		var end := anchor.clamp(box.position,box.end)
		if end.distance_squared_to(anchor)>22.0*22.0:
			var begin := anchor+anchor.direction_to(end)*9.0
			draw_dashed_line(begin,end,Color("#b9c5ceaa"),1.0,3.0,true,true)
		draw_string_outline(font,label.point,label.text,HORIZONTAL_ALIGNMENT_LEFT,-1,11,4,Color("#102128"))
		draw_string(font,label.point,label.text,HORIZONTAL_ALIGNMENT_LEFT,-1,11,INK)
	var fort: int = terrain.fort_index_at(player_at)
	if fort>=0 and _known_site(fort):
		nearest = String(World.POIS[fort][0]).capitalize()+" / Fortress"
		nearest_distance = player_at.distance_to(_site_map(fort))
	var at := _screen(player_at.clamp(_map_bounds().position,_map_bounds().end), map)
	var forward := -actor.global_basis.z
	var heading := Vector2(forward.x, forward.z).normalized()
	draw_circle(at,8.3*ui,Color("#102027"),true,-1,true)
	draw_colored_polygon(PackedVector2Array([at+heading*10.0*ui,at+(-heading*4.5+heading.orthogonal()*4.0)*ui,
		at+(-heading*4.5-heading.orthogonal()*4.0)*ui]),Color.WHITE)
	var bottom := map.end.y + 30.0*ui
	var distance_text := "%.0f ft" % (nearest_distance * 3.28084) if nearest_distance < 161.0 else "%.2f mi" % (nearest_distance / 1609.344)
	var footer := footer_layout(map,size.x,font,ui,"Nearest: %s · %s" % [nearest,distance_text])
	var near_size: int = footer.near_size
	draw_string(font,Vector2(footer.left,bottom),footer.near_text,HORIZONTAL_ALIGNMENT_LEFT,-1,near_size,INK)
	var inks: Array[Color] = [AQUA,BOSS_INK,ANOMALY]
	for index in footer.entries.size():
		var entry: Dictionary = footer.entries[index]
		draw_string(font,Vector2(entry.left,bottom),entry.text,HORIZONTAL_ALIGNMENT_LEFT,-1,footer.legend_size,inks[index])
	draw_string(font,map.position+Vector2(side-23.0*ui,26.0*ui),"N",HORIZONTAL_ALIGNMENT_LEFT,-1,near_size,INK)
	var one_mile := side * 1609.344 / _map_bounds().size.x
	var scale_at := Vector2(map.end.x-one_mile-12.0*ui,map.end.y-15.0*ui)
	var scale_label := scale_at+Vector2(one_mile*.5-12.0*ui,-7.0*ui)
	var scale_size := roundi(11*ui)
	draw_line(scale_at,scale_at+Vector2(one_mile,0.0),INK,2.0*ui)
	draw_string_outline(font,scale_label,"1 MI",HORIZONTAL_ALIGNMENT_LEFT,-1,scale_size,roundi(4.0*ui),Color("#102128"))
	draw_string(font,scale_label,"1 MI",HORIZONTAL_ALIGNMENT_LEFT,-1,scale_size,INK)

	_draw_waypoints(map,font,target)
	if navigation_pin.is_finite():
		var pin_at := _screen(navigation_pin,map)
		draw_circle(pin_at,7.0*ui,Color("#131b29"),true,-1,true)
		draw_arc(pin_at,6.0*ui,0,TAU,24,PIN,2*ui,true)
		draw_circle(pin_at,2.1*ui,PIN,true,-1,true)
		var pin_label := marker_label_layout(map,font,pin_at,"PIN",ui,roundi(11*ui),125.0*ui,roundi(4*ui))
		draw_string_outline(font,pin_label.at,pin_label.text,HORIZONTAL_ALIGNMENT_LEFT,-1,roundi(11*ui),roundi(4*ui),Color("#131b29"))
		draw_string(font,pin_label.at,pin_label.text,HORIZONTAL_ALIGNMENT_LEFT,-1,roundi(11*ui),PIN)
	if travel_loading:
		_draw_travel_notice(map,font,"PREPARING LANDING",AQUA,234.0,15)
	elif not travel_blocked_hint.is_empty():
		_draw_travel_notice(map,font,travel_blocked_hint,Color("#ffad62"),326.0,13)


static func header_layout(map: Rect2,canvas_width: float,font: Font,ui: float,region: String) -> Dictionary:
	var left := maxf(8.0,map.position.x-9.0)
	var right := maxf(left,minf(canvas_width-8.0,map.end.x+9.0))
	var available := right-left
	var title_size := roundi(21.0*ui)
	var region_size := roundi(12.0*ui)
	var region_width := minf(available*.36,font.get_string_size(region,HORIZONTAL_ALIGNMENT_LEFT,-1,region_size).x)
	var region_text := _fit_text(font,region,region_width,region_size)
	region_width = font.get_string_size(region_text,HORIZONTAL_ALIGNMENT_LEFT,-1,region_size).x
	var gap := minf(12.0*ui,available*.05) if not region_text.is_empty() else 0.0
	var title_width := maxf(0.0,available-region_width-gap)
	var full_title := "ASHFALL BASIN   /   FIELD ATLAS"
	var title := full_title if font.get_string_size(full_title,HORIZONTAL_ALIGNMENT_LEFT,-1,title_size).x<=title_width else "ASHFALL FIELD ATLAS"
	return {"title":_fit_text(font,title,title_width,title_size),"title_left":left,"title_size":title_size,
		"region":region_text,"region_left":right-region_width,"region_size":region_size,"right":right,"gap":gap}


static func marker_label_layout(map: Rect2,font: Font,center: Vector2,message: String,ui: float,point_size: int,max_width: float,outline: int) -> Dictionary:
	var inset := float(outline)+2.0
	var left := map.position.x+inset
	var right := map.end.x-inset
	var min_baseline := map.position.y+inset+font.get_ascent(point_size)
	var max_baseline := map.end.y-inset-font.get_descent(point_size)
	if right<=left or max_baseline<min_baseline:
		return {"text":"","at":map.get_center()}
	var gap := 10.0*ui
	var room_left := maxf(0.0,center.x-gap-left)
	var room_right := maxf(0.0,right-center.x-gap)
	var at_right := room_right>=room_left
	var width := minf(max_width,maxf(room_left,room_right))
	var label := _fit_text(font,message,width,point_size)
	var span := font.get_string_size(label,HORIZONTAL_ALIGNMENT_LEFT,-1,point_size).x
	var x := center.x+gap if at_right else center.x-gap-span
	return {"text":label,"at":Vector2(clampf(x,left,maxf(left,right-span)),
		clampf(center.y-6.0*ui,min_baseline,max_baseline))}


static func footer_layout(map: Rect2,canvas_width: float,font: Font,ui: float,nearest: String) -> Dictionary:
	var left := maxf(8.0,map.position.x-9.0)
	var right := maxf(left,minf(canvas_width-8.0,map.end.x+9.0))
	var available := right-left
	var near_size := roundi(14.0*ui)
	var legend_size := roundi(12.0*ui)
	var gap := 10.0*ui
	var labels: Array[String] = ["●  Settlement","◆  Boss","▲  Anomaly"]
	var widths: Array[float] = []
	var legend_width := gap*2.0
	for label in labels:
		var width := font.get_string_size(label,HORIZONTAL_ALIGNMENT_LEFT,-1,legend_size).x
		widths.append(width)
		legend_width+=width
	var entries: Array[Dictionary] = []
	var near_width := available
	if map.size.x>460.0 and ui==1.0 and available>=legend_width+gap+120.0:
		var cursor := right-legend_width
		near_width=cursor-gap-left
		for index in labels.size():
			entries.append({"text":labels[index],"left":cursor,"width":widths[index]})
			cursor+=widths[index]+gap
	return {"left":left,"right":right,"near_size":near_size,"legend_size":legend_size,
		"near_text":_fit_text(font,nearest,near_width,near_size),"entries":entries,"gap":gap}


static func travel_notice_layout(map: Rect2,font: Font,message: String,preferred_width: float,point_size: int) -> Dictionary:
	var text_width := font.get_string_size(message,HORIZONTAL_ALIGNMENT_LEFT,-1,point_size).x
	var logical := Vector2(maxf(preferred_width,ceilf(text_width)+24.0),
		maxf(46.0,ceilf(font.get_height(point_size))+16.0))
	var margin := minf(6.0,minf(map.size.x,map.size.y)*.08)
	var available := (map.size-Vector2.ONE*2.0*margin).max(Vector2.ZERO)
	var factor := clampf(minf(available.x/logical.x,available.y/logical.y),0.0,1.0)
	var visual := logical*factor
	return {"rect":Rect2(map.get_center()-visual*.5,visual),"logical":logical,"factor":factor}


func _draw_fortress_objective(map: Rect2,ui: float,font: Font) -> void:
	var area := _screen_area(main_fortress.footprint,map)
	var ink := AQUA if main_fortress.progress>=main_fortress.rooms.size() else AMBER
	draw_rect(area,Color(ink,.13))
	draw_rect(area,ink,false,2.0*ui)
	var route := PackedVector2Array([_screen(terrain._map(main_fortress.entry),map)])
	for at: Vector3 in main_fortress.rooms:
		route.append(_screen(terrain._map(at),map))
	draw_polyline(route,ink,1.8*ui,true)
	for i in range(1,route.size()):
		draw_circle(route[i],3.1*ui,ink if i<=main_fortress.progress else INK,true,-1,true)
	var label := "CINDER CROWN"
	var point := Vector2(area.position.x+4.,area.position.y-7.*ui)
	draw_string_outline(font,point,label,HORIZONTAL_ALIGNMENT_LEFT,-1,roundi(12.*ui),3,Color("#102128"))
	draw_string(font,point,label,HORIZONTAL_ALIGNMENT_LEFT,-1,roundi(12.*ui),ink)


func _draw_travel_notice(map: Rect2,font: Font,message: String,ink: Color,preferred_width: float,point_size: int) -> void:
	var layout := travel_notice_layout(map,font,message,preferred_width,point_size)
	var factor: float = layout.factor
	if factor<=0.0:
		return
	var visual: Rect2 = layout.rect
	var logical: Vector2 = layout.logical
	draw_set_transform(visual.position,0.0,Vector2.ONE*factor)
	var card := Rect2(Vector2.ZERO,logical)
	draw_rect(card,Color("#101f28"))
	draw_rect(card,ink,false,1.4)
	var baseline := (logical.y-font.get_height(point_size))*.5+font.get_ascent(point_size)
	draw_string(font,Vector2(0,baseline),message,HORIZONTAL_ALIGNMENT_CENTER,logical.x,point_size,INK)
	draw_set_transform(Vector2.ZERO)


static func detail_line_layout(font: Font,message: String,point_size: int,space: Rect2) -> Dictionary:
	var logical := Vector2(maxf(1.0,font.get_string_size(message,HORIZONTAL_ALIGNMENT_LEFT,-1,point_size).x),
		maxf(1.0,font.get_height(point_size)))
	var factor := clampf(minf(space.size.x/logical.x,space.size.y/logical.y),0.0,1.0)
	var extent := logical*factor
	var origin := space.position+Vector2(0,(space.size.y-extent.y)*.5)
	return {"rect":Rect2(origin,extent),"factor":factor,"text":message}


func _draw_detail_line(font: Font,message: String,point_size: int,space: Rect2,ink: Color) -> void:
	var layout := detail_line_layout(font,message,point_size,space)
	var factor: float = layout.factor
	if factor<=0.0:
		return
	var visual: Rect2 = layout.rect
	draw_set_transform(visual.position,0.0,Vector2.ONE*factor)
	draw_string(font,Vector2(0,font.get_ascent(point_size)),message,HORIZONTAL_ALIGNMENT_LEFT,-1,point_size,ink)
	draw_set_transform(Vector2.ZERO)


func _draw_target_card(map: Rect2,font: Font,title: String,help: String,ink: Color) -> void:
	var ui := _ui_scale()
	var left := maxf(8.0,map.position.x-9.0)
	var width := maxf(0.0,size.x-left-8.0)
	var heading_top := map.end.y+37.0*ui
	var help_top := map.end.y+54.0*ui
	var heading_space := Rect2(Vector2(left,heading_top),Vector2(width,maxf(0.0,minf(16.0*ui,size.y-heading_top-2.0))))
	var help_space := Rect2(Vector2(left,help_top),Vector2(width,maxf(0.0,minf(15.0*ui,size.y-help_top-2.0))))
	_draw_detail_line(font,title.to_upper(),roundi(13*ui),heading_space,ink)
	_draw_detail_line(font,help,roundi(11*ui),help_space,ink)

# The twin-keel station uses a unique silhouette on both maps.
# Derive the marker from the actual show payload, including the
# retraction period. No scene duplication or additional camera is needed.
func meridian_show_kind() -> int:
	if not is_instance_valid(terrain) or not is_instance_valid(terrain.base) or not is_instance_valid(terrain.base._new_hub):
		return 0
	var hub:Node3D=terrain.base._new_hub
	return int(hub._party_payload) if hub._party_strength>.05 else 0

func draw_meridian_show_badge(canvas:CanvasItem,at:Vector2,kind:int,phase:float,r:float) -> void:
	if kind==0:
		return
	canvas.draw_circle(at,r+1.5,Color("#131b29"),true,-1,true)
	if kind==1:
		canvas.draw_circle(at,r,Color("#2684c4"),true,-1,true)
		var x:=r*.48*cos(phase)
		canvas.draw_colored_polygon(PackedVector2Array([at+Vector2(x-r*.18,-r*.61),at+Vector2(x+r*.22,-r*.38),at+Vector2(x+r*.12,r*.10),at+Vector2(x-r*.20,r*.48),at+Vector2(x-r*.25,-r*.10)]),Color("#62bc76"))
		canvas.draw_arc(at,r*.66,-PI*.5,PI*.5,12,Color("#a3e8dd"),1.0,true)
		canvas.draw_arc(at,r,0,TAU,20,AQUA,1.0,true)
	else:
		var stretch:=maxf(.22,absf(cos(phase)))
		var a:=at+Vector2(-r*.55*stretch,r*.28)
		var b:=at+Vector2(r*.55*stretch,r*.28)
		canvas.draw_circle(a,r*.32,Color("#ff7770"),false,1.2,true)
		canvas.draw_circle(b,r*.32,Color("#ff7770"),false,1.2,true)
		canvas.draw_polyline(PackedVector2Array([a,at+Vector2(-r*.15*stretch,-r*.18),at+Vector2(r*.30*stretch,-r*.25),b]),Color("#ffd5ba"),1.5,true)
		canvas.draw_line(at+Vector2(r*.30*stretch,-r*.25),at+Vector2(r*.40*stretch,-r*.65),Color("#ffd5ba"),1.2,true)

func is_meridian_marker(point:Dictionary) -> bool:
	return StringName(point.get("id",&""))==&"meridian"

func meridian_outline(center:Vector2,radius:float) -> PackedVector2Array:
	var shape:=PackedVector2Array()
	for p:Vector2 in [Vector2(-1,-.42),Vector2(-.50,-.83),Vector2(.50,-.83),Vector2(1,-.42),Vector2(1,.42),Vector2(.50,.83),Vector2(-.50,.83),Vector2(-1,.42),Vector2(-1,-.42)]:
		shape.append(center+p*radius)
	return shape

func _draw_waypoints(map: Rect2,font: Font,target: Vector2i) -> void:
	var ui := _ui_scale()
	var captured := _use_virtual_cursor
	var hover := target.x
	for index in _waypoints.size():
		var point: Dictionary = _waypoints[index]
		if not _known_waypoint(point):
			continue
		var center := _waypoint_screen(point,map)
		var edge := TOWER_ONLINE if point["unlocked"] else (BOSS_INK if point.get("boss",false) else TOWER_LOCKED)
		var active := index==hover
		if point.get("friendly",false):
			draw_set_transform(Vector2.ZERO)
			draw_circle(center,(8.0 if active else 6.0)*ui,Color("#263a33"))
			draw_arc(center,(8.0 if active else 6.0)*ui,0.0,TAU,16,FRIENDLY_INK,1.5,true)
			var font_px := roundi(12*ui)
			var label := marker_label_layout(map,font,center,point.title,ui,font_px,125.0*ui,3)
			draw_string_outline(font,label.at,label.text,HORIZONTAL_ALIGNMENT_LEFT,-1,font_px,3,Color("#263a33"))
			draw_string(font,label.at,label.text,HORIZONTAL_ALIGNMENT_LEFT,-1,font_px,FRIENDLY_INK)
			continue
		draw_set_transform(center,0.0,Vector2.ONE*ui)
		center = Vector2.ZERO
		if is_meridian_marker(point):
			var r:=10.0 if active else 8.0
			var hull:=meridian_outline(center,r)
			draw_colored_polygon(hull.slice(0,hull.size()-1),Color("#131b29"))
			draw_polyline(hull,MERIDIAN_INK,2.1 if active else 1.5,true)
			for side:float in [-1.0,1.0]:
				draw_line(Vector2(side*r*.35,-r*.43),Vector2(side*r*.35,r*.43),MERIDIAN_INK,1.8,true)
			draw_line(Vector2(-r*.35,0),Vector2(r*.35,0),MERIDIAN_INK,1.3,true)
			draw_meridian_show_badge(self,Vector2(0,-r-7.0),meridian_show_kind(),Time.get_ticks_msec()*.0014,5.5)
			continue
		draw_circle(center,10.5 if active else 8.3,Color("#131b29"),true,-1,true)
		draw_arc(center,10.0 if active else 7.8,0,TAU,28,edge,2.1 if active else 1.25,true)
		if point["unlocked"]:
			# Lit pylon and signal arcs.
			draw_polyline(PackedVector2Array([center+Vector2(-3.5,4),center+Vector2(0,-3.7),center+Vector2(3.5,4)]),edge,1.35,true)
			draw_line(center+Vector2(-2,1.5),center+Vector2(2,1.5),edge,1.1,true)
			draw_circle(center+Vector2(0,-4.7),1.15,edge,true,-1,true)
		elif point.get("boss",false):
			# The diamond is this tower's living commander, not fast travel.
			draw_colored_polygon(PackedVector2Array([Vector2(0,-5),Vector2(5,0),Vector2(0,5),Vector2(-5,0)]),BOSS_INK)
		else:
			# A padlock makes state legible without depending on color.
			draw_arc(center+Vector2(0,-0.8),2.6,PI,TAU,12,edge,1.05,true)
			draw_rect(Rect2(center+Vector2(-3,-0.7),Vector2(6,4.6)),edge)
	draw_set_transform(Vector2.ZERO)
	if hover>=0 and hover<_waypoints.size() and _known_waypoint(_waypoints[hover]):
		var chosen: Dictionary = _waypoints[hover]
		var ink := TOWER_ONLINE if chosen["unlocked"] else TOWER_LOCKED
		var legend := "SELECT TO FAST TRAVEL" if chosen["unlocked"] else ("CLIMB TO THE SUMMIT BOSS · SELECT TO PIN" if chosen.get("boss",false) else "DEFEAT COMMANDER · SELECT TO PIN")
		if chosen.get("friendly",false):
			ink = FRIENDLY_INK
			legend = "FRIENDLY STOP · SELECT TO PIN · "+String(chosen.description)
		_draw_target_card(map,font,str(chosen["title"]),legend,ink)
	elif target.y>=0:
		var site: Array = World.POIS[target.y]
		var kind := "FORTRESS" if target.y in World.FORT_IDS else ("SETTLEMENT" if site[2]=="village" else str(site[2]).to_upper())
		var lift: bool = _site_has_boss(target.y)
		var pinned := navigation_pin.distance_to(_lift_map(target.y) if lift else _site_map(target.y))<1.0
		var help := (("ROAD ROUTE" if not _route_preview.is_empty() else "PINNED")+" · SELECT AGAIN TO CLEAR") if pinned else ("BOSS ARENA · SELECT TO PIN COMMAND LIFT" if lift else kind+" · SELECT TO PIN")
		_draw_target_card(map,font,str(site[0]),help,PIN if pinned else INK)
	elif not navigation_pin_title.is_empty():
		_draw_target_card(map,font,navigation_pin_title,
			"ROAD ROUTE · SELECT AGAIN TO CLEAR" if not _route_preview.is_empty() else "PINNED · SELECT PIN AGAIN TO CLEAR",PIN)
	elif not _waypoints.is_empty():
		var left := maxf(8.0,map.position.x-9.0)
		var help_size := roundi(12*ui)
		draw_string(font,Vector2(left,map.end.y+53*ui),_fit_text(font,"SELECT MAP TO PIN · SELECT AGAIN TO CLEAR",size.x-left-8.0,help_size),HORIZONTAL_ALIGNMENT_LEFT,-1,help_size,TOWER_ONLINE)
	if captured and not _waypoints.is_empty():
		var pointer := _cursor
		var trail := PackedVector2Array([pointer,pointer+Vector2(2,13),pointer+Vector2(5,8),pointer+Vector2(11,8)])
		draw_colored_polygon(trail,Color("#f5f5eb"))
		draw_polyline(PackedVector2Array([trail[0],trail[1],trail[2],trail[3],trail[0]]),Color("#14212a"),1.3,true)
