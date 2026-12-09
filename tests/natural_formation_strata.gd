extends SceneTree

const Nature := preload("res://scripts/basin_natural_formations.gd")

func _initialize() -> void:
	var misses := 0
	var duplicate_vertices := 0
	var mismatches := 0
	var visibly_layered := 0
	var mineral_seams := {}
	for kind in Nature.ROWS.size():
		var row: Array = Nature.ROWS[kind]
		var mesh := Nature.mesh(kind)
		var arrays := mesh.surface_get_arrays(0)
		var positions: PackedVector3Array = arrays[Mesh.ARRAY_VERTEX]
		var colors: PackedColorArray = arrays[Mesh.ARRAY_COLOR]
		if row[1]==5:
			continue
		var known: Dictionary[Vector3,Color] = {}
		var ranges: Dictionary = {}
		for i in positions.size():
			var point := positions[i]
			var color := colors[i]
			if known.has(point):
				duplicate_vertices+=1
				mismatches+=int(known[point]!=color)
			else:
				known[point]=color
			var at := int(round(point.y*10000.0))
			var bounds: Array = ranges.get(at,[Vector3.ONE,Vector3.ZERO,0])
			var tint := Vector3(color.r,color.g,color.b)
			bounds[0]=(bounds[0] as Vector3).min(tint)
			bounds[1]=(bounds[1] as Vector3).max(tint)
			bounds[2]=int(bounds[2])+1
			ranges[at]=bounds
		# Check contrasting chemistry on actual geometry, not just palette constants.
		for pigment: Color in colors:
			if kind==2 and pigment.g>pigment.r*.92 and pigment.g>pigment.b+.026:
				mineral_seams[kind]=true # Green copper oxidation over the brown pillows.
			if kind==3 and pigment.b>pigment.r+.10 and pigment.g>pigment.r+.06:
				mineral_seams[kind]=true # Cool brine in the pale salt cathedral.
			if kind==5 and pigment.r>pigment.b+.18 and pigment.r>pigment.g+.115:
				mineral_seams[kind]=true # Warm rust in the charcoal Cinder blades.
		for bounds: Array in ranges.values():
			var spread: Vector3=bounds[1]-bounds[0]
			if int(bounds[2])>=5 and maxf(spread.x,maxf(spread.y,spread.z))>.020:
				visibly_layered+=1
				break
		misses+=int(mesh.get_surface_count()!=1 or colors.size()!=positions.size() or positions.is_empty())
	print("NATURAL STRATA shared vertices ",duplicate_vertices," mismatches ",mismatches," layered formations ",visibly_layered)
	if duplicate_vertices<1000 or mismatches>0 or visibly_layered!=17:
		misses+=1
		printerr("NATURAL STRATA FAIL: pigment must agree across shared vertices and vary within each formation’s horizontal rings")
	if mineral_seams.size()!=3:
		misses+=1
		printerr("NATURAL STRATA FAIL: copper, salt and cinder need distinct deposits in the actual field mesh: ",mineral_seams.keys())
	if misses==0:
		print("CRACKSHOT NATURAL STRATA PASS")
	quit(int(misses>0))
