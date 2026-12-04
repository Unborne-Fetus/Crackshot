extends RefCounted
## Landmarks replace the repeated crystal silhouettes with irregular erosion shapes.
const SIDES := 10
const RINGS := 19
const EROSION_FINISH = preload("res://shaders/basin_erosion.gdshader")
const SURFACES := preload("res://scripts/surface_catalog.gd")
const BASALT_SCAN = preload("res://art/ashfall_basalt.png")
static var _finish: ShaderMaterial

static var _crown_finish: StandardMaterial3D

static func crown_finish() -> StandardMaterial3D:
	if _crown_finish == null:
		_crown_finish = StandardMaterial3D.new()
		_crown_finish.vertex_color_use_as_albedo = true
		_crown_finish.cull_mode = BaseMaterial3D.CULL_DISABLED
		_crown_finish.roughness = .83
	return _crown_finish

# Obsidian toe and pale cinder apron beneath the Black Halo ridge.
# Color only: exact same sample positions feed both terrain mesh LODs.
static func halo_apron_tone(base: Color, at: Vector2, height: float, drift: float) -> Color:
	var delta := at - Vector2(4320.0,9150.0)
	if absf(delta.x)>1080.0 or absf(delta.y)>1070.0:
		return base
	var along := delta.y*.900 + delta.x*.436
	var across := delta.x*.900 - delta.y*.436
	var warped := across + along*along*.00023 - (drift-.5)*30.0
	var extent := (1.0-smoothstep(695.0,1020.0,absf(along))) * (1.0-smoothstep(550.0,890.0,absf(warped)))
	extent *= (1.0-smoothstep(865.0,1080.0,absf(delta.x))) * (1.0-smoothstep(840.0,1070.0,absf(delta.y)))
	if extent<=0.0:
		return base
	var axis := warped+along*.14
	var lip := height+(drift-.5)*7.2+axis*.14
	var cool := smoothstep(-455.0,246.0,axis)
	var dust_mid := smoothstep(68.0,120.0,lip) * (1.0-smoothstep(169.0,285.0,lip))
	var crown := smoothstep(165.0,440.0,height)
	# One diagonal bench divides two materials; broad top and toe fade
	# back into unaltered province color. Avoid regular altitude stripes.
	var glass := base.lerp(Color("#25233d"),.74).lerp(Color("#52415d"),cool*.33)
	var dust := base.lerp(Color("#ad8982"),.68)
	# Faded scree spilling across the higher exposure below the ridge.
	var flow := axis+234.0+(height-70.0)*.22
	var chute := (1.0-smoothstep(46.0,147.0,absf(flow))) * dust_mid
	dust = dust.lerp(Color("#d7bd99"),chute*.38)
	var color := glass.lerp(dust,dust_mid*.82).lerp(base.lightened(.16),crown*.48)
	return base.lerp(color,extent*.90*smoothstep(-2.0,8.0,height))

static func finish() -> ShaderMaterial:
	if _finish == null:
		_finish = ShaderMaterial.new()
		_finish.shader = EROSION_FINISH
		SURFACES.finish(_finish,&"layered_rock",.48,.26)
		_finish.set_shader_parameter(&"mineral_scan",BASALT_SCAN)
	return _finish


static func arch(span: float, rise: float, depth: float, left: float, right: float,
		seed_value: int, palette: Color) -> ArrayMesh:
	var rng := RandomNumberGenerator.new()
	rng.seed = seed_value
	var surface := SurfaceTool.new()
	surface.begin(Mesh.PRIMITIVE_TRIANGLES)
	var cross_sections: Array[PackedVector3Array] = []
	var colors: Array[PackedColorArray] = []
	for r in RINGS:
		var t := float(r) / float(RINGS - 1)
		var a := PI * (1.0 - t)
		var crown := sin(a)
		var footing := lerpf(left,right,t)
		var center := Vector3(cos(a)*span*.50 + crown*span*.073,
			footing + pow(maxf(0.0,crown),1.37)*rise,
			depth*(sin(t*TAU)*.26 - crown*.24))
		var radial := Vector3(cos(a)*.88,sin(a)*1.13,0.0).normalized()
		var thickness := (0.91 + 0.21*cos(t*PI*4.3) + rng.randf_range(-.12,.12))
		var r_in_plane := (0.10*span + pow(absf(cos(a)),4.0)*span*.071) * thickness
		var ring := PackedVector3Array()
		var tint := PackedColorArray()
		for k in SIDES:
			var theta := TAU*float(k)/SIDES + sin(t*TAU)*.22
			var jagged := rng.randf_range(.83,1.17)
			var v := center + radial*cos(theta)*r_in_plane*jagged + Vector3.BACK*sin(theta)*depth*.58*thickness*jagged
			v.y += rng.randf_range(-1.0,1.0)*depth*.084
			ring.append(v)
			var strata := pow(0.5+0.5*sin(v.y*.39+v.x*.18+v.z*.32),2.0)
			tint.append(palette.lerp(Color("#643a32"),strata*.48).lerp(Color("#d3a58a"),rng.randf_range(.03,.20)))
		cross_sections.append(ring)
		colors.append(tint)
	for r in RINGS - 1:
		for k in SIDES:
			var next := posmod(k+1,SIDES)
			_quad(surface,cross_sections,colors,r,k,next)
	surface.generate_normals()
	return surface.commit()

static func _quad(surface: SurfaceTool, sections: Array[PackedVector3Array],
		colors: Array[PackedColorArray], r: int, k: int, next: int) -> void:
	for idx: Vector2i in [Vector2i(r,k),Vector2i(r+1,k),Vector2i(r+1,next),
		Vector2i(r,k),Vector2i(r+1,next),Vector2i(r,next)]:
		surface.set_color(colors[idx.x][idx.y])
		surface.add_vertex(sections[idx.x][idx.y])

# The Aubergine Shelf's road arch has a single uplifted outcrop on its
# crest. Borrow the actual outer rock vertices as roots so the slabs are
# seated in the landmark, not floating instances that repeat on the map.
static func fault_crown(arch_mesh: ArrayMesh) -> ArrayMesh:
	var source: Array = arch_mesh.surface_get_arrays(0)
	var vertices: PackedVector3Array = source[Mesh.ARRAY_VERTEX]
	var surface := SurfaceTool.new()
	surface.begin(Mesh.PRIMITIVE_TRIANGLES)
	# [crown local X, lean X, height, lean Z, width, depth].
	const SLABS := [[-31.0,-17.0,24.5,-4.0,10.2,4.0],
		[-8.0,-11.0,37.7,6.7,12.4,4.7], [16.0,12.0,47.5,-7.5,13.6,5.8],
		[40.0,24.0,25.0,1.7,9.3,4.4]]
	for blade: Array in SLABS:
		var stem := Vector3.ZERO
		var best := -INF
		for q: Vector3 in vertices:
			var weight := q.y - absf(q.x-float(blade[0]))*3.0
			if weight>best:
				best = weight
				stem = q
		_fault_slab(surface,stem,Vector3(blade[1],blade[2],blade[3]),blade[4],blade[5])
	surface.generate_normals()
	surface.index()
	return surface.commit()

static func _fault_slab(surface: SurfaceTool, root: Vector3, lean: Vector3, width: float, depth: float) -> void:
	const LAVA := Color("#504356")
	const CLAY := Color("#9d7184")
	const SILICA := Color("#d6b5a2")
	var at := root-Vector3.UP*6.2
	var section: Array[PackedVector3Array] = []
	var colors: Array[PackedColorArray] = []
	for step: int in 4:
		var height := float(step)/3.0
		var center := at+lean*height + Vector3.UP*height*5.0
		center.x -= sin(height*PI)*lean.x*.26
		center.z += sin(height*PI)*lean.z*.37
		var x_size := width*float([.82,1.0,.66,.24][step])
		var z_size := depth*float([.84,1.0,.77,.34][step])
		var ring := PackedVector3Array()
		var tones := PackedColorArray()
		const SHEAR := [0.0,.0,.43,-.89,-.19,.67]
		for k in 6:
			var angle := TAU*float(k)/6.0
			ring.append(center+Vector3(cos(angle)*x_size,SHEAR[k]*width*.34*height,sin(angle)*z_size))
			var tint := CLAY.lerp(SILICA,height*.45)
			tones.append(tint.lerp(LAVA,.68 if k in [3,4] else .12).lerp(SILICA,.32 if k==1 else .0))
		section.append(ring)
		colors.append(tones)
	for r in section.size()-1:
		for k in 6:
			_quad(surface,section,colors,r,k,posmod(k+1,6))
	var top := section[-1]
	for k in range(1,top.size()-1):
		for i: int in [0,k+1,k]:
			surface.set_color(colors[-1][i])
			surface.add_vertex(top[i])
