extends Node3D
## The Pressure Hall: collision is kept simple; repeated non-interactive dressing is batched.
const Prop = preload("res://scripts/arena_prop.gd")
const Guard = preload("res://scripts/enemy.gd")

const ROOF_UNDERSIDE := 12.8
const FLOOR_WIDTH := 48.0
const FLOOR_LENGTH := 66.0
const FLOOR_CENTER_Z := -19.5
const SLIDE_UNDERSIDE := 1.09

enum RangeId { PLATES, ROBOTS }

class WorldSign:
	var label: Label3D
	var near_distance: float
	var clear_distance: float
	var ink: Color
	var outline: Color

signal target_down
signal enemy_down
signal wall_opened

var spawn_point := Vector3(0.0, 0.08, 8.0)
var built := false
var range_id: int = RangeId.PLATES
var range_name := "Pressure Hall"
var enemy: CharacterBody3D
var enemies: Array[CharacterBody3D] = []
var enemy_count := 0
var target_count := 0
var targets: Array[StaticBody3D] = []
var barriers: Array[StaticBody3D] = []
var mats: Dictionary = {}
var _box_batches: Dictionary = {}
var _pipe_batches: Dictionary = {}
var _signs: Array[WorldSign] = []

func build(mode: int = RangeId.PLATES) -> void:
	if built:
		return
	built = true
	range_id = mode
	_materials()
	_lighting()
	if range_id == RangeId.ROBOTS:
		range_name = "Sentry Foundry"
		_robot_range()
	else:
		_envelope()
		_course()
		_landmarks()
		_targets()
	_flush_batches()

func _process(_delta: float) -> void:
	# Label3D color alpha also works in the Compatibility renderer used by Web.
	# Fade the rendering of the sign, never its mount or gameplay collision.
	var camera := get_viewport().get_camera_3d()
	for entry in _signs:
		var sign := entry.label
		if not is_instance_valid(sign):
			continue
		var opacity := 1.0
		if is_instance_valid(camera):
			var distance := camera.global_position.distance_to(sign.global_position)
			opacity = smoothstep(entry.near_distance, entry.clear_distance, distance)
		var ink_alpha := entry.ink.a * opacity
		if not is_equal_approx(sign.modulate.a, ink_alpha):
			sign.modulate = Color(entry.ink, ink_alpha)
			sign.outline_modulate = Color(entry.outline, entry.outline.a * opacity)
		sign.visible = opacity > 0.001

func reset_arena() -> void:
	respawn_targets_and_enemies()
	for barrier in barriers:
		barrier.call("restore")

func respawn_targets_and_enemies() -> void:
	for plate in targets:
		plate.call("restore")
	for bot in enemies:
		bot.call("reset_enemy")

func set_ai_active(value: bool) -> void:
	for bot in enemies:
		bot.set("active", value)

func _materials() -> void:
	mats["foundation"] = _tex("#273842", "ceramic", Vector3(0.40, 0.40, 0.40), 0.83, 0.05, 0.53)
	mats["floor"] = _tex("#5e6e70", "slab", Vector3(0.24, 0.24, 0.24), 0.81, 0.02, 0.72)
	mats["floor_alt"] = _tex("#414d56", "slab", Vector3(0.40, 0.40, 0.40), 0.82, 0.04, 0.49)
	mats["concrete"] = _tex("#a3a5a1", "ceramic", Vector3(0.27, 0.27, 0.27), 0.86, 0.0, 0.35)
	mats["slate"] = _tex("#344e59", "brushed", Vector3(1.0, 1.0, 1.0), 0.69, 0.22, 0.27)
	mats["rail"] = _tex("#99a9ae", "brushed", Vector3(1.4, 1.4, 1.4), 0.61, 0.34, 0.18)
	mats["shell"] = _tex("#ded9c6", "ceramic", Vector3(0.75, 0.75, 0.75), 0.82, 0.0, 0.26)
	mats["orange"] = _mat("#ec8958", 0.31)
	mats["mint"] = _mat("#74f4d9", 0.54)
	mats["lum"] = _mat("#d9ffee", 0.92)
	mats["slip"] = _mat("#cf9e42", 0.08)
	mats["dark"] = _mat("#17272e", 0.0, 0.10)
	mats["violet"] = _mat("#c09afa", 0.23)
	mats["window"] = _mat("#254756", 0.13, 0.10)
	mats["void"] = _mat("#111d23")
	mats["orange_paint"] = _mat("#a7593e")
	mats["teal_paint"] = _mat("#447973")

func _lighting() -> void:
	var settings := Environment.new()
	settings.background_mode = Environment.BG_COLOR
	settings.background_color = Color("#1d3545")
	settings.ambient_light_source = Environment.AMBIENT_SOURCE_COLOR
	settings.ambient_light_color = Color("#b6c9d8")
	settings.ambient_light_energy = 0.63
	var world_env := WorldEnvironment.new()
	world_env.environment = settings
	add_child(world_env)
	_directional(Vector3(-53, -30, 0), Color("#d9efff"), 0.76, true)
	_directional(Vector3(-26, 151, 0), Color("#ffe1b6"), 0.31, false)
	_omni(Vector3(1, 8.2, 2.0), Color("#d7fff5"), 0.69, 20.0)
	_omni(Vector3(-13.4, 4.5, -12.2), Color("#b7caff"), 0.63, 14.5)
	_omni(Vector3(11.2, 4.8, -21.4), Color("#ffbf94"), 0.53, 15.5)
	_omni(Vector3(-2.7, 7.8, -41.0), Color("#a9e8fc"), 0.85, 22.0)

func _directional(angles: Vector3, color: Color, energy: float, shadows: bool) -> void:
	var lamp := DirectionalLight3D.new()
	lamp.rotation_degrees = angles
	lamp.light_color = color
	lamp.light_energy = energy
	lamp.shadow_enabled = shadows
	lamp.directional_shadow_max_distance = 44.0
	lamp.directional_shadow_mode = DirectionalLight3D.SHADOW_PARALLEL_2_SPLITS
	add_child(lamp)

func _omni(at: Vector3, color: Color, energy: float, reach: float) -> void:
	var lamp := OmniLight3D.new()
	lamp.position = at
	lamp.light_color = color
	lamp.light_energy = energy
	lamp.omni_range = reach
	lamp.shadow_enabled = false
	add_child(lamp)

func _envelope() -> void:
	_solid("Foundation", Vector3(FLOOR_WIDTH, 0.36, FLOOR_LENGTH), Vector3(0, -0.22, FLOOR_CENTER_Z), "floor")
	# This full-height shell is physical. Only dressed structures below the roof are avoided
	# when laying out the free jumping lanes. Lights/ribs are non-blocking decorations.
	_solid("Main physical ceiling", Vector3(FLOOR_WIDTH, 0.30, FLOOR_LENGTH), Vector3(0, ROOF_UNDERSIDE + 0.15, FLOOR_CENTER_Z), "dark", Vector3.ZERO, false)
	for dir: float in [-1.0, 1.0]:
		var x := dir * 23.55
		_solid("Full height side shell", Vector3(0.85, ROOF_UNDERSIDE, FLOOR_LENGTH), Vector3(x, ROOF_UNDERSIDE * 0.5, FLOOR_CENTER_Z), "concrete", Vector3.ZERO, false)
		var inside := x - dir * 0.46
		_blocking_dressing("Side plinth", Vector3(0.14, 1.42, FLOOR_LENGTH - 0.3), Vector3(inside, 0.69, FLOOR_CENTER_Z), "foundation")
		_trim(Vector3(0.16, 0.055, FLOOR_LENGTH - 0.3), Vector3(inside, 1.43, FLOOR_CENTER_Z), "mint")
		_trim(Vector3(0.34, 0.38, FLOOR_LENGTH - 0.3), Vector3(inside, 8.85, FLOOR_CENTER_Z), "slate")
		_trim(Vector3(0.09, 1.20, FLOOR_LENGTH - 0.36), Vector3(inside + dir * 0.024, 10.6, FLOOR_CENTER_Z), "window")
		_trim(Vector3(0.10, 0.19, FLOOR_LENGTH - 0.3), Vector3(inside - dir * 0.028, 10.02, FLOOR_CENTER_Z), "rail")
		for j in 9:
			var z := 10.5 - j * 7.5
			_framing(dir, z)
			if j < 8:
				var bay := z - 3.75
				_blocking_dressing("Side service panel", Vector3(0.16, 1.46, 4.45), Vector3(inside - dir * 0.12, 2.41, bay), "shell")
				_trim(Vector3(0.19, 0.30, 4.48), Vector3(inside - dir * 0.13, 3.29, bay), "slate")
				_trim(Vector3(0.23, 0.07, 3.91), Vector3(inside - dir * 0.18, 3.43, bay), "lum")
				if j % 2 == 0:
					for v in 6:
						_trim(Vector3(0.14, 0.055, 1.55), Vector3(inside - dir * 0.18, 2.67 - v * 0.095, bay + 1.03), "slate")
	_solid("Entry bulkhead", Vector3(46.4, ROOF_UNDERSIDE, 0.88), Vector3(0, ROOF_UNDERSIDE * 0.5, 13.10), "concrete", Vector3.ZERO, false)
	_solid("Downrange backstop", Vector3(46.4, ROOF_UNDERSIDE, 0.88), Vector3(0, ROOF_UNDERSIDE * 0.5, -52.10), "slate", Vector3.ZERO, false)

func _framing(dir: float, z: float) -> void:
	var x := dir * 22.87
	_blocking_dressing("Side support column", Vector3(0.53, 8.92, 0.68), Vector3(x, 4.46, z), "foundation")
	_blocking_dressing("Column foot", Vector3(0.57, 0.44, 0.90), Vector3(x - dir * 0.05, 0.22, z), "dark")
	_blocking_dressing("Column housing", Vector3(0.32, 1.34, 0.70), Vector3(x - dir * 0.30, 2.50, z), "rail")
	_trim(Vector3(0.33, 0.08, 0.72), Vector3(x - dir * 0.31, 3.11, z), "orange")
	_beam(Vector3(x, 8.50, z), Vector3(dir * 19.5, 10.9, z), 0.54, "foundation")
	_beam(Vector3(x - dir * 0.30, 8.58, z - 0.38), Vector3(dir * 19.5, 10.91, z - 0.38), 0.065, "rail")

func _course() -> void:
	# Keep the proven route and colliders near spawn, then extend into a deeper two-lane back range.
	for x: float in [-12.0, -7.30]:
		_solid("Vault block", Vector3(2.8, 0.82, 3.3), Vector3(x, 0.41, 4.2), "slate")
		_trim(Vector3(2.84, 0.07, 3.32), Vector3(x, 0.84, 4.2), "rail")
	_solid("Raised firing deck", Vector3(4.4, 2.1, 10.7), Vector3(-11.20, 1.05, -10.7), "foundation")
	_trim(Vector3(4.42, 0.065, 10.73), Vector3(-11.20, 2.11, -10.7), "rail")
	_solid("Firing deck ramp", Vector3(3.2, 0.19, 6.4), Vector3(-11.20, 1.01, -2.48), "floor_alt", Vector3(0.334, 0, 0))
	for x: float in [-12.72, -9.68]:
		_trim(Vector3(0.055, 0.035, 6.38), Vector3(x, 1.123, -2.52), "mint", Vector3(0.334, 0, 0))
	_solid("Deck return high", Vector3(4.4, 0.96, 2.0), Vector3(-11.2, 0.48, -17.02), "slate")
	_solid("Deck return low", Vector3(4.4, 0.48, 1.35), Vector3(-11.2, 0.24, -18.66), "foundation")
	for i in 13:
		var z := -15.6 + i * 0.80
		_trim(Vector3(0.055, 0.051, 0.55), Vector3(-8.98, 1.98, z), "violet")
	_trim(Vector3(0.12, 0.22, 10.8), Vector3(-8.97, 1.83, -10.7), "rail")
	for x: float in [5.0, 8.1]:
		_solid("Slide gate post", Vector3(0.31, 2.0, 1.25), Vector3(x, 1.0, 1.2), "foundation")
		_trim(Vector3(0.055, 1.78, 1.29), Vector3(x, 1.0, 1.2), "mint")
		_trim(Vector3(0.37, 0.15, 1.32), Vector3(x, 0.15, 1.2), "orange_paint")
	_solid("Slide gate roof", Vector3(3.4, 0.39, 1.27), Vector3(6.55, SLIDE_UNDERSIDE + 0.195, 1.20), "dark")
	_trim(Vector3(3.41, 0.043, 1.29), Vector3(6.55, 1.504, 1.20), "slip")
	_hazard(Vector3(6.55, 1.32, 1.849), 3.15, 0.19)
	_label("02  /  LOW CLEARANCE", Vector3(6.55, 1.61, 1.87), "#f2dcc4", 24, 0.0065)
	_cover(Vector3(3.2, 1.07, 1.37), Vector3(4.3, 0.535, -7.7), "orange")
	_cover(Vector3(1.75, 1.43, 2), Vector3(10.5, 0.715, -12.4), "mint")
	_cover(Vector3(3.0, 1.35, 1.35), Vector3(-4.7, 0.675, -14.5), "mint")
	_cover(Vector3(1.42, 0.79, 1.37), Vector3(1.9, 0.395, -19.8), "orange")
	_cover(Vector3(1.2, 0.68, 1.2), Vector3(-3.7, 0.34, 0.45), "violet")
	_cover(Vector3(2.75, 1.30, 1.55), Vector3(-5.9, 0.65, -32.25), "mint")
	_cover(Vector3(1.75, 1.54, 1.93), Vector3(11.1, 0.77, -29.85), "orange")
	_cover(Vector3(2.2, 1.0, 1.3), Vector3(-11.0, 0.5, -40.3), "violet")
	_breakaway(Vector3(2.7, 1.8, 0.20), Vector3(12.9, 0.90, -5.6))
	for x: float in [11.4, 14.4]:
		_solid("Breach frame", Vector3(0.31, 2.35, 0.26), Vector3(x, 1.175, -5.6), "slate")
		_trim(Vector3(0.10, 1.95, 0.07), Vector3(x, 1.18, -5.442), "orange")
	_blocking_dressing("Breach header", Vector3(3.33, 0.25, 0.33), Vector3(12.9, 2.35, -5.60), "dark")
	_label("BREACH  /  03", Vector3(12.9, 2.37, -5.42), "#ffdbc0", 25, 0.0065)

func _landmarks() -> void:
	# Exposed roof truss, side pipe runs and material transitions make the hall read as a structure.
	for j in 9:
		var z := 10.5 - j * 7.5
		_trim(Vector3(40.0, 0.36, 0.67), Vector3(0, 11.14, z), "foundation")
		_trim(Vector3(40.0, 0.21, 0.33), Vector3(0, 12.22, z), "rail")
		for i in 12:
			var a := -19.0 + i * 3.45
			_beam(Vector3(a, 11.33, z), Vector3(a + 1.73, 12.15, z), 0.125, "slate")
			_beam(Vector3(a + 1.73, 12.15, z), Vector3(a + 3.45, 11.33, z), 0.125, "slate")
		for x: float in [-13.0, -5.2, 5.2, 13.0]:
			_trim(Vector3(2.62, 0.17, 0.62), Vector3(x, 10.89, z), "dark")
			_trim(Vector3(2.29, 0.033, 0.40), Vector3(x, 10.79, z), "lum")
	for x: float in [-20.3, 20.3]:
		var direction := signf(x)
		_pipe(0.17, 64.6, Vector3(x, 10.52, FLOOR_CENTER_Z), Vector3(PI * 0.5, 0, 0), "orange_paint")
		_pipe(0.106, 64.6, Vector3(x + direction * 0.47, 10.50, FLOOR_CENTER_Z), Vector3(PI * 0.5, 0, 0), "rail")
		for z: float in [9.0, -4.0, -18.0, -33.5, -47.0]:
			_pipe(0.24, 0.19, Vector3(x, 10.52, z), Vector3(PI * 0.5, 0, 0), "rail")
	for x: float in [-15.0, 15.0]:
		_trim(Vector3(0.21, 0.033, 62.3), Vector3(x, -0.022, -19.55), "orange_paint")
	for x: float in [-1.72, 1.72]:
		_trim(Vector3(0.049, 0.020, 61.0), Vector3(x, -0.018, -18.9), "mint")
	for j in 20:
		var z := 10.5 - j * 3.05
		for x: float in [-6.9, 6.9]:
			_trim(Vector3(0.061, 0.014, 1.48), Vector3(x, -0.021, z), "orange_paint")
	for z: float in [6.3, -8.5, -23.4, -43.8]:
		for x: float in [-9.85, 9.85]:
			_trim(Vector3(4.9, 0.015, 0.062), Vector3(x, -0.020, z), "rail")
	_gate_facade(11.76, false)
	_gate_facade(-51.54, true)
	_stencils()
	_far_backplates()

func _gate_facade(z: float, far_end: bool) -> void:
	for x: float in [-18.8, -8.4, 8.4, 18.8]:
		_blocking_dressing("Bulkhead pilaster", Vector3(2.10, 7.58, 0.60), Vector3(x, 4.18, z), "foundation")
		_blocking_dressing("Bulkhead pilaster face", Vector3(1.09, 6.4, 0.66), Vector3(x, 4.13, z + 0.24), "shell")
		_trim(Vector3(0.13, 4.50, 0.70), Vector3(x, 4.75, z + 0.28), "mint")
	var face_z := z + (0.40 if far_end else -0.40)
	_blocking_dressing("Shutter frame", Vector3(15.3, 7.7, 0.44), Vector3(0, 4.0, face_z), "dark")
	_blocking_dressing("Precision shutter" if far_end else "Entry shutter", Vector3(14.6, 6.85, 0.49), Vector3(0, 4.0, face_z + (0.08 if far_end else -0.08)), "slate")
	for x: float in [-6.83, 6.83]:
		_trim(Vector3(0.30, 5.81, 0.48), Vector3(x, 4.0, face_z + (0.20 if far_end else -0.20)), "orange")
	_trim(Vector3(13.55, 0.19, 0.50), Vector3(0, 7.40, face_z + (0.18 if far_end else -0.18)), "mint")
	for j in 7:
		_trim(Vector3(12.8, 0.052, 0.48), Vector3(0, 1.48 + j * 0.36, face_z + (0.23 if far_end else -0.23)), "foundation")
	if far_end:
		_label("CRACKSHOT", Vector3(0, 5.08, face_z + 0.56), "#defff3", 112, 0.015)
		_label("PRESSURE HALL  /  01", Vector3(0, 3.76, face_z + 0.57), "#a6bfc0", 38, 0.012)
		_label("LONG RANGE BANK  /  54 M", Vector3(0, 8.45, face_z + 0.47), "#ffd599", 40, 0.012)

func _stencils() -> void:
	_label("01  /  ELEVATION", Vector3(-11.2, 2.66, 0.46), "#e4d5fc", 29, 0.008)
	_label("NEAR  /  08", Vector3(-3.65, 2.12, 0.10), "#ffd3b6", 24, 0.009)
	_label("MID  /  16", Vector3(4.25, 2.39, -7.49), "#c1fff0", 26, 0.010)
	_label("PRECISION  /  32", Vector3(0, 3.32, -24.5), "#ffdfac", 30, 0.011)
	_label("F L A N K    /    0 4", Vector3(-17.9, 3.08, -21.1), "#d1f5f1", 29, 0.010)
	_label("FLANK BANK", Vector3(15.92, 3.20, -37.33), "#ffcead", 32, 0.012)
	_label("LONG BANK", Vector3(-9.38, 3.57, -43.25), "#d2f8f0", 32, 0.012)
	# Distinct near-launch hatch and floor service runners, independent of navigation collision.
	for x: float in [-3.74, 3.74]:
		_trim(Vector3(0.17, 0.022, 4.56), Vector3(x, -0.022, 8.50), "teal_paint")
		for idx in 3:
			_trim(Vector3(0.47, 0.009, 0.060), Vector3(x, -0.010, 8.86 - idx * 0.46), "lum")
	_trim(Vector3(7.40, 0.017, 0.106), Vector3(0, -0.020, 6.22), "rail")

func _far_backplates() -> void:
	# Armored backplates and anchored cabinets under the far target banks.
	for x: float in [-10.0, -8.7, 14.9, 16.9]:
		var z := -43.70 if x < 0.0 else -37.75
		_blocking_dressing("Target backplate", Vector3(1.13, 1.48, 0.10), Vector3(x, 1.94, z), "dark")
		_trim(Vector3(0.05, 1.23, 0.12), Vector3(x - 0.49, 1.93, z + 0.07), "teal_paint" if x < 0.0 else "orange_paint")
		_blocking_dressing("Target backplate control console", Vector3(0.62, 0.83, 0.35), Vector3(x, 0.41, z), "slate")
		_blocking_dressing("Target backplate post", Vector3(0.22, 0.51, 0.15), Vector3(x, 1.05, z), "rail")
		_trim(Vector3(0.31, 0.055, 0.037), Vector3(x, 0.64, z + 0.186), "mint")

func _targets() -> void:
	_plate(Vector3(-4.35, 1.16, 0.02), Color("#ff8e67"), 52.0)
	_plate(Vector3(-2.79, 1.15, -1.15), Color("#ff8e67"), 52.0)
	_plate(Vector3(3.60, 1.73, -7.46), Color("#5affdf"), 90.0, 1.07)
	_plate(Vector3(5.25, 1.68, -7.50), Color("#5affdf"), 90.0, 1.07)
	_plate(Vector3(-11.15, 3.05, -10.72), Color("#bc94ff"), 95.0, 2.10)
	_plate(Vector3(-12.15, 3.04, -13.00), Color("#bc94ff"), 95.0, 2.10)
	_plate(Vector3(-0.50, 1.82, -24.40), Color("#ffca75"), 100.0)
	_plate(Vector3(0.95, 1.52, -24.88), Color("#ffca75"), 100.0)
	_plate(Vector3(-10.0, 1.86, -43.50), Color("#73ebef"), 105.0)
	_plate(Vector3(-8.70, 2.23, -43.50), Color("#73ebef"), 105.0)
	_plate(Vector3(14.9, 1.66, -37.55), Color("#ffae65"), 100.0)
	_plate(Vector3(16.9, 2.18, -37.55), Color("#ffae65"), 100.0)

func _robot_range() -> void:
	# Different room from Pressure Hall, with two long attack lanes flanking an open center.
	const WIDTH := 41.0
	const DEPTH := 51.0
	const CENTRE_Z := -12.0
	_solid("Foundry floor", Vector3(WIDTH, 0.36, DEPTH), Vector3(0, -0.22, CENTRE_Z), "floor_alt")
	_solid("Foundry roof", Vector3(WIDTH, 0.30, DEPTH), Vector3(0, ROOF_UNDERSIDE + 0.15, CENTRE_Z), "dark", Vector3.ZERO, false)
	for dir: float in [-1.0, 1.0]:
		var x := dir * 20.12
		_solid("Foundry side shell", Vector3(0.78, ROOF_UNDERSIDE, DEPTH), Vector3(x, ROOF_UNDERSIDE * 0.5, CENTRE_Z), "concrete", Vector3.ZERO, false)
		_blocking_dressing("Foundry wall plinth", Vector3(0.21, 1.14, DEPTH - 0.21), Vector3(x - dir * 0.46, 0.52, CENTRE_Z), "foundation")
		_trim(Vector3(0.22, 0.064, DEPTH - 0.21), Vector3(x - dir * 0.48, 1.11, CENTRE_Z), "orange")
		for j in 7:
			var z := 9.0 - j * 7.2
			_blocking_dressing("Foundry frame", Vector3(0.51, 8.21, 0.74), Vector3(x - dir * 0.79, 4.10, z), "slate")
			_beam(Vector3(x - dir * 0.82, 7.95, z), Vector3(dir * 15.43, 10.32, z), 0.41, "foundation")
			_trim(Vector3(0.60, 3.20, 0.18), Vector3(x - dir * 1.04, 4.15, z), "orange")
			for stripe in range(6):
				_trim(Vector3(0.075, 0.027, 0.89), Vector3(dir * 10.6, -0.020, z - stripe * 0.90), "orange_paint")
	_solid("Foundry entry wall", Vector3(WIDTH, ROOF_UNDERSIDE, 0.76), Vector3(0, ROOF_UNDERSIDE * 0.5, 13.0), "foundation", Vector3.ZERO, false)
	_solid("Foundry end wall", Vector3(WIDTH, ROOF_UNDERSIDE, 0.76), Vector3(0, ROOF_UNDERSIDE * 0.5, -37.18), "foundation", Vector3.ZERO, false)
	for z: float in [8.8, -5.5, -18.70, -32.0]:
		_trim(Vector3(33.0, 0.34, 0.52), Vector3(0, 10.75, z), "slate")
		for x: float in [-13.0, -4.3, 4.3, 13.0]:
			_trim(Vector3(2.26, 0.17, 0.57), Vector3(x, 10.53, z), "dark")
			_trim(Vector3(2.02, 0.035, 0.46), Vector3(x, 10.432, z), "lum")
	for x: float in [-17.1, 17.1]:
		_pipe(0.19, 47.9, Vector3(x, 8.85, -12.08), Vector3(PI * 0.5, 0, 0), "orange_paint")
		_pipe(0.09, 47.9, Vector3(x * 1.018, 8.55, -12.08), Vector3(PI * 0.5, 0, 0), "rail")
		_trim(Vector3(0.059, 0.025, 47), Vector3(x, -0.02, CENTRE_Z), "orange")
	_blocking_dressing("Foundry end face", Vector3(18.5, 6.7, 0.36), Vector3(0, 3.7, -36.44), "slate")
	_trim(Vector3(17.7, 0.11, 0.21), Vector3(0, 6.7, -36.18), "orange")
	_label("SENTRY FOUNDRY", Vector3(0, 4.93, -36.20), "#f9d5ae", 86, 0.014)
	_label("LIVE ROBOT RANGE  /  02", Vector3(0, 3.78, -36.19), "#a5c4ca", 30, 0.011)
	_label("ROBOT RANGE", Vector3(0, 3.61, -3.53), "#ffcc93", 46, 0.009)
	_label("SOUTH INGRESS", Vector3(-9.2, 2.48, 3.07), "#e3ffef", 30, 0.009)
	_label("SENTRY BREACH", Vector3(-10.5, 2.41, -15.44), "#ffe0a6", 26, 0.008)
	for dir: float in [-1.0, 1.0]:
		_trim(Vector3(0.06, 0.031, 39.0), Vector3(dir * 2.2, -0.02, -10.0), "mint")
		_cover(Vector3(2.82, 1.09, 1.61), Vector3(dir * 8.9, 0.545, 2.7), "orange")
		_cover(Vector3(2.83, 1.28, 2.82), Vector3(dir * 3.8, 0.64, -8.4), "mint")
		_cover(Vector3(2.49, 1.52, 3.61), Vector3(dir * 14.0, 0.76, -13.3), "orange")
		_cover(Vector3(2.54, 1.23, 2.01), Vector3(dir * 10.2, 0.615, -28.6), "mint")
	_solid("Foundry pad", Vector3(5.1, 0.33, 5.8), Vector3(0, 0.125, -16.9), "slate")
	_trim(Vector3(4.95, 0.045, 0.10), Vector3(0, 0.302, -14.02), "orange")
	_cover(Vector3(2.7, 1.22, 2.4), Vector3(0, 0.90, -17.1), "orange")
	_cover(Vector3(2.9, 1.41, 2.2), Vector3(0, 0.705, -27.15), "orange")
	_breakaway(Vector3(2.56, 1.78, 0.19), Vector3(-10.5, 0.89, -15.63))
	for x: float in [-11.88, -9.12]:
		_solid("Foundry breach frame", Vector3(0.25, 2.28, 0.25), Vector3(x, 1.14, -15.63), "slate")
	_blocking_dressing("Foundry breach header", Vector3(2.97, 0.23, 0.28), Vector3(-10.50, 2.12, -15.63), "dark")
	_omni(Vector3(0.0, 5.5, -16.3), Color("#ffbc84"), 0.70, 14.5)
	var spawn_bays: Array[Vector3] = [
		Vector3(-6.1, 0.07, -1.7), Vector3(6.5, 0.07, -2.85),
		Vector3(-13.1, 0.07, -6.7), Vector3(13.7, 0.07, -8.7),
		Vector3(-7.67, 0.07, -17.85), Vector3(8.3, 0.07, -17.45),
		Vector3(-15.85, 0.07, -24.4), Vector3(16.15, 0.07, -24.6),
		Vector3(-6.0, 0.07, -31.9), Vector3(6.8, 0.07, -32.0),
	]
	for at in spawn_bays:
		_spawn_robot(at)

func _spawn_robot(at: Vector3) -> void:
	var bot = Guard.new()
	var index := enemies.size()
	var kind := "Sentry"
	bot.max_health = 140.0
	bot.attack_damage = 7.0
	if index in [0, 3, 6]:
		kind = "Scout"
		bot.max_health = 80.0
		bot.attack_damage = 6.0
	elif index in [5, 8]:
		kind = "Heavy"
		bot.max_health = 230.0
		bot.attack_damage = 10.0
	bot.name = "%s_%02d" % [kind, index + 1]
	bot.position = at
	# Stagger the attacks and limit simultaneous engagement to nearby bays.
	bot.spawn_delay = 0.85 + fmod(float(index) * 0.41, 1.89)
	bot.attack_repeat_delay = 2.36 + fmod(float(index) * 0.19, 0.76)
	bot.notice_radius = 20.5
	add_child(bot)
	bot.defeated.connect(func(): enemy_down.emit())
	enemies.append(bot)
	enemy_count = enemies.size()
	if not is_instance_valid(enemy):
		enemy = bot

func _plate(at: Vector3, color: Color, hp: float, support_y := -0.04) -> void:
	var item = Prop.new()
	item.name = "Impact plate"
	item.position = at
	add_child(item)
	item.setup(Vector3(0.76, 0.80, 0.16), mats["dark"], color, false, hp, support_y)
	item.disabled.connect(func(): target_down.emit())
	targets.append(item)
	target_count += 1

func _breakaway(size: Vector3, at: Vector3) -> void:
	var panel = Prop.new()
	panel.name = "Breakaway panel"
	panel.position = at
	add_child(panel)
	panel.setup(size, mats["slate"], Color("#ffa24c"), true, 46.0)
	panel.breach_changed.connect(func(): wall_opened.emit())
	barriers.append(panel)

func _cover(size: Vector3, at: Vector3, accent: String) -> void:
	_solid("Reinforced cargo cube", size, at, "foundation")
	var front := at.z + size.z * 0.5
	_trim(Vector3(size.x + 0.035, 0.047, size.z + 0.033), at + Vector3.UP * (size.y / 2.0), "rail")
	_blocking_dressing("Cargo console face", Vector3(size.x * 0.75, size.y * 0.54, 0.030), Vector3(at.x, at.y, front + 0.025), "shell")
	_trim(Vector3(size.x * 0.62, 0.075, 0.034), Vector3(at.x, at.y + size.y * 0.24, front + 0.052), accent)
	for x: float in [-0.37, 0.37]:
		_trim(Vector3(0.096, size.y * 0.81, size.z + 0.04), at + Vector3(size.x * x, 0, 0), "slate")
		_trim(Vector3(0.018, size.y * 0.69, size.z + 0.046), at + Vector3(size.x * x, 0, 0), accent)
	for i in 3:
		_trim(Vector3(size.x * 0.44, 0.026, 0.034), Vector3(at.x, at.y - 0.085 - 0.056 * i, front + 0.048), "dark")

func _hazard(at: Vector3, span: float, height: float) -> void:
	var stripes := maxi(1, int(span / 0.22))
	for i in stripes:
		var z_fixed := at + Vector3(-span * 0.5 + (float(i) + 0.5) * span / stripes, 0, 0)
		_trim(Vector3(0.092, height, 0.014), z_fixed, "slip", Vector3(0, 0, -0.43))

func _solid(label_text: String, size: Vector3, at: Vector3, material: String, angles := Vector3.ZERO, shadows := true) -> StaticBody3D:
	var body := _collision_box(label_text, size, at, angles)
	var visual := MeshInstance3D.new()
	var box := BoxMesh.new()
	box.size = size
	visual.mesh = box
	visual.material_override = mats[material]
	if not shadows:
		visual.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	body.add_child(visual)
	return body

func _blocking_dressing(label_text: String, size: Vector3, at: Vector3, material: String) -> void:
	# Keep web-friendly visual batching but make substantial, reachable volumes solid.
	_collision_box(label_text, size, at, Vector3.ZERO)
	_trim(size, at, material)

func _collision_box(label_text: String, size: Vector3, at: Vector3, angles: Vector3) -> StaticBody3D:
	var body := StaticBody3D.new()
	body.name = label_text
	body.collision_layer = 1
	body.position = at
	body.rotation = angles
	var collider := CollisionShape3D.new()
	var shape := BoxShape3D.new()
	shape.size = size
	collider.shape = shape
	body.add_child(collider)
	add_child(body, true)
	return body

func _beam(from: Vector3, to: Vector3, width: float, material: String) -> void:
	var direction := to - from
	var axis := Basis.looking_at(direction, Vector3.UP if absf(direction.normalized().y) < 0.999 else Vector3.FORWARD)
	var entry := Transform3D(axis.scaled_local(Vector3(width, width, direction.length())), (from + to) * 0.5)
	_store(_box_batches, material, entry)

func _trim(size: Vector3, at: Vector3, material: String, angles := Vector3.ZERO) -> void:
	_store(_box_batches, material, Transform3D(Basis.from_euler(angles).scaled_local(size), at))

func _pipe(radius: float, length: float, at: Vector3, angles: Vector3, material: String) -> void:
	_store(_pipe_batches, material, Transform3D(Basis.from_euler(angles).scaled_local(Vector3(radius, length, radius)), at))

func _store(batches: Dictionary, material: String, at: Transform3D) -> void:
	if not batches.has(material):
		batches[material] = []
	batches[material].append(at)

func _flush_batches() -> void:
	var cube := BoxMesh.new()
	cube.size = Vector3.ONE
	_flush_one(_box_batches, cube, "Shell")
	var tube := CylinderMesh.new()
	tube.height = 1.0
	tube.top_radius = 1.0
	tube.bottom_radius = 1.0
	tube.radial_segments = 8
	tube.rings = 1
	_flush_one(_pipe_batches, tube, "Pipe")

func _flush_one(batches: Dictionary, mesh: Mesh, prefix: String) -> void:
	for key: String in batches:
		var transforms: Array = batches[key]
		var packed := MultiMesh.new()
		packed.transform_format = MultiMesh.TRANSFORM_3D
		packed.mesh = mesh
		packed.instance_count = transforms.size()
		for i in transforms.size():
			packed.set_instance_transform(i, transforms[i])
		var part := MultiMeshInstance3D.new()
		part.name = prefix + "_" + key
		part.multimesh = packed
		part.material_override = mats[key]
		part.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		add_child(part)
	batches.clear()

func _label(value: String, at: Vector3, color: String, font: int, unit: float) -> Label3D:
	var sign := Label3D.new()
	sign.text = value
	sign.position = at
	sign.font_size = font
	sign.pixel_size = unit
	sign.modulate = Color(color)
	sign.outline_modulate = Color("#13252f")
	sign.outline_size = 3
	sign.alpha_cut = Label3D.ALPHA_CUT_DISABLED
	sign.double_sided = false
	add_child(sign)
	var entry := WorldSign.new()
	entry.label = sign
	entry.ink = sign.modulate
	entry.outline = sign.outline_modulate
	# Larger world signs take up more of the screen sooner, so start their fade farther out.
	var projected_width := float(value.length() * font) * unit * 0.56
	entry.near_distance = clampf(projected_width * 0.36, 1.2, 3.4)
	entry.clear_distance = clampf(projected_width * 1.2, 4.4, 9.4)
	_signs.append(entry)
	return sign

func _tex(tint: String, surface: String, scale: Vector3, rough: float, metal: float, bump: float) -> StandardMaterial3D:
	var mat := _mat(tint, 0.0, metal)
	mat.roughness = rough
	mat.uv1_triplanar = true
	mat.uv1_world_triplanar = true
	mat.uv1_triplanar_sharpness = 6.0
	mat.uv1_scale = scale
	var color_path := "res://art/arena_%s.png" % surface
	var bump_path := "res://art/arena_%s_normal.png" % surface
	if ResourceLoader.exists(color_path) and ResourceLoader.exists(bump_path):
		mat.albedo_texture = load(color_path) as Texture2D
		mat.normal_enabled = true
		mat.normal_texture = load(bump_path) as Texture2D
		mat.normal_scale = bump
	return mat

func _mat(color: String, emission: float = 0.0, metal: float = 0.0) -> StandardMaterial3D:
	var mat := StandardMaterial3D.new()
	mat.albedo_color = Color(color)
	mat.roughness = 0.74
	mat.metallic = metal
	mat.emission_enabled = emission > 0.0
	mat.emission = Color(color)
	mat.emission_energy_multiplier = emission
	return mat
