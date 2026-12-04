extends CharacterBody3D

signal defeated
signal player_spotted(witness: CharacterBody3D, last_seen: Vector3)

const Awareness = preload("res://scripts/combat_awareness.gd")
const INVESTIGATE_RANGE := 24.0
const INVESTIGATE_SECONDS := 5.0
const SCATTER_RANGE := 9.0
const SCATTER_SECONDS := 2.3
const SIGHTING_SECONDS := 8.0
const BODY_SEARCH_RADIUS := 6.8
const BODY_SEARCH_MAX_SECONDS := 24.0
const BODY_ALERT_CONE := 0.57 # ~55 degrees either side while searching a body
const FINISHER_RETREAT_MAX_TIME := 1.08
enum Reaction { NONE, SCATTER, INVESTIGATE, SIGHTING, HEARD, GUNSHOT, BODY }
const SUSPICION_FADE := 0.87
const PURSUIT_MEMORY := 7.0
const CONE_EDGE := 0.70710678 # 45 degrees either side of forward.
const MAX_SIGHT_RISE := 6.25
const UPWARD_SIGHT_SLOPE := 0.51
const UPWARD_NEAR_PAD := 1.2
const ROOF_GUARD_MASK := 16

const SIGHT_MASK := 1
const GUARD_RADIUS := 13.0
const CANDIDATE_TURNS := [0.0,0.55,1.00,1.52,2.13,2.79,-0.55,-1.00,-1.52,-2.13,-2.79]
const PERSONAL_SPACE := 2.3

@export var exterior_creature: bool = false
@export_range(-1, 2) var remnant_archetype := -1
@export var fortress_crowd := false
static var _crowd_shapes: Dictionary[int, ArrayMesh] = {}
static var _crowd_paints: Dictionary[int, StandardMaterial3D] = {}
var _crowd_separation := Vector3.ZERO
var _crowd_probe: PhysicsShapeQueryParameters3D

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
		if active == value and _is_crowd():
			return
		active = value
		if not active:
			velocity = Vector3.ZERO
			if _is_crowd():
				_crowd_separation = Vector3.ZERO
				if is_instance_valid(trace):
					trace.hide()
					trace_strength = 0.0
		if _is_crowd() and is_node_ready():
			set_physics_process((active and enabled) or _shot_death_time >= 0.0)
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
var _pressure_time := 0.0
var _pressure_push := Vector3.ZERO
var trace: MeshInstance3D
var trace_strength := 0.0
var cooldown := 1.2
var spawn_delay := 1.2
var attack_damage := 12.0
var attack_repeat_delay := 1.65
var notice_radius := 90.0
var attack_range := 46.0
var pursuit_speed := 7.4
var _pursuing := false
var _last_seen_player := Vector3.INF
var _pursuit_memory := 0.0
var _search_heading := 0.0
var _at_last_sighting := false
var _reaction := Reaction.NONE
var _reaction_remaining := 0.0
var _reaction_start := Vector3.ZERO
var _reaction_goal := Vector3.ZERO
var _reaction_range := 0.0
var _roam_goal := Vector3.ZERO
var _roam_wait := 0.0
var _roam_step := 0
var _steering := Vector3.ZERO
var _steer_timer := 0.0
var _detour_sign := 1.0
var _sight_scan := 0.0
var _sight_cache := false
var _cached_aim := Vector3.ZERO
var _suspicion := 0.0
var _quiet_defeat := false
var _body_scan := 0.0
var _body_search_center := Vector3.ZERO
var _body_search_step := 0
var _body_search_dwell := 0.0
var _finisher_retreat := 0.0
var _finisher_retreat_origin := Vector3.ZERO
var warning := 0.0
var strafe_sign := 1.0
var side_timer := 0.0
var phase := 0.0
var leg_left: Node3D
var leg_right: Node3D
var collision: CollisionShape3D
var _head_collision: CollisionShape3D
var _neck_collision: CollisionShape3D
var _arm_collisions: Array[CollisionShape3D] = []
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
	collision_mask = 3 | ROOF_GUARD_MASK
	add_to_group("arena_enemy")
	player_spotted.connect(Awareness.broadcast_sighting)
	spawn_pos = global_position
	_spawn_yaw = rotation.y
	_roam_goal = spawn_pos
	_roam_wait = fposmod(spawn_pos.x*0.13+spawn_pos.z*0.27,1.3)
	_detour_sign = 1.0 if fposmod(spawn_pos.x*0.31+spawn_pos.z*0.18,2.0)<1.0 else -1.0
	health = max_health
	collision = CollisionShape3D.new()
	var bounds := CapsuleShape3D.new()
	# The movement core stays smooth but no longer fills a wide invisible
	# jacket around the narrow mannequin or uses an oversized head cap.
	bounds.height = 1.34 if not exterior_creature else 1.35
	bounds.radius = 0.245 if not exterior_creature else 0.28
	collision.position.y = 0.71
	collision.shape = bounds
	add_child(collision)

	_visual_root = _pivot(self, "VisualRig", Vector3.ZERO)
	_finisher_torso = _pivot(_visual_root, "SuspendedTorso", Vector3(0, 0.76, 0))
	if _is_crowd():
		_build_crowd_remnant()
	elif exterior_creature:
		_build_remnant()
		_batch_details(_visual_root)
	else:
		_build_dummy()
		_batch_details(_visual_root)
	_head_collision = _fitted_capsule("PosedHeadCollision", 0.095 if not exterior_creature else 0.195, 0.232 if not exterior_creature else 0.415)
	if not exterior_creature:
		_neck_collision = _fitted_capsule("TestNeckCollision", 0.051, 0.130)
	for arm_index in _arms.size():
		_arm_collisions.append(_fitted_capsule("PosedArmCollision%d" % arm_index, 0.055 if not exterior_creature else 0.092, 0.327 if not exterior_creature else 0.304))
	var beam := _type_tint if exterior_creature else Color("#ff8141")
	trace = _box(self, Vector3(0.057 if exterior_creature else 0.039, 0.046, 1), Vector3.ZERO, _mat(beam, 1.8, 0.0))
	trace.top_level = true
	trace.hide()
	cooldown = spawn_delay
	_pose_motion(0.0)
	active = true

func _fitted_capsule(label: String, radius: float, height: float) -> CollisionShape3D:
	var hit := CollisionShape3D.new()
	hit.name = label
	var bounds := CapsuleShape3D.new()
	bounds.radius = radius
	bounds.height = height
	hit.shape = bounds
	add_child(hit)
	return hit

func _set_collision_enabled(value: bool) -> void:
	collision.set_deferred("disabled", not value)
	_head_collision.set_deferred("disabled", not value)
	if is_instance_valid(_neck_collision):
		_neck_collision.set_deferred("disabled", not value)
	for limb in _arm_collisions:
		limb.set_deferred("disabled", not value)

func _build_dummy() -> void:
	# Molded orange impact-test shells over gray articulated hardware, not armor.
	var orange := _mat(Color("#ef861f"), 0.0, 0.0)
	orange.roughness = 0.38
	var seams := _mat(Color("#a85419"), 0.0, 0.0)
	var bellows := _mat(Color("#333535"), 0.0, 0.03)
	var gray := _mat(Color("#697478"), 0.0, 0.13)
	var chrome := _mat(Color("#a3acaf"), 0.0, 0.20)
	chrome.roughness = 0.35
	var black := _mat(Color("#191b19"), 0.0, 0.0)
	var yellow := _mat(Color("#f8ef59"), 0.05, 0.0)
	var lamp := Color("#79e5bd") if max_health < 100.0 else (Color("#ff694c") if max_health > 180.0 else Color("#ffe08e"))
	visor = _mat(lamp, 1.2, 0.02)
	body_mat = orange
	var torso := _finisher_torso
	_loft(torso, "TaperedThorax", Vector3.ZERO, [
		Vector4(0.235, 0.148, 0.080, 0.008), Vector4(0.275, 0.174, 0.113, -0.004),
		Vector4(0.356, 0.186, 0.132, 0.001), Vector4(0.472, 0.219, 0.154, 0.002),
		Vector4(0.537, 0.235, 0.122, 0.007), Vector4(0.575, 0.182, 0.098, 0.010),
		Vector4(0.619, 0.076, 0.060, 0.013)], orange, 24, 1)
	var waist := _pivot(torso, "RibbedRubberWaist", Vector3(0, 0.146, 0.013))
	_loft(waist, "FlexCore", Vector3.ZERO, [
		Vector4(-0.080, 0.152, 0.104, 0.006), Vector4(-0.036, 0.145, 0.101, 0.005),
		Vector4(0.050, 0.139, 0.093, 0.004), Vector4(0.110, 0.150, 0.080, 0.003)], bellows, 20)
	for rib in 8:
		var edge := _pivot(waist, "BellowsRib", Vector3(0, -0.064 + rib * 0.023, 0))
		_loft(edge, "", Vector3.ZERO, [
			Vector4(-0.007, 0.143, 0.087, 0.0), Vector4(-0.003, 0.153, 0.102, 0.0),
			Vector4(0.004, 0.152, 0.101, 0.0), Vector4(0.009, 0.142, 0.087, 0.0)], gray if rib % 3 == 0 else bellows, 20)
	_loft(torso, "MoldedPelvicShield", Vector3.ZERO, [
		Vector4(-0.135, 0.049, 0.057, -0.028), Vector4(-0.094, 0.094, 0.090, -0.016),
		Vector4(-0.030, 0.168, 0.126, 0.002), Vector4(0.047, 0.166, 0.122, 0.003),
		Vector4(0.076, 0.151, 0.103, 0.005)], orange, 24, 1)
	var neck := _pivot(torso, "ExposedInstrumentedNeck", Vector3(0, 0.651, 0.013))
	_cylinder(neck, 0.042, 0.104, Vector3.ZERO, gray, Vector3.ZERO)
	for ring in 4:
		_cylinder(neck, 0.052 - ring * 0.001, 0.013, Vector3(0, -0.044 + ring * 0.029, 0), chrome, Vector3.ZERO)
	_head = _pivot(torso, "MoldedTestHead", Vector3(0, 0.711, 0.013))
	_loft(_head, "SculptedOrangeFace", Vector3.ZERO, [
		Vector4(-0.033, 0.040, 0.042, -0.036), Vector4(-0.015, 0.058, 0.052, -0.028),
		Vector4(0.013, 0.068, 0.067, -0.013), Vector4(0.047, 0.078, 0.085, 0.0),
		Vector4(0.082, 0.092, 0.093, 0.012), Vector4(0.119, 0.093, 0.091, 0.014),
		Vector4(0.155, 0.084, 0.086, 0.016), Vector4(0.187, 0.051, 0.058, 0.015),
		Vector4(0.194, 0.015, 0.019, 0.015)], orange, 36, 2)
	# Subtle molded mouth line and sockets: no painted eyes, no visor or faceplate.
	_sphere(_head, Vector3(0.046, 0.006, 0.005), Vector3(0, 0.010, -0.081), seams)
	for side: float in [-1., 1.]:
		var temple := _pivot(_head, "CalibrationTempleL" if side < 0.0 else "CalibrationTempleR", Vector3(side * 0.090, 0.113, -0.007))
		temple.rotation.y = -side * PI * 0.5
		_test_disc(temple, Vector3.ZERO, 0.034, black, yellow)
		_make_dummy_limb(side, orange, seams, bellows, gray, chrome, black, yellow)
	var chest_mark := _pivot(torso, "CalibrationChest", Vector3(0.0, 0.475, -0.154))
	_test_disc(chest_mark, Vector3.ZERO, 0.046, black, yellow)
	var back_mark := _pivot(torso, "CalibrationBack", Vector3(0.0, 0.474, 0.154))
	_test_disc(back_mark, Vector3.ZERO, 0.039, black, yellow, true)
	_build_training_carbine()

func _loft(parent: Node3D, part_name: String, at: Vector3, bands: Array[Vector4], paint: Material, sides: int, profile: int = 0) -> void:
	# Data per level: elevation, half-width, half-depth, fore/aft shift.
	# A continuous skin keeps the vinyl forms smooth apart from actual hinge gaps.
	var surface := SurfaceTool.new()
	surface.begin(Mesh.PRIMITIVE_TRIANGLES)
	surface.set_smooth_group(0)
	var levels: Array[PackedVector3Array] = []
	for band in bands:
		var loop := PackedVector3Array()
		for i in sides:
			var angle := TAU * i / sides
			var cos_a := cos(angle)
			var sin_a := sin(angle)
			var x := cos_a * band.y
			var z := sin_a * band.z + band.w
			var y := band.x
			if profile == 2 and sin_a < -0.50:
				var nose := exp(-pow(x / 0.018, 2.0)) * exp(-pow((y - 0.050) / 0.029, 2.0))
				var sockets := exp(-pow((absf(x) - 0.038) / 0.021, 2.0)) * exp(-pow((y - 0.090) / 0.019, 2.0))
				z -= 0.035 * nose - 0.011 * sockets
			elif profile == 1:
				# Flatten the frontal panel, round the edge, and scallop the thorax at the waist.
				z = signf(sin_a) * pow(absf(sin_a), 0.68) * band.z + band.w
				if sin_a < -0.35 and y > 0.22 and y < 0.28:
					y += 0.029 * exp(-pow(x / 0.068, 2.0))
			loop.append(Vector3(x, y, z))
		levels.append(loop)
	for row in range(levels.size() - 1):
		for i in sides:
			var j := (i + 1) % sides
			var a := levels[row][i]
			var b := levels[row][j]
			var c := levels[row + 1][j]
			var d := levels[row + 1][i]
			for vertex in [a, b, c, a, c, d]:
				surface.add_vertex(vertex)
	var first := levels[0]
	var last := levels[levels.size() - 1]
	var bottom := Vector3(0, bands[0].x, bands[0].w)
	var top := Vector3(0, bands[bands.size() - 1].x, bands[bands.size() - 1].w)
	for i in sides:
		var j := (i + 1) % sides
		for vertex in [bottom, first[j], first[i], top, last[i], last[j]]:
			surface.add_vertex(vertex)
	surface.generate_normals()
	var shell := _sized_mesh(parent, surface.commit(), Vector3.ONE, at, paint)
	if not part_name.is_empty():
		shell.name = part_name

func _build_training_carbine() -> void:
	# A removable range prop, carried at the right glove's grip rather than
	# built into a limb. All details are stylized meshes, not functional parts.
	var graphite := _mat(Color("#242b31"), 0.0, 0.2)
	var blue := _mat(Color("#44718b"), 0.0, 0.1)
	var orange := _mat(Color("#fc7333"), 0.18, 0.0)
	var rubber := _mat(Color("#151817"), 0.0, 0.0)
	carried_carbine = _pivot(_forearms[1], "CarriedPracticeCarbine", Vector3(0.00, -0.271, -0.009))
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

func _make_dummy_limb(side: float, orange: Material, seams: Material, bellows: Material, gray: Material, chrome: Material, black: Material, yellow: Material) -> void:
	var arm := _pivot(_finisher_torso, "HingedShoulderL" if side < 0 else "HingedShoulderR", Vector3(side * 0.254, 0.523, 0.013))
	_arms.append(arm)
	_sphere(arm, Vector3(0.115, 0.105, 0.110), Vector3.ZERO, chrome)
	_cylinder(arm, 0.030, 0.074, Vector3(-side * 0.041, 0, 0), gray, Vector3(0, 0, PI * 0.5))
	_loft(arm, "MoldedUpperArm", Vector3.ZERO, [
		Vector4(-0.246, 0.039, 0.044, 0.0), Vector4(-0.218, 0.048, 0.061, 0.002),
		Vector4(-0.105, 0.062, 0.065, 0.007), Vector4(-0.042, 0.057, 0.057, 0.006),
		Vector4(-0.021, 0.043, 0.045, 0.003)], orange, 16)
	var elbow := _pivot(arm, "HingedElbow", Vector3(0, -0.252, 0))
	_forearms.append(elbow)
	_cylinder(elbow, 0.035, 0.114, Vector3.ZERO, gray, Vector3(0, 0, PI * 0.5))
	_cylinder(elbow, 0.020, 0.120, Vector3.ZERO, chrome, Vector3(0, 0, PI * 0.5))
	_loft(elbow, "MoldedForearm", Vector3.ZERO, [
		Vector4(-0.218, 0.027, 0.031, -0.003), Vector4(-0.175, 0.036, 0.040, 0.003),
		Vector4(-0.096, 0.052, 0.056, 0.006), Vector4(-0.047, 0.049, 0.051, 0.003),
		Vector4(-0.021, 0.035, 0.039, 0.0)], orange, 16)
	_sphere(elbow, Vector3(0.055, 0.048, 0.060), Vector3(0, -0.228, 0), chrome)
	var hand := _pivot(elbow, "MoldedHand", Vector3(0, -0.247, -0.009))
	_sphere(hand, Vector3(0.066, 0.083, 0.057), Vector3(0, -0.019, -0.005), orange)
	for digit in 4:
		var finger := _sized_mesh(hand, _unit_sphere(), Vector3(0.014, 0.064 - absf(digit - 1.4) * 0.009, 0.017), Vector3((digit - 1.5) * 0.014, -0.062, -0.014 if side > 0 else -0.004), orange)
		finger.rotation.x = -0.74 if side > 0.0 else -0.18
	_sphere(hand, Vector3(0.022, 0.046, 0.028), Vector3(-side * 0.034, -0.019, -0.011), seams)
	var leg := _pivot(_visual_root, "HingedHipL" if side < 0 else "HingedHipR", Vector3(side * 0.111, 0.724, 0.011))
	if side < 0.0:
		leg_left = leg
	else:
		leg_right = leg
	_sphere(leg, Vector3(0.154, 0.145, 0.154), Vector3.ZERO, bellows)
	_loft(leg, "MoldedUpperLeg", Vector3.ZERO, [
		Vector4(-0.338, 0.048, 0.058, 0.002), Vector4(-0.302, 0.063, 0.067, 0.000),
		Vector4(-0.204, 0.074, 0.085, -0.001), Vector4(-0.083, 0.087, 0.093, 0.005),
		Vector4(-0.038, 0.076, 0.077, 0.005)], orange, 18)
	var hip_stamp := _pivot(leg, "CalibrationHip", Vector3(side * 0.086, -0.082, 0))
	hip_stamp.rotation.y = -side * PI * 0.5
	_test_disc(hip_stamp, Vector3.ZERO, 0.031, black, yellow)
	var knee := _pivot(leg, "HingedKnee", Vector3(0, -0.340, 0.004))
	_knees.append(knee)
	_cylinder(knee, 0.043, 0.132, Vector3.ZERO, gray, Vector3(0, 0, PI * 0.5))
	_cylinder(knee, 0.023, 0.135, Vector3.ZERO, chrome, Vector3(0, 0, PI * 0.5))
	_shell(knee, Vector3(0.055, 0.097, 0.026), Vector3(0, 0.002, -0.045), bellows, 0.018)
	_loft(knee, "MoldedLowerLeg", Vector3.ZERO, [
		Vector4(-0.294, 0.031, 0.038, 0.012), Vector4(-0.233, 0.039, 0.055, 0.007),
		Vector4(-0.132, 0.055, 0.068, 0.007), Vector4(-0.053, 0.061, 0.060, 0.004),
		Vector4(-0.026, 0.047, 0.051, 0.004)], orange, 18)
	_cylinder(knee, 0.029, 0.088, Vector3(0, -0.306, 0.013), chrome, Vector3(0, 0, PI * 0.5))
	_loft(knee, "MoldedFoot", Vector3(0, -0.355, -0.048), [
		Vector4(-0.024, 0.062, 0.104, -0.007), Vector4(-0.012, 0.068, 0.108, -0.007),
		Vector4(0.015, 0.058, 0.105, -0.006), Vector4(0.031, 0.037, 0.064, 0.019),
		Vector4(0.044, 0.030, 0.040, 0.045)], orange, 16)
	_shell(knee, Vector3(0.119, 0.012, 0.184), Vector3(0, -0.380, -0.054), seams, 0.004)

func _unit_sphere() -> SphereMesh:
	var mesh := SphereMesh.new()
	mesh.radius = 0.50
	mesh.height = 1.0
	mesh.radial_segments = 10
	mesh.rings = 6
	return mesh

func _is_crowd() -> bool:
	return exterior_creature and fortress_crowd

func _build_crowd_remnant() -> void:
	# Keep the silhouette, glowing mask and animated spectral mantle;
	# don't allocate individual face plates, claws or seven orbiting wisps.
	var shape := remnant_archetype if remnant_archetype >= 0 else (2 if max_health >= 150.0 else (1 if max_health >= 120.0 else 0))
	var accents := [Color("#5de8ff"), Color("#ff914e"), Color("#cb94ff")]
	_type_tint = accents[shape]
	body_mat = _mat(Color("#465065").lerp(_type_tint, 0.25), 0.08, 0.14)
	visor = _mat(_type_tint.lightened(0.35), 1.20, 0)
	if not _crowd_paints.has(shape):
		_crowd_paints[shape] = _mat(Color("#303444").lerp(_type_tint, 0.13), 0.0, 0.02)
	var soot: Material = _crowd_paints[shape]
	var torso := _finisher_torso
	_crowd_fracture(torso,Vector3(0.56,0.67,0.45),Vector3(0,0.19,0),body_mat,Vector3(0.07,0,PI),shape+3)
	_crowd_fracture(torso,Vector3(0.22,0.34,0.10),Vector3(0,0.26,-0.183),visor,Vector3(0,0,0.15),19)
	_head = _pivot(torso,"CrowdFracturedHood",Vector3(0,0.546,0))
	_crowd_fracture(_head,Vector3(0.423,0.43,0.398),Vector3(0,0.074,0),soot,Vector3(0.03,0,0.11),8+shape)
	_crowd_fracture(_head,Vector3(0.23,0.10,0.08),Vector3(0,0.058,-0.183),visor,Vector3(0,0,PI*0.5),16)
	for side: float in [-1.0,1.0]:
		var arm := _pivot(torso,"CrowdShoulder",Vector3(side*0.254,0.371,0))
		_arms.append(arm)
		_crowd_fracture(arm,Vector3(0.261,0.32,0.27),Vector3(side*0.049,0.015,0),body_mat,Vector3(0.28,0,-side*0.52),17)
		var elbow := _pivot(arm,"CrowdForearm",Vector3(side*0.070,-0.177,0))
		_forearms.append(elbow)
		_crowd_fracture(elbow,Vector3(0.16,0.40,0.14),Vector3(side*0.025,-0.144,-0.015),soot,Vector3(0,0.10,side*0.21),21)
		var mantle := _pivot(_visual_root,"CrowdMantle",Vector3(side*0.115,0.662,0.11))
		if side<0.0:
			leg_left = mantle
		else:
			leg_right = mantle
		_crowd_fracture(mantle,Vector3(0.27,0.72,0.27),Vector3(side*0.032,-0.23,0.075),body_mat,Vector3(-0.39,0.07,side*0.24),28+shape)
	cannon = _pivot(_forearms[1],"AshFocus",Vector3(0,-0.262,-0.147))
	_charge_light = _crowd_fracture(cannon,Vector3(0.17,0.175,0.17),Vector3.ZERO,visor,Vector3(0.52,0.65,0.38),23)
	var mote_at := Vector3(-0.24,-0.13,-0.16)
	var mote := _pivot(torso,"CrowdEmber",mote_at)
	_wisps.append(mote)
	_wisp_rest.append(mote_at)
	_crowd_fracture(mote,Vector3(0.077,0.144,0.070),Vector3.ZERO,visor,Vector3(0.23,0,-0.31),24)
	_crowd_probe = PhysicsShapeQueryParameters3D.new()
	var reach := SphereShape3D.new()
	reach.radius = PERSONAL_SPACE
	_crowd_probe.shape = reach
	_crowd_probe.collision_mask = 2
	_crowd_probe.exclude = [get_rid()]

func _crowd_fracture(parent: Node3D,size: Vector3,at: Vector3,paint: Material,angles: Vector3,salt: int) -> MeshInstance3D:
	if not _crowd_shapes.has(salt):
		_crowd_shapes[salt] = _fracture_mesh(salt)
	var mesh := _sized_mesh(parent,_crowd_shapes[salt],size,at,paint)
	mesh.rotation = angles
	mesh.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	return mesh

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

func is_pursuing() -> bool:
	if not _pursuing or _pursuit_memory<=0.0 or not enabled or not is_instance_valid(player):
		return false
	var player_health: Variant = player.get(&"health")
	return player_health==null or float(player_health)>0.0

func has_combat_reaction() -> bool:
	return enabled and _reaction_remaining>0.0

# Positive: visual suspicion. -1: noise. -2: body report. 2: confirmed.
func stealth_status() -> float:
	if not enabled or not active or not is_instance_valid(player) or not is_visible_in_tree():
		return 0.0
	if is_pursuing():
		return 2.0 if _sight_cache else -1.0
	if _suspicion>0.0:
		return _suspicion
	if has_combat_reaction() and _reaction!=Reaction.SCATTER:
		return -2.0 if _reaction==Reaction.BODY else -1.0
	return 0.0

func hear_footstep(actor: Node3D,where: Vector3,reach: float) -> void:
	if not active or not enabled or _finisher_held or is_pursuing() or has_combat_reaction():
		return
	if not is_instance_valid(player):
		player = actor
	elif player!=actor:
		return
	var offset := where-global_position
	if absf(offset.y)>3.5 or offset.length_squared()>reach*reach:
		return
	# A solid wall dulls noise, and a noise report never includes live tracking.
	if offset.length_squared()>reach*reach*0.19 and not _ray_reaches_player(_sight_origin(),_player_center()):
		return
	_begin_reaction(Reaction.HEARD,where,2.8,reach)

func hear_gunshot(origin: Vector3) -> void:
	if not enabled or _finisher_held or not active or knows_player_whereabouts() or absf(origin.y-global_position.y)>16.0:
		return
	# One local noise sample. Scatter and direct-hit reactions retain priority.
	if not has_combat_reaction() or _reaction==Reaction.HEARD:
		_begin_reaction(Reaction.GUNSHOT,origin,7.0,38.0)

func receive_body_report(location: Vector3) -> void:
	if not enabled or _finisher_held or knows_player_whereabouts() or not location.is_finite():
		return
	if _reaction==Reaction.BODY and has_combat_reaction():
		return
	var travel := Vector2(location.x-global_position.x,location.z-global_position.z).length()
	_begin_reaction(Reaction.BODY,location,clampf(7.0+travel/6.4,7.0,BODY_SEARCH_MAX_SECONDS),122.0)
	_body_search_center = location
	_body_search_step = 0
	_body_search_dwell = 0.0

func notice_finisher(actor: Node3D,origin: Vector3,duration: float) -> void:
	if not is_instance_valid(actor) or not active or not enabled or _finisher_held or duration<=0.0:
		return
	var offset := origin-global_position
	if absf(offset.y)>3.6 or offset.length_squared()>Awareness.FINISHER_RETREAT_RADIUS*Awareness.FINISHER_RETREAT_RADIUS:
		return
	# A melee animation is conspicuous, but never through actual scenery.
	# Use the same physics mask as ordinary vision; keep its confirmed target
	# identity distinct from the position that seeds a temporary backstep.
	var heights: Array[float] = [0.82,1.38]
	for y: float in heights:
		var query := PhysicsRayQueryParameters3D.create(_sight_origin(),origin+Vector3.UP*y,SIGHT_MASK,[get_rid()])
		query.hit_from_inside = true
		if get_world_3d().direct_space_state.intersect_ray(query).get("collider")==actor:
			_finisher_retreat = minf(duration,FINISHER_RETREAT_MAX_TIME)
			_finisher_retreat_origin = origin
			if not is_instance_valid(player):
				player = actor
			warning = 0.0
			_steer_timer = 0.0
			return

func _look_for_bodies(delta: float) -> void:
	_body_scan -= delta
	if _body_scan>0.0 or _pursuing:
		return
	_body_scan = 0.34 + fposmod(spawn_pos.x*0.037+spawn_pos.z*0.065,0.25)
	if get_tree().get_node_count_in_group(Awareness.BODY_GROUP)==0:
		return
	var eye := _sight_origin()
	var facing := -global_basis.z
	var squad := Awareness._squad(self)
	for corpse: Node3D in get_tree().get_nodes_in_group(Awareness.BODY_GROUP):
		if not corpse.is_visible_in_tree() or corpse.get_meta(&"body_reported",false):
			continue
		var at := corpse.global_position + Vector3.UP*0.37
		var delta_to_body := at-eye
		var d2 := delta_to_body.length_squared()
		if d2>Awareness.BODY_VIEW*Awareness.BODY_VIEW or Awareness._squad(corpse)!=squad:
			continue
		var planar := Vector3(delta_to_body.x,0,delta_to_body.z)
		if not _can_look_up_to(eye,at) or (planar.length_squared()>2.0 and facing.dot(planar.normalized())<CONE_EDGE):
			continue
		var query := PhysicsRayQueryParameters3D.create(eye,at,SIGHT_MASK,[get_rid()])
		query.hit_from_inside = true
		if get_world_3d().direct_space_state.intersect_ray(query).is_empty():
			Awareness.report_body(self,corpse)
			break

func knows_player_whereabouts() -> bool:
	return is_pursuing() or (has_combat_reaction() and _reaction==Reaction.SIGHTING)

func register_projectile_hit(origin: Vector3) -> void:
	if not enabled or knows_player_whereabouts() or (_reaction==Reaction.INVESTIGATE and has_combat_reaction()):
		return
	_begin_reaction(Reaction.INVESTIGATE,origin,INVESTIGATE_SECONDS,INVESTIGATE_RANGE)

func scatter_from(impact: Vector3) -> void:
	if not enabled or knows_player_whereabouts() or (has_combat_reaction() and _reaction not in [Reaction.HEARD,Reaction.GUNSHOT]):
		return
	var away := global_position-impact
	away.y = 0.0
	if away.length_squared()<0.01:
		away = -global_basis.z
	var spread := fposmod(spawn_pos.x*0.31+spawn_pos.z*0.53,0.76)-0.38
	_begin_reaction(Reaction.SCATTER,global_position+away.normalized().rotated(Vector3.UP,spread)*SCATTER_RANGE,SCATTER_SECONDS,SCATTER_RANGE)

func receive_sighting(last_seen: Vector3) -> void:
	if not enabled or is_pursuing():
		return
	# The call contains one position, not a live player reference.
	_begin_reaction(Reaction.SIGHTING,last_seen,SIGHTING_SECONDS,102.0)

func _begin_reaction(kind: Reaction, target: Vector3, seconds: float, reach: float) -> void:
	var displacement := target-global_position
	displacement.y = 0.0
	_reaction = kind
	_reaction_remaining = seconds
	_reaction_start = global_position
	_reaction_goal = global_position+displacement.limit_length(reach)
	_reaction_range = reach
	_steer_timer = 0.0

func _clear_reaction() -> void:
	_reaction = Reaction.NONE
	_reaction_remaining = 0.0
	_body_search_step = 0
	_body_search_dwell = 0.0

func _body_patrol(delta: float) -> Vector3:
	var offset := _reaction_goal-global_position
	offset.y = 0.0
	if offset.length_squared()>1.45:
		return _route_step(offset.normalized(),delta)
	_body_search_dwell += delta
	if _body_search_dwell<0.33:
		var sweep := sin(_body_search_dwell*PI/0.33)*0.78
		var sign := 1.0 if _body_search_step%2==0 else -1.0
		global_rotation.y += sign*sweep*delta*3.0
		return Vector3.ZERO
	_body_search_dwell = 0.0
	_body_search_step += 1
	var theta := fposmod(spawn_pos.x*0.23+spawn_pos.z*0.41+float(_body_search_step)*2.39996,TAU)
	var reach := BODY_SEARCH_RADIUS*(0.57 if _body_search_step%2==0 else 1.0)
	_reaction_goal = _body_search_center+Vector3(cos(theta)*reach,0.0,sin(theta)*reach)
	_reaction_goal.y = global_position.y
	_steer_timer = 0.0
	return _route_step(Vector3(cos(theta),0.0,sin(theta)),delta)


func _reaction_motion(delta: float) -> Vector3:
	_reaction_remaining = maxf(0.0,_reaction_remaining-delta)
	if _reaction_remaining<=0.0:
		_clear_reaction()
		return Vector3.ZERO
	if _reaction==Reaction.BODY:
		return _body_patrol(delta)
	var offset := _reaction_goal-global_position
	offset.y = 0.0
	var traveled := Vector2(global_position.x-_reaction_start.x,global_position.z-_reaction_start.z).length()
	if offset.length_squared()<0.72 or traveled>=_reaction_range-0.55:
		if _reaction not in [Reaction.SIGHTING,Reaction.BODY,Reaction.GUNSHOT]:
			_clear_reaction()
		return Vector3.ZERO
	return _route_step(offset.normalized(),delta)

func _remember_sighting(point: Vector3) -> void:
	if not _last_seen_player.is_finite() or _last_seen_player.distance_squared_to(point)>0.25:
		_at_last_sighting = false
	_last_seen_player = point
	_pursuit_memory = PURSUIT_MEMORY

func age_hidden_pursuit(delta: float) -> void:
	if not _pursuing:
		return
	_pursuit_memory = maxf(0.0,_pursuit_memory-delta)
	if _pursuit_memory<=0.0:
		clear_pursuit()

func clear_pursuit() -> void:
	_pursuing = false
	_pursuit_memory = 0.0
	_last_seen_player = Vector3.INF
	_at_last_sighting = false
	_clear_reaction()
	warning = 0.0
	_steer_timer = 0.0
	_steering = Vector3.ZERO
	_sight_scan = 0.0
	_sight_cache = false
	_suspicion = 0.0

func _sight_origin() -> Vector3:
	return global_position + Vector3.UP * 1.34

func _can_look_up_to(eye: Vector3, at: Vector3) -> bool:
	# Keep point-blank overhead snapshots out of the close-range yaw
	# exception. Farther targets can be roughly one floor above the guard.
	var offset := at-eye
	if offset.y<=0.0:
		return true
	var ground_range := Vector2(offset.x,offset.z).length()
	return offset.y<=minf(MAX_SIGHT_RISE,UPWARD_NEAR_PAD+ground_range*UPWARD_SIGHT_SLOPE)


func _wander(delta: float) -> Vector3:
	if not exterior_creature:
		return Vector3.ZERO
	var to_goal := _roam_goal-global_position
	to_goal.y = 0.0
	_roam_wait -= delta
	if _roam_wait<=0.0:
		_roam_step += 1
		var angle := fposmod(spawn_pos.x*0.73+spawn_pos.z*0.43+float(_roam_step)*2.39996,TAU)
		var radius := GUARD_RADIUS*(0.42+fposmod(float(_roam_step)*0.297,0.51))
		_roam_goal = spawn_pos + Vector3(sin(angle)*radius,0.0,cos(angle)*radius)
		_roam_wait = 4.0+fposmod(float(_roam_step)*0.719,2.0)
		to_goal = _roam_goal-global_position
		to_goal.y = 0.0
	return to_goal.normalized()*0.56 if to_goal.length_squared()>0.85 else Vector3.ZERO

func _route_step(desired: Vector3,delta: float) -> Vector3:
	# Reuse a short-lived obstacle/ledge steering result.
	if not exterior_creature or desired.length_squared()<0.01 or not is_on_floor():
		return desired
	_steer_timer -= delta
	if _steer_timer>0.0:
		return _steering*desired.length()
	_steer_timer = 0.20
	var success := Vector3.ZERO
	var forward := desired.normalized()
	var foot := global_position
	var world := get_world_3d().direct_space_state
	var ignored := [get_rid()] as Array[RID]
	if is_instance_valid(player) and player is CollisionObject3D:
		ignored.append((player as CollisionObject3D).get_rid())
	for turn: float in CANDIDATE_TURNS:
		var direction := forward.rotated(Vector3.UP,turn*_detour_sign)
		var ahead := foot + direction*1.65
		var body_ray := PhysicsRayQueryParameters3D.create(foot+Vector3.UP*0.68,ahead+Vector3.UP*0.68,SIGHT_MASK|ROOF_GUARD_MASK,ignored)
		if not world.intersect_ray(body_ray).is_empty():
			continue
		var floor_ray := PhysicsRayQueryParameters3D.create(ahead+Vector3.UP*1.5,ahead-Vector3.UP*1.45,SIGHT_MASK,ignored)
		var floor_hit := world.intersect_ray(floor_ray)
		if floor_hit.is_empty() or floor_hit.normal.y<0.49 or floor_hit.position.y>foot.y+0.92:
			continue
		success = direction
		if turn < -0.54:
			_detour_sign *= -1.0
		break
	_steering = success
	return _steering*desired.length()

func reset_enemy() -> void:
	if is_in_group(Awareness.BODY_GROUP):
		remove_from_group(Awareness.BODY_GROUP)
	remove_meta(&"body_reported")
	_quiet_defeat = false
	_body_scan = 0.0
	_finisher_retreat = 0.0
	clear_pursuit()
	_roam_goal = spawn_pos
	_roam_wait = fposmod(spawn_pos.x*0.13+spawn_pos.z*0.27,1.3)
	_roam_step = 0
	global_position = spawn_pos
	rotation.y = _spawn_yaw
	strafe_sign = 1.0
	side_timer = 0.0
	phase = 0.0
	_pressure_time = 0.0
	_pressure_push = Vector3.ZERO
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
	_set_collision_enabled(true)
	if _is_crowd():
		_crowd_separation = Vector3.ZERO
		set_physics_process(active)

func is_head_hit(physics_shape_index: int) -> bool:
	if physics_shape_index < 0 or not enabled or not is_instance_valid(_head_collision):
		return false
	return shape_owner_get_owner(shape_find_owner(physics_shape_index)) == _head_collision

func take_quiet_damage(amount: float) -> void:
	if not enabled:
		return
	_quiet_defeat = true
	take_damage(amount)
	if enabled:
		_quiet_defeat = false

func finish_melee(quiet: bool = false) -> void:
	if quiet:
		take_quiet_damage(1000000.0)
	else:
		take_damage(1000000.0)

func begin_stealth_finisher(actor_at: Vector3) -> void:
	begin_finisher(actor_at)
	_finisher_yaw = global_rotation.y

func _leave_quiet_body() -> void:
	_visual_root.scale = Vector3.ONE
	_visual_root.position = Vector3(0.0,0.24,0.13)
	_visual_root.rotation = Vector3(0,0,-1.48)
	_finisher_torso.position = Vector3(0,0.76,0)
	_finisher_torso.rotation = Vector3.ZERO
	visor.emission_energy_multiplier = 0.08
	# Quiet bodies remain readable, but don't collide, take hits or stay active.
	Awareness.register_body(self)
	show()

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
	clear_pursuit()
	if not _finisher_held:
		_begin_shot_death()
	trace.hide()
	_set_collision_enabled(false)
	defeated.emit()


func _begin_shot_death() -> void:
	# Defeat/collision is immediate; this rig-only tail never blocks the path or target lock.
	_shot_death_time = 0.0
	if _is_crowd():
		set_physics_process(true)
	var variation := 3 if exterior_creature else 4
	var spawn_salt := absi(roundi(spawn_pos.x * 13.0 + spawn_pos.z * 11.0))
	_shot_death_style = (spawn_salt + _shot_death_count) % variation
	_shot_death_direction = 1.0 if (spawn_salt + _shot_death_count) % 2 == 0 else -1.0
	_shot_death_count += 1
	_shot_death_duration = (0.66 + float(_shot_death_style) * 0.12) if exterior_creature else (0.78 + float(_shot_death_style) * 0.13)
	_warning_off_for_death()

func apply_shot_pressure(direction: Vector3, duration: float, impulse: float) -> void:
	# These are fictional game balance effects. The body's normal movement
	# solve handles contact and zone limits; this never teleports a target.
	if not enabled or _finisher_held or duration <= 0.0:
		return
	_pressure_time = maxf(_pressure_time, minf(duration, 0.66))
	var planar := Vector3(direction.x, 0.0, direction.z)
	if planar.length_squared() > 0.0001 and impulse > 0.0:
		_pressure_push = (planar.normalized() * impulse).limit_length(7.0)
	warning = 0.0
	visor.emission_energy_multiplier = 1.2

func _warning_off_for_death() -> void:
	_pressure_time = 0.0
	_pressure_push = Vector3.ZERO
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
	if _quiet_defeat:
		_visual_root.position = Vector3(0,0.24*settle,0.13*settle)
		_visual_root.rotation = Vector3(0.12*hit,0,-1.48*settle)
		visor.emission_energy_multiplier = 1.15*(1.0-settle)+0.08
	elif exterior_creature:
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
		if _quiet_defeat:
			_leave_quiet_body()
		else:
			hide()
		if _is_crowd():
			set_physics_process(false)

func begin_finisher(actor_at: Vector3) -> void:
	_finisher_held = true
	_pressure_time = 0.0
	_pressure_push = Vector3.ZERO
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
	else:
		_update_collision_pose()

func end_finisher() -> void:
	if not _finisher_held:
		return
	_finisher_held = false
	if not enabled:
		if _quiet_defeat:
			_leave_quiet_body()
		else:
			hide()
		if _is_crowd():
			set_physics_process(false)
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
	if not is_instance_valid(player):
		clear_pursuit()
		return
	var player_health: Variant = player.get(&"health")
	if player_health!=null and float(player_health)<=0.0:
		clear_pursuit()
		return
	if player.get(&"active")==false:
		return

	_look_for_bodies(delta)
	var offset := player.global_position - global_position
	var distance_3d := offset.length()
	offset.y = 0.0
	var distance := offset.length()
	var destination := _player_center()
	var eye := _sight_origin()
	var low: bool = player.get(&"is_crouched")==true and player.get(&"is_sliding")!=true
	var rushing: bool = player.get(&"is_sprinting")==true or player.get(&"is_sliding")==true
	var forward := -global_basis.z
	var alignment := Vector2(forward.x,forward.z).normalized().dot(Vector2(offset.x,offset.z).normalized())
	var body_alerted := _reaction==Reaction.BODY and has_combat_reaction()
	var cone := BODY_ALERT_CONE if body_alerted else CONE_EDGE
	var visual_reach := notice_radius*(1.30 if body_alerted else 1.0)
	var near_limit := 1.5 if low else 2.4
	var inside_cone := alignment>=cone or distance_3d<=near_limit
	var crouch_scale := (0.82 if body_alerted else 0.66) if low and not _pursuing else 1.0
	var can_notice := distance_3d<=visual_reach*crouch_scale and inside_cone and _can_look_up_to(eye,destination)
	var fresh_sight := false
	_sight_scan -= delta
	# Keep attacks and meaningful close peeks current; stagger idle distant rays.
	if not can_notice:
		_sight_cache = false
		_sight_scan = 0.0
	elif _sight_scan<=0.0 or (_pursuing and distance_3d<=attack_range+3.0) or distance_3d<=18.0:
		_sight_scan = 0.15 + fposmod(spawn_pos.x*0.14+spawn_pos.z*0.19,0.07)
		_sight_cache = _ray_reaches_player(eye,destination)
		if not _sight_cache:
			var shoulder := player.global_position + Vector3.UP * (0.82 if player.get(&"is_crouched")==true else 1.40)
			if _can_look_up_to(eye,shoulder) and _ray_reaches_player(eye,shoulder):
				destination = shoulder
				_sight_cache = true
		_cached_aim = destination
		fresh_sight = _sight_cache
	if _sight_cache:
		destination = _cached_aim
	if not _pursuing:
		if _sight_cache:
			var rate := lerpf(3.9,0.94,smoothstep(2.0,maxf(18.0,visual_reach),distance_3d))
			rate *= 0.36 if low else (1.48 if rushing else 1.0)
			rate *= (1.55 if body_alerted else 1.0)
			rate *= lerpf(0.62,1.0,smoothstep(cone,0.9,alignment)) if distance_3d>near_limit else 1.0
			_suspicion = minf(1.0,_suspicion+rate*delta)
			if _suspicion>=1.0:
				# Never report a sighting based only on the distant scan cache.
				if _ray_reaches_player(eye,_player_center()) or _ray_reaches_player(eye,destination):
					_pursuing = true
					fresh_sight = true
					_suspicion = 0.0
					_clear_reaction()
					_steer_timer = 0.0
					player_spotted.emit(self,player.global_position)
				else:
					_sight_cache = false
					_suspicion = 0.90
		else:
			_suspicion = move_toward(_suspicion,0.0,SUSPICION_FADE*delta)
	if _pursuing:
		if fresh_sight:
			_remember_sighting(player.global_position)
		else:
			age_hidden_pursuit(delta)
	var sees_player := _sight_cache and _pursuing

	var direction := offset.normalized()
	if is_pursuing():
		var track := _last_seen_player-global_position
		track.y = 0.0
		direction = track.normalized()
	var goal := Vector3.ZERO
	var reaction_speed := 4.5
	var reacting := has_combat_reaction()
	var retreating := _finisher_retreat>0.0
	if retreating and "_finisher_locked" in player and player.get(&"_finisher_locked")!=true:
		retreating = false
		_finisher_retreat = 0.0
	_finisher_retreat = maxf(0.0,_finisher_retreat-delta)
	if retreating:
		var away := global_position-_finisher_retreat_origin
		away.y = 0.0
		var backstep := away.normalized() if away.length_squared()>0.01 else global_basis.z
		goal = _route_step(backstep,delta)+_separate_guards()*0.34
		reaction_speed = 5.9
	elif is_pursuing():
		if sees_player and distance<=15.0:
			side_timer -= delta
			if side_timer<=0.0:
				side_timer = 1.65
				strafe_sign *= -1.0
			var sideways := direction.cross(Vector3.UP)*strafe_sign
			if distance>8.0:
				goal = direction+sideways*0.38
			elif distance<4.3:
				goal = -direction+sideways*0.47
			else:
				goal = sideways*0.72
		elif not sees_player and global_position.distance_squared_to(Vector3(_last_seen_player.x,global_position.y,_last_seen_player.z))<1.55:
			# Stop where contact was lost and scan locally, not toward the live player.
			if not _at_last_sighting:
				_at_last_sighting = true
				_search_heading = global_rotation.y
			var sweep := sin((PURSUIT_MEMORY-_pursuit_memory)*2.6)*1.47
			global_rotation.y = lerp_angle(global_rotation.y,_search_heading+sweep,1.0-exp(-7.0*delta))
		else:
			goal = direction
		if warning>0.0:
			goal *= 0.42
		goal = _route_step(goal,delta)+_separate_guards()*0.88
	elif reacting:
		reaction_speed = (7.1 if _reaction==Reaction.SCATTER else (6.3 if _reaction==Reaction.BODY and _body_search_step==0 else (5.9 if _reaction==Reaction.SIGHTING else 4.5)))
		goal = _reaction_motion(delta)
		if goal.length_squared()>0.01:
			goal += _separate_guards()*0.50
	elif _sight_cache and _suspicion>0.0:
		# Stop and look at the visible movement without starting a chase.
		goal = _separate_guards()*0.38
	else:
		goal = _route_step(_wander(delta),delta)+_separate_guards()*0.55
		var from_home := global_position-spawn_pos
		from_home.y = 0.0
		var home_distance := from_home.length()
		if home_distance>GUARD_RADIUS*0.76:
			var outward := from_home/home_distance
			var leash := smoothstep(GUARD_RADIUS*0.76,GUARD_RADIUS,home_distance)
			goal -= outward*(maxf(0.0,goal.dot(outward))+0.55)*leash
	var watching := _sight_cache and _suspicion>0.0
	var glance := _cached_aim-global_position
	glance.y = 0.0
	var facing := -goal if retreating else (direction if sees_player else (glance.normalized() if watching else goal))
	if facing.length_squared()>0.075 and not (_at_last_sighting and not sees_player) and (retreating or is_pursuing() or exterior_creature or reacting or watching):
		global_rotation.y = lerp_angle(global_rotation.y,atan2(-facing.x,-facing.z),1.0-exp(-13.0*delta))

	var under_pressure := _pressure_time>0.0
	var speed := goal.limit_length(1.0)*(pursuit_speed if not retreating and is_pursuing() and (not sees_player or distance>15.0) else reaction_speed)
	var acceleration := 17.0 if is_pursuing() else 22.0
	if under_pressure:
		speed = _pressure_push
		acceleration = 65.0
		_pressure_time = maxf(0.0, _pressure_time - delta)
		_pressure_push = _pressure_push.move_toward(Vector3.ZERO, 10.0 * delta)
		if _pressure_time <= 0.0:
			_pressure_push = Vector3.ZERO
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
	var can_fire := not retreating and not under_pressure and sees_player and distance_3d < attack_range and _visible_target(destination)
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
	_finisher_torso.rotation.x -= minf(_pressure_time, 0.3) * 0.86
	for i: int in range(_arms.size()):
		var side: float = -1.0 if i == 0 else 1.0
		var raised: float = 0.63 if exterior_creature else 1.02
		_arms[i].rotation = Vector3(beat * side * stride * 0.19 + (raised + charge * 0.25 if i == 1 else 0.12), 0.0, side * (0.31 if exterior_creature else 0.105))
		_forearms[i].rotation.x = 0.18 + (0.40 if i == 1 else 0.10) + beat * side * stride * 0.04

	_update_collision_pose()

func _update_collision_pose() -> void:
	var torso := _finisher_torso.transform
	var head_offset := Vector3(0, 0.086, 0.012) if not exterior_creature else Vector3(0, 0.074, 0)
	_fit_shape(_head_collision, torso * _head.transform * Transform3D(Basis.IDENTITY, head_offset))
	if is_instance_valid(_neck_collision):
		_fit_shape(_neck_collision, torso * Transform3D(Basis.IDENTITY, Vector3(0, 0.651, 0.013)))
	for i in _arm_collisions.size():
		var side := -1.0 if i == 0 else 1.0
		var local := Transform3D(Basis.IDENTITY, Vector3(0, -0.109, 0.006))
		if exterior_creature:
			local = Transform3D(Basis.from_euler(Vector3(0.28, 0, -side * 0.52)), Vector3(side * 0.049, 0.015, 0))
		_fit_shape(_arm_collisions[i], torso * _arms[i].transform * local)

func _fit_shape(hit: CollisionShape3D, pose: Transform3D) -> void:
	if not hit.transform.is_equal_approx(pose):
		hit.transform = pose

func _separate_guards() -> Vector3:
	if _is_crowd():
		# A shell-shaped local probe replaces a full group scan per guard.
		# Stagger updates across frames; physics itself still sweeps on each tick.
		if (Engine.get_physics_frames()+get_instance_id())%4==0:
			_crowd_separation = _sample_crowd_neighbors()
		return _crowd_separation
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

func _sample_crowd_neighbors() -> Vector3:
	var at := global_position
	_crowd_probe.transform = Transform3D(Basis.IDENTITY,at+Vector3.UP*0.71)
	var separation := Vector3.ZERO
	var seen := {}
	for hit: Dictionary in get_world_3d().direct_space_state.intersect_shape(_crowd_probe,24):
		var other: Node3D = hit.get("collider")
		if not is_instance_valid(other) or not other.is_in_group(&"arena_enemy") or not other.get(&"active") or not other.get(&"enabled"):
			continue
		var id := other.get_instance_id()
		if seen.has(id):
			continue
		seen[id] = true
		var away := at-other.global_position
		if absf(away.y)>1.5:
			continue
		away.y = 0
		var gap := away.length()
		if gap<PERSONAL_SPACE:
			var outward := away/gap if gap>0.01 else (Vector3.RIGHT if get_instance_id()<id else Vector3.LEFT)
			separation += outward*(1.0-gap/PERSONAL_SPACE)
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
	var mount := _sight_origin()-Vector3.UP*0.36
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
	_sized_mesh(parent, _fracture_mesh(salt), size, at, mat).rotation = angles

func _fracture_mesh(salt: int) -> ArrayMesh:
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
	return mesh.commit()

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
