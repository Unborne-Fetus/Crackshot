extends StaticBody3D

signal disabled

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

func setup(size: Vector3, surface: Material, accent: Color, is_breakable: bool, max_health: float, support_y: float = -0.04) -> void:
	breakable = is_breakable
	capacity = max_health
	health = capacity
	plate = Node3D.new()
	plate.name = "Intact"
	add_child(plate)
	ring = _material(accent, 0.75)
	if breakable:
		shape = _plate_box(size, Vector3.ZERO)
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
	var dark := _material(Color("#1b333e"))
	var edges := _material(Color("#876758"))
	_box(plate, size, Vector3.ZERO, surface)
	var z := size.z * 0.5
	_box(plate, Vector3(size.x * 0.90, size.y * 0.80, 0.039), Vector3(0, 0, z), dark)
	for sign_y: float in [-1.0, 1.0]:
		_box(plate, Vector3(size.x * 0.95, 0.073, 0.038), Vector3(0, sign_y * size.y * 0.41, z + 0.028), edges)
	for i in 11:
		var panel_x := (float(i) - 5.0) * size.x * 0.075
		var rib := _box(plate, Vector3(0.103, 0.47, 0.028), Vector3(panel_x, -size.y * 0.20, z + 0.031), edges)
		rib.rotation.z = -0.66
	for x: float in [-0.32, 0.0, 0.32]:
		_box(plate, Vector3(size.x * 0.17, 0.059, 0.035), Vector3(x * size.x, size.y * 0.27, z + 0.039), ring)
	for sign_x: float in [-1.0, 1.0]:
		_box(plate, Vector3(0.08, size.y * 0.86, 0.038), Vector3(sign_x * size.x * 0.45, 0, z + 0.027), edges)
	debris = Node3D.new()
	debris.name = "BreachShell"
	add_child(debris)
	for i in 7:
		var depth := -0.12 - 0.14 * i
		var at := Vector3((float(i) - 3.0) * size.x * 0.116, -size.y * 0.5 + 0.085, depth)
		var piece := _box(debris, Vector3(size.x * (0.105 + 0.024 * i), 0.11, 0.17), at, surface)
		piece.rotation.y = 0.31 * float(i - 3)
		piece.rotation.z = 0.05 * sin(float(i))
	_box(debris, Vector3(0.8, 0.085, 0.10), Vector3(0.2, -size.y * 0.46, -0.5), edges)
	debris.hide()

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

func blast_break() -> bool:
	if not breakable or gone:
		return false
	_down()
	return true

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
	if is_instance_valid(debris):
		debris.hide()

func _down() -> void:
	if gone:
		return
	gone = true
	plate.hide()
	for collider in _plate_parts:
		collider.set_deferred("disabled", true)
	if is_instance_valid(debris):
		debris.show()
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
