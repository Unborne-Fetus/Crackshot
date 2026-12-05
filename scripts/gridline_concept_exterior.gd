extends RefCounted
## Fully closed game-only presentation shell; original handling and effects are unchanged.
const BASE_ATLAS := preload("res://art/gridline/BasePaint.tres")
const SUPER_ATLAS := preload("res://art/gridline/SuperPaint.tres")
const PAINT := preload("res://shaders/gridline_concept_paint.gdshader")
const CASE := [[112,43],[155,41],[155,36],[369,34],[383,38],[404,28],[839,29],[864,39],[889,54],[904,76],[905,99],[900,124],[890,124],[879,114],[727,112],[698,112],[656,133],[648,140],[623,143],[577,141],[552,142],[526,167],[520,168],[500,143],[480,126],[415,125],[406,139],[399,161],[397,166],[296,183],[289,178],[241,183],[217,205],[207,223],[198,231],[132,236],[119,230],[109,206],[99,152],[92,103],[91,71],[98,53]]
const PAD := [[101,49],[112,45],[117,52],[112,76],[116,105],[123,150],[134,214],[139,230],[136,236],[126,236],[119,231],[109,208],[99,156],[93,115],[90,87],[90,67],[94,55]]
const NOSE := [[900,74],[914,72],[921,68],[934,67],[970,70],[979,74],[982,79],[981,90],[977,98],[945,99],[924,97],[912,93],[900,94]]
const GRIP := [[496,130],[546,135],[558,141],[554,154],[549,166],[548,183],[540,202],[534,225],[530,248],[526,268],[516,272],[502,269],[467,256],[469,248],[476,220],[479,202],[486,183],[492,164],[499,145]]
const FEED := [[298,181],[335,173],[372,165],[386,167],[388,187],[389,207],[393,228],[397,250],[404,274],[410,293],[401,303],[372,312],[331,318],[323,312],[320,296],[316,273],[311,246],[307,222],[304,200]]
const REAR := [[132,163],[179,112],[235,111],[302,112],[343,112],[326,134],[303,151],[259,160],[238,168],[224,181],[205,208],[187,223],[135,222]]
const FRONT := [[618,83],[628,75],[656,74],[679,74],[671,87],[659,96],[660,109],[648,123],[635,113],[629,99]]
const GUARD_OUT := [[552,135],[618,136],[635,140],[633,159],[625,180],[613,186],[559,193],[543,184],[541,171],[546,151]]
const GUARD_IN := [[561,144],[615,144],[627,144],[624,160],[618,175],[608,179],[560,184],[549,179],[550,168],[557,154]]
const TANK := [[684,111],[722,108],[758,111],[796,112],[812,116],[813,124],[807,132],[799,143],[799,153],[806,165],[803,183],[791,214],[781,230],[769,241],[745,245],[674,246],[659,244],[646,236],[639,222],[638,210],[645,188],[655,165],[668,143]]

static var _mesh: Array[Mesh] = []
static var _atlas: Array[ImageTexture] = []

static func install(rig: Dictionary) -> void:
	if rig.has("concept_base"):
		return
	_warm()
	var chassis: Node3D=rig.chassis
	# Existing moving mounts remain intact for pose, muzzle and liquid simulation.
	# Only their replaced surface meshes are culled. The reward mount is a sibling.
	for part: Node in chassis.find_children("*","GeometryInstance3D",true,false):
		part.layers=0
	for idx in 2:
		var piece:=MeshInstance3D.new()
		piece.name="GridlineConceptSuper" if idx else "GridlineConceptBase"
		piece.mesh=_mesh[idx]
		piece.cast_shadow=GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		var skin:=ShaderMaterial.new()
		skin.shader=PAINT
		skin.set_meta(&"workshop_bake_tint",Color("#aa8864"))
		skin.set_shader_parameter(&"concept_paint",_atlas[idx])
		skin.set_shader_parameter(&"super_shell",idx==1)
		piece.set_surface_override_material(0,skin)
		chassis.add_child(piece)
		rig["concept_super" if idx else "concept_base"]=piece
	show_form(rig,0.0,false)

static func show_form(rig: Dictionary, form:float,rewarded:bool) -> void:
	if not rig.has("concept_base"):
		return
	var converted:=form>=.64
	rig.concept_base.visible=not converted and not rewarded
	rig.concept_super.visible=converted and not rewarded

static func update_liquid(rig: Dictionary, fill:float,tilt:Vector2) -> void:
	if not rig.has("concept_base"):
		return
	for part: MeshInstance3D in [rig.concept_base,rig.concept_super]:
		var mat: ShaderMaterial=part.get_surface_override_material(0)
		mat.set_shader_parameter(&"reservoir",clampf(fill,0.0,1.0))
		mat.set_shader_parameter(&"fluid_tilt",tilt)

static func _warm() -> void:
	if not _mesh.is_empty():
		return
	for atlas in [BASE_ATLAS,SUPER_ATLAS]:
		var im:=Image.new()
		var code:=im.load_webp_from_buffer(atlas.bytes())
		if code!=OK:
			push_error("Gridline preview paint failed to load")
			im=Image.create_empty(4,4,false,Image.FORMAT_RGB8)
			im.fill(Color("#9e8263"))
		im.generate_mipmaps()
		_atlas.append(ImageTexture.create_from_image(im))
	for mode in 2:
		var faces:=SurfaceTool.new()
		faces.begin(Mesh.PRIMITIVE_TRIANGLES)
		var sides:=SurfaceTool.new()
		sides.begin(Mesh.PRIMITIVE_TRIANGLES)
		for pair: Array in [[CASE,.064],[PAD,.075],[NOSE,.034],[GRIP,.039],[FEED,.047],[REAR,.068],[FRONT,.069]]:
			_draw(faces,sides,pair[0],pair[1])
		_draw(faces,sides,GUARD_OUT,.031,GUARD_IN)
		if mode==1:
			_draw(faces,sides,TANK,.049)
		faces.generate_normals()
		var mesh:=faces.commit()
		sides.generate_normals()
		sides.commit(mesh)
		var edge:=StandardMaterial3D.new()
		edge.albedo_color=Color("#605041")
		edge.roughness=.51
		edge.metallic=.30
		edge.cull_mode=BaseMaterial3D.CULL_DISABLED
		mesh.surface_set_material(1,edge)
		_mesh.append(mesh)

static func _flat(a:Array)->PackedVector2Array:
	var p:=PackedVector2Array()
	for q: Array in a:
		p.append(Vector2(q[0],q[1]))
	return p

static func _draw(faces: SurfaceTool,sides:SurfaceTool,outline:Array,half:float,cutout:Array=[]) -> void:
	var out:=_flat(outline)
	var inner:=_flat(cutout)
	var idx:=Geometry2D.triangulate_polygon(out)
	for sign:float in [-1.0,1.0]:
		var x:=half*sign
		if inner.is_empty():
			for j in range(0,idx.size(),3):
				_tri(faces,out[idx[j]],out[idx[j+1]],out[idx[j+2]],x,sign)
		else:
			for j in out.size():
				var k:=(j+1)%out.size()
				_tri(faces,out[j],out[k],inner[k],x,sign)
				_tri(faces,out[j],inner[k],inner[j],x,sign)
	for p: PackedVector2Array in [out,inner]:
		for j in p.size():
			var u:=p[j]
			var v:=p[(j+1)%p.size()]
			_put(sides,u,-half); _put(sides,u,half); _put(sides,v,half)
			_put(sides,u,-half); _put(sides,v,half); _put(sides,v,-half)

static func _tri(faces:SurfaceTool,a:Vector2,b:Vector2,c:Vector2,x:float,sign:float)->void:
	var reverse:bool=(b-a).cross(c-a)*sign>0.0
	_put(faces,a,x)
	_put(faces,c if reverse else b,x)
	_put(faces,b if reverse else c,x)

static func _put(surface:SurfaceTool,p:Vector2,x:float)->void:
	surface.set_uv(Vector2((p.x-75.0)/917.0,(p.y-22.0)/304.0))
	surface.add_vertex(Vector3(x,(155.0-p.y)/730.0,-(p.x-537.0)/720.0))
