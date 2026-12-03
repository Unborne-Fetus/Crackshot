extends CharacterBody3D

signal defeated

const SIGHT_MASK := 1
const GUARD_RADIUS := 10.0
const PERSONAL_SPACE := 2.3

@export var exterior_creature: bool = false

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
var _head: Node3D
var _arms: Array[Node3D] = []
var _forearms: Array[Node3D] = []
var _knees: Array[Node3D] = []
var _wisps: Array[Node3D] = []
var _wisp_rest: Array[Vector3] = []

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

	_finisher_torso = _pivot(self, "SuspendedTorso", Vector3(0, 0.76, 0))
	if exterior_creature:
		_build_remnant()
	else:
		_build_dummy()
	var beam := Color("#5de8ff") if exterior_creature else Color("#ff8141")
	trace = _box(self, Vector3(0.057 if exterior_creature else 0.039, 0.046, 1), Vector3.ZERO, _mat(beam, 1.8, 0.0))
	trace.top_level = true
	trace.hide()
	cooldown = spawn_delay
	_pose_motion(0.0)
	active = true

func _build_dummy() -> void:
	var rubber := _mat(Color("#232422"), 0.0, 0.08)
	var ochre := _mat(Color("#d7a14b"), 0.0, 0.03)
	var edge := _mat(Color("#b97831"), 0.0, 0.02)
	var hazard := _mat(Color("#ffdb57"), 0.16, 0.03)
	var color := Color("#79e5bd") if max_health < 100.0 else (Color("#ff694c") if max_health > 180.0 else Color("#ffe08e"))
	visor = _mat(color, 1.2, 0.02)
	body_mat = ochre
	var torso := _finisher_torso
	_sphere(torso, Vector3(0.53, 0.43, 0.32), Vector3(0, 0.28, 0.0), ochre)
	_shell(torso, Vector3(0.43, 0.17, 0.28), Vector3(0, -0.055, 0), edge, 0.048)
	for ring: int in range(3):
		_cylinder(torso, 0.13 + ring * 0.014, 0.026, Vector3(0, 0.045 + ring * 0.041, 0), rubber, Vector3.ZERO)
	_cylinder(torso, 0.069, 0.145, Vector3(0, 0.487, 0), rubber, Vector3.ZERO)
	_head = _pivot(torso, "MoldedTestHead", Vector3(0, 0.581, 0))
	_sphere(_head, Vector3(0.32, 0.37, 0.32), Vector3(0, 0.01, 0), ochre)
	_sphere(_head, Vector3(0.238, 0.18, 0.22), Vector3(0, -0.072, -0.077), ochre)
	_sphere(_head, Vector3(0.066, 0.086, 0.073), Vector3(0, -0.010, -0.157), edge)
	for side: float in [-1.0, 1.0]:
		_sphere(_head, Vector3(0.060, 0.086, 0.049), Vector3(side * 0.086, 0.050, -0.120), edge)
		_cylinder(_head, 0.060, 0.029, Vector3(side * 0.148, 0.025, 0), rubber, Vector3(0, 0, PI * 0.5))
		_make_dummy_limb(side, ochre, rubber, hazard)
	_box(_head, Vector3(0.183, 0.019, 0.027), Vector3(0, 0.160, -0.096), rubber)
	_box(_head, Vector3(0.095, 0.016, 0.028), Vector3(0, 0.162, -0.111), hazard)
	_test_disc(torso, Vector3(0.0, 0.298, -0.163), 0.103, rubber, hazard)
	_test_disc(torso, Vector3(0.0, 0.298, 0.163), 0.091, rubber, hazard, true)
	_test_disc(_head, Vector3(0.0, 0.125, -0.126), 0.043, rubber, hazard)
	cannon = _pivot(_forearms[1], "TrainingPulse", Vector3(0, -0.271, -0.065))
	_sphere(cannon, Vector3(0.075, 0.065, 0.046), Vector3.ZERO, visor)

func _make_dummy_limb(side: float, ochre: Material, rubber: Material, hazard: Material) -> void:
	var arm := _pivot(_finisher_torso, "HingedShoulderL" if side < 0 else "HingedShoulderR", Vector3(side * 0.265, 0.378, 0))
	_arms.append(arm)
	_sphere(arm, Vector3(0.162, 0.156, 0.165), Vector3.ZERO, rubber)
	_shell(arm, Vector3(0.143, 0.235, 0.162), Vector3(0, -0.125, 0), ochre, 0.032)
	var elbow := _pivot(arm, "HingedElbow", Vector3(0, -0.232, 0))
	_forearms.append(elbow)
	_cylinder(elbow, 0.071, 0.143, Vector3.ZERO, rubber, Vector3(0, 0, PI * 0.5))
	_shell(elbow, Vector3(0.128, 0.205, 0.132), Vector3(0, -0.133, 0), ochre, 0.028)
	_shell(elbow, Vector3(0.108, 0.104, 0.118), Vector3(0, -0.252, -0.013), rubber, 0.023)
	var leg := _pivot(self, "HingedHipL" if side < 0 else "HingedHipR", Vector3(side * 0.139, 0.641, 0))
	if side < 0.0:
		leg_left = leg
	else:
		leg_right = leg
	_shell(leg, Vector3(0.169, 0.257, 0.181), Vector3(0, -0.124, 0), ochre, 0.042)
	var knee := _pivot(leg, "HingedKnee", Vector3(0, -0.258, 0))
	_knees.append(knee)
	_cylinder(knee, 0.083, 0.171, Vector3.ZERO, rubber, Vector3(0, 0, PI * 0.5))
	_sphere(knee, Vector3(0.122, 0.171, 0.039), Vector3(0, -0.043, -0.087), hazard)
	_shell(knee, Vector3(0.136, 0.240, 0.139), Vector3(0, -0.160, 0), ochre, 0.031)
	_shell(knee, Vector3(0.18, 0.118, 0.262), Vector3(0, -0.308, -0.054), rubber, 0.037)

func _build_remnant() -> void:
	var soot := _mat(Color("#1c2634"), 0.0, 0.02)
	var slate := _mat(Color("#394d66"), 0.10, 0.05)
	var frost := _mat(Color("#71def3"), 1.0, 0.0)
	visor = _mat(Color("#a6f5ff"), 1.2, 0.0)
	body_mat = slate
	var torso := _finisher_torso
	_shard(torso, Vector3(0.54, 0.62, 0.37), Vector3(0, 0.15, 0), body_mat, Vector3(0.07, 0, PI))
	_sphere(torso, Vector3(0.137, 0.187, 0.062), Vector3(0, 0.262, -0.159), frost)
	_shard(torso, Vector3(0.16, 0.35, 0.02), Vector3(0, 0.266, -0.199), visor, Vector3(0.13, 0.0, -0.13))
	_head = _pivot(torso, "FracturedHood", Vector3(0, 0.546, 0))
	_shard(_head, Vector3(0.42, 0.43, 0.40), Vector3(0, 0.074, 0), soot, Vector3(0.03, 0, 0.11))
	_sphere(_head, Vector3(0.238, 0.185, 0.05), Vector3(0, 0.042, -0.157), soot)
	for side: float in [-1.0, 1.0]:
		_shard(_head, Vector3(0.079, 0.044, 0.025), Vector3(side * 0.054, 0.067, -0.184), visor, Vector3(0, 0, side * 0.22))
		var arm := _pivot(torso, "CinderReachL" if side < 0 else "CinderReachR", Vector3(side * 0.254, 0.371, 0))
		_arms.append(arm)
		_shard(arm, Vector3(0.202, 0.33, 0.251), Vector3(side * 0.029, 0.015, 0), soot, Vector3(0.28, 0, -side * 0.45))
		var elbow := _pivot(arm, "ScatteredForearm", Vector3(side * 0.070, -0.177, 0.0))
		_forearms.append(elbow)
		_shard(elbow, Vector3(0.125, 0.26, 0.11), Vector3(side * 0.025, -0.124, -0.015), body_mat, Vector3(0.0, 0.10, side * 0.21))
		_shard(elbow, Vector3(0.048, 0.144, 0.046), Vector3(0, -0.173, -0.076), frost, Vector3(0.13, 0.0, side * 0.13))
		var skirt := _pivot(self, "FloatingMantleL" if side < 0 else "FloatingMantleR", Vector3(side * 0.111, 0.662, 0.11))
		if side < 0.0:
			leg_left = skirt
		else:
			leg_right = skirt
		_shard(skirt, Vector3(0.30, 0.51, 0.27), Vector3(side * 0.060, -0.171, 0.061), soot, Vector3(-0.30, 0, side * 0.29))
		_shard(skirt, Vector3(0.11, 0.31, 0.084), Vector3(side * 0.068, -0.335, 0.124), body_mat, Vector3(-0.32, 0, side * 0.21))
	for i: int in range(7):
		var angle: float = float(i) * TAU / 7.0
		var rest := Vector3(sin(angle) * 0.28, -0.15 - 0.06 * float(i % 3), cos(angle) * 0.29)
		var mote := _pivot(torso, "EmberShard", rest)
		_wisps.append(mote)
		_wisp_rest.append(rest)
		_shard(mote, Vector3(0.030 + float(i % 3) * 0.019, 0.084 + float(i % 3) * 0.037, 0.043), Vector3.ZERO, frost if i % 3 == 0 else body_mat, Vector3(0, angle, -0.25))
	cannon = _pivot(_forearms[1], "ColdPulse", Vector3(0.0, -0.238, -0.088))
	_sphere(cannon, Vector3(0.102, 0.134, 0.099), Vector3.ZERO, visor)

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
	body_mat.emission_energy_multiplier = 0.0
	visor.emission_energy_multiplier = 1.2
	velocity = Vector3.ZERO
	health = max_health
	_finisher_held = false
	_finisher_torso.rotation = Vector3.ZERO
	_finisher_torso.position = Vector3(0.0, 0.76, 0.0)
	leg_left.rotation = Vector3.ZERO
	leg_right.rotation = Vector3.ZERO
	warning = 0.0
	_pose_motion(0.0)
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
	_head.rotation.x = -0.33 * shock + 0.27 * shutdown
	for i: int in range(_arms.size()):
		var side: float = -1.0 if i == 0 else 1.0
		_arms[i].rotation = Vector3(0.58 * brace - 0.49 * shock + 0.18 * shutdown, 0.0, side * (0.22 + 0.32 * shock))
		_forearms[i].rotation.x = 0.54 * brace + 0.33 * shock
	for knee: Node3D in _knees:
		knee.rotation.x = 0.24 * brace + 0.76 * shutdown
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
	_pose_motion(0.0)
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
	_pose_motion(stride)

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

func _pose_motion(stride: float) -> void:
	var beat: float = sin(phase)
	var charge: float = smoothstep(0.0, 0.44, warning)
	if exterior_creature:
		_finisher_torso.position.y = 0.76 + sin(phase * 0.35) * 0.078
		_finisher_torso.rotation = Vector3(-0.09 * stride, 0.0, beat * 0.043)
		_head.rotation = Vector3(sin(phase * 0.28) * 0.10, 0.0, beat * -0.065)
		leg_left.rotation = Vector3(-stride * 0.19 + beat * 0.12, 0.0, -0.07)
		leg_right.rotation = Vector3(-stride * 0.19 - beat * 0.13, 0.0, 0.07)
		for i: int in range(_wisps.size()):
			_wisps[i].position = _wisp_rest[i] + Vector3(sin(phase * 0.25 + i) * 0.055, cos(phase * 0.30 + i) * 0.059, sin(phase * 0.18 + i) * 0.045)
			_wisps[i].rotation.y = phase * 0.14 + i
	else:
		_finisher_torso.position.y = 0.76 + absf(beat) * stride * 0.025
		_finisher_torso.rotation = Vector3(-0.07 * stride, beat * stride * 0.076, 0.0)
		_head.rotation = Vector3(0, -beat * stride * 0.052, 0)
		leg_left.rotation.x = beat * stride * 0.42
		leg_right.rotation.x = -leg_left.rotation.x
		for i: int in range(_knees.size()):
			_knees[i].rotation.x = maxf(0.0, beat * (-1.0 if i == 0 else 1.0)) * stride * 0.46
	for i: int in range(_arms.size()):
		var side: float = -1.0 if i == 0 else 1.0
		var raised: float = 0.63 if exterior_creature else 1.02
		_arms[i].rotation = Vector3(beat * side * stride * 0.19 + (raised + charge * 0.25 if i == 1 else 0.12), 0.0, side * (0.31 if exterior_creature else 0.105))
		_forearms[i].rotation.x = 0.18 + (0.40 if i == 1 else 0.10) + beat * side * stride * 0.04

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
	var muzzle := cannon.global_position
	# The model can protrude around corners; validate both the body-to-muzzle and muzzle-to-target paths.
	var mount := global_position + Vector3.UP * 0.98
	var query := PhysicsRayQueryParameters3D.create(mount, muzzle, SIGHT_MASK, [get_rid()])
	query.hit_from_inside = true
	var obstruction := get_world_3d().direct_space_state.intersect_ray(query)
	return (obstruction.is_empty() or obstruction.get("collider") == player) and _ray_reaches_player(muzzle, destination)

func _shoot(destination: Vector3) -> void:
	var start := cannon.global_position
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

func _pivot(parent: Node3D, label: String, at: Vector3) -> Node3D:
	var part := Node3D.new()
	part.name = label
	part.position = at
	parent.add_child(part)
	return part

func _sized_mesh(parent: Node3D, mesh: Mesh, size: Vector3, at: Vector3, mat: Material) -> MeshInstance3D:
	var part := MeshInstance3D.new()
	part.mesh = mesh
	part.material_override = mat
	part.scale = size
	part.position = at
	parent.add_child(part)
	return part

func _sphere(parent: Node3D, size: Vector3, at: Vector3, mat: Material) -> void:
	var sphere := SphereMesh.new()
	sphere.radius = 0.5
	sphere.height = 1.0
	sphere.radial_segments = 10
	sphere.rings = 6
	_sized_mesh(parent, sphere, size, at, mat)

func _shard(parent: Node3D, size: Vector3, at: Vector3, mat: Material, angles: Vector3) -> void:
	var point := CylinderMesh.new()
	point.height = 1.0
	point.top_radius = 0.0
	point.bottom_radius = 0.5
	point.radial_segments = 5
	point.rings = 0
	_sized_mesh(parent, point, size, at, mat).rotation = angles

func _test_disc(parent: Node3D, at: Vector3, radius: float, dark: Material, light: Material, rear: bool = false) -> void:
	_cylinder(parent, radius, 0.016, at, dark, Vector3(PI * 0.5, 0.0, 0.0))
	var sectors := SurfaceTool.new()
	sectors.begin(Mesh.PRIMITIVE_TRIANGLES)
	var z: float = 0.010 if rear else -0.010
	for quarter: int in [0, 2]:
		for i: int in range(5):
			var a: float = (float(quarter) + float(i) / 5.0) * PI * 0.5
			var b: float = (float(quarter) + float(i + 1) / 5.0) * PI * 0.5
			var begin := Vector3(cos(a), sin(a), 0) * radius * 0.86
			var end := Vector3(cos(b), sin(b), 0) * radius * 0.86
			sectors.add_vertex(Vector3(0, 0, z))
			sectors.add_vertex(begin + Vector3(0, 0, z) if rear else end + Vector3(0, 0, z))
			sectors.add_vertex(end + Vector3(0, 0, z) if rear else begin + Vector3(0, 0, z))
	sectors.generate_normals()
	var facing := light.duplicate() as StandardMaterial3D
	facing.cull_mode = BaseMaterial3D.CULL_DISABLED
	_sized_mesh(parent, sectors.commit(), Vector3.ONE, at, facing)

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
