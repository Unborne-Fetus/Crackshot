extends RefCounted
## Landmarks replace the repeated crystal silhouettes with irregular erosion shapes.
const SIDES := 10
const RINGS := 19
const EROSION_FINISH = preload("res://shaders/basin_erosion.gdshader")
const BASALT_SCAN = preload("res://art/ashfall_basalt.png")
static var _finish: ShaderMaterial

static func finish() -> ShaderMaterial:
	if _finish == null:
		_finish = ShaderMaterial.new()
		_finish.shader = EROSION_FINISH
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
