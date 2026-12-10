extends CharacterBody3D

const ContactFX = preload("res://scripts/basin_contact_fx.gd")

signal defeated
signal player_spotted(witness: CharacterBody3D, last_seen: Vector3)

const Choreo = preload("res://scripts/enemy_choreography.gd")
const RemnantSculpt = preload("res://scripts/remnant_sculpt.gd")
const TutorialGridline := preload("res://scripts/tutorial_gridline_prop.gd")
const FIELD_AUDIO = preload("res://scripts/field_audio.gd")
const Awareness = preload("res://scripts/combat_awareness.gd")
const INVESTIGATE_RANGE := 24.0
const INVESTIGATE_SECONDS := 5.0
const CLOSE_GUNFIRE_REACH := 8.0
const CLOSE_GUNFIRE_WINDOW := 0.65
const SCATTER_RANGE := 9.0
const SCATTER_SECONDS := 2.3
const SIGHTING_SECONDS := 8.0
const FORTRESS_LOCAL_RESPONSE := 38.0
const FORTRESS_SEARCH_DISTANCE := 16.0
const FORTRESS_CONTACT_RANGE := 46.0
const FORTRESS_KEEP_CONTACT_RANGE := 56.0
const FORTRESS_KEEP_HOME_LEASH := 61.0
const FORTRESS_VISUAL_RANGE := 65.0
const FORTRESS_FIRE_RANGE := 31.0
const FORTRESS_HOME_LEASH := 48.0
const BODY_SEARCH_RADIUS := 6.8
const BODY_SEARCH_MAX_SECONDS := 24.0
const BODY_ALERT_CONE := 0.57 # ~55 degrees either side while searching a body
const FINISHER_RETREAT_MAX_TIME := 1.08
const COOLED_SHELL_GROUP := &"transient_remnant_shell"
const COOLED_SHELL_CAP := 10
const COOLED_SHELL_SECONDS := 22.0
const COOLED_SHELL_RETRACT := 1.0
static var _cooled_shell_paint: StandardMaterial3D
static var _cooled_shell_seats := {}
enum Reaction { NONE, SCATTER, INVESTIGATE, SIGHTING, HEARD, GUNSHOT, BODY }
const SUSPICION_FADE := 0.87
const REMNANT_SUSPICION_FADE := 1.50
const INITIAL_CONTACT_DELAY := 0.26
const REACQUIRE_DELAY := 0.32
const FIRST_FIRE_TELL := 0.65
const LATER_FIRE_TELL := 0.48
const PURSUIT_MEMORY := 7.0
const OUTDOOR_KEEP_CONTACT_BONUS := 18.0
const CONE_EDGE := 0.70710678 # 45 degrees either side of forward.
const MAX_SIGHT_RISE := 6.25
const UPWARD_SIGHT_SLOPE := 0.51
const UPWARD_NEAR_PAD := 1.2
const ROOF_GUARD_MASK := 16

const SIGHT_MASK := 1
const GUARD_RADIUS := 13.0
const CANDIDATE_TURNS := [0.0,0.55,1.00,1.52,2.13,2.79,-0.55,-1.00,-1.52,-2.13,-2.79]
const PERSONAL_SPACE := 2.3
const OUTDOOR_STEER_CLEARANCE := .30

@export var exterior_creature: bool = false
## Optional miniboss-free armor role: keep the fitted head as a one-hit weakness.
@export var sidearm_headshot_only := false
@export_range(-1, 5) var remnant_archetype := -1
var _remnant_form := 0
@export var fortress_crowd := false
var _crowd_separation := Vector3.ZERO
var _crowd_probe: PhysicsShapeQueryParameters3D

var max_health := 140.0
var health := 140.0
var spawn_pos := Vector3.ZERO
var fixed_street_turnaround := Vector3.INF
# Authored room limits keep guards off the connecting threshold even with a clear shot.
var arena_min_z: float = -INF
var arena_max_z: float = INF
var _spawn_yaw := 0.0
var foundry_impact_gate: Callable
var enabled := true
var active := false:
	set(value):
		if active == value and _is_crowd():
			return
		active = value
		if not active:
			_cancel_fire_tell()
			if _is_crowd():
				Awareness.release_pursuit(self,player)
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
var _gesture := -1
var _gesture_time := 0.0
var _nearby_pass_time := 0.0
var _nearby_pass_side := 1.0
var _recoil := 0.0
var _ash_veils: Array[Node3D] = []
var _visual_root: Node3D
var _shot_death_time := -1.0
var _shot_death_count := 0
var _shot_death_style := 0
var _shot_death_direction := 1.0
var _shot_death_duration := 0.9
var _cooled_shell: MeshInstance3D
var _cooled_shell_expiry: Tween
var _shot_death_live_pose := PackedVector3Array()
var _shot_death_live_embers: Array[Transform3D] = []
var _dummy_defeat_pivots: Array[Node3D] = []
var _dummy_defeat_live: Array[Transform3D] = []
var _dummy_defeat_carry := Vector3.ZERO
var _hit_flash: Tween
var _pressure_time := 0.0
var _pressure_push := Vector3.ZERO
var trace: MeshInstance3D
var trace_strength := 0.0
var cooldown := 1.2
var spawn_delay := 1.2
var attack_damage := 12.0
var attack_repeat_delay := 1.65
var small_skirmish_pressure := false
const SMALL_SKIRMISH_RADIUS := 55.0
const SMALL_SKIRMISH_FOLLOWUP := .34
const SMALL_SKIRMISH_STEP := .76
var _skirmish_step_remaining := 0.0
var _skirmish_step_side := 1.0
var _travel_heading_anchor := Vector3.INF
var _travel_heading := 0.0
var notice_radius := 90.0
var attack_range := 46.0
var pursuit_speed := 7.4
var _pursuing := false
var _last_seen_player := Vector3.INF
var _reaction_report := Vector3.INF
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
var _close_gunfire_attention := 0.0
var _body_scan := 0.0
var _body_search_center := Vector3.ZERO
var _body_search_step := 0
var _body_search_dwell := 0.0
var _finisher_retreat := 0.0
var _finisher_retreat_origin := Vector3.ZERO
var warning := 0.0
var _audio_windup: AudioStreamPlayer3D
var _shared_fire := false
var _first_shot := true
var _had_firing_sight := false
var _fire_lane := false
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
var _finisher_shell_pivots: Array[Node3D] = []
var _finisher_shell_entry: Array[Transform3D] = []
var _finisher_shell_render: Array[Transform3D] = []
var _finisher_shell_yaw := 0.0
var _head: Node3D
var _arms: Array[Node3D] = []
var _forearms: Array[Node3D] = []
var _practice_display: Node3D
var _practice_display_home: Transform3D
var _practice_arms: Array[Node3D] = []
var _practice_forearms: Array[Node3D] = []
var _practice_hands: Array[Node3D] = []
var _knees: Array[Node3D] = []
const MANNEQUIN_PLANT_TIME := .18
var _plant_previous_stride := 0.0
var _plant_remaining := 0.0
var _plant_left := Vector3.ZERO
var _plant_right := Vector3.ZERO
var _plant_knees := Vector2.ZERO
var _wisps: Array[Node3D] = []
var _wisp_rest: Array[Vector3] = []

func _ready() -> void:
	collision_layer = 2
	collision_mask = 3 | ROOF_GUARD_MASK
	add_to_group("arena_enemy")
	player_spotted.connect(Awareness.broadcast_sighting)
	_shared_fire = exterior_creature and not has_method(&"commander_engaged")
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
	# Every non-exterior mannequin shares the tall yellow safety shell.
	# Keep the existing drill-specific held prop and threat-size indicator.
	var training_fit: bool = get_meta(&"awareness_squad",&"") in [&"tutorial", &"foundry"]
	var shell_tint := Color("#f9d532")
	var orange := _mat(shell_tint, 0.0, 0.0)
	orange.roughness = 0.38
	var seams := _mat(Color("#a97d16"), 0.0, 0.0)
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
	# Keep the animated head pivot and all hit volumes at their original
	# positions. The molded upper crown is a visibly taller, cosmetic shell.
	var crown_margin := .069
	_loft(_head, "SculptedYellowFace", Vector3.ZERO, [
		Vector4(-0.033, 0.040, 0.042, -0.036), Vector4(-0.015, 0.058, 0.052, -0.028),
		Vector4(0.013, 0.068, 0.067, -0.013), Vector4(0.047, 0.078, 0.085, 0.0),
		Vector4(0.082, 0.092, 0.093, 0.012), Vector4(0.119, 0.093, 0.091, 0.014),
		Vector4(0.155+crown_margin*.51, 0.084, 0.086, 0.016), Vector4(0.187+crown_margin*.89, 0.051, 0.058, 0.015),
		Vector4(0.194+crown_margin, 0.015, 0.019, 0.015)], orange, 36, 2)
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
	_build_training_carbine(training_fit)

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

func _build_training_carbine(training_fit: bool=false) -> void:
	# A removable range prop, carried at the right glove's grip rather than
	# built into a limb. All details are stylized meshes, not functional parts.
	var graphite := _mat(Color("#242b31"), 0.0, 0.2)
	var blue := _mat(Color("#44718b"), 0.0, 0.1)
	var orange := _mat(Color("#fc7333"), 0.18, 0.0)
	var rubber := _mat(Color("#151817"), 0.0, 0.0)
	carried_carbine = _pivot(_forearms[1], "CarriedPracticeCarbine", Vector3(0.00, -0.271, -0.009))
	carried_carbine.rotation.x = -1.51
	var receiver := _pivot(carried_carbine, "CarbineReceiver", Vector3(0, 0.092, -0.034))
	if training_fit:
		var display := TutorialGridline.instantiate()
		display.scale = Vector3.ONE*.72
		# Keep the original display mount and logical shot origin separate
		# from the display-only two-hand pose.
		display.position = Vector3(-.028,-.015,.013)
		_make_practice_visual_joints()
		receiver.add_child(display)
		_practice_display = display
		_practice_display_home = display.transform
		_charge_light = _box(display, Vector3(0.134, 0.019, 0.048) / 0.72, Vector3(0.04, 0.079, 0.028), visor)
		cannon = _pivot(receiver, "Muzzle", Vector3(0, 0.018, -0.422))
		return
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
	_practice_hands.append(hand)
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
	_sculpt_remnant(true)
	_crowd_probe = PhysicsShapeQueryParameters3D.new()
	var reach := SphereShape3D.new()
	reach.radius = PERSONAL_SPACE
	_crowd_probe.shape = reach
	_crowd_probe.collision_mask = 2
	_crowd_probe.exclude = [get_rid()]

func _build_remnant() -> void:
	_sculpt_remnant(false)

func _sculpt_remnant(crowd: bool) -> void:
	var shape := remnant_archetype
	if shape < 0:
		shape = 2 if max_health >= 150.0 else (1 if max_health >= 120.0 else 0)
	shape = clampi(shape,0,RemnantSculpt.FORM_COUNT-1)
	_remnant_form = shape
	_type_tint = RemnantSculpt.ACCENTS[shape]
	body_mat = _mat(Color("#f2e3d8"),0.0,0.05)
	body_mat.roughness = .88
	body_mat.vertex_color_use_as_albedo = true
	body_mat.vertex_color_is_srgb = true
	visor = _mat(_type_tint.lightened(.19),1.20,0.0)
	visor.vertex_color_use_as_albedo = true
	visor.vertex_color_is_srgb = true
	var torso := _finisher_torso
	RemnantSculpt.part(torso,"ThoraxCarapace",shape,0,body_mat,crowd)
	if not crowd:
		RemnantSculpt.part(torso,"AshSeam",shape,0,visor)
	_head = _pivot(torso,"CrowdFracturedHood" if crowd else "FracturedHood",Vector3(0,.546,0))
	RemnantSculpt.part(_head,"BuriedMask",shape,0,body_mat,crowd)
	RemnantSculpt.part(_head,"VeiledEyes",shape,0,visor)
	for side: float in [-1.0,1.0]:
		var arm := _pivot(torso,"CrowdShoulder" if crowd else ("CinderReachL" if side<0 else "CinderReachR"),
			Vector3(side*.254,.371,0))
		_arms.append(arm)
		RemnantSculpt.part(arm,"ShoulderSaddle",shape,side,body_mat,crowd)
		var elbow := _pivot(arm,"CrowdForearm" if crowd else "ScatteredForearm",Vector3(side*.070,-.177,0))
		_forearms.append(elbow)
		RemnantSculpt.part(elbow,"FoldedReach",shape,side,body_mat,crowd)
		var mantle := _pivot(_visual_root,"CrowdMantle" if crowd else ("FloatingMantleL" if side<0 else "FloatingMantleR"),
			Vector3(side*.113,.662,.105))
		if side<0:
			leg_left = mantle
		else:
			leg_right = mantle
		RemnantSculpt.part(mantle,"SplitMantle",shape,side,body_mat,crowd)
		if not crowd:
			for ribbon in 3:
				var veil := _pivot(mantle,"CinderMantle",Vector3(side*(.026+ribbon*.039),-.070-ribbon*.032,.042+ribbon*.039))
				_ash_veils.append(veil)
				var folded := RemnantSculpt.part(veil,"ShedMantle",shape,side,body_mat,crowd)
				folded.scale = Vector3.ONE*(1.03-ribbon*.17)
	for i in (1 if crowd else 7):
		var angle := TAU*float(i)/7.0
		var rest := Vector3(sin(angle)*.215,-.124-.043*float(i%3),cos(angle)*.21)
		if crowd:
			rest = Vector3(-.21,-.117,.091)
		var mote := _pivot(torso,"CrowdEmber" if crowd else "EmberShard",rest)
		_wisps.append(mote)
		_wisp_rest.append(rest)
		_shard(mote,Vector3(.017+float(i%3)*.009,.042+float(i%2)*.025,.018),Vector3.ZERO,
			visor if i%3==0 else body_mat,Vector3(0,angle,-.25))
		(mote.get_child(0) as MeshInstance3D).cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	cannon = _pivot(_forearms[1],"AshFocus",Vector3(0,-.262,-.147))
	_charge_light = _sized_mesh(cannon,_unit_sphere(),Vector3(.077,.067,.082),Vector3.ZERO,visor)
	_charge_light.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	if not crowd:
		RemnantSculpt.part(cannon,"GlandShell",shape,0,body_mat)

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

func hear_gunshot(origin: Vector3, shooter: Node3D = null) -> void:
	if not enabled or _finisher_held or not active or knows_player_whereabouts() or absf(origin.y-global_position.y)>16.0:
		return
	# A close report from a real firearm primes visual recognition, not a
	# sighting. Explosion/quiet events do not carry the firearm sender.
	# Never boost distant or cross-floor listeners, even with a cached ray.
	if is_instance_valid(shooter) and (not is_instance_valid(player) or player==shooter) \
			and origin.distance_squared_to(global_position)<=CLOSE_GUNFIRE_REACH*CLOSE_GUNFIRE_REACH \
			and absf(origin.y-global_position.y)<=2.75:
		_close_gunfire_attention = CLOSE_GUNFIRE_WINDOW
	# One local noise sample. Scatter and direct-hit reactions retain priority.
	if not has_combat_reaction() or _reaction==Reaction.HEARD:
		if _screen_local_block(origin):
			return
		_begin_reaction(Reaction.GUNSHOT,_fortress_perimeter(origin) if _is_crowd() else origin,7.0,38.0)

func receive_body_report(location: Vector3, witnessed: bool = true) -> void:
	if not enabled or _finisher_held or knows_player_whereabouts() or not location.is_finite():
		return
	if _reaction==Reaction.BODY and has_combat_reaction():
		return
	if _screen_local_block(location):
		return
	var search_center := _fortress_perimeter(location) if _is_crowd() and not witnessed else location
	var travel := Vector2(search_center.x-global_position.x,search_center.z-global_position.z).length()
	_begin_reaction(Reaction.BODY,search_center,clampf(7.0+travel/6.4,7.0,BODY_SEARCH_MAX_SECONDS),122.0)
	_body_search_center = search_center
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
			_cue_visual(Choreo.Cue.RETREAT)
			if not is_instance_valid(player):
				player = actor
			_cancel_fire_tell()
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

# Only arena-assigned Foundry dummies have this aperture policy; normal
# enemies and quiet weapon hits never use it.
func authorize_foundry_impact_response(where: Vector3) -> void:
	if foundry_impact_gate.is_valid():
		foundry_impact_gate.call(self,where)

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
	var move_of_report := Vector2(_reaction_report.x-last_seen.x,_reaction_report.z-last_seen.z)
	if _shared_fire and _reaction==Reaction.SIGHTING and has_combat_reaction() and move_of_report.length_squared()<81.0:
		# Other witnesses can update a genuinely new last-seen location, but the
		# same chatter does not indefinitely restart the local search timer.
		return
	# Everyone gets the radio call. Remote guards only search their own block,
	# and nearby guards take different approach lanes rather than dogpiling the pin.
	_reaction_report = last_seen
	if _screen_local_block(last_seen):
		return
	if _shared_fire and _is_crowd():
		_begin_reaction(Reaction.SIGHTING,_fortress_perimeter(last_seen),SIGHTING_SECONDS,FORTRESS_LOCAL_RESPONSE)
		return
	# A direct physical sighting still starts a normal independent pursuit.
	_begin_reaction(Reaction.SIGHTING,last_seen,SIGHTING_SECONDS,102.0)

func _fortress_perimeter(point: Vector3) -> Vector3:
	var bearing := point-spawn_pos
	bearing.y = 0.0
	if bearing.length_squared()<1.0:
		return spawn_pos
	var toward := bearing.normalized()
	var seed := fposmod(spawn_pos.x*.61+spawn_pos.z*.53,1.0)
	var side := toward.cross(Vector3.UP)*(1.0 if seed>.5 else -1.0)
	# Non-pushers hold an offset firing arc; they never all run to the report pin.
	return spawn_pos+toward*clampf(bearing.length()-19.0,0.0,15.0)+side*(3.0+3.0*seed)

func _screen_local_block(point: Vector3) -> bool:
	if not _shared_fire or not _is_crowd():
		return false
	var gap := point-global_position
	var different_floor := absf(gap.y)>4.5
	gap.y = 0.0
	if not different_floor and gap.length_squared()<=FORTRESS_LOCAL_RESPONSE*FORTRESS_LOCAL_RESPONSE:
		return false
	if has_combat_reaction():
		return true
	# Do not stack patrols on the same stairwell or keep pulling a distant
	# squad closer with repeated alerts. Direct vision always supersedes this.
	_reaction_report = point
	var home_to_report := Vector3(point.x-spawn_pos.x,0,point.z-spawn_pos.z)
	var limit := 5.0 if different_floor else FORTRESS_SEARCH_DISTANCE
	var anchor := spawn_pos+home_to_report.limit_length(limit)
	_begin_reaction(Reaction.SIGHTING,anchor,5.0,limit)
	return true

func show_nearby_pass(point: Vector3) -> void:
	if not enabled or not active or _finisher_held or warning>0.0 or _nearby_pass_time>0.0 or has_method(&"commander_engaged"):
		return
	_nearby_pass_side = 1.0 if to_local(point).x<0.0 else -1.0
	_nearby_pass_time = .28

func _cue_visual(cue: int) -> void:
	if not enabled or _finisher_held:
		return
	_gesture = cue
	_gesture_time = 0.0

func _tick_gesture(delta: float) -> void:
	if _gesture < 0:
		return
	_gesture_time += delta
	if _gesture_time >= float(Choreo.LENGTH[_gesture]):
		_gesture = -1

func _begin_reaction(kind: Reaction, target: Vector3, seconds: float, reach: float) -> void:
	# Enum order matches the first six cue sheets; NONE is never a cue.
	if kind!=Reaction.NONE:
		_cue_visual(int(kind)-1)
	var displacement := target-global_position
	displacement.y = 0.0
	_reaction = kind
	_reaction_remaining = seconds
	_reaction_start = global_position
	_reaction_goal = global_position+displacement.limit_length(reach)
	_reaction_range = reach
	_steer_timer = 0.0

func _clear_reaction() -> void:
	_close_gunfire_attention = 0.0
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
	if _is_crowd():
		Awareness.release_pursuit(self,player)
	_pursuing = false
	_pursuit_memory = 0.0
	_last_seen_player = Vector3.INF
	_at_last_sighting = false
	_clear_reaction()
	_cancel_fire_tell()
	_had_firing_sight = false
	_first_shot = true
	_skirmish_step_remaining = 0.0
	_travel_heading_anchor = Vector3.INF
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
	if fixed_street_turnaround.is_finite():
		if to_goal.length_squared()>.36:
			_roam_wait = .38
			return to_goal.normalized()*.56
		_roam_wait -= delta
		if _roam_wait<=0.0:
			_roam_goal = fixed_street_turnaround if _roam_goal==spawn_pos else spawn_pos
			_roam_wait = .38
		return Vector3.ZERO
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
		# A center ray can see through a fork in solid vegetation even when
		# the Remnant's entire movement capsule cannot fit. Probe its sides
		# as well, without changing the separate sight or firing tests.
		if _shared_fire and not _guard_steer_shoulders_clear(world,body_ray,direction):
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

func _guard_steer_shoulders_clear(world: PhysicsDirectSpaceState3D, ray: PhysicsRayQueryParameters3D,direction: Vector3) -> bool:
	var start := ray.from
	var end := ray.to
	var side := direction.cross(Vector3.UP)*OUTDOOR_STEER_CLEARANCE
	for sign_value: float in [-1.0,1.0]:
		var offset := side*sign_value
		ray.from = start+offset
		ray.to = end+offset
		if not world.intersect_ray(ray).is_empty():
			return false
	return true

func reset_enemy() -> void:
	_clear_cooled_shell()
	ContactFX.clear_actor(self)
	if is_in_group(Awareness.BODY_GROUP):
		remove_from_group(Awareness.BODY_GROUP)
	remove_meta(&"body_reported")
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
	_nearby_pass_time = 0.0
	_pressure_push = Vector3.ZERO
	_shot_death_time = -1.0
	_plant_remaining = 0.0
	_plant_previous_stride = 0.0
	_dummy_defeat_carry = Vector3.ZERO
	_shot_death_live_pose.clear()
	_shot_death_live_embers.clear()
	_dummy_defeat_pivots.clear()
	_dummy_defeat_live.clear()
	_gesture = -1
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

func finish_melee(_legacy_quiet := false) -> void:
	take_damage(1000000.0)

## Training mannequins are rigid props; retain ordinary impact cues, not liquid.
func allows_wet_hit_residue() -> bool:
	return exterior_creature

func take_damage(amount: float) -> void:
	if not enabled:
		return
	health = maxf(0.0, health - maxf(amount, 0.0))
	if exterior_creature and amount>0.0:
		ContactFX.hit(self,aim_point(),health<=0.0,1.12 if has_method(&"commander_engaged") else .90)
	if health > 0:
		_cue_visual(Choreo.Cue.HIT)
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
		if not has_method(&"commander_engaged"):
			var cue := &"remnant_power_down" if exterior_creature else &"dummy_power_down"
			FIELD_AUDIO.spatial(self,cue,global_position+Vector3.UP*.58,-17.0,24.0)
	trace.hide()
	_set_collision_enabled(false)
	defeated.emit()


func _begin_shot_death() -> void:
	# Defeat/collision is immediate; this rig-only tail never blocks the path or target lock.
	_shot_death_time = 0.0
	_shot_death_live_pose.clear()
	_shot_death_live_embers.clear()
	_dummy_defeat_pivots.clear()
	_dummy_defeat_live.clear()
	_dummy_defeat_carry = Vector3.ZERO
	if not exterior_creature:
		_capture_dummy_defeat()
		# Carry the existing run or strafe into the visible fall. A target
		# at rest keeps its authored pose; the collision body never moves.
		var motion := Vector3(velocity.x,0.0,velocity.z)
		if motion.length_squared()>.16:
			var carry := (motion*.082).limit_length(.48)
			if is_inside_tree():
				# Reserve shoulder room against the actual fixtures. This is
				# a single cosmetic query, not an extra moving collision.
				var from := global_position+Vector3.UP*.76
				var direction := carry.normalized()
				var query := PhysicsRayQueryParameters3D.create(from,from+carry+direction*.34,
					SIGHT_MASK|ROOF_GUARD_MASK,[get_rid()])
				var hit := get_world_3d().direct_space_state.intersect_ray(query)
				if not hit.is_empty():
					var room := maxf(0.0,from.distance_to(hit.position)-.34)
					carry = carry.limit_length(room)
			_dummy_defeat_carry = global_basis.inverse()*carry
			_dummy_defeat_carry.y = 0.0
	if exterior_creature and not has_method(&"commander_engaged"):
		_shot_death_live_pose.append(_head.rotation)
		for arm: Node3D in _arms:
			_shot_death_live_pose.append(arm.rotation)
		_shot_death_live_pose.append(leg_left.rotation)
		_shot_death_live_pose.append(leg_right.rotation)
		for ribbon: Node3D in _ash_veils:
			_shot_death_live_pose.append(ribbon.rotation)
		for ember: Node3D in _wisps:
			_shot_death_live_embers.append(ember.transform)
	if _is_crowd():
		set_physics_process(true)
	var legacy_count := 3 if exterior_creature else 4
	var new_durations: Array = Choreo.REMNANT_LENGTH if exterior_creature else Choreo.DUMMY_LENGTH
	var variation := legacy_count+new_durations.size()
	var spawn_salt := absi(roundi(spawn_pos.x * 13.0 + spawn_pos.z * 11.0))
	_shot_death_style = (spawn_salt + _shot_death_count) % variation
	_shot_death_direction = 1.0 if (spawn_salt + _shot_death_count) % 2 == 0 else -1.0
	_shot_death_count += 1
	_shot_death_duration = (0.66 + float(_shot_death_style) * 0.12) if exterior_creature else (0.78 + float(_shot_death_style) * 0.13)
	if _shot_death_style >= legacy_count:
		_shot_death_duration = float(new_durations[_shot_death_style-legacy_count])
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
	_cancel_fire_tell()
	visor.emission_energy_multiplier = 1.2

func _warning_off_for_death() -> void:
	_pressure_time = 0.0
	_pressure_push = Vector3.ZERO
	_cancel_fire_tell()
	_recoil = 0.0
	velocity = Vector3.ZERO
	visor.emission_energy_multiplier = 1.8 if exterior_creature else 0.20

func _capture_dummy_defeat() -> void:
	# Snapshot the rendered rig, including its separate practice-arm IK pose.
	_dummy_defeat_pivots.assign([_visual_root,_finisher_torso,_head,leg_left,leg_right])
	_dummy_defeat_pivots.append_array(_arms)
	_dummy_defeat_pivots.append_array(_forearms)
	_dummy_defeat_pivots.append_array(_knees)
	if is_instance_valid(_practice_display):
		_dummy_defeat_pivots.append_array(_practice_arms)
		_dummy_defeat_pivots.append_array(_practice_forearms)
		_dummy_defeat_pivots.append(_practice_display)
	for pivot: Node3D in _dummy_defeat_pivots:
		_dummy_defeat_live.append(pivot.transform)

func _advance_shot_death(delta: float) -> void:
	if _shot_death_time < 0.0:
		return
	_shot_death_time += delta
	var t := clampf(_shot_death_time / _shot_death_duration, 0.0, 1.0)
	var turn := _shot_death_direction
	var hit := sin(clampf(t / 0.29, 0.0, 1.0) * PI)
	var settle := smoothstep(0.20, 0.85, t)
	if not _dummy_defeat_live.is_empty():
		# Fresh target pose each frame: no accumulation from the prior blend.
		_finisher_torso.position = Vector3(0.0,0.76,0.0)
		_finisher_torso.rotation = Vector3.ZERO
		leg_left.rotation = Vector3.ZERO
		leg_right.rotation = Vector3.ZERO
		for pivot: Node3D in _knees:
			pivot.rotation = Vector3.ZERO
		for pivot: Node3D in _forearms:
			pivot.rotation = Vector3.ZERO
	if exterior_creature and _shot_death_style >= 3:
		Choreo.remnant_defeat(self,_shot_death_style-3,t,turn)
	elif not exterior_creature and _shot_death_style >= 4:
		Choreo.dummy_defeat(self,_shot_death_style-4,t,turn)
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
	if not _dummy_defeat_live.is_empty():
		# Choreography sets a fresh absolute visual pose before this offset.
		# Let the inherited direction ease to a rest, not swing back.
		var drag := clampf(t/.43,0.0,1.0)
		var carry_factor := 1.0-(1.0-drag)*(1.0-drag)*(1.0-drag)
		_visual_root.position += _dummy_defeat_carry*carry_factor
		var balance := smoothstep(0.0,.18,t)*(1.0-smoothstep(.23,.54,t))
		_visual_root.rotation += Vector3(_dummy_defeat_carry.z*.29,0.0,-_dummy_defeat_carry.x*.35)*balance
		_reset_practice_display()
		var handoff := smoothstep(0.0,0.16,_shot_death_time)
		if handoff < 1.0:
			for i in _dummy_defeat_pivots.size():
				var pivot := _dummy_defeat_pivots[i]
				var start := _dummy_defeat_live[i]
				pivot.transform = start if handoff <= 0.0 else start.interpolate_with(pivot.transform,handoff)
	if not _shot_death_live_pose.is_empty():
		_present_remnant_aftermath(t)
	if t >= 1.0:
		_shot_death_time = -1.0
		_dummy_defeat_carry = Vector3.ZERO
		_shot_death_live_pose.clear()
		_shot_death_live_embers.clear()
		_dummy_defeat_pivots.clear()
		_dummy_defeat_live.clear()
		hide()
		if exterior_creature and not has_method(&"commander_engaged"):
			_leave_cooled_shell()
		if _is_crowd():
			set_physics_process(false)

func _leave_cooled_shell() -> void:
	# A decorative unpowered carapace outlives the existing dissolve, not
	# the encounter. It has no collider, sensing group, or persistent ID.
	var holder := get_parent() as Node3D
	if holder==null or not is_inside_tree():
		return
	var support := PhysicsRayQueryParameters3D.create(global_position+Vector3.UP*.38,
		global_position-Vector3.UP*1.45,SIGHT_MASK,[get_rid()])
	var floor_hit := get_world_3d().direct_space_state.intersect_ray(support)
	if floor_hit.is_empty() or (floor_hit.normal as Vector3).y<.68:
		return
	_clear_cooled_shell()
	var visible_shells := get_tree().get_nodes_in_group(COOLED_SHELL_GROUP)
	if visible_shells.size()>=COOLED_SHELL_CAP:
		var oldest := visible_shells[0] as MeshInstance3D
		for node in visible_shells:
			if int(node.get_meta(&"deployed_at"))<int(oldest.get_meta(&"deployed_at")):
				oldest = node as MeshInstance3D
		oldest.remove_from_group(COOLED_SHELL_GROUP)
		oldest.hide()
		oldest.queue_free()
	if _cooled_shell_paint==null:
		_cooled_shell_paint = _mat(Color("#99948d"),0.0,.04)
		_cooled_shell_paint.roughness = .89
		_cooled_shell_paint.vertex_color_use_as_albedo = true
		_cooled_shell_paint.vertex_color_is_srgb = true
	var form := posmod(remnant_archetype,RemnantSculpt.FORM_COUNT)
	_cooled_shell = RemnantSculpt.part(holder,"ThoraxCarapace",form,0.0,_cooled_shell_paint,true)
	_cooled_shell.name = "CooledRemnantShell"
	_cooled_shell.add_to_group(COOLED_SHELL_GROUP)
	_cooled_shell.set_meta(&"deployed_at",Time.get_ticks_usec())
	var up: Vector3 = floor_hit.normal
	var lean := Basis(Vector3.RIGHT,1.29)
	var posture := Basis(Vector3.UP,global_rotation.y)*lean
	if not _cooled_shell_seats.has(form):
		var lowest := INF
		for point: Vector3 in _cooled_shell.mesh.get_faces():
			lowest = minf(lowest,(lean*point).y)
		_cooled_shell_seats[form] = lowest
	var shell_basis := Basis(Quaternion(Vector3.UP,up))*posture
	var contact: Vector3 = floor_hit.position+up*.008
	var seat := -float(_cooled_shell_seats[form])
	_set_cooled_shell_scale(1.0,shell_basis,contact,up,seat)
	# Bound to this actor, so menus/Time Stop and stream cleanup keep
	# their normal lifetime semantics; no per-shell processing node.
	_cooled_shell_expiry = create_tween().set_pause_mode(Tween.TWEEN_PAUSE_BOUND)
	_cooled_shell_expiry.tween_interval(COOLED_SHELL_SECONDS-COOLED_SHELL_RETRACT)
	_cooled_shell_expiry.tween_method(_set_cooled_shell_scale.bind(shell_basis,contact,up,seat),1.0,.04,
		COOLED_SHELL_RETRACT).set_trans(Tween.TRANS_SINE).set_ease(Tween.EASE_IN_OUT)
	_cooled_shell_expiry.tween_callback(_clear_cooled_shell)

func _set_cooled_shell_scale(factor: float, shell_basis: Basis, contact: Vector3, up: Vector3, seat: float) -> void:
	if is_instance_valid(_cooled_shell):
		_cooled_shell.global_transform = Transform3D(shell_basis.scaled(Vector3.ONE*factor),contact+up*(seat*factor))

func _clear_cooled_shell() -> void:
	if _cooled_shell_expiry and _cooled_shell_expiry.is_valid():
		_cooled_shell_expiry.kill()
	_cooled_shell_expiry = null
	if is_instance_valid(_cooled_shell):
		if _cooled_shell.is_in_group(COOLED_SHELL_GROUP):
			_cooled_shell.remove_from_group(COOLED_SHELL_GROUP)
		_cooled_shell.hide()
		_cooled_shell.queue_free()
	_cooled_shell = null

func _exit_tree() -> void:
	_clear_cooled_shell()

func _present_remnant_aftermath(t: float) -> void:
	# Later styles have authored arm/head tracks; hand off from the exact
	# living pose rather than jumping from a raised arm to the first key.
	if _shot_death_style >= 3 and _shot_death_time < .12:
		var blend := smoothstep(0.0,.12,_shot_death_time)
		_head.rotation = _death_rotation_blend(_shot_death_live_pose[0],_head.rotation,blend)
		for i in _arms.size():
			_arms[i].rotation = _death_rotation_blend(_shot_death_live_pose[1+i],_arms[i].rotation,blend)
	Choreo.remnant_mantle_defeat(self,t,_shot_death_style,_shot_death_direction,_shot_death_live_pose)
	# Pick up the living ember orbit before the authored shedding arc. The
	# inner motes catch up first; the outer ones drag behind the shell's turn.
	if _shot_death_time < .198:
		for i in _shot_death_live_embers.size():
			var ember := _wisps[i]
			var start := _shot_death_live_embers[i]
			var weight := smoothstep(0.0,.12+float(i)*.013,_shot_death_time)
			if weight < 1.0:
				ember.transform = start if weight <= 0.0 else start.interpolate_with(ember.transform,weight)
	# The ash follows each existing style's trajectory but no longer
	# collapses twice (its own shrinking scale plus the vanishing shell).
	# Keep the final blackout on the previously authored hide frame.
	var linger := smoothstep(.12,.48,t)*(1.0-smoothstep(.75,.995,t))*.69
	if linger <= 0.0:
		return
	for mote: Node3D in _wisps:
		var world_scale := mote.global_basis.get_scale().abs()
		var local_scale := mote.scale
		var floor_scale := (Vector3.ONE*linger)/world_scale.max(Vector3.ONE*.015)
		mote.scale = local_scale*floor_scale.max(Vector3.ONE).min(Vector3.ONE*5.0)

static func _death_rotation_blend(from: Vector3,to: Vector3,blend: float) -> Vector3:
	return Vector3(lerp_angle(from.x,to.x,blend),lerp_angle(from.y,to.y,blend),lerp_angle(from.z,to.z,blend))

func begin_finisher(actor_at: Vector3) -> void:
	_finisher_shell_entry.clear()
	_finisher_shell_render.clear()
	if not exterior_creature and not has_method(&"commander_engaged"):
		_finisher_shell_pivots.assign([_visual_root, _finisher_torso, _head, leg_left, leg_right])
		_finisher_shell_pivots.append_array(_arms)
		_finisher_shell_pivots.append_array(_forearms)
		_finisher_shell_pivots.append_array(_knees)
		if is_instance_valid(_practice_display):
			_finisher_shell_pivots.append_array(_practice_arms)
			_finisher_shell_pivots.append_array(_practice_forearms)
			_finisher_shell_pivots.append(_practice_display)
		_finisher_shell_yaw = global_rotation.y
		for pivot: Node3D in _finisher_shell_pivots:
			_finisher_shell_entry.append(pivot.transform)
	_gesture = -1
	_finisher_held = true
	_pressure_time = 0.0
	_pressure_push = Vector3.ZERO
	velocity = Vector3.ZERO
	_cancel_fire_tell()
	_recoil = 0.0
	trace_strength = 0.0
	trace.hide()
	visor.emission_energy_multiplier = 1.2
	var face := actor_at - global_position
	_finisher_yaw = atan2(-face.x, -face.z)

func pose_finisher(brace: float, shock: float, drop: float, presentation_phase: float = -1.0) -> void:
	if not _finisher_held:
		return
	var cinematic_shell := presentation_phase >= 0.0 and not _finisher_shell_entry.is_empty()
	if cinematic_shell and not _finisher_shell_render.is_empty():
		for i in _finisher_shell_pivots.size():
			_finisher_shell_pivots[i].transform = _finisher_shell_render[i]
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
	_reset_practice_display()
	for knee: Node3D in _knees:
		knee.rotation.x = 0.24 * brace + 0.76 * shutdown
	if not enabled:
		visor.emission_energy_multiplier = maxf(0.0, 0.7 + 0.8 * shock - shutdown)
	else:
		_update_collision_pose()


	if cinematic_shell:
		_apply_finisher_shell_presentation(presentation_phase, brace, shock, shutdown)

# Keep the logical pivots above in the legacy reaction for hitboxes and AI.
# Only the rendered assembly blends from the captured stride into the shared
# contact beat, and it keeps its bearings instead of staging a full body turn.
func _apply_finisher_shell_presentation(t: float, brace: float, shock: float, shutdown: float) -> void:
	_finisher_shell_render.clear()
	for pivot: Node3D in _finisher_shell_pivots:
		_finisher_shell_render.append(pivot.transform)
	var arrive := smoothstep(0.0, 0.24, t)
	var coast := sin(PI * smoothstep(0.0, 0.46, t)) * (1.0 - smoothstep(0.45, 0.56, t))
	var engaged := smoothstep(0.04, 0.29, t)
	var strike_tail := smoothstep(0.567, 0.62, t) * (1.0 - smoothstep(0.63, 0.91, t))
	var plant := 1.0 - smoothstep(0.43, 0.84, t)
	var facing := clampf(angle_difference(_finisher_shell_yaw, _finisher_yaw), -0.47, 0.47)
	for i in _finisher_shell_pivots.size():
		_finisher_shell_pivots[i].transform = _finisher_shell_entry[i].interpolate_with(_finisher_shell_render[i], arrive)
	# Counter the gameplay-facing yaw on the renderer; let the torso turn
	# only as far as its assembled joints allow, without moving the feet.
	_visual_root.rotation.y += angle_difference(global_rotation.y, _finisher_shell_yaw)
	_finisher_torso.rotation.y += facing * engaged * plant
	_finisher_torso.position.y += 0.012 * coast
	_finisher_torso.rotation.x += 0.06 * coast - 0.12 * strike_tail
	_finisher_torso.rotation.z *= 0.72
	_head.rotation.y -= facing * engaged * plant * 0.3
	for i in _arms.size():
		var side := -1.0 if i == 0 else 1.0
		var trail := i * 0.025
		var lag := smoothstep(0.58 + trail, 0.69 + trail, t) * (1.0 - smoothstep(0.71 + trail, 0.94 + trail, t))
		_arms[i].rotation.x += 0.16 * coast - 0.24 * lag
		_arms[i].rotation.z += side * (0.07 * coast + lag * 0.11)
		_forearms[i].rotation.x += 0.11 * absf(brace) * plant + 0.18 * lag
	for i in _knees.size():
		_knees[i].rotation.x = maxf(0.0, _knees[i].rotation.x) + (0.045 if i == 0 else 0.09) * coast
	# A short visor status drop after contact is easier to read than a big
	# opaque flash. No new particles, loads, or emitter nodes are needed.
	if not enabled:
		visor.emission_energy_multiplier = maxf(0.0, 0.85 + minf(0.32, absf(shock)) - shutdown * 1.11)

func end_finisher() -> void:
	if not _finisher_held:
		return
	_finisher_held = false
	if not _finisher_shell_entry.is_empty():
		_visual_root.transform = _finisher_shell_entry[0]
		_finisher_shell_entry.clear()
		_finisher_shell_render.clear()
	if not enabled:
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

# Special encounters can keep a movement target without granting line of sight.
func _holds_pursuit_target() -> bool:
	return false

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
		_cancel_fire_tell()
		_had_firing_sight = false
		return

	var holds_target := _holds_pursuit_target()
	if holds_target and not _pursuing:
		_pursuing = true
		_suspicion = 0.0
		_clear_reaction()
		_steer_timer = 0.0
		_remember_sighting(player.global_position)
	_look_for_bodies(delta)
	_close_gunfire_attention = maxf(0.0,_close_gunfire_attention-delta)
	var crowd := _is_crowd()
	var offset := player.global_position - global_position
	var distance_3d := offset.length()
	offset.y = 0.0
	var distance := offset.length()
	var destination := _player_center()
	var eye := _sight_origin()
	var rushing: bool = player.get(&"is_sprinting")==true or player.get(&"is_sliding")==true
	var forward := -global_basis.z
	var alignment := Vector2(forward.x,forward.z).normalized().dot(Vector2(offset.x,offset.z).normalized())
	var body_alerted := _reaction==Reaction.BODY and has_combat_reaction()
	var cone := BODY_ALERT_CONE if body_alerted else CONE_EDGE
	var home_gap := Vector2(player.global_position.x-spawn_pos.x,player.global_position.z-spawn_pos.z)
	# Keep an already established contact a little farther than the initial
	# acquisition boundary. Sight, height, cover and fire limits do not change.
	var contact_range := FORTRESS_KEEP_CONTACT_RANGE if _pursuing else FORTRESS_CONTACT_RANGE
	var home_leash := FORTRESS_KEEP_HOME_LEASH if _pursuing else FORTRESS_HOME_LEASH
	var can_push := not crowd or (distance<=contact_range and home_gap.length_squared()<=home_leash*home_leash
		and absf(player.global_position.y-global_position.y)<6.0)
	if crowd and _pursuing:
		if not can_push:
			# Losing the allowed pursuit envelope is not instant amnesia.
			# Release the shared pursuit slot and let the existing local
			# block response search only the last valid sighting; never
			# follow the live player beyond the fortress envelope.
			var previous := _last_seen_player
			var remaining := _pursuit_memory
			clear_pursuit()
			if previous.is_finite() and remaining>0.0:
				receive_sighting(previous)
				_reaction_remaining = minf(_reaction_remaining,remaining)
		elif not Awareness.reserve_pursuit(self,player):
			clear_pursuit()
	var effective_range := minf(attack_range,FORTRESS_FIRE_RANGE) if crowd else attack_range
	var visual_reach := (minf(notice_radius,FORTRESS_VISUAL_RANGE) if crowd else notice_radius)*(1.30 if body_alerted else 1.0)
	if _pursuing and exterior_creature and not crowd and not has_method(&"commander_engaged"):
		# An ordinary confirmed frontier target is followed another 18 m
		# only under real sight/height/cone checks. No enhanced first
		# acquisition, firing distance, arena or commander behavior.
		visual_reach += OUTDOOR_KEEP_CONTACT_BONUS
	var near_limit := 2.4
	var inside_cone := alignment>=cone or distance_3d<=near_limit
	var can_notice := distance_3d<=visual_reach and inside_cone and _can_look_up_to(eye,destination)
	var fresh_sight := false
	_sight_scan -= delta
	# Keep attacks and meaningful close peeks current; stagger idle distant rays.
	if not can_notice:
		_sight_cache = false
		_sight_scan = 0.0
	elif _sight_scan<=0.0 or (_pursuing and distance_3d<=effective_range+3.0) or distance_3d<=18.0:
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
			rate *= 1.48 if rushing else 1.0
			rate *= (1.55 if body_alerted else 1.0)
			rate *= lerpf(0.62,1.0,smoothstep(cone,0.9,alignment)) if distance_3d>near_limit else 1.0
			# At this range the engine checks current physical line of sight
			# every tick. Hidden targets stay noise-only; the normal confirmed
			# vision branch below still owns capacity, range and cover checks.
			if fresh_sight and _close_gunfire_attention>0.0 and distance_3d<=CLOSE_GUNFIRE_REACH:
				rate *= 5.0
			_suspicion = minf(1.0,_suspicion+rate*delta)
			if _suspicion>=1.0:
				# Never report a sighting based only on the distant scan cache.
				if _ray_reaches_player(eye,_player_center()) or _ray_reaches_player(eye,destination):
					if can_push and (not crowd or Awareness.reserve_pursuit(self,player)):
						_pursuing = true
						if _shared_fire:
							cooldown = maxf(cooldown,INITIAL_CONTACT_DELAY)
						fresh_sight = true
						_suspicion = 0.0
						_clear_reaction()
						_steer_timer = 0.0
						_cue_visual(Choreo.Cue.SPOTTED)
						player_spotted.emit(self,player.global_position)
					else:
						_suspicion = .77
						if not has_combat_reaction() and can_push:
							receive_sighting(player.global_position)
				else:
					_sight_cache = false
					_suspicion = 0.90
		else:
			_suspicion = move_toward(_suspicion,0.0,(REMNANT_SUSPICION_FADE if _shared_fire else SUSPICION_FADE)*delta)
	if _pursuing:
		if holds_target or fresh_sight:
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
	_skirmish_step_remaining = maxf(0.0,_skirmish_step_remaining-delta)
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
		if sees_player and _skirmish_step_remaining>0.0 and warning<=0.0 and distance>15.0 and distance<39.0 \
			and not Awareness.fire_wave_recovering(player):
			# While the weapon is visibly recovering, leave the old lane as a
			# grounded step instead of marching straight into the crosshair.
			# This is a movement choice, not another attack or an evasion roll.
			goal = direction*.54+direction.cross(Vector3.UP)*_skirmish_step_side*.72
		elif sees_player and distance<=(20.0 if crowd else 15.0):
			side_timer -= delta
			if side_timer<=0.0:
				side_timer = 1.65
				strafe_sign *= -1.0
			var sideways := direction.cross(Vector3.UP)*strafe_sign
			if distance>(15.0 if crowd else 8.0):
				goal = direction+sideways*0.38
			elif distance<(10.0 if crowd else 4.3):
				goal = -direction+sideways*0.47
			else:
				goal = sideways*0.72
		elif holds_target and not sees_player and distance<1.25:
			# The duel target is directly above/below us; hold rather than start a search.
			goal = Vector3.ZERO
		elif not holds_target and not sees_player and global_position.distance_squared_to(Vector3(_last_seen_player.x,global_position.y,_last_seen_player.z))<1.55:
			# Stop where contact was lost and scan locally, not toward the live player.
			if not _at_last_sighting:
				_at_last_sighting = true
				_cue_visual(Choreo.Cue.LOST)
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
	# If a solid root stalls translation, candidate paths are not a reason
	# to spin the body's yaw. Threat aiming and last-known search stay intact.
	var travel_facing := _shared_fire and not retreating and not sees_player and not watching and not _at_last_sighting
	if not travel_facing:
		_travel_heading_anchor = Vector3.INF
	elif not _travel_heading_anchor.is_finite():
		_travel_heading_anchor = global_position
		_travel_heading = global_rotation.y
	if not travel_facing and facing.length_squared()>0.075 and not (_at_last_sighting and not sees_player) and (retreating or is_pursuing() or exterior_creature or reacting or watching):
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
	var was_grounded := is_on_floor()
	velocity.y = 0.0 if was_grounded else velocity.y - 18.0 * delta
	move_and_slide()
	if sees_player and is_on_wall() and side_timer > 0.35:
		side_timer = 0.28
		strafe_sign *= -1.0

	var true_motion := get_real_velocity()
	if travel_facing and is_on_floor():
		# A capsule can jitter a few centimeters against intersecting roots.
		# Commit a new heading only after meaningful net ground displacement.
		var travelled := global_position-_travel_heading_anchor
		if Vector2(travelled.x,travelled.z).length_squared()>=.20*.20:
			_travel_heading = atan2(-travelled.x,-travelled.z)
			_travel_heading_anchor = global_position
		global_rotation.y = lerp_angle(global_rotation.y,_travel_heading,1.0-exp(-13.0*delta))
	var stride := Vector2(velocity.x, velocity.z).length() / 4.5
	var gait := Vector2(0.0,-1.0)
	# Report real travel direction after collision; caught Remnants do not
	# keep cycling a stride based on an unfulfilled steering intention.
	var local := global_basis.inverse()*true_motion
	var planar := Vector2(local.x,local.z)
	if not exterior_creature or _shared_fire:
		stride = planar.length()/4.5
	if planar.length_squared()>.01:
		gait = planar.normalized()
	_recoil = move_toward(_recoil, 0.0, delta * 4.0)
	phase += delta * 12.0
	_tick_gesture(delta)
	if not exterior_creature:
		_capture_mannequin_plant(stride,was_grounded)
	_pose_motion(stride,false,gait)

	cooldown = maxf(0, cooldown - delta)
	var can_fire := (
		not retreating and not under_pressure and sees_player and distance_3d<effective_range
		and (not _shared_fire or not Awareness.fire_wave_recovering(player)) and _visible_target(destination)
	)
	if not can_fire:
		if warning > 0.0 and _gesture < 0:
			_cue_visual(Choreo.Cue.ABORT)
		if _shared_fire and _had_firing_sight:
			cooldown = maxf(cooldown,REACQUIRE_DELAY)
		_had_firing_sight = false
		_cancel_fire_tell()
		visor.emission_energy_multiplier = 1.2
	elif warning > 0.0:
		_had_firing_sight = true
		warning -= delta
		visor.emission_energy_multiplier = 3.2 + sin(phase * 4.0) * 0.9
		if warning <= 0:
			if not _shared_fire or Awareness.consume_fire_lane(self,player):
				_fire_lane = false
				_first_shot = false
				_shoot(destination)
				cooldown = _shot_recovery()
			else:
				# Hold a readable tell while another charge gets its shot;
				# next frame rechecks range and physical muzzle visibility.
				warning = 0.001
				if not Awareness.reserve_fire_lane(self,player):
					_cancel_fire_tell()
		elif _shared_fire and not _fire_lane:
			# Interrupted externally, or a fixture set a warning manually.
			_cancel_fire_tell()
	elif cooldown <= 0.0:
		_had_firing_sight = true
		if not _shared_fire or Awareness.reserve_fire_lane(self,player):
			_fire_lane = _shared_fire
			warning = (FIRST_FIRE_TELL if _first_shot else LATER_FIRE_TELL) if _shared_fire else 0.44
			_audio_windup = FIELD_AUDIO.spatial(self,&"tell",cannon.global_position,-14.0,attack_range+3.0)
		else:
			visor.emission_energy_multiplier = 1.2
	else:
		_had_firing_sight = true
		visor.emission_energy_multiplier = 1.2
	# Preserve the original shot obstruction and muzzle check; the visual
	# cue overlays joints only after attack resolution and never mid-windup.
	if _gesture>=0 and warning<=0.0:
		Choreo.gesture(self,_gesture,_gesture_time/float(Choreo.LENGTH[_gesture]))
	_update_collision_pose()
	_pose_practice_cue_blend(stride)
	if not exterior_creature:
		_apply_mannequin_plant(delta)
	# This last visual-only layer never affects the aim/collision transforms
	# already updated above and never interrupts an actual hit or windup.
	if _nearby_pass_time>0.0:
		_nearby_pass_time = maxf(0.0,_nearby_pass_time-delta)
		if warning<=0.0 and _gesture!=Choreo.Cue.HIT:
			var elapsed := .28-_nearby_pass_time
			var flinch := smoothstep(0.0,.05,elapsed)*(1.0-smoothstep(.07,.28,elapsed))
			_head.rotation.z += _nearby_pass_side*.17*flinch

func _capture_mannequin_plant(stride: float,was_grounded: bool) -> void:
	# The body has already completed its collision step. A sudden loss of
	# resolved speed should plant the visibly raised boot, not snap it to
	# the neutral pose on the first frame against the wall.
	if _plant_remaining <= 0.0 and _plant_previous_stride > .36 and stride <= _plant_previous_stride*.78 \
		and (was_grounded or is_on_floor()) and is_on_wall():
		_plant_left = leg_left.rotation
		_plant_right = leg_right.rotation
		_plant_knees = Vector2(_knees[0].rotation.x,_knees[1].rotation.x)
		_plant_remaining = MANNEQUIN_PLANT_TIME
	_plant_previous_stride = stride

func _apply_mannequin_plant(delta: float) -> void:
	if _plant_remaining <= 0.0:
		return
	_plant_remaining = maxf(0.0,_plant_remaining-delta)
	var settle := smoothstep(0.0,MANNEQUIN_PLANT_TIME,_plant_remaining)
	# Legs are render-only. Continue blending toward the live lower pose
	# if the mannequin regains actual movement before the plant ends.
	leg_left.rotation = leg_left.rotation.lerp(_plant_left,settle)
	leg_right.rotation = leg_right.rotation.lerp(_plant_right,settle)
	_knees[0].rotation.x = lerpf(_knees[0].rotation.x,_plant_knees.x,settle)
	_knees[1].rotation.x = lerpf(_knees[1].rotation.x,_plant_knees.y,settle)

## Inspection-only idle. It never enables combat AI, collision, pursuit,
## or gameplay audio; the existing articulated pose is advanced manually.
func preview_idle(delta: float, variant: int = 0) -> void:
	phase = fposmod(phase+clampf(delta,0.0,.05)*(2.0+.17*float(variant%7)),TAU*128.0)
	_pose_motion(0.0,false)
	if not exterior_creature:
		_finisher_torso.position.y += .012*sin(phase*.83)
		_head.rotation.y = .11*sin(phase*.47)
		_head.rotation.x = .027*cos(phase*.63)
		_pose_practice_support(0.0)
	elif has_method(&"commander_engaged"):
		_finisher_torso.rotation.y = .055*sin(phase*(.41+.025*float(variant)))

func _pose_motion(stride: float, apply_hitboxes: bool=true, gait: Vector2=Vector2(0.0,-1.0)) -> void:
	var beat: float = sin(phase)
	var charge: float = 1.0 - smoothstep(0.0, 0.44, warning) if warning > 0.0 else 0.0
	if exterior_creature:
		_charge_light.scale = Vector3(.077,.067,.082) * (0.67 + 0.56 * charge)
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
			_wisps[i].rotation = Vector3(0.0,phase * 0.14 + i,0.0)
	else:
		_finisher_torso.position.y = 0.76 + absf(beat) * stride * 0.025
		var side := gait.x*stride
		var roll := beat*side*0.33
		var pitch := -gait.y*beat*stride*0.42
		_finisher_torso.rotation = Vector3(-0.07 * stride, beat * stride * 0.076, -side*0.11)
		_head.rotation = Vector3(0, -beat * stride * 0.052, side*0.07)
		# Weight transfer follows travel; alternate which foot reaches sideways.
		leg_left.rotation = Vector3(pitch,0.0,side*0.12+roll)
		leg_right.rotation = Vector3(-pitch,0.0,side*0.12-roll)
		for i: int in range(_knees.size()):
			_knees[i].rotation.x = maxf(0.0, beat * (-1.0 if i == 0 else 1.0)) * stride * 0.46
	# Distinct floating idle profiles blend away as the creature moves or
	# telegraphs an attack. Commander phases retain their original poses.
	if exterior_creature and _remnant_form>=3 and not has_method(&"commander_engaged"):
		var calm := (1.0-clampf(absf(stride),0.,1.0))*(1.0-charge)
		match _remnant_form:
			3:
				_finisher_torso.position.y += .038*sin(phase*.61)*calm
				_head.rotation.y += .11*sin(phase*.30)*calm
				leg_left.rotation.z -= .08*sin(phase*.54)*calm
				leg_right.rotation.z += .08*sin(phase*.54)*calm
			4:
				_finisher_torso.position.y += .035*cos(phase*.19)*calm
				_finisher_torso.rotation.x += .055*sin(phase*.24)*calm
				_head.rotation.x += .065*cos(phase*.18)*calm
			5:
				_finisher_torso.rotation.y += .10*sin(phase*.29)*calm
				_head.rotation.z += .07*cos(phase*.33)*calm
				leg_left.rotation.y += .09*sin(phase*.53)*calm
				leg_right.rotation.y -= .09*cos(phase*.53)*calm
	_finisher_torso.rotation.x -= minf(_pressure_time, 0.3) * 0.86
	for i: int in range(_arms.size()):
		var side: float = -1.0 if i == 0 else 1.0
		var raised: float = 0.63 if exterior_creature else 1.02
		_arms[i].rotation = Vector3(beat * side * stride * 0.19 + (raised + charge * 0.25 if i == 1 else 0.12), 0.0, side * (0.31 if exterior_creature else 0.105))
		_forearms[i].rotation.x = 0.18 + (0.40 if i == 1 else 0.10) + beat * side * stride * 0.04

	_pose_secondary_motion(stride, gait, charge)
	if apply_hitboxes:
		_update_collision_pose()
		_pose_practice_support(stride)

func _pose_secondary_motion(stride: float, gait: Vector2, charge: float) -> void:
	# Follow-through belongs to cosmetic branches: don't drive torso, aim,
	# hit proxies, shot origins, or AI from this presentation layer.
	if exterior_creature and has_method(&"commander_engaged"):
		return
	var travel := clampf(stride, 0.0, 1.35)
	var wind := smoothstep(0.05, 0.94, charge)
	var follow := smoothstep(0.08, 0.82, _recoil)
	if exterior_creature:
		Choreo.remnant_flow(self,phase,travel,gait,wind,follow,_remnant_form)
	else:
		# Opposed flight and planted phases give the mechanical legs a
		# readable step without moving the character body or upper hitboxes.
		for i in _knees.size():
			var leg := leg_left if i == 0 else leg_right
			var step := sin(phase + float(1 - i) * PI)
			var swing := maxf(0.0, step)
			var plant := maxf(0.0, -step)
			leg.rotation.x += -gait.y * (0.12 * swing - 0.07 * plant) * travel
			leg.rotation.z += gait.x * (swing * 0.15 - plant * 0.07) * travel
			_knees[i].rotation.x += (swing * swing * 0.36) * travel + wind * 0.13 + follow * 0.09

func _make_practice_visual_joints() -> void:
	# The logical pivots retain muzzle placement and collision poses. Move only
	# the mannequin's original skin meshes onto this display rig.
	for i in range(2):
		var arm := _arms[i]
		var elbow := _forearms[i]
		var visual_arm := _pivot(_finisher_torso, "PracticeArm%d" % i, arm.position)
		var visual_elbow := _pivot(visual_arm, "PracticeElbow", elbow.position)
		_practice_arms.append(visual_arm)
		_practice_forearms.append(visual_elbow)
		for child in arm.get_children():
			if child != elbow:
				child.reparent(visual_arm, false)
		for child in elbow.get_children():
			if child != carried_carbine:
				child.reparent(visual_elbow, false)

func _reset_practice_display() -> void:
	if is_instance_valid(_practice_display):
		for i in range(2):
			_practice_arms[i].basis = _arms[i].basis
			_practice_forearms[i].basis = _forearms[i].basis
		_practice_display.transform = _practice_display_home

func _pose_practice_cue_blend(stride: float) -> void:
	if not is_instance_valid(_practice_display):
		return
	if _gesture < 0 or warning > 0.0:
		_pose_practice_support(stride)
		return
	# A cue starts and ends at zero pose weight. The cosmetic hands and
	# held display should not snap away from both support palms on that frame.
	var beat: Vector3 = Choreo.BEATS[_gesture]
	var t := _gesture_time/float(Choreo.LENGTH[_gesture])
	var weight := smoothstep(0.0,beat.x,t)*(1.0-smoothstep(beat.y,beat.z,t))
	if weight <= 0.0:
		_pose_practice_support(stride)
		return
	if weight >= 1.0:
		_reset_practice_display()
		return
	_pose_practice_support(stride)
	for i in 2:
		var arm := _practice_arms[i]
		var elbow := _practice_forearms[i]
		arm.basis = arm.basis.slerp(_arms[i].basis,weight)
		elbow.basis = elbow.basis.slerp(_forearms[i].basis,weight)
	_practice_display.transform = _practice_display.transform.interpolate_with(_practice_display_home,weight)

func _pose_practice_support(stride: float) -> void:
	if not is_instance_valid(_practice_display):
		return
	# Presentation pose only, after the original combat/arm collision transforms
	# have been sampled. Compact poses bring both palms onto the game prop.
	var carry := Transform3D(
		Basis.from_euler(Vector3(-0.05 - _recoil * 0.14, 0.60, 0.02)).scaled(Vector3.ONE * 0.72),
		Vector3(0.065, 0.47 + sin(phase) * stride * 0.023, -0.238 + _recoil * 0.028)
	)
	_pose_practice_arm(0, carry * Vector3(-0.049, -0.064, -0.363), Vector3(-1, -1, 0.15))
	_pose_practice_arm(1, carry * Vector3(0.039, -0.103, 0.044), Vector3(1, -1, 0.15))
	var receiver := _practice_display.get_parent() as Node3D
	var carry_parent := _arms[1].transform * _forearms[1].transform * carried_carbine.transform * receiver.transform
	_practice_display.transform = carry_parent.affine_inverse() * carry

func _pose_practice_arm(index: int, palm_target: Vector3, elbow_hint: Vector3) -> void:
	var shoulder := _practice_arms[index]
	var elbow := _practice_forearms[index]
	var hand := _practice_hands[index]
	# Solve two fixed-length visual links to the center of the molded palm.
	var palm_offset := hand.position + Vector3(0, -0.019, -0.005)
	var shoulder_to_elbow := elbow.position.length()
	var elbow_to_palm := palm_offset.length()
	var reach := palm_target - shoulder.position
	var axis := reach.normalized()
	var length := clampf(reach.length(), 0.01, shoulder_to_elbow + elbow_to_palm - 0.001)
	var plane := (elbow_hint - axis * axis.dot(elbow_hint)).normalized()
	var along := (shoulder_to_elbow ** 2 - elbow_to_palm ** 2 + length ** 2) / (2.0 * length)
	var elbow_offset := axis * along + plane * sqrt(maxf(0.0, shoulder_to_elbow ** 2 - along ** 2))
	var wrist_axis := (axis * length - elbow_offset).normalized()
	shoulder.basis = Basis(Quaternion(Vector3.DOWN, elbow_offset.normalized()))
	var forearm_frame := Basis(Quaternion(palm_offset.normalized(), wrist_axis))
	elbow.basis = shoulder.basis.inverse() * forearm_frame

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

func _cancel_fire_tell() -> void:
	if is_instance_valid(_audio_windup):
		_audio_windup.stop()
		_audio_windup.queue_free()
	_audio_windup = null
	if _fire_lane:
		Awareness.release_fire_lane(self,player)
		_fire_lane = false
	warning = 0.0

# Faster follow-through in small, exposed woodland encounters only.
# The first warning, later tell, per-hit damage and shared recovery do not change.
func _shot_recovery() -> float:
	_skirmish_step_remaining = 0.0
	if not small_skirmish_pressure or not _shared_fire or not is_instance_valid(player):
		return attack_repeat_delay
	var nearby := 1
	for node in get_tree().get_nodes_in_group(&"arena_enemy"):
		var peer := node as CharacterBody3D
		if not is_instance_valid(peer) or peer==self or peer.get(&"active")!=true or peer.get(&"enabled")!=true:
			continue
		if peer.global_position.distance_squared_to(player.global_position)>SMALL_SKIRMISH_RADIUS*SMALL_SKIRMISH_RADIUS:
			continue
		# Streaming can activate other rooms and patrols before they notice
		# this player. Count actual participants, not merely loaded bodies;
		# an established pursuer still counts while briefly behind cover.
		if not peer.has_method(&"is_pursuing") or peer.get(&"player")!=player or not bool(peer.call(&"is_pursuing")):
			continue
		nearby += 1
		if nearby>2:
			return attack_repeat_delay
	_skirmish_step_remaining = SMALL_SKIRMISH_STEP
	_skirmish_step_side *= -1.0
	return maxf(.9,attack_repeat_delay-SMALL_SKIRMISH_FOLLOWUP)

func _shoot(destination: Vector3) -> void:
	var start := cannon.global_position
	FIELD_AUDIO.spatial(self,&"hostile",start,-16.0,attack_range+10.0)
	_recoil = 1.0
	if player.has_method(&"take_damage_from"):
		player.call(&"take_damage_from",attack_damage,global_position)
	elif player.has_method(&"take_damage"):
		player.call(&"take_damage",attack_damage)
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
