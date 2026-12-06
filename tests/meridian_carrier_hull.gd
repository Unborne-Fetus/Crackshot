extends SceneTree
## godot --headless --path . -s tests/meridian_carrier_hull.gd
const Base := preload("res://scripts/meridian_base.gd")

# Interior plane boxes are deliberately independent of the visual clipping
# constants, matched here to Arena's transformed playable clear widths.
const TRAINING_VOLUMES := {
	"Pressure Hall":AABB(Vector3(33.501,9.021,-23.124),Vector3(65.998,12.817,46.248)),
	"Sentry Foundry":AABB(Vector3(102.451,9.021,-20.459),Vector3(50.498,12.838,40.918)),
	"East Tutorial":AABB(Vector3(-128.699,9.021,-6.699),Vector3(95.448,6.588,13.398)),
	"West firing-range connector":AABB(Vector3(26.651,9.021,-6.619),Vector3(7.448,6.517,13.238)),
	"Foundry connector":AABB(Vector3(98.501,9.021,-6.619),Vector3(4.598,6.517,13.238)),
	"East tutorial connector":AABB(Vector3(-34.099,9.021,-6.619),Vector3(7.448,6.517,13.238)),
	"Stealth connector":AABB(Vector3(-6.229,9.021,-28.69),Vector3(12.458,6.358,8.88)),
	"Stealth Grounds":AABB(Vector3(-13.969,9.021,-82.059),Vector3(27.938,7.693,53.198)),
	"Meridian Atrium":AABB(Vector3(-27.0,9.021,-20.19),Vector3(54.0,9.953,40.38)),
	"Mirrored Pressure Hall clearance":AABB(Vector3(-99.499,9.021,-23.124),Vector3(65.998,12.817,46.248)),
	"Mirrored Foundry clearance":AABB(Vector3(-152.949,9.021,-20.459),Vector3(50.498,12.838,40.918)),
}
const EXTERIOR_RAYS: Array[Vector3] = [
	Vector3(158,-10,2),Vector3(119,-10,33),Vector3(85,-10,47),
	Vector3(154,42,-46),Vector3(67,71,-35),Vector3(41,68,61),
]

func _initialize() -> void:
	call_deferred("_run")

func _run() -> void:
	var base := Base.new()
	root.add_child(base)
	base.build(Callable())
	base.add_wing_lift()
	var hull := base.get_node("MeridianCarrierHull") as Node3D
	var skin := hull.get_node("CarrierSkin") as MeshInstance3D
	var bounds := skin.mesh.get_aabb()
	if hull.get_child_count() != 2 or skin.mesh.get_surface_count() != 5 or bounds.size.x < 325 or bounds.size.y < 53.8 or bounds.size.z < 165:
		_fail("expected one batched skin reaching all decks and both wings")
		return
	# Geometry must not render in the lift center nor in the approach lane.
	var probes: Array[Array] = [
		[Vector3(-13, 23, -21.95), Vector3.UP, 12.0],
		[Vector3(-14.8, 23, -23.8), Vector3.UP, 12.0],
		[Vector3(0, 0.5, 54), Vector3(0, 0.266, -1).normalized(), 34.0],
		[Vector3(16, 13, 21), Vector3(0, 0, -1), 4.0],
	]
	var triangles: Array[Vector3] = []
	for i in skin.mesh.get_surface_count():
		var verts: PackedVector3Array = skin.mesh.surface_get_arrays(i)[Mesh.ARRAY_VERTEX]
		triangles.append_array(verts)
		for j in range(0, verts.size(), 3):
			for p in probes:
				var hit: Variant = Geometry3D.ray_intersects_triangle(p[0], p[1], verts[j], verts[j + 1], verts[j + 2])
				if hit != null and p[0].distance_to(hit) < p[2]:
					_fail("new armor crosses a lift, ramp, or window sightline: %s" % p[0])
					return
	var hull_body := hull.get_node_or_null("CarrierHullCollision") as StaticBody3D
	if hull_body==null or hull_body.get_child_count()!=1 or hull_body.collision_layer!=1:
		_fail("exposed hull needs one static world collider")
		return
	var shape := (hull_body.get_child(0) as CollisionShape3D).shape as ConcavePolygonShape3D
	if shape==null or not shape.backface_collision:
		_fail("primary carrier plates must block on both sides")
		return
	var physics_triangles: Array[Vector3] = []
	physics_triangles.assign(shape.get_faces())
	if physics_triangles.size()>=triangles.size() or physics_triangles.size()>1800:
		_fail("clip-based structural collision must omit decorative details and stay bounded")
		return
	for p in probes:
		if _nearest(physics_triangles,p[0],p[1])<p[2]:
			_fail("solid carrier crosses a lift, docking lane, or window clearance")
			return
	for label: String in TRAINING_VOLUMES:
		var room: AABB = TRAINING_VOLUMES[label]
		if _triangle_area_in_box(triangles,room)>.002 or _triangle_area_in_box(physics_triangles,room)>.002:
			_fail("carrier armour intersects actual playable interior or its mirrored clearance: %s" % label)
			return
	var exterior := triangles.duplicate()
	var roof := base.get_node("MeridianSkyway").get_node("SkywayHangarRoof") as MeshInstance3D
	exterior.append_array(roof.mesh.get_faces())
	for start in EXTERIOR_RAYS:
		var direction := Vector3.DOWN if start.y>55.0 else (Vector3.UP if start.y<0.0 else Vector3.LEFT)
		var reflected_start := Vector3(-start.x,start.y,start.z)
		var reflected_dir := Vector3(-direction.x,direction.y,direction.z)
		var first := _nearest(exterior,start,direction)
		var reflected := _nearest(exterior,reflected_start,reflected_dir)
		if first==INF or reflected==INF or absf(first-reflected)>.06:
			_fail("wing silhouette lost or asymmetric at %s (%s, %s)" % [start,first,reflected])
			return
	# Translate the captured airborne path into the carrier's true local
	# coordinates; the v143 collision-free trajectory crossed its plates.
	await physics_frame
	await physics_frame
	var jumps: Array[Array] = [
		[Vector3(-13.39,8.1265,24.158),Vector3(-16.07,8.8665,24.198)],
		[Vector3(-18.70,8.5565,24.648),Vector3(-23.20,4.8265,27.058)],
	]
	var space := hull_body.get_world_3d().direct_space_state
	for jump in jumps:
		var query := PhysicsRayQueryParameters3D.create(jump[0],jump[1],1)
		query.hit_back_faces = true
		var hit := space.intersect_ray(query)
		if hit.get("collider") != hull_body:
			_fail("the reported airborne lane must meet the visible carrier plating")
			return
	# Real swept body lands on a face rather than falling through the bow.
	var witness := CharacterBody3D.new()
	var witness_collision := CollisionShape3D.new()
	var capsule := CapsuleShape3D.new()
	capsule.radius = .31
	capsule.height = 1.7
	witness_collision.shape = capsule
	witness.collision_layer = 0
	witness.collision_mask = 1
	witness.position = Vector3(33.0,12.05,44.31)
	witness.add_child(witness_collision)
	root.add_child(witness)
	await physics_frame
	var sweep := witness.move_and_collide(Vector3.DOWN*11.9)
	if not sweep or sweep.get_collider()!=hull_body or absf(witness.position.y-9.562)>.06:
		_fail("a swept character should land on the visible bow deck without sinking")
		return
	# The still is below the side, on real ground. Do not wall off the
	# open air between terrain and the carrier as part of this repair.
	var free_under := PhysicsRayQueryParameters3D.create(Vector3(25.54,1.65,49.51),Vector3(25.54,3.5,49.51),1)
	if space.intersect_ray(free_under).get("collider")==hull_body:
		_fail("walking under the actual flying hull remains possible")
		return
	print("CRACKSHOT MERIDIAN CARRIER PASS: shared symmetric exterior with structural collision, training clearance, docking lane, glazing and lift")
	quit()

static func _nearest(vertices: Array[Vector3],start: Vector3,direction: Vector3) -> float:
	var best := INF
	for i in range(0,vertices.size(),3):
		var hit: Variant = Geometry3D.ray_intersects_triangle(start,direction,vertices[i],vertices[i+1],vertices[i+2])
		if hit!=null:
			best = minf(best,start.distance_to(hit))
	return best

static func _triangle_area_in_box(vertices: Array[Vector3],room: AABB) -> float:
	var area := .0
	for i in range(0,vertices.size(),3):
		var a := vertices[i]
		var b := vertices[i+1]
		var c := vertices[i+2]
		var low := a.min(b).min(c)
		var high := a.max(b).max(c)
		if high.x<=room.position.x or low.x>=room.end.x or high.y<=room.position.y or low.y>=room.end.y or high.z<=room.position.z or low.z>=room.end.z:
			continue
		var polygon: Array[Vector3] = [a,b,c]
		for axis in 3:
			polygon = _inside_plane(_inside_plane(polygon,axis,room.position[axis],true),axis,room.end[axis],false)
			if polygon.size()<3:
				break
		for j in range(1,polygon.size()-1):
			area += (polygon[j]-polygon[0]).cross(polygon[j+1]-polygon[0]).length()*.5
	return area

static func _inside_plane(points: Array[Vector3],axis: int,edge: float,positive: bool) -> Array[Vector3]:
	var clipped: Array[Vector3] = []
	for i in points.size():
		var p := points[i]
		var next := points[(i+1)%points.size()]
		var dp := (p[axis]-edge)*(1.0 if positive else -1.0)
		var dn := (next[axis]-edge)*(1.0 if positive else -1.0)
		if dp>=0.0:
			clipped.append(p)
		if (dp>=0.0)!=(dn>=0.0):
			clipped.append(p.lerp(next,dp/(dp-dn)))
	return clipped

func _fail(details: String) -> void:
	printerr("CRACKSHOT MERIDIAN CARRIER FAIL: ", details)
	quit(1)
