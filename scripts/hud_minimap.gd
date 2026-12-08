extends Control
## Local, north-up navigation using pre-baked Basin data. No second 3D view
## and no terrain sampling in the HUD.
const World = preload("res://scripts/open_world.gd")
const Road = preload("res://scripts/frontier_road.gd")
const Bore = preload("res://scripts/frontier_tunnels.gd")
const RANGE_M := 240.0
const Hub := preload("res://scripts/meridian_twin_keels.gd")
const ROAD_CACHE_M := 28.0
const INK := Color("#eef7f8")
const ROAD_INK := Color("#b8c4ae") # Secondary road legend text.
const AQUA := Color("#91f0dc")
const AMBER := Color("#ffcf80")
const PIN := Color("#fa8fea")
const GRID := Color("#709b9c36")
const FORT_OUTLINE := Color("#a39a7c80")
const ANOMALY := Color("#ca9adf")
const DRAW_INTERVAL_MS := 48

var terrain: Node3D
var actor: Node3D
var atlas: Control
var _road_center := Vector2.INF
var _road_lines := PackedVector2Array()
var _district_lines := PackedVector2Array()
var _route_center := Vector2.INF
var _route_revision := -1
var _route_lines := PackedVector2Array()
var _redraw_after := 0
var _station_lines: Array[PackedVector2Array] = []
var _station_transform := Transform3D(Basis.IDENTITY,Vector3.INF)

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
	_district_lines.clear()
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
		var center: Vector2 = terrain.site_map(fort)
		_district_lines.append_array(district_outline(center,World.FORT_HALF))
		for line: Array in Road.fort_arterials(center,World.FORT_SIDE):
			_road_lines.append(line[0])
			_road_lines.append(line[1])

static func district_outline(center: Vector2,half: float) -> PackedVector2Array:
	var nw := center+Vector2(-half,half)
	var ne := center+Vector2(half,half)
	var se := center+Vector2(half,-half)
	var sw := center+Vector2(-half,-half)
	return PackedVector2Array([nw,ne,ne,se,se,sw,sw,nw])

static func pin_edge_direction(offset: Vector2,radius: float) -> Vector2:
	return offset.normalized() if offset.length()>radius-7.0 else Vector2.ZERO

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


# World-space geometry, not a symbolic icon or another rendering camera.
func _cache_station() -> void:
	if not is_instance_valid(terrain.base) or not is_instance_valid(terrain.base._new_hub):
		_station_lines.clear()
		_station_transform=Transform3D(Basis.IDENTITY,Vector3.INF)
		return
	var hub:Node3D=terrain.base._new_hub
	if hub.global_transform==_station_transform:
		return
	_station_transform=hub.global_transform
	_station_lines.clear()
	# Use the real guarded perimeter, not the closed floor polygon:
	# otherwise the map puts a wall across each ramp and bridge entrance.
	for keel_name:String in ["PortKeel","StarboardKeel"]:
		var keel:=PackedVector2Array()
		var rim:=hub.get_node_or_null(keel_name+"/RecessedDeckRimBody") as StaticBody3D
		if rim!=null:
			for child:Node in rim.get_children():
				var section:=child as CollisionShape3D
				if section==null:
					continue
				var solid:=section.shape as ConvexPolygonShape3D
				if solid==null or solid.points.size()!=8:
					continue
				# Each authored prism gives the two bottom edge pairs first.
				# Centering those pairs preserves both cut faces and miters.
				var points:=solid.points
				keel.append(terrain._map(section.to_global((points[0]+points[1])*.5)))
				keel.append(terrain._map(section.to_global((points[2]+points[3])*.5)))
		_station_lines.append(keel)
	var bridge:=PackedVector2Array()
	# Use the complete glazed corridor, including its unequal necks.
	# The central deck alone stops short of the port doorway.
	var bridge_root:=hub.get_node_or_null("SkybridgeBelowTrack") as Node3D
	if bridge_root!=null:
		for pair:Array in [["PortBridgeNeckWallSouth","MuseumBridgeNeckGlass"],["PortBridgeNeckWallNorth","MuseumBridgeNeckGlass"]]:
			var port_wall:=bridge_root.get_node_or_null(pair[0]) as MeshInstance3D
			var museum_wall:MeshInstance3D=null
			if port_wall!=null:
				for candidate:MeshInstance3D in bridge_root.find_children(pair[1]+"*","MeshInstance3D",false,false):
					if signf(candidate.position.z)==signf(port_wall.position.z):
						museum_wall=candidate
						break
			if port_wall==null or museum_wall==null:
				continue
			var left:=port_wall.get_aabb().position.x
			var right:=museum_wall.get_aabb().end.x
			bridge.append(terrain._map(port_wall.to_global(Vector3(left,0,0))))
			bridge.append(terrain._map(museum_wall.to_global(Vector3(right,0,0))))
	_station_lines.append(bridge)
	var ramp:=PackedVector2Array()
	# The paved starboard lane extends 5.5 m either side of its center.
	for x:float in [-5.5,5.5]:
		for endpoint:Vector3 in [Hub.ARRIVAL_FOOT,Hub.ARRIVAL_THRESHOLD]:
			ramp.append(terrain._map(hub.to_global(endpoint+Vector3(x,0,0))))
	_station_lines.append(ramp)
	# Port arrival has a longer slope and a flat apron. Use their shared
	# deck datum and actual 11 m pavement width, not the starboard width.
	var port_ramp:=PackedVector2Array()
	for x:float in [-5.5,5.5]:
		for endpoint:Vector3 in [Hub.PORT_RAMP_THRESHOLD,Vector3(Hub.PORT_RAMP_FOOT.x,0,Hub.PORT_RAMP_APRON_END)]:
			port_ramp.append(terrain._map(hub.to_global(endpoint+Vector3(x,0,0))))
	port_ramp.append(terrain._map(hub.to_global(Vector3(Hub.PORT_RAMP_FOOT.x-5.5,0,Hub.PORT_RAMP_APRON_END))))
	port_ramp.append(terrain._map(hub.to_global(Vector3(Hub.PORT_RAMP_FOOT.x+5.5,0,Hub.PORT_RAMP_APRON_END))))
	_station_lines.append(port_ramp)
	for r:float in [Hub.ROAD_INNER,Hub.ROAD_OUTER]:
		var ring:=PackedVector2Array()
		for i in 128:
			if r==Hub.ROAD_OUTER and hub._track_entry_throat(i):
				continue
			for j in [i,i+1]:
				var a:=TAU*float(j)/128.0
				ring.append(terrain._map(hub.to_global(Vector3(cos(a)*r,0,sin(a)*r))))
		_station_lines.append(ring)

func _draw_station(at:Vector2,center:Vector2,radius:float) -> void:
	_cache_station()
	for i in _station_lines.size():
		var lines:=_visible_segments(_station_lines[i],at,center,radius)
		if lines.size()>=2:
			draw_multiline(lines,Color("#101b22"),3.2,true)
			draw_multiline(lines,AMBER if i<5 else AQUA,1.35,true)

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
	for fraction: float in [.25,.5,.75]:
		draw_arc(center,radius*fraction,0,TAU,44,GRID,1.0,true)
	for tick in 24:
		var outward := Vector2.UP.rotated(TAU*float(tick)/24.0)
		var length := 5.0 if tick%6==0 else 2.5
		draw_line(center+outward*(radius-length),center+outward*(radius-1.0),GRID,1.0,true)
	for axis: Vector2 in [Vector2.RIGHT,Vector2.UP]:
		draw_line(center-axis*(radius-1.0),center+axis*(radius-1.0),GRID,1.0,true)
	var districts := _visible_segments(_district_lines,at,center,radius)
	if districts.size()>=2:
		draw_multiline(districts,FORT_OUTLINE,1.0,true)
	var batch := _visible_segments(_road_lines,at,center,radius)
	if batch.size()>=2:
		var mapped_road := Road.map_stroke(radius/RANGE_M)
		draw_multiline(batch,Road.MAP_SHOULDER,mapped_road.x,true)
		draw_multiline(batch,Road.MAP_DECK,mapped_road.y,true)
	for bore: Dictionary in terrain._tunnels:
		var line := clip_line(map_offset(bore.a,at,radius),map_offset(bore.b,at,radius),radius-2.5)
		if line.size()==2:
			draw_dashed_line(center+line[0],center+line[1],AQUA,1.8,3.8,true,true)
	_draw_station(at,center,radius)
	var show_kind:int=atlas.meridian_show_kind()
	if show_kind!=0 and is_instance_valid(terrain.base) and is_instance_valid(terrain.base._new_hub):
		var station_offset:=map_offset(terrain._map(terrain.base._new_hub.global_position),at,radius)
		var badge_offset:=station_offset+Vector2(0,-10)
		if badge_offset.length()<radius-9.0:
			atlas.draw_meridian_show_badge(self,center+badge_offset,show_kind,Time.get_ticks_msec()*.0014,5.5)
	var guide := _visible_segments(_route_lines,at,center,radius,
		_bore_on_other_level(at,actor.global_position.y))
	if guide.size()>=2:
		draw_multiline(guide,Color("#422c4c"),5.0,true)
		draw_multiline(guide,PIN,2.6,true)
	for site_index in World.POIS.size():
		var site: Array = World.POIS[site_index]
		var has_boss: bool = terrain.commander_pending(site_index)
		var offset := map_offset(terrain.site_map(site_index)+World.COMMAND_LIFT_OFFSET if has_boss else terrain.site_map(site_index),at,radius)
		if offset.length_squared()<pow(radius-6.0,2.0):
			var marker := center+offset
			if has_boss:
				_draw_boss_diamond(marker)
				continue
			match String(site[2]):
				"anomaly":
					draw_colored_polygon(PackedVector2Array([marker+Vector2.UP*4.,marker+Vector2.RIGHT*3.,marker+Vector2.DOWN*4.,marker+Vector2.LEFT*3.]),ANOMALY)
				"outpost", "base":
					draw_rect(Rect2(marker-Vector2.ONE*3.,Vector2.ONE*6.),AMBER,false,1.3)
				_:
					draw_circle(marker,3.1,AMBER,true,-1,true)
	for waypoint: Dictionary in atlas._waypoints:
		var offset := map_offset(waypoint.map,at,radius)
		if offset.length_squared()<pow(radius-6.0,2.0):
			var ink := AQUA if waypoint.unlocked else Color("#d5c6aa")
			if atlas.is_meridian_marker(waypoint):
				if not _station_lines.is_empty():
					continue
				var station_at:=center+offset
				var hull:PackedVector2Array=atlas.meridian_outline(station_at,5.5)
				draw_colored_polygon(hull.slice(0,hull.size()-1),Color("#131b29"))
				draw_polyline(hull,AMBER,1.3,true)
				for side:float in [-1.0,1.0]:
					draw_line(station_at+Vector2(side*1.9,-2.1),station_at+Vector2(side*1.9,2.1),AMBER,1.1,true)
				draw_line(station_at+Vector2(-1.9,0),station_at+Vector2(1.9,0),AMBER,1.0,true)
			elif waypoint.get("boss",false):
				_draw_boss_diamond(center+offset)
			else:
				draw_arc(center+offset,4.0,0,TAU,16,ink,1.2,true)
	if atlas.navigation_pin.is_finite():
		var offset := map_offset(atlas.navigation_pin,at,radius)
		var pin_at := center+offset.limit_length(radius-7.0)
		draw_circle(pin_at,6.0,Color("#131b29"),true,-1,true)
		draw_arc(pin_at,4.9,0,TAU,20,PIN,1.7,true)
		draw_circle(pin_at,1.6,PIN,true,-1,true)
		var outward := pin_edge_direction(offset,radius)
		if not outward.is_zero_approx():
			var side := outward.orthogonal()*3.0
			draw_colored_polygon(PackedVector2Array([pin_at+outward*5.,pin_at-outward+side,pin_at-outward-side]),PIN)
	var world_forward: Vector3 = -actor.global_basis.z
	var heading := Vector2(world_forward.x,world_forward.z).normalized()
	if heading.is_zero_approx():
		heading = Vector2.UP
	draw_circle(center,8.9,Color("#131b29"),true,-1,true)
	draw_colored_polygon(PackedVector2Array([center+heading*8.1,center-heading*4.8+heading.orthogonal()*4.3,
		center-heading*3.2,center-heading*4.8-heading.orthogonal()*4.3]),INK)
	draw_arc(center,radius,0,TAU,64,Color("#63878c"),1.2,true)
	for cardinal in 4:
		var at_rim := center+Vector2.UP.rotated(TAU*float(cardinal)/4.)*(radius-4.)
		draw_circle(at_rim,7.5,Color("#131b29"),true,-1,true)
		draw_string(ThemeDB.fallback_font,at_rim+Vector2(-8,4),["N","E","S","W"][cardinal],HORIZONTAL_ALIGNMENT_CENTER,16,10,INK if cardinal==0 else ROAD_INK)
	# The scale bar is derived from the map's actual world-to-screen ratio.
	var bar := Vector2(center.x-radius*.55,center.y+radius*.68)
	var width := radius*100.0/RANGE_M
	draw_line(bar,bar+Vector2.RIGHT*width,INK,1.4,true)
	for end: float in [0.0,width]:
		draw_line(bar+Vector2(end,-2.),bar+Vector2(end,2.),INK,1.0,true)
	draw_string(ThemeDB.fallback_font,bar+Vector2(0,-4),"100 m",HORIZONTAL_ALIGNMENT_LEFT,-1,9,INK)


func _draw_boss_diamond(at: Vector2) -> void:
	draw_circle(at,6,Color("#142129"),true,-1,true)
	draw_colored_polygon(PackedVector2Array([at+Vector2.UP*5,at+Vector2.RIGHT*4,at+Vector2.DOWN*5,at+Vector2.LEFT*4]),Color("#ffc45c"))
	draw_circle(at,1.45,Color("#142129"),true,-1,true)
