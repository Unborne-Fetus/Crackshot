extends CharacterBody3D

signal defeated

var health := 140.0
var spawn_pos := Vector3.ZERO
var enabled := true
var active := false:
	set(value):
		active = value
		if not active:
			velocity = Vector3.ZERO
var player: Node3D
var visor: StandardMaterial3D
var body_mat: StandardMaterial3D
var cannon: Node3D
var trace: MeshInstance3D
var trace_strength := 0.0
var cooldown := 1.2
var warning := 0.0
var strafe_sign := 1.0
var side_timer := 0.0
var phase := 0.0
var leg_left: Node3D
var leg_right: Node3D
var collision: CollisionShape3D

func _ready() -> void:
	collision_layer = 2
	collision_mask = 1
	add_to_group("arena_enemy")
	spawn_pos = global_position
	collision = CollisionShape3D.new()
	var bounds := CapsuleShape3D.new()
	bounds.height = 1.52
	bounds.radius = 0.42
	collision.position.y = 0.80
	collision.shape = bounds
	add_child(collision)

	var kit := _mat(Color(0.105, 0.13, 0.15), 0.0, 0.58)
	body_mat = _mat(Color(0.51, 0.21, 0.115), 0.0, 0.36)
	var frame := _mat(Color(0.29, 0.34, 0.365), 0.0, 0.74)
	visor = _mat(Color(1.0, 0.34, 0.17), 1.2, 0.1)
	_box(self, Vector3(0.78, 0.43, 0.48), Vector3(0, 1.00, 0.0), body_mat)
	_box(self, Vector3(0.51, 0.22, 0.44), Vector3(0, 1.35, -0.02), frame)
	_box(self, Vector3(0.41, 0.072, 0.038), Vector3(0, 1.34, -0.25), visor)
	_box(self, Vector3(0.61, 0.15, 0.36), Vector3(0, 0.74, 0.00), kit)
	_box(self, Vector3(0.17, 0.36, 0.37), Vector3(-0.44, 1.02, 0.01), frame)
	_box(self, Vector3(0.17, 0.36, 0.37), Vector3(0.44, 1.02, 0.01), frame)
	for i in 3:
		_box(self, Vector3(0.33, 0.038, 0.036), Vector3(0.02, 0.91 + i * 0.081, -0.248), kit)
	var antenna := _box(self, Vector3(0.028, 0.32, 0.028), Vector3(0.22, 1.53, 0.10), kit)
	antenna.rotation.z = -0.18
	_box(self, Vector3(0.08, 0.08, 0.08), Vector3(0.245, 1.70, 0.10), visor)

	leg_left = Node3D.new()
	leg_right = Node3D.new()
	var feet: Array[Node3D] = [leg_left, leg_right]
	for i in feet.size():
		var leg := feet[i]
		leg.position = Vector3(-0.19 if i == 0 else 0.19, 0.58, 0)
		add_child(leg)
		_box(leg, Vector3(0.22, 0.30, 0.21), Vector3(0, -0.11, 0), body_mat)
		_box(leg, Vector3(0.17, 0.27, 0.17), Vector3(0, -0.37, 0), frame)
		_box(leg, Vector3(0.29, 0.13, 0.38), Vector3(0, -0.52, -0.09), kit)
		_box(leg, Vector3(0.19, 0.04, 0.07), Vector3(0, -0.46, -0.22), visor)

	cannon = Node3D.new()
	cannon.position = Vector3(0.43, 0.98, -0.07)
	add_child(cannon)
	_box(cannon, Vector3(0.24, 0.24, 0.65), Vector3(0, 0, -0.25), kit)
	_box(cannon, Vector3(0.11, 0.10, 0.36), Vector3(0, 0, -0.57), frame)
	_box(cannon, Vector3(0.08, 0.06, 0.038), Vector3(0, 0.03, -0.754), visor)
	trace = _box(self, Vector3(0.039, 0.039, 1), Vector3.ZERO, _mat(Color(1.0, 0.30, 0.12), 1.8, 0.0))
	trace.top_level = true
	trace.hide()
	active = true

func reset_enemy() -> void:
	global_position = spawn_pos
	velocity = Vector3.ZERO
	health = 140.0
	warning = 0.0
	cooldown = 1.2
	trace_strength = 0.0
	enabled = true
	visible = true
	trace.hide()
	collision.set_deferred("disabled", false)

func take_damage(amount: float) -> void:
	if not enabled:
		return
	health = maxf(0.0, health - maxf(amount, 0.0))
	if health > 0:
		body_mat.emission_enabled = true
		body_mat.emission = Color(0.85, 0.22, 0.1)
		body_mat.emission_energy_multiplier = 0.45
		create_tween().tween_property(body_mat, "emission_energy_multiplier", 0.0, 0.20)
		return
	enabled = false
	hide()
	trace.hide()
	collision.set_deferred("disabled", true)
	defeated.emit()

func _physics_process(delta: float) -> void:
	if not active or not enabled:
		return
	if trace_strength > 0.0:
		trace_strength -= delta
		if trace_strength <= 0.0:
			trace.hide()

	if not is_instance_valid(player):
		player = get_tree().get_first_node_in_group("player") as Node3D
	if not is_instance_valid(player) or player.get("active") == false:
		return

	var offset := player.global_position - global_position
	offset.y = 0.0
	var distance := offset.length()
	var direction := offset.normalized()
	if distance > 0.1:
		var yaw := atan2(-direction.x, -direction.z)
		rotation.y = lerp_angle(rotation.y, yaw, 1.0 - exp(-13.0 * delta))

	side_timer -= delta
	if side_timer <= 0.0:
		side_timer = 1.65
		strafe_sign *= -1.0

	var goal := Vector3.ZERO
	var sideways := direction.cross(Vector3.UP) * strafe_sign
	if distance > 8.0:
		goal = direction + sideways * 0.44
	elif distance < 4.3:
		goal = -direction + sideways * 0.50
	else:
		goal = sideways * 0.75
	if distance > 29.0:
		goal *= 0.35
	if warning > 0:
		goal *= 0.42

	velocity.x = move_toward(velocity.x, goal.x * 4.5, 14.0 * delta)
	velocity.z = move_toward(velocity.z, goal.z * 4.5, 14.0 * delta)
	velocity.y = 0.0 if is_on_floor() else velocity.y - 18.0 * delta
	move_and_slide()
	if is_on_wall() and side_timer > 0.35:
		side_timer = 0.28
		strafe_sign *= -1.0

	var stride := Vector2(velocity.x, velocity.z).length() / 4.5
	phase += delta * 12.0
	leg_left.rotation.x = sin(phase) * stride * 0.22
	leg_right.rotation.x = -leg_left.rotation.x

	cooldown = maxf(0, cooldown - delta)
	if warning > 0.0:
		warning -= delta
		visor.emission_energy_multiplier = 3.2 + sin(phase * 4.0) * 0.9
		if warning <= 0:
			_shoot(_player_center())
			cooldown = 1.65
	elif cooldown <= 0.0 and distance < 21.0 and _visible_target(_player_center()):
		warning = 0.44
	else:
		visor.emission_energy_multiplier = 1.2

func _player_center() -> Vector3:
	return player.global_position + Vector3.UP * 0.90

func _visible_target(destination: Vector3) -> bool:
	var start := cannon.global_position - cannon.global_basis.z * 0.83
	var query := PhysicsRayQueryParameters3D.create(start, destination, 1, [get_rid()])
	var impact := get_world_3d().direct_space_state.intersect_ray(query)
	return impact.is_empty() or impact.get("collider") == player

func _shoot(destination: Vector3) -> void:
	var start := cannon.global_position - cannon.global_basis.z * 0.84
	var hit := _visible_target(destination)
	if hit and player.has_method("take_damage"):
		player.call("take_damage", 12.0)
	var end := destination if hit else start + (destination - start).normalized() * 2.5
	trace.global_position = (start + end) * 0.5
	if start.distance_squared_to(end) > 0.001:
		trace.look_at(end, Vector3.UP)
		trace.scale = Vector3(1.0, 1.0, start.distance_to(end))
		trace.show()
		trace_strength = 0.095
	visor.emission_energy_multiplier = 1.2

func _mat(color: Color, energy: float, metal: float) -> StandardMaterial3D:
	var mat := StandardMaterial3D.new()
	mat.albedo_color = color
	mat.roughness = 0.72
	mat.metallic = metal
	mat.emission_enabled = energy > 0.0
	mat.emission = color
	mat.emission_energy_multiplier = energy
	return mat

func _box(parent: Node3D, size: Vector3, at: Vector3, mat: Material) -> MeshInstance3D:
	var part := MeshInstance3D.new()
	var box := BoxMesh.new()
	box.size = size
	part.mesh = box
	part.material_override = mat
	part.position = at
	parent.add_child(part)
	return part
