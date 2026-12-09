extends RefCounted
## Shared, low-cost game impact meshes. No physics or light nodes.
const MARK_CAP := 72
var _chips: ArrayMesh
var _streak: CylinderMesh
var _wisp: QuadMesh
var _wisp_mask: ImageTexture
var _mark: ArrayMesh
var _mark_material: StandardMaterial3D

static func pose(at: Vector3, normal: Vector3, size: float) -> Transform3D:
	var outward := normal.normalized() if normal.is_finite() and normal.length_squared()>.01 else Vector3.UP
	return Transform3D(Basis(Quaternion(Vector3.UP,outward)).scaled(Vector3.ONE*size),at+outward*.004)

func chips(tint: Color) -> MeshInstance3D:
	if _chips==null:
		var tris := SurfaceTool.new()
		tris.begin(Mesh.PRIMITIVE_TRIANGLES)
		for i in 5:
			var angle := .27+TAU*float(i)/5.0
			var ray := Vector3(cos(angle),0,sin(angle))
			var side := ray.cross(Vector3.UP)*.13
			var tip := ray*(.72+float(i%3)*.14)+Vector3.UP*(.27+float(i%2)*.45)
			tris.add_vertex(ray*.19+Vector3.UP*.05+side)
			tris.add_vertex(ray*.19+Vector3.UP*.05-side)
			tris.add_vertex(tip)
		_chips = tris.commit()
	var mat := StandardMaterial3D.new()
	mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	mat.cull_mode = BaseMaterial3D.CULL_DISABLED
	mat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	mat.albedo_color = Color(tint.lerp(Color("#9d6547"),.50),.68)
	return _instance(&"ProjectileImpactChips",_chips,mat)

func streak() -> MeshInstance3D:
	if _streak==null:
		_streak = CylinderMesh.new()
		_streak.height = 1.0
		_streak.top_radius = .030
		_streak.bottom_radius = .005
		_streak.radial_segments = 4
		_streak.rings = 0
	var mat := StandardMaterial3D.new()
	mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	mat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	mat.albedo_color = Color("#ffe3bcdb")
	return _instance(&"KineticStreak",_streak,mat)

# A feathered cosmetic sprite instead of a lit sphere. A single shared
# mask and quad serve every short-lived puff on desktop and WebGL.
func wisp(width: float) -> MeshInstance3D:
	if _wisp==null:
		_wisp = QuadMesh.new()
		_wisp.size = Vector2(1.0,1.0)
		var mask := Image.create_empty(48,48,false,Image.FORMAT_RGBA8)
		for y in mask.get_height():
			for x in mask.get_width():
				var p := Vector2(x,y)/47.0*2.0-Vector2.ONE
				var a := maxf(0.0,1.0-Vector2(p.x*1.16,p.y+.30).length()/.68)
				var b := maxf(0.0,1.0-Vector2(p.x-.18,p.y-.10).length()/.67)
				var c := maxf(0.0,1.0-Vector2(p.x+.20,p.y-.22).length()/.56)
				var edge := 1.0-smoothstep(.70,1.0,maxf(absf(p.x),absf(p.y)))
				var alpha := minf(1.0,(a*.92+b*.67+c*.48)*1.33)*edge
				mask.set_pixel(x,y,Color(1,1,1,alpha))
		_wisp_mask = ImageTexture.create_from_image(mask)
	var mat := StandardMaterial3D.new()
	mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	mat.billboard_mode = BaseMaterial3D.BILLBOARD_ENABLED
	mat.billboard_keep_scale = true
	mat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	mat.albedo_texture = _wisp_mask
	mat.albedo_color = Color("#d7c9b753")
	var fx := _instance(&"FeatheredShotWisp",_wisp,mat)
	fx.scale = Vector3.ONE*width
	return fx


func mark() -> MeshInstance3D:
	if _mark==null:
		var tris := SurfaceTool.new()
		tris.begin(Mesh.PRIMITIVE_TRIANGLES)
		for i in 8:
			tris.add_vertex(Vector3.ZERO)
			tris.add_vertex(_rim(i))
			tris.add_vertex(_rim(i+1))
		_mark = tris.commit()
		_mark_material = StandardMaterial3D.new()
		_mark_material.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
		_mark_material.cull_mode = BaseMaterial3D.CULL_DISABLED
		_mark_material.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
		_mark_material.albedo_color = Color("#241812c8")
	return _instance(&"ScuffedImpactMark",_mark,_mark_material)

func _rim(i: int) -> Vector3:
	var angle := TAU*float(i)/8.0
	var r := float([1.0,.78,1.03,.88,1.08,.86,.99,.75][posmod(i,8)])
	return Vector3(cos(angle),0,sin(angle))*r

func _instance(label: StringName, mesh: Mesh, mat: Material) -> MeshInstance3D:
	var node := MeshInstance3D.new()
	node.name = label
	node.mesh = mesh
	node.material_override = mat
	node.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	return node
