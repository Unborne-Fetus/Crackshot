extends RefCounted
## Runtime refresh for changed and newly added exhibits not yet in the
## shipped mesh library. Merge into one vertex-colored, bounded static mesh.
## No actors or gameplay processes survive the temporary source.
const Scale := preload("res://scripts/workshop_display_scale.gd")
const TARGET := 500
static var _cache: Dictionary = {}
static var _recolored: Dictionary = {}
const Species := preload("res://scripts/basin_fauna_species.gd")

static func refresh_fauna_palette(mesh: Mesh,kind: int) -> Mesh:
	if not mesh is ArrayMesh or kind<Species.FIRST:
		return mesh
	if _recolored.has(kind):
		return _recolored[kind]
	var source_mesh := mesh as ArrayMesh
	var result := ArrayMesh.new()
	for surface in mesh.get_surface_count():
		var arrays: Array = mesh.surface_get_arrays(surface)
		var pigments: PackedColorArray = arrays[Mesh.ARRAY_COLOR] if arrays[Mesh.ARRAY_COLOR]!=null else PackedColorArray()
		for i in pigments.size():
			pigments[i]=Species.remap_baked_color(kind,pigments[i])
		if not pigments.is_empty():
			arrays[Mesh.ARRAY_COLOR]=pigments
		result.add_surface_from_arrays(source_mesh.surface_get_primitive_type(surface),arrays)
		result.surface_set_material(surface,mesh.surface_get_material(surface))
	for key: StringName in mesh.get_meta_list():
		result.set_meta(key,mesh.get_meta(key))
	result.set_meta(&"palette_revision",167)
	_recolored[kind]=result
	return result

static func build(factory: CanvasLayer,parent: Node3D,row: Dictionary) -> ArrayMesh:
	if _cache.has(row.id):
		return _cache[row.id]
	var source := Node3D.new()
	parent.add_child(source)
	factory._build_asset(source,row.source,row.variant)
	var bounds: AABB = factory._bounds(source,Transform3D.IDENTITY)
	if not bounds.has_volume():
		source.free()
		return null
	Scale.align(source,bounds)
	var points := PackedVector3Array()
	var colors := PackedColorArray()
	_collect(source,source.transform,points,colors)
	if row.id==&"base_turret":
		# Release temporary surface overrides while the donor meshes still exist.
		for piece: MeshInstance3D in source.find_children("*","MeshInstance3D",true,false):
			if piece.mesh!=null:
				for i in piece.mesh.get_surface_count():
					piece.set_surface_override_material(i,null)
	source.free()
	if points.is_empty():
		return null
	var lo := points[0]
	var hi := points[0]
	for point in points:
		lo=lo.min(point)
		hi=hi.max(point)
	var span := hi-lo
	var width := maxf(span.x,maxf(span.y,span.z))
	var arrays: Array = []
	for divisions in [32,26,22,18,15,12,9,7,5]:
		arrays=_cluster(points,colors,lo,width/float(divisions),divisions!=5)
		if arrays.is_empty():
			continue
		var indices: PackedInt32Array=arrays[Mesh.ARRAY_INDEX]
		if not indices.is_empty() and indices.size()<=TARGET*3:
			break
	if arrays.is_empty() or arrays[Mesh.ARRAY_INDEX].is_empty():
		return null
	var result:=ArrayMesh.new()
	result.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES,arrays)
	var paint:=StandardMaterial3D.new()
	paint.vertex_color_use_as_albedo=true
	paint.vertex_color_is_srgb=true
	paint.cull_mode=BaseMaterial3D.CULL_DISABLED
	paint.roughness=.85
	result.surface_set_material(0,paint)
	result.set_meta(&"source_visual_revision",197 if row.source in [&"canopy",&"understory"] else 194)
	result.set_meta(&"authored_size",bounds.size)
	result.set_meta(&"source_visual_size",span)
	_cache[row.id]=result
	return result

# Both offline and streamed exhibits must keep the same material identity.
# Shader-only materials otherwise turn into the generic blue-grey proxy.
static func surface_tint(material: Material) -> Color:
	if material!=null and material.has_meta(&"workshop_bake_tint"):
		return Color(material.get_meta(&"workshop_bake_tint"),1.0)
	if material is BaseMaterial3D:
		return Color(material.albedo_color,1.0)
	if material is ShaderMaterial and material.shader!=null:
		var shader_path: String = material.shader.resource_path
		if shader_path.ends_with("motorcycle_body_finish.gdshader"):
			var sugilite: Variant = material.get_shader_parameter(&"sugilite")
			return Color("#642077") if sugilite==null or bool(sugilite) else Color("#ad7555")
		if shader_path.ends_with("motorcycle_rosewood.gdshader"):
			return Color("#773729")
		if shader_path.ends_with("motorcycle_pyrite.gdshader"):
			return Color("#b6a06f")
		for channel in [&"pigment",&"base_tint",&"tint",&"base_color"]:
			var value: Variant = material.get_shader_parameter(channel)
			if value is Color:
				return Color(value,1.0)
	return Color("#879aa4")

static func _collect(node: Node3D,pose: Transform3D,points: PackedVector3Array,colors: PackedColorArray) -> void:
	if node is MeshInstance3D and node.mesh!=null and node.layers!=0 and node.is_visible_in_tree():
		for surface in node.mesh.get_surface_count():
			var arrays: Array=node.mesh.surface_get_arrays(surface)
			var vertices: PackedVector3Array=arrays[Mesh.ARRAY_VERTEX]
			var indices: PackedInt32Array=arrays[Mesh.ARRAY_INDEX] if arrays[Mesh.ARRAY_INDEX]!=null else PackedInt32Array()
			var vertex_colors: PackedColorArray=arrays[Mesh.ARRAY_COLOR] if arrays[Mesh.ARRAY_COLOR]!=null else PackedColorArray()
			var material: Material=node.get_active_material(surface)
			var tint := surface_tint(material)
			var count:=indices.size() if not indices.is_empty() else vertices.size()
			for i in count:
				var at:=indices[i] if not indices.is_empty() else i
				points.append(pose*vertices[at])
				colors.append(vertex_colors[at]*tint if vertex_colors.size()==vertices.size() else tint)
	for child in node.get_children():
		if child is Node3D and child.is_visible_in_tree():
			_collect(child,pose*child.transform,points,colors)

static func _cluster(source: PackedVector3Array,colors: PackedColorArray,origin: Vector3,step: float,enforce_budget: bool) -> Array:
	var lookup := {}
	var positions := PackedVector3Array()
	var paints := PackedColorArray()
	var normals := PackedVector3Array()
	var count := PackedInt32Array()
	var indices := PackedInt32Array()
	var triangles := {}
	var vertices := Vector3i.ZERO
	var voxel_size := maxf(step,.000001)
	for i in source.size():
		var key := Vector3i((source[i]-origin)/voxel_size)
		var id: int = lookup.get(key,-1)
		if id<0:
			id=positions.size()
			lookup[key]=id
			positions.append(source[i])
			paints.append(colors[i])
			normals.append(Vector3.ZERO)
			count.append(1)
		else:
			positions[id]+=source[i]
			paints[id]+=colors[i]
			count[id]+=1
		vertices[i%3]=id
		if i%3!=2 or vertices.x==vertices.y or vertices.y==vertices.z or vertices.x==vertices.z:
			continue
		var lo:=mini(vertices.x,mini(vertices.y,vertices.z))
		var hi:=maxi(vertices.x,maxi(vertices.y,vertices.z))
		var tri_hash:=Vector3i(lo,vertices.x+vertices.y+vertices.z-lo-hi,hi)
		if triangles.has(tri_hash):
			continue
		triangles[tri_hash]=true
		indices.append(vertices.x)
		indices.append(vertices.y)
		indices.append(vertices.z)
		# Unique triangles can only accumulate at this resolution. Once
		# rejected, this pass cannot recover or supply the chosen geometry.
		# The coarsest pass retains the original unbounded fallback.
		if enforce_budget and indices.size()>TARGET*3:
			return []
	for i in positions.size():
		positions[i]/=float(count[i])
		paints[i]/=float(count[i])
	for i in range(0,indices.size(),3):
		var a:=indices[i]
		var b:=indices[i+1]
		var c:=indices[i+2]
		var normal: Vector3=(positions[c]-positions[a]).cross(positions[b]-positions[a])
		normals[a]+=normal
		normals[b]+=normal
		normals[c]+=normal
	for i in normals.size():
		normals[i]=normals[i].normalized() if normals[i].length_squared()>.00000001 else Vector3.UP
	var arrays: Array=[]
	arrays.resize(Mesh.ARRAY_MAX)
	arrays[Mesh.ARRAY_VERTEX]=positions
	arrays[Mesh.ARRAY_NORMAL]=normals
	arrays[Mesh.ARRAY_COLOR]=paints
	arrays[Mesh.ARRAY_INDEX]=indices
	return arrays
