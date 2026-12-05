extends RefCounted
## Combines weighted garment sections and pose-driven detail islands into
## one ArrayMesh. Material surfaces keep their original authored textures.
var _groups: Dictionary = {}

func add(mesh: Mesh, material: Material, at: Transform3D, primary: int, secondary: int = -1,
		blend_axis := Vector3.ZERO, blend_begin := 0.0, blend_end := 1.0,
		chain := PackedInt32Array()) -> void:
	for surface in mesh.get_surface_count():
		var paint := material if material!=null else mesh.surface_get_material(surface)
		if not _groups.has(paint):
			_groups[paint] = {"v": PackedVector3Array(), "n": PackedVector3Array(),
				"uv": PackedVector2Array(), "i": PackedInt32Array(),
				"b": PackedInt32Array(),"w": PackedFloat32Array()}
		var group: Dictionary = _groups[paint]
		var src := mesh.surface_get_arrays(surface)
		var vs: PackedVector3Array = src[Mesh.ARRAY_VERTEX]
		var normals: PackedVector3Array = src[Mesh.ARRAY_NORMAL] if src[Mesh.ARRAY_NORMAL]!=null else PackedVector3Array()
		var tex: PackedVector2Array = src[Mesh.ARRAY_TEX_UV] if src[Mesh.ARRAY_TEX_UV]!=null else PackedVector2Array()
		var indices: PackedInt32Array = src[Mesh.ARRAY_INDEX] if src[Mesh.ARRAY_INDEX]!=null else PackedInt32Array()
		var offset: int = group.v.size()
		var normal_basis := at.basis.inverse().transposed()
		for j in vs.size():
			group.v.append(at*vs[j])
			group.n.append((normal_basis*(normals[j] if j<normals.size() else Vector3.UP)).normalized())
			group.uv.append(tex[j] if j<tex.size() else Vector2.ZERO)
			var p := primary
			var q := secondary if secondary>=0 else primary
			var projected := vs[j].dot(blend_axis)
			var t := smoothstep(blend_begin,blend_end,projected) if secondary>=0 else 0.0
			if chain.size()>1:
				var sweep := clampf(inverse_lerp(blend_begin,blend_end,projected),0.0,1.0)*float(chain.size()-1)
				var low := mini(floori(sweep),chain.size()-2)
				p = chain[low]
				q = chain[low+1]
				t = sweep-float(low)
			group.b.append_array(PackedInt32Array([p,q,0,0]))
			group.w.append_array(PackedFloat32Array([1.0-t,t,0.0,0.0]))
		if indices.is_empty():
			for j in vs.size():
				group.i.append(offset+j)
		else:
			for j in indices:
				group.i.append(offset+j)
		_groups[paint] = group

func finish() -> ArrayMesh:
	var result := ArrayMesh.new()
	for paint: Material in _groups:
		var group: Dictionary = _groups[paint]
		if group.v.is_empty():
			continue
		var out := []
		out.resize(Mesh.ARRAY_MAX)
		out[Mesh.ARRAY_VERTEX] = group.v
		out[Mesh.ARRAY_NORMAL] = group.n
		out[Mesh.ARRAY_TEX_UV] = group.uv
		out[Mesh.ARRAY_INDEX] = group.i
		out[Mesh.ARRAY_BONES] = group.b
		out[Mesh.ARRAY_WEIGHTS] = group.w
		result.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES,out)
		result.surface_set_material(result.get_surface_count()-1,paint)
	return result
