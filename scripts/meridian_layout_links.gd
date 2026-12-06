extends Node3D
## Covered port training and starboard museum passages, cut directly into
## the two existing aft Atrium portals. Coordinates are carrier-local feet.
const HALF_WIDTH := 1.38
const HEIGHT := 3.0
const PORT := [Vector3(-8.46,9,-19.45),Vector3(-8.46,9,-26.90),Vector3(-18.0,9,-27.05),
	Vector3(-22.0,9,-42.0),Vector3(-33.65,9,-42.0)]
const STARBOARD := [Vector3(8.46,9,-19.45),Vector3(8.46,9,-26.90),Vector3(18.0,9,-27.05),
	Vector3(22.0,9,-38.0),Vector3(92.04,9,-38.0)]

func build(deck: Material, shell: Material) -> void:
	name = "MeridianLayoutLinks"
	_build_route(PORT,"TrainingAccess",deck,shell)
	_build_route(STARBOARD,"MuseumAccess",deck,shell)
	for side in 2:
		var sign_ := Label3D.new()
		sign_.name = "PortTrainingAtriumReturn" if side==0 else "StarboardMuseumAtriumReturn"
		sign_.text = "ATRIUM"
		sign_.font_size = 42
		sign_.pixel_size = .014
		sign_.modulate = Color("#d7e9e5")
		sign_.double_sided = false
		sign_.position = Vector3(-33.45,11.66,-42) if side==0 else Vector3(91.84,11.66,-38)
		sign_.rotation.y = -PI*.5 if side==0 else PI*.5
		add_child(sign_)


func _build_route(points: Array, label: String, deck: Material, shell: Material) -> void:
	var floor := SurfaceTool.new()
	var walls := SurfaceTool.new()
	for tool in [floor,walls]:
		tool.begin(Mesh.PRIMITIVE_TRIANGLES)
	for i in points.size()-1:
		var a: Vector3 = points[i]
		var b: Vector3 = points[i+1]
		var oa := _miter(points,i)*HALF_WIDTH
		var ob := _miter(points,i+1)*HALF_WIDTH
		var top := Vector3.UP*HEIGHT
		_quad(floor,a+oa,a-oa,b-ob,b+ob)
		_quad(walls,a+oa+top,a-oa+top,b-ob+top,b+ob+top)
		for side: float in [-1.0,1.0]:
			_quad(walls,a+oa*side,b+ob*side,b+ob*side+top,a+oa*side+top)
	var body := StaticBody3D.new()
	body.name = label
	body.collision_layer = 1
	body.collision_mask = 0
	add_child(body)
	for pair in [[floor,deck],[walls,shell]]:
		var builder: SurfaceTool = pair[0]
		builder.generate_normals()
		var mesh: ArrayMesh = builder.commit()
		var model := MeshInstance3D.new()
		model.mesh = mesh
		model.material_override = pair[1]
		body.add_child(model)
		var hit := CollisionShape3D.new()
		var shape := mesh.create_trimesh_shape() as ConcavePolygonShape3D
		shape.backface_collision = true
		hit.shape = shape
		body.add_child(hit)

func zone(world_point: Vector3) -> int:
	var p := to_local(world_point)
	if p.y<8.80 or p.y>9.0+HEIGHT:
		return -1
	for side in 2:
		var points: Array = PORT if side==0 else STARBOARD
		for i in points.size()-1:
			var a: Vector3 = points[i]
			var b: Vector3 = points[i+1]
			var p2 := Vector2(p.x,p.z)
			var q := Geometry2D.get_closest_point_to_segment(p2,Vector2(a.x,a.z),Vector2(b.x,b.z))
			if p2.distance_to(q)<=HALF_WIDTH+.28:
				return side
	return -1

static func _miter(points: Array,i: int) -> Vector3:
	if i==0:
		return _side(points[0],points[1])
	if i==points.size()-1:
		return _side(points[i-1],points[i])
	var a := _side(points[i-1],points[i])
	var b := _side(points[i],points[i+1])
	var n := (a+b).normalized()
	return n/maxf(.5,n.dot(a))

static func _side(a: Vector3,b: Vector3) -> Vector3:
	var d := b-a
	return Vector3(-d.z,0,d.x).normalized()

static func _quad(s: SurfaceTool,a: Vector3,b: Vector3,c: Vector3,d: Vector3) -> void:
	for p in [a,b,c,a,c,d]:
		s.set_uv(Vector2(p.x,p.z)*.17)
		s.add_vertex(p)
