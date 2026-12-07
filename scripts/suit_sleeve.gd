extends MeshInstance3D
## One continuous fabric surface per arm. Old links persist as contact
## probes for animation/diagnostics; they no longer draw long capped tubes.
const Fabric := preload("res://shaders/suit_sleeve.gdshader")
const SoftLimb := preload("res://scripts/soft_limb_mesh.gd")
const CLOTH := Color("#343d3a")
const SLICES := 18
const SIDES := 14
static var template: Mesh
static var textile: ImageTexture
var _fabric: ShaderMaterial
var _shoulder := Vector3.ZERO
var _upper := Vector3.ZERO
var _lower := Vector3.ZERO
var _wrist := Vector3.ZERO
var _width := 0.070

func _ready() -> void:
	if template==null:
		var rows := []
		for i in range(SLICES+1):
			rows.append([Vector3(0,0,float(i)/SLICES),.04,.04])
		template = SoftLimb.sweep(rows,SIDES,false)
	mesh = template
	if textile==null:
		textile = _weave()
	_fabric = ShaderMaterial.new()
	_fabric.shader = Fabric
	_fabric.set_shader_parameter("cloth_color",CLOTH)
	_fabric.set_shader_parameter("fabric_pattern",textile)
	material_override = _fabric
	custom_aabb = AABB(Vector3(-1.9,-1.55,-2.4),Vector3(3.8,2.5,2.6))
	cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	hide()

func pose(shoulder: Vector3,upper: Vector3,lower: Vector3,wrist: Vector3,width: float) -> void:
	_shoulder = shoulder
	_upper = upper
	_lower = lower
	_wrist = wrist
	_width = width
	_fabric.set_shader_parameter("shoulder",_shoulder)
	_fabric.set_shader_parameter("upper",_upper)
	_fabric.set_shader_parameter("lower",_lower)
	_fabric.set_shader_parameter("wrist",_wrist)
	_fabric.set_shader_parameter("body_width",_width)
	show()

func endpoints() -> PackedVector3Array:
	return PackedVector3Array([_shoulder,_upper,_lower,_wrist])

## glTF export cannot represent this shader deformation. Freeze the exact
## centerline, radii and surface for reproducible offline silhouette views.
func freeze_for_preview() -> MeshInstance3D:
	var data: Array = template.surface_get_arrays(0)
	var uv: PackedVector2Array = data[Mesh.ARRAY_TEX_UV]
	var vertices := PackedVector3Array()
	var normals := PackedVector3Array()
	var chord := _wrist-_shoulder
	var direction := chord.normalized() if chord.length()>.00001 else Vector3.BACK
	for coord: Vector2 in uv:
		var t := coord.y
		var q := 1.0-t
		var center := q*q*q*_shoulder+3.0*q*q*t*_upper+3.0*q*t*t*_lower+t*t*t*_wrist
		var derivative := q*q*(_upper-_shoulder)+2.0*q*t*(_lower-_upper)+t*t*(_wrist-_lower)
		var tangent := derivative.normalized() if derivative.length()>.00001 else direction
		var ref := Vector3.UP if absf(direction.x)>.73 else Vector3.RIGHT
		var projected := ref.slide(tangent)
		if projected.length()<.001:
			ref = Vector3.RIGHT if absf(tangent.x)<.73 else Vector3.UP
			projected = ref.slide(tangent)
		var width_axis := projected.normalized()
		var depth_axis := tangent.cross(width_axis).normalized()
		var circle := Vector2(cos(coord.x*TAU),sin(coord.x*TAU))
		var width := lerpf(_width,.027,t*t)-.008*sin(t*TAU)*sin(t*PI)+.009*exp(-45.0*(t-.61)*(t-.61))
		var depth := width*lerpf(.89,.76,t)
		var fold := 1.0+sin(t*28.0+circle.x*1.9)*.037*q+sin(t*52.0+circle.y*1.8)*.030*exp(-27.0*pow(t-.70,2.0))
		vertices.append(center+fold*(width_axis*(width*circle.x)+depth_axis*(depth*circle.y)))
		normals.append((width_axis*(circle.x/width)+depth_axis*(circle.y/depth)).normalized())
	data[Mesh.ARRAY_VERTEX] = vertices
	data[Mesh.ARRAY_NORMAL] = normals
	var frozen := ArrayMesh.new()
	frozen.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES,data)
	var snapshot := MeshInstance3D.new()
	snapshot.name = name
	snapshot.mesh = frozen
	var paint := StandardMaterial3D.new()
	paint.albedo_color = CLOTH
	paint.albedo_texture = textile
	paint.roughness = .91
	paint.metallic_specular = .23
	paint.cull_mode = BaseMaterial3D.CULL_DISABLED
	snapshot.material_override = paint
	return snapshot

static func _weave() -> ImageTexture:
	var image := Image.create(256,192,false,Image.FORMAT_RGB8)
	for y in image.get_height():
		var t := float(y)/191.0
		for x in image.get_width():
			var around := float(x)/255.0
			var weave := sin(float(x+y)*2.3)*sin(float(x-y)*1.87)
			var edge := minf(absf(around-.177),absf(around-.648))
			var ditch := 1.0-smoothstep(.005,.013,edge)
			var thread := (1.0-smoothstep(.001,.006,absf(edge-.016)))*smoothstep(-.45,.22,sin(t*259.0))
			var crease := .055*sin(t*48.0+sin(around*TAU)*1.75)*exp(-19.0*pow(t-.70,2.0))
			var panel := .06*smoothstep(.19,.245,around)*(1.0-smoothstep(.59,.64,around))
			var value := clampf(.88+weave*.05+crease+panel-ditch*.17+thread*.17,0.0,1.0)
			image.set_pixel(x,y,Color(value,value,value))
	image.generate_mipmaps()
	return ImageTexture.create_from_image(image)
