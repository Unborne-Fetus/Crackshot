extends Node3D

const Prop = preload("res://scripts/arena_prop.gd")
const Guard = preload("res://scripts/enemy.gd")

signal target_down
signal enemy_down
signal wall_opened

var spawn_point := Vector3(0.0, 0.08, 8.0)
var built := false
var enemy
var target_count := 0
var targets: Array[StaticBody3D] = []
var barriers: Array[StaticBody3D] = []
var mats: Dictionary = {}

func build() -> void:
	if built:
		return
	built = true
	_materials()
	_lighting()
	_architecture()
	_dressing()
	_targets()
	_arena_enemy()

func reset_arena() -> void:
	for plate in targets:
		plate.call("restore")
	for barrier in barriers:
		barrier.call("restore")
	if is_instance_valid(enemy):
		enemy.call("reset_enemy")

func set_ai_active(value: bool) -> void:
	if is_instance_valid(enemy):
		enemy.set("active", value)

func _materials() -> void:
	mats["foundation"] = _mat(Color("#283744"))
	mats["floor"] = _mat(Color("#435666"))
	mats["floor_alt"] = _mat(Color("#3d4e5d"))
	mats["concrete"] = _mat(Color("#5e7480"))
	mats["slate"] = _mat(Color("#1f3340"))
	mats["rail"] = _mat(Color("#8298a1"), 0.0, 0.55)
	mats["orange"] = _mat(Color("#ff8264"), 0.52)
	mats["mint"] = _mat(Color("#5affe1"), 0.66)
	mats["lum"] = _mat(Color("#bdebe9"), 0.75)
	mats["slip"] = _mat(Color("#d7aa59"), 0.12)
	mats["dark"] = _mat(Color("#17242b"))
	mats["violet"] = _mat(Color("#a68dff"), 0.45)

func _lighting() -> void:
	var settings := Environment.new()
	settings.background_mode = Environment.BG_COLOR
	settings.background_color = Color("#223247")
	settings.ambient_light_source = Environment.AMBIENT_SOURCE_COLOR
	settings.ambient_light_color = Color("#afc1d6")
	settings.ambient_light_energy = 0.76
	var world_env := WorldEnvironment.new()
	world_env.environment = settings
	add_child(world_env)
	var sun := DirectionalLight3D.new()
	sun.rotation_degrees = Vector3(-53, -34, 0)
	sun.light_color = Color("#d7ebff")
	sun.light_energy = 1.10
	sun.shadow_enabled = false
	add_child(sun)
	var fill := DirectionalLight3D.new()
	fill.rotation_degrees = Vector3(-25, 143, 0)
	fill.light_color = Color("#ffe2c0")
	fill.light_energy = 0.24
	add_child(fill)

func _architecture() -> void:
	_solid("Foundation", Vector3(36, 0.36, 39), Vector3(0, -0.22, -8.0), "foundation")
	for i in 9:
		var x := -16.0 + 4.0 * i
		for j in 9:
			var z := -25.5 + 4.25 * j
			_trim(Vector3(3.91, 0.035, 4.16), Vector3(x, -0.025, z), "floor" if (i + j) % 2 == 0 else "floor_alt")
	for x in [-17.45, 17.45]:
		_solid("Side wall", Vector3(0.85, 7, 38), Vector3(x, 3.50, -8.0), "concrete")
		_trim(Vector3(0.88, 0.395, 37.7), Vector3(x, 1.55, -8.0), "slate")
		_trim(Vector3(0.905, 0.040, 37.7), Vector3(x, 1.75, -8.0), "mint")
		for z in [-24.0,-17.0,-10.0,-3.0,4.0,10.5]:
			var wall_side := -1.0 if x > 0 else 1.0
			_trim(Vector3(0.24, 5.10, 1.44), Vector3(x + wall_side * 0.54, 2.75, z), "foundation")
			_trim(Vector3(0.25, 0.70, 1.25), Vector3(x + wall_side * 0.59, 3.72, z), "rail")
	_solid("Back wall", Vector3(35, 6.0, 0.8), Vector3(0, 3.0, 11.2), "concrete")
	_solid("Downrange backstop", Vector3(35, 7.0, 0.9), Vector3(0, 3.50, -27.0), "slate")
	_trim(Vector3(34.5, 0.090, 0.1), Vector3(0, 4.28, -26.48), "mint")
	_trim(Vector3(34.5, 0.66, 0.1), Vector3(0, 0.33, -26.49), "dark")
	for ix in 11:
		_trim(Vector3(0.83, 5.25, 0.13), Vector3(ix * 3.0 - 15.0, 3.4, -26.51), "foundation")
		var col := "orange" if ix % 2 == 0 else "mint"
		_trim(Vector3(0.22, 1.6, 0.15), Vector3(ix * 3.0 - 15.0, 3.2, -26.42), col)

	for x in [-12.0, -7.30]:
		_solid("Mantle block", Vector3(2.8, 0.82, 3.3), Vector3(x, 0.41, 4.2), "slate")
		_trim(Vector3(2.84, 0.07, 3.32), Vector3(x, 0.84, 4.2), "rail")
	_solid("Side platform", Vector3(4.4, 2.1, 10.7), Vector3(-11.20, 1.05, -10.7), "foundation")
	_trim(Vector3(4.42, 0.065, 10.73), Vector3(-11.20, 2.11, -10.7), "rail")
	_solid("Platform ramp", Vector3(3.2, 0.19, 6.4), Vector3(-11.20, 1.01, -2.48), "floor", Vector3(0.334, 0, 0))
	_trim(Vector3(0.06, 0.035, 6.38), Vector3(-12.72, 1.123, -2.52), "mint", Vector3(0.334, 0, 0))
	_trim(Vector3(0.06, 0.035, 6.38), Vector3(-9.68, 1.123, -2.52), "mint", Vector3(0.334, 0, 0))
	_solid("Backstep block", Vector3(4.4, 0.96, 2.0), Vector3(-11.2, 0.48, -17.02), "slate")
	_solid("Side return block", Vector3(4.4, 0.48, 1.35), Vector3(-11.2, 0.24, -18.66), "foundation")

	for x in [5.0, 8.1]:
		_solid("Slide gate post", Vector3(0.31, 2.0, 1.25), Vector3(x, 1.0, 1.2), "foundation")
		_trim(Vector3(0.045, 1.75, 1.29), Vector3(x, 1.0, 1.2), "mint")
	_solid("Slide gate roof", Vector3(3.4, 0.39, 1.27), Vector3(6.55, 1.285, 1.20), "foundation")
	_trim(Vector3(3.41, 0.05, 1.29), Vector3(6.55, 1.50, 1.20), "slip")
	_label("SLIDE LANE", Vector3(6.55, 1.25, 1.85), Color("#b9fdf2"), 21, 0.006)
	_cover(Vector3(3.2, 1.07, 1.37), Vector3(4.3, 0.535, -7.7), "orange")
	_cover(Vector3(1.75, 1.43, 2), Vector3(10.5, 0.715, -12.4), "mint")
	_cover(Vector3(3.0, 1.35, 1.35), Vector3(-4.7, 0.675, -14.5), "mint")
	_cover(Vector3(1.42, 0.79, 1.37), Vector3(1.9, 0.395, -19.8), "orange")
	_cover(Vector3(1.2, 0.68, 1.2), Vector3(-3.7, 0.34, 0.45), "violet")
	_breakaway(Vector3(2.7, 1.8, 0.20), Vector3(12.9, 0.90, -5.6))
	_solid("Breach frame", Vector3(0.31, 2.35, 0.26), Vector3(11.4, 1.175, -5.6), "slate")
	_solid("Breach frame", Vector3(0.31, 2.35, 0.26), Vector3(14.4, 1.175, -5.6), "slate")
	_label("BREACH", Vector3(12.9, 2.40, -5.4), Color("#ffbb91"), 25, 0.008)

func _dressing() -> void:
	for x in [-1.62, 1.62]:
		_trim(Vector3(0.046, 0.022, 29), Vector3(x, 0.012, -8.0), "mint")
	for x in [-7.0, 7.0]:
		for z in [6.0, 3.0, 0.0, -3.0, -6.0, -9.0, -12.0, -15.0, -18.0, -21.0, -24.0]:
			_trim(Vector3(0.070, 0.018, 1.4), Vector3(x, 0.011, z), "orange")
	for z in [5.0, -2.0, -10.0, -18.0, -24.0]:
		_trim(Vector3(34.0, 0.32, 0.53), Vector3(0, 5.45, z), "foundation")
		for x in [-12.0, -4.0, 4.0, 12.0]:
			_trim(Vector3(1.46, 0.060, 0.25), Vector3(x, 5.261, z), "lum")
	var label := _label("C R A C K S H O T", Vector3(0, 5.32, -26.44), Color("#c6fcfa"), 72, 0.010)
	label.outline_size = 3
	_label("A R M O R Y    /    T R I A L   0 1", Vector3(0, 4.73, -26.42), Color("#9bbfca"), 28, 0.008)
	_label("01  /  ELEVATED", Vector3(-11.2, 2.1, 0.42), Color("#b9fdf2"), 25, 0.008)
	_label("C L O S E", Vector3(-3.65, 2.03, 0.05), Color("#ffba9d"), 23, 0.008)
	_label("M I D   /   1 8", Vector3(4.25, 2.35, -7.5), Color("#bbfff7"), 24, 0.008)
	_label("F A R   /   3 2", Vector3(0, 3.0, -24.5), Color("#ffdba0"), 24, 0.010)

func _targets() -> void:
	_plate(Vector3(-4.35, 1.16, 0.02), Color("#ff8e67"), 52.0)
	_plate(Vector3(-2.79, 1.15, -1.15), Color("#ff8e67"), 52.0)
	_plate(Vector3(3.60, 1.73, -7.46), Color("#5affdf"), 90.0)
	_plate(Vector3(5.25, 1.68, -7.50), Color("#5affdf"), 90.0)
	_plate(Vector3(-11.15, 3.05, -10.72), Color("#a688ff"), 95.0)
	_plate(Vector3(-12.15, 3.04, -13.00), Color("#a688ff"), 95.0)
	_plate(Vector3(-0.50, 1.82, -24.40), Color("#ffca75"), 100.0)
	_plate(Vector3(0.95, 1.52, -24.88), Color("#ffca75"), 100.0)

func _arena_enemy() -> void:
	enemy = Guard.new()
	enemy.name = "Sentry"
	enemy.position = Vector3(7.0, 0.07, -10.7)
	add_child(enemy)
	enemy.defeated.connect(func(): enemy_down.emit())

func _plate(at: Vector3, color: Color, hp: float) -> void:
	var item = Prop.new()
	item.name = "Impact plate"
	item.position = at
	add_child(item)
	item.setup(Vector3(0.76, 0.80, 0.16), mats["dark"], color, false, hp)
	item.disabled.connect(func(): target_down.emit())
	targets.append(item)
	target_count += 1

func _breakaway(size: Vector3, at: Vector3) -> void:
	var panel = Prop.new()
	panel.name = "Breakaway panel"
	panel.position = at
	add_child(panel)
	panel.setup(size, mats["slate"], Color("#ffa24c"), true, 135.0)
	panel.disabled.connect(func(): wall_opened.emit())
	barriers.append(panel)

func _cover(size: Vector3, at: Vector3, accent: String) -> void:
	_solid("Reinforced cargo cube", size, at, "foundation")
	_trim(Vector3(size.x + 0.035, 0.047, size.z + 0.033), at + Vector3.UP * (size.y / 2.0), "rail")
	for x in [-0.36, 0.36]:
		_trim(Vector3(0.096, size.y * 0.81, size.z + 0.04), at + Vector3(size.x * x, 0, 0), "slate")
		_trim(Vector3(0.017, size.y * 0.69, size.z + 0.046), at + Vector3(size.x * x, 0, 0), accent)

func _solid(label_text: String, size: Vector3, at: Vector3, material: String, angles := Vector3.ZERO) -> StaticBody3D:
	var body := StaticBody3D.new()
	body.name = label_text
	body.position = at
	body.rotation = angles
	collider_mesh(body, size, mats[material])
	add_child(body)
	return body

func collider_mesh(body: StaticBody3D, size: Vector3, mat: Material) -> void:
	var collider := CollisionShape3D.new()
	var shape := BoxShape3D.new()
	shape.size = size
	collider.shape = shape
	body.add_child(collider)
	var visual := MeshInstance3D.new()
	var box := BoxMesh.new()
	box.size = size
	visual.mesh = box
	visual.material_override = mat
	body.add_child(visual)

func _trim(size: Vector3, at: Vector3, material: String, angles := Vector3.ZERO) -> MeshInstance3D:
	var visual := MeshInstance3D.new()
	var mesh := BoxMesh.new()
	mesh.size = size
	visual.mesh = mesh
	visual.material_override = mats[material]
	visual.position = at
	visual.rotation = angles
	add_child(visual)
	return visual

func _label(value: String, at: Vector3, color: Color, font: int, unit: float) -> Label3D:
	var sign := Label3D.new()
	sign.text = value
	sign.position = at
	sign.font_size = font
	sign.pixel_size = unit
	sign.modulate = color
	sign.outline_modulate = Color("#142737")
	sign.outline_size = 2
	add_child(sign)
	return sign

func _mat(color: Color, emission: float = 0.0, metal: float = 0.0) -> StandardMaterial3D:
	var mat := StandardMaterial3D.new()
	mat.albedo_color = color
	mat.roughness = 0.74
	mat.metallic = metal
	mat.emission_enabled = emission > 0.0
	mat.emission = color
	mat.emission_energy_multiplier = emission
	return mat
