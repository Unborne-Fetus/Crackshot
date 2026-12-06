extends Node3D
## The pedestrian crossing sits under the center of the Skyway race bowl.
## Its two keel approaches and full-width glazed span share real collision.
const HALF_WIDTH := 2.10
const CLEAR_HEIGHT := 3.15
const BAY_LENGTH := 4.2
const PORTAL_X := 23.4
const SPAN_X := 63.0
const SPAN_DECK_Y := 23.0
const SPAN_Z := 0.0
const ROUTE := [
	Vector3(PORTAL_X,9.0,-19.45), Vector3(PORTAL_X,9.0,-24.8),
	Vector3(SPAN_X,SPAN_DECK_Y,-34.5), Vector3(SPAN_X,SPAN_DECK_Y,SPAN_Z),
	Vector3(-SPAN_X,SPAN_DECK_Y,SPAN_Z), Vector3(-SPAN_X,SPAN_DECK_Y,-34.5),
	Vector3(-PORTAL_X,SPAN_DECK_Y,-69.0), Vector3(-PORTAL_X,9.0,-24.8),
	Vector3(-PORTAL_X,9.0,-19.45),
]

func build(floor_material: Material, frame: Material, glass: Material, light_strip: Material) -> void:
	name = "TwinKeelSkybridge"
	var floor := SurfaceTool.new()
	var roof := SurfaceTool.new()
	var windows := SurfaceTool.new()
	var sills := SurfaceTool.new()
	for tool in [floor,roof,windows,sills]:
		tool.begin(Mesh.PRIMITIVE_TRIANGLES)
	var frame_pose: Array[Transform3D] = []
	var guide_pose: Array[Transform3D] = []
	var skylight_pose: Array[Transform3D] = []
	var soffit_pose: Array[Transform3D] = []
	for i in ROUTE.size()-1:
		var a := ROUTE[i] as Vector3
		var b := ROUTE[i+1] as Vector3
		var am := _miter(i)
		var bm := _miter(i+1)
		_strip(floor,a,b,am,bm,0.0,HALF_WIDTH)
		_strip(roof,a,b,am,bm,CLEAR_HEIGHT,HALF_WIDTH)
		for side: float in [-1.0,1.0]:
			_panel(sills,a,b,am,bm,side,0.0,.42)
			_panel(windows,a,b,am,bm,side,.42,CLEAR_HEIGHT)
			var rail_a := a + am*(HALF_WIDTH-.12)*side+Vector3.UP*.98
			var rail_b := b + bm*(HALF_WIDTH-.12)*side+Vector3.UP*.98
			frame_pose.append(_beam(rail_a,rail_b,.075,.065))
			var deck_a := a+am*HALF_WIDTH*side-Vector3.UP*.12
			var deck_b := b+bm*HALF_WIDTH*side-Vector3.UP*.12
			frame_pose.append(_beam(deck_a,deck_b,.21,.24))
			var service_a := a+am*(HALF_WIDTH-.38)*side+Vector3.UP*(CLEAR_HEIGHT-.16)
			var service_b := b+bm*(HALF_WIDTH-.38)*side+Vector3.UP*(CLEAR_HEIGHT-.16)
			soffit_pose.append(_beam(service_a,service_b,.12,.10))
		var count := maxi(1,ceili(a.distance_to(b)/BAY_LENGTH))
		var forward := (b-a).normalized()
		var normal := _side(a,b)
		for j in count:
			var t := (float(j)+.45)/float(count)
			var at := a.lerp(b,t)
			var m := am.lerp(bm,t)
			for side: float in [-1.0,1.0]:
				var foot := at+m*HALF_WIDTH*side
				var upper := foot+Vector3.UP*CLEAR_HEIGHT+forward*.46
				frame_pose.append(_beam(foot,upper,.12,.15))
			var up := at+Vector3.UP*(CLEAR_HEIGHT-.08)
			frame_pose.append(_beam(up-normal*HALF_WIDTH,up+normal*HALF_WIDTH,.22,.13))
			skylight_pose.append(_beam(up-normal*1.29-Vector3.UP*.073,up+normal*1.29-Vector3.UP*.073,.26,.045))
			# Horizontal floor strips are just above the floor on the same plane;
			# no extra physical steps or standalone light nodes.
			var inset := at+Vector3.UP*.012+forward*.52
			guide_pose.append(_beam(inset-normal*1.53,inset+normal*1.53,.105,.016))
	var collision := PackedVector3Array()
	_add_strip(floor, "ContinuousWalkDeck",floor_material,collision)
	_add_strip(roof, "SealedBridgeCanopy",frame,collision)
	_add_strip(sills, "SolidSteelKneeWalls",frame,collision)
	_add_strip(windows, "GlazedSidePanels",glass,collision)
	# Opaque surfaces require both sides in the renderer. Keep glazing on its
	# existing double-sided material and do not add any new collision triangles.
	for title: String in ["ContinuousWalkDeck","SealedBridgeCanopy","SolidSteelKneeWalls"]:
		_add_reverse_face(get_node(title) as MeshInstance3D)
	var shell := StaticBody3D.new()
	shell.name = "SkybridgeCollision"
	shell.collision_layer = 1
	shell.collision_mask = 0
	add_child(shell)
	var solid := ConcavePolygonShape3D.new()
	solid.set_faces(collision)
	solid.backface_collision = true
	var shape := CollisionShape3D.new()
	shape.shape = solid
	shell.add_child(shape)
	_batch("WhiteSteelBridgeRibsAndRails",frame_pose,frame)
	_batch("OverheadServiceRuns",soffit_pose,frame)
	_batch("RecessedFloorCrossbars",guide_pose,light_strip)
	_batch("RoofDiffusers",skylight_pose,light_strip)

func recover_shifted_checkpoint(world_point: Vector3) -> Vector3:
	var p := to_local(world_point)
	if not p.is_finite() or absf(p.y-SPAN_DECK_Y)>.65 or contains_world(world_point):
		return world_point
	# The discarded aft span and only the parts of its elbows that moved.
	# Reuse the same central deck and preserve the player's across-ship position.
	var old_span := absf(p.x)<=SPAN_X+HALF_WIDTH+.18 and absf(p.z+44.0)<=HALF_WIDTH+.18
	var old_approach := absf(absf(p.x)-SPAN_X)<=HALF_WIDTH+.18 and p.z>=-44.0 and p.z<=-34.5
	if not old_span and not old_approach:
		return world_point
	return to_global(Vector3(clampf(p.x,-SPAN_X+1.15,SPAN_X-1.15),SPAN_DECK_Y+.06,SPAN_Z))

func contains_world(world_point: Vector3) -> bool:
	var p := to_local(world_point)
	for i in ROUTE.size()-1:
		var a := ROUTE[i] as Vector3
		var b := ROUTE[i+1] as Vector3
		var d := Vector2(b.x-a.x,b.z-a.z)
		var k := Vector2(p.x-a.x,p.z-a.z)
		var t := clampf(k.dot(d)/d.length_squared(),0.0,1.0)
		var mid := a.lerp(b,t)
		if Vector2(p.x-mid.x,p.z-mid.z).length()<=HALF_WIDTH+.35 and p.y>=mid.y-.32 and p.y<mid.y+CLEAR_HEIGHT:
			return true
	return false

static func _side(a: Vector3,b: Vector3) -> Vector3:
	var d := b-a
	return Vector3(-d.z,0,d.x).normalized()

static func _miter(i: int) -> Vector3:
	if i==0:
		return _side(ROUTE[0],ROUTE[1])
	if i==ROUTE.size()-1:
		return _side(ROUTE[i-1],ROUTE[i])
	var incoming := _side(ROUTE[i-1],ROUTE[i])
	var outgoing := _side(ROUTE[i],ROUTE[i+1])
	var normal := (incoming+outgoing).normalized()
	return normal/maxf(normal.dot(incoming),.36)

static func _strip(tool: SurfaceTool,a: Vector3,b: Vector3,am: Vector3,bm: Vector3,height: float,width: float) -> void:
	var up := Vector3.UP*height
	# Keep a vertex edge on the exact climb centerline. Across a miter a
	# four-corner sloping quad is not planar; a single diagonal can make
	# a false step at the middle even when both ends meet.
	_quad(tool,a+up+am*width,a+up,b+up,b+up+bm*width)
	_quad(tool,a+up,a+up-am*width,b+up-bm*width,b+up)

static func _panel(tool: SurfaceTool,a: Vector3,b: Vector3,am: Vector3,bm: Vector3,side: float,lo: float,hi: float) -> void:
	var p := a+am*HALF_WIDTH*side
	var q := b+bm*HALF_WIDTH*side
	_quad(tool,p+Vector3.UP*lo,q+Vector3.UP*lo,q+Vector3.UP*hi,p+Vector3.UP*hi)

static func _quad(tool: SurfaceTool,a: Vector3,b: Vector3,c: Vector3,d: Vector3) -> void:
	var normal := (c-a).cross(b-a).normalized()
	var w := a.distance_to(b)/2.0
	var l := b.distance_to(c)/2.0
	var corners := [a,b,c,d]
	var uv := [Vector2.ZERO,Vector2(w,0),Vector2(w,l),Vector2(0,l)]
	for id in [0,1,2,0,2,3]:
		tool.set_normal(normal)
		tool.set_uv(uv[id])
		tool.add_vertex(corners[id])

func _add_strip(tool: SurfaceTool, title: String, palette: Material, collision: PackedVector3Array) -> void:
	var instance := MeshInstance3D.new()
	instance.name = title
	instance.mesh = tool.commit()
	instance.material_override = palette
	if title=="GlazedSidePanels":
		instance.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	add_child(instance)
	# Return unindexed triangle vertices, deliberately identical to visible spans.
	var faces := instance.mesh.get_faces()
	collision.append_array(faces)

func _add_reverse_face(source: MeshInstance3D) -> void:
	var arrays: Array = source.mesh.surface_get_arrays(0)
	var points: PackedVector3Array = arrays[Mesh.ARRAY_VERTEX]
	var normals: PackedVector3Array = arrays[Mesh.ARRAY_NORMAL]
	var texcoords: PackedVector2Array = arrays[Mesh.ARRAY_TEX_UV]
	var back := SurfaceTool.new()
	back.begin(Mesh.PRIMITIVE_TRIANGLES)
	for i in range(0,points.size(),3):
		# Reverse each original triangle; identical UVs and vertex positions.
		for j in [0,2,1]:
			back.set_normal(-normals[i+j])
			back.set_uv(texcoords[i+j])
			back.add_vertex(points[i+j])
	var skin := MeshInstance3D.new()
	skin.name = String(source.name)+"ReverseFace"
	skin.mesh = back.commit()
	skin.material_override = source.material_override
	# The original faces remain the sole shadow casters.
	skin.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	add_child(skin)

static func _beam(a: Vector3,b: Vector3,width: float,depth: float) -> Transform3D:
	var d := b-a
	var y := d.normalized()
	var x := y.cross(Vector3.UP).normalized()
	if x.length_squared()<.01:
		x = Vector3.RIGHT
	var z := x.cross(y)
	return Transform3D(Basis(x*width,y*d.length(),z*depth),(a+b)*.5)

func _batch(title: String, poses: Array[Transform3D], palette: Material) -> void:
	var cube := BoxMesh.new()
	cube.size = Vector3.ONE
	cube.material = palette
	var batch := MultiMesh.new()
	batch.transform_format = MultiMesh.TRANSFORM_3D
	batch.mesh = cube
	batch.instance_count = poses.size()
	for i in poses.size():
		batch.set_instance_transform(i,poses[i])
	var view := MultiMeshInstance3D.new()
	view.name = title
	view.multimesh = batch
	add_child(view)
