extends Node3D
## The Pressure Hall: collision is kept simple; repeated non-interactive dressing is batched.
const Prop = preload("res://scripts/arena_prop.gd")
const Guard = preload("res://scripts/enemy.gd")
const World = preload("res://scripts/open_world.gd")
const BASIN_SKY_SHADER = preload("res://shaders/basin_sky.gdshader")

const ROOF_UNDERSIDE := 12.8
const FLOOR_WIDTH := 48.0
const FLOOR_LENGTH := 66.0
const FLOOR_CENTER_Z := -19.5
const SLIDE_UNDERSIDE := 1.09

const FOUNDRY_THRESHOLD := 14.5
const TUTORIAL_THRESHOLD := -52.4
const TUTORIAL_SCOUT_WAKE_Z := -92.35
const TUTORIAL_SQUAD_WAKE_Z := -112.35
const TUTORIAL_END_Z := -134.80
const EXTERIOR_THRESHOLD := -136.25
const EXTERIOR_SQUAD_Z := -162.0
const EXTERIOR_END_Z := -191.5

enum RangeId { PLATES, ROBOTS, TUTORIAL, EXTERIOR, WORLD }

class LiftDoor:
	var body: AnimatableBody3D
	var closed_y: float
	var open_amount := 0.0
	var hold := 0.0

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
var enemy: CharacterBody3D
var enemies: Array[CharacterBody3D] = []
var enemy_count := 0
var target_count := 0
var targets: Array[StaticBody3D] = []
var tutorial_targets: Array[StaticBody3D] = []
var tutorial_enemies: Array[CharacterBody3D] = []
var foundry_door: AnimatableBody3D
var tutorial_door: AnimatableBody3D
var exterior_door: AnimatableBody3D
var open_world: Node3D
var exterior_enemies: Array[CharacterBody3D] = []
var _doors: Array[LiftDoor] = []
var _room_parent: Node3D
var _room_transform := Transform3D.IDENTITY
var _ai_requested := false
var _foundry_live := false
var _tutorial_phase := 0
var _exterior_phase := 0
var _player: Node3D
var _atmosphere: Environment
var _interior_sky: Sky
var _basin_sky: Sky
var _signs_suspended := false
var barriers: Array[StaticBody3D] = []
var mats: Dictionary = {}
var _box_batches: Dictionary = {}
var _pipe_batches: Dictionary = {}
var _signs: Array[WorldSign] = []

func build() -> void:
	if built:
		return
	built = true
	_room_parent = self
	_materials()
	_lighting()
	_envelope()
	_course()
	_landmarks()
	_spawn_dispatch()
	_targets()
	_connectors()
	# Rotate the original layout half a turn behind the rear garage. Architectural
	# normals, robot orientation and range signage follow the room together.
	var foundry := Node3D.new()
	foundry.name = "SentryFoundry"
	_room_transform = Transform3D(Basis(Vector3.UP, PI), Vector3(0, 0, 28.0))
	foundry.transform = _room_transform
	add_child(foundry)
	_room_parent = foundry
	_robot_range()
	_room_parent = self
	_room_transform = Transform3D.IDENTITY
	_tutorial()
	_exterior()
	open_world = World.new()
	open_world.name = "AshfallBasin"
	add_child(open_world)
	open_world.connect(&"enemy_down", func(): enemy_down.emit())
	_flush_batches()

func set_outdoor_view(value: bool) -> void:
	if not is_instance_valid(_atmosphere) or _atmosphere.fog_enabled == value:
		return
	_atmosphere.fog_enabled = value
	_atmosphere.sky = _basin_sky if value else _interior_sky
	_atmosphere.ambient_light_color = Color("#bdc6ff") if value else Color("#b6c9d8")

func zone_at(world_position: Vector3) -> int:
	var local_z := to_local(world_position).z
	if local_z > FOUNDRY_THRESHOLD:
		return RangeId.ROBOTS
	if local_z < EXTERIOR_END_Z:
		return RangeId.WORLD
	if local_z < EXTERIOR_THRESHOLD:
		return RangeId.EXTERIOR
	if local_z < TUTORIAL_THRESHOLD:
		return RangeId.TUTORIAL
	return RangeId.PLATES

func zone_targets(zone: int) -> Array[StaticBody3D]:
	if zone == RangeId.PLATES:
		return targets
	if zone == RangeId.TUTORIAL:
		return tutorial_targets
	return []

func zone_enemies(zone: int) -> Array[CharacterBody3D]:
	if zone == RangeId.ROBOTS:
		return enemies
	if zone == RangeId.TUTORIAL:
		return tutorial_enemies
	if zone == RangeId.EXTERIOR:
		return exterior_enemies
	if zone == RangeId.WORLD and is_instance_valid(open_world):
		return open_world.enemies
	return []

func zone_barriers(zone: int) -> Array[StaticBody3D]:
	var result: Array[StaticBody3D] = []
	for barrier in barriers:
		if zone_at(barrier.global_position) == zone:
			result.append(barrier)
	return result

func _process(_delta: float) -> void:
	# Label3D color alpha also works in the Compatibility renderer used by Web.
	# Fade the rendering of the sign, never its mount or gameplay collision.
	var camera := get_viewport().get_camera_3d()
	var far_from_facility := is_instance_valid(camera) and camera.global_position.z < EXTERIOR_END_Z - 100.0
	if far_from_facility:
		if not _signs_suspended:
			for entry in _signs:
				if is_instance_valid(entry.label):
					entry.label.hide()
			_signs_suspended = true
		return
	_signs_suspended = false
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

func _physics_process(delta: float) -> void:
	if not is_instance_valid(_player):
		_player = get_tree().get_first_node_in_group("player") as Node3D
	if not is_instance_valid(_player):
		return
	var at := _player.global_position
	var foundry_active := _ai_requested and zone_at(at) == RangeId.ROBOTS
	if foundry_active != _foundry_live:
		_foundry_live = foundry_active
		for bot in enemies:
			bot.active = foundry_active
	var phase := 0
	var local_z := to_local(at).z
	if _ai_requested and local_z < TUTORIAL_SCOUT_WAKE_Z and local_z >= EXTERIOR_THRESHOLD:
		phase = 2 if local_z < TUTORIAL_SQUAD_WAKE_Z else 1
	if phase != _tutorial_phase:
		_tutorial_phase = phase
		for i in tutorial_enemies.size():
			tutorial_enemies[i].active = phase >= (1 if i == 0 else 2)
	var exterior_phase := 0
	if _ai_requested and local_z < EXTERIOR_THRESHOLD and local_z >= EXTERIOR_END_Z:
		exterior_phase = 2 if local_z < EXTERIOR_SQUAD_Z else 1
	if exterior_phase != _exterior_phase:
		_exterior_phase = exterior_phase
		for i in exterior_enemies.size():
			exterior_enemies[i].active = exterior_phase >= (1 if i < 2 else 2)
	open_world.update_view(at, _ai_requested and local_z < EXTERIOR_END_Z)
	for door in _doors:
		var near_leaf := Vector2(at.x - door.body.global_position.x, at.z - door.body.global_position.z)
		# A generous hold on both sides and the safety strip prevent closing on
		# anyone moving slowly, jumping, or reversing at the threshold.
		var detection := 3.10 if door.body == foundry_door and near_leaf.y < 0.0 else 4.1
		if absf(near_leaf.x) < 7.6 and absf(near_leaf.y) < detection:
			door.hold = 1.15
		else:
			door.hold = maxf(0.0, door.hold - delta)
		var desired := 1.0 if door.hold > 0.0 else 0.0
		if not is_equal_approx(door.open_amount, desired):
			door.open_amount = move_toward(door.open_amount, desired, delta * (1.64 if desired > 0.0 else 0.93))
			door.body.position.y = door.closed_y + smoothstep(0.0, 1.0, door.open_amount) * 5.25

func reset_arena() -> void:
	respawn_targets_and_enemies()
	for barrier in barriers:
		barrier.call("restore")
	for door in _doors:
		door.hold = 0.0
		door.open_amount = 0.0
		door.body.position.y = door.closed_y

func reset_zone(zone: int) -> void:
	respawn_targets_and_enemies(zone)
	for barrier in zone_barriers(zone):
		barrier.call("restore")

func respawn_targets_and_enemies(zone: int = -1) -> void:
	if zone == -1 or zone == RangeId.PLATES:
		for plate in targets:
			plate.call("restore")
	if zone == -1 or zone == RangeId.TUTORIAL:
		for plate in tutorial_targets:
			plate.call("restore")
		for bot in tutorial_enemies:
			bot.call("reset_enemy")
	if zone == -1 or zone == RangeId.ROBOTS:
		for bot in enemies:
			bot.call("reset_enemy")
	if zone == -1 or zone == RangeId.EXTERIOR:
		for bot in exterior_enemies:
			bot.call("reset_enemy")
	if (zone == -1 or zone == RangeId.WORLD) and is_instance_valid(open_world):
		open_world.reset_encounters()

func set_ai_active(value: bool) -> void:
	_ai_requested = value
	if not value:
		_foundry_live = false
		_tutorial_phase = 0
		for bot in enemies:
			bot.active = false
		for bot in tutorial_enemies:
			bot.active = false
		_exterior_phase = 0
		for bot in exterior_enemies:
			bot.active = false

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
	mats["ash"] = _tex("#766e60", "ceramic", Vector3(0.32, 0.32, 0.32), 0.98, 0.0, 0.28)
	mats["basalt"] = _tex("#49454a", "ceramic", Vector3(0.54, 0.54, 0.54), 0.94, 0.0, 0.42)
	mats["dust"] = _mat("#8c7868")
	mats["ember"] = _mat("#ff9e54", 0.60)

func _lighting() -> void:
	var settings := Environment.new()
	_atmosphere = settings
	settings.fog_enabled = false
	settings.fog_light_color = Color("#8e7a9f")
	settings.fog_light_energy = 0.73
	settings.fog_density = 0.00088
	settings.fog_sky_affect = 0.0
	settings.fog_aerial_perspective = 0.25
	settings.background_mode = Environment.BG_SKY
	var sky := Sky.new()
	var dusk := ProceduralSkyMaterial.new()
	dusk.sky_top_color = Color("#343a62")
	dusk.sky_horizon_color = Color("#ffbd8c")
	dusk.sky_curve = 0.22
	dusk.ground_horizon_color = Color("#ac8776")
	dusk.ground_bottom_color = Color("#524956")
	dusk.sun_angle_max = 19.0
	dusk.sun_curve = 0.17
	sky.sky_material = dusk
	_interior_sky = sky
	settings.sky = sky
	var material := ShaderMaterial.new()
	material.shader = BASIN_SKY_SHADER
	_basin_sky = Sky.new()
	_basin_sky.process_mode = Sky.PROCESS_MODE_QUALITY
	_basin_sky.radiance_size = Sky.RADIANCE_SIZE_64
	_basin_sky.sky_material = material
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
	lamp.distance_fade_enabled = true
	lamp.distance_fade_begin = maxf(20.0, reach * 1.2)
	lamp.distance_fade_length = 12.0
	_room_parent.add_child(lamp)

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
	_portal_wall("Entry bulkhead", 46.8, 13.10, 13.1, 6.7, "concrete")
	_portal_wall("Downrange backstop", 46.8, -52.10, 13.1, 6.7, "slate")

func _framing(dir: float, z: float) -> void:
	var x := dir * 22.87
	_blocking_dressing("Side support column", Vector3(0.53, 8.92, 0.68), Vector3(x, 4.46, z), "foundation")
	_blocking_dressing("Column foot", Vector3(0.57, 0.44, 0.90), Vector3(x - dir * 0.05, 0.22, z), "dark")
	_blocking_dressing("Column housing", Vector3(0.32, 1.34, 0.70), Vector3(x - dir * 0.30, 2.50, z), "rail")
	_trim(Vector3(0.33, 0.08, 0.72), Vector3(x - dir * 0.31, 3.11, z), "orange")
	_beam(Vector3(x, 8.50, z), Vector3(dir * 19.5, 10.9, z), 0.54, "foundation")
	_beam(Vector3(x - dir * 0.30, 8.58, z - 0.38), Vector3(dir * 19.5, 10.91, z - 0.38), 0.065, "rail")

func _spawn_dispatch() -> void:
	# Small, furnished side bays frame the view without obstructing the spawn,
	# slide lane or rear shutter. Floor graphics sit above the original collider.
	_trim(Vector3(16.0, 0.015, 12.2), Vector3(0, -0.026, 7.20), "foundation")
	for dir: float in [-1.0, 1.0]:
		_trim(Vector3(0.105, 0.019, 12.0), Vector3(dir * 3.15, -0.017, 7.24), "mint")
		for j in 7:
			_trim(Vector3(0.10, 0.020, 0.56), Vector3(dir * 3.45, -0.016, 2.30 + j * 1.46), "rail")
			_trim(Vector3(0.59, 0.022, 0.085), Vector3(dir * 2.43, -0.014, 2.30 + j * 1.46), "slate")
		var bx := dir * 17.0
		_solid("Dispatch bay equipment wall", Vector3(7.20, 3.75, 0.35), Vector3(bx, 1.83, 5.9), "slate")
		_trim(Vector3(7.26, 0.12, 0.51), Vector3(bx, 3.73, 5.89), "rail")
		for j in 5:
			var hatch_x := bx + (j - 2.0) * 1.31
			_trim(Vector3(1.15, 1.28, 0.13), Vector3(hatch_x, 1.10, 6.10), "shell")
			_trim(Vector3(0.71, 0.073, 0.06), Vector3(hatch_x, 1.39, 6.19), "dark")
			_trim(Vector3(0.12, 0.049, 0.06), Vector3(hatch_x + 0.30, 1.33, 6.21), "mint" if j % 2 == 0 else "orange")
		_trim(Vector3(5.80, 1.13, 0.08), Vector3(bx, 2.55, 6.12), "dark")
		_label("LOADOUT SERVICE   /   01" if dir < 0.0 else "SURVEY OPERATIONS   /   02", Vector3(bx, 2.77, 6.18), "#defff4", 36, 0.009)
		_label("TRAINING AND CALIBRATION" if dir < 0.0 else "ASHFALL BASIN FIELD OFFICE", Vector3(bx, 2.37, 6.18), "#97d3cd", 23, 0.009)
		var tips := ["01  SHOTGUN / BREACH", "02  AUTOMATIC / SUPPRESS", "04  RIFLE / LINE SHOTS"]
		var intel := ["VITREOUS FLATS", "SPOREFIELDS", "RINGED MOON OVERWATCH"]
		for j in 3:
			var tx := bx + (j - 1.0) * 1.84
			_trim(Vector3(1.71, 0.41, 0.06), Vector3(tx, 1.90, 6.13), "dark")
			_label(tips[j] if dir < 0.0 else intel[j], Vector3(tx, 1.90, 6.17), "#e9f6ff", 15, 0.0044)
		for end: float in [-1.0, 1.0]:
			_solid("Bench support", Vector3(0.24, 0.47, 0.57), Vector3(bx + end * 2.18, 0.21, 9.64), "dark")
		_solid("Ready-room bench", Vector3(5.0, 0.16, 0.72), Vector3(bx, 0.48, 9.64), "slate")
		_blocking_dressing("Bench seat pad", Vector3(4.97, 0.04, 0.68), Vector3(bx, 0.565, 9.64), "orange_paint" if dir > 0 else "teal_paint")
		_trim(Vector3(6.78, 0.08, 0.17), Vector3(bx, 3.28, 6.23), "mint" if dir < 0.0 else "ember")
		_omni(Vector3(bx, 4.95, 7.8), Color("#abebec") if dir < 0.0 else Color("#ffcb9d"), 0.42, 8.8)
	_blocking_dressing("Dispatch overhead sign", Vector3(11.2, 1.73, 0.23), Vector3(0, 5.15, 2.65), "dark")
	_trim(Vector3(11.3, 0.07, 0.34), Vector3(0, 6.05, 2.65), "mint")
	_label("PRESSURE HALL  /  DISPATCH", Vector3(0, 5.43, 2.79), "#e7fff7", 63, 0.011)
	_label("TARGET LANES   •   TRAINING LAB   •   ASHFALL BASIN", Vector3(0, 4.85, 2.79), "#a4d9d8", 28, 0.010)

func _course() -> void:
	# Keep the proven route and colliders near spawn, then extend into a deeper two-lane back range.
	for x: float in [-12.0, -7.30]:
		_solid("Vault block", Vector3(2.8, 0.82, 3.3), Vector3(x, 0.41, 4.2), "slate")
		_blocking_dressing("Vault block cap", Vector3(2.84, 0.07, 3.32), Vector3(x, 0.84, 4.2), "rail")
	_solid("Raised firing deck", Vector3(4.4, 2.1, 10.7), Vector3(-11.20, 1.05, -10.7), "foundation")
	_blocking_dressing("Raised firing deck cap", Vector3(4.42, 0.065, 10.73), Vector3(-11.20, 2.11, -10.7), "rail")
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

func _portal_wall(label_text: String, width: float, z: float, aperture: float, height: float, material: String) -> void:
	var side_width := (width - aperture) * 0.5
	for side: float in [-1.0, 1.0]:
		_solid(label_text + " wing", Vector3(side_width, ROOF_UNDERSIDE, 0.88), Vector3(side * (aperture * 0.5 + side_width * 0.5), ROOF_UNDERSIDE * 0.5, z), material, Vector3.ZERO, false)
	_solid(label_text + " lintel", Vector3(aperture, ROOF_UNDERSIDE - height, 0.88), Vector3(0, (ROOF_UNDERSIDE + height) * 0.5, z), material, Vector3.ZERO, false)

func _gate_facade(z: float, far_end: bool) -> void:
	for x: float in [-18.8, -8.4, 8.4, 18.8]:
		_blocking_dressing("Bulkhead pilaster", Vector3(2.10, 7.58, 0.60), Vector3(x, 4.18, z), "foundation")
		_blocking_dressing("Bulkhead pilaster face", Vector3(1.09, 6.4, 0.66), Vector3(x, 4.13, z + 0.24), "shell")
		_trim(Vector3(0.13, 4.50, 0.70), Vector3(x, 4.75, z + 0.28), "mint")
	var front := 1.0 if far_end else -1.0
	var face_z := z + 0.40 * front
	for x: float in [-6.89, 6.89]:
		_blocking_dressing("Shutter jamb", Vector3(0.63, 7.72, 0.88), Vector3(x, 3.83, face_z), "dark")
		_trim(Vector3(0.22, 6.19, 0.040), Vector3(x, 3.46, face_z + 0.46 * front), "orange")
	_blocking_dressing("Shutter frame lintel", Vector3(14.45, 0.60, 0.88), Vector3(0, 7.35, face_z), "dark")
	_trim(Vector3(13.55, 0.12, 0.045), Vector3(0, 7.21, face_z + 0.47 * front), "mint")
	var door := AnimatableBody3D.new()
	door.name = "Precision shutter" if far_end else "Entry shutter"
	door.collision_layer = 1
	door.collision_mask = 0
	door.position = Vector3(0, 3.41, face_z + 0.08 * front)
	var door_shape := BoxShape3D.new()
	door_shape.size = Vector3(13.50, 6.96, 0.44)
	var collider := CollisionShape3D.new()
	collider.shape = door_shape
	door.add_child(collider)
	add_child(door, true)
	_door_mesh(door, door_shape.size, Vector3.ZERO, "slate")
	for j in 13:
		_door_mesh(door, Vector3(13.34, 0.039, 0.464), Vector3(0, -2.91 + j * 0.485, 0), "dark")
	for x: float in [-6.39, 6.39]:
		_door_mesh(door, Vector3(0.10, 6.41, 0.48), Vector3(x, 0, 0), "orange_paint")
	_door_mesh(door, Vector3(13.33, 0.15, 0.47), Vector3(0, -3.40, 0), "foundation")
	var lift := LiftDoor.new()
	lift.body = door
	lift.closed_y = door.position.y
	_doors.append(lift)
	if far_end:
		tutorial_door = door
		var headline := _label("CRACKSHOT", Vector3(0, 5.08, face_z + 0.56), "#defff3", 112, 0.015)
		var sub := _label("PRESSURE HALL  /  01", Vector3(0, 3.76, face_z + 0.57), "#a6bfc0", 38, 0.012)
		headline.reparent(door)
		sub.reparent(door)
		_label("LONG RANGE BANK  /  177 FT", Vector3(0, 8.45, face_z + 0.47), "#ffd599", 40, 0.012)
		_label("TRAINING LAB  /  APPROACH TO OPEN", Vector3(0, 7.84, face_z + 0.50), "#dcfff0", 28, 0.010)
	else:
		foundry_door = door
		_label("SENTRY FOUNDRY  /  APPROACH TO OPEN", Vector3(0, 7.84, face_z - 0.50), "#ffdab6", 32, 0.012).rotation.y = PI

func _door_mesh(body: Node3D, size: Vector3, at: Vector3, material: String) -> void:
	var node := MeshInstance3D.new()
	var box := BoxMesh.new()
	box.size = size
	node.mesh = box
	node.material_override = mats[material]
	node.position = at
	body.add_child(node)

func _connectors() -> void:
	for spec: Vector3 in [Vector3(13.90, 4.65, 0), Vector3(-52.92, 4.53, 0)]:
		_solid("Garage joined threshold", Vector3(13.36, 0.36, spec.y), Vector3(0, -0.22, spec.x), "floor_alt")
		_solid("Garage pass ceiling", Vector3(13.64, 0.42, spec.y), Vector3(0, 6.92, spec.x), "foundation")
		for dir: float in [-1.0, 1.0]:
			_solid("Garage pass lane wall", Vector3(0.46, 6.78, spec.y), Vector3(dir * 6.72, 3.36, spec.x), "foundation")
			_trim(Vector3(0.12, 0.21, spec.y - 0.12), Vector3(dir * 6.43, 2.64, spec.x), "mint")
			for x in 8:
				_trim(Vector3(0.28, 0.022, 0.23), Vector3(dir * (3.83 + x * 0.33), -0.023, spec.x), "slip", Vector3(0, -0.6, 0))
		_omni(Vector3(0, 4.8, spec.x), Color("#d2ffe9"), 0.75, 8.3)

func _stencils() -> void:
	_label("01  /  ELEVATION", Vector3(-11.2, 2.66, 0.46), "#e4d5fc", 29, 0.008)
	_label("NEAR  /  26 FT", Vector3(-3.65, 2.12, 0.10), "#ffd3b6", 24, 0.009)
	_label("MID  /  52 FT", Vector3(4.25, 2.39, -7.49), "#c1fff0", 26, 0.010)
	_label("PRECISION  /  105 FT", Vector3(0, 3.32, -24.5), "#ffdfac", 30, 0.011)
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

func _tutorial() -> void:
	const START := -54.35
	const END := TUTORIAL_END_Z
	var length := START - END + 0.12
	var middle := (START + END) * 0.5
	_solid("Training lab foundation", Vector3(14.16, 0.36, length), Vector3(0, -0.22, middle), "floor_alt")
	_solid("Training lab roof", Vector3(14.18, 0.36, length), Vector3(0, 6.75, middle), "dark", Vector3.ZERO, false)
	for side: float in [-1.0, 1.0]:
		_solid("Training lab side shell", Vector3(0.48, 6.63, length), Vector3(side * 6.94, 3.29, middle), "concrete")
		_trim(Vector3(0.15, 0.13, length - 0.10), Vector3(side * 6.66, 0.48, middle), "mint")
		_trim(Vector3(0.081, 0.019, length - 0.15), Vector3(side * 2.05, -0.020, middle), "mint")
	for z: float in [-56.8, -63.2, -70.3, -78.2, -85.9, -93.4, -102.3, -110.9, -120.4, -130.0]:
		_trim(Vector3(13.30, 0.23, 0.46), Vector3(0, 6.40, z), "foundation")
		_trim(Vector3(4.15, 0.043, 0.30), Vector3(0, 6.243, z), "lum")
		_omni(Vector3(0, 5.58, z), Color("#b8ecff"), 0.57, 10.0)
	_label("PRESSURE HALL  /  EXIT", Vector3(0, 5.70, -54.59), "#dbf8ec", 32, 0.010).rotation.y = PI
	_label("TRAINING LAB  /  03", Vector3(0, 4.24, -56.55), "#def8ee", 57, 0.012)
	_label("FIVE DRILLS  /  BASICS TO LIVE FIRE", Vector3(0, 3.50, -56.53), "#ffc78e", 25, 0.010)
	_tutorial_board("01  /  MOVE", "WASD  MOVE    SHIFT  SPRINT    Q  DASH
SPACE  JUMP AGAIN IN AIR
CTRL  CROUCH OR SLIDE WHILE RUNNING", -61.55, -4.45, "violet")
	_tutorial_board("02  /  SHOOT", "LEFT MOUSE  FIRE    RIGHT MOUSE  AIM
R  RELOAD    1-4  CHANGE WEAPON", -69.30, 4.35, "mint")
	_tutorial_board("03  /  BREACH", "HOLD G  PREVIEW    RELEASE G  THROW
DOUBLE TAP G  ROLL    TAB  SUPER
BLAST THE ORANGE PANEL, THEN SLIDE THROUGH", -78.02, -4.32, "orange")
	_solid("Tutorial jump block", Vector3(3.16, 0.89, 1.13), Vector3(0, 0.405, -62.10), "slate")
	_trim(Vector3(3.0, 0.065, 1.05), Vector3(0, 0.86, -62.1), "violet")
	_solid("Tutorial slide lintel", Vector3(3.85, 0.49, 1.36), Vector3(0, 1.335, -65.65), "slate")
	for x: float in [-2.10, 2.10]:
		_solid("Tutorial slide foot", Vector3(0.36, 1.57, 1.38), Vector3(x, 0.745, -65.65), "slate")
		_trim(Vector3(0.24, 0.15, 1.40), Vector3(x, 1.42, -65.65), "violet")
	_plate(Vector3(-2.9, 1.26, -72.13), Color("#5affdf"), 65.0, -0.04, true)
	_plate(Vector3(-4.75, 1.49, -73.7), Color("#67ebf3"), 82.0, -0.04, true)
	_cover(Vector3(1.78, 0.79, 1.36), Vector3(-4.89, 0.36, -70.60), "mint")
	_breakaway(Vector3(2.70, 1.79, 0.19), Vector3(0, 0.855, -81.54))
	for side: float in [-1.0, 1.0]:
		_solid("Training breach jamb", Vector3(0.26, 2.14, 0.31), Vector3(side * 1.48, 1.03, -81.54), "slate")
		_trim(Vector3(0.10, 1.51, 0.033), Vector3(side * 1.48, 1.00, -81.36), "orange")
	_solid("Training breach lintel", Vector3(3.23, 0.24, 0.41), Vector3(0, 1.88, -81.54), "dark")
	_tutorial_board("04  /  LIVE SCOUT", "PEEK PAST THE BAFFLE
BREAK LINE OF SIGHT TO STOP INCOMING FIRE", -87.25, -4.46, "orange")
	_tutorial_board("05  /  COVER DRILL", "USE THE COVER TO ISOLATE A DUMMY
SHOOT, RELOAD IN COVER, THEN REPOSITION\nF  FINISHER    5 KILLS CHARGE E SHIELD", -108.35, 4.36, "mint")
	# A physical dogleg keeps the first three drills safe, including jumps.
	_tutorial_baffle("Scout outer safety baffle", -3.0, -89.5, "orange")
	_tutorial_baffle("Scout inner safety baffle", 3.0, -94.3, "orange")
	_tutorial_baffle("Squad safety baffle", -3.0, -111.0, "mint")
	for at: Vector3 in [Vector3(2.62, 0.95, -100.2), Vector3(-0.15, 0.64, -105.55),
			Vector3(-3.84, 0.96, -116.5), Vector3(2.74, 0.88, -119.2),
			Vector3(0.0, 0.84, -123.75), Vector3(-3.86, 0.62, -127.4), Vector3(4.22, 0.82, -126.8)]:
		_cover(Vector3(2.16, at.y * 2.0, 1.56), at, "orange" if at.z > -110.0 else "mint")
	for x: float in [-4.45, 4.45]:
		_trim(Vector3(0.12, 0.022, 34.0), Vector3(x, -0.020, -113.5), "orange_paint")
	_label("LIVE FIRE  /  COVER BAY", Vector3(0, 4.65, -113.3), "#ffcc97", 40, 0.013)
	_spawn_tutorial_robot(Vector3(-3.55, 0.07, -101.25), 80, 5.0, -108.45, -95.9, 12.7)
	_spawn_tutorial_robot(Vector3(-4.42, 0.07, -120.7), 80, 5.0, -130.0, -113.0, 14.2)
	_spawn_tutorial_robot(Vector3(4.7, 0.07, -122.9), 105, 6.0, -130.6, -113.0, 15.2)
	_spawn_tutorial_robot(Vector3(-4.32, 0.07, -130.6), 115, 6.0, -132.0, -117.0, 15.2)
	_spawn_tutorial_robot(Vector3(3.45, 0.07, -131.2), 145, 7.0, -132.0, -117.0, 15.5)
	_exit_shutter(END)

func _exit_shutter(z: float) -> void:
	# Real wing/lintel collision around this aperture; nothing invisible behind it.
	for x: float in [-5.91, 5.91]:
		_solid("Exit wall wing", Vector3(2.31, 6.68, 0.62), Vector3(x, 3.30, z), "foundation")
	_solid("Exit bulkhead lintel", Vector3(9.51, 2.24, 0.62), Vector3(0, 5.53, z), "foundation")
	exterior_door = AnimatableBody3D.new()
	exterior_door.name = "Exterior garage shutter"
	exterior_door.collision_layer = 1
	exterior_door.collision_mask = 0
	exterior_door.position = Vector3(0, 2.20, z + 0.50)
	var collider := CollisionShape3D.new()
	var shape := BoxShape3D.new()
	shape.size = Vector3(9.53, 4.50, 0.44)
	collider.shape = shape
	exterior_door.add_child(collider)
	add_child(exterior_door)
	_door_mesh(exterior_door, shape.size, Vector3.ZERO, "slate")
	for j in 8:
		_door_mesh(exterior_door, Vector3(9.47, 0.047, 0.452), Vector3(0, -1.96 + j * 0.54, 0), "dark")
	for x: float in [-4.94, 4.94]:
		_solid("Exterior shutter jamb", Vector3(0.38, 4.87, 0.62), Vector3(x, 2.4, z + 0.50), "dark")
		_trim(Vector3(0.13, 4.16, 0.041), Vector3(x, 2.10, z + 0.83), "orange")
	var lift := LiftDoor.new()
	lift.body = exterior_door
	lift.closed_y = exterior_door.position.y
	_doors.append(lift)
	_label("FACILITY EXIT", Vector3(0, 5.13, z + 0.80), "#e2fff5", 48, 0.012)
	_label("ASHFALL YARD  /  APPROACH TO OPEN", Vector3(0, 4.65, z + 0.79), "#ffbc8d", 28, 0.010)
	_label("TRAINING LAB  /  RETURN", Vector3(0, 5.13, z - 0.38), "#e2fff5", 38, 0.011).rotation.y = PI

func _exterior() -> void:
	const START := -135.05
	const FINISH := EXTERIOR_END_Z
	var length := START - FINISH
	var center := (START + FINISH) * 0.5
	_solid("Exit apron seamless floor", Vector3(14.15, 0.36, 7.05), Vector3(0, -0.22, -137.30), "floor_alt")
	_solid("Ashfall terrain", Vector3(48.0, 0.54, length + 0.80), Vector3(0, -0.31, center + 0.40), "ash")
	for side: float in [-1.0, 1.0]:
		_solid("Facility exterior retaining face", Vector3(15.68, 7.2, 0.82), Vector3(side * 14.82, 3.54, START), "basalt")
		_solid("Yard perimeter sound rock", Vector3(1.92, 8.8, length), Vector3(side * 22.35, 4.30, center), "basalt", Vector3.ZERO, false)
		for i in 10:
			var z := START - 2.85 - 5.6 * i
			var rise := 6.5 + 8.4 * absf(sin(i * 2.63 + side))
			var x := side * (20.35 + 1.25 * absf(cos(i * 2.36)))
			# Much of a boundary outcrop extends into the walkable area; use
			# its actual tapered geometry rather than only the retaining wall.
			_outcrop(Vector3(x, rise * 0.5 - 0.08, z), 2.55 + 0.6 * sin(i * 3.77), rise, 1.26, i * 1.11, true)
		for i in 22:
			var z := START - 3.2 - i * 2.36
			var x := side * (6.4 + 9.9 * absf(sin(i * 3.17 + side)))
			_trim(Vector3(0.11 + 0.02 * i, 0.014, 0.62 + 1.8 * absf(cos(i + side))), Vector3(x, -0.023, z), "dust", Vector3(0, 0.62 + 0.12 * i, 0))
	_trim(Vector3(9.4, 0.018, 0.24), Vector3(0, -0.025, -139.15), "ember")
	_label("ASHFALL YARD", Vector3(0, 4.30, -141.1), "#ffe1b3", 56, 0.013)
	_label("EXTERIOR  /  REMNANTS ACTIVE", Vector3(0, 3.52, -141.08), "#ffbb81", 27, 0.011)
	# Authored split lanes: outcrops block both motion and the remnants' sight.
	for spec: Vector4 in [Vector4(-5.4, -145.3, 2.44, 2.75), Vector4(4.1, -150.30, 1.86, 2.28),
			Vector4(-11.25, -155.4, 2.75, 3.32), Vector4(11.8, -152.65, 2.05, 3.0),
			Vector4(0, -159.35, 2.94, 3.12), Vector4(-5.45, -166.4, 2.20, 2.8),
			Vector4(7.5, -171.3, 2.75, 3.55), Vector4(-10.2, -173.6, 2.55, 2.6),
			Vector4(-3.7, -179.8, 2.25, 2.36), Vector4(4.8, -183.35, 2.6, 3.03),
			Vector4(15.1, -179.13, 2.34, 3.81), Vector4(-16.8, -184.29, 2.05, 2.73)]:
		_outcrop(Vector3(spec.x, spec.w * 0.5 - 0.08, spec.y), spec.z, spec.w, 0.71, spec.y, true)
	# A fallen freestanding girder is optional low cover, not a choke point.
	_solid("Fallen exterior barrier", Vector3(5.58, 1.16, 0.90), Vector3(-1.95, 0.53, -170.9), "slate", Vector3(0, -0.54, 0.14))
	_trim(Vector3(5.48, 0.045, 0.65), Vector3(-1.95, 1.11, -170.9), "ember", Vector3(0, -0.54, 0.14))
	_omni(Vector3(-6.8, 5.5, -147.8), Color("#ffbe89"), 0.53, 22.0)
	_omni(Vector3(6.8, 7.0, -173.8), Color("#fcb182"), 0.70, 23.0)
	# The exit apron links to the central airborne dispatch station.
	for x: float in [-8.0, 8.0]:
		_solid("Basin gate column", Vector3(0.82, 5.3, 0.9), Vector3(x, 2.61, FINISH + 1.30), "slate")
		_trim(Vector3(0.29, 2.55, 0.037), Vector3(x, 3.02, FINISH + 1.77), "ember")
	_solid("Basin gate header", Vector3(16.82, 0.78, 0.29), Vector3(0, 5.19, FINISH + 1.30), "dark")
	_label("ASHFALL BASIN", Vector3(0, 5.23, FINISH + 1.47), "#ffe7bf", 53, 0.013)
	_label("TRANSFER  /  MERIDIAN EXCHANGE", Vector3(0, 4.53, FINISH + 1.49), "#ffb985", 28, 0.011)
	for side: float in [-1.0, 1.0]:
		_trim(Vector3(0.17, 0.022, 5.0), Vector3(side * 5.5, -0.020, FINISH + 3.70), "ember")
	_spawn_remnant(Vector3(0.0, 0.07, -148.2), 110, 7.0, -156.0, -142.7)
	_spawn_remnant(Vector3(-8.4, 0.07, -153.5), 115, 7.0, -158.8, -142.7)
	_spawn_remnant(Vector3(-8.6, 0.07, -169.6), 125, 7.0, -187.0, -162.8)
	_spawn_remnant(Vector3(8.55, 0.07, -168.05), 130, 7.0, -187.0, -162.8)
	_spawn_remnant(Vector3(2.23, 0.07, -179.25), 155, 8.0, -188.5, -167.9)
	_spawn_remnant(Vector3(-9.2, 0.07, -183.45), 155, 8.0, -188.5, -167.9)

func _outcrop(at: Vector3, radius: float, height: float, taper: float, yaw: float, solid: bool) -> void:
	var mesh := CylinderMesh.new()
	mesh.radial_segments = 5
	mesh.rings = 1
	mesh.bottom_radius = radius
	mesh.top_radius = radius * taper * 0.58
	mesh.height = height
	var parent: Node3D = self
	if solid:
		var rock := StaticBody3D.new()
		rock.name = "Basalt cover"
		rock.position = at
		rock.rotation = Vector3(0, yaw, 0.07)
		var hit := CollisionShape3D.new()
		hit.shape = mesh.create_convex_shape()
		rock.add_child(hit)
		add_child(rock, true)
		parent = rock
	var visual := MeshInstance3D.new()
	visual.mesh = mesh
	visual.material_override = mats["basalt"]
	if not solid:
		visual.position = at
		visual.rotation = Vector3(0, yaw, 0.12)
		visual.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	parent.add_child(visual)

func _spawn_remnant(at: Vector3, hp: float, hit: float, min_z: float, max_z: float) -> void:
	var body = Guard.new()
	body.name = "AshRemnant_%02d" % (exterior_enemies.size() + 1)
	body.position = at
	body.exterior_creature = true
	body.max_health = hp
	body.attack_damage = hit
	body.arena_min_z = min_z
	body.arena_max_z = max_z
	body.notice_radius = 17.5
	body.spawn_delay = 0.70 + exterior_enemies.size() * 0.22
	body.attack_repeat_delay = 2.66 + exterior_enemies.size() * 0.16
	add_child(body)
	body.active = false
	body.defeated.connect(func(): enemy_down.emit())
	exterior_enemies.append(body)

func _tutorial_baffle(name_text: String, x: float, z: float, hue: String) -> void:
	_solid(name_text, Vector3(7.56, 6.62, 0.54), Vector3(x, 3.27, z), "foundation")
	var edge := x - signf(x) * 3.68
	_trim(Vector3(0.19, 5.78, 0.57), Vector3(edge, 2.96, z), hue)
	_trim(Vector3(7.32, 0.08, 0.57), Vector3(x, 3.78, z), hue)

func _spawn_tutorial_robot(at: Vector3, hp: float, hit: float, min_z: float, max_z: float, reach: float) -> void:
	var bot = Guard.new()
	bot.name = "TrainingRobot_%02d" % (tutorial_enemies.size() + 1)
	bot.position = at
	bot.max_health = hp
	bot.attack_damage = hit
	bot.arena_min_z = min_z
	bot.arena_max_z = max_z
	bot.notice_radius = reach
	bot.spawn_delay = 0.58 + tutorial_enemies.size() * 0.22
	bot.attack_repeat_delay = 2.87 + tutorial_enemies.size() * 0.18
	add_child(bot)
	bot.active = false
	bot.defeated.connect(func(): enemy_down.emit())
	tutorial_enemies.append(bot)

func _tutorial_board(title: String, instructions: String, z: float, x: float, hue: String) -> void:
	_blocking_dressing("Tutorial instruction board", Vector3(4.02, 1.53, 0.18), Vector3(x, 2.25, z), "dark")
	_trim(Vector3(3.93, 0.056, 0.043), Vector3(x, 2.99, z + 0.108), hue)
	_label(title, Vector3(x, 2.67, z + 0.115), "#ffd4a2", 30, 0.009)
	_label(instructions, Vector3(x, 2.05, z + 0.116), "#e0fbf0", 19, 0.008)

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
	_portal_wall("Foundry entry wall", WIDTH, 13.0, 13.1, 6.7, "foundation")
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
	_label("PRESSURE HALL  /  EXIT", Vector3(0, 5.70, 12.45), "#dbf8ec", 32, 0.010).rotation.y = PI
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
	bot.arena_min_z = 16.5
	_room_parent.add_child(bot)
	bot.active = false
	bot.defeated.connect(func(): enemy_down.emit())
	enemies.append(bot)
	enemy_count = enemies.size()
	if not is_instance_valid(enemy):
		enemy = bot

func _plate(at: Vector3, color: Color, hp: float, support_y := -0.04, tutorial := false) -> void:
	var item = Prop.new()
	item.name = "Impact plate"
	item.position = at
	_room_parent.add_child(item)
	item.setup(Vector3(0.76, 0.80, 0.16), mats["dark"], color, false, hp, support_y)
	item.disabled.connect(func(): target_down.emit())
	if tutorial:
		tutorial_targets.append(item)
	else:
		targets.append(item)
		target_count += 1

func _breakaway(size: Vector3, at: Vector3) -> void:
	var panel = Prop.new()
	panel.name = "Breakaway panel"
	panel.position = at
	_room_parent.add_child(panel)
	panel.setup(size, mats["slate"], Color("#ffa24c"), true, 46.0)
	panel.breach_changed.connect(func(): wall_opened.emit())
	barriers.append(panel)

func _cover(size: Vector3, at: Vector3, accent: String) -> void:
	_solid("Reinforced cargo cube", size, at, "foundation")
	var front := at.z + size.z * 0.5
	_blocking_dressing("Cargo cube lid", Vector3(size.x + 0.035, 0.047, size.z + 0.033), at + Vector3.UP * (size.y / 2.0), "rail")
	# Seat the face flush with the case instead of leaving a narrow gap
	# between decorative collision and the actual cargo cover.
	_blocking_dressing("Cargo console face", Vector3(size.x * 0.75, size.y * 0.54, 0.045), Vector3(at.x, at.y, front + 0.018), "shell")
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
	_room_parent.add_child(body, true)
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
	batches[material].append(_room_transform * at)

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
	_room_parent.add_child(sign)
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
