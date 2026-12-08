extends SceneTree
const Art := preload("res://scripts/basin_fauna_meshes.gd")
const Species := preload("res://scripts/basin_fauna_species.gd")

func _initialize() -> void:
	var volumes := 0
	var failures := 0
	for kind in range(Species.FIRST,Species.FIRST+Species.ROWS.size()):
		var row := Species.info(kind)
		if int(row[2])!=Species.Gait.UNDULATE:
			continue
		var result := Art.build(kind)
		for fin: Array in result.limbs:
			var mesh: ArrayMesh = fin[0]
			var b := mesh.get_aabb()
			var faces := mesh.get_faces()
			var edges := {}
			for i in range(0,faces.size(),3):
				for edge in 3:
					var a := str(faces[i+edge])
					var b2 := str(faces[i+(edge+1)%3])
					var key := a+"|"+b2 if a<b2 else b2+"|"+a
					edges[key]=int(edges.get(key,0))+1
			if not edges.values().all(func(count: int): return count==2):
				printerr("%s has open fins rather than closed surfaces"%row[0])
				failures+=1
			for side: float in [-1.0,1.0]:
				var thick_rays := 0
				for column in 8:
					var x := side*b.size.x*(.22+.032*column)
					for depth in 18:
						var z := lerpf(b.position.z,b.end.z,(float(depth)+.5)/18.0)
						var highest := -INF
						var lowest := INF
						for i in range(0,faces.size(),3):
							var q: Variant = Geometry3D.ray_intersects_triangle(Vector3(x,1,z),Vector3.DOWN,faces[i],faces[i+1],faces[i+2])
							if q is Vector3:
								highest=maxf(highest,q.y)
								lowest=minf(lowest,q.y)
						if highest-lowest>.009:
							thick_rays+=1
				if thick_rays<4 or mesh.get_surface_count()!=1:
					printerr("%s has no solid single-surface lobe on side %+.0f"%[row[0],side])
					failures+=1
				else:
					volumes+=1
	print("BASIN TAIL FIN VOLUME: ",volumes,"/12 solid visible lobes")
	quit(int(failures>0 or volumes!=12))
