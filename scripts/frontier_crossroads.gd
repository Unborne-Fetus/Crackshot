extends RefCounted
## Compact road paint for the surveyed East Ledge crossroads. A single
## shadowless mesh; every vertex is seated on the existing paved grade.
const Road := preload("res://scripts/frontier_road.gd")
const FORK_AXES := [Vector2(-.54020,.84154),Vector2(.75584,.65476)]
const PAINT_LIFT := Road.DRAW_BIAS+.039
const EDGE := Color("#d8d3bf")
const AMBER := Color("#d8ab65")

static func build(center: Vector2,origin: Vector2,height: Callable) -> MeshInstance3D:
	var mesh := SurfaceTool.new()
	mesh.begin(Mesh.PRIMITIVE_TRIANGLES)
	for raw_axis: Vector2 in FORK_AXES:
		for turn: float in [-1.0,1.0]:
			var out := raw_axis.normalized()*turn
			var across := out.orthogonal()
			# Broad zebra bands, with the directional stop bar only on
			# the approaching half. The middle stays clear for any turn.
			for i in 8:
				_rect(mesh,center,out,across,12.2,14.08,-3.79+float(i)*1.01,.49,EDGE,origin,height)
			_rect(mesh,center,out,across,16.25,16.68,2.17,3.71,EDGE,origin,height)
			for side: float in [-1.0,1.0]:
				_rect(mesh,center,out,across,11.5,34.1,4.15*side,.20,EDGE,origin,height)
			for start: float in [18.8,26.8]:
				_rect(mesh,center,out,across,start,start+4.0,0,.215,AMBER,origin,height)
			_rect(mesh,center,out,across,22.35,25.55,2.23,.28,EDGE,origin,height)
			_triangle(mesh,[center+out*21.55+across*2.23,
				center+out*22.85+across*1.56,center+out*22.85+across*2.90],EDGE,origin,height)
	var paint := StandardMaterial3D.new()
	paint.vertex_color_use_as_albedo = true
	paint.roughness = .88
	paint.cull_mode = BaseMaterial3D.CULL_DISABLED
	var result := MeshInstance3D.new()
	result.name = "EastLedgeIntersectionMarkings"
	result.mesh = mesh.commit()
	result.material_override = paint
	result.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	return result

static func _rect(mesh: SurfaceTool,center: Vector2,heading: Vector2,side: Vector2,
		start: float,finish: float,cross: float,width: float,tint: Color,origin: Vector2,height: Callable) -> void:
	var near := center+heading*start+side*cross
	var far := center+heading*finish+side*cross
	var half_width := side*(width*.5)
	var a := near-half_width
	var b := near+half_width
	var c := far-half_width
	var d := far+half_width
	_triangle(mesh,[a,b,c],tint,origin,height)
	_triangle(mesh,[c,b,d],tint,origin,height)

static func _triangle(mesh: SurfaceTool,map_points: Array,tint: Color,origin: Vector2,height: Callable) -> void:
	for p: Vector2 in map_points:
		var local:=p-origin
		mesh.set_color(tint)
		mesh.set_normal(Vector3.UP)
		mesh.add_vertex(Vector3(local.x,height.call(p)+PAINT_LIFT,-local.y))
