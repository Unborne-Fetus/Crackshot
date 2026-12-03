extends CharacterBody3D

signal defeated

const SIGHT_MASK := 1
const GUARD_RADIUS := 10.0
const PERSONAL_SPACE := 2.3

@export var exterior_creature: bool = false
@export_range(-1, 2) var remnant_archetype := -1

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
var carried_carbine: Node3D
var _charge_light: MeshInstance3D
var _type_tint := Color("#5de8ff")
var _recoil := 0.0
var _ash_veils: Array[Node3D] = []
var _visual_root: Node3D
var _shot_death_time := -1.0
var _shot_death_count := 0
var _shot_death_style := 0
var _shot_death_direction := 1.0
var _shot_death_duration := 0.9
var _hit_flash: Tween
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

	_visual_root = _pivot(self, "VisualRig", Vector3.ZERO)
	_finisher_torso = _pivot(_visual_root, "SuspendedTorso", Vector3(0, 0.76, 0))
	if exterior_creature:
		_build_remnant()
	else:
		_build_dummy()
	_batch_details(_visual_root)
	var beam := _type_tint if exterior_creature else Color("#ff8141")
	trace = _box(self, Vector3(0.057 if exterior_creature else 0.039, 0.046, 1), Vector3.ZERO, _mat(beam, 1.8, 0.0))
	trace.top_level = true
	trace.hide()
	cooldown = spawn_delay
	_pose_motion(0.0)
	active = true

func _build_dummy() -> void:
	var rubber := _mat(Color("#242724"), 0.0, 0.04)
	var elastomer := _mat(Color("#45423a"), 0.0, 0.0)
	var ochre := _mat(Color("#db9a3d"), 0.0, 0.0)
	ochre.roughness = 0.49
	var edge := _mat(Color("#b97831"), 0.0, 0.02)
	var hazard := _mat(Color("#ffdb57"), 0.16, 0.03)
	var color := Color("#79e5bd") if max_health < 100.0 else (Color("#ff694c") if max_health > 180.0 else Color("#ffe08e"))
	visor = _mat(color, 1.2, 0.02)
	body_mat = ochre
	var torso := _finisher_torso
	_sphere(torso, Vector3(0.57, 0.44, 0.36), Vector3(0, 0.28, 0.0), ochre)
	_shell(torso, Vector3(0.485, 0.274, 0.092), Vector3(0, 0.28, -0.133), ochre, 0.059)
	_shell(torso, Vector3(0.329, 0.241, 0.055), Vector3(0, 0.26, 0.151), elastomer, 0.052)
	for rib in 3:
		_shell(torso, Vector3(0.278, 0.022, 0.032), Vector3(0, 0.185 + rib * 0.061, 0.179), rubber, 0.009)
	_shell(torso, Vector3(0.31, 0.044, 0.022), Vector3(0, 0.155, -0.177), rubber, 0.019)
	_label(torso, "D–%02d  //  TEST" % roundi(max_health / 10.0), Vector3(0.00, 0.153, -0.191), Color("#f3d8a0"), 0.0015)
	for side: float in [-1.0, 1.0]:
		_shell(torso, Vector3(0.12, 0.043, 0.037), Vector3(0.165 * side, 0.427, -0.111), edge, 0.014)
		_cylinder(torso, 0.019, 0.008, Vector3(side * 0.187, 0.224, -0.178), elastomer, Vector3(PI * 0.5, 0, 0))
	_shell(torso, Vector3(0.43, 0.17, 0.28), Vector3(0, -0.055, 0), edge, 0.048)
	for ring: int in range(3):
		_cylinder(torso, 0.13 + ring * 0.014, 0.026, Vector3(0, 0.045 + ring * 0.041, 0), rubber, Vector3.ZERO)
	_cylinder(torso, 0.069, 0.145, Vector3(0, 0.487, 0), rubber, Vector3.ZERO)
	_head = _pivot(torso, "MoldedTestHead", Vector3(0, 0.581, 0))
	_sphere(_head, Vector3(0.314, 0.365, 0.304), Vector3(0, 0.01, 0.009), ochre)
	_shell(_head, Vector3(0.202, 0.114, 0.048), Vector3(0, 0.011, -0.131), ochre, 0.029)
	_shell(_head, Vector3(0.175, 0.018, 0.026), Vector3(0, -0.078, -0.175), edge, 0.007)
	_shell(_head, Vector3(0.189, 0.023, 0.02), Vector3(0, 0.083, -0.133), rubber, 0.007)
	_sphere(_head, Vector3(0.238, 0.18, 0.22), Vector3(0, -0.072, -0.077), ochre)
	_sphere(_head, Vector3(0.066, 0.086, 0.073), Vector3(0, -0.010, -0.157), edge)
	for side: float in [-1.0, 1.0]:
		_sphere(_head, Vector3(0.060, 0.086, 0.049), Vector3(side * 0.086, 0.050, -0.120), edge)
		_cylinder(_head, 0.057, 0.033, Vector3(side * 0.148, 0.025, 0), rubber, Vector3(0, 0, PI * 0.5))
		_cylinder(_head, 0.028, 0.038, Vector3(side * 0.151, 0.025, 0), elastomer, Vector3(0, 0, PI * 0.5))
		_test_disc(_head, Vector3(side * 0.113, 0.092, -0.096), 0.032, rubber, hazard)
		_make_dummy_limb(side, ochre, rubber, hazard)
	_box(_head, Vector3(0.183, 0.019, 0.027), Vector3(0, 0.160, -0.096), rubber)
	_box(_head, Vector3(0.095, 0.016, 0.028), Vector3(0, 0.162, -0.111), hazard)
	_test_disc(torso, Vector3(-0.112, 0.310, -0.183), 0.084, rubber, hazard)
	_test_disc(torso, Vector3(0.0, 0.298, 0.189), 0.091, rubber, hazard, true)
	_test_disc(_head, Vector3(0.0, 0.125, -0.126), 0.043, rubber, hazard)
	_build_training_carbine()

func _build_training_carbine() -> void:
	# A removable range prop, carried at the right glove's grip rather than
	# built into a limb. All details are stylized meshes, not functional parts.
	var graphite := _mat(Color("#242b31"), 0.0, 0.2)
	var blue := _mat(Color("#44718b"), 0.0, 0.1)
	var orange := _mat(Color("#fc7333"), 0.18, 0.0)
	var rubber := _mat(Color("#151817"), 0.0, 0.0)
	carried_carbine = _pivot(_forearms[1], "CarriedPracticeCarbine", Vector3(0.00, -0.249, -0.002))
	carried_carbine.rotation.x = -1.51
	var receiver := _pivot(carried_carbine, "CarbineReceiver", Vector3(0, 0.092, -0.034))
	_shell(receiver, Vector3(0.126, 0.126, 0.265), Vector3.ZERO, graphite, 0.023)
	_shell(receiver, Vector3(0.130, 0.046, 0.175), Vector3(0, 0.023, -0.024), blue, 0.015)
	_shell(receiver, Vector3(0.097, 0.075, 0.213), Vector3(0, 0.002, -0.207), blue, 0.014)
	_shell(receiver, Vector3(0.055, 0.064, 0.103), Vector3(0, 0.018, -0.333), graphite, 0.011)
	_shell(receiver, Vector3(0.078, 0.079, 0.053), Vector3(0, 0.018, -0.383), orange, 0.015)
	_cylinder(receiver, 0.019, 0.005, Vector3(0, 0.018, -0.411), rubber, Vector3(PI * 0.5, 0, 0))
	_shell(receiver, Vector3(0.113, 0.047, 0.120), Vector3(0, 0.003, 0.190), graphite, 0.017)
	_shell(receiver, Vector3(0.081, 0.113, 0.054), Vector3(0, -0.029, 0.246), rubber, 0.014)
	_shell(receiver, Vector3(0.058, 0.109, 0.061), Vector3(0, -0.083, 0.066), rubber, 0.009)
	var magazine := _pivot(receiver, "InertRangeMagazine", Vector3(0, -0.096, -0.062))
	magazine.rotation.x = -0.22
	_shell(magazine, Vector3(0.074, 0.132, 0.081), Vector3.ZERO, graphite, 0.014)
	_shell(magazine, Vector3(0.081, 0.026, 0.086), Vector3(0, -0.063, 0), orange, 0.006)
	_box(receiver, Vector3(0.068, 0.023, 0.26), Vector3(0, 0.069, -0.078), graphite)
	_shell(receiver, Vector3(0.05, 0.051, 0.050), Vector3(0, 0.099, 0.039), rubber, 0.012)
	_charge_light = _box(receiver, Vector3(0.134, 0.019, 0.048), Vector3(0, 0.03, 0.033), visor)
	cannon = _pivot(receiver, "Muzzle", Vector3(0, 0.018, -0.422))
	_label(receiver, "SIM", Vector3(0.066, 0.014, -0.078), Color("#deeff2"), 0.0011, Vector3(0, PI * 0.5, 0))

func _make_dummy_limb(side: float, ochre: Material, rubber: Material, hazard: Material) -> void:
	var arm := _pivot(_finisher_torso, "HingedShoulderL" if side < 0 else "HingedShoulderR", Vector3(side * 0.265, 0.378, 0))
	_arms.append(arm)
	_sphere(arm, Vector3(0.162, 0.156, 0.165), Vector3.ZERO, rubber)
	_sphere(arm, Vector3(0.196, 0.149, 0.180), Vector3(side * 0.012, -0.036, -0.004), ochre)
	_shell(arm, Vector3(0.157, 0.216, 0.162), Vector3(0, -0.130, 0), ochre, 0.027)
	_test_disc(arm, Vector3(0, -0.103, -0.085), 0.042, rubber, hazard)
	var elbow := _pivot(arm, "HingedElbow", Vector3(0, -0.232, 0))
	_forearms.append(elbow)
	_cylinder(elbow, 0.071, 0.143, Vector3.ZERO, rubber, Vector3(0, 0, PI * 0.5))
	_shell(elbow, Vector3(0.128, 0.205, 0.132), Vector3(0, -0.133, 0), ochre, 0.028)
	_shell(elbow, Vector3(0.114, 0.111, 0.128), Vector3(0, -0.252, -0.013), rubber, 0.023)
	for i in 3:
		_shell(elbow, Vector3(0.095, 0.016, 0.028), Vector3(0, -0.234 - i * 0.021, -0.069), ochre, 0.005)
	var leg := _pivot(_visual_root, "HingedHipL" if side < 0 else "HingedHipR", Vector3(side * 0.139, 0.641, 0))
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
	_shell(knee, Vector3(0.174, 0.107, 0.253), Vector3(0, -0.298, -0.048), ochre, 0.031)
	_shell(knee, Vector3(0.184, 0.050, 0.263), Vector3(0, -0.343, -0.054), rubber, 0.019)

func _build_remnant() -> void:
	var shape := remnant_archetype
	if shape < 0:
		shape = 2 if max_health >= 150 else (1 if max_health >= 120 else 0)
	var ash_colors: Array[Color] = [Color("#5de8ff"), Color("#ff914e"), Color("#cb94ff")]
	_type_tint = ash_colors[shape]
	var soot := _mat(Color("#242938").lerp(_type_tint, 0.03), 0.0, 0.02)
	var slate := _mat(Color("#465065").lerp(_type_tint, 0.20), 0.12, 0.14)
	var mica := _mat(Color("#6d7488").lerp(_type_tint, 0.30), 0.08, 0.20)
	var frost := _mat(_type_tint, 0.85, 0.0)
	visor = _mat(_type_tint.lightened(0.40), 1.2, 0.0)
	body_mat = slate
	var torso := _finisher_torso
	_fracture(torso, Vector3(0.53, 0.64, 0.37), Vector3(0, 0.19, 0), body_mat, Vector3(0.07, 0, PI), shape + 3)
	_fracture(torso, Vector3(0.31, 0.40, 0.18), Vector3(0, 0.22, 0.187), soot, Vector3(0.16, 0, PI - 0.19), 9)
	for side: float in [-1.0, 1.0]:
		for i in 3:
			var rib := _box(torso, Vector3(0.135 + i * 0.024, 0.021, 0.037), Vector3(side * (0.079 + i * 0.019), 0.145 + i * 0.080, -0.182 + i * -0.006), frost)
			rib.rotation.z = side * (0.41 + 0.17 * i)
	_sphere(torso, Vector3(0.137, 0.187, 0.062), Vector3(0, 0.262, -0.159), frost)
	_shard(torso, Vector3(0.16, 0.35, 0.02), Vector3(0, 0.266, -0.199), visor, Vector3(0.13, 0.0, -0.13))
	_head = _pivot(torso, "FracturedHood", Vector3(0, 0.546, 0))
	_fracture(_head, Vector3(0.423, 0.43, 0.398), Vector3(0, 0.074, 0), soot, Vector3(0.03, 0, 0.11), 8 + shape)
	_fracture(_head, Vector3(0.236, 0.25, 0.127), Vector3(0, 0.028, -0.152), mica, Vector3(0.04, 0, PI), 16)
	_fracture(_head, Vector3(0.05, 0.113, 0.06), Vector3(0.028, 0.128, -0.198), frost, Vector3(0.08, 0, -0.29), 30)
	_shell(_head, Vector3(0.204, 0.080, 0.026), Vector3(0, 0.048, -0.208), soot, 0.022)
	for side: float in [-1.0, 1.0]:
		_shard(_head, Vector3(0.076, 0.039, 0.022), Vector3(side * 0.053, 0.056, -0.225), visor, Vector3(0, 0, side * 0.31))
		if shape == 2:
			_fracture(_head, Vector3(0.116, 0.38, 0.11), Vector3(side * 0.159, 0.191, 0.016), body_mat, Vector3(-0.51, 0, -side * 0.41), 14)
			_fracture(_head, Vector3(0.042, 0.12, 0.049), Vector3(side * 0.230, 0.375, 0.092), frost, Vector3(-0.5, 0, -side * 0.58), 13)
		var arm := _pivot(torso, "CinderReachL" if side < 0 else "CinderReachR", Vector3(side * 0.254, 0.371, 0))
		_arms.append(arm)
		_fracture(arm, Vector3(0.261, 0.32, 0.27), Vector3(side * 0.049, 0.015, 0), soot, Vector3(0.28, 0, -side * 0.52), 17)
		_fracture(arm, Vector3(0.175, 0.24, 0.137), Vector3(side * 0.115, 0.043, -0.069), mica, Vector3(0.23, 0, -side * 0.86), 23)
		if shape == 1:
			_fracture(arm, Vector3(0.078, 0.20, 0.07), Vector3(side * 0.183, 0.113, -0.026), frost, Vector3(-0.30, 0, -side * 0.85), 19)
		var elbow := _pivot(arm, "ScatteredForearm", Vector3(side * 0.070, -0.177, 0.0))
		_forearms.append(elbow)
		_fracture(elbow, Vector3(0.158, 0.35, 0.117), Vector3(side * 0.025, -0.123, -0.015), body_mat, Vector3(0.0, 0.10, side * 0.21), 21)
		for digit in 3:
			_fracture(elbow, Vector3(0.031, 0.122 - absf(digit - 1) * 0.018, 0.038), Vector3((digit - 1) * 0.038, -0.291, -0.044), soot, Vector3(0.4, 0, (digit - 1) * -0.21), 24 + digit)
		_shard(elbow, Vector3(0.048, 0.144, 0.046), Vector3(0, -0.173, -0.076), frost, Vector3(0.13, 0.0, side * 0.13))
		var skirt := _pivot(_visual_root, "FloatingMantleL" if side < 0 else "FloatingMantleR", Vector3(side * 0.111, 0.662, 0.11))
		if side < 0.0:
			leg_left = skirt
		else:
			leg_right = skirt
		for ribbon in 3:
			var veil := _pivot(skirt, "CinderMantle", Vector3(side * (0.032 + ribbon * 0.061), -0.055 - ribbon * 0.029, 0.055 + ribbon * 0.060))
			_ash_veils.append(veil)
			_fracture(veil, Vector3(0.204 - ribbon * 0.039, 0.548 - ribbon * 0.052, 0.122), Vector3(0, -0.219 + ribbon * 0.032, 0), soot if ribbon % 2 == 0 else body_mat, Vector3(-0.36, 0.07, side * 0.25), 28 + ribbon)
			_fracture(veil, Vector3(0.025, 0.151, 0.046), Vector3(side * 0.029, -0.182, -0.061), frost, Vector3(0.10, 0, side * 0.21), 32 + ribbon)
	for i: int in range(7):
		var angle: float = float(i) * TAU / 7.0
		var rest := Vector3(sin(angle) * 0.28, -0.15 - 0.06 * float(i % 3), cos(angle) * 0.29)
		var mote := _pivot(torso, "EmberShard", rest)
		_wisps.append(mote)
		_wisp_rest.append(rest)
		_shard(mote, Vector3(0.030 + float(i % 3) * 0.019, 0.084 + float(i % 3) * 0.037, 0.043), Vector3.ZERO, frost if i % 3 == 0 else body_mat, Vector3(0, angle, -0.25))
	cannon = _pivot(_forearms[1], "AshFocus", Vector3(0.0, -0.262, -0.147))
	_charge_light = _box(cannon, Vector3(0.068, 0.076, 0.076), Vector3.ZERO, visor)
	_charge_light.rotation = Vector3(0.52, 0.65, 0.38)
	for i in 3:
		var arc := float(i) * TAU / 3.0
		_fracture(cannon, Vector3(0.028, 0.071, 0.028), Vector3(sin(arc) * 0.083, cos(arc) * 0.083, 0.012), mica, Vector3(0.1, 0, -arc), 25 + i)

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
	_shot_death_time = -1.0
	_visual_root.transform = Transform3D.IDENTITY
	_finisher_torso.scale = Vector3.ONE
	if _hit_flash and _hit_flash.is_valid():
		_hit_flash.kill()
	for mote in _wisps:
		mote.scale = Vector3.ONE
	_recoil = 0.0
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
		if _hit_flash and _hit_flash.is_valid():
			_hit_flash.kill()
		_hit_flash = create_tween()
		_hit_flash.tween_property(body_mat, "emission_energy_multiplier", 0.0, 0.20)
		return
	enabled = false
	if not _finisher_held:
		_begin_shot_death()
	trace.hide()
	collision.set_deferred("disabled", true)
	defeated.emit()


func _begin_shot_death() -> void:
	# Defeat/collision is immediate; this rig-only tail never blocks the path or target lock.
	_shot_death_time = 0.0
	var variation := 3 if exterior_creature else 4
	var spawn_salt := absi(roundi(spawn_pos.x * 13.0 + spawn_pos.z * 11.0))
	_shot_death_style = (spawn_salt + _shot_death_count) % variation
	_shot_death_direction = 1.0 if (spawn_salt + _shot_death_count) % 2 == 0 else -1.0
	_shot_death_count += 1
	_shot_death_duration = (0.66 + float(_shot_death_style) * 0.12) if exterior_creature else (0.78 + float(_shot_death_style) * 0.13)
	_warning_off_for_death()

func _warning_off_for_death() -> void:
	warning = 0.0
	_recoil = 0.0
	velocity = Vector3.ZERO
	visor.emission_energy_multiplier = 1.8 if exterior_creature else 0.20

func _advance_shot_death(delta: float) -> void:
	if _shot_death_time < 0.0:
		return
	_shot_death_time += delta
	var t := clampf(_shot_death_time / _shot_death_duration, 0.0, 1.0)
	var turn := _shot_death_direction
	var hit := sin(clampf(t / 0.29, 0.0, 1.0) * PI)
	var settle := smoothstep(0.20, 0.85, t)
	if exterior_creature:
		var drift := smoothstep(0.07, 0.75, t)
		var dissolve := smoothstep(0.58, 1.0, t)
		match _shot_death_style:
			0: # Implosion: the spectral figure folds into its dimming core.
				_visual_root.position = Vector3(0, 0.49 * drift - 0.27 * settle, 0)
				_visual_root.rotation = Vector3(0.21 * hit, turn * drift, 0.23 * turn * hit)
				_visual_root.scale = Vector3.ONE * (1.0 - drift * 0.62 - dissolve * 0.35)
			1: # Spiral: cloak and ash twist upward away from the original silhouette.
				_visual_root.position = Vector3(0.28 * turn * drift, drift * 0.76, 0.16 * drift)
				_visual_root.rotation = Vector3(-0.31 * drift, turn * (drift * 2.6 + dissolve), 0.23 * turn * hit)
				_visual_root.scale = Vector3(1.0 - dissolve * 0.92, 1.0 + hit * 0.16 - dissolve * 0.81, 1.0 - dissolve * 0.92)
			_: # Fracture: inner light flashes, obsidian mantle drops and fragments burst outward.
				_visual_root.position = Vector3(0, -0.29 * settle, 0.19 * drift)
				_visual_root.rotation = Vector3(0.37 * hit - settle * 0.42, 0.53 * turn * settle, -0.28 * turn * settle)
				_visual_root.scale = Vector3(1.0 + hit * 0.13 - dissolve * 0.91, 1.0 - settle * 0.48 - dissolve * 0.48, 1.0 - dissolve * 0.85)
		for i in _wisps.size():
			var rest := _wisp_rest[i]
			var a := float(i) * TAU / 7.0 + drift * turn * 2.5
			var spread := (0.35 if _shot_death_style == 0 else 1.39) * drift
			_wisps[i].position = rest + Vector3(sin(a) * spread, 0.62 * drift * sin(a + i) + drift * 0.42, cos(a) * spread)
			_wisps[i].rotation = Vector3(i + t * 5.1, t * 4.0 * turn, t * 3.2)
			_wisps[i].scale = Vector3.ONE * (1.0 + hit * 0.4 - dissolve * 0.80)
		visor.emission_energy_multiplier = (2.15 + hit * 1.50) * (1.0 - dissolve)
	else:
		match _shot_death_style:
			0: # Knees buckle, torso folds over the leading leg.
				var tuck := smoothstep(0.07, 0.75, t)
				_visual_root.position = Vector3(0, -0.42 * tuck, -0.18 * tuck)
				_visual_root.rotation = Vector3(-0.22 * hit + 0.98 * settle, 0, turn * 0.09 * tuck)
				leg_left.rotation.x = -1.00 * tuck
				leg_right.rotation.x = -0.71 * tuck
				_knees[0].rotation.x = 1.63 * tuck
				_knees[1].rotation.x = 1.32 * tuck
			1: # A short backward step ends in a flat spill.
				_visual_root.position = Vector3(0, 0.06 * hit, 0.27 * settle)
				_visual_root.rotation = Vector3(0.16 * hit - 1.46 * settle, turn * settle * 0.19, -0.08 * hit)
				leg_left.rotation.x = -0.57 * hit
				leg_right.rotation.x = 0.63 * hit - 0.24 * settle
			2: # Alternating recoil steps, then a shoulder-first fall.
				var wobble := sin(t * TAU * 1.42) * (1.0 - settle)
				_visual_root.position = Vector3(turn * (0.22 * settle - wobble * 0.15), -0.05 * settle, 0.17 * settle)
				_visual_root.rotation = Vector3(-0.18 * hit - 0.22 * settle, turn * 0.48 * settle, turn * (wobble * 0.33 - settle * 1.33))
				leg_left.rotation.x = -0.57 * wobble
				leg_right.rotation.x = 0.63 * wobble
			_: # Quick crumple and twist with an arm out to catch the fall.
				var spin := smoothstep(0.04, 0.61, t)
				_visual_root.position = Vector3(turn * 0.17 * spin, -0.23 * settle, 0.21 * settle)
				_visual_root.rotation = Vector3(0.32 * settle, turn * spin * 0.82, turn * (0.23 * hit + settle * 1.11))
				leg_left.rotation.x = -0.89 * settle
				leg_right.rotation.x = 0.38 * settle
				_knees[0].rotation.x = 1.29 * settle
				_knees[1].rotation.x = 0.49 * settle
		_head.rotation = Vector3(-0.42 * hit + 0.23 * settle, turn * hit * 0.40, turn * 0.18 * settle)
		for i in _arms.size():
			var side: float = -1.0 if i == 0 else 1.0
			_arms[i].rotation = Vector3(0.39 + hit * (0.23 + i * 0.16) - settle * 0.58, 0, side * (0.12 + hit * 0.30 + settle * (0.42 if i == 0 else 0.14)))
			_forearms[i].rotation.x = 0.48 - settle * 0.66
	if t >= 1.0:
		_shot_death_time = -1.0
		hide()

func begin_finisher(actor_at: Vector3) -> void:
	_finisher_held = true
	velocity = Vector3.ZERO
	warning = 0.0
	_recoil = 0.0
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
	if not enabled:
		_advance_shot_death(delta)
		return
	if not active or _finisher_held:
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
	_recoil = move_toward(_recoil, 0.0, delta * 4.0)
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
	var charge: float = 1.0 - smoothstep(0.0, 0.44, warning) if warning > 0.0 else 0.0
	if exterior_creature:
		_charge_light.scale = Vector3.ONE * (0.67 + 0.56 * charge)
		_charge_light.rotation.y = 0.65 + phase * 0.35
		for i in _ash_veils.size():
			_ash_veils[i].rotation.x = sin(phase * 0.40 + i * 0.6) * 0.11 - stride * 0.17
	else:
		carried_carbine.rotation.x = -1.51 + _recoil * 0.15
		_charge_light.scale = Vector3(1.0, 0.72 + charge * 0.28, 1.0 + charge * 0.31)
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
	_recoil = 1.0
	if player.has_method("take_damage"):
		player.call("take_damage", attack_damage)
	trace.global_position = (start + destination) * 0.5
	if start.distance_squared_to(destination) > 0.001:
		trace.look_at(destination, Vector3.UP)
		trace.scale = Vector3(1.0, 1.0, start.distance_to(destination))
		trace.show()
		trace_strength = 0.095
	visor.emission_energy_multiplier = 1.2


func _batch_details(pivot: Node3D) -> void:
	# Join fixed pieces using the same paint on each articulated limb. The pose
	# pivots and pulsing muzzle stay separate; WebGL submits fewer surfaces.
	var buckets: Dictionary[Material, Array] = {}
	for child in pivot.get_children():
		if child is MeshInstance3D:
			if child == _charge_light or child.mesh == null or child.material_override == null:
				continue
			var paint: Material = child.material_override
			if not buckets.has(paint):
				buckets[paint] = []
			buckets[paint].append(child)
		elif child is Node3D and not child is Label3D:
			_batch_details(child)
	for paint in buckets:
		var shapes: Array = buckets[paint]
		if shapes.size() < 2:
			continue
		var batch := SurfaceTool.new()
		batch.begin(Mesh.PRIMITIVE_TRIANGLES)
		for shape: MeshInstance3D in shapes:
			batch.append_from(shape.mesh, 0, shape.transform)
		var combined := MeshInstance3D.new()
		combined.name = "PaintedDetailBatch"
		combined.mesh = batch.commit()
		combined.material_override = paint
		pivot.add_child(combined)
		for shape: MeshInstance3D in shapes:
			pivot.remove_child(shape)
			shape.free()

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


func _label(parent: Node3D, copy: String, at: Vector3, ink: Color, size: float, angles := Vector3(0, PI, 0)) -> void:
	var decal := Label3D.new()
	decal.text = copy
	decal.modulate = ink
	decal.outline_size = 0
	decal.font_size = 22
	decal.pixel_size = size
	decal.shaded = true
	decal.double_sided = false
	decal.position = at
	decal.rotation = angles
	parent.add_child(decal)

func _fracture(parent: Node3D, size: Vector3, at: Vector3, mat: Material, angles: Vector3, salt: int) -> void:
	# Irregular hand-sized obsidian chips with a pulled edge, never clean cones.
	var mesh := SurfaceTool.new()
	mesh.begin(Mesh.PRIMITIVE_TRIANGLES)
	mesh.set_smooth_group(-1)
	var center := Vector3(sin(salt * 0.8) * 0.16, 0.46, cos(salt * 0.61) * 0.14)
	var tip := Vector3(cos(salt * 1.8) * 0.26, -0.53, sin(salt * 1.1) * 0.19)
	var base: Array[Vector3] = []
	for i in 5:
		var phase_angle := i * TAU / 5.0 + salt * 0.13
		var radius := 0.38 + sin(float(salt + i * 7)) * 0.105
		base.append(Vector3(cos(phase_angle) * radius, 0.04 + sin(phase_angle * 2.4 + salt) * 0.16, sin(phase_angle) * radius))
	for i in base.size():
		var a := base[i]
		var b := base[(i + 1) % base.size()]
		for vert: Vector3 in [center, a, b, tip, b, a]:
			mesh.add_vertex(vert)
	mesh.generate_normals()
	_sized_mesh(parent, mesh.commit(), size, at, mat).rotation = angles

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
