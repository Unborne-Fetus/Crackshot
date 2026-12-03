extends CharacterBody3D

signal defeated

const SIGHT_MASK := 1
const GUARD_RADIUS := 10.0
const PERSONAL_SPACE := 2.3

var max_health := 140.0
var health := 140.0
var spawn_pos := Vector3.ZERO
# Authored room limits keep guards off the connecting threshold even with a clear shot.
var arena_min_z: float = -INF
var arena_max_z: float = INF
var _spawn_yaw := 0.0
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
var spawn_delay := 1.2
var attack_damage := 12.0
var attack_repeat_delay := 1.65
var notice_radius := 30.0
var warning := 0.0
var strafe_sign := 1.0
var side_timer := 0.0
var phase := 0.0
var leg_left: Node3D
var leg_right: Node3D
var collision: CollisionShape3D
var _finisher_torso: Node3D
var _finisher_held := false
var _finisher_yaw := 0.0

func _ready() -> void:
	collision_layer = 2
	collision_mask = 3
	add_to_group("arena_enemy")
	spawn_pos = global_position
	_spawn_yaw = rotation.y
	health = max_health
	collision = CollisionShape3D.new()
	var bounds := CapsuleShape3D.new()
	bounds.height = 1.52
	bounds.radius = 0.42
	collision.position.y = 0.80
	collision.shape = bounds
	add_child(collision)

	var kit := _mat(Color("#10232d"), 0.0, 0.37)
	body_mat = _mat(Color("#526975"), 0.0, 0.24)
	var frame := _mat(Color("#96a5a5"), 0.0, 0.32)
	var porcelain := _mat(Color("#dfd6bf"), 0.0, 0.08)
	var trim := _mat(Color("#c46237"), 0.02, 0.28)
	var cold_led := _mat(Color("#6de9e0"), 0.64, 0.06)
	var visor_color := Color("#80f3d0") if max_health < 100.0 else (Color("#fb5356") if max_health > 180.0 else Color("#ffaa56"))
	visor = _mat(visor_color, 1.22, 0.10)
	_finisher_torso = Node3D.new()
	_finisher_torso.name = "SuspendedTorso"
	_finisher_torso.position.y = 0.76
	add_child(_finisher_torso)
	# Model only; original capsule, navigation and timing remain intact.
	_shell(self, Vector3(0.73, 0.40, 0.47), Vector3(0, 1.00, 0.0), body_mat, 0.085)
	_shell(self, Vector3(0.71, 0.23, 0.12), Vector3(0, 1.08, -0.249), porcelain, 0.053)
	_shell(self, Vector3(0.51, 0.14, 0.09), Vector3(0, 0.897, -0.239), kit, 0.036)
	_shell(self, Vector3(0.52, 0.252, 0.46), Vector3(0, 1.349, -0.024), porcelain, 0.067)
	_shell(self, Vector3(0.43, 0.118, 0.081), Vector3(0, 1.338, -0.264), kit, 0.033)
	_box(self, Vector3(0.295, 0.041, 0.023), Vector3(0, 1.34, -0.318), visor)
	for x: float in [-0.17, 0.17]:
		_box(self, Vector3(0.030, 0.055, 0.024), Vector3(x, 1.34, -0.314), visor)
	for x: float in [-0.41, 0.41]:
		_shell(self, Vector3(0.27, 0.36, 0.43), Vector3(x, 1.046, 0.031), body_mat, 0.063)
		_shell(self, Vector3(0.239, 0.19, 0.076), Vector3(x, 1.113, -0.200), porcelain, 0.047)
		_box(self, Vector3(0.045, 0.120, 0.028), Vector3(x, 1.067, -0.246), trim)
		_cylinder(self, 0.093, 0.09, Vector3(x * 1.27, 0.923, 0.032), frame, Vector3(0, 0, PI / 2.0))
	_shell(self, Vector3(0.60, 0.169, 0.35), Vector3(0, 0.747, 0.0), kit, 0.045)
	_box(self, Vector3(0.256, 0.032, 0.033), Vector3(0, 0.843, -0.295), cold_led)
	for i in 3:
		_box(self, Vector3(0.19, 0.019, 0.016), Vector3(0.17, 0.900 + i * 0.043, 0.244), cold_led)
		_box(self, Vector3(0.19, 0.019, 0.016), Vector3(-0.17, 0.900 + i * 0.043, 0.244), cold_led)
	var antenna := _box(self, Vector3(0.023, 0.26, 0.023), Vector3(0.21, 1.52, 0.124), kit)
	antenna.rotation.z = -0.18
	_shell(self, Vector3(0.076, 0.064, 0.090), Vector3(0.246, 1.655, 0.124), visor, 0.017)

	if max_health > 180.0:
		var heavy_plate := _mat(Color("#733e38"), 0.04, 0.37)
		for side: float in [-1.0, 1.0]:
			_shell(self, Vector3(0.31, 0.24, 0.41), Vector3(side * 0.51, 1.17, -0.016), heavy_plate, 0.054)
		_shell(self, Vector3(0.48, 0.116, 0.067), Vector3(0.0, 1.196, -0.31), heavy_plate, 0.012)

	leg_left = Node3D.new()
	leg_right = Node3D.new()
	var feet: Array[Node3D] = [leg_left, leg_right]
	for i in feet.size():
		var leg := feet[i]
		var side := -1.0 if i == 0 else 1.0
		leg.position = Vector3(side * 0.18, 0.58, 0)
		add_child(leg)
		_shell(leg, Vector3(0.222, 0.309, 0.208), Vector3(0, -0.095, 0), body_mat, 0.039)
		_shell(leg, Vector3(0.216, 0.120, 0.103), Vector3(0, -0.234, -0.098), porcelain, 0.026)
		_cylinder(leg, 0.082, 0.075, Vector3(side * 0.118, -0.273, 0.0), frame, Vector3(0, 0, PI / 2.0))
		_shell(leg, Vector3(0.171, 0.241, 0.151), Vector3(0, -0.382, 0), frame, 0.026)
		_box(leg, Vector3(0.055, 0.169, 0.024), Vector3(0, -0.379, -0.09), kit)
		_shell(leg, Vector3(0.284, 0.127, 0.375), Vector3(0, -0.527, -0.088), kit, 0.025)
		_box(leg, Vector3(0.166, 0.024, 0.07), Vector3(0, -0.471, -0.209), visor)

	cannon = Node3D.new()
	cannon.position = Vector3(0.43, 0.98, -0.07)
	add_child(cannon)
	_shell(cannon, Vector3(0.26, 0.26, 0.65), Vector3(0, 0.0, -0.25), kit, 0.063)
	_shell(cannon, Vector3(0.283, 0.16, 0.19), Vector3(0, 0.022, -0.24), trim, 0.035)
	_cylinder(cannon, 0.057, 0.365, Vector3(0, 0.0, -0.573), frame, Vector3(PI / 2.0, 0, 0))
	_cylinder(cannon, 0.075, 0.083, Vector3(0, 0, -0.716), kit, Vector3(PI / 2.0, 0, 0))
	_cylinder(cannon, 0.047, 0.012, Vector3(0, 0, -0.761), visor, Vector3(PI / 2.0, 0, 0))
	for item: Node in get_children():
		if item == cannon or item is MeshInstance3D:
			item.reparent(_finisher_torso, true)
	trace = _box(self, Vector3(0.039, 0.039, 1), Vector3.ZERO, _mat(Color(1.0, 0.30, 0.12), 1.8, 0.0))
	trace.top_level = true
	trace.hide()
	cooldown = spawn_delay
	active = true

func aim_point() -> Vector3:
	return global_position + Vector3.UP * 0.97

func can_lock() -> bool:
	return enabled and visible

func reset_enemy() -> void:
	global_position = spawn_pos
	rotation.y = _spawn_yaw
	strafe_sign = 1.0
	side_timer = 0.0
	phase = 0.0
	visor.emission_energy_multiplier = 1.2
	velocity = Vector3.ZERO
	health = max_health
	_finisher_held = false
	_finisher_torso.rotation = Vector3.ZERO
	_finisher_torso.position = Vector3(0.0, 0.76, 0.0)
	leg_left.rotation = Vector3.ZERO
	leg_right.rotation = Vector3.ZERO
	warning = 0.0
	cooldown = spawn_delay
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
	if not _finisher_held:
		hide()
	trace.hide()
	collision.set_deferred("disabled", true)
	defeated.emit()

func begin_finisher(actor_at: Vector3) -> void:
	_finisher_held = true
	velocity = Vector3.ZERO
	warning = 0.0
	trace_strength = 0.0
	trace.hide()
	visor.emission_energy_multiplier = 1.2
	var face := actor_at - global_position
	_finisher_yaw = atan2(-face.x, -face.z)

func pose_finisher(brace: float, shock: float, drop: float) -> void:
	if not _finisher_held:
		return
	var shutdown: float = drop if not enabled else 0.0
	global_rotation.y = lerp_angle(global_rotation.y, _finisher_yaw, 0.16)
	_finisher_torso.position = Vector3(-0.07 * brace - 0.19 * shutdown, 0.76 - 0.07 * brace - 0.58 * shutdown, -0.10 * brace + 0.15 * shutdown)
	_finisher_torso.rotation = Vector3(0.35 * brace - 0.48 * shock - 0.63 * shutdown, 0.17 * brace, -0.27 * brace + 0.42 * shock - 0.49 * shutdown)
	leg_left.rotation.x = 0.16 * brace + 0.32 * shutdown
	leg_right.rotation.x = -0.18 * brace - 0.47 * shutdown
	if not enabled:
		visor.emission_energy_multiplier = maxf(0.0, 0.7 + 0.8 * shock - shutdown)

func end_finisher() -> void:
	if not _finisher_held:
		return
	_finisher_held = false
	if not enabled:
		hide()
		return
	_finisher_torso.rotation = Vector3.ZERO
	_finisher_torso.position = Vector3(0, 0.76, 0)
	leg_left.rotation = Vector3.ZERO
	leg_right.rotation = Vector3.ZERO
	cooldown = maxf(0.35, cooldown)

func _physics_process(delta: float) -> void:
	if not active or not enabled or _finisher_held:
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
	var destination := _player_center()
	var eye := global_position + Vector3.UP * 1.34
	var sees_player := distance <= notice_radius and _ray_reaches_player(eye, destination)
	if not sees_player and distance <= notice_radius:
		# A visible shoulder/head can alert a guard over low cover; shots still need their own ray.
		var shoulder := player.global_position + Vector3.UP * (0.82 if player.get("is_crouched") == true else 1.40)
		if _ray_reaches_player(eye, shoulder):
			destination = shoulder
			sees_player = true

	var direction := offset.normalized()
	var goal := Vector3.ZERO
	if sees_player:
		if distance > 0.1:
			var yaw := atan2(-direction.x, -direction.z)
			global_rotation.y = lerp_angle(global_rotation.y, yaw, 1.0 - exp(-13.0 * delta))
		side_timer -= delta
		if side_timer <= 0.0:
			side_timer = 1.65
			strafe_sign *= -1.0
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
		goal += _separate_guards() * 1.1
	else:
		# Never follow the live position of an unseen player or keep a shot charged.
		warning = 0.0
		goal = _separate_guards() * 0.55

	var from_home := global_position - spawn_pos
	from_home.y = 0.0
	var home_distance := from_home.length()
	if home_distance > GUARD_RADIUS * 0.72:
		var outward := from_home / home_distance
		var leash := smoothstep(GUARD_RADIUS * 0.72, GUARD_RADIUS, home_distance)
		goal -= outward * (maxf(0.0, goal.dot(outward)) + 0.45) * leash

	var speed := goal.limit_length(1.0) * 4.5
	var acceleration := 14.0 if sees_player else 30.0
	velocity.x = move_toward(velocity.x, speed.x, acceleration * delta)
	velocity.z = clampf(
		move_toward(velocity.z, speed.z, acceleration * delta),
		minf(0.0, (arena_min_z - global_position.z) / delta),
		maxf(0.0, (arena_max_z - global_position.z) / delta)
	)
	velocity.y = 0.0 if is_on_floor() else velocity.y - 18.0 * delta
	move_and_slide()
	if sees_player and is_on_wall() and side_timer > 0.35:
		side_timer = 0.28
		strafe_sign *= -1.0

	var stride := Vector2(velocity.x, velocity.z).length() / 4.5
	phase += delta * 12.0
	leg_left.rotation.x = sin(phase) * stride * 0.22
	leg_right.rotation.x = -leg_left.rotation.x

	cooldown = maxf(0, cooldown - delta)
	var can_fire := sees_player and distance < 21.0 and _visible_target(destination)
	if not can_fire:
		warning = 0.0
		visor.emission_energy_multiplier = 1.2
	elif warning > 0.0:
		warning -= delta
		visor.emission_energy_multiplier = 3.2 + sin(phase * 4.0) * 0.9
		if warning <= 0:
			_shoot(destination)
			cooldown = attack_repeat_delay
	elif cooldown <= 0.0:
		warning = 0.44
	else:
		visor.emission_energy_multiplier = 1.2

func _separate_guards() -> Vector3:
	var separation := Vector3.ZERO
	for other in get_tree().get_nodes_in_group("arena_enemy"):
		if other == self or not other.enabled or not other.active:
			continue
		var away: Vector3 = global_position - other.global_position
		if absf(away.y) > 1.5:
			continue
		away.y = 0.0
		var gap := away.length()
		if gap >= PERSONAL_SPACE:
			continue
		var direction := away / gap if gap > 0.01 else (Vector3.RIGHT if get_instance_id() < other.get_instance_id() else Vector3.LEFT)
		separation += direction * (1.0 - gap / PERSONAL_SPACE)
	return separation.limit_length(1.0)

func _player_center() -> Vector3:
	return player.global_position + Vector3.UP * (0.55 if player.get("is_crouched") == true else 0.90)

func _ray_reaches_player(start: Vector3, destination: Vector3) -> bool:
	var query := PhysicsRayQueryParameters3D.create(start, destination, SIGHT_MASK, [get_rid()])
	query.hit_from_inside = true
	return get_world_3d().direct_space_state.intersect_ray(query).get("collider") == player

func _visible_target(destination: Vector3) -> bool:
	var muzzle := cannon.global_position - cannon.global_basis.z * 0.84
	# The model can protrude around corners; validate both the body-to-muzzle and muzzle-to-target paths.
	var mount := global_position + Vector3.UP * 0.98
	var query := PhysicsRayQueryParameters3D.create(mount, muzzle, SIGHT_MASK, [get_rid()])
	query.hit_from_inside = true
	var obstruction := get_world_3d().direct_space_state.intersect_ray(query)
	return (obstruction.is_empty() or obstruction.get("collider") == player) and _ray_reaches_player(muzzle, destination)

func _shoot(destination: Vector3) -> void:
	var start := cannon.global_position - cannon.global_basis.z * 0.84
	if player.has_method("take_damage"):
		player.call("take_damage", attack_damage)
	trace.global_position = (start + destination) * 0.5
	if start.distance_squared_to(destination) > 0.001:
		trace.look_at(destination, Vector3.UP)
		trace.scale = Vector3(1.0, 1.0, start.distance_to(destination))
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

func _cylinder(parent: Node3D, radius: float, length: float, at: Vector3, material: Material, angles: Vector3) -> void:
	var part := MeshInstance3D.new()
	var tube := CylinderMesh.new()
	tube.top_radius = radius
	tube.bottom_radius = radius
	tube.height = length
	tube.radial_segments = 8
	tube.rings = 1
	part.mesh = tube
	part.material_override = material
	part.position = at
	part.rotation = angles
	parent.add_child(part)

func _shell(parent: Node3D, size: Vector3, at: Vector3, material: Material, corners: float) -> void:
	# A clipped-corner armor extrusion keeps broad, readable highlights at low triangle cost.
	var x := size.x * 0.5
	var y := size.y * 0.5
	var z := size.z * 0.5
	var c := minf(corners, minf(x, y) * 0.95)
	var profile := PackedVector2Array([
		Vector2(-x, -y + c), Vector2(-x + c, -y), Vector2(x - c, -y),
		Vector2(x, -y + c), Vector2(x, y - c), Vector2(x - c, y),
		Vector2(-x + c, y), Vector2(-x, y - c),
	])
	var builder := SurfaceTool.new()
	builder.begin(Mesh.PRIMITIVE_TRIANGLES)
	builder.set_smooth_group(-1)
	for i in profile.size():
		var a := profile[i]
		var b := profile[(i + 1) % profile.size()]
		var va := Vector3(a.x, a.y, -z)
		var vb := Vector3(b.x, b.y, -z)
		var wa := Vector3(a.x, a.y, z)
		var wb := Vector3(b.x, b.y, z)
		for vertex: Vector3 in [Vector3(0, 0, -z), va, vb, Vector3(0, 0, z), wb, wa, va, wa, wb, va, wb, vb]:
			builder.add_vertex(vertex)
	builder.generate_normals()
	var part := MeshInstance3D.new()
	part.mesh = builder.commit()
	part.material_override = material
	part.position = at
	parent.add_child(part)
