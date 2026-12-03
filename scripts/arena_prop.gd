extends StaticBody3D

signal disabled
signal breach_changed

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
var cells: Array[Dictionary] = []
var broken_cell_count := 0
var _cell_size: Vector3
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
		# Cover the actual rounded body and the raised scoring rings.
		var face := CylinderShape3D.new()
		face.radius = size.x * 0.514
		face.height = size.z + 0.144
		shape = _collide(self, face, Vector3(0, 0, 0.072))
		shape.rotation.x = PI * 0.5
		_plate_parts.append(shape)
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
		_box(plate, Vector3(0.043, 0.085, 0.12), Vector3(sign_x * size.x * 0.503, 0, 0.021), ring)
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
	_cell_size = Vector3(size.x / CELL_COLUMNS, size.y / CELL_ROWS, size.z)
	_debris_material = surface
	_cracked_material = _material(Color("#6e4638"))
	var slate := _material(Color("#294754"))
	var dark := _material(Color("#192c36"))
	var edges := _material(Color("#aa795d"))
	var visual_size := _cell_size - Vector3(0.012, 0.012, 0.012)
	var z := _cell_size.z * 0.5
	for row in CELL_ROWS:
		for column in CELL_COLUMNS:
			var at := Vector3((column + 0.5) * _cell_size.x - size.x * 0.5, (row + 0.5) * _cell_size.y - size.y * 0.5, 0.0)
			var visual := Node3D.new()
			visual.name = "FrangibleCell_%d_%d" % [column, row]
			plate.add_child(visual)
			visual.position = at
			_box(visual, visual_size, Vector3.ZERO, surface)
			var face := _box(visual, Vector3(visual_size.x * 0.91, visual_size.y * 0.88, 0.019), Vector3(0, 0, z), dark if (column + row) % 3 == 0 else slate)
			_box(visual, Vector3(visual_size.x * 0.70, 0.023, 0.016), Vector3(0, visual_size.y * 0.36, z + 0.010), edges)
			if row == 2:
				var mark := _box(visual, Vector3(0.068, visual_size.y * 0.60, 0.012), Vector3(0, 0, z + 0.014), ring)
				mark.rotation.z = -0.58
			var collider := _plate_box(_cell_size, at)
			cells.append({"at": at, "visual": visual, "face": face, "material": face.material_override, "collider": collider, "hp": capacity})
	debris = Node3D.new()
	debris.name = "PhysicalBreachDebris"
	add_child(debris)

## Only the struck cell and cells overlapping the fictional impact footprint take damage.
func damage_at(amount: float, point: Vector3, impact_size: float = 0.0) -> bool:
	if not breakable:
		take_damage(amount)
		return false
	if gone or amount <= 0.0:
		return false
	var local := to_local(point)
	var best := -1
	var nearest := INF
	for i in cells.size():
		# Deferred collision changes may still report a just-removed cell for this shot.
		var at: Vector3 = cells[i].at
		var dist := Vector2(at.x - local.x, at.y - local.y).length_squared()
		if dist < nearest:
			nearest = dist
			best = i
	if best < 0:
		return false
	var before := broken_cell_count
	# Keep the closest cell deterministic even when impact is on a shared seam.
	for i in cells.size():
		if cells[i].hp <= 0.0:
			continue
		var gap := _cell_gap(cells[i].at, local, false)
		if i == best:
			_damage_cell(i, amount, local)
		elif impact_size > 0.0 and gap < impact_size:
			_damage_cell(i, amount * 0.48 * (1.0 - gap / impact_size), local)
	if broken_cell_count > before:
		breach_changed.emit()
	return broken_cell_count > before

## Walls occluded by opaque geometry do not receive the blast.
func blast_at(origin: Vector3, radius: float = 1.30, amount: float = 155.0) -> int:
	if not breakable or gone or not is_inside_tree() or radius <= 0.0 or amount <= 0.0:
		return 0
	var local := to_local(origin)
	var before := broken_cell_count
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
		var gap := _cell_gap(at, local, true)
		if gap >= radius:
			continue
		var half := _cell_size * 0.46
		var nearest := Vector3(clampf(local.x, at.x - half.x, at.x + half.x), clampf(local.y, at.y - half.y, at.y + half.y), face_z)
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
	return broken_cell_count - before

func _cell_gap(at: Vector3, point: Vector3, include_depth: bool) -> float:
	var d := (point - at).abs() - _cell_size * 0.5
	return Vector3(maxf(0.0, d.x), maxf(0.0, d.y), maxf(0.0, d.z) if include_depth else 0.0).length()

func _damage_cell(index: int, amount: float, local_impact: Vector3) -> void:
	var cell := cells[index]
	if cell.hp <= 0.0 or amount <= 0.0:
		return
	cell.hp = maxf(0.0, cell.hp - amount)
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
	# One persistent, small physical piece per lost cell: an authored maximum of 35.
	var direction := -1.0 if impact.z >= at.z else 1.0
	var size := _cell_size * Vector3(0.67, 0.59, 0.48)
	var chunk := RigidBody3D.new()
	chunk.name = "BreachFragment_%02d" % index
	chunk.collision_layer = DEBRIS_LAYER
	chunk.collision_mask = 1
	chunk.position = at + Vector3(0, 0, direction * (_cell_size.z * 0.5 + size.z))
	chunk.rotation.z = sin(index * 2.1) * 0.36
	chunk.mass = 0.24
	chunk.linear_damp = 1.25
	chunk.angular_damp = 2.0
	chunk.can_sleep = true
	chunk.continuous_cd = true
	var bounds := BoxShape3D.new()
	bounds.size = size
	var hitbox := CollisionShape3D.new()
	hitbox.shape = bounds
	chunk.add_child(hitbox)
	_box(chunk, size, Vector3.ZERO, _debris_material)
	_box(chunk, Vector3(size.x * 0.72, 0.018, 0.011), Vector3(0, size.y * 0.27, size.z * 0.5), _cracked_material)
	debris.add_child(chunk)
	chunk.linear_velocity = Vector3(clampf((at.x - impact.x) * 1.5, -1.8, 1.8), 0.9, direction * 2.1)
	chunk.angular_velocity = Vector3(2.9, sin(index * 1.9) * 3.0, cos(index * 2.3) * 4.0)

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
