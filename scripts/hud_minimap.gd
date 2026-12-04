extends Control
## Local, north-up navigation using pre-baked Basin data. No second 3D view
## and no terrain sampling in the HUD.
const World = preload("res://scripts/open_world.gd")
const Road = preload("res://scripts/frontier_road.gd")
const Bore = preload("res://scripts/frontier_tunnels.gd")
const RANGE_M := 240.0
const ROAD_CACHE_M := 28.0
const INK := Color("#eef7f8")
const ROAD_INK := Color("#b8c4ae")
const AQUA := Color("#91f0dc")
const AMBER := Color("#ffcf80")
const PIN := Color("#fa8fea")
const GRID := Color("#709b9c36")
const DRAW_INTERVAL_MS := 48

var terrain: Node3D
var actor: Node3D
var atlas: Control
var _road_center := Vector2.INF
var _road_lines := PackedVector2Array()
var _route_center := Vector2.INF
var _route_revision := -1
var _route_lines := PackedVector2Array()
var _redraw_after := 0

func _ready() -> void:
	mouse_filter = Control.MOUSE_FILTER_IGNORE

func _process(_delta: float) -> void:
	if not is_visible_in_tree():
		return
	var now := Time.get_ticks_msec()
	if now >= _redraw_after:
		_redraw_after = now+DRAW_INTERVAL_MS
		queue_redraw()

static func map_offset(point: Vector2, origin: Vector2, radius: float) -> Vector2:
	var delta := point-origin
	return Vector2(delta.x,-delta.y)*(radius/RANGE_M)

static func clip_line(a: Vector2,b: Vector2,radius: float) -> PackedVector2Array:
	var ray := b-a
	var length := ray.length_squared()
	if length<0.0001:
		return PackedVector2Array()
	var middle := -a.dot(ray)/length
	var gap := radius*radius-(a+ray*middle).length_squared()
	if gap<=0.0:
		return PackedVector2Array()
	var half_width := sqrt(gap/length)
	var entry := maxf(0.0,middle-half_width)
	var exit := minf(1.0,middle+half_width)
	if entry>=exit:
		return PackedVector2Array()
	return PackedVector2Array([a+ray*entry,a+ray*exit])

func _cache_roads(at: Vector2) -> void:
	if _road_center.distance_squared_to(at)<ROAD_CACHE_M*ROAD_CACHE_M:
		return
	_road_center = at
	_road_lines.clear()
	var extent := Vector2.ONE*(RANGE_M+ROAD_CACHE_M)
	var first: Vector2i = terrain._cell(at-extent)
	var last: Vector2i = terrain._cell(at+extent)
	var seen := {}
	var forts := {}
	for y in range(first.y,last.y+1):
		for x in range(first.x,last.x+1):
			var key := Vector2i(x,y)
			for line: Array in terrain._roads.get(key,[]):
				var a: Vector2 = line[0]
				var b: Vector2 = line[1]
				var id := Vector4(a.x,a.y,b.x,b.y)
				if not seen.has(id):
					seen[id] = true
					_road_lines.append(a)
					_road_lines.append(b)
			for fort: int in terrain._fort_cells.get(key,[]):
				forts[fort] = true
	for fort: int in forts:
		for line: Array in Road.fort_arterials(World.POIS[fort][1],World.FORT_SIDE):
			_road_lines.append(line[0])
			_road_lines.append(line[1])

func _cache_route(at: Vector2) -> void:
	var paths: Array[PackedVector2Array] = atlas.road_preview_for(at)
	if _route_revision==atlas.road_preview_revision \
			and _route_center.distance_squared_to(at)<ROAD_CACHE_M*ROAD_CACHE_M:
		return
	_route_revision = atlas.road_preview_revision
	_route_center = at
	_route_lines.clear()
	# Keep the on-screen clipping loop local, even if the set destination
	# spans the entire Basin. The margin covers motion until the next cache.
	var extent := Vector2.ONE*(RANGE_M+ROAD_CACHE_M)
	var low := at-extent
	var high := at+extent
	for path: PackedVector2Array in paths:
		for i in range(1,path.size()):
			var a := path[i-1]
			var b := path[i]
			if maxf(a.x,b.x)<low.x or minf(a.x,b.x)>high.x or maxf(a.y,b.y)<low.y or minf(a.y,b.y)>high.y:
				continue
			_route_lines.append(a)
			_route_lines.append(b)

# Dashes still show that a passage exists. Only the navigational highlight
# is interrupted on the wrong level; the surface roads and pin stay visible.
func _bore_on_other_level(at: Vector2, feet_y: float) -> Dictionary:
	for id: int in terrain._tunnel_bins.get(terrain._cell(at),[]):
		var bore: Dictionary = terrain._tunnels[id]
		var q := Bore.coordinates(bore,at)
		if absf(q.y)<=Bore.WIDTH*.5 and q.x>=float(bore.roof_first) and q.x<=float(bore.roof_last):
			if not terrain.road_guidance_matches_height(at,feet_y):
				return bore
	return {}


static func _highlight_spans(a: Vector2,b: Vector2,buried: Dictionary) -> PackedVector2Array:
	if buried.is_empty():
		return PackedVector2Array([a,b])
	var qa := Bore.coordinates(buried,a)
	var qb := Bore.coordinates(buried,b)
	# Only the bore's own straight centerline is hidden. An independent
	# road crossing it in plan keeps its highlight.
	var run := qb.x-qa.x
	if maxf(absf(qa.y),absf(qb.y))>0.08 or absf(run)<.001:
		return PackedVector2Array([a,b])
	var first := (float(buried.roof_first)-qa.x)/run
	var last := (float(buried.roof_last)-qa.x)/run
	var lo := maxf(0.0,minf(first,last))
	var hi := minf(1.0,maxf(first,last))
	if lo>=hi:
		return PackedVector2Array([a,b])
	var spans := PackedVector2Array()
	if lo>.00001:
		spans.append(a)
		spans.append(a.lerp(b,lo))
	if hi<.99999:
		spans.append(a.lerp(b,hi))
		spans.append(b)
	return spans


func _visible_segments(lines: PackedVector2Array,at: Vector2,center: Vector2,radius: float,buried := {}) -> PackedVector2Array:
	var batch := PackedVector2Array()
	for i in range(0,lines.size(),2):
		# The normal redraw path stays a single clip per authored segment.
		if buried.is_empty():
			_append_visible(batch,lines[i],lines[i+1],at,center,radius)
		else:
			var spans := _highlight_spans(lines[i],lines[i+1],buried)
			for j in range(0,spans.size(),2):
				_append_visible(batch,spans[j],spans[j+1],at,center,radius)
	return batch


static func _append_visible(batch: PackedVector2Array,a: Vector2,b: Vector2,at: Vector2,center: Vector2,radius: float) -> void:
	var line := clip_line(map_offset(a,at,radius),map_offset(b,at,radius),radius-2.5)
	if line.size()==2:
		batch.append(center+line[0])
		batch.append(center+line[1])


func _draw() -> void:
	if not is_instance_valid(terrain) or not is_instance_valid(actor) or not is_instance_valid(atlas):
		return
	var radius := minf(size.x,size.y)*0.5-6.0
	if radius<24.0:
		return
	var center := size*0.5
	var at: Vector2 = terrain._map(actor.global_position)
	_cache_roads(at)
	_cache_route(at)
	draw_circle(center,radius+4,Color("#09141de8"),true,-1,true)
	draw_circle(center,radius,Color("#182831"),true,-1,true)
	draw_arc(center,radius*.5,0,TAU,44,GRID,1.0,true)
	for axis: Vector2 in [Vector2.RIGHT,Vector2.UP]:
		draw_line(center-axis*(radius-1.0),center+axis*(radius-1.0),GRID,1.0,true)
	var batch := _visible_segments(_road_lines,at,center,radius)
	if batch.size()>=2:
		draw_multiline(batch,ROAD_INK,1.6,true)
	for bore: Dictionary in terrain._tunnels:
		var line := clip_line(map_offset(bore.a,at,radius),map_offset(bore.b,at,radius),radius-2.5)
		if line.size()==2:
			draw_dashed_line(center+line[0],center+line[1],AQUA,1.8,3.8,true,true)
	var guide := _visible_segments(_route_lines,at,center,radius,
		_bore_on_other_level(at,actor.global_position.y))
	if guide.size()>=2:
		draw_multiline(guide,Color("#422c4c"),5.0,true)
		draw_multiline(guide,PIN,2.6,true)
	for site: Array in World.POIS:
		var offset := map_offset(site[1],at,radius)
		if offset.length_squared()<pow(radius-6.0,2.0):
			draw_circle(center+offset,3.1,AMBER,true,-1,true)
	for waypoint: Dictionary in atlas._waypoints:
		var offset := map_offset(waypoint.map,at,radius)
		if offset.length_squared()<pow(radius-6.0,2.0):
			var ink := AQUA if waypoint.unlocked else Color("#d5c6aa")
			draw_arc(center+offset,4.0,0,TAU,16,ink,1.2,true)
	if atlas.navigation_pin.is_finite():
		var offset := map_offset(atlas.navigation_pin,at,radius)
		var pin_at := center+offset.limit_length(radius-7.0)
		draw_circle(pin_at,6.0,Color("#131b29"),true,-1,true)
		draw_arc(pin_at,4.9,0,TAU,20,PIN,1.7,true)
		draw_circle(pin_at,1.6,PIN,true,-1,true)
	var world_forward: Vector3 = -actor.global_basis.z
	var heading := Vector2(world_forward.x,world_forward.z).normalized()
	if heading.is_zero_approx():
		heading = Vector2.UP
	draw_circle(center,8.9,Color("#131b29"),true,-1,true)
	draw_colored_polygon(PackedVector2Array([center+heading*8.1,center-heading*4.8+heading.orthogonal()*4.3,
		center-heading*3.2,center-heading*4.8-heading.orthogonal()*4.3]),INK)
	draw_arc(center,radius,0,TAU,64,Color("#63878c"),1.2,true)
	var north := center+Vector2(0,-radius+4.0)
	draw_circle(north,8.5,Color("#131b29"),true,-1,true)
	draw_string(ThemeDB.fallback_font,north+Vector2(-8,4),"N",HORIZONTAL_ALIGNMENT_CENTER,16,11,INK)
