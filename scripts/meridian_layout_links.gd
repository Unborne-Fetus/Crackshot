extends Node3D
const SignFit := preload("res://scripts/physical_sign_fit.gd")
const RETURN_SIGN_AREA := Vector2(1.72,.32)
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
		var center := sign_.position
		var outward := Vector3.BACK.rotated(Vector3.UP,sign_.rotation.y)
		# Suspend the plaque from the existing roof, above the clear walking path.
		_fixture(String(sign_.name)+"Plaque",center,Vector3(.12,.46,1.96),shell)
		_fixture(String(sign_.name)+"Hanger",center+Vector3.UP*.285,Vector3(.14,.20,.28),shell)
		sign_.position += outward*.075
		add_child(sign_)
		SignFit.fit(sign_,RETURN_SIGN_AREA)


func _build_route(points: Array, label: String, deck: Material, shell: Material) -> void:
	var floor := SurfaceTool.new()
	var walls := SurfaceTool.new()
	var exterior := SurfaceTool.new()
	var underside := SurfaceTool.new()
	for tool: SurfaceTool in [floor,walls,exterior,underside]:
		tool.begin(Mesh.PRIMITIVE_TRIANGLES)
		tool.set_smooth_group(-1)
	for i in points.size()-1:
		var a: Vector3 = points[i]
		var b: Vector3 = points[i+1]
		var oa := _miter(points,i)*HALF_WIDTH
		var ob := _miter(points,i+1)*HALF_WIDTH
		var top := Vector3.UP*HEIGHT
		_shell_quad(floor,underside,a+oa,a-oa,b-ob,b+ob)
		# Interior ceiling faces down. The opposite faces keep the hull opaque outside.
		_shell_quad(walls,exterior,a+oa+top,b+ob+top,b-ob+top,a-oa+top)
		for side: float in [-1.0,1.0]:
			var p := a+oa*side
			var q := b+ob*side
			if side>0.0:
				_shell_quad(walls,exterior,p,q,q+top,p+top)
			else:
				_shell_quad(walls,exterior,p,p+top,q+top,q)
	var body := StaticBody3D.new()
	body.name = label
	body.collision_layer = 1
	body.collision_mask = 0
	add_child(body)
	for pair in [[floor,deck,"WalkDeck"],[walls,shell,"InteriorShell"]]:
		var builder: SurfaceTool = pair[0]
		builder.generate_normals()
		var mesh: ArrayMesh = builder.commit()
		var model := MeshInstance3D.new()
		model.name = pair[2]
		model.mesh = mesh
		model.material_override = pair[1]
		body.add_child(model)
		var hit := CollisionShape3D.new()
		var shape := mesh.create_trimesh_shape() as ConcavePolygonShape3D
		shape.backface_collision = true
		hit.shape = shape
		body.add_child(hit)
	# Exterior faces are render-only; one original collision surface per wall/roof.
	for pair in [[exterior,shell,"ExteriorShell"],[underside,deck,"DeckUnderside"]]:
		var builder: SurfaceTool = pair[0]
		builder.generate_normals()
		var skin := MeshInstance3D.new()
		skin.name = pair[2]
		skin.mesh = builder.commit()
		skin.material_override = pair[1]
		skin.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		body.add_child(skin)

func _fixture(title: String, at: Vector3, size: Vector3, material: Material) -> MeshInstance3D:
	var piece := MeshInstance3D.new()
	piece.name = title
	var box := BoxMesh.new()
	box.size = size
	piece.mesh = box
	piece.material_override = material
	piece.position = at
	add_child(piece)
	return piece

static func _shell_quad(inside: SurfaceTool,outside: SurfaceTool,a: Vector3,b: Vector3,c: Vector3,d: Vector3) -> void:
	_quad(inside,a,b,c,d)
	# Reverse the same two triangles, including the original diagonal.
	_quad(outside,a,d,c,b)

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
