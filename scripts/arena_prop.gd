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
var gone := false
var _hit_flash: Tween

func setup(size: Vector3, surface: Material, accent: Color, is_breakable: bool, max_health: float) -> void:
	breakable = is_breakable
	capacity = max_health
	health = capacity
	plate = Node3D.new()
	plate.name = "Intact"
	add_child(plate)
	shape = CollisionShape3D.new()
	var bounds := BoxShape3D.new()
	bounds.size = size
	shape.shape = bounds
	add_child(shape)
	_box(plate, size, Vector3.ZERO, surface)
	ring = StandardMaterial3D.new()
	ring.albedo_color = accent
	ring.emission_enabled = true
	ring.emission = accent
	ring.emission_energy_multiplier = 0.75
	if breakable:
		for x in [-0.32, 0.0, 0.32]:
			_box(plate, Vector3(size.x * 0.18, 0.07, 0.025), Vector3(x * size.x, size.y * 0.24, size.z * 0.5 + 0.018), ring)
		_box(plate, Vector3(size.x * 0.94, 0.04, 0.024), Vector3(0.0, -size.y * 0.35, size.z * 0.5 + 0.019), ring)
		debris = Node3D.new()
		debris.name = "BreachShell"
		add_child(debris)
		for i in 5:
			var piece := _box(debris, Vector3(size.x * (0.22 + 0.025 * i), 0.10, 0.19), Vector3((float(i) - 2.0) * size.x * 0.16, -size.y * 0.5 + 0.08, -0.12 - 0.16 * i), surface)
			piece.rotation.y = 0.24 * float(i - 2)
		debris.hide()
	else:
		_box(plate, Vector3(size.x * 0.84, size.y * 0.78, 0.06), Vector3(0, 0, size.z * 0.5), ring)
		_box(plate, Vector3(size.x * 0.68, size.y * 0.59, 0.06), Vector3(0, 0, size.z * 0.5 + 0.04), surface)
		indicator = _box(plate, Vector3(size.x * 0.36, size.y * 0.29, 0.08), Vector3(0, 0, size.z * 0.5 + 0.08), ring)
		_box(plate, Vector3(0.07, size.y * 0.42, 0.05), Vector3(0, -size.y * 0.67, 0), surface)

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
	shape.set_deferred("disabled", false)
	if is_instance_valid(debris):
		debris.hide()

func _down() -> void:
	if gone:
		return
	gone = true
	plate.hide()
	shape.set_deferred("disabled", true)
	if is_instance_valid(debris):
		debris.show()
	disabled.emit()

func _box(parent: Node3D, size: Vector3, at: Vector3, mat: Material) -> MeshInstance3D:
	var model := MeshInstance3D.new()
	var cube := BoxMesh.new()
	cube.size = size
	model.mesh = cube
	model.material_override = mat
	model.position = at
	parent.add_child(model)
	return model
