extends SceneTree
## Export only the six authored near canopies for deterministic atlas baking.
const Flora := preload("res://scripts/basin_flora.gd")

func _initialize() -> void:
	var path := "user://canopy-triangles.bin"
	for arg: String in OS.get_cmdline_user_args():
		if arg.begins_with("--output="):
			path = arg.trim_prefix("--output=")
	var file := FileAccess.open(path,FileAccess.WRITE)
	if file==null:
		quit(1)
		return
	var flora := Flora.new()
	for i in Flora.LARGE_NAMES.size():
		var arrays: Array = flora.canopy(i,null).surface_get_arrays(0)
		var points: PackedVector3Array = arrays[Mesh.ARRAY_VERTEX]
		var colors: PackedColorArray = arrays[Mesh.ARRAY_COLOR]
		var normals: PackedVector3Array = arrays[Mesh.ARRAY_NORMAL]
		file.store_32(points.size())
		for j in points.size():
			for v: float in [points[j].x,points[j].y,points[j].z,colors[j].r,colors[j].g,colors[j].b,normals[j].x,normals[j].y,normals[j].z]:
				file.store_float(v)
	file.close()
	quit()
