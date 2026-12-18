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

# Mineral fans on the western and southern banks of the surveyed
# Blistered Sea basin (map center 1960, 7300). Its two outlets expose
# pale ochre above gullies and cool condensed basalt in river cuts. Map
# coordinates and shared height samples make the color independent of LOD.
static func blistered_alluvium_tone(base: Color, at: Vector2, height: float, drift: float) -> Color:
	var q := at - Vector2(1960.0,7300.0)
	if absf(q.x)>930.0 or absf(q.y)>940.0 or height<-.45 or height>165.0:
		return base
	var north := q.y*.921 + q.x*.389
	var east := q.x*.921 - q.y*.389
	var eroded := (drift-.5)*27.0
	var outer := (1.0-smoothstep(690.0,930.0,absf(q.x))) * (1.0-smoothstep(720.0,940.0,absf(q.y)))
	var reach := smoothstep(-.45,8.0,height)*(1.0-smoothstep(106.0,165.0,height))*outer
	var radial := Vector2(q.x/410.0, q.y/530.0).length()
	# Feather into the original bed before any lake color/wetness effects.
	reach *= smoothstep(.73,1.03,radial)
	var west_fan := smoothstep(106.0,350.0,-east)*(1.0-smoothstep(625.0,888.0,-east))
	west_fan *= 1.0-smoothstep(215.0,470.0,absf(north+east*.34-55.0))
	var south_fan := smoothstep(180.0,320.0,north)*(1.0-smoothstep(706.0,925.0,north))
	south_fan *= 1.0-smoothstep(190.0,425.0,absf(east-65.0+q.y*.20))
	var material := clampf(maxf(west_fan,south_fan)*reach,0.0,1.0)
	if material<=0.0:
		return base
	var west_cut := absf(north+east*.34+56.0 + eroded + sin(east*.008)*40.0)
	var south_cut := absf(east+q.y*.20-88.0 + eroded + sin(north*.007)*27.0)
	var runnel := maxf((1.0-smoothstep(42.0,135.0,west_cut))*west_fan,
		(1.0-smoothstep(39.0,128.0,south_cut))*south_fan)
	var silt := Color("#a7784d").lerp(Color("#c0a375"),smoothstep(.31,.73,drift)*.62)
	var basalt := Color("#3d515e").lerp(Color("#536975"),smoothstep(.24,.78,drift)*.58)
	var accent := silt.lerp(basalt,smoothstep(.10,.62,runnel))
	return base.lerp(accent,material*.87)

# Two broad, localized soil exposures in the starter Prism and midgame
# Aubergine routes. Accept the shared height and noise to keep color stable
# across fine/coarse transitions, and leave material/physics masks untouched.
static func route_exposure_tone(base: Color, at: Vector2, height: float, drift: float) -> Color:
	var q: Vector2
	if at.y<1870.0:
		q = at-Vector2(-650,1230)
		if absf(q.x)>=960.0 or absf(q.y)>=640.0:
			return base
		var run := q.y*.87 + q.x*.49
		var bank := q.x*.87-q.y*.49+run*run*.00027 + (drift-.5)*50.0
		var reach := (1.0-smoothstep(340.0,650.0,absf(run))) * (1.0-smoothstep(495.0,815.0,absf(bank)))
		reach *= smoothstep(1.0,6.0,height)*(1.0-smoothstep(180.0,330.0,height))
		reach *= (1.0-smoothstep(825.0,960.0,absf(q.x))) * (1.0-smoothstep(515.0,640.0,absf(q.y)))
		var mineral := smoothstep(-125.0,165.0,bank+height*.47)
		var dark := Color("#555571").lerp(Color("#70748e"),drift*.48)
		var chalk := Color("#aa856e").lerp(Color("#dbc19d"),smoothstep(.32,.76,drift)*.55)
		return base.lerp(dark.lerp(chalk,mineral),reach*.76)
	if at.y<4320.0 or at.y>6030.0:
		return base
	q = at-Vector2(-1110,5200)
	if absf(q.x)>=1230.0:
		return base
	var along := q.x*.93+q.y*.36
	var across := q.y*.93-q.x*.36
	var shale_fins := absf(across+sin(along*.0067)*52.0+(drift-.5)*56.0)
	var reach := (1.0-smoothstep(820.0,1190.0,absf(along))) * (1.0-smoothstep(430.0,715.0,absf(across)))
	reach *= smoothstep(3.0,16.0,height)*(1.0-smoothstep(188.0,420.0,height))
	reach *= (1.0-smoothstep(1070.0,1230.0,absf(q.x))) * (1.0-smoothstep(705.0,830.0,absf(q.y)))
	var patch := smoothstep(108.0,310.0,shale_fins+height*.42)
	var shale := Color("#61426e").lerp(Color("#865993"),drift*.49)
	var lichen := Color("#585f4c").lerp(Color("#8b9367"),smoothstep(.25,.70,drift)*.62)
	return base.lerp(shale.lerp(lichen,patch),reach*.76)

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

static var _wilderness_finish: ShaderMaterial

static func wilderness_finish() -> ShaderMaterial:
	if _wilderness_finish==null:
		_wilderness_finish=finish().duplicate() as ShaderMaterial
		_wilderness_finish.set_shader_parameter(&"natural_stone_scan",preload("res://art/wilderness_ground/stone_relief.png"))
		_wilderness_finish.set_shader_parameter(&"natural_stone_weight",.84)
	return _wilderness_finish
