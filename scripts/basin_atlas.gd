extends Control
## Hold-to-view field map, rendered from the actual basin's elevation sampler.
const World = preload("res://scripts/open_world.gd")
const MAP_SIZE := 96
const INK := Color("#ece9fd")
const AQUA := Color("#8ef4de")
const GRID := Color("#cfbddf37")
const AMBER := Color("#ffd575")
const ANOMALY := Color("#ef9dfa")

var terrain: Node3D
var actor: Node3D
var _survey: Image
var _texture: ImageTexture
var _row := 0

func _ready() -> void:
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	texture_filter = CanvasItem.TEXTURE_FILTER_LINEAR
	_survey = Image.create_empty(MAP_SIZE, MAP_SIZE, false, Image.FORMAT_RGB8)
	_survey.fill(Color("#292539"))
	_texture = ImageTexture.create_from_image(_survey)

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
	var side := minf(size.y - 122.0, minf(size.x - 60.0, 575.0))
	var map := Rect2(Vector2((size.x - side) * 0.5, (size.y - side) * 0.5 + 6.0), Vector2(side, side))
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
