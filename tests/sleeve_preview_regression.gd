extends RefCounted
const Sleeve := preload("res://scripts/suit_sleeve.gd")

static func check_preview(parent: Node,check: Callable) -> void:
	var sleeve := Sleeve.new()
	parent.add_child(sleeve)
	var template_data: Array = sleeve.mesh.surface_get_arrays(0)
	var template_vertices: PackedVector3Array = template_data[Mesh.ARRAY_VERTEX]
	for pose: Array in [
		[Vector3.ZERO,Vector3.RIGHT*.2,Vector3(0,.2,.3),Vector3(0,.2,.6)],
		[Vector3.ZERO,Vector3.ZERO,Vector3(0,.2,.3),Vector3(0,.2,.3)],
		[Vector3.ZERO,Vector3.UP*.2,Vector3(.3,.2,0),Vector3(.6,0,0)],
		[Vector3.ZERO,Vector3.ZERO,Vector3.ZERO,Vector3.ZERO]]:
		sleeve.pose(pose[0],pose[1],pose[2],pose[3],.073)
		var frozen := sleeve.freeze_for_preview()
		var data: Array = frozen.mesh.surface_get_arrays(0)
		var vertices: PackedVector3Array = data[Mesh.ARRAY_VERTEX]
		var normals: PackedVector3Array = data[Mesh.ARRAY_NORMAL]
		check.call(vertices.size()==template_vertices.size() and data[Mesh.ARRAY_INDEX]==template_data[Mesh.ARRAY_INDEX],
			"frozen sleeve retains the live surface topology")
		for i in vertices.size():
			check.call(vertices[i].is_finite() and normals[i].is_finite() and absf(normals[i].length()-1.0)<.002,
				"folded sleeve preview has finite vertices and unit normals")
		for row in [0,Sleeve.SLICES]:
			var ring := int(row)*(Sleeve.SIDES+1)
			check.call(vertices[ring].distance_to(vertices[ring+floori(Sleeve.SIDES*.5)])>.04,
				"endpoint ring retains its cross-section through a degenerate bend")
		frozen.free()
	check.call(sleeve.mesh.surface_get_arrays(0)[Mesh.ARRAY_VERTEX]==template_vertices,"frozen preview never mutates the shared template")
	sleeve.free()

