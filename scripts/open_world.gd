extends Node3D
## Streamed exterior world. One Godot unit is one metre; the bounds enclose 40 mi².
signal enemy_down

const Guard = preload("res://scripts/enemy.gd")
const SIDE_METERS := 1609.344 * sqrt(40.0)
const HALF := SIDE_METERS * 0.5
const NORTH := -191.5
const ENTRY_HEIGHT := -0.04
const CELL := 128.0
const CELLS := 80
const SUBDIVISIONS := 16
const VIEW_RADIUS := 3
const WALK_RADIUS := 1
const SHOT_RADIUS := 2
const COARSE_GROUP_SIZE := 8
const COARSE_RADIUS := 2
const COARSE_RESOLUTION := 2
const COARSE_CELLS := 10
const WATER_LEVEL := -3.2
const POIS := [
	["HOLLOW OUTPOST", Vector2(0, 78), "outpost"],
	["VESPER HIVE", Vector2(242, 352), "village"],
	["PRISM WATCH", Vector2(-196, 585), "outpost"],
	["BRINE VAULT", Vector2(423, 1080), "village"],
	["CROWN SPINES", Vector2(-570, 990), "anomaly"],
	["UMBER HARVEST", Vector2(900, 1615), "village"],
	["THE SILICA GATE", Vector2(-1110, 1490), "outpost"],
	["VERMILLION CHAPEL", Vector2(-1950, 2700), "village"],
	["LACUNA RELAY", Vector2(1640, 2570), "outpost"],
	["FUNGAL SPIRE", Vector2(-910, 3400), "anomaly"],
	["DROWNED ARRAY", Vector2(1860, 4150), "outpost"],
	["CINDER NEST", Vector2(240, 4830), "village"],
	["BREATHING STONES", Vector2(-1110, 5480), "anomaly"],
	["VESSEL'S REST", Vector2(-2500, 4950), "village"],
	["THE RED PERCH", Vector2(1540, 5650), "outpost"],
	["LATTICE TEMPLE", Vector2(-3990, 1170), "anomaly"],
	["GHOSTLIGHT STOOP", Vector2(3720, 1870), "outpost"],
	["HELIX SPOOR", Vector2(4210, 3930), "anomaly"],
	["TINCTURE HIVE", Vector2(-4060, 5900), "village"],
	["MOLTEN OBSERVATORY", Vector2(3700, 6350), "outpost"],
	["THE ANTLER GARDEN", Vector2(-2900, 7290), "anomaly"],
	["GLASS EYE", Vector2(840, 7620), "anomaly"],
	["ASH-MOON TERMINAL", Vector2(-1180, 8390), "outpost"],
	["FARLIGHT COLONY", Vector2(2250, 8840), "village"],
	["SUNDROP FAULT", Vector2(-4030, 9270), "anomaly"],
	["BLACK HALO", Vector2(3960, 9300), "anomaly"],
	["RIVEN SCAR", Vector2(-2790, 1290), "anomaly"],
	["SHIVERING GATE", Vector2(2500, 2040), "anomaly"],
	["BELOW-NINE STAIRS", Vector2(-3250, 3500), "outpost"],
	["THE CHROMATIC WELL", Vector2(2870, 5050), "anomaly"],
	["AXIOM RIDGE", Vector2(3210, 7540), "anomaly"],
	["BURNT VEIL", Vector2(-1320, 6700), "outpost"],
	["KEEL SINK", Vector2(-400, 1840), "anomaly"],
	["PULSE SHRINE", Vector2(430, 3090), "anomaly"],
	["TWIN VESICLES", Vector2(85, 6300), "village"],
	["CROWN OF SILT", Vector2(-2740, 8700), "anomaly"],
]
const LINKS := [
	[0,1],[0,2],[1,2],[1,3],[2,4],[3,5],[4,6],[6,7],[5,8],[7,9],[8,10],[9,11],[10,11],[11,12],
	[12,13],[11,14],[6,5],[6,26],[26,15],[7,28],[28,18],[8,27],[27,16],[16,17],[10,29],[29,17],[29,19],
	[19,30],[30,25],[25,23],[14,34],[14,19],[13,18],[18,20],[20,24],[20,35],[35,24],[35,22],
	[12,31],[31,20],[31,34],[34,21],[21,22],[21,23],[32,6],[32,5],[33,8],[33,9]
]
const BASINS := [
	Vector4(120, 747, 229, 318), Vector4(-740, 1910, 420, 300),
	Vector4(930, 3350, 428, 730), Vector4(-450, 5780, 320, 243),
	Vector4(-3050, 3970, 530, 740), Vector4(2930, 7000, 410, 530),
	Vector4(-1610, 9180, 370, 525), Vector4(3370, 3720, 402, 425),
]
const PEAKS := [
	Vector4(-760, 720, 600, 305), Vector4(870, 780, 605, 284),
	Vector4(-1760, 1550, 750, 480), Vector4(1840, 1400, 665, 415),
	Vector4(-2330, 3280, 650, 510), Vector4(2440, 3020, 645, 570),
	Vector4(-1440, 4400, 620, 380), Vector4(2510, 4770, 700, 495),
	Vector4(320, 5300, 650, 385), Vector4(-2220, 5800, 750, 455),
	Vector4(-3970, 1970, 940, 610), Vector4(4090, 5640, 800, 530),
	Vector4(-3620, 7500, 990, 775), Vector4(3160, 8180, 890, 735),
	Vector4(-2250, 9740, 1160, 670), Vector4(4340, 9770, 760, 680),
	Vector4(-130, 8790, 800, 520), Vector4(760, 6930, 940, 545),
	Vector4(-4560, 4850, 1150, 658), Vector4(4580, 2550, 790, 470),
]
const REGION_NAMES := ["HOLLOW PASS","PRISM BASIN","THE CHITIN REEF","AUBERGINE SHELF","THE BLISTERED SEA","BLACK HALO"]
const BIOME_BASE := [
	Color("#503747"), Color("#43294d"), Color("#263e59"), Color("#542c53"), Color("#6e4339"), Color("#3e3147"),
]
const BIOME_HIGH := [
	Color("#b18469"), Color("#9673a5"), Color("#628ba9"), Color("#b179b0"), Color("#bc775c"), Color("#9e87b3"),
]
const BIOME_GLOW := [
	Color("#ffb876"), Color("#c486ff"), Color("#7deafb"), Color("#ff8bd4"), Color("#ffc768"), Color("#c8a8ff"),
]
# Rocky profiles authored in [x, south, width, height]. Preserve the y=-0.04 entrance
# floor while making the first exploration direction visibly unlike an Earth biome.
const ENTRY_LANDMARKS := [
	Vector4(-18, 29, 3.9, 11),Vector4(13, 43, 2.9, 8),Vector4(-22, 88, 6.3, 14),
	Vector4(22, 109, 3.8, 12),Vector4(31, 56, 4.1, 10),Vector4(-38, 128, 4.7, 15),
]
var enemies: Array[CharacterBody3D] = []
var chunks: Dictionary = {}
var colliders: Dictionary = {}
var _flora_collision: Dictionary = {}
var _stream_queue: Array[Vector2i] = []
var _coarse: Dictionary = {}
var _coarse_queue: Array[Vector2i] = []
var _dirty_coarse: Dictionary = {}
var _coarse_focus := Vector2i(-999,-999)
var _encounter_keys: Dictionary = {}
var _defeated: Dictionary = {}
var _focus := Vector2i(-999, -999)
var _noise := FastNoiseLite.new()
var _peak_bins: Dictionary = {}
var _basin_bins: Dictionary = {}
var _trail_bins: Dictionary = {}
var _site_bins: Dictionary = {}
var _site_cells: Dictionary = {}
var _site_heights: PackedFloat32Array
var _sign_links: Dictionary = {}
var _empty: Array = []
var _terrain_mat: StandardMaterial3D
var _water_mat: ShaderMaterial
var _wood: StandardMaterial3D
var _stone: StandardMaterial3D
var _roof: StandardMaterial3D
var _trim: StandardMaterial3D
var _lamp: StandardMaterial3D
var _trail_mat: StandardMaterial3D
var _growth_mesh: Array[Mesh] = []
var _growth_mat: StandardMaterial3D
var _growth_glow: StandardMaterial3D
var _glow_pin_mesh: Mesh
var _rng := RandomNumberGenerator.new()
var _structure_groups: Dictionary = {}
var _structure_bits: Array = []
var _building: Node3D
var _roof_units: Array[Mesh] = []

func _ready() -> void:
	_noise.seed = 427129
	_noise.frequency = 0.0068
	_noise.fractal_octaves = 3
	_index_landscape()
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
	ALBEDO = mix(vec3(0.22,0.075,0.26),vec3(0.60,0.27,0.57),ripples*0.72);
	EMISSION = vec3(0.095,0.014,0.086) * ripples;
	ROUGHNESS = 0.29 + ripples*0.17;
	SPECULAR = 0.46;
	NORMAL = normalize(NORMAL + vec3(a * 0.029, b * 0.024, 0.0));
}
"""
	_water_mat.shader = water_shader
	_wood = _mat(Color("#6f5265"),0.95)
	_stone = _mat(Color("#55425b"),0.95)
	_roof = _mat(Color("#382c50"),0.84)
	_trim = _mat(Color("#a99590"),0.89)
	_lamp = _mat(Color("#ffd6a6"),0.7)
	_lamp.emission_enabled = true
	_lamp.emission = Color("#ffab74")
	_lamp.emission_energy_multiplier = 0.76
	_trail_mat = _mat(Color("#7f5876"),1.0)
	_create_growth_meshes()
	_create_roof_meshes()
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

func _index_item(bins: Dictionary, lower: Vector2, upper: Vector2, value: Variant) -> void:
	var lo := _cell(lower)
	var hi := _cell(upper)
	for y in range(lo.y, hi.y+1):
		for x in range(lo.x, hi.x+1):
			var key := Vector2i(x,y)
			if not bins.has(key):
				bins[key] = []
			bins[key].append(value)

func _index_landscape() -> void:
	for peak: Vector4 in PEAKS:
		var at := Vector2(peak.x, peak.y)
		_index_item(_peak_bins, at-Vector2.ONE*peak.z, at+Vector2.ONE*peak.z, peak)
	for basin: Vector4 in BASINS:
		var at := Vector2(basin.x, basin.y)
		var ext := Vector2(basin.z, basin.w) * 1.14
		_index_item(_basin_bins, at-ext, at+ext, basin)
	for i in POIS.size():
		var at: Vector2 = POIS[i][1]
		var key := _cell(at)
		if not _site_cells.has(key):
			_site_cells[key] = []
		_site_cells[key].append(i)
		_site_heights.append(_base_height(at,key))
		_index_item(_site_bins, at-Vector2.ONE*78.0, at+Vector2.ONE*78.0, i)
		_sign_links[i] = []
	_index_trail(Vector2.ZERO,Vector2(0,78))
	for edge: Array in LINKS:
		var a: Vector2 = POIS[edge[0]][1]
		var b: Vector2 = POIS[edge[1]][1]
		var bend := a.lerp(b,0.5)+(b-a).orthogonal().normalized()*minf(43.0,(b-a).length()*0.07)
		_index_trail(a,bend)
		_index_trail(bend,b)
		_sign_links[edge[0]].append(edge[1])
		_sign_links[edge[1]].append(edge[0])

func _index_trail(a: Vector2,b: Vector2) -> void:
	# Walk the segment through the bins rather than indexing its entire
	# rectangular hull; long diagonal routes remain a constant local query.
	var samples := maxi(1,ceili(a.distance_to(b)/40.0))
	var visited := {}
	var segment := Vector4(a.x,a.y,b.x,b.y)
	for i in range(samples+1):
		var at := a.lerp(b,float(i)/samples)
		var lo := _cell(at-Vector2.ONE*37.0)
		var hi := _cell(at+Vector2.ONE*37.0)
		for y in range(lo.y,hi.y+1):
			for x in range(lo.x,hi.x+1):
				var key := Vector2i(x,y)
				if visited.has(key):
					continue
				visited[key] = true
				if not _trail_bins.has(key):
					_trail_bins[key] = []
				_trail_bins[key].append(segment)

func _trail_distance(p: Vector2, key: Vector2i) -> float:
	var distance_sq := 4096.0
	for edge: Vector4 in _trail_bins.get(key,_empty):
		var a := Vector2(edge.x,edge.y)
		var delta := Vector2(edge.z,edge.w)-a
		var nearest := a+delta*clampf((p-a).dot(delta)/delta.length_squared(),0.0,1.0)
		distance_sq = minf(distance_sq,p.distance_squared_to(nearest))
	return sqrt(distance_sq)

func _water_depth(p: Vector2, key: Vector2i) -> float:
	var depth := 0.0
	for basin: Vector4 in _basin_bins.get(key,_empty):
		var q := (p-Vector2(basin.x,basin.y))/Vector2(basin.z,basin.w)
		var r := q.length()+_noise.get_noise_2d(p.x*1.24+81.0,p.y*1.24)*0.12
		depth = maxf(depth,(1.0-r)*27.0)
	if p.y > 590.0 and p.y < 3100.0:
		var river_x := 115.0+sin(p.y/194.0)*96.0-maxf(0.0,p.y-1460.0)*0.36
		depth = maxf(depth,9.5-absf(p.x-river_x)*0.50)
	return depth

func _base_height(p: Vector2,key: Vector2i) -> float:
	var peaks := 0.0
	for peak: Vector4 in _peak_bins.get(key,_empty):
		var fraction := maxf(0.0,1.0-p.distance_to(Vector2(peak.x,peak.y))/peak.z)
		peaks += fraction*fraction*peak.w
	var broad := _noise.get_noise_2d(p.x*0.34,p.y*0.34)
	var grit := _noise.get_noise_2d(p.x,p.y)
	var wear := 0.74 + broad*0.32 + absf(grit)*0.19
	var ribbing := sin(p.x*0.027 + p.y*0.010 + broad*4.3) * absf(grit) * 4.8
	return peaks*wear+broad*38.0+grit*8.0+ribbing+11.0

func height_at(p: Vector2) -> float:
	return _height_sample(p,_cell(p))

func _height_sample(p: Vector2,key: Vector2i) -> float:
	var h := _base_height(p,key)
	var depth := _water_depth(p,key)
	if depth>0.0:
		h = lerpf(h,WATER_LEVEL-depth*0.38,smoothstep(0.0,7.0,depth))
	for i: int in _site_bins.get(key,_empty):
		var poi: Array = POIS[i]
		var q: Vector2 = poi[1]
		var radius := 39.0 if poi[2]=="village" else (20.0 if poi[2]=="anomaly" else 25.0)
		var distance := p.distance_to(q)
		if distance < radius+35.0:
			h = lerpf(_site_heights[i],h,smoothstep(radius,radius+35.0,distance))
	if p.y<145.0:
		var near_entry := 1.0-smoothstep(30.0,118.0,absf(p.x))
		var entry_blend := (1.0-smoothstep(108.0,145.0,p.y))*near_entry
		var approach := ENTRY_HEIGHT + 3.4*smoothstep(20.0,102.0,p.y)
		h = lerpf(h,approach,entry_blend)
	return h

func biome_at(p: Vector2) -> int:
	var warped_y := p.y+sin(p.x*0.0022)*240.0
	if warped_y > 8500.0:
		return 5
	if warped_y > 6500.0:
		return 4
	if warped_y > 4240.0:
		return 3
	if warped_y > 2290.0:
		return 2
	if warped_y > 600.0:
		return 1
	return 0

func _ground_color(p: Vector2, h: float, key: Vector2i, near: bool=true) -> Color:
	var mottled := _noise.get_noise_2d(p.x*2.7,p.y*2.7)*0.5+0.5
	var biome := biome_at(p)
	var shade := 0.22+mottled*0.45
	if h > 70.0:
		# Tilted mineral bands lend cliffs a visible cross-section instead
		# of a single texture stretched over every elevation.
		var stratum := sin(h*0.28+p.x*0.011+p.y*0.0027)
		shade += smoothstep(-0.26,0.72,stratum)*0.27
		shade += smoothstep(98.0,320.0,h)*0.16
	if h<WATER_LEVEL+2.4 and _water_depth(p,key)>0.0:
		return BIOME_BASE[biome].lerp(BIOME_GLOW[biome],0.18+0.20*mottled)
	if near and _trail_distance(p,key)<11.6:
		return BIOME_HIGH[biome].lerp(Color("#e1afa5"),mottled*0.30)
	return BIOME_BASE[biome].lerp(BIOME_HIGH[biome],clampf(shade,0.0,1.0))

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
		# Make the walkable ring safe immediately, then stream distant ray
		# blockers and guards as a separate budget. The 2-tile radius covers
		# the 231 m rifle special even right at a chunk border.
		for y in range(-WALK_RADIUS,WALK_RADIUS+1):
			for x in range(-WALK_RADIUS,WALK_RADIUS+1):
				var key := center+Vector2i(x,y)
				if _valid_cell(key):
					_ensure_chunk(key)
					_set_collision(key,true)
					_set_flora_collision(key,true)
		for key: Vector2i in _flora_collision.keys():
			var diff: Vector2i = (key-center).abs()
			if maxi(diff.x,diff.y)>WALK_RADIUS:
				_set_flora_collision(key,false)
		for key: Vector2i in colliders.keys():
			var diff: Vector2i = (key-center).abs()
			if maxi(diff.x,diff.y)>SHOT_RADIUS:
				_set_collision(key,false)
		for radius in range(WALK_RADIUS+1,VIEW_RADIUS+1):
			for y in range(-radius,radius+1):
				for x in range(-radius,radius+1):
					var key := center+Vector2i(x,y)
					if maxi(absi(x),absi(y))==radius and _valid_cell(key) and (not chunks.has(key) or (radius<=SHOT_RADIUS and not colliders.has(key))):
						_stream_queue.append(key)
	if not _stream_queue.is_empty():
		var key: Vector2i = _stream_queue.pop_front()
		_ensure_chunk(key)
		var diff: Vector2i = (key-center).abs()
		if maxi(diff.x,diff.y)<=SHOT_RADIUS:
			_set_collision(key,true)
	_step_coarse(center)
	for enemy: CharacterBody3D in enemies:
		if is_instance_valid(enemy):
			var dif := enemy.global_position - player_position
			enemy.active = ai_enabled and dif.length_squared() < 62.0 * 62.0

func _coarse_key(cell: Vector2i) -> Vector2i:
	return Vector2i(floori(float(cell.x)/COARSE_GROUP_SIZE),floori(float(cell.y)/COARSE_GROUP_SIZE))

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
					var tint := _ground_color(q,h,cell,false)
					if h == WATER_LEVEL:
						tint = Color("#895586")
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
		surface.set_color(Color("#745970"))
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
			var h := _height_sample(q,_cell(q))
			if h < WATER_LEVEL and _water_depth(q,key) > 0.0:
				contains_water = true
			surface.set_color(_ground_color(q,h,key))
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
	for i: int in _site_cells.get(key,_empty):
		_landmark(holder,p,i)

func _set_collision(key: Vector2i, enabled: bool) -> void:
	if not enabled:
		if colliders.has(key):
			var body: StaticBody3D = colliders[key]
			body.collision_layer = 0
			body.queue_free()
			colliders.erase(key)
		return
	if colliders.has(key):
		if not _encounter_keys.has(key):
			_populate_encounters(key)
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

	holder.add_child(body)
	colliders[key] = body
	if not _encounter_keys.has(key):
		_populate_encounters(key)

func _set_flora_collision(key: Vector2i,enabled: bool) -> void:
	if not enabled:
		if _flora_collision.has(key):
			var old: StaticBody3D = _flora_collision[key]
			old.collision_layer = 0
			old.queue_free()
			_flora_collision.erase(key)
		return
	if _flora_collision.has(key):
		return
	var holder: Node3D = chunks[key]
	var data_list: Array = holder.get_meta(&"growth_collision",[])
	if data_list.is_empty():
		return
	var body := StaticBody3D.new()
	body.name = "GrowthCollision"
	body.collision_layer = 1
	body.collision_mask = 0
	for data: Vector4 in data_list:
		var support := CylinderShape3D.new()
		support.radius = data.w
		support.height = maxf(2.1,data.w*4.2)
		_add_prop_collider(body,support,Vector3(data.x,data.y,data.z))
	holder.add_child(body)
	_flora_collision[key] = body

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
	_flora_collision.erase(key)
	chunks.erase(key)
	holder.queue_free()

func _finish_growth(surface: SurfaceTool,mat: Material) -> Mesh:
	surface.generate_normals()
	var mesh := surface.commit()
	mesh.surface_set_material(0,mat)
	return mesh

func _ring_point(center: Vector3, radius: float, index: int, sides: int, yaw: float) -> Vector3:
	var angle := TAU*index/sides+yaw
	return center+Vector3(cos(angle)*radius,0,sin(angle)*radius)

func _growth_rings(surface: SurfaceTool, centers: Array[Vector3], radii: PackedFloat32Array, colors: PackedColorArray, sides: int, twist: float=0.0) -> void:
	for level in range(centers.size()-1):
		for i in sides:
			var a := _ring_point(centers[level],radii[level],i,sides,twist*level)
			var b := _ring_point(centers[level],radii[level],i+1,sides,twist*level)
			var c := _ring_point(centers[level+1],radii[level+1],i,sides,twist*(level+1))
			var d := _ring_point(centers[level+1],radii[level+1],i+1,sides,twist*(level+1))
			for pair: Array in [[a,level],[b,level],[c,level+1],[b,level],[d,level+1],[c,level+1]]:
				surface.set_color(colors[pair[1]])
				surface.add_vertex(pair[0])

func _create_growth_meshes() -> void:
	_growth_mat = _mat(Color.WHITE,0.88)
	_growth_mat.vertex_color_use_as_albedo = true
	_growth_mat.cull_mode = BaseMaterial3D.CULL_DISABLED
	_growth_glow = _mat(Color.WHITE,0.47)
	_growth_glow.vertex_color_use_as_albedo = true
	_growth_glow.emission_enabled = true
	_growth_glow.emission = Color("#d2a4f3")
	_growth_glow.emission_energy_multiplier = 0.34
	_growth_glow.cull_mode = BaseMaterial3D.CULL_DISABLED
	var stem := Color("#63476b")
	var plate := Color("#a684a9")
	var fleshy := Color("#c4a4c1")
	var ridge := Color("#ffe6e9")
	var dark := Color("#413345")

	# Ribbed umbellas split from a bent stem and show a bright scalloped gill.
	var umbrella := SurfaceTool.new()
	umbrella.begin(Mesh.PRIMITIVE_TRIANGLES)
	_growth_rings(umbrella,[Vector3.ZERO,Vector3(0.08,0.34,0),Vector3(0.02,0.76,0)],[0.14,0.13,0.065],[dark,stem,fleshy],6,0.1)
	_growth_rings(umbrella,[Vector3(0.02,0.76,0),Vector3(0.05,0.71,0),Vector3(0.05,0.79,0),Vector3(0.12,0.91,0),Vector3(0.15,1.00,0)],[0.065,0.48,0.42,0.30,0.008],[stem,ridge,plate,fleshy,stem],8,0.075)
	_growth_rings(umbrella,[Vector3(0,0.32,0.01),Vector3(-0.22,0.49,0.06),Vector3(-0.26,0.58,0.07),Vector3(-0.26,0.66,0.09)],[0.066,0.30,0.24,0.009],[dark,ridge,plate,fleshy],6)
	_growth_mesh.append(_finish_growth(umbrella,_growth_mat))

	# Reef antlers formed by tapering, branching mineralized chimneys.
	var coral := SurfaceTool.new()
	coral.begin(Mesh.PRIMITIVE_TRIANGLES)
	_growth_rings(coral,[Vector3.ZERO,Vector3(0,0.22,0),Vector3(0.04,0.58,0),Vector3(0.16,0.95,0)],[0.24,0.19,0.14,0.015],[dark,plate,stem,ridge],6,0.12)
	for j in 4:
		var angle := TAU*j/4.0
		var dir := Vector3(cos(angle),0,sin(angle))
		_growth_rings(coral,[Vector3(0,0.12,0),dir*0.18+Vector3.UP*0.30,dir*0.36+Vector3.UP*(0.55+0.03*j),dir*0.42+Vector3.UP*(0.69+0.03*j)],[0.14,0.10,0.08,0.009],[dark,plate,fleshy,ridge],5,0.13)
	_growth_mesh.append(_finish_growth(coral,_growth_mat))

	# Fractured crystal growth: three glassy angled faces and a shard cap.
	var crystals := SurfaceTool.new()
	crystals.begin(Mesh.PRIMITIVE_TRIANGLES)
	for j in 3:
		var off := Vector3(0.0,0.0,0.0) if j==0 else Vector3((-1.0 if j==1 else 1.0)*0.23,0,-0.09)
		var reach := 1.0-float(j)*0.19
		_growth_rings(crystals,[off,off*1.43+Vector3.UP*reach*0.27,off*2.01+Vector3.UP*reach*0.76,off*2.6+Vector3.UP*reach],[0.18,0.19,0.135,0.005],[dark,stem,ridge,fleshy],5,0.06)
	_growth_mesh.append(_finish_growth(crystals,_growth_mat))

	# Tubular bloom with a pale interior, folded mantle and swollen cysts.
	var bloom := SurfaceTool.new()
	bloom.begin(Mesh.PRIMITIVE_TRIANGLES)
	_growth_rings(bloom,[Vector3.ZERO,Vector3(0.03,0.36,0),Vector3(0.04,0.57,0),Vector3(0.04,0.81,0),Vector3(0.04,0.84,0),Vector3(0.04,0.61,0)],[0.26,0.18,0.19,0.41,0.37,0.008],[dark,stem,fleshy,ridge,plate,dark],7,0.15)
	for side in [-1.0,1.0]:
		var off := Vector3(side*0.22,0,0.09)
		_growth_rings(bloom,[off,off+Vector3.UP*0.25,off*1.4+Vector3.UP*0.42,off*1.5+Vector3.UP*0.53],[0.10,0.17,0.14,0.010],[dark,stem,plate,ridge],5,0.09)
	_growth_mesh.append(_finish_growth(bloom,_growth_mat))
	var pin := SphereMesh.new()
	pin.radial_segments = 6
	pin.rings = 2
	pin.material = _growth_glow
	_glow_pin_mesh = pin

func _batch(holder: Node3D, label: String, mesh: Mesh, instances: Array, colors: Array = []) -> void:
	if instances.is_empty():
		return
	var multi := MultiMesh.new()
	multi.transform_format = MultiMesh.TRANSFORM_3D
	multi.use_colors = not colors.is_empty()
	multi.mesh = mesh
	multi.instance_count = instances.size()
	for i in instances.size():
		multi.set_instance_transform(i,instances[i])
		if multi.use_colors:
			multi.set_instance_color(i,colors[i])
	var vis := MultiMeshInstance3D.new()
	vis.name = label
	vis.multimesh = multi
	vis.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	holder.add_child(vis)

func _foliage(holder: Node3D,key: Vector2i,p: Vector2) -> void:
	_rng.seed = 9373 + key.x*741191 + key.y*18017
	var variants := [[],[],[],[]]
	var colors := [[],[],[],[]]
	var pins := []
	var pin_colors := []
	var solids := []
	var extent := Vector2(minf(CELL,HALF-p.x),minf(CELL,SIDE_METERS-p.y))
	# Density is deterministic; approaching a prefetched tile never makes
	# its biosphere pop, nor does revisiting create a new set of collisions.
	for i in 36:
		var t := Vector2(_rng.randf(),_rng.randf())*extent
		var q := p+t
		if q.y<22.0 and absf(q.x)<29.0:
			continue
		var qkey := _cell(q)
		if _trail_distance(q,qkey)<13.8:
			continue
		var occupied := false
		for index: int in _site_bins.get(qkey,_empty):
			var site: Vector2 = POIS[index][1]
			if site.distance_squared_to(q)<42.0*42.0:
				occupied=true
				break
		if occupied:
			continue
		var h := _height_sample(q,qkey)
		if h<WATER_LEVEL+0.8 or h>660.0:
			continue
		var colony := _noise.get_noise_2d(q.x*0.54+36.0,q.y*0.54-64.0)
		var index := posmod(biome_at(q)+key.x+floori(key.y/3.0)+(0 if colony>0.06 else i%3),4)
		var height := _rng.randf_range(2.5,9.4)
		var width := _rng.randf_range(0.50,0.96)*height
		if i%4==0 or colony>0.16:
			height *= 1.37
			width *= 1.17
		_add_growth(q,p,h,index,width,height,variants,colors,pins,pin_colors,solids)
	for entry: Vector4 in ENTRY_LANDMARKS:
		var q := Vector2(entry.x,entry.y)
		if _cell(q)==key:
			_add_growth(q,p,height_at(q),2,entry.z,entry.w,variants,colors,pins,pin_colors,solids)
	for i in _growth_mesh.size():
		_batch(holder,"AlienColony%d"%i,_growth_mesh[i],variants[i],colors[i])
	_batch(holder,"EmbeddedPhotophores",_glow_pin_mesh,pins,pin_colors)
	holder.set_meta(&"growth_collision",solids)

func _add_growth(q: Vector2,p: Vector2,h: float,form: int,width: float,height: float,variants: Array, colors: Array,pins: Array,pin_colors: Array,solids: Array) -> void:
	var biome := biome_at(q)
	var tint := Color.WHITE.lerp(BIOME_GLOW[biome],_rng.randf_range(0.30,0.70))
	var yaw := _rng.randf_range(-PI,PI)
	var delta := q-p
	var base := Vector3(delta.x,h,-delta.y)
	var basis := Basis(Vector3.UP,yaw).scaled(Vector3(width,height,width))
	variants[form].append(Transform3D(basis,base))
	colors[form].append(tint)
	if height>5.5 and form!=2:
		var scale := Vector3(width*0.078,height*0.10,width*0.078)
		pins.append(Transform3D(Basis().scaled(scale),base+Vector3.UP*height*0.66))
		pin_colors.append(BIOME_GLOW[biome])
	if height>4.0:
		var radius := width*(0.16 if form==0 else 0.23)
		solids.append(Vector4(base.x,base.y+height*0.28,base.z,radius))
func _box_group(holder: Node3D,size: Vector3,at: Vector3,material: Material,solid: bool,rotation_basis: Basis) -> void:
	var at_in_site := _building.to_local(holder.to_global(at))
	var orientation := (_building.global_basis.inverse()*holder.global_basis*rotation_basis).orthonormalized()
	if not _structure_groups.has(material):
		_structure_groups[material] = []
	_structure_groups[material].append(Transform3D(orientation * Basis.from_scale(size),at_in_site))
	if solid:
		_structure_bits.append([size,Transform3D(orientation,at_in_site)])

func _block(holder: Node3D,size: Vector3,at: Vector3,material: Material,solid: bool=true,yaw: float=0.0) -> void:
	_box_group(holder,size,at,material,solid,Basis(Vector3.UP,yaw))

func _beam(holder: Node3D,a: Vector3,b: Vector3,thickness: float,mat: Material,solid: bool=true) -> void:
	var delta := b-a
	var basis := Basis(Quaternion(Vector3.UP,delta.normalized()))
	_box_group(holder,Vector3(thickness,delta.length(),thickness),a.lerp(b,0.5),mat,solid,basis)

func _flush_structure(place: Node3D) -> void:
	for mat: Material in _structure_groups:
		var cube := BoxMesh.new()
		cube.size = Vector3.ONE
		cube.material = mat
		_batch(place,"ShellMaterial",cube,_structure_groups[mat])
	if not _structure_bits.is_empty():
		var body := StaticBody3D.new()
		body.name = "SettlementCollision"
		body.collision_layer = 1
		body.collision_mask = 0
		place.add_child(body)
		for info: Array in _structure_bits:
			var shape := CollisionShape3D.new()
			var bounds := BoxShape3D.new()
			bounds.size = info[0]
			shape.shape = bounds
			shape.transform = info[1]
			body.add_child(shape)
	_structure_groups.clear()
	_structure_bits.clear()
	_building = null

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

func _landmark(holder: Node3D,cell_origin: Vector2,index: int) -> void:
	var poi: Array = POIS[index]
	var pos: Vector2 = poi[1]
	var off := pos-cell_origin
	var center := Vector3(off.x,height_at(pos),-off.y)
	var is_village: bool = poi[2]=="village"
	var anomaly: bool = poi[2]=="anomaly"
	var place := Node3D.new()
	place.name = String(poi[0]).replace(" ","_").replace("'","")
	place.position = center
	holder.add_child(place)
	_building = place
	if anomaly:
		_anomaly(place,index)
	else:
		var row := [Vector2(-13,-12),Vector2(13,-13),Vector2(-15,7),Vector2(16,9),Vector2(0,24)] if is_village else [Vector2(-9,1),Vector2(11,8),Vector2(1,15)]
		var roofs := [[],[]]
		for i in row.size():
			var b: Vector2 = row[i]
			var y := height_at(pos+Vector2(b.x,-b.y))-center.y
			var tall := not is_village and i==0
			_hut(place,Vector3(b.x,y,b.y),6.7+float((index+i)%3),5.6+float(i%3),tall,i,roofs)
		for j in roofs.size():
			_batch(place,"ShellCarapace%d"%j,_roof_units[j],roofs[j])
		if is_village:
			_block(place,Vector3(18,0.065,11),Vector3(0,0.10,0),_trail_mat,false)
			for side: float in [-1.0,1.0]:
				_beam(place,Vector3(side*5.1,0,-6.0),Vector3(side*3.6,4.2,-6.0),0.32,_wood)
				_beam(place,Vector3(side*4.4,2.3,-6.0),Vector3(side*3.63,4.18,-6.0),0.17,_lamp,false)
			_block(place,Vector3(3.4,0.83,3.4),Vector3(0,0.42,2.8),_stone)
			_block(place,Vector3(2.2,0.13,2.2),Vector3(0,0.86,2.8),_water_mat,false)
		else:
			for side: float in [-1.0,1.0]:
				_block(place,Vector3(1.2,1.63,9.0),Vector3(side*7.7,0.82,-9),_stone)
				_beam(place,Vector3(side*8.5,0.0,-13),Vector3(side*6.2,4.9,-13),0.61,_stone)
				_beam(place,Vector3(side*6.2,4.9,-13),Vector3(side*1.7,6.1,-13),0.53,_trim,false)
				_beam(place,Vector3(side*6.2,4.88,-13.34),Vector3(side*1.7,6.06,-13.34),0.095,_lamp,false)
			_beam(place,Vector3(12.5,0,9.8),Vector3(11.1,8.4,9.8),0.46,_trim)
			_beam(place,Vector3(10.9,8.1,9.8),Vector3(13.5,9.6,9.8),0.22,_lamp,false)
	_sign(place,Vector3(0,3.1,-10.7),poi[0],Color("#ffdbb7"))
	for next: int in _sign_links[index]:
		var waypoint: Vector2 = POIS[next][1]
		var direction := (waypoint-pos).normalized()
		var offset := direction*18.0
		var board := Node3D.new()
		board.rotation.y = -atan2(direction.x,direction.y)
		board.position = Vector3(offset.x,0,-offset.y)
		place.add_child(board)
		_block(board,Vector3(0.24,2.75,0.24),Vector3(0,1.375,0),_wood)
		_sign(board,Vector3(0,2.25,0.12),"%s / %.1f MI" % [POIS[next][0],pos.distance_to(waypoint)/1609.344],Color("#f9d2f0"))
	_flush_structure(place)

func _anomaly(place: Node3D,index: int) -> void:
	var style := index%3
	var elevated := 7.0+style*2.6
	var radius := 11.0+style*2.3
	var stones := []
	var lights := []
	var tint: Color = BIOME_GLOW[biome_at(POIS[index][1])]
	for i in 7:
		var theta := float(i)*TAU/7.0
		var width := 4.8+float(i%3)*1.6
		var tall := elevated*(0.66+0.12*i)
		var foot := Vector3(cos(theta)*radius,0,sin(theta)*radius)
		var pose := Basis(Vector3.UP,theta).scaled(Vector3(width,tall,width))
		stones.append(Transform3D(pose,foot))
		_block(place,Vector3(width*0.28,tall*0.54,width*0.28),foot+Vector3.UP*tall*0.27,_stone)
		var x := foot*0.60+Vector3.UP*(tall*0.65+2.1)
		lights.append(Transform3D(Basis().scaled(Vector3.ONE*(0.95+i%2*0.45)),x))
		if style!=1:
			var next := theta+TAU/7.0
			_beam(place,foot+Vector3.UP*tall*0.72,Vector3(cos(next),0,sin(next))*radius*0.65 + Vector3.UP*(tall*0.68+3.9),0.28,_lamp,false)
	_batch(place,"AnomalyPillars",_growth_mesh[style+1],stones,[tint,tint,tint,tint,tint,tint,tint])
	var heart := Transform3D(Basis().scaled(Vector3.ONE*(4.0+style)),Vector3.UP*(elevated+3.2))
	lights.append(heart)
	_batch(place,"AnomalyPhotophores",_glow_pin_mesh,lights,[tint,tint,tint,tint,tint,tint,tint,tint])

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

func _create_roof_meshes() -> void:
	for style in 2:
		var shell := SurfaceTool.new()
		shell.begin(Mesh.PRIMITIVE_TRIANGLES)
		var body := Vector3(0.05,0.7+style*0.11,0)
		_growth_rings(shell,[Vector3(0,-0.29,0),Vector3(0,0.02,0),body,Vector3(0.19,0.95,0)],[0.51,0.53,0.32,0.025],[Color("#392944"),Color("#84536c"),Color("#9d749e"),Color("#f4b292")],8,0.19)
		_roof_units.append(_finish_growth(shell,_growth_mat))

func _hut(holder: Node3D,at: Vector3,width: float,depth: float,tall: bool,index: int,roofs: Array) -> void:
	var wall := 5.75 if tall else 2.78
	var body := _stone if index%2==0 else _wood
	_block(holder,Vector3(width,0.28,depth),at+Vector3(0,0.14,0),_stone)
	for side: float in [-1.0,1.0]:
		_block(holder,Vector3(0.35,wall,depth),at+Vector3(side*width*0.49,wall*0.5,0),body)
		_beam(holder,at+Vector3(side*width*0.52,0,depth*0.47),at+Vector3(side*width*0.40,wall*1.17,depth*0.39),0.34,_trim)
		_beam(holder,at+Vector3(side*width*0.50,0.62,depth*0.49),at+Vector3(side*width*0.40,wall*1.20,depth*0.40),0.078,_lamp,false)
	_block(holder,Vector3(width,wall,0.34),at+Vector3(0,wall*0.5,-depth*0.49),body)
	var opening := 1.78
	for side: float in [-1.0,1.0]:
		var wing := (width-opening)*0.5
		_block(holder,Vector3(wing,wall,0.34),at+Vector3(side*(opening+wing)*0.5,wall*0.5,depth*0.49),body)
		_box_group(holder,Vector3(0.29,0.78,0.06),at+Vector3(side*width*0.28,1.61,depth*0.49+0.19),_lamp,false,Basis(Vector3.BACK,side*0.31))
	_block(holder,Vector3(opening,wall-2.27,0.35),at+Vector3(0,(wall+2.27)*0.5,depth*0.49),body)
	_block(holder,Vector3(width+0.6,0.20,depth+0.54),at+Vector3(0,wall,0),_roof)
	var scale := Vector3(width+1.0,wall*0.89,depth+1.0)
	roofs[index%2].append(Transform3D(Basis().scaled(scale),at+Vector3.UP*(wall+0.9)))

func _populate_encounters(key: Vector2i) -> void:
	var sites: Array = _site_cells.get(key,_empty)
	var difference := (_focus-key).abs()
	if sites.is_empty() and maxi(difference.x,difference.y)>WALK_RADIUS:
		return
	var cell_origin := _origin(key)
	var holder: Node3D = chunks[key]
	var local_enemies: Array[CharacterBody3D] = []
	_encounter_keys[key] = local_enemies
	for i: int in sites:
		var landmark: Vector2 = POIS[i][1]
		for j in (4 if POIS[i][2] == "outpost" else 2):
			var offsets := [Vector2(0,-15),Vector2(-22,17),Vector2(21,18),Vector2(0,28)]
			_spawn_guard(holder, i, j, landmark + offsets[j], cell_origin, local_enemies)
	# Small roving groups beyond the villages. Spawn deterministically but avoid
	# the entrance, deep water, settlement pads and steep high peaks.
	if local_enemies.is_empty() and key.y > 1 and posmod(key.x*29+key.y*47,9) == 2:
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
