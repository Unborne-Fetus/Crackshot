extends RefCounted
## Smooth, weighted oval sections for padded gloves and textile sleeves.
## Each row is (local centre, half width, half depth); units are metres.
static func sweep(rows: Array, spokes: int=12,closed: bool=true) -> ArrayMesh:
	var vertices := PackedVector3Array()
	var normals := PackedVector3Array()
	var uvs := PackedVector2Array()
	var indices := PackedInt32Array()
	for i in rows.size():
		var center: Vector3 = rows[i][0]
		var span := Vector3(rows[mini(rows.size()-1,i+1)][0])-Vector3(rows[maxi(0,i-1)][0])
		var tangent := span.normalized()
		var width_axis := Vector3.RIGHT.slide(tangent).normalized()
		if width_axis.length_squared()<.25:
			width_axis = Vector3.FORWARD.slide(tangent).normalized()
		var depth_axis := tangent.cross(width_axis).normalized()
		var a := float(rows[i][1])
		var b := float(rows[i][2])
		for j in range(spokes+1):
			var theta := TAU*float(j)/spokes
			var x := cos(theta)
			var y := sin(theta)
			vertices.append(center+width_axis*(x*a)+depth_axis*(y*b))
			var normal := (width_axis*(x/maxf(a,.001))+depth_axis*(y/maxf(b,.001))).normalized()
			if i==0:
				normal = (normal*.36-tangent).normalized()
			elif i==rows.size()-1:
				normal = (normal*.36+tangent).normalized()
			normals.append(normal)
			uvs.append(Vector2(float(j)/spokes,float(i)/float(rows.size()-1)))
	var ring := spokes+1
	for i in range(rows.size()-1):
		for j in spokes:
			var a := i*ring+j
			var b := a+1
			var c := a+ring
			indices.append_array(PackedInt32Array([a,c,b,b,c,c+1]))
	# Cap glove cuffs at both ends. Joint rotation can otherwise expose
	# a hollow black hole where a padded sleeve should meet the hand.
	if closed and rows.size()>1:
		var start_cap := vertices.size()
		var start := Vector3(rows[0][0])
		vertices.append(start)
		normals.append((start-Vector3(rows[1][0])).normalized())
		uvs.append(Vector2(.5,0.0))
		var end_cap := vertices.size()
		var end := Vector3(rows[rows.size()-1][0])
		vertices.append(end)
		normals.append((end-Vector3(rows[rows.size()-2][0])).normalized())
		uvs.append(Vector2(.5,1.0))
		var last_ring := (rows.size()-1)*ring
		for j in spokes:
			indices.append_array(PackedInt32Array([start_cap,j,j+1,end_cap,last_ring+j+1,last_ring+j]))
	var data := []
	data.resize(Mesh.ARRAY_MAX)
	data[Mesh.ARRAY_VERTEX] = vertices
	data[Mesh.ARRAY_NORMAL] = normals
	data[Mesh.ARRAY_TEX_UV] = uvs
	data[Mesh.ARRAY_INDEX] = indices
	var result := ArrayMesh.new()
	result.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES,data)
	return result
