extends Node3D
## Streamed exterior world. One Godot unit is one metre; the bounds enclose 15 mi².
signal enemy_down

const Guard = preload("res://scripts/enemy.gd")
const SIDE_METERS := 1609.344 * sqrt(15.0)
const HALF := SIDE_METERS * 0.5
const NORTH := -191.5
const ENTRY_HEIGHT := -0.04
const CELL := 128.0
const CELLS := 49
const SUBDIVISIONS := 16
const VIEW_RADIUS := 4
const PHYSICS_RADIUS := 1
const COARSE_GROUP_SIZE := 4
const COARSE_RADIUS := 4
const COARSE_RESOLUTION := 4
const COARSE_CELLS := 13
const WATER_LEVEL := -3.2
const POIS := [
	["HOLLOW OUTPOST", Vector2(0, 78), "outpost"],
	["ALDERWICK", Vector2(250, 360), "village"],
	["CLEARWATER WATCH", Vector2(-190, 585), "outpost"],
	["ROWAN'S FERRY", Vector2(416, 1090), "village"],
	["PINEBREAK CAMP", Vector2(-570, 990), "outpost"],
	["HEARTHGLEN", Vector2(890, 1615), "village"],
	["CARVER'S GATE", Vector2(-1110, 1490), "outpost"],
	["IRONVALE", Vector2(-1950, 2700), "village"],
	["SNOWLINE RELAY", Vector2(1640, 2570), "outpost"],
	["GREENBRIDGE", Vector2(-920, 3400), "village"],
	["FROSTWATER POST", Vector2(1860, 4150), "outpost"],
	["HUSHWELL", Vector2(240, 4830), "village"],
	["LAST LIGHT", Vector2(-1110, 5480), "outpost"],
	["WEST REACH", Vector2(-2500, 4950), "village"],
	["SOUTH CAIRN", Vector2(1540, 5650), "outpost"],
]
const LINKS := [[0,1],[0,2],[1,3],[2,4],[3,5],[4,6],[6,7],[5,8],[7,9],[8,10],[9,11],[10,11],[11,12],[12,13],[11,14],[6,5]]
const BASINS := [
	Vector4(120, 745, 229, 318),
	Vector4(-740, 1910, 420, 300),
	Vector4(930, 3350, 428, 730),
	Vector4(-450, 5780, 320, 243),
]
const PEAKS := [
	Vector4(-980, 800, 600, 280), Vector4(1010, 780, 550, 235),
	Vector4(-1760, 1550, 750, 480), Vector4(1840, 1400, 665, 415),
	Vector4(-2330, 3280, 650, 510), Vector4(2440, 3020, 645, 570),
	Vector4(-1440, 4400, 620, 380), Vector4(2510, 4770, 700, 495),
	Vector4(320, 5300, 650, 385), Vector4(-2220, 5800, 750, 455),
]
const REGION_NAMES := ["HOLLOW PASS","CLEARWATER BASIN","PINEBREAK","IRONVALE RIDGE","FROSTWATER","SOUTH REACH"]
var enemies: Array[CharacterBody3D] = []
var chunks: Dictionary = {}
var colliders: Dictionary = {}
var _stream_queue: Array[Vector2i] = []
var _coarse: Dictionary = {}
var _coarse_queue: Array[Vector2i] = []
var _dirty_coarse: Dictionary = {}
var _coarse_focus := Vector2i(-999,-999)
var _encounter_keys: Dictionary = {}
var _defeated: Dictionary = {}
var _focus := Vector2i(-999, -999)
var _noise := FastNoiseLite.new()
var _terrain_mat: StandardMaterial3D
var _water_mat: ShaderMaterial
var _wood: StandardMaterial3D
var _stone: StandardMaterial3D
var _roof: StandardMaterial3D
var _trim: StandardMaterial3D
var _lamp: StandardMaterial3D
var _trail_mat: StandardMaterial3D
var _tree_mesh: Array[Mesh] = []
var _rock_mesh: Mesh
var _spruce_trunk_mesh: Mesh
var _rng := RandomNumberGenerator.new()

func _ready() -> void:
	_noise.seed = 427129
	_noise.frequency = 0.0068
	_noise.fractal_octaves = 3
	_terrain_mat = _mat(Color.WHITE, 1.0)
	_terrain_mat.vertex_color_use_as_albedo = true
	_terrain_mat.cull_mode = BaseMaterial3D.CULL_DISABLED
	_water_mat = ShaderMaterial.new()
	var water_shader := Shader.new()
	water_shader.code = """
shader_type spatial;
render_mode cull_disabled, specular_schlick_ggx;
varying vec2 water_pos;
void vertex() {
	water_pos = (MODEL_MATRIX * vec4(VERTEX,1.0)).xz;
}
void fragment() {
	float a = sin(water_pos.x * 1.38 + water_pos.y * 0.72 + TIME * 1.63);
	float b = cos(water_pos.x * -0.63 + water_pos.y * 2.41 + TIME * 1.12);
	float ripples = a * b * 0.5 + 0.5;
	ALBEDO = mix(vec3(0.11,0.26,0.31),vec3(0.35,0.61,0.63),ripples*0.64);
	ROUGHNESS = 0.29 + ripples*0.17;
	SPECULAR = 0.46;
	NORMAL = normalize(NORMAL + vec3(a * 0.029, b * 0.024, 0.0));
}
"""
	_water_mat.shader = water_shader
	_wood = _mat(Color("#675744"), 0.95)
	_stone = _mat(Color("#53616a"), 0.95)
	_roof = _mat(Color("#283c44"), 0.84)
	_trim = _mat(Color("#b1a289"), 0.89)
	_lamp = _mat(Color("#ffd995"), 0.7)
	_lamp.emission_enabled = true
	_lamp.emission = Color("#f9ad55")
	_lamp.emission_energy_multiplier = 0.76
	_trail_mat = _mat(Color("#a78d63"), 1.0)
	for hue: String in ["#254d3d", "#355b49", "#47684d", "#3d5946"]:
		var foliage := CylinderMesh.new()
		foliage.top_radius = 0.0
		foliage.bottom_radius = 1.7
		foliage.height = 4.4
		foliage.radial_segments = 6
		foliage.rings = 0
		foliage.material = _mat(Color(hue), 0.96)
		_tree_mesh.append(foliage)
	var trunk := CylinderMesh.new()
	trunk.top_radius = 0.115
	trunk.bottom_radius = 0.28
	trunk.height = 3.4
	trunk.radial_segments = 5
	trunk.rings = 0
	trunk.material = _wood
	_spruce_trunk_mesh = trunk
	var rock := SphereMesh.new()
	rock.radial_segments = 7
	rock.rings = 2
	rock.material = _stone
	_rock_mesh = rock
	_build_boundaries()
func _mat(color: Color, rough: float) -> StandardMaterial3D:
	var m := StandardMaterial3D.new()
	m.albedo_color = color
	m.roughness = rough
	return m

func _world(pos: Vector2, h: float = 0.0) -> Vector3:
	return Vector3(pos.x, h, NORTH - pos.y)

func _map(at: Vector3) -> Vector2:
	return Vector2(at.x, NORTH - at.z)

func _cell(p: Vector2) -> Vector2i:
	return Vector2i(clampi(floori((p.x + HALF) / CELL), 0, CELLS - 1), clampi(floori(p.y / CELL), 0, CELLS - 1))

func _valid_cell(key: Vector2i) -> bool:
	return key.x >= 0 and key.x < CELLS and key.y >= 0 and key.y < CELLS

func _origin(key: Vector2i) -> Vector2:
	return Vector2(key.x * CELL - HALF, key.y * CELL)

func contains_position(at: Vector3) -> bool:
	var p := _map(at)
	return p.x >= -HALF and p.x <= HALF and p.y >= 0.0 and p.y <= SIDE_METERS

func _closest_segment(p: Vector2, a: Vector2, b: Vector2) -> float:
	var delta := b - a
	return p.distance_to(a + delta * clampf((p - a).dot(delta) / delta.length_squared(), 0.0, 1.0))

func _trail_distance(p: Vector2) -> float:
	var r := _closest_segment(p, Vector2.ZERO, Vector2(0, 78))
	for edge: Array in LINKS:
		var a: Vector2 = POIS[edge[0]][1]
		var b: Vector2 = POIS[edge[1]][1]
		# Make the routes meander along the slopes rather than forming perfect straight lines.
		var midpoint := a.lerp(b, 0.5) + (b-a).orthogonal().normalized() * minf(40.0, (b-a).length()*0.07)
		r = minf(r, minf(_closest_segment(p, a, midpoint), _closest_segment(p, midpoint, b)))
	return r

func _water_depth(p: Vector2) -> float:
	var depth := 0.0
	for basin: Vector4 in BASINS:
		var q := (p - Vector2(basin.x, basin.y)) / Vector2(basin.z, basin.w)
		var r := q.length() + _noise.get_noise_2d(p.x * 1.24 + 81.0, p.y * 1.24) * 0.12
		depth = maxf(depth, (1.0 - r) * 27.0)
	var river_x := 115.0 + sin(p.y / 194.0) * 96.0 - maxf(0.0, p.y - 1460.0) * 0.36
	if p.y > 590.0 and p.y < 3100.0:
		depth = maxf(depth, 9.5 - absf(p.x - river_x) * 0.50)
	return depth

func _base_height(p: Vector2) -> float:
	var peaks := 0.0
	for peak: Vector4 in PEAKS:
		var distance := p.distance_to(Vector2(peak.x, peak.y)) / peak.z
		var fraction := maxf(0.0, 1.0 - distance)
		peaks += fraction * fraction * peak.w
	var floor_variation := _noise.get_noise_2d(p.x * 0.34, p.y * 0.34) * 31.0 + _noise.get_noise_2d(p.x, p.y) * 8.0
	var wear := 1.0 - minf(0.72, cos(p.x / 360.0 + p.y / 530.0) * 0.64 + 0.20)
	return peaks * wear + floor_variation + 11.0

func height_at(p: Vector2) -> float:
	var h := _base_height(p)
	var depth := _water_depth(p)
	if depth > 0.0:
		h = lerpf(h, WATER_LEVEL - depth * 0.32, smoothstep(0.0, 7.0, depth))
	for poi: Array in POIS:
		var q: Vector2 = poi[1]
		var radius := 39.0 if poi[2] == "village" else 25.0
		var distance := p.distance_to(q)
		if distance < radius + 35.0:
			h = lerpf(_base_height(q), h, smoothstep(radius, radius + 35.0, distance))
	if p.y < 110.0:
		var near_entry := 1.0 - smoothstep(20.0, 135.0, absf(p.x))
		h = lerpf(h, ENTRY_HEIGHT, (1.0 - smoothstep(20.0, 105.0, p.y)) * near_entry)
	return h

func _ground_color(p: Vector2, h: float) -> Color:
	var mottled := _noise.get_noise_2d(p.x * 2.7, p.y * 2.7) * 0.5 + 0.5
	if h < WATER_LEVEL + 2.4 and _water_depth(p) > 0.0:
		return Color("#656952").lerp(Color("#9a9268"), mottled)
	if h > 158.0:
		return Color("#7b827e").lerp(Color("#c6d1ca"), smoothstep(158, 260, h) * mottled)
	if h > 93.0:
		return Color("#4a514b").lerp(Color("#7f8370"), mottled)
	if _trail_distance(p) < 11.6:
		return Color("#7e684d").lerp(Color("#ad926e"), mottled)
	return Color("#344735").lerp(Color("#69734a"), mottled)

func update_view(player_position: Vector3, ai_enabled: bool) -> void:
	var mapped := _map(player_position)
	if mapped.y < -15.0:
		for enemy: CharacterBody3D in enemies:
			if is_instance_valid(enemy):
				enemy.active = false
		return
	var center := _cell(mapped)
	if center != _focus:
		_focus = center
		_stream_queue.clear()
		for key: Vector2i in chunks.keys():
			var diff: Vector2i = (key - center).abs()
			if maxi(diff.x, diff.y) > VIEW_RADIUS + 1:
				_forget_chunk(key)
		# Build the walkable collision square immediately. One or two outer render chunks are
		# generated per tick to keep browser frame times predictable at a chunk edge.
		for y in range(-PHYSICS_RADIUS, PHYSICS_RADIUS + 1):
			for x in range(-PHYSICS_RADIUS, PHYSICS_RADIUS + 1):
				var key := center + Vector2i(x, y)
				if _valid_cell(key):
					_ensure_chunk(key)
					_set_collision(key, true)
		for key: Vector2i in colliders.keys():
			var diff: Vector2i = (key - center).abs()
			if maxi(diff.x, diff.y) > PHYSICS_RADIUS:
				_set_collision(key, false)
		for radius in range(PHYSICS_RADIUS + 1, VIEW_RADIUS + 1):
			for y in range(-radius, radius + 1):
				for x in range(-radius, radius + 1):
					var key := center + Vector2i(x, y)
					if maxi(absi(x), absi(y)) == radius and _valid_cell(key) and not chunks.has(key):
						_stream_queue.append(key)
	if not _stream_queue.is_empty():
		_ensure_chunk(_stream_queue.pop_front())
	_step_coarse(center)
	for enemy: CharacterBody3D in enemies:
		if is_instance_valid(enemy):
			var dif := enemy.global_position - player_position
			enemy.active = ai_enabled and dif.length_squared() < 62.0 * 62.0

func _coarse_key(cell: Vector2i) -> Vector2i:
	return Vector2i(floori(cell.x/4.0),floori(cell.y/4.0))

func _step_coarse(center: Vector2i) -> void:
	var group := _coarse_key(center)
	if group != _coarse_focus:
		_coarse_focus = group
		for key: Vector2i in _coarse.keys():
			var d: Vector2i = (key-group).abs()
			if maxi(d.x,d.y)>COARSE_RADIUS:
				var old: MeshInstance3D = _coarse[key]
				old.queue_free()
				_coarse.erase(key)
		_coarse_queue.clear()
		for radius in range(COARSE_RADIUS+1):
			for y in range(-radius,radius+1):
				for x in range(-radius,radius+1):
					var key := group + Vector2i(x,y)
					if maxi(absi(x),absi(y)) == radius and key.x >= 0 and key.x < COARSE_CELLS and key.y >= 0 and key.y < COARSE_CELLS and not _coarse.has(key):
						_coarse_queue.append(key)
	# One distant tile per update, prioritizing an existing tile whose fine
	# detail just streamed in. The queues never create duplicate scene nodes.
	for key: Vector2i in _dirty_coarse.keys():
		_dirty_coarse.erase(key)
		if _coarse.has(key):
			_build_coarse(key)
			return
	if not _coarse_queue.is_empty():
		_build_coarse(_coarse_queue.pop_front())

func _build_coarse(key: Vector2i) -> void:
	var node: MeshInstance3D
	if _coarse.has(key):
		node = _coarse[key]
	else:
		node = MeshInstance3D.new()
		node.name = "FrontierHorizon_%d_%d" % [key.x,key.y]
		node.material_override = _terrain_mat
		node.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		add_child(node)
		_coarse[key] = node
	var start := _origin(key*COARSE_GROUP_SIZE)
	node.position = _world(start)
	var surface := SurfaceTool.new()
	surface.begin(Mesh.PRIMITIVE_TRIANGLES)
	var vertex_count := 0
	var skirt_faces := PackedVector3Array()
	for ky in COARSE_GROUP_SIZE:
		for kx in COARSE_GROUP_SIZE:
			var cell := key*COARSE_GROUP_SIZE + Vector2i(kx,ky)
			if not _valid_cell(cell) or chunks.has(cell):
				continue
			var origin := _origin(cell)
			var local := origin-start
			var step := Vector2(minf(CELL,HALF-origin.x),minf(CELL,SIDE_METERS-origin.y))/COARSE_RESOLUTION
			for y in COARSE_RESOLUTION + 1:
				for x in COARSE_RESOLUTION + 1:
					var delta := Vector2(x,y)*step
					var q := origin + delta
					var h := maxf(height_at(q),WATER_LEVEL)
					var tint := Color("#567055").lerp(Color("#829398"),smoothstep(60.0,235.0,h))
					if h == WATER_LEVEL:
						tint = Color("#5290a0")
					surface.set_color(tint)
					surface.add_vertex(Vector3(local.x+delta.x,h-0.20,-local.y-delta.y))
			for y in COARSE_RESOLUTION:
				for x in COARSE_RESOLUTION:
					var a := vertex_count+y * (COARSE_RESOLUTION + 1)+x
					var stride := COARSE_RESOLUTION + 1
					for index: int in [0,stride,1,stride,stride+1,1]:
						surface.add_index(a+index)
			# The skirt smooths a narrow resolution gap next to an authored
			# hillside or a newly streamed high-resolution chunk.
			for edge in 4:
				var neighbor: Vector2i = [Vector2i(-1,0),Vector2i(1,0),Vector2i(0,-1),Vector2i(0,1)][edge]
				var outside := cell + neighbor
				if not chunks.has(outside):
					continue
				for k in COARSE_RESOLUTION:
					var a := Vector2(k, 0 if edge==2 else COARSE_RESOLUTION) if edge>=2 else Vector2(0 if edge==0 else COARSE_RESOLUTION,k)
					var b := a + (Vector2.RIGHT if edge>=2 else Vector2.DOWN)
					var pair := PackedVector3Array()
					for p: Vector2 in [a,b]:
						var t := local + p*step
						var h := maxf(height_at(start+t),WATER_LEVEL)-0.20
						pair.append(Vector3(t.x,h,-t.y))
					if absf(pair[0].y-pair[1].y)>0.3:
						skirt_faces.append_array(PackedVector3Array([pair[0],pair[1],pair[0]-Vector3.UP*9,pair[1],pair[1]-Vector3.UP*9,pair[0]-Vector3.UP*9]))
			vertex_count += (COARSE_RESOLUTION + 1)*(COARSE_RESOLUTION + 1)
	for corner: Vector3 in skirt_faces:
		surface.set_color(Color("#596954"))
		surface.add_vertex(corner)
		surface.add_index(vertex_count)
		vertex_count += 1
	if vertex_count > 0:
		surface.generate_normals()
		node.mesh = surface.commit()
	else:
		node.mesh = null

func _ensure_chunk(key: Vector2i) -> void:
	if chunks.has(key):
		return
	_dirty_coarse[_coarse_key(key)] = true
	var holder := Node3D.new()
	holder.name = "Frontier_%d_%d" % [key.x, key.y]
	add_child(holder)
	var p := _origin(key)
	holder.position = _world(p)
	chunks[key] = holder
	var surface := SurfaceTool.new()
	surface.begin(Mesh.PRIMITIVE_TRIANGLES)
	var r := SUBDIVISIONS + 1
	var step_x := minf(CELL, HALF - p.x) / SUBDIVISIONS
	var step_y := minf(CELL, SIDE_METERS - p.y) / SUBDIVISIONS
	var contains_water := false
	for y in r:
		for x in r:
			var delta := Vector2(x * step_x, y * step_y)
			var q := p + delta
			var h := height_at(q)
			if h < WATER_LEVEL and _water_depth(q) > 0.0:
				contains_water = true
			surface.set_color(_ground_color(q, h))
			surface.add_vertex(Vector3(delta.x, h, -delta.y))
	for y in SUBDIVISIONS:
		for x in SUBDIVISIONS:
			var a := y*r+x
			var b := a+1
			var c := a+r
			var d := c+1
			surface.add_index(a)
			surface.add_index(c)
			surface.add_index(b)
			surface.add_index(c)
			surface.add_index(d)
			surface.add_index(b)
	surface.generate_normals()
	var visual := MeshInstance3D.new()
	visual.name = "Terrain"
	visual.mesh = surface.commit()
	visual.material_override = _terrain_mat
	visual.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	holder.add_child(visual)
	if contains_water:
		var water := MeshInstance3D.new()
		water.name = "WaterSurface"
		var plane := PlaneMesh.new()
		plane.size = Vector2(step_x, step_y) * SUBDIVISIONS
		water.mesh = plane
		water.position = Vector3(plane.size.x * 0.5, WATER_LEVEL, -plane.size.y * 0.5)
		water.material_override = _water_mat
		water.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		holder.add_child(water)
	_foliage(holder, key, p)
	for i in POIS.size():
		var marker: Vector2 = POIS[i][1]
		if _cell(marker) == key:
			_landmark(holder, p, i)

func _set_collision(key: Vector2i, enabled: bool) -> void:
	if not enabled:
		if colliders.has(key):
			var body: StaticBody3D = colliders[key]
			body.collision_layer = 0
			body.queue_free()
			colliders.erase(key)
		return
	if colliders.has(key):
		return
	var holder: Node3D = chunks[key]
	var visual: MeshInstance3D = holder.get_node("Terrain")
	var body := StaticBody3D.new()
	body.name = "TerrainCollision"
	body.collision_layer = 1
	body.collision_mask = 0
	var shape := CollisionShape3D.new()
	shape.shape = visual.mesh.create_trimesh_shape()
	body.add_child(shape)
	var tree_trunks: Array = holder.get_meta(&"tree_trunks", [])
	var rocks: Array = holder.get_meta(&"rock_outcrops", [])
	for t: Transform3D in tree_trunks:
		var trunk := CylinderShape3D.new()
		trunk.height = 3.4 * t.basis.y.length()
		trunk.radius = 0.22 * t.basis.x.length()
		_add_prop_collider(body, trunk, t.origin)
	for t: Transform3D in rocks:
		if t.basis.x.length() < 1.7:
			continue
		var boulder := SphereShape3D.new()
		boulder.radius = t.basis.x.length() * 0.32
		_add_prop_collider(body, boulder, t.origin)
	holder.add_child(body)
	colliders[key] = body
	if not _encounter_keys.has(key):
		_populate_encounters(key)

func _add_prop_collider(body: StaticBody3D, bounds: Shape3D, at: Vector3) -> void:
	var collision := CollisionShape3D.new()
	collision.shape = bounds
	collision.position = at
	body.add_child(collision)

func _forget_chunk(key: Vector2i) -> void:
	_dirty_coarse[_coarse_key(key)] = true
	var holder: Node3D = chunks[key]
	if _encounter_keys.has(key):
		for enemy: CharacterBody3D in _encounter_keys[key]:
			enemies.erase(enemy)
		_encounter_keys.erase(key)
	colliders.erase(key)
	chunks.erase(key)
	holder.queue_free()

func _batch(holder: Node3D, label: String, mesh: Mesh, instances: Array[Transform3D]) -> void:
	if instances.is_empty():
		return
	var multi := MultiMesh.new()
	multi.transform_format = MultiMesh.TRANSFORM_3D
	multi.mesh = mesh
	multi.instance_count = instances.size()
	for i in instances.size():
		multi.set_instance_transform(i, instances[i])
	var vis := MultiMeshInstance3D.new()
	vis.name = label
	vis.multimesh = multi
	vis.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	holder.add_child(vis)

func _foliage(holder: Node3D, key: Vector2i, p: Vector2) -> void:
	_rng.seed = 9373 + key.x * 741191 + key.y * 18017
	var variants := [[],[],[],[]]
	var trunks: Array[Transform3D] = []
	var boulders: Array[Transform3D] = []
	var extent := Vector2(minf(CELL, HALF-p.x), minf(CELL, SIDE_METERS-p.y))
	for i in 126:
		var t := Vector2(_rng.randf(), _rng.randf()) * extent
		var q := p + t
		var h := height_at(q)
		if q.y < 20.0 and absf(q.x) < 27.0:
			continue
		if h < WATER_LEVEL + 1.6 or _trail_distance(q) < 13.0:
			continue
		var place := true
		for poi: Array in POIS:
			var marker: Vector2 = poi[1]
			if marker.distance_to(q) < 39.0:
				place = false
				break
		if not place:
			continue
		var density := _noise.get_noise_2d(q.x * 0.47 + 36.0, q.y * 0.47 - 64.0)
		var yaw := _rng.randf_range(-PI, PI)
		var dir := Basis(Vector3.UP, yaw)
		if h < 172.0 and density > -0.13 and _rng.randf() < 0.33 + density * 1.3:
			var size := _rng.randf_range(0.79, 1.78)
			var index := _rng.randi_range(0, 3)
			var base := Vector3(t.x, h, -t.y)
			trunks.append(Transform3D(dir.scaled(Vector3.ONE * size), base + Vector3.UP * 1.44 * size))
			var bucket: Array = variants[index]
			for layer in 3:
				var tier := Vector3(1.0 - layer * 0.22, 0.77 - layer * 0.1, 1.0 - layer * 0.22)
				bucket.append(Transform3D(dir.scaled(tier * size), base + Vector3.UP * (2.35 + layer * 1.31) * size))
		elif i % 7 == 0:
			var size := _rng.randf_range(0.65, 3.1)
			boulders.append(Transform3D(dir.scaled(Vector3(1.0, 0.65, 0.74) * size), Vector3(t.x, h + size * 0.1, -t.y)))
	holder.set_meta(&"tree_trunks", trunks)
	holder.set_meta(&"rock_outcrops", boulders)
	_batch(holder, "Trunks", _spruce_trunk_mesh, trunks)
	for j in 4:
		var typed: Array[Transform3D] = []
		typed.assign(variants[j])
		_batch(holder, "Canopy%d"%j, _tree_mesh[j], typed)
	_batch(holder, "RockOutcrops", _rock_mesh, boulders)

func _block(holder: Node3D, size: Vector3, at: Vector3, material: Material, solid: bool = true, yaw: float = 0.0) -> void:
	var model := MeshInstance3D.new()
	var m := BoxMesh.new()
	m.size = size
	model.mesh = m
	model.material_override = material
	model.position = at
	model.rotation.y = yaw
	model.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	if not solid:
		holder.add_child(model)
		return
	var body := StaticBody3D.new()
	body.position = at
	body.rotation.y = yaw
	body.collision_layer = 1
	body.collision_mask = 0
	model.position = Vector3.ZERO
	model.rotation = Vector3.ZERO
	body.add_child(model)
	_add_box(body, size)
	holder.add_child(body)

func _add_box(body: StaticBody3D, size: Vector3) -> void:
	var s := CollisionShape3D.new()
	var bounds := BoxShape3D.new()
	bounds.size = size
	s.shape = bounds
	body.add_child(s)

func _build_boundaries() -> void:
	# The north wall has an opening into the exact pre-existing tutorial exit route.
	for data: Array in [
		[Vector3(-HALF, 210, NORTH-HALF),Vector3(1, 960, SIDE_METERS+2)],
		[Vector3(HALF, 210, NORTH-HALF),Vector3(1, 960, SIDE_METERS+2)],
		[Vector3(0, 210, NORTH-SIDE_METERS),Vector3(SIDE_METERS, 960, 1)],
		[Vector3(-HALF*0.5-11.2, 210, NORTH),Vector3(HALF-22.4, 960, 0.4)],
		[Vector3(HALF*0.5+11.2, 210, NORTH),Vector3(HALF-22.4, 960, 0.4)],
	]:
		var body := StaticBody3D.new()
		body.collision_layer = 1
		body.collision_mask = 0
		body.position = data[0]
		_add_box(body, data[1])
		add_child(body)

func _landmark(holder: Node3D, cell_origin: Vector2, index: int) -> void:
	var poi: Array = POIS[index]
	var pos: Vector2 = poi[1]
	var off := pos - cell_origin
	var center := Vector3(off.x, height_at(pos), -off.y)
	var is_village: bool = poi[2] == "village"
	var place := Node3D.new()
	place.name = String(poi[0]).replace(" ", "_").replace("'", "")
	place.position = center
	holder.add_child(place)
	var row: Array = [Vector2(-11, -9),Vector2(11,-10),Vector2(-14,11),Vector2(13,13),Vector2(1,22),Vector2(-19,0)] if is_village else [Vector2(-10,1),Vector2(11,7),Vector2(2,14)]
	for i in row.size():
		var b: Vector2 = row[i]
		var y := height_at(pos+Vector2(b.x,-b.y))-center.y
		var tall := not is_village and i == 0
		_hut(place, Vector3(b.x,y,b.y), 6.7+float((index+i)%3), 5.6+float(i%3), tall, i)
	if is_village:
		_block(place, Vector3(18,0.065,11), Vector3(0,0.10,0), _trail_mat, false)
		for dx in [-4.5,4.5]:
			_block(place, Vector3(0.30,3.8,0.3), Vector3(dx,1.9,-6.0), _wood)
			_block(place, Vector3(0.60,0.39,0.62), Vector3(dx,3.69,-6.0), _lamp,false)
		_block(place, Vector3(3.4,0.83,3.4), Vector3(0,0.42,2.8), _stone)
		_block(place, Vector3(2.2,0.13,2.2), Vector3(0,0.86,2.8), _water_mat, false)
	else:
		for side in [-1,1]:
			_block(place, Vector3(1.2,1.63,9.0), Vector3(side*7.7,0.82,-9), _stone)
			_block(place, Vector3(4.0,1.3,1.25), Vector3(side*9.2,0.65,-13.5), _stone)
		_block(place, Vector3(0.36,8.4,0.36),Vector3(12.2,4.2,9.8),_trim)
		_block(place, Vector3(3.5,0.95,0.07),Vector3(13.85,7.6,9.8),_lamp,false)
	_sign(place, Vector3(0,2.75,-9.6),poi[0],Color("#ffe2a7"))
	var destinations := []
	for edge: Array in LINKS:
		if edge[0] == index:
			destinations.append(edge[1])
		elif edge[1] == index:
			destinations.append(edge[0])
	for next: int in destinations:
		var waypoint: Vector2 = POIS[next][1]
		var direction := (waypoint-pos).normalized()
		var offset := direction*15.0
		var board := Node3D.new()
		board.rotation.y = -atan2(direction.x,direction.y)
		board.position = Vector3(offset.x,0,-offset.y)
		place.add_child(board)
		_block(board, Vector3(0.24,2.75,0.24),Vector3(0,1.375,0),_wood)
		_sign(board,Vector3(0,2.25,0.12),"%s / %.1f MI" % [POIS[next][0],pos.distance_to(waypoint)/1609.344],Color("#dbe8bd"))

func _sign(holder: Node3D, at: Vector3, title: String, ink: Color) -> void:
	var text := Label3D.new()
	text.text = title
	text.pixel_size = 0.016
	text.font_size = 32
	text.modulate = ink
	text.outline_size = 7
	text.billboard = BaseMaterial3D.BILLBOARD_ENABLED
	text.position = at
	holder.add_child(text)

func _hut(holder: Node3D, at: Vector3, width: float, depth: float, tall: bool, index: int) -> void:
	var wall := 5.8 if tall else 2.85
	var body := _stone if index % 2 == 0 else _wood
	_block(holder,Vector3(width,0.28,depth),at+Vector3(0,0.14,0),_stone)
	for side in [-1,1]:
		_block(holder,Vector3(0.35,wall,depth),at+Vector3(side*width*0.49,wall*0.5,0),body)
		_block(holder,Vector3(0.20,wall,0.26),at+Vector3(side*width*0.48,wall*0.5,depth*0.5),_trim,false)
	_block(holder,Vector3(width,wall,0.34),at+Vector3(0,wall*0.5,-depth*0.49),body)
	var opening := 1.7
	for side in [-1,1]:
		var wing := (width-opening)*0.5
		_block(holder,Vector3(wing,wall,0.34),at+Vector3(side*(opening+wing)*0.5,wall*0.5,depth*0.49),body)
		_block(holder,Vector3(0.68,0.52,0.043),at+Vector3(side*width*0.30,1.61,depth*0.49+0.19),_lamp,false)
		_block(holder,Vector3(0.80,0.092,0.26),at+Vector3(side*width*0.30,1.32,depth*0.49+0.22),_trim,false)
	_block(holder,Vector3(opening,wall-2.27,0.35),at+Vector3(0,(wall+2.27)*0.5,depth*0.49),body)
	_block(holder,Vector3(width+0.6,0.22,depth+0.54),at+Vector3(0,wall,0),_roof)
	var ridge := SurfaceTool.new()
	ridge.begin(Mesh.PRIMITIVE_TRIANGLES)
	var w := width*0.53
	var d := depth*0.54
	var peak := (0.8 if tall else 1.15)
	var corners := [
		Vector3(-w,0,d), Vector3(w,0,d), Vector3(0,peak,d),
		Vector3(-w,0,-d), Vector3(w,0,-d), Vector3(0,peak,-d),
	]
	for value in [0,2,1,3,4,5,0,3,5,0,5,2,2,5,4,2,4,1]:
		ridge.add_vertex(corners[value])
	ridge.generate_normals()
	var roof := MeshInstance3D.new()
	roof.mesh = ridge.commit()
	roof.material_override = _roof
	roof.position = at + Vector3.UP*(wall+0.12)
	holder.add_child(roof)

func _populate_encounters(key: Vector2i) -> void:
	var cell_origin := _origin(key)
	var holder: Node3D = chunks[key]
	var local_enemies: Array[CharacterBody3D] = []
	_encounter_keys[key] = local_enemies
	for i in POIS.size():
		var landmark: Vector2 = POIS[i][1]
		if _cell(landmark) != key:
			continue
		for j in (4 if POIS[i][2] == "outpost" else 2):
			var offsets := [Vector2(0,-15),Vector2(-22,17),Vector2(21,18),Vector2(0,28)]
			_spawn_guard(holder, i, j, landmark + offsets[j], cell_origin, local_enemies)
	# Small roving groups beyond the villages. Spawn deterministically but avoid
	# the entrance, deep water, settlement pads and steep high peaks.
	if local_enemies.is_empty() and key.y > 1 and posmod(key.x*29+key.y*47,13) == 2:
		for j in 2:
			var pos := cell_origin + Vector2(38+j*18,46+j*14)
			_spawn_guard(holder,10000+key.x*CELLS+key.y,j,pos,cell_origin,local_enemies)

func _spawn_guard(holder: Node3D, id: int, index: int, pos: Vector2, cell_origin: Vector2, bucket: Array[CharacterBody3D]) -> void:
	var h := height_at(pos)
	if h < WATER_LEVEL + 0.8 or h > 258.0:
		return
	var guard_id := "%d:%d" % [id,index]
	var e = Guard.new()
	e.name = "WildRemnant_%d_%d" % [id,index]
	e.exterior_creature = true
	e.remnant_archetype = (id + index) % 3
	e.max_health = (120.0 + 18.0 * (index % 3))
	e.attack_damage = 8.0 + index
	e.spawn_delay = 0.75 + index*0.21
	e.attack_repeat_delay = 2.36 + index*0.14
	e.notice_radius = 26.0
	e.arena_min_z = NORTH-pos.y-16.0
	e.arena_max_z = NORTH-pos.y+16.0
	e.position = _world(pos-cell_origin, h+0.11) - Vector3(0,0,NORTH)
	holder.add_child(e)
	e.active = false
	e.defeated.connect(func(): _defeated[guard_id] = true; enemy_down.emit())
	e.set_meta(&"encounter_id", guard_id)
	if _defeated.has(guard_id):
		# An unloaded encounter keeps the same defeated state on return.
		e.health = 0.0
		e.enabled = false
		e.collision_layer = 0
		e.hide()
	enemies.append(e)
	bucket.append(e)

func reset_encounters() -> void:
	_defeated.clear()
	for enemy: CharacterBody3D in enemies:
		if is_instance_valid(enemy):
			enemy.call("reset_enemy")
