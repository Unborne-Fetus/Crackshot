extends Control
## Interactive field map rendered from the actual basin's elevation sampler.

signal travel_requested(id: StringName)
const World = preload("res://scripts/open_world.gd")
const MAP_SIZE := 96
const INK := Color("#ece9fd")
const AQUA := Color("#8ef4de")
const GRID := Color("#cfbddf37")
const AMBER := Color("#ffd575")
const ANOMALY := Color("#ef9dfa")
const TOWER_LOCKED := Color("#d5c6aa")
const TOWER_ONLINE := Color("#96ffe9")
const WAYPOINT_RADIUS := 15.0
const PIN := Color("#fa8fea")

var terrain: Node3D
var actor: Node3D
var _survey: Image
var _texture: ImageTexture
var _row := 0
var _waypoints: Array[Dictionary] = []
var _cursor := Vector2.ZERO
var _keyboard_selection := -1
var _use_virtual_cursor := false
var navigation_pin := Vector2.INF
var travel_loading := false


func set_waypoints(points: Array) -> void:
	var selected_id: StringName = _waypoints[_keyboard_selection]["id"] if _keyboard_selection>=0 and _keyboard_selection<_waypoints.size() else &""
	_waypoints.clear()
	_keyboard_selection = -1
	for raw: Variant in points:
		if not raw is Dictionary or not raw.get("map") is Vector2:
			continue
		var id := StringName(raw.get("id",&""))
		var position_on_map: Vector2 = raw["map"]
		if id==&"" or not position_on_map.is_finite():
			continue
		if id==selected_id:
			_keyboard_selection = _waypoints.size()
		_waypoints.append({"id":id,"map":position_on_map,"title":str(raw.get("title",id)),"unlocked":bool(raw.get("unlocked",false))})
	queue_redraw()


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

func _reset_pointer() -> void:
	_keyboard_selection = -1
	_use_virtual_cursor = true
	_cursor = _map_rect().get_center()


func _map_rect() -> Rect2:
	var side := maxf(0.0,minf(size.y - 150.0,minf(size.x - 52.0,575.0)))
	return Rect2(Vector2((size.x-side)*0.5,(size.y-side)*0.5-3.0),Vector2.ONE*side)


func _waypoint_screen(point: Dictionary,map: Rect2) -> Vector2:
	var at: Vector2 = point["map"]
	return _screen(at.clamp(Vector2(-World.HALF,0),Vector2(World.HALF,World.SIDE_METERS)),map)


func _waypoint_at(position_in_overlay: Vector2) -> int:
	var map := _map_rect()
	if map.size.x<=0.0 or not map.grow(WAYPOINT_RADIUS).has_point(position_in_overlay):
		return -1
	var distance := WAYPOINT_RADIUS*WAYPOINT_RADIUS
	var nearest := -1
	for index in _waypoints.size():
		var d := position_in_overlay.distance_squared_to(_waypoint_screen(_waypoints[index],map))
		if d<distance:
			nearest = index
			distance = d
	return nearest


func _activate_waypoint(index: int) -> void:
	if index>=0 and index<_waypoints.size() and _waypoints[index]["unlocked"]:
		travel_requested.emit(_waypoints[index]["id"])


func _map_point(screen_position: Vector2, map: Rect2) -> Vector2:
	var uv := (screen_position-map.position)/map.size
	return Vector2(uv.x-0.5,1.0-uv.y)*World.SIDE_METERS


func _pin_at(pointer: Vector2, waypoint := -1) -> void:
	var map := _map_rect()
	if not map.has_point(pointer) and waypoint<0:
		return
	var destination: Vector2 = _waypoints[waypoint]["map"] if waypoint>=0 else _map_point(pointer,map)
	navigation_pin = Vector2.INF if navigation_pin.distance_to(destination)<World.SIDE_METERS/maxf(map.size.x,1.0)*8.0 else destination
	queue_redraw()


func _pointer_action(pointer: Vector2, pin_only: bool) -> void:
	var waypoint := _waypoint_at(pointer)
	if not pin_only and waypoint>=0 and _waypoints[waypoint]["unlocked"]:
		_activate_waypoint(waypoint)
	else:
		_pin_at(pointer,waypoint)


func navigation_hint(world_position: Vector3, forward: Vector3) -> String:
	if not navigation_pin.is_finite():
		return ""
	var offset := navigation_pin-Vector2(world_position.x,World.NORTH-world_position.z)
	var distance := offset.length()
	if distance<10.0:
		return "PIN  /  ARRIVED"
	var heading := Vector2(forward.x,-forward.z).normalized()
	var bearing := atan2(-heading.cross(offset),heading.dot(offset))
	var sector := posmod(roundi(bearing/(PI/4.0)),8)
	const DIRECTIONS := ["AHEAD","AHEAD RIGHT","RIGHT","BEHIND RIGHT","BEHIND","BEHIND LEFT","LEFT","AHEAD LEFT"]
	var extent := "%.0f FT" % (distance*3.28084) if distance<161.0 else "%.2f MI" % (distance/1609.344)
	return "PIN  /  %s  /  %s" % [DIRECTIONS[sector],extent]


func _gui_input(event: InputEvent) -> void:
	if not is_visible_in_tree():
		return
	if travel_loading:
		accept_event()
		return
	if event is InputEventMouseMotion:
		_use_virtual_cursor = false
		_keyboard_selection = -1
		queue_redraw()
	elif event is InputEventMouseButton:
		accept_event()
		if event.pressed and event.button_index in [MOUSE_BUTTON_LEFT,MOUSE_BUTTON_RIGHT]:
			_pointer_action(event.position,event.button_index==MOUSE_BUTTON_RIGHT)


func handle_atlas_input(event: InputEvent) -> bool:
	if not is_visible_in_tree():
		return false
	if travel_loading:
		return true
	# Relative motion moves an in-game pointer without disrupting Web pointer lock.
	if event is InputEventMouseMotion:
		_use_virtual_cursor = true
		if event.relative.is_finite() and absf(event.relative.x)<360 and absf(event.relative.y)<240:
			_cursor = (_cursor+event.relative).clamp(Vector2.ZERO,size)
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
				_keyboard_selection = _waypoints.size()-1 if _keyboard_selection<0 else posmod(_keyboard_selection-1,_waypoints.size())
			KEY_RIGHT,KEY_DOWN:
				_keyboard_selection = posmod(_keyboard_selection+1,_waypoints.size())
			KEY_ENTER,KEY_KP_ENTER:
				if _keyboard_selection>=0:
					if _waypoints[_keyboard_selection]["unlocked"]:
						_activate_waypoint(_keyboard_selection)
					else:
						_pin_at(_cursor,_keyboard_selection)
			KEY_P:
				_pin_at(_cursor,_keyboard_selection)
			KEY_BACKSPACE:
				navigation_pin = Vector2.INF
			_:
				return false
		queue_redraw()
		return true
	return false


func _process(_delta: float) -> void:
	if not visible or not is_instance_valid(terrain):
		return
	# The texture is small but generated in slices to avoid a Web frame spike.
	if _row < MAP_SIZE:
		for y in range(_row, mini(_row + 6, MAP_SIZE)):
			for x in MAP_SIZE:
				var p := Vector2((float(x) / (MAP_SIZE - 1) - 0.5) * World.SIDE_METERS, (1.0 - float(y) / (MAP_SIZE - 1)) * World.SIDE_METERS)
				var h: float = terrain.height_at(p)
				var biome: int = terrain.biome_at(p)
				var c: Color = World.BIOME_BASE[biome].lerp(World.BIOME_HIGH[biome], smoothstep(-3.0, 140.0, h))
				if h > 125.0:
					c = c.lerp(Color("#ead5d0"), smoothstep(125.0, 360.0, h))
				if h < World.WATER_LEVEL - 0.10:
					c = Color("#4bb6c2").lerp(Color("#263d85"), smoothstep(3.0, 12.0, -h))
				elif h > 13.0 and fposmod(h, 34.0) < 3.0:
					c = c.darkened(0.14)
				_survey.set_pixel(x, y, c)
		_row += 6
		_texture.update(_survey)
	queue_redraw()

func _screen(p: Vector2, map: Rect2) -> Vector2:
	return map.position + Vector2(p.x / World.SIDE_METERS + 0.5, 1.0 - p.y / World.SIDE_METERS) * map.size

func _draw() -> void:
	if not is_instance_valid(terrain) or not is_instance_valid(actor) or size.y < 230.0:
		return
	var map := _map_rect()
	var side := map.size.x
	draw_rect(Rect2(Vector2.ZERO, size), Color("#09141d8e"))
	draw_rect(map.grow(10), Color("#101f28"))
	draw_texture_rect(_texture, map, false)
	draw_rect(map, AQUA.darkened(0.4), false, 1.5)
	var font := ThemeDB.fallback_font
	draw_string(font, map.position + Vector2(-9,-22), "ASHFALL BASIN   /   FIELD ATLAS", HORIZONTAL_ALIGNMENT_LEFT, -1, 21, INK)
	for i in range(1, 8):
		var d := side * i / 8.0
		draw_line(map.position + Vector2(d, 0), map.position + Vector2(d, side), GRID, 1.0)
		draw_line(map.position + Vector2(0, d), map.position + Vector2(side, d), GRID, 1.0)
	for edge: Array in World.LINKS + World.HUB_LINKS:
		var ca: Vector2 = World.POIS[edge[0]][1]
		var cb: Vector2 = World.POIS[edge[1]][1]
		var a: Vector2 = terrain.route_endpoint(edge[0],cb)
		var b: Vector2 = terrain.route_endpoint(edge[1],ca)
		var mid: Vector2 = terrain.road_bend(edge[0],edge[1],a,b)
		draw_polyline(PackedVector2Array([_screen(a, map), _screen(mid, map), _screen(b, map)]), Color("#d9d4b497"), 1.4, true)
	for index: int in World.FORT_IDS:
		var bounds: Rect2 = terrain.fort_bounds(index)
		var p0 := _screen(bounds.position,map)
		var p1 := _screen(bounds.end,map)
		var area := Rect2(p0,p1-p0)
		draw_rect(area,Color("#9b654a41"))
		draw_rect(area,AMBER.darkened(0.27),false,1.45)
		for gate: Vector2 in [Vector2(area.get_center().x,area.position.y),Vector2(area.get_center().x,area.end.y),
			Vector2(area.position.x,area.get_center().y),Vector2(area.end.x,area.get_center().y)]:
			draw_circle(gate,2.0,INK,true,-1,true)
	for bore: Dictionary in terrain._tunnels:
		var entrance := _screen(bore.a,map)
		var exit := _screen(bore.b,map)
		draw_dashed_line(entrance,exit,Color("#9de6e0"),2.0,3.0,true,true)
		draw_circle(entrance,2.2,AQUA,true,-1,true)
		draw_circle(exit,2.2,AQUA,true,-1,true)
	var nearest := ""
	var nearest_distance := INF
	var player_at := Vector2(actor.global_position.x, World.NORTH - actor.global_position.z)
	if side >= 420.0:
		var region: String = World.REGION_NAMES[int(terrain.biome_at(player_at))]
		draw_string(font, Vector2(map.end.x - 155.0, map.position.y - 20.0), region, HORIZONTAL_ALIGNMENT_RIGHT, 159, 12, ANOMALY)
	for index in World.POIS.size():
		var data: Array = World.POIS[index]
		var at: Vector2 = data[1]
		var center := _screen(at, map)
		var is_village: bool = data[2] == "village"
		var is_anomaly: bool = data[2] == "anomaly"
		draw_circle(center, 6.1, Color("#12212a"), true, -1, true)
		if index == World.HUB_SITE:
			draw_circle(center,8.4,Color("#142229"),true,-1,true)
			draw_arc(center,7.0,0,TAU,24,AQUA,1.5,true)
			draw_line(center+Vector2(-3,0),center+Vector2(3,0),AQUA,1.5,true)
			draw_line(center+Vector2(0,-3),center+Vector2(0,3),AQUA,1.5,true)
		elif terrain.is_secured(index):
			draw_circle(center,4.0,Color("#b1facc"),true,-1,true)
		elif is_village:
			draw_circle(center, 3.8, AQUA, true, -1, true)
		elif is_anomaly:
			draw_colored_polygon(PackedVector2Array([center+Vector2(0,-4),center+Vector2(-4,3),center+Vector2(4,3)]), ANOMALY)
		else:
			draw_set_transform(center, PI * 0.25)
			draw_rect(Rect2(-3.0, -3.0, 6.0, 6.0), AMBER)
			draw_set_transform(Vector2.ZERO)
		if side >= 500.0 and (index==World.HUB_SITE or is_village or at.distance_to(player_at) < 1300.0):
			var words: String = data[0].capitalize()
			var right := center.x < map.end.x - 125.0
			var name_width := font.get_string_size(words, HORIZONTAL_ALIGNMENT_LEFT, -1, 11).x
			var label_at := center + Vector2(8 if right else -name_width - 8.0, 5)
			draw_string_outline(font, label_at, words, HORIZONTAL_ALIGNMENT_LEFT, -1, 11, 4, Color("#102128"))
			draw_string(font, label_at, words, HORIZONTAL_ALIGNMENT_LEFT, -1, 11, INK)
		var distance := at.distance_to(player_at)
		if distance < nearest_distance:
			nearest_distance = distance
			nearest = data[0].capitalize()
	var fort: int = terrain.fort_index_at(player_at)
	if fort>=0:
		nearest = String(World.POIS[fort][0]).capitalize()+" / Fortress"
		nearest_distance = player_at.distance_to(World.POIS[fort][1])
	var at := _screen(player_at.clamp(Vector2(-World.HALF, 0), Vector2(World.HALF, World.SIDE_METERS)), map)
	var forward := -actor.global_basis.z
	var heading := Vector2(forward.x, forward.z).normalized()
	draw_circle(at, 8.3, Color("#102027"), true, -1, true)
	draw_colored_polygon(PackedVector2Array([at + heading * 10.0, at - heading * 4.5 + heading.orthogonal() * 4.0, at - heading * 4.5 - heading.orthogonal() * 4.0]), Color.WHITE)
	var bottom := map.end.y + 30.0
	var distance_text := "%.0f ft" % (nearest_distance * 3.28084) if nearest_distance < 161.0 else "%.2f mi" % (nearest_distance / 1609.344)
	draw_string(font, Vector2(map.position.x - 9.0, bottom), "Nearest: %s · %s" % [nearest, distance_text], HORIZONTAL_ALIGNMENT_LEFT, -1, 14, INK)
	if side > 430.0:
		var legend := Vector2(map.end.x - 188.0, bottom)
		draw_string(font, legend, "●  Settlement", HORIZONTAL_ALIGNMENT_LEFT, -1, 12, AQUA)
		draw_string(font, legend + Vector2(81,0), "◆  Fortress", HORIZONTAL_ALIGNMENT_LEFT, -1, 12, AMBER)
		draw_string(font, legend + Vector2(133,0), "▲  Anomaly", HORIZONTAL_ALIGNMENT_LEFT, -1, 12, ANOMALY)
	draw_string(font, map.position + Vector2(side - 23.0, 26.0), "N", HORIZONTAL_ALIGNMENT_LEFT, -1, 14, INK)
	var one_mile := side * 1609.344 / World.SIDE_METERS
	var scale_at := Vector2(map.end.x - one_mile - 12.0, map.end.y - 15.0)
	draw_line(scale_at, scale_at + Vector2(one_mile, 0.0), INK, 2.0)
	draw_string_outline(font, scale_at + Vector2(one_mile * 0.5 - 12.0, -7.0), "1 MI", HORIZONTAL_ALIGNMENT_LEFT, -1, 11, 4, Color("#102128"))
	draw_string(font, scale_at + Vector2(one_mile * 0.5 - 12.0, -7.0), "1 MI", HORIZONTAL_ALIGNMENT_LEFT, -1, 11, INK)

	_draw_waypoints(map,font)
	if navigation_pin.is_finite():
		var pin_at := _screen(navigation_pin,map)
		draw_circle(pin_at,7.0,Color("#131b29"),true,-1,true)
		draw_arc(pin_at,6.0,0,TAU,24,PIN,2,true)
		draw_circle(pin_at,2.1,PIN,true,-1,true)
		draw_string_outline(font,pin_at+Vector2(9,-6),"PIN",HORIZONTAL_ALIGNMENT_LEFT,-1,11,4,Color("#131b29"))
		draw_string(font,pin_at+Vector2(9,-6),"PIN",HORIZONTAL_ALIGNMENT_LEFT,-1,11,PIN)
	if travel_loading:
		var card := Rect2(map.get_center()-Vector2(117,23),Vector2(234,46))
		draw_rect(card,Color("#101f28"))
		draw_rect(card,AQUA,false,1.4)
		draw_string(font,card.position+Vector2(0,29),"PREPARING LANDING",HORIZONTAL_ALIGNMENT_CENTER,card.size.x,15,INK)


func _draw_waypoints(map: Rect2,font: Font) -> void:
	var captured := _use_virtual_cursor
	var pointer := _cursor if captured else get_local_mouse_position()
	var hover := _keyboard_selection if _keyboard_selection>=0 else _waypoint_at(pointer)
	for index in _waypoints.size():
		var point: Dictionary = _waypoints[index]
		var center := _waypoint_screen(point,map)
		var edge := TOWER_ONLINE if point["unlocked"] else TOWER_LOCKED
		var active := index==hover
		draw_circle(center,10.5 if active else 8.3,Color("#131b29"),true,-1,true)
		draw_arc(center,10.0 if active else 7.8,0,TAU,28,edge,2.1 if active else 1.25,true)
		if point["unlocked"]:
			# Lit pylon and signal arcs.
			draw_polyline(PackedVector2Array([center+Vector2(-3.5,4),center+Vector2(0,-3.7),center+Vector2(3.5,4)]),edge,1.35,true)
			draw_line(center+Vector2(-2,1.5),center+Vector2(2,1.5),edge,1.1,true)
			draw_circle(center+Vector2(0,-4.7),1.15,edge,true,-1,true)
		else:
			# A padlock makes state legible without depending on color.
			draw_arc(center+Vector2(0,-0.8),2.6,PI,TAU,12,edge,1.05,true)
			draw_rect(Rect2(center+Vector2(-3,-0.7),Vector2(6,4.6)),edge)
	if hover>=0 and hover<_waypoints.size():
		var chosen: Dictionary = _waypoints[hover]
		var legend := "CLICK OR ENTER TO FAST TRAVEL" if chosen["unlocked"] else "LOCKED · CLICK TO PIN / DEFEAT SUMMIT COMMANDER"
		var ink := TOWER_ONLINE if chosen["unlocked"] else TOWER_LOCKED
		var label := "%s    /    %s" % [str(chosen["title"]).to_upper(),legend]
		draw_string(font,Vector2(map.position.x-9,map.end.y+53),label,HORIZONTAL_ALIGNMENT_LEFT,-1,12,ink)
	elif not _waypoints.is_empty():
		draw_string(font,Vector2(map.position.x-9,map.end.y+53),"CLICK MAP TO PIN · CLICK PIN AGAIN TO CLEAR",HORIZONTAL_ALIGNMENT_LEFT,-1,12,TOWER_ONLINE)
	if captured and not _waypoints.is_empty():
		var trail := PackedVector2Array([pointer,pointer+Vector2(2,13),pointer+Vector2(5,8),pointer+Vector2(11,8)])
		draw_colored_polygon(trail,Color("#f5f5eb"))
		draw_polyline(PackedVector2Array([trail[0],trail[1],trail[2],trail[3],trail[0]]),Color("#14212a"),1.3,true)
