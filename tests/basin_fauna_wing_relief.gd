extends SceneTree
## Sample the first five live mesh triangles, the visible membrane, rather
## than counting the already embossed wing veins as new camber.
const Fauna := preload("res://scripts/basin_fauna_meshes.gd")
const MEMBRANE_SPECIES := [10,11,12,14,19]
var failures := 0

func _initialize() -> void:
	var panels := 0
	var min_camber := INF
	var min_gradient := INF
	var max_vertices := 0
	for kind: int in MEMBRANE_SPECIES:
		var rig := Fauna.build(kind)
		_check(rig.limbs.size()==(2 if kind in [11,12] else 4),"same number of articulated wing parts")
		for limb: Array in rig.limbs:
			var mesh: ArrayMesh = limb[0]
			var data := mesh.surface_get_arrays(0)
			var vertices: PackedVector3Array = data[Mesh.ARRAY_VERTEX]
			var indices: PackedInt32Array = data[Mesh.ARRAY_INDEX]
			var color: PackedColorArray = data[Mesh.ARRAY_COLOR]
			var normals: PackedVector3Array = data[Mesh.ARRAY_NORMAL]
			var edge_total := 0.0
			var crown_total := 0.0
			_check(mesh.get_surface_count()==1 and indices.size()<=447,"no extra wing draw or triangles")
			max_vertices = maxi(max_vertices,vertices.size())
			for i in range(0,15,3):
				var a: int = indices[i]
				var b: int = indices[i+1]
				var crown: int = indices[i+2]
				var face_normal := (vertices[crown]-vertices[a]).cross(vertices[b]-vertices[a]).normalized()
				_check(face_normal.y>0.0 and normals[a].dot(face_normal)>.995,
					"front-facing membrane normals follow the folds on both wings")
				edge_total += (vertices[a].y+vertices[b].y)*.5
				crown_total += vertices[crown].y
				var gradient := absf(color[crown].get_luminance()-(color[a].get_luminance()+color[b].get_luminance())*.5)
				min_gradient = minf(min_gradient,gradient)
				panels += 1
			min_camber = minf(min_camber,(crown_total-edge_total)/5.0)
	print("FAUNA WING RELIEF: ",panels," panels; min crown over rim m=",min_camber,
		"; min within-panel pigment luminance delta=",min_gradient,"; peak vertices per wing=",max_vertices)
	_check(panels==80 and min_camber>.09 and min_gradient>.045 and max_vertices<=177,"visible camber and graded pigmentation without a larger mesh")
	if failures==0: print("CRACKSHOT FAUNA WING RELIEF PASS")
	quit(mini(1,failures))

func _check(ok: bool,what: String) -> void:
	if not ok:
		failures += 1
		printerr("FAUNA WING RELIEF FAIL: ",what)
