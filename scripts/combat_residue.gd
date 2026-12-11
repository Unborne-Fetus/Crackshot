extends Node3D
## Stylized Basin impact flecks and surface residue. No physics bodies,
## combat decisions, persistent state, or effects on stationary targets.
const MAX_SPRAYS := 10
const MAX_POOLS := 24
const POOL_SECONDS := 65.0
const POOL_GROW_SECONDS := 2.2
const POOL_START := 1.30
const POOL_FULL := 2.15
const POOL_FADE_SECONDS := 4.0
const RUST := Color("#8f3039")
const OIL := Color("#665183")
const SAP := Color("#4d9e82")
const ICHOR := Color("#748dc9")
const ORGANIC_RED := Color("#ad3039")
const SPECIES_PAINT := [ORGANIC_RED,RUST,SAP,ORGANIC_RED,ICHOR,SAP,RUST,SAP,RUST,SAP,ICHOR,ICHOR,SAP,ORGANIC_RED,ICHOR,ICHOR,ORGANIC_RED,RUST,ORGANIC_RED,ICHOR]

var _bursts: Array[CPUParticles3D] = []
var _pools: Array[MeshInstance3D] = []
var _pool_age: Array[float] = []
var _flecks: Dictionary = {}
var _pool_materials: Dictionary = {}
var _pool_mesh: ArrayMesh
var _recent: Dictionary = {}
var _elapsed := 0.0

func _ready() -> void:
	set_physics_process(false)

static func color_for(victim: Node) -> Color:
	if victim.is_in_group(&"basin_fauna"):
		var species := int(victim.get(&"species")) if "species" in victim else 0
		return SPECIES_PAINT[clampi(species,0,SPECIES_PAINT.size()-1)]
	return OIL

func add_impact(victim: Node3D, at: Vector3, cosmetic_direction: Vector3, defeated: bool) -> bool:
	if not is_instance_valid(victim) or not victim.is_inside_tree() or not at.is_finite() or not is_inside_tree():
		return false
	if not victim.is_in_group(&"arena_enemy") and not victim.is_in_group(&"basin_fauna"):
		return false
	if victim.has_method(&"allows_wet_hit_residue") and not victim.call(&"allows_wet_hit_residue"):
		return false
	var id := victim.get_instance_id()
	if not defeated and _elapsed-float(_recent.get(id,-1.0))<.12:
		return false
	_recent[id] = _elapsed
	set_physics_process(true)
	var ink := color_for(victim)
	_spawn_burst(at,cosmetic_direction,ink,defeated)
	if defeated:
		_try_pool(victim.global_position,ink)
	return true

func _spawn_burst(at: Vector3, cosmetic_direction: Vector3, ink: Color, defeated: bool) -> void:
	if _bursts.size()>=MAX_SPRAYS:
		var oldest: CPUParticles3D = _bursts.pop_front()
		oldest.hide()
		oldest.queue_free()
	if not _flecks.has(ink):
		var shape := SphereMesh.new()
		shape.radius = .027
		shape.height = .054
		shape.radial_segments = 5
		shape.rings = 2
		shape.material = _wet_material(ink.lightened(.21),.33)
		_flecks[ink] = shape
	var fleck := CPUParticles3D.new()
	fleck.name = &"ImpactResidueFlecks"
	fleck.emitting = false
	fleck.one_shot = true
	fleck.explosiveness = 1.0
	fleck.amount = 30 if defeated else 17
	fleck.lifetime = .46
	fleck.local_coords = false
	fleck.mesh = _flecks[ink]
	fleck.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	fleck.scale_amount_min = .68
	fleck.scale_amount_max = 1.65
	var shrink := Curve.new()
	shrink.add_point(Vector2(0,1))
	shrink.add_point(Vector2(.69,.87))
	shrink.add_point(Vector2(1,0))
	fleck.scale_amount_curve = shrink
	var flatten := cosmetic_direction.slide(Vector3.UP).normalized() if cosmetic_direction.is_finite() else Vector3.ZERO
	fleck.direction = (flatten*.66+Vector3.UP*.72).normalized()
	fleck.spread = 58.0
	fleck.initial_velocity_min = 1.0
	fleck.initial_velocity_max = 3.7 if defeated else 2.65
	fleck.gravity = Vector3(0,-9.5,0)
	add_child(fleck)
	fleck.global_position = at
	_bursts.append(fleck)
	fleck.finished.connect(func():
		_bursts.erase(fleck)
		fleck.queue_free()
	)
	fleck.emitting = true

func _try_pool(feet: Vector3, ink: Color) -> void:
	var hit := get_world_3d().direct_space_state.intersect_ray(PhysicsRayQueryParameters3D.create(feet+Vector3.UP*.38,feet-Vector3.UP*3.0,1))
	if hit.is_empty():
		return
	var normal: Vector3 = hit.normal
	if normal.y<.67:
		return
	_add_pool(hit.position,normal,ink)

func _add_pool(floor_point: Vector3, normal: Vector3, ink: Color) -> void:
	if _pools.size()>=MAX_POOLS:
		var oldest: MeshInstance3D = _pools.pop_front()
		_pool_age.pop_front()
		oldest.hide()
		oldest.queue_free()
	if _pool_mesh==null:
		var surf := SurfaceTool.new()
		surf.begin(Mesh.PRIMITIVE_TRIANGLES)
		for i in 16:
			surf.set_normal(Vector3.UP)
			surf.add_vertex(Vector3.ZERO)
			for j in [i+1,i]:
				var index := posmod(j,16)
				var a := TAU*float(j)/16.0
				var radius := .44+.07*sin(float(index)*2.19)+.05*cos(float(index)*1.63)
				surf.set_normal(Vector3.UP)
				surf.add_vertex(Vector3(cos(a)*radius,0,sin(a)*radius*.74))
		_pool_mesh = surf.commit()
	if not _pool_materials.has(ink):
		_pool_materials[ink] = _wet_material(ink.darkened(.28),.24)
	var pool := MeshInstance3D.new()
	pool.name = &"SurfaceResidue"
	pool.mesh = _pool_mesh
	pool.material_override = _pool_materials[ink]
	pool.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	var tangent := Vector3.RIGHT.slide(normal).normalized()
	var basis := Basis(tangent,normal,tangent.cross(normal))
	add_child(pool)
	pool.global_transform = Transform3D(basis,floor_point+normal*.013)
	_pools.append(pool)
	_pool_age.append(0.0)
	pool.scale = Vector3(POOL_START,1.0,POOL_START)

static func _wet_material(ink: Color, rough: float) -> StandardMaterial3D:
	var mat := StandardMaterial3D.new()
	mat.albedo_color = ink
	mat.metallic = .07
	mat.roughness = rough
	mat.clearcoat_enabled = true
	mat.clearcoat = .35
	mat.clearcoat_roughness = .24
	mat.cull_mode = BaseMaterial3D.CULL_DISABLED
	return mat

func _physics_process(delta: float) -> void:
	_elapsed += delta
	for i in range(_pool_age.size()-1,-1,-1):
		_pool_age[i] += delta
		if _pool_age[i]>=POOL_SECONDS:
			_pools[i].queue_free()
			_pools.remove_at(i)
			_pool_age.remove_at(i)
		else:
			var age := _pool_age[i]
			var spread := lerpf(POOL_START,POOL_FULL,smoothstep(0.0,POOL_GROW_SECONDS,age))
			var fade := 1.0-smoothstep(POOL_SECONDS-POOL_FADE_SECONDS,POOL_SECONDS,age)
			var size_factor := spread * fade
			_pools[i].scale = Vector3(size_factor,1.0,size_factor)
	for key in _recent.keys():
		if _elapsed-float(_recent[key])>.32:
			_recent.erase(key)
	if _recent.is_empty() and _pools.is_empty() and _bursts.is_empty():
		set_physics_process(false)

func clear() -> void:
	for child in get_children():
		child.hide()
		child.queue_free()
	_bursts.clear()
	_pools.clear()
	_pool_age.clear()
	_recent.clear()
	set_physics_process(false)
