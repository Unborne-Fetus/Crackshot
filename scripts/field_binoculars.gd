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
	var radius := lens_radius(panel.size,ThemeDB.fallback_font)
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
	var caption := caption_layout(panel.size,radius,text,ThemeDB.fallback_font)
	if not caption.is_empty():
		panel.draw_string(ThemeDB.fallback_font,caption.position,caption.text,HORIZONTAL_ALIGNMENT_CENTER,caption.width,caption.font_size,edge)

## Preserve the authored lens radius unless it would consume the entire
## lower caption strip. Tiny viewports keep the lens instead of forcing
## a negative radius; the caption helper can omit an unusable hint.
static func lens_radius(viewport_size:Vector2,font:Font) -> float:
	var middle := viewport_size*.5
	var authored := maxf(0.0,minf(middle.x*.67,middle.y*.74))
	var reserved := font.get_height(10)+8.0
	var limit := middle.y-reserved
	return minf(authored,limit) if limit>=authored*.5 else authored

# Keep the observation hint inside the available strip below the lens.
# On compact windows preserve the magnification rather than truncate it.
static func caption_layout(viewport_size:Vector2,radius:float,full_text:String,font:Font) -> Dictionary:
	var width := floorf(viewport_size.x-16.0)
	var strip_height := viewport_size.y*.5-radius
	# Compact observation windows need smaller margins before the text
	# size is reduced; keep the original four-pixel margins at normal sizes.
	var padding := clampf(strip_height*.10,1.0,4.0)
	var available_height := strip_height-padding*2.0
	if width<=0.0 or available_height<8.0:
		return {}
	var candidates := [full_text,full_text.get_slice("   ",0)+"   "+full_text.get_slice("   ",1),full_text.get_slice("   ",1)]
	for candidate:String in candidates:
		for font_size:int in range(14,7,-1):
			var extent := font.get_string_size(candidate,HORIZONTAL_ALIGNMENT_LEFT,-1,font_size)
			if extent.x<=width and font.get_height(font_size)<=available_height:
				var baseline := viewport_size.y*.5+radius+padding+font.get_ascent(font_size)
				return {"position":Vector2(8.0,baseline),"text":candidate,"width":width,"font_size":font_size}
	return {}

static func _radius(ray: Vector2, split: float, radius: float) -> float:
	return absf(ray.x)*split+sqrt(maxf(0.0,radius*radius-split*split*ray.y*ray.y))

## A single specimen serves the gallery and the low-ready inspection view.
## Authored in museum metres with objectives facing local -X.
static var _specimen_meshes: Dictionary[Vector3, Mesh] = {}
static var _specimen_cylinders: Dictionary[Vector3, CylinderMesh] = {}
static var _specimen_rings: Dictionary[Vector4, ArrayMesh] = {}
static var _specimen_finishes: Dictionary[StringName, StandardMaterial3D] = {}

static func specimen_model() -> Node3D:
	var model := Node3D.new()
	model.name = "BinocularSpecimen"
	# Reintroduce the earlier rounded twin barrels, ringed ends and
	# central focus dial in the existing museum/held coordinate system.
	for side: float in [-1.,1.]:
		var suffix := "Left" if side<0.0 else "Right"
		var z := side*.27
		_specimen_round(model,"OpticsTube"+suffix,Vector3(0,0,z),Vector3(.185,.175,.84),&"body")
		_specimen_ring(model,"OpticsObjectiveRim"+suffix,Vector3(-.446,0,z),Vector4(.20,.20,.112,.152),&"band")
		_specimen_round(model,"OpticsFrontGlass"+suffix,Vector3(-.480,0,z),Vector3(.153,.153,.014),&"glass")
		_specimen_ring(model,"OpticsEyeCup"+suffix,Vector3(.445,0,z),Vector4(.185,.19,.11,.127),&"rubber")
		_specimen_round(model,"OpticsRearGlass"+suffix,Vector3(.478,0,z),Vector3(.128,.128,.014),&"glass")
		_specimen_round(model,"OpticsGrip"+suffix,Vector3(.10,0,z),Vector3(.192,.192,.12),&"rubber")
	_specimen_part(model,"OpticsBridge",Vector3(.06,.01,0),Vector3(.42,.20,.22),&"bridge")
	var dial := _specimen_round(model,"OpticsFocusDial",Vector3(.06,.147,0),Vector3(.105,.105,.09),&"band")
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

static func _specimen_material(finish:StringName) -> StandardMaterial3D:
	if not _specimen_finishes.has(finish):
		var mat := StandardMaterial3D.new()
		match finish:
			&"body":
				mat.albedo_color = Color("#c78b46")
				mat.roughness = .24
				mat.metallic = .88
			&"bridge":
				mat.albedo_color = Color("#a86639")
				mat.roughness = .29
				mat.metallic = .82
			&"band":
				mat.albedo_color = Color("#e6b36a")
				mat.roughness = .20
				mat.metallic = .86
			&"rubber":
				mat.albedo_color = Color("#202728")
				mat.roughness = .88
			&"glass":
				# Purpose-made optical coating, not clear window tint.
				mat.albedo_color = Color("#3f7583")
				mat.roughness = .17
				mat.metallic = .27
		_specimen_finishes[finish] = mat
	return _specimen_finishes[finish]

static func _specimen_mesh_part(parent:Node3D,label:String,at:Vector3,mesh:Mesh,finish:StringName) -> MeshInstance3D:
	var part := MeshInstance3D.new()
	part.name = label
	part.mesh = mesh
	part.material_override = _specimen_material(finish)
	part.position = at
	part.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	parent.add_child(part)
	return part

static func _specimen_part(parent:Node3D,label:String,at:Vector3,size:Vector3,finish:StringName) -> void:
	if not _specimen_meshes.has(size):
		var mesh := BoxMesh.new()
		mesh.size = size
		_specimen_meshes[size] = mesh
	_specimen_mesh_part(parent,label,at,_specimen_meshes[size],finish)

static func _specimen_round(parent:Node3D,label:String,at:Vector3,dimensions:Vector3,finish:StringName) -> MeshInstance3D:
	if not _specimen_cylinders.has(dimensions):
		var mesh := CylinderMesh.new()
		mesh.top_radius = dimensions.x
		mesh.bottom_radius = dimensions.y
		mesh.height = dimensions.z
		mesh.radial_segments = 24
		mesh.rings = 1
		_specimen_cylinders[dimensions] = mesh
	var part := _specimen_mesh_part(parent,label,at,_specimen_cylinders[dimensions],finish)
	part.rotation.z=-PI*.5
	return part

# A capped cylinder hides any lens recessed into it. Build a hollow ring
# with both shoulders and inner wall, sharing meshes across both views.
static func _specimen_ring(parent:Node3D,label:String,at:Vector3,dims:Vector4,finish:StringName) -> void:
	if not _specimen_rings.has(dims):
		var tool:=SurfaceTool.new()
		tool.begin(Mesh.PRIMITIVE_TRIANGLES)
		for i in 24:
			var a:=Vector3(cos(TAU*float(i)/24.0),0,sin(TAU*float(i)/24.0))
			var b:=Vector3(cos(TAU*float(i+1)/24.0),0,sin(TAU*float(i+1)/24.0))
			var top:=Vector3.UP*dims.z*.5
			var bottom:=-top
			var oa:=a*dims.x+top
			var ob:=b*dims.x+top
			var oc:=b*dims.y+bottom
			var od:=a*dims.y+bottom
			var ia:=a*dims.w+top
			var ib:=b*dims.w+top
			var ic:=b*dims.w+bottom
			var id:=a*dims.w+bottom
			var quads:Array = [[oa,ob,oc,od],[ib,ia,id,ic],[ob,oa,ia,ib],[od,oc,ic,id]]
			var taper:float=(dims.y-dims.x)/dims.z
			# Smooth the curved walls without blending normals across the
			# machined shoulders. The tapered eyecup uses its true slope.
			for face_index:int in quads.size():
				var quad:Array=quads[face_index]
				for j:int in [0,2,1,0,3,2]:
					var point:Vector3=quad[j]
					var radial:=Vector3(point.x,0,point.z).normalized()
					var normal:Vector3=Vector3.UP
					match face_index:
						0: normal=(radial+Vector3.UP*taper).normalized()
						1: normal=-radial
						3: normal=Vector3.DOWN
					tool.set_normal(normal)
					tool.add_vertex(point)
		_specimen_rings[dims]=tool.commit()
	var part:=_specimen_mesh_part(parent,label,at,_specimen_rings[dims],finish)
	part.rotation.z=-PI*.5
