extends Node3D
## Visual-only contact marks for living Basin actors, with no collision or state changes.

const GROUP := &"basin_contact_fx"
const OWNER_KEY := &"basin_contact_actor"
const COOLDOWN_KEY := &"basin_contact_last_hit"
const MAX_EFFECTS := 18
const DROPLETS := 8
const SPRAY_LIFE := .31
const POOL_LIFE := 8.5
const GROUND_MASK := 1
const PoolShader := preload("res://shaders/basin_contact_pool.gdshader")
static var _drop_mesh: SphereMesh
static var _pool_mesh: PlaneMesh
var _age := 0.0
var _strength := 1.0
var _fatal := false
var _spray: MultiMeshInstance3D
var _pool: MeshInstance3D
var _pool_paint: ShaderMaterial
var _directions := PackedVector3Array()
var _radii := PackedFloat32Array()
var _settle_basis := Basis.IDENTITY

static func hit(actor: Node3D, at: Vector3, fatal: bool, strength: float) -> void:
	if not actor.is_inside_tree() or not actor.is_visible_in_tree() or not at.is_finite():
		return
	if not actor.is_in_group(&"basin_fauna") and not (actor.is_in_group(&"arena_enemy") and actor.get(&"exterior_creature")==true):
		return
	var now := Time.get_ticks_msec()
	if not fatal and now-int(actor.get_meta(COOLDOWN_KEY,-1000))<180:
		return
	var tree := actor.get_tree()
	var existing := tree.get_nodes_in_group(GROUP)
	if existing.size()>=MAX_EFFECTS:
		if not fatal:
			return
		var oldest: Node = existing[0]
		for candidate: Node in existing:
			if float(candidate._age)>float(oldest._age):
				oldest = candidate
		oldest.remove_from_group(GROUP)
		oldest.hide()
		oldest.queue_free()
	var holder: Node = actor.get_parent_node_3d()
	if holder==null:
		holder = tree.root
	var fx: Node3D = load("res://scripts/basin_contact_fx.gd").new()
	fx.name = "BasinContactFX"
	fx.set_meta(OWNER_KEY,actor.get_instance_id())
	fx.top_level = true
	holder.add_child(fx)
	fx.global_position = at
	fx.add_to_group(GROUP)
	fx._setup(actor,at,fatal,clampf(strength,.55,1.5))
	actor.set_meta(COOLDOWN_KEY,now)

static func clear_actor(actor: Node3D) -> void:
	if not actor.is_inside_tree():
		return
	actor.remove_meta(COOLDOWN_KEY)
	var actor_id := actor.get_instance_id()
	for effect: Node3D in actor.get_tree().get_nodes_in_group(GROUP):
		if int(effect.get_meta(OWNER_KEY,0))==actor_id:
			effect.remove_from_group(GROUP)
			effect.hide()
			effect.queue_free()

func _setup(actor: Node3D, at: Vector3, fatal: bool, strength: float) -> void:
	_strength = strength
	_fatal = fatal
	if _drop_mesh==null:
		_drop_mesh = SphereMesh.new()
		_drop_mesh.radius = .5
		_drop_mesh.height = 1.0
		_drop_mesh.radial_segments = 6
		_drop_mesh.rings = 3
		var paint := StandardMaterial3D.new()
		paint.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
		paint.albedo_color = Color("#641828")
		paint.vertex_color_use_as_albedo = true
		_drop_mesh.material = paint
	if _pool_mesh==null:
		_pool_mesh = PlaneMesh.new()
		_pool_mesh.size = Vector2.ONE
	_spray = MultiMeshInstance3D.new()
	_spray.name = "ContactSpray"
	_spray.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	var multimesh := MultiMesh.new()
	multimesh.transform_format = MultiMesh.TRANSFORM_3D
	multimesh.use_colors = true
	multimesh.mesh = _drop_mesh
	multimesh.instance_count = DROPLETS
	multimesh.custom_aabb = AABB(Vector3(-1.5,-1.5,-1.5),Vector3(3,3,3))
	_spray.multimesh = multimesh
	add_child(_spray)
	for i in DROPLETS:
		var azimuth := float(i)*2.399963 + fposmod(at.x*.29+at.z*.31,TAU)
		var speed := .85+float((i*5)%7)*.21
		_directions.append(Vector3(cos(azimuth)*speed,.65+.17*float(i%4),sin(azimuth)*speed))
		_radii.append(.034+.009*float(i%4))
		multimesh.set_instance_color(i,Color(1.0-.21*float(i%3),.88,.88))
	_tick_spray()
	var query := PhysicsRayQueryParameters3D.create(at+Vector3.UP*.12,at+Vector3.DOWN*8.5,GROUND_MASK)
	if actor is CollisionObject3D:
		query.exclude = [actor.get_rid()]
	var hit := actor.get_world_3d().direct_space_state.intersect_ray(query)
	if hit.is_empty() or (hit.normal as Vector3).y<.56:
		return
	var normal: Vector3 = hit.normal
	var side := Vector3.RIGHT.slide(normal).normalized()
	_settle_basis = Basis(side,normal,side.cross(normal).normalized())
	_pool = MeshInstance3D.new()
	_pool.name = "ContactPool"
	_pool.mesh = _pool_mesh
	_pool.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	_pool_paint = ShaderMaterial.new()
	_pool_paint.shader = PoolShader
	_pool_paint.set_shader_parameter(&"seed",fposmod(at.x*.117+at.z*.157,1.0))
	_pool.material_override = _pool_paint
	add_child(_pool)
	_pool.global_position = (hit.position as Vector3)+normal*.013
	_tick_pool()

func _process(delta: float) -> void:
	if is_queued_for_deletion():
		return
	_age += delta
	if _age<SPRAY_LIFE:
		_tick_spray()
	elif is_instance_valid(_spray):
		_spray.queue_free()
		_spray = null
	if is_instance_valid(_pool):
		_tick_pool()
	if _age>=(POOL_LIFE if is_instance_valid(_pool) else SPRAY_LIFE+.06):
		remove_from_group(GROUP)
		hide()
		queue_free()

func _tick_spray() -> void:
	var fade := 1.0-smoothstep(.09,SPRAY_LIFE,_age)
	for i in DROPLETS:
		var travel := _directions[i]*_age*_strength+Vector3.DOWN*4.2*_age*_age
		var size := maxf(.0001,_radii[i]*_strength*fade)
		var shape := Basis.from_scale(Vector3(size*.76,size*1.34,size*.76))
		_spray.multimesh.set_instance_transform(i,Transform3D(shape,travel))

func _tick_pool() -> void:
	var start := .08 if _fatal else .05
	var spread := smoothstep(start,1.3 if _fatal else .42,_age)
	var diameter := lerpf(.045,.85 if _fatal else .30,spread)*_strength
	var alpha := smoothstep(start,start+.21,_age)*(1.0-smoothstep(POOL_LIFE-2.0,POOL_LIFE,_age))
	_pool.basis = _settle_basis.scaled_local(Vector3(diameter,1.0,diameter*.82))
	_pool_paint.set_shader_parameter(&"opacity",alpha)
