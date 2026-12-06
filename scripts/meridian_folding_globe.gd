extends RefCounted
## Dual of an order-six geodesic icosahedron: twelve pentagons and 350 hexagons.
## One static mesh, one animated shader, no per-panel nodes or physics.
const FREQUENCY := 6
const STACK_STEP := .052
const STACK_SPACING := 2.95
const STACK_HALF_HEIGHT := 2.37
const PACKED_REFERENCE_RADIUS := 28.0
static var _meshes: Dictionary = {}

static func _vertex(point:Vector3,verts:Array[Vector3],known:Dictionary) -> int:
	var unit:=point.normalized()
	var key:=Vector3i((unit*100000.0).round())
	if not known.has(key):
		known[key]=verts.size()
		verts.append(unit)
	return int(known[key])

static func _tri(p:Vector3,q:Vector3,r:Vector3,verts:Array[Vector3],known:Dictionary,cells:Array) -> void:
	for v in [p,q,r]:
		var id:=_vertex(v,verts,known)
		while cells.size()<=id:
			cells.append([])
		(cells[id] as Array).append((p.normalized()+q.normalized()+r.normalized()).normalized())

static func build(radius:float) -> ArrayMesh:
	if _meshes.has(radius):
		return _meshes[radius]
	var phi:=(1.0+sqrt(5.0))*.5
	var corners:Array[Vector3]=[]
	for a:float in [-1.0,1.0]:
		for b:float in [-1.0,1.0]:
			corners.append(Vector3(0,a,b*phi))
			corners.append(Vector3(a,b*phi,0))
			corners.append(Vector3(b*phi,0,a))
	var verts:Array[Vector3]=[]
	var known:Dictionary={}
	var cells:Array=[]
	for i in corners.size()-2:
		for j in range(i+1,corners.size()-1):
			var a:=corners[i]
			var b:=corners[j]
			if not is_equal_approx(a.distance_squared_to(b),4.0):
				continue
			for k in range(j+1,corners.size()):
				var c:=corners[k]
				if not is_equal_approx(a.distance_squared_to(c),4.0) or not is_equal_approx(b.distance_squared_to(c),4.0):
					continue
				var du:=(b-a)/FREQUENCY
				var dv:=(c-a)/FREQUENCY
				for u in FREQUENCY:
					for v in range(FREQUENCY-u):
						var p:=a+du*u+dv*v
						_tri(p,p+du,p+dv,verts,known,cells)
						if u+v+1<FREQUENCY:
							_tri(p+du,p+du+dv,p+dv,verts,known,cells)
	var indices:Array[int]=[]
	for i in verts.size():
		indices.append(i)
	# The pentagons cap four densely nested stacks; the remaining
	# hexagons are sorted by latitude, so the deployment reads as petals.
	indices.sort_custom(func(a:int,b:int)->bool:
		var ap:bool=cells[a].size()==5
		var bp:bool=cells[b].size()==5
		return not ap if ap!=bp else verts[a].y<verts[b].y)
	var surface:=SurfaceTool.new()
	surface.begin(Mesh.PRIMITIVE_TRIANGLES)
	surface.set_custom_format(0,SurfaceTool.CUSTOM_RGBA_FLOAT)
	surface.set_custom_format(1,SurfaceTool.CUSTOM_RGBA_FLOAT)
	var pentagons:=0
	var hexagons:=0
	var packed_radius:=0.0
	var largest_tile_radius:=0.0
	var compressed:=minf(1.0,PACKED_REFERENCE_RADIUS/radius)
	for rank in indices.size():
		var id:=indices[rank]
		var n:=verts[id]
		var list:Array=cells[id]
		pentagons+=int(list.size()==5)
		hexagons+=int(list.size()==6)
		var axis:=(Vector3.UP if absf(n.y)<.95 else Vector3.RIGHT).cross(n).normalized()
		var tangent:=n.cross(axis)
		list.sort_custom(func(a:Vector3,b:Vector3)->bool:
			return atan2(a.dot(tangent),a.dot(axis))<atan2(b.dot(tangent),b.dot(axis)))
		var center:=Vector3.ZERO
		for q:Vector3 in list:
			center+=q
		center*=radius/float(list.size())
		var socket:=rank%4
		var packed:=Vector3(-STACK_SPACING if socket%2==0 else STACK_SPACING,(floorf(float(rank)*.25)-45.0)*STACK_STEP,-STACK_SPACING if socket<2 else STACK_SPACING)
		var cap:=Color(center.x,center.y,center.z,float(rank)/float(maxi(1,verts.size()-1)))
		var store:=Color(packed.x,packed.y,packed.z,1.0)
		for q:Vector3 in list:
			var tile_radius:=center.distance_to(q*radius)
			largest_tile_radius=maxf(largest_tile_radius,tile_radius)
			packed_radius=maxf(packed_radius,Vector2(packed.x,packed.z).length()+tile_radius*compressed)
		# Triangulate into continuous world-space Earth texture, keeping a
		# narrow geometric seam between all of the rigid leaf plates.
		for j in list.size():
			var p1:=center.lerp((list[j] as Vector3)*radius,.985)
			var p2:=center.lerp((list[(j+1)%list.size()] as Vector3)*radius,.985)
			for point:Vector3 in [center,p2,p1]:
				surface.set_normal(n)
				surface.set_custom(0,cap)
				surface.set_custom(1,store)
				surface.add_vertex(point)
	var mesh:=surface.commit()
	mesh.set_meta(&"pentagons",pentagons)
	mesh.set_meta(&"hexagons",hexagons)
	mesh.set_meta(&"packed_radius",packed_radius)
	mesh.set_meta(&"max_plate_radius",largest_tile_radius)
	_meshes[radius]=mesh
	return mesh
