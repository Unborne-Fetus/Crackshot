extends RefCounted
## Shared low-cost architecture corner geometry. Holds the exact unit
## bounds (and therefore existing collider layout) with a narrow cut only
## at corners. One mesh per finish still instantiates whole portions of town.

static func make(amount := .012) -> ArrayMesh:
	return make_sized(Vector3.ONE,clampf(amount,.002,.045))

static func make_sized(size: Vector3, amount: float) -> ArrayMesh:
	var half := size*.5
	var b := clampf(amount,.002,minf(half.x,minf(half.y,half.z))*.46)
	var rim := half-Vector3.ONE*b
	var tool := SurfaceTool.new()
	tool.begin(Mesh.PRIMITIVE_TRIANGLES)
	# Six true outer faces, twelve modest corner strips and eight bevel caps.
	for plane in 3:
		var u := (plane+1)%3
		var v := (plane+2)%3
		for sign_at: float in [-1.0,1.0]:
			var center := _axis(plane)*sign_at*half[plane]
			var dx := _axis(u)*rim[u]
			var dy := _axis(v)*rim[v]
			_quad(tool,center-dx-dy,center+dx-dy,center-dx+dy,center+dx+dy,_axis(plane)*sign_at)
	for along in 3:
		var u := (along+1)%3
		var v := (along+2)%3
		for su: float in [-1.0,1.0]:
			for sv: float in [-1.0,1.0]:
				var first := _axis(u)*su*half[u]+_axis(v)*sv*rim[v]
				var second := _axis(u)*su*rim[u]+_axis(v)*sv*half[v]
				var dx := _axis(along)*rim[along]
				_quad(tool,first-dx,first+dx,second-dx,second+dx,(_axis(u)*su+_axis(v)*sv).normalized())
	for x: float in [-1.0,1.0]:
		for y: float in [-1.0,1.0]:
			for z: float in [-1.0,1.0]:
				var face := Vector3(x,y,z).normalized()
				_triangle(tool,Vector3(x*half.x,y*rim.y,z*rim.z),Vector3(x*rim.x,y*half.y,z*rim.z),Vector3(x*rim.x,y*rim.y,z*half.z),face)
	return tool.commit()

static func _axis(axis: int) -> Vector3:
	return Vector3.RIGHT if axis==0 else (Vector3.UP if axis==1 else Vector3.BACK)

static func _quad(tool: SurfaceTool,a: Vector3,b: Vector3,c: Vector3,d: Vector3,n: Vector3) -> void:
	_triangle(tool,a,b,c,n)
	_triangle(tool,b,d,c,n)

static func _triangle(tool: SurfaceTool,a: Vector3,b: Vector3,c: Vector3,n: Vector3) -> void:
	var points := PackedVector3Array([a,c,b] if (b-a).cross(c-a).dot(n)>0.0 else [a,b,c])
	for p: Vector3 in points:
		tool.set_normal(n)
		tool.set_uv(Vector2(p.x+.5,p.y+.5))
		tool.add_vertex(p)
