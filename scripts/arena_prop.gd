extends StaticBody3D

signal disabled
signal breach_changed
signal breach_state_changed

const CELL_COLUMNS := 7
const CELL_ROWS := 5
const DEBRIS_LAYER := 8

var capacity := 80.0
var health := 80.0
var breakable := false
var plate: Node3D
var debris: Node3D
var shape: CollisionShape3D
var indicator: MeshInstance3D
var ring: StandardMaterial3D
var faceplate: StandardMaterial3D
var gone := false
var _hit_flash: Tween
var _plate_parts: Array[CollisionShape3D] = []
static var _disc_shapes: Dictionary = {}
static var _fracture_geometry: Dictionary = {}
const STREAM_DEBRIS_CAP := 48
static var _stream_debris: Array[WeakRef] = []
var streamed_breach := false

func fracture_geometry_for_size(size: Vector3) -> Array:
	if not _fracture_geometry.has(size):
		_cell_size = Vector3(size.x/CELL_COLUMNS,size.y/CELL_ROWS,size.z)
		_fracture_geometry[size] = _make_fracture_geometry(size)
	return _fracture_geometry[size]
var cells: Array[Dictionary] = []
var broken_cell_count := 0
var _breach_revision := 0
var _cell_size: Vector3
var _wall_size := Vector3.ZERO
var _debris_material: Material
var _cracked_material: Material

func setup(size: Vector3, surface: Material, accent: Color, is_breakable: bool, max_health: float, support_y: float = -0.04) -> void:
	breakable = is_breakable
	capacity = max_health
	health = capacity
	plate = Node3D.new()
	plate.name = "Intact"
	add_child(plate)
	ring = _material(accent, 0.75)
	if breakable:
		add_to_group("arena_breach")
		_breach_model(size, surface)
	else:
		add_to_group("crackshot_target")
		_target_model(size, surface, accent, support_y - global_position.y)

func aim_point() -> Vector3:
	return global_position

func can_lock() -> bool:
	return not breakable and not gone

func _target_model(size: Vector3, surface: Material, accent: Color, base_y: float) -> void:
	var center_depth := size.z * 0.5
	var metal := _material(Color("#657888"))
	faceplate = _material(Color("#25333d"))
	var porcelain := _material(Color("#b9d4d4"))
	# Layered ring silhouettes remain legible at the new precision bank.
	_disc(plate, size.x * 0.514, size.z, Vector3.ZERO, surface, 8)
	_disc(plate, size.x * 0.443, 0.043, Vector3(0, 0, center_depth + 0.011), metal, 12)
	_disc(plate, size.x * 0.392, 0.037, Vector3(0, 0, center_depth + 0.040), ring, 16)
	_disc(plate, size.x * 0.335, 0.040, Vector3(0, 0, center_depth + 0.058), faceplate, 16)
	_disc(plate, size.x * 0.194, 0.029, Vector3(0, 0, center_depth + 0.081), porcelain, 12)
	indicator = _disc(plate, size.x * 0.128, 0.031, Vector3(0, 0, center_depth + 0.102), ring, 12)
	_disc(plate, size.x * 0.055, 0.020, Vector3(0, 0, center_depth + 0.132), porcelain, 12)
	for sign_x: float in [-1.0, 1.0]:
		var edge_at := Vector3(sign_x * size.x * 0.485, 0, 0.005)
		var edge_size := Vector3(0.09, 0.235, 0.11)
		_box(plate, edge_size, edge_at, surface)
		_plate_box(edge_size, edge_at)
		var lug_size := Vector3(0.043, 0.085, 0.12)
		var lug_at := Vector3(sign_x * size.x * 0.503, 0, 0.021)
		_box(plate, lug_size, lug_at, ring)
		_plate_box(lug_size, lug_at)
	_target_stand(size, base_y, surface, metal)
	ring.emission = accent

func _target_stand(size: Vector3, base_y: float, surface: Material, metal: Material) -> void:
	var post_cap := -size.y * 0.30
	var post_height := maxf(0.0, post_cap - (base_y + 0.03))
	if post_height <= 0.04:
		return
	# Fixed mount remains visible and solid even when the movable scoring plate drops.
	var stand := StaticBody3D.new()
	stand.name = "TargetStand"
	stand.collision_layer = 1
	add_child(stand)
	var post_size := Vector3(0.138, post_height, 0.105)
	var post_at := Vector3(0, post_cap - post_height * 0.5, -0.049)
	var foot_size := Vector3(size.x * 0.46, 0.06, 0.31)
	var foot_at := Vector3(0, base_y + 0.03, -0.028)
	_solid_box(stand, post_size, post_at, metal)
	_solid_box(stand, foot_size, foot_at, surface)

func _breach_model(size: Vector3, surface: Material) -> void:
	_wall_size = size
	_cell_size = Vector3(size.x / CELL_COLUMNS, size.y / CELL_ROWS, size.z)
	_debris_material = surface
	_cracked_material = _material(Color("#6e4638"))
	var slate := _material(Color("#294754"))
	var dark := _material(Color("#192c36"))
	var edges := _material(Color("#aa795d"))
	var geometry: Array = _fracture_geometry.get(size,[])
	if geometry.is_empty():
		geometry = _make_fracture_geometry(size)
		_fracture_geometry[size] = geometry
	for i in geometry.size():
		var shard: Dictionary = geometry[i]
		var at: Vector3 = shard.at
		var visual := Node3D.new()
		visual.name = "FractureShard_%02d" % i
		plate.add_child(visual)
		visual.position = at
		_shard_instance(visual,shard.edges,edges)
		var face := _shard_instance(visual,shard.face,dark if i % 3 == 0 else slate)
		if i >= CELL_COLUMNS * 2 and i < CELL_COLUMNS * 3:
			var mark := _box(visual, Vector3(0.054, _cell_size.y * 0.38, 0.010), Vector3(0, 0, size.z * 0.5 + 0.005), ring)
			mark.rotation.z = -0.68
		var collider := _collide(self,shard.shape,at)
		_plate_parts.append(collider)
		cells.append({"at": at, "contour": shard.contour, "visual": visual, "face": face, "material": face.material_override, "collider": collider, "hp": capacity})
	debris = Node3D.new()
	debris.name = "PhysicalBreachDebris"
	add_child(debris)

func _make_fracture_geometry(size: Vector3) -> Array:
	var result := []
	var seeds := PackedVector2Array()
	for row in CELL_ROWS:
		for column in CELL_COLUMNS:
			var idx := float(row * CELL_COLUMNS + column)
			# Stable across reloads without touching the game's random stream.
			seeds.append(Vector2((column + 0.5 + sin(idx * 4.31 + 1.2) * 0.29) * _cell_size.x - size.x * 0.5,
				(row + 0.5 + cos(idx * 3.17 + 0.8) * 0.30) * _cell_size.y - size.y * 0.5))
	for i in seeds.size():
		var contour := PackedVector2Array([Vector2(-size.x, -size.y), Vector2(size.x, -size.y), Vector2(size.x, size.y), Vector2(-size.x, size.y)])
		for j in seeds.size():
			if i != j:
				contour = _clip_cell(contour, (seeds[i] + seeds[j]) * 0.5, seeds[j] - seeds[i])
		for bound: Vector2 in [Vector2.RIGHT, Vector2.LEFT, Vector2.UP, Vector2.DOWN]:
			contour = _clip_cell(contour,Vector2(size.x*bound.x,size.y*bound.y)*0.5,bound)
		for j in contour.size():
			contour[j] -= seeds[i]
		result.append({"at":Vector3(seeds[i].x,seeds[i].y,0),"contour":contour,"shape":_shard_hull(contour,size.z),
			"edges":_shard_geometry(contour,size.z),"face":_shard_geometry(_scaled_contour(contour,Vector2.ONE*0.927),size.z+0.005)})
	return result

func _clip_cell(polygon: PackedVector2Array, midpoint: Vector2, normal: Vector2) -> PackedVector2Array:
	var clipped := PackedVector2Array()
	for i in polygon.size():
		var a := polygon[i]
		var b := polygon[(i + 1) % polygon.size()]
		var from_edge := (a - midpoint).dot(normal)
		var to_edge := (b - midpoint).dot(normal)
		if from_edge <= 0.0:
			clipped.append(a)
		if (from_edge < 0.0 and to_edge > 0.0) or (from_edge > 0.0 and to_edge < 0.0):
			clipped.append(a.lerp(b, from_edge / (from_edge - to_edge)))
	return clipped

func _scaled_contour(contour: PackedVector2Array, scale: Vector2) -> PackedVector2Array:
	var result := PackedVector2Array()
	for v in contour:
		result.append(v * scale)
	return result

func _shard_hull(contour: PackedVector2Array, depth: float) -> ConvexPolygonShape3D:
	var hull := ConvexPolygonShape3D.new()
	var points := PackedVector3Array()
	for v in contour:
		points.append(Vector3(v.x, v.y, depth * 0.5))
		points.append(Vector3(v.x, v.y, -depth * 0.5))
	hull.points = points
	return hull

func _shard_mesh(parent: Node3D,contour: PackedVector2Array,depth: float,material: Material) -> MeshInstance3D:
	return _shard_instance(parent,_shard_geometry(contour,depth),material)

func _shard_geometry(contour: PackedVector2Array,depth: float) -> Mesh:
	var surface := SurfaceTool.new()
	surface.begin(Mesh.PRIMITIVE_TRIANGLES)
	var z := depth * 0.5
	for i in contour.size():
		var a := contour[i]
		var b := contour[(i + 1) % contour.size()]
		var a_front := Vector3(a.x, a.y, z)
		var b_front := Vector3(b.x, b.y, z)
		var a_back := Vector3(a.x, a.y, -z)
		var b_back := Vector3(b.x, b.y, -z)
		surface.set_smooth_group(-1)
		for vertex: Vector3 in [Vector3(0, 0, z), b_front, a_front, Vector3(0, 0, -z), a_back, b_back, a_front, b_front, b_back, a_front, b_back, a_back]:
			surface.set_uv(Vector2(vertex.x, vertex.y) * 2.1)
			surface.add_vertex(vertex)
	surface.generate_normals()
	return surface.commit()

func _shard_instance(parent: Node3D,geometry: Mesh,material: Material) -> MeshInstance3D:
	var node := MeshInstance3D.new()
	node.mesh = geometry
	node.material_override = material
	parent.add_child(node)
	return node

## Low chips/punctures one shard; Mid, High and Full reach progressively further along the jagged seams.
# Only the authored soft panels opt in. The structural perimeter and its
# streamed fracture replacements stay solid, as do all ordinary world colliders.
func ballistic_exit(point: Vector3,direction: Vector3,max_distance: float) -> Vector3:
	if not breakable or gone or streamed_breach or max_distance<=0.0:
		return Vector3.INF
	var at := to_local(point)
	var local_dir := global_basis.inverse()*direction
	var half := _wall_size*0.5
	if absf(local_dir.z)<0.18 or absf(absf(at.z)-half.z)>0.026:
		return Vector3.INF
	var exit_z := half.z if local_dir.z>0.0 else -half.z
	var travel := (exit_z-at.z)/local_dir.z
	if travel<=0.035 or travel>max_distance:
		return Vector3.INF
	var exit := at+local_dir*travel
	if absf(exit.x)>half.x or absf(exit.y)>half.y:
		return Vector3.INF
	return to_global(exit)+direction*0.018

func damage_at(amount: float, point: Vector3, impact_size: float = 0.0, tier: int = -1) -> bool:
	if is_queued_for_deletion():
		return false
	if not breakable:
		take_damage(amount)
		return false
	if gone or amount <= 0.0:
		return false
	var local := to_local(point)
	var best := -1
	var nearest := INF
	for i in cells.size():
		# A stale collision can still report a just-removed shard this frame.
		var dist := _cell_gap(cells[i], local, false)
		if dist < nearest:
			nearest = dist
			best = i
	if best < 0:
		return false
	var before := broken_cell_count
	var revision_before := _breach_revision
	if tier >= 0:
		var center := local
		if tier >= 3:
			center.y -= 0.12
		var guaranteed := [0.0, 0.205, 0.375, 0.76]
		var footprint := [0.0, 0.30, 0.50, 0.90]
		var grade := clampi(tier, 0, 3)
		for i in cells.size():
			if cells[i].hp <= 0.0:
				continue
			var gap := _cell_gap(cells[i], center, false)
			if i == best:
				_damage_cell(i, maxf(amount, capacity), local)
			elif grade > 0 and gap < guaranteed[grade]:
				_damage_cell(i, capacity, local)
			elif grade > 0 and gap < footprint[grade]:
				_damage_cell(i, capacity * 0.48, local)
	else:
		for i in cells.size():
			if cells[i].hp <= 0.0:
				continue
			var gap := _cell_gap(cells[i], local, false)
			if i == best:
				_damage_cell(i, amount, local)
			elif impact_size > 0.0 and gap < impact_size:
				_damage_cell(i, amount * 0.48 * (1.0 - gap / impact_size), local)
	if broken_cell_count > before:
		breach_changed.emit()
	if _breach_revision != revision_before:
		breach_state_changed.emit()
	return broken_cell_count > before

## Open only the shards intersecting the rider's clearance, not the whole wall.
## Streamed bays forward to their owner so a seam can clear neighboring bays too.
func motorcycle_breach(point: Vector3, direction: Vector3, feet_y: float) -> bool:
	if streamed_breach and is_instance_valid(get_parent()) and get_parent().has_method(&"motorcycle_breach"):
		return bool(get_parent().call(&"motorcycle_breach", point, direction, feet_y))
	return clear_motorcycle_aperture(point,direction,feet_y)

func clear_motorcycle_aperture(point: Vector3, direction: Vector3, feet_y: float) -> bool:
	if not breakable or gone or is_queued_for_deletion():
		return false
	var face := to_local(point)
	var approach := global_basis.inverse()*direction
	if absf(approach.z)<.22 or absf(face.z)>_wall_size.z*.5+.13:
		return false
	var local_feet := to_local(Vector3(point.x,feet_y,point.z)).y
	var half_width := .57/absf(approach.z)+absf(approach.x/approach.z)*_wall_size.z
	var cut := PackedVector2Array([
		Vector2(face.x-half_width,local_feet-.24),Vector2(face.x+half_width,local_feet-.24),
		Vector2(face.x+half_width,local_feet+2.04),Vector2(face.x-half_width,local_feet+2.04)])
	var before := broken_cell_count
	for i in cells.size():
		var cell := cells[i]
		if cell.hp <= 0.0:
			continue
		var outline := PackedVector2Array()
		var at: Vector3 = cell.at
		for vertex: Vector2 in cell.contour:
			outline.append(vertex+Vector2(at.x,at.y))
		if not Geometry2D.intersect_polygons(cut,outline).is_empty():
			_damage_cell(i,capacity,face)
	if broken_cell_count==before:
		return false
	breach_changed.emit()
	breach_state_changed.emit()
	return true

## Walls occluded by opaque geometry do not receive the blast.
func blast_at(origin: Vector3, radius: float = 1.30, amount: float = 155.0) -> int:
	if is_queued_for_deletion():
		return 0
	if not breakable or gone or not is_inside_tree() or radius <= 0.0 or amount <= 0.0:
		return 0
	var local := to_local(origin)
	var before := broken_cell_count
	var revision_before := _breach_revision
	var space := get_world_3d().direct_space_state
	var excluded: Array[RID] = []
	for player_body in get_tree().get_nodes_in_group("player"):
		if player_body is CollisionObject3D:
			excluded.append(player_body.get_rid())
	var face_z := (_cell_size.z * 0.5 + 0.009) * (1.0 if local.z >= 0.0 else -1.0)
	for i in cells.size():
		if cells[i].hp <= 0.0:
			continue
		var at: Vector3 = cells[i].at
		var gap := _cell_gap(cells[i], local, true)
		if gap >= radius:
			continue
		var relative := Vector2(local.x - at.x, local.y - at.y)
		var near := _nearest_in_contour(relative, cells[i].contour) * 0.97
		var nearest := Vector3(at.x + near.x, at.y + near.y, face_z)
		var visible := false
		# Check both the nearest exposed face and center so thin rails do not shield a whole tile.
		for sample: Vector3 in [nearest, Vector3(at.x, at.y, face_z)]:
			var ray := PhysicsRayQueryParameters3D.create(origin, to_global(sample), 1, excluded)
			ray.hit_from_inside = true
			var blocker := space.intersect_ray(ray)
			if blocker.is_empty():
				visible = true
				break
		if visible:
			_damage_cell(i, amount * (1.0 - gap / radius), local)
	if broken_cell_count > before:
		breach_changed.emit()
	if _breach_revision != revision_before:
		breach_state_changed.emit()
	return broken_cell_count - before

func _nearest_in_contour(relative: Vector2, contour: PackedVector2Array) -> Vector2:
	if Geometry2D.is_point_in_polygon(relative, contour):
		return relative
	var nearest := contour[0]
	var best := INF
	for i in contour.size():
		var edge := Geometry2D.get_closest_point_to_segment(relative, contour[i], contour[(i + 1) % contour.size()])
		var dist := edge.distance_squared_to(relative)
		if dist < best:
			nearest = edge
			best = dist
	return nearest

func _cell_gap(cell: Dictionary, point: Vector3, include_depth: bool) -> float:
	var at: Vector3 = cell.at
	var relative := Vector2(point.x - at.x, point.y - at.y)
	var gap := _nearest_in_contour(relative, cell.contour) - relative
	return Vector3(gap.x, gap.y, maxf(0.0, absf(point.z - at.z) - _cell_size.z * 0.5) if include_depth else 0.0).length()

func _damage_cell(index: int, amount: float, local_impact: Vector3) -> void:
	var cell := cells[index]
	if cell.hp <= 0.0 or amount <= 0.0:
		return
	cell.hp = maxf(0.0, cell.hp - amount)
	_breach_revision += 1
	if cell.hp > 0.0:
		if cell.hp <= capacity * 0.60:
			cell.face.material_override = _cracked_material
		return
	cell.visual.hide()
	cell.collider.set_deferred("disabled", true)
	broken_cell_count += 1
	_spawn_debris(index, cell.at, local_impact)
	if broken_cell_count == cells.size():
		gone = true
		disabled.emit()

func _spawn_debris(index: int, at: Vector3, impact: Vector3) -> void:
	if streamed_breach:
		for i in range(_stream_debris.size()-1,-1,-1):
			var prior: RigidBody3D = _stream_debris[i].get_ref()
			if not is_instance_valid(prior) or prior.is_queued_for_deletion():
				_stream_debris.remove_at(i)
		if _stream_debris.size()>=STREAM_DEBRIS_CAP:
			var recycled: RigidBody3D = _stream_debris.pop_front().get_ref()
			if is_instance_valid(recycled):
				recycled.hide()
				recycled.collision_layer = 0
				recycled.collision_mask = 0
				recycled.queue_free()
	# One persistent, small physical piece per lost cell: an authored maximum of 35.
	var direction := -1.0 if impact.z >= at.z else 1.0
	var contour := _scaled_contour(cells[index].contour, Vector2(0.72, 0.68))
	var depth := _cell_size.z * (0.43 + 0.13 * absf(sin(index * 1.71)))
	var chunk := RigidBody3D.new()
	chunk.name = "BreachFragment_%02d" % index
	chunk.collision_layer = DEBRIS_LAYER
	chunk.collision_mask = 1
	chunk.position = at + Vector3(0, 0, direction * (_cell_size.z * 0.5 + depth))
	chunk.rotation.z = sin(index * 2.1) * 0.36
	chunk.mass = 0.24
	chunk.linear_damp = 1.25
	chunk.angular_damp = 2.0
	chunk.can_sleep = true
	chunk.continuous_cd = true
	var hitbox := CollisionShape3D.new()
	hitbox.shape = _shard_hull(contour, depth)
	chunk.add_child(hitbox)
	_shard_mesh(chunk, contour, depth, _debris_material)
	_shard_mesh(chunk, _scaled_contour(contour, Vector2.ONE * 0.86), depth + 0.003, _cracked_material)
	debris.add_child(chunk)
	if streamed_breach:
		_stream_debris.append(weakref(chunk))
	chunk.linear_velocity = Vector3(clampf((at.x - impact.x) * 1.5, -1.8, 1.8), 0.9, direction * 2.1)
	chunk.angular_velocity = Vector3(2.9, sin(index * 1.9) * 3.0, cos(index * 2.3) * 4.0)

## Load an already damaged streamed panel without replaying impact FX or physics.
func restore_breach_health(snapshot: Array) -> void:
	if not breakable or snapshot.size() != cells.size():
		return
	broken_cell_count = 0
	for index in cells.size():
		var cell := cells[index]
		cell.hp = clampf(float(snapshot[index]),0.0,capacity)
		cell.visual.visible = cell.hp > 0.0
		cell.collider.set_deferred(&"disabled",cell.hp <= 0.0)
		cell.face.material_override = _cracked_material if cell.hp <= capacity * 0.60 else cell.material
		broken_cell_count += int(cell.hp <= 0.0)
	gone = broken_cell_count == cells.size()

func breach_health_snapshot() -> Array:
	var snapshot := []
	snapshot.resize(cells.size())
	for index in cells.size():
		snapshot[index] = cells[index].hp
	return snapshot

func _material(accent: Color, emission := 0.0) -> StandardMaterial3D:
	var material := StandardMaterial3D.new()
	material.albedo_color = accent
	material.roughness = 0.67
	material.emission_enabled = emission > 0.0
	material.emission = accent
	material.emission_energy_multiplier = emission
	return material

func _disc(parent: Node3D, radius: float, width: float, at: Vector3, mat: Material, faces: int) -> MeshInstance3D:
	var model := MeshInstance3D.new()
	var disc := CylinderMesh.new()
	disc.top_radius = radius
	disc.bottom_radius = radius
	disc.height = width
	disc.radial_segments = faces
	disc.rings = 1
	model.mesh = disc
	model.material_override = mat
	model.rotation.x = PI * 0.5
	model.position = at
	parent.add_child(model)
	# Use the actual polygon and finite depth of each stacked disc. The old
	# radius/total-depth cylinder blocked space beyond the rear and beside
	# the raised rings despite there being no plate at those positions.
	var key := Vector3(radius, width, float(faces))
	if not _disc_shapes.has(key):
		_disc_shapes[key] = disc.create_convex_shape(true, false)
	var hit := _collide(self, _disc_shapes[key] as Shape3D, at)
	hit.rotation.x = model.rotation.x
	_plate_parts.append(hit)
	if not is_instance_valid(shape):
		shape = hit
	return model

func take_damage(amount: float) -> void:
	if breakable:
		damage_at(amount, global_position)
		return
	if gone:
		return
	health = maxf(0.0, health - maxf(amount, 0.0))
	ring.emission_energy_multiplier = 2.1
	if _hit_flash != null:
		_hit_flash.kill()
	_hit_flash = create_tween()
	_hit_flash.tween_property(ring, "emission_energy_multiplier", 0.75, 0.18)
	if health <= 0.0:
		_down()

func restore() -> void:
	if _hit_flash != null:
		_hit_flash.kill()
		_hit_flash = null
	ring.emission_energy_multiplier = 0.75
	gone = false
	health = capacity
	plate.show()
	for collider in _plate_parts:
		collider.set_deferred("disabled", false)
	broken_cell_count = 0
	for cell in cells:
		cell.hp = capacity
		cell.face.material_override = cell.material
		cell.visual.show()
	if is_instance_valid(debris):
		for chunk in debris.get_children():
			debris.remove_child(chunk)
			chunk.queue_free()

func _down() -> void:
	if gone:
		return
	gone = true
	plate.hide()
	for collider in _plate_parts:
		collider.set_deferred("disabled", true)
	disabled.emit()

func _plate_box(size: Vector3, at: Vector3) -> CollisionShape3D:
	var bounds := BoxShape3D.new()
	bounds.size = size
	var collider := _collide(self, bounds, at)
	_plate_parts.append(collider)
	return collider

func _solid_box(body: StaticBody3D, size: Vector3, at: Vector3, material: Material) -> void:
	var bounds := BoxShape3D.new()
	bounds.size = size
	_collide(body, bounds, at)
	_box(body, size, at, material)

func _collide(body: StaticBody3D, bounds: Shape3D, at: Vector3) -> CollisionShape3D:
	var collider := CollisionShape3D.new()
	collider.shape = bounds
	collider.position = at
	body.add_child(collider)
	return collider

func _box(parent: Node3D, size: Vector3, at: Vector3, mat: Material) -> MeshInstance3D:
	var model := MeshInstance3D.new()
	var cube := BoxMesh.new()
	cube.size = size
	model.mesh = cube
	model.material_override = mat
	model.position = at
	parent.add_child(model)
	return model
