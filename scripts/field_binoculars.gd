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

## A single specimen serves the gallery and the low-ready inspection view.
## Authored in museum metres with objectives facing local -X.
static var _specimen_meshes: Dictionary[Vector3, BoxMesh] = {}
static var _round_meshes: Dictionary[Vector3, CylinderMesh] = {}
static var _specimen_finishes: Dictionary[StringName, StandardMaterial3D] = {}

static func specimen_model() -> Node3D:
	var model := Node3D.new()
	model.name = "BinocularSpecimen"
	for side: float in [-1.,1.]:
		var suffix := "Left" if side<0.0 else "Right"
		var z:=side*.27
		_specimen_round(model,"OpticsTube"+suffix,Vector3(0,0,z),.77,.215,.195,&"body")
		_specimen_round(model,"OpticsFrontRing"+suffix,Vector3(-.416,0,z),.13,.235,.235,&"body")
		_specimen_round(model,"OpticsFrontGlass"+suffix,Vector3(-.487,0,z),.022,.172,.172,&"glass")
		_specimen_round(model,"OpticsGrip"+suffix,Vector3(.06,0,z),.13,.220,.220,&"rubber")
		_specimen_round(model,"OpticsEyecup"+suffix,Vector3(.408,0,z),.13,.210,.210,&"rubber")
		_specimen_round(model,"OpticsRearGlass"+suffix,Vector3(.477,0,z),.018,.145,.145,&"glass")
	_specimen_part(model,"OpticsBridge",Vector3(.06,.01,0),Vector3(.42,.20,.22),&"bridge")
	var dial:=_specimen_round(model,"OpticsHingeDial",Vector3(.06,.127,0),.08,.096,.096,&"body")
	dial.rotation=Vector3.ZERO
	return model

static func lowered_model() -> Node3D:
	var body := Node3D.new()
	body.name = "WorkshopBinoculars"
	body.position = Vector3(.12,-.23,-.46)
	body.rotation.x = -.20
	var model := specimen_model()
	model.rotation.y = -PI*.5
	model.scale = Vector3.ONE*.19
	body.add_child(model)
	return body

static func _specimen_part(parent: Node3D,label: String,at: Vector3,size: Vector3,finish: StringName) -> void:
	if not _specimen_meshes.has(size):
		var mesh := BoxMesh.new()
		mesh.size = size
		_specimen_meshes[size] = mesh
	_specimen_mesh_part(parent,label,at,_specimen_meshes[size],finish)

static func _specimen_round(parent:Node3D,label:String,at:Vector3,length:float,radius_a:float,radius_b:float,finish:StringName) -> MeshInstance3D:
	var key:=Vector3(length,radius_a,radius_b)
	if not _round_meshes.has(key):
		var mesh:=CylinderMesh.new()
		mesh.height=length
		mesh.top_radius=radius_a
		mesh.bottom_radius=radius_b
		mesh.radial_segments=32
		_round_meshes[key]=mesh
	var part:=_specimen_mesh_part(parent,label,at,_round_meshes[key],finish)
	part.rotation.z=PI*.5
	return part

static func _specimen_mesh_part(parent:Node3D,label:String,at:Vector3,mesh:Mesh,finish:StringName) -> MeshInstance3D:
	if not _specimen_finishes.has(finish):
		var mat := StandardMaterial3D.new()
		match finish:
			&"body":
				mat.albedo_color = Color("#d5a34f")
				mat.roughness = .24
				mat.metallic = .88
			&"bridge":
				mat.albedo_color = Color("#b57c44")
				mat.roughness = .31
				mat.metallic = .80
			&"rubber":
				mat.albedo_color = Color("#25292a")
				mat.roughness = .87
				mat.metallic = .0
			&"glass":
				# Purpose-made, readable optical coating, not clear window tint.
				mat.albedo_color = Color("#3f7583")
				mat.roughness = .17
				mat.metallic = .27
		_specimen_finishes[finish] = mat
	var part := MeshInstance3D.new()
	part.name = label
	part.mesh = mesh
	part.material_override = _specimen_finishes[finish]
	part.position = at
	part.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	parent.add_child(part)
	return part
