extends StaticBody3D
## Fictional pulse sentry. Presentation/damage state are streamed with the district.
const MAX_HP := 145.0
const LOCK_RANGE := 42.0
const COLOR_METAL := Color("#332c35")
const COLOR_TRIM := Color("#8d624b")
const COLOR_PULSE := Color("#ff765e")
static var _mat: Dictionary = {}
var health := MAX_HP
var enabled := true
var pulse_count := 0
var _persistence: Dictionary
var _id := ""
var _player: Node3D
var _head: Node3D
var _rayfx: MeshInstance3D
var _core: MeshInstance3D
var _body_shape: CollisionShape3D
var _battery := 0.0
var _flash := 0.0
var _charge := 0.0

func setup(key: String, state: Dictionary) -> void:
	_id = key
	_persistence = state
	health = float(state.get(key,MAX_HP))

func _ready() -> void:
	collision_layer = 1
	collision_mask = 0
	add_to_group(&"crackshot_target")
	_block(self,Vector3(1.7,0.35,1.7),Vector3(0,0.18,0),COLOR_METAL)
	_block(self,Vector3(0.75,1.03,0.72),Vector3(0,0.69,0),COLOR_TRIM)
	_head = Node3D.new()
	_head.position.y = 1.27
	add_child(_head)
	_block(_head,Vector3(1.42,0.76,1.23),Vector3(0,0.04,0),COLOR_METAL)
	for side: float in [-1.0,1.0]:
		_block(_head,Vector3(0.34,0.38,1.37),Vector3(side*0.47,0.03,-0.54),COLOR_TRIM)
	_core = _block(_head,Vector3(0.68,0.24,0.07),Vector3(0,0.06,-0.65),COLOR_PULSE)
	_body_shape = CollisionShape3D.new()
	var box := BoxShape3D.new()
	box.size = Vector3(1.47,1.62,1.43)
	_body_shape.shape = box
	_body_shape.position.y = 0.81
	add_child(_body_shape)
	_rayfx = _block(self,Vector3.ONE,Vector3.ZERO,COLOR_PULSE)
	_rayfx.top_level = true
	_rayfx.hide()
	if health<=0.0:
		_destroy()

func aim_point() -> Vector3:
	return global_position+Vector3.UP*1.30

func take_damage(amount: float) -> void:
	if not enabled or amount<=0.0:
		return
	health = maxf(0.0,health-amount)
	_persistence[_id] = health
	if health<=0.0:
		_destroy()

func _destroy() -> void:
	enabled = false
	collision_layer = 0
	_head.hide()
	_rayfx.hide()
	set_physics_process(false)

func _physics_process(delta: float) -> void:
	_flash = maxf(0.0,_flash-delta)
	_rayfx.visible = _flash>0.0
	_battery = maxf(0.0,_battery-delta)
	if not is_instance_valid(_player):
		_player = get_tree().get_first_node_in_group(&"player") as Node3D
	if not is_instance_valid(_player) or not _player.get(&"active") or not _player.has_method(&"take_damage"):
		_charge = 0.0
		return
	var target := _player.global_position+Vector3.UP*1.20
	var origin := aim_point()
	var diff := target-origin
	if diff.length_squared()>LOCK_RANGE*LOCK_RANGE or diff.length_squared()<0.16 or _battery>0.0:
		_charge = 0.0
		return
	var query := PhysicsRayQueryParameters3D.create(origin,target,1,[get_rid(),(_player as CollisionObject3D).get_rid()])
	if not get_world_3d().direct_space_state.intersect_ray(query).is_empty():
		_charge = 0.0
		return
	var direction := diff.normalized()
	if absf(direction.dot(Vector3.UP))>0.995:
		return
	_head.look_at(target)
	_charge += delta
	_core.scale = Vector3.ONE*(1.0+_charge*0.5)
	if _charge<0.42:
		return
	_charge = 0.0
	_battery = 0.63
	_flash = 0.09
	_rayfx.global_transform = Transform3D(Basis(Quaternion(Vector3.UP,direction)).scaled_local(Vector3(0.046,diff.length(),0.046)),(origin+target)*0.5)
	_rayfx.show()
	pulse_count += 1
	_player.call(&"take_damage",8.0)

func _block(parent: Node3D, size: Vector3, at: Vector3, color: Color) -> MeshInstance3D:
	if not _mat.has(color):
		var m := StandardMaterial3D.new()
		m.albedo_color = color
		m.roughness = 0.7
		if color==COLOR_PULSE:
			m.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
		_mat[color] = m
	var node := MeshInstance3D.new()
	var box := BoxMesh.new()
	box.size = size
	box.material = _mat[color]
	node.mesh = box
	node.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	node.position = at
	parent.add_child(node)
	return node
