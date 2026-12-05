extends SceneTree
## Bake far-view geometry from actual production preview meshes, not boxes
## drawn by hand. Run with Godot: --headless --path . -s tools/bake_workshop_models.gd
const Gallery := preload("res://scripts/workshop_model_gallery.gd")
const Scale := preload("res://scripts/workshop_display_scale.gd")
const OUTPUT := "res://assets/workshop_specimens.res"
const TARGET_TRIANGLES := 520
var _material: StandardMaterial3D

func _initialize() -> void:
	call_deferred("_run")

func _run() -> void:
	_material = StandardMaterial3D.new()
	_material.vertex_color_use_as_albedo = true
	_material.cull_mode = BaseMaterial3D.CULL_DISABLED
	_material.roughness = .88
	var factory := Gallery.new()
	factory._build_catalog()
	var camera := Camera3D.new()
	root.add_child(camera)
	factory._camera = camera
	var library := MeshLibrary.new()
	var total := 0
	for i in factory.catalog.size():
		var row: Dictionary = factory.catalog[i]
		var content := Node3D.new()
		root.add_child(content)
		factory._build_asset(content,row.source,row.variant)
		var bounds := factory._bounds(content,Transform3D.IDENTITY)
		if not bounds.has_volume():
			push_error("No source size for "+row.id)
			quit(1)
			return
		Scale.align(content,bounds)
		var coordinates := PackedVector3Array()
		var colors := PackedColorArray()
		_collect(content,content.transform,coordinates,colors)
		var mesh := _build_mesh(coordinates,colors)
		if mesh.get_surface_count()!=1:
			push_error("No preview geometry for "+row.id)
			quit(1)
			return
		library.create_item(i)
		library.set_item_name(i,row.id)
		library.set_item_mesh(i,mesh)
		# This metadata drives labels and plinths from the exact authored size.
		mesh.set_meta(&"authored_size",bounds.size)
		var triangles := int(mesh.surface_get_array_index_len(0)/3.0)
		total += triangles
		print("WORKSHOP BAKE ",row.id," ",coordinates.size()/3.0,"→",triangles," ",bounds.size)
		content.free()
	var saved := ResourceSaver.save(library,OUTPUT,ResourceSaver.FLAG_COMPRESS)
	print("WORKSHOP BAKE TOTAL ",factory.catalog.size()," models ",total," triangles")
	factory.free()
	quit(int(saved!=OK))

func _collect(node: Node3D,pose: Transform3D,points: PackedVector3Array,colors: PackedColorArray) -> void:
	if node is MeshInstance3D and node.mesh!=null:
		for surface in node.mesh.get_surface_count():
			var arrays: Array = node.mesh.surface_get_arrays(surface)
			var vertices: PackedVector3Array = arrays[Mesh.ARRAY_VERTEX]
			vertices = _skin_vertices(node,arrays,vertices)
			var indices: PackedInt32Array = arrays[Mesh.ARRAY_INDEX] if arrays[Mesh.ARRAY_INDEX]!=null else PackedInt32Array()
			var vertex_colors: PackedColorArray = arrays[Mesh.ARRAY_COLOR] if arrays[Mesh.ARRAY_COLOR]!=null else PackedColorArray()
			var material: Material = node.get_active_material(surface)
			var tint := _tint(material)
			var count := indices.size() if not indices.is_empty() else vertices.size()
			for i in count:
				var at := indices[i] if not indices.is_empty() else i
				points.append(pose*vertices[at])
				colors.append(vertex_colors[at]*tint if vertex_colors.size()==vertices.size() else tint)
	for child in node.get_children():
		if child is Node3D and child.is_visible_in_tree():
			_collect(child,pose*child.transform,points,colors)

func _skin_vertices(node: MeshInstance3D,arrays: Array,source: PackedVector3Array) -> PackedVector3Array:
	if node.skin==null or arrays[Mesh.ARRAY_BONES]==null or arrays[Mesh.ARRAY_WEIGHTS]==null:
		return source
	var skeleton := node.get_node_or_null(node.skeleton) as Skeleton3D
	if skeleton==null:
		return source
	var bones: PackedInt32Array = arrays[Mesh.ARRAY_BONES]
	var weights: PackedFloat32Array = arrays[Mesh.ARRAY_WEIGHTS]
	var stride := int(float(bones.size())/source.size())
	if stride not in [4,8] or weights.size()!=bones.size():
		return source
	var poses: Array[Transform3D] = []
	for bind in node.skin.get_bind_count():
		var bone := node.skin.get_bind_bone(bind)
		if bone<0:
			bone = skeleton.find_bone(node.skin.get_bind_name(bind))
		poses.append(skeleton.get_bone_global_pose(bone)*node.skin.get_bind_pose(bind) if bone>=0 else Transform3D.IDENTITY)
	var vertices := PackedVector3Array()
	vertices.resize(source.size())
	for vertex in source.size():
		var sum := Vector3.ZERO
		var weight_sum := 0.0
		for i in stride:
			var index := vertex*stride+i
			if weights[index]>0.0 and bones[index]>=0 and bones[index]<poses.size():
				sum += (poses[bones[index]]*source[vertex])*weights[index]
				weight_sum += weights[index]
		vertices[vertex] = sum/weight_sum if weight_sum>.0001 else source[vertex]
	return vertices

func _tint(material: Material) -> Color:
	if material is BaseMaterial3D:
		return Color(material.albedo_color,1.0)
	if material is ShaderMaterial:
		var shader_path: String = material.shader.resource_path
		if shader_path.ends_with("motorcycle_body_finish.gdshader"):
			return Color("#642077") if material.get_shader_parameter(&"sugilite") else Color("#ad7555")
		if shader_path.ends_with("motorcycle_rosewood.gdshader"):
			return Color("#773729")
		if shader_path.ends_with("motorcycle_pyrite.gdshader"):
			return Color("#b6a06f")
		for channel in [&"pigment",&"base_tint",&"tint",&"base_color"]:
			var value: Variant = material.get_shader_parameter(channel)
			if value is Color:
				return Color(value,1.0)
	return Color("#879aa4")

func _build_mesh(source: PackedVector3Array,colors: PackedColorArray) -> ArrayMesh:
	# Weld onto a grid, average the original positions/colors in each cell,
	# and reject each collapsed or duplicate triangle. Thin but distinct
	# parts on grid boundaries may survive; retain the nearest usable level.
	var lo := source[0]
	var hi := lo
	for point in source:
		lo = lo.min(point)
		hi = hi.max(point)
	var extent := hi-lo
	var width := maxf(extent.x,maxf(extent.y,extent.z))
	var best: Array = []
	for divisions in [44,37,31,26,22,18,15,13,11,9,7,5]:
		best = _cluster(source,colors,lo,width/float(divisions))
		var indices: PackedInt32Array = best[Mesh.ARRAY_INDEX]
		if indices.size()<=TARGET_TRIANGLES*3 and not indices.is_empty():
			break
	var mesh := ArrayMesh.new()
	if not best.is_empty() and not best[Mesh.ARRAY_INDEX].is_empty():
		mesh.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES,best,[],{},Mesh.ARRAY_FLAG_COMPRESS_ATTRIBUTES)
		mesh.surface_set_material(0,_material)
		mesh.set_meta(&"source_visual_size",extent)
	return mesh

func _cluster(source: PackedVector3Array,colors: PackedColorArray,origin: Vector3,step: float) -> Array:
	var lookup := {}
	var positions := PackedVector3Array()
	var paints := PackedColorArray()
	var normals := PackedVector3Array()
	var count := PackedInt32Array()
	var indices := PackedInt32Array()
	var triangles := {}
	var vertices := Vector3i.ZERO
	for i in source.size():
		var key := Vector3i((source[i]-origin)/maxf(step,.000001))
		var id: int = lookup.get(key,-1)
		if id<0:
			id = positions.size()
			lookup[key] = id
			positions.append(source[i])
			paints.append(colors[i])
			normals.append(Vector3.ZERO)
			count.append(1)
		else:
			positions[id] += source[i]
			paints[id] += colors[i]
			count[id] += 1
		vertices[i%3] = id
		if i%3!=2 or vertices.x==vertices.y or vertices.y==vertices.z or vertices.x==vertices.z:
			continue
		var lo := mini(vertices.x,mini(vertices.y,vertices.z))
		var hi := maxi(vertices.x,maxi(vertices.y,vertices.z))
		var tri_hash := Vector3i(lo,vertices.x+vertices.y+vertices.z-lo-hi,hi)
		if triangles.has(tri_hash):
			continue
		triangles[tri_hash] = true
		indices.append(vertices.x)
		indices.append(vertices.y)
		indices.append(vertices.z)
	for i in positions.size():
		positions[i] /= float(count[i])
		paints[i] /= float(count[i])
	for i in range(0,indices.size(),3):
		var a := indices[i]
		var b := indices[i+1]
		var c := indices[i+2]
		var normal := (positions[c]-positions[a]).cross(positions[b]-positions[a])
		normals[a] += normal
		normals[b] += normal
		normals[c] += normal
	for i in normals.size():
		normals[i] = normals[i].normalized() if normals[i].length_squared()>.00000001 else Vector3.UP
	var arrays := []
	arrays.resize(Mesh.ARRAY_MAX)
	arrays[Mesh.ARRAY_VERTEX] = positions
	arrays[Mesh.ARRAY_NORMAL] = normals
	arrays[Mesh.ARRAY_COLOR] = paints
	arrays[Mesh.ARRAY_INDEX] = indices
	return arrays
