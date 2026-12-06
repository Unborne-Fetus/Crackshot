extends RefCounted
## Independent observation optic; no target acquisition, traces or map writes.
const MAGNIFICATIONS := [3.0, 6.0, 9.0, 12.0, 16.0, 20.0, 25.0, 32.0, 40.0, 50.0]

const INSPECTION_STEPS := [1.5, 2.0, 3.0, 4.0, 6.0, 8.0]

static func steps(workshop: bool) -> Array:
	return INSPECTION_STEPS if workshop else MAGNIFICATIONS

static func fov(base: float, step: int, workshop: bool=false) -> float:
	return rad_to_deg(2.0*atan(tan(deg_to_rad(base*.5))/float(steps(workshop)[step])))

static func draw_mask(panel: Control, step: int, touch: bool, workshop: bool=false) -> void:
	var middle := panel.size*.5
	var radius := minf(middle.x*.67,middle.y*.74)
	var split := radius*.43
	var cover := Color("#050a11f5")
	var edge := Color("#98b6bc")
	# The outer contour of two overlapping lenses, with no dark overlap seam.
	var extent := middle.length()+8.0
	for i in 72:
		var a := Vector2.from_angle(TAU*float(i)/72.0)
		var b := Vector2.from_angle(TAU*float(i+1)/72.0)
		var pa := middle+a*_radius(a,split,radius)
		var pb := middle+b*_radius(b,split,radius)
		panel.draw_colored_polygon(PackedVector2Array([pa,middle+a*extent,middle+b*extent,pb]),cover)
		panel.draw_line(pa,pb,edge,1.8,true)
	var text := "%s   %s×   %s"%["INSPECTION" if workshop else "OBSERVATION",str(steps(workshop)[step]),"OPTICS / ZOOM" if touch else "CLICK / SCROLL / Z ZOOM • H STOW"]
	panel.draw_string(ThemeDB.fallback_font,middle+Vector2(-182,radius+25),text,HORIZONTAL_ALIGNMENT_CENTER,364,14,edge)

static func _radius(ray: Vector2, split: float, radius: float) -> float:
	return absf(ray.x)*split+sqrt(maxf(0.0,radius*radius-split*split*ray.y*ray.y))

## Low-ready inspection instrument: a camera-local cosmetic mesh only.
## The raised lens mask uses the existing independent inspection zoom.
static func lowered_model() -> Node3D:
	var body := Node3D.new()
	body.name = "WorkshopBinoculars"
	body.position = Vector3(.12,-.23,-.46)
	body.rotation.x = -.20
	var casing := _finish(Color("#485c60"),.48,.35)
	var band := _finish(Color("#b39158"),.37,.62)
	var rubber := _finish(Color("#202b2d"),.92,0.)
	var glass := _finish(Color("#477d88"),.21,.38)
	for side: float in [-1.,1.]:
		var x := side*.062
		_barrel(body,Vector3(x,0,0),.054,.049,.155,casing)
		_barrel(body,Vector3(x,0,.071),.055,.055,.028,rubber)
		_barrel(body,Vector3(x,0,-.076),.058,.058,.027,band)
		_barrel(body,Vector3(x,0,.087),.038,.038,.008,glass)
		_barrel(body,Vector3(x,0,-.093),.043,.043,.008,glass)
		_barrel(body,Vector3(x,0,-.020),.055,.055,.023,rubber)
	var bridge := BoxMesh.new()
	bridge.size=Vector3(.124,.047,.086)
	_part(body,bridge,Vector3.ZERO,casing)
	var dial := CylinderMesh.new()
	dial.top_radius=.025
	dial.bottom_radius=.025
	dial.height=.025
	dial.radial_segments=12
	_part(body,dial,Vector3(0,.036,0),band)
	return body

static func _finish(color: Color,rough: float,metal: float) -> StandardMaterial3D:
	var mat := StandardMaterial3D.new()
	mat.albedo_color=color
	mat.roughness=rough
	mat.metallic=metal
	return mat

static func _part(parent: Node3D,mesh: Mesh,at: Vector3,mat: Material) -> MeshInstance3D:
	var part := MeshInstance3D.new()
	part.mesh=mesh
	part.material_override=mat
	part.position=at
	part.cast_shadow=GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	parent.add_child(part)
	return part

static func _barrel(parent: Node3D,at: Vector3,radius_a: float,radius_b: float,length: float,mat: Material) -> void:
	var mesh := CylinderMesh.new()
	mesh.top_radius=radius_a
	mesh.bottom_radius=radius_b
	mesh.height=length
	mesh.radial_segments=16
	var part := _part(parent,mesh,at,mat)
	part.rotation.x=PI*.5
