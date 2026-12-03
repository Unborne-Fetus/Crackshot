extends Node3D
## The player owns one wall-clock special window, independent of the active gun.
## All rendering meshes and effects here are built from original shapes.

const SUPER_DURATION: float = 6.0
const GRENADE_COOLDOWN: float = 3.0
const FIRE_BUFFER_WINDOW: float = 0.14
const REST_POSE := Vector3(0.31, -0.25, -0.54)
const WEAPONS := [
	{"name": "Breakbeam Shotgun", "super": "CLOSE COLLAPSE", "detail": "Wider, heavier burst. Less range.", "capacity": 6, "reload": 0.88, "interval": 0.55, "damage": 10.0, "range": 19.0, "spread": 0.094, "pellets": 8, "auto": false, "accent": Color("#ffb36d")},
	{"name": "Gridline Automatic", "super": "NEEDLE STREAM", "detail": "Tighter and faster sustained fire. Less damage per shot.", "capacity": 30, "reload": 0.92, "interval": 0.105, "damage": 16.0, "range": 54.0, "spread": 0.029, "pellets": 1, "auto": true, "accent": Color("#64e9d0")},
	{"name": "Pivot Pistol", "super": "DOUBLE TAP", "detail": "Two quick bursts per trigger. Shorter effective range.", "capacity": 12, "reload": 0.63, "interval": 0.25, "damage": 31.0, "range": 42.0, "spread": 0.012, "pellets": 1, "auto": false, "accent": Color("#c09cff")},
	{"name": "Circuit Blade", "super": "ARC SWEEP", "detail": "Cuts a wide arc. Slower to recover.", "capacity": 0, "reload": 0.0, "interval": 0.36, "damage": 48.0, "range": 2.7, "spread": 0.0, "pellets": 1, "auto": false, "accent": Color("#84f69d")},
	{"name": "Farline Rifle", "super": "THROUGH LINE", "detail": "Pierces three targets. Longer recovery.", "capacity": 4, "reload": 1.04, "interval": 0.70, "damage": 76.0, "range": 115.0, "spread": 0.0, "pellets": 1, "auto": false, "accent": Color("#8ab8ff")},
]
const WEAPON_ACTIONS := [&"weapon_1", &"weapon_2", &"weapon_3", &"weapon_4", &"weapon_5"]

var active: bool = true:
	set(value):
		active = value
		if not value:
			_pending_fire_remaining = 0.0
var slot: int = 0
var magazines: Array[int] = [6, 30, 12, 0, 4]
var super_remaining: float = 0.0
var grenade_remaining: float = 0.0
var hit_flash: float = 0.0
var _shot_cooldowns: Array[float] = [0.0, 0.0, 0.0, 0.0, 0.0]
var _reload_remaining: float = 0.0
var _reload_slot: int = -1
var _equip_remaining: float = 0.0
var _pending_fire_remaining: float = 0.0
var _shot_pose: float = 0.0
var _empty_notice: float = 0.0
var _actor: CharacterBody3D
var _camera: Camera3D
var _view: Node3D
var _barrel_end: Node3D
var _models: Array[Node3D] = []
var _muzzles: Array[Vector3] = []
var _super_parts: Array[Node3D] = []
var _effects: Array[Dictionary] = []
var _grenades: Array[Dictionary] = []
var _i: int = 0
var _rng := RandomNumberGenerator.new()
var _sound: AudioStreamPlayer
var _audio: Dictionary = {}
var _sound_random := RandomNumberGenerator.new()

func setup(player: CharacterBody3D, camera: Camera3D) -> void:
	_actor = player
	_camera = camera
	_view = Node3D.new()
	_view.name = "WeaponHands"
	_camera.add_child(_view)
	_view.position = REST_POSE
	_barrel_end = Node3D.new()
	_view.add_child(_barrel_end)
	_build_viewmodels()
	_build_audio()
	_show_slot()

func get_status() -> Dictionary:
	var spec: Dictionary = WEAPONS[slot]
	var reload_progress: float = 0.0
	if _reload_slot >= 0 and _reload_remaining > 0.0:
		reload_progress = 1.0 - _reload_remaining / float(WEAPONS[_reload_slot]["reload"])
	return {"weapon": spec["name"], "magazine": magazines[slot], "capacity": spec["capacity"],
		"reloading": _reload_remaining > 0.0, "reload_progress": reload_progress,
		"super_remaining": super_remaining, "super_duration": SUPER_DURATION,
		"grenade_remaining": grenade_remaining, "hit_flash": hit_flash, "super_name": spec["super"],
		"detail": spec["detail"], "empty": _empty_notice > 0.0}

func reset_arsenal() -> void:
	magazines.assign([6, 30, 12, 0, 4])
	for e: Dictionary in _effects:
		if is_instance_valid(e["mesh"]):
			e["mesh"].queue_free()
	for g: Dictionary in _grenades:
		if is_instance_valid(g["mesh"]):
			g["mesh"].queue_free()
	_effects.clear()
	_grenades.clear()
	slot = 0
	super_remaining = 0.0
	grenade_remaining = 0.0
	hit_flash = 0.0
	_shot_cooldowns.fill(0.0)
	_reload_remaining = 0.0
	_reload_slot = -1
	_equip_remaining = 0.0
	_pending_fire_remaining = 0.0
	_empty_notice = 0.0
	_shot_pose = 0.0
	_show_slot()

func select_weapon(index: int) -> void:
	if index < 0 or index >= WEAPONS.size() or index == slot:
		return
	slot = index
	_equip_remaining = 0.13
	_reload_remaining = 0.0
	_reload_slot = -1
	_pending_fire_remaining = 0.0
	_shot_pose = 0.0
	_empty_notice = 0.0
	_show_slot()

func activate_super() -> bool:
	if not active or super_remaining > 0.0:
		return false
	super_remaining = SUPER_DURATION
	_reload_remaining = 0.0
	_reload_slot = -1
	_empty_notice = 0.0
	_show_slot()
	_play_sound(&"charge", 1.0, -18.0)
	return true

func reload_weapon() -> bool:
	var spec: Dictionary = WEAPONS[slot]
	if not active or super_remaining > 0.0 or _reload_remaining > 0.0 or magazines[slot] >= int(spec["capacity"]):
		return false
	_reload_slot = slot
	_reload_remaining = float(spec["reload"])
	_play_sound(&"reload", 1.0, -16.0)
	return true

func tick_timers(delta: float) -> void:
	var was_super: bool = super_remaining > 0.0
	super_remaining = maxf(super_remaining - delta, 0.0)
	grenade_remaining = maxf(grenade_remaining - delta, 0.0)
	hit_flash = maxf(hit_flash - delta, 0.0)
	for index: int in _shot_cooldowns.size():
		_shot_cooldowns[index] = maxf(_shot_cooldowns[index] - delta, 0.0)
	_equip_remaining = maxf(_equip_remaining - delta, 0.0)
	_empty_notice = maxf(_empty_notice - delta, 0.0)
	_shot_pose = maxf(_shot_pose - delta * 8.0, 0.0)
	if _reload_remaining > 0.0:
		_reload_remaining = maxf(_reload_remaining - delta, 0.0)
		if _reload_remaining == 0.0 and _reload_slot >= 0:
			magazines[_reload_slot] = int(WEAPONS[_reload_slot]["capacity"])
			_reload_slot = -1
			_empty_notice = 0.0
	if was_super != (super_remaining > 0.0):
		_show_slot()
	if _pending_fire_remaining > 0.0:
		var remaining: float = _pending_fire_remaining
		_pending_fire_remaining = maxf(remaining - delta, 0.0)
		if active and delta <= remaining + 0.0001 and _fire_lock_remaining() <= 0.0:
			_pending_fire_remaining = 0.0
			fire_weapon()

func _fire_lock_remaining() -> float:
	return maxf(_shot_cooldowns[slot], maxf(_equip_remaining, _reload_remaining))

## Accept a quick trigger press near the end of a weapon lock, but never queue
## a distant shot early in a reload. A false return means nothing fired yet.
func request_fire() -> bool:
	if not active or not is_instance_valid(_camera):
		return false
	var lock_time: float = _fire_lock_remaining()
	if lock_time <= 0.0:
		return fire_weapon()
	if lock_time <= FIRE_BUFFER_WINDOW:
		_pending_fire_remaining = FIRE_BUFFER_WINDOW
	return false

func _physics_process(delta: float) -> void:
	_tick_effects(delta)
	if not active:
		return
	var has_pointer: bool = is_instance_valid(_camera) and Input.mouse_mode == Input.MOUSE_MODE_CAPTURED
	if has_pointer:
		# Changing weapons wins over a pending trigger on the outgoing weapon.
		for i: int in range(WEAPON_ACTIONS.size()):
			if Input.is_action_just_pressed(WEAPON_ACTIONS[i]):
				select_weapon(i)
	else:
		_pending_fire_remaining = 0.0
	tick_timers(delta)
	_tick_grenades(delta)
	if not has_pointer:
		return
	if Input.is_action_just_pressed(&"special"):
		activate_super()
	if Input.is_action_just_pressed(&"reload"):
		reload_weapon()
	if Input.is_action_just_pressed(&"grenade"):
		throw_grenade()
	if Input.is_action_just_pressed(&"fire"):
		request_fire()
	elif bool(WEAPONS[slot]["auto"]) and Input.is_action_pressed(&"fire"):
		fire_weapon()

func _process(delta: float) -> void:
	if not is_instance_valid(_view):
		return
	var dip: float = _equip_remaining * 0.85
	if _reload_remaining > 0.0 and _reload_slot >= 0:
		var progress: float = 1.0 - _reload_remaining / float(WEAPONS[_reload_slot]["reload"])
		dip += sin(progress * PI) * 0.19
	var bob_intensity: float = 0.0
	if is_instance_valid(_actor):
		bob_intensity = clampf(Vector2(_actor.velocity.x, _actor.velocity.z).length() * 0.0019, 0.0, 0.020)
	var t: float = Time.get_ticks_msec() * 0.012
	var blade_swing: float = _shot_pose * 0.48 if slot == 3 else 0.0
	var target_pos := REST_POSE + Vector3(cos(t * 0.5) * bob_intensity + blade_swing, sin(t) * bob_intensity - dip, _shot_pose * 0.12)
	_view.position = _view.position.lerp(target_pos, 1.0 - exp(-delta * 24.0))
	_view.rotation = Vector3(_shot_pose * 0.12 + dip * 1.3, blade_swing, cos(t * 0.5) * bob_intensity * 0.55 - blade_swing)

func fire_weapon() -> bool:
	if not active or not is_instance_valid(_camera) or _fire_lock_remaining() > 0.0:
		return false
	_pending_fire_remaining = 0.0
	var spec: Dictionary = WEAPONS[slot]
	var is_super: bool = super_remaining > 0.0
	if slot != 3 and not is_super and magazines[slot] <= 0:
		_empty_notice = 0.55
		reload_weapon()
		return false
	if slot != 3 and not is_super:
		magazines[slot] -= 1
	var interval: float = float(spec["interval"])
	var damage: float = float(spec["damage"])
	var shot_range: float = float(spec["range"])
	var spread: float = float(spec["spread"])
	var pellets: int = int(spec["pellets"])
	var pierce: int = 1
	if is_super:
		match slot:
			0:
				pellets = 13
				spread = 0.18
				damage *= 1.35
				shot_range *= 0.62
			1:
				spread = 0.007
				interval *= 0.55
				damage *= 0.82
			2:
				pellets = 2
				spread = 0.018
				interval *= 0.80
				damage *= 0.77
				shot_range *= 0.60
			3:
				pellets = 7
				spread = 0.50
				damage *= 1.30
				interval *= 1.36
			4:
				pierce = 3
				damage *= 1.48
				shot_range *= 1.40
				interval *= 1.54
	_shot_cooldowns[slot] = interval
	_shot_pose = 1.0
	_i += 1
	var report: StringName = [&"scatter", &"automatic", &"pistol", &"blade", &"long"][slot]
	_play_sound(report, 0.80 if is_super else 1.0, -10.0 if is_super else -13.0)
	var gun_color: Color = spec["accent"]
	if is_super:
		gun_color = gun_color.lerp(Color.WHITE, 0.32)
	var origin: Vector3 = _camera.global_position
	var barrel: Vector3 = _barrel_end.global_position if is_instance_valid(_barrel_end) else origin
	var basis: Basis = _camera.global_basis
	var forward: Vector3 = -basis.z
	var seen: Dictionary = {}
	for i: int in range(pellets):
		var offset := Vector2.ZERO
		if slot == 3 and is_super:
			offset.x = lerpf(-spread, spread, float(i) / float(pellets - 1))
		elif pellets > 1 and i > 0:
			var angle: float = float(i - 1) * 2.39996323 + float(_i % 3) * 0.2
			var radius: float = sqrt(float(i) / float(pellets - 1)) * spread
			offset = Vector2(cos(angle), sin(angle)) * radius
		elif pellets == 1 and spread > 0.0:
			offset = Vector2(_rng.randf_range(-spread, spread), _rng.randf_range(-spread, spread))
		var direction: Vector3 = (forward + basis.x * offset.x + basis.y * offset.y).normalized()
		var end: Vector3 = _damage_ray(origin, direction, shot_range, damage, pierce, seen, slot == 3, gun_color)
		if slot != 3 and (i == 0 or is_super or i % 2 == 0):
			_tracer(barrel, end, gun_color, 0.044 if is_super else 0.030, 0.018 if is_super else 0.009)
	if slot == 3:
		_puff(barrel + forward * 0.4, gun_color, 0.16 if is_super else 0.09, 0.09)
	else:
		_puff(barrel, gun_color, 0.15 if is_super else 0.08, 0.065)
	return true

func _damage_ray(origin: Vector3, direction: Vector3, shot_range: float, damage: float, pierce: int, seen: Dictionary, unique: bool, tint: Color) -> Vector3:
	var end: Vector3 = origin + direction * shot_range
	var from: Vector3 = origin
	var excluded: Array[RID] = _exclusions()
	for n: int in range(pierce):
		var found: Dictionary = _ray(from, end, excluded)
		if found.is_empty():
			return end
		var collider: Object = found["collider"]
		var point: Vector3 = found["position"]
		if collider.has_method(&"take_damage"):
			var id: int = collider.get_instance_id()
			if not unique or not seen.has(id):
				seen[id] = true
				collider.call(&"take_damage", damage)
				hit_flash = 0.13
			_puff(point, tint, 0.055, 0.115)
			if n + 1 < pierce:
				excluded.append(found["rid"])
				from = point + direction * 0.018
				continue
		else:
			_puff(point, Color("#e6bd90"), 0.042, 0.10)
		return point
	return end

func throw_grenade() -> bool:
	if not active or not is_instance_valid(_camera) or grenade_remaining > 0.0:
		return false
	grenade_remaining = GRENADE_COOLDOWN
	var shell := Node3D.new()
	shell.name = "PulseGrenade"
	add_child(shell)
	var direction: Vector3 = -_camera.global_basis.z
	var origin: Vector3 = _camera.global_position
	var release_position: Vector3 = origin + direction * 0.32
	var obstruction: Dictionary = _ray(origin, release_position, _exclusions())
	if not obstruction.is_empty():
		var point: Vector3 = obstruction["position"]
		release_position = origin + direction * maxf(0.0, origin.distance_to(point) - 0.10)
	shell.global_position = release_position
	var navy: StandardMaterial3D = _mat(Color("#222e42"), 0.36, 0.4)
	var glow: StandardMaterial3D = _mat(Color("#ffad57"), 0.69, 0.35, 2.6)
	_cylinder(shell, Vector3.ZERO, 0.095, 0.095, 0.22, navy, Vector3.ZERO, 8)
	_cylinder(shell, Vector3(0, -0.074, 0), 0.102, 0.102, 0.038, glow, Vector3.ZERO, 8)
	_cylinder(shell, Vector3(0, 0.070, 0), 0.102, 0.102, 0.035, glow, Vector3.ZERO, 8)
	_box(shell, Vector3(0, 0.123, 0), Vector3(0.073, 0.047, 0.068), glow)
	var v: Vector3 = direction * 15.3 + Vector3.UP * 3.2
	if is_instance_valid(_actor):
		v += _actor.velocity * 0.26
	_grenades.append({"mesh": shell, "velocity": v, "time": 1.37})
	_play_sound(&"reload", 1.31, -20.0)
	return true

func _tick_grenades(delta: float) -> void:
	for index: int in range(_grenades.size() - 1, -1, -1):
		var item: Dictionary = _grenades[index]
		var visual: Node3D = item["mesh"]
		if not is_instance_valid(visual):
			_grenades.remove_at(index)
			continue
		item["time"] = float(item["time"]) - delta
		var v: Vector3 = item["velocity"]
		v.y -= delta * 21.0
		var start: Vector3 = visual.global_position
		var next: Vector3 = start + v * delta
		var hit: Dictionary = _ray(start, next, _exclusions())
		if hit.is_empty():
			visual.global_position = next
		else:
			var normal: Vector3 = hit["normal"]
			var point: Vector3 = hit["position"]
			visual.global_position = point + normal * 0.055
			v = v.bounce(normal) * 0.42
			if v.length_squared() < 0.44 and normal.y > 0.55:
				v = Vector3.ZERO
		item["velocity"] = v
		visual.rotate_x(delta * (2.0 + v.length() * 0.45))
		visual.rotate_z(delta * 4.0)
		if float(item["time"]) <= 0.0:
			_explode(visual.global_position)
			visual.queue_free()
			_grenades.remove_at(index)

func _explode(origin: Vector3) -> void:
	_play_sound(&"blast", 1.0, -11.5)
	var shape := SphereShape3D.new()
	shape.radius = 4.4
	var query := PhysicsShapeQueryParameters3D.new()
	query.shape = shape
	query.transform = Transform3D(Basis.IDENTITY, origin)
	query.exclude = _exclusions()
	var candidates: Array[Dictionary] = get_world_3d().direct_space_state.intersect_shape(query, 64)
	var seen: Dictionary = {}
	for result: Dictionary in candidates:
		var node: Node3D = result["collider"] as Node3D
		if not is_instance_valid(node) or seen.has(node.get_instance_id()):
			continue
		if not node.has_method(&"blast_break") and not node.has_method(&"take_damage"):
			continue
		seen[node.get_instance_id()] = true
		var target: Vector3 = node.global_position + Vector3.UP * 0.40
		var delta_to_target: float = origin.distance_to(target)
		if delta_to_target > shape.radius:
			continue
		var blocked: Dictionary = _ray(origin, target, _exclusions())
		if not blocked.is_empty() and blocked["collider"] != node:
			continue
		if node.has_method(&"blast_break") and bool(node.call(&"blast_break")):
			hit_flash = 0.17
			continue
		if node.has_method(&"take_damage"):
			node.call(&"take_damage", lerpf(115.0, 48.0, clampf(delta_to_target / 4.4, 0.0, 1.0)))
			hit_flash = 0.17
	_puff(origin, Color("#ffb750"), 1.40, 0.40, 2.5)
	_puff(origin, Color("#faedbd"), 0.68, 0.14, 1.1)
	_puff(origin, Color("#f4684e"), 1.92, 0.33, 2.6)

func _exclusions() -> Array[RID]:
	var result: Array[RID] = []
	if is_instance_valid(_actor):
		result.append(_actor.get_rid())
	return result

func _ray(from: Vector3, end: Vector3, excluded: Array[RID]) -> Dictionary:
	if from.is_equal_approx(end):
		return {}
	var query := PhysicsRayQueryParameters3D.create(from, end, 0xffffffff, excluded)
	query.collide_with_areas = false
	return get_world_3d().direct_space_state.intersect_ray(query)

func _tracer(from: Vector3, end: Vector3, tint: Color, life: float, radius: float) -> void:
	var direction: Vector3 = end - from
	if direction.length_squared() < 0.001:
		return
	var mesh_instance := MeshInstance3D.new()
	var geometry := CylinderMesh.new()
	geometry.top_radius = radius
	geometry.bottom_radius = radius
	geometry.height = direction.length()
	geometry.radial_segments = 5
	mesh_instance.mesh = geometry
	mesh_instance.material_override = _mat(tint, 0.0, 0.5, 2.1)
	add_child(mesh_instance)
	var basis := Basis(Quaternion(Vector3.UP, direction.normalized()))
	mesh_instance.global_transform = Transform3D(basis, (end + from) * 0.5)
	_effects.append({"mesh": mesh_instance, "life": life, "total": life, "grow": 0.0})

func _puff(at: Vector3, tint: Color, radius: float, life: float, grow: float = 1.0) -> void:
	var mesh_instance := MeshInstance3D.new()
	var geometry := SphereMesh.new()
	geometry.radius = radius
	geometry.height = radius * 2.0
	geometry.radial_segments = 8
	geometry.rings = 4
	mesh_instance.mesh = geometry
	mesh_instance.material_override = _mat(tint, 0.0, 0.8, 1.8)
	mesh_instance.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	add_child(mesh_instance)
	mesh_instance.global_position = at
	_effects.append({"mesh": mesh_instance, "life": life, "total": life, "grow": grow})

func _tick_effects(delta: float) -> void:
	for index: int in range(_effects.size() - 1, -1, -1):
		var e: Dictionary = _effects[index]
		var model: MeshInstance3D = e["mesh"]
		e["life"] = float(e["life"]) - delta
		if not is_instance_valid(model) or float(e["life"]) <= 0.0:
			if is_instance_valid(model):
				model.queue_free()
			_effects.remove_at(index)
			continue
		var progress: float = 1.0 - float(e["life"]) / float(e["total"])
		if float(e["grow"]) > 0.0:
			model.scale = Vector3.ONE * (0.25 + progress * float(e["grow"]))
		model.transparency = progress * progress

func _mat(tint: Color, metallic: float, roughness: float, emissive: float = 0.0) -> StandardMaterial3D:
	var mat := StandardMaterial3D.new()
	mat.albedo_color = tint
	mat.metallic = metallic
	mat.roughness = roughness
	if emissive > 0.0:
		mat.emission_enabled = true
		mat.emission = tint
		mat.emission_energy_multiplier = emissive
	return mat

func _box(parent: Node3D, at: Vector3, dimensions: Vector3, material: Material, rot: Vector3 = Vector3.ZERO) -> MeshInstance3D:
	var geometry := BoxMesh.new()
	geometry.size = dimensions
	return _part(parent, at, geometry, material, rot)

func _cylinder(parent: Node3D, at: Vector3, radius_a: float, radius_b: float, length: float, material: Material, rot: Vector3 = Vector3(PI * 0.5, 0, 0), facets: int = 10) -> MeshInstance3D:
	var geometry := CylinderMesh.new()
	geometry.top_radius = radius_a
	geometry.bottom_radius = radius_b
	geometry.height = length
	geometry.radial_segments = facets
	return _part(parent, at, geometry, material, rot)

func _part(parent: Node3D, at: Vector3, geometry: Mesh, material: Material, rot: Vector3) -> MeshInstance3D:
	var part := MeshInstance3D.new()
	part.mesh = geometry
	part.material_override = material
	part.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	parent.add_child(part)
	part.position = at
	part.rotation = rot
	return part

func _show_slot() -> void:
	if not is_instance_valid(_view):
		return
	for idx: int in range(_models.size()):
		_models[idx].visible = idx == slot
		_super_parts[idx].visible = idx == slot and super_remaining > 0.0
	_barrel_end.position = _muzzles[slot]

func _build_viewmodels() -> void:
	var gunmetal: StandardMaterial3D = _mat(Color("#2b3444"), 0.50, 0.46)
	var plating: StandardMaterial3D = _mat(Color("#56667a"), 0.35, 0.42)
	var black: StandardMaterial3D = _mat(Color("#131920"), 0.15, 0.68)
	var armor: StandardMaterial3D = _mat(Color("#2c3a4b"), 0.25, 0.56)
	var muzzle_hole: StandardMaterial3D = _mat(Color("#080a12"), 0.0, 0.88)
	for index: int in range(WEAPONS.size()):
		var model := Node3D.new()
		model.name = String(WEAPONS[index]["name"]).replace(" ", "")
		_view.add_child(model)
		_models.append(model)
		var super_fx := Node3D.new()
		super_fx.name = "SuperHousing"
		model.add_child(super_fx)
		_super_parts.append(super_fx)
		var color: Color = WEAPONS[index]["accent"]
		var bright: StandardMaterial3D = _mat(color, 0.33, 0.45, 0.52)
		var overdrive: StandardMaterial3D = _mat(color.lightened(0.34), 0.15, 0.3, 2.6)
		# Visible gloves create a consistent first-person grip; hardware is individually modeled.
		_box(model, Vector3(0.034, -0.10, 0.035), Vector3(0.145, 0.090, 0.20), black, Vector3(-0.18, 0, 0.1))
		_box(model, Vector3(0.062, -0.14, 0.13), Vector3(0.156, 0.105, 0.19), armor, Vector3(-0.16, 0, 0.10))
		_box(model, Vector3(0.075, -0.091, 0.12), Vector3(0.085, 0.008, 0.092), plating)
		match index:
			0:
				_box(model, Vector3(0, 0, -0.085), Vector3(0.187, 0.139, 0.29), plating)
				_box(model, Vector3(0, -0.030, -0.22), Vector3(0.167, 0.105, 0.29), gunmetal)
				for side: float in [-0.051, 0.051]:
					_cylinder(model, Vector3(side, 0.019, -0.380), 0.051, 0.051, 0.39, black)
					_cylinder(model, Vector3(side, 0.019, -0.570), 0.057, 0.057, 0.042, plating)
					_cylinder(model, Vector3(side, 0.019, -0.593), 0.036, 0.036, 0.004, muzzle_hole)
					_box(super_fx, Vector3(side * 2.2, 0.032, -0.31), Vector3(0.019, 0.06, 0.28), overdrive)
				for band: int in range(6):
					_box(model, Vector3(0, -0.053, -0.27 - band * 0.036), Vector3(0.181, 0.077, 0.015), gunmetal)
				_box(model, Vector3(0, 0.078, -0.145), Vector3(0.042, 0.015, 0.17), bright)
				_muzzles.append(Vector3(0, 0.018, -0.61))
			1:
				_box(model, Vector3(0, 0.018, -0.157), Vector3(0.117, 0.120, 0.47), gunmetal)
				_box(model, Vector3(0, 0.092, -0.10), Vector3(0.085, 0.032, 0.33), plating)
				_box(model, Vector3(0, -0.092, -0.174), Vector3(0.092, 0.201, 0.11), black, Vector3(-0.22, 0, 0))
				_box(model, Vector3(0, 0.042, -0.388), Vector3(0.121, 0.094, 0.23), plating)
				_cylinder(model, Vector3(0, 0.045, -0.547), 0.031, 0.028, 0.147, black)
				_cylinder(model, Vector3(0, 0.045, -0.615), 0.048, 0.048, 0.039, bright, Vector3(PI * 0.5, 0, 0), 6)
				for rib: int in range(5):
					_box(model, Vector3(0.066, 0.048, -0.30 - rib * 0.035), Vector3(0.011, 0.016, 0.019), bright)
					_box(model, Vector3(-0.066, 0.048, -0.30 - rib * 0.035), Vector3(0.011, 0.016, 0.019), bright)
				_box(super_fx, Vector3(0, 0.126, -0.335), Vector3(0.112, 0.027, 0.36), overdrive)
				_muzzles.append(Vector3(0, 0.045, -0.645))
			2:
				_box(model, Vector3(0, 0.025, -0.126), Vector3(0.113, 0.108, 0.302), plating)
				_box(model, Vector3(0, -0.063, -0.015), Vector3(0.103, 0.157, 0.10), black, Vector3(-0.22, 0, 0))
				_box(model, Vector3(0, 0.087, -0.11), Vector3(0.081, 0.028, 0.295), bright)
				_cylinder(model, Vector3(0, 0.042, -0.278), 0.036, 0.038, 0.075, gunmetal)
				for notch: int in range(4):
					_box(model, Vector3(0.061, 0.041, -0.022 - notch * 0.019), Vector3(0.009, 0.067, 0.008), black, Vector3(0.25, 0, 0))
				_cylinder(super_fx, Vector3(0, 0.036, -0.299), 0.061, 0.054, 0.116, overdrive, Vector3(PI * 0.5, 0, 0), 7)
				_muzzles.append(Vector3(0, 0.042, -0.335))
			3:
				_cylinder(model, Vector3(0, -0.02, -0.075), 0.052, 0.052, 0.29, black)
				_cylinder(model, Vector3(0, -0.02, -0.215), 0.063, 0.061, 0.042, plating)
				_box(model, Vector3(0, -0.02, -0.234), Vector3(0.185, 0.053, 0.058), plating)
				_box(model, Vector3(0, -0.02, -0.403), Vector3(0.065, 0.036, 0.31), bright, Vector3(0, 0.075, 0))
				_box(model, Vector3(0, -0.02, -0.55), Vector3(0.044, 0.029, 0.10), bright, Vector3(0, 0.43, 0))
				_box(super_fx, Vector3(0.075, -0.021, -0.417), Vector3(0.041, 0.029, 0.31), overdrive, Vector3(0, 0.20, 0))
				_box(super_fx, Vector3(-0.067, -0.021, -0.417), Vector3(0.041, 0.029, 0.31), overdrive, Vector3(0, -0.20, 0))
				_muzzles.append(Vector3(0, -0.02, -0.61))
			4:
				_box(model, Vector3(0, 0.023, -0.136), Vector3(0.159, 0.123, 0.33), gunmetal)
				_box(model, Vector3(0, -0.068, -0.143), Vector3(0.106, 0.095, 0.105), black)
				_box(model, Vector3(0, 0.035, -0.353), Vector3(0.098, 0.08, 0.25), plating)
				_cylinder(model, Vector3(0, 0.045, -0.585), 0.029, 0.031, 0.39, black)
				_cylinder(model, Vector3(0, 0.045, -0.767), 0.046, 0.041, 0.09, plating, Vector3(PI * 0.5, 0, 0), 6)
				for q: float in [-0.072, 0.072]:
					_box(model, Vector3(q, 0.051, -0.395), Vector3(0.018, 0.033, 0.329), bright)
					_box(super_fx, Vector3(q * 1.4, 0.051, -0.56), Vector3(0.022, 0.034, 0.40), overdrive)
				_box(model, Vector3(0, 0.107, -0.137), Vector3(0.09, 0.067, 0.123), black)
				_cylinder(model, Vector3(0, 0.153, -0.139), 0.050, 0.050, 0.200, plating)
				_cylinder(model, Vector3(0, 0.153, -0.029), 0.038, 0.039, 0.014, bright)
				_muzzles.append(Vector3(0, 0.045, -0.825))


# Original click, pulse and impact audio, synthesised once as short mono buffers.
# No WebAudio autoplay call is made; playback happens only during gameplay.
func _build_audio() -> void:
	if DisplayServer.get_name() == "headless":
		return
	_sound_random.seed = 60421
	_sound = AudioStreamPlayer.new()
	_sound.max_polyphony = 8
	add_child(_sound)
	_audio = {
		&"scatter": _sound_sample(0.24, 76.0, 5.4, 0.66),
		&"automatic": _sound_sample(0.10, 131.0, 4.4, 0.58),
		&"pistol": _sound_sample(0.13, 208.0, 5.3, 0.60),
		&"blade": _sound_sample(0.18, 318.0, 2.6, 0.32, true),
		&"long": _sound_sample(0.32, 93.0, 5.4, 0.53),
		&"blast": _sound_sample(0.41, 68.0, 3.7, 0.32),
		&"reload": _sound_sample(0.09, 375.0, 5.3, 0.64),
		&"charge": _sound_sample(0.32, 420.0, 1.5, 0.05, true),
	}

func _sound_sample(seconds: float, pitch: float, decay: float, noise_mix: float, rising: bool = false) -> AudioStreamWAV:
	var sample := AudioStreamWAV.new()
	var rate: int = 22050
	var count: int = int(seconds * rate)
	var bytes := PackedByteArray()
	bytes.resize(count * 2)
	var phase: float = 0.0
	var smoothed: float = 0.0
	for i: int in range(count):
		var t: float = float(i) / float(count)
		var hz: float = pitch * (lerpf(0.60, 1.9, t) if rising else (0.58 + 1.60 * exp(-t * 8.0)))
		var noise: float = _sound_random.randf_range(-1.0, 1.0)
		smoothed = lerpf(smoothed, noise, 0.23)
		phase += TAU * hz / float(rate)
		var envelope: float = minf(t * 45.0, 1.0) * exp(-t * decay) * (1.0 - smoothstep(0.78, 1.0, t))
		var wave: float = sin(phase) * (1.0 - noise_mix) + (noise * 0.65 + smoothed * 0.35) * noise_mix
		bytes.encode_s16(i * 2, int(clampf(wave * envelope * 0.90, -1.0, 1.0) * 32767.0))
	sample.mix_rate = rate
	sample.format = AudioStreamWAV.FORMAT_16_BITS
	sample.data = bytes
	return sample

func _play_sound(key: StringName, rate: float, loudness: float) -> void:
	if not is_instance_valid(_sound):
		return
	# A separate short-lived player per shot permits a reload and a super sound
	# to ring out independently when the weapon changes. Never call play before input.
	var voice := AudioStreamPlayer.new()
	voice.stream = _audio.get(key)
	voice.pitch_scale = rate * _sound_random.randf_range(0.97, 1.04)
	voice.volume_db = loudness
	_sound.add_child(voice)
	voice.finished.connect(voice.queue_free)
	voice.play()
