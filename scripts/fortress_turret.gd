extends StaticBody3D
## Fictional pulse sentry. Presentation/damage state are streamed with the district.
const Awareness = preload("res://scripts/combat_awareness.gd")
const MAX_HP := 145.0
const LOCK_RANGE := 42.0
const EMITTER_TIP := Vector3(0, 0.08, -1.67)
const COLOR_METAL := Color("#332c35")
const COLOR_TRIM := Color("#8d624b")
const COLOR_PULSE := Color("#ff765e")
const HEAD_COLLISION_PARTS := [
	[Vector3(1.21,0.57,1.14),Vector3(0,0.05,0.24)],
	[Vector3(0.57,0.45,1.42),Vector3(0,0.08,-0.83)],
	[Vector3(0.56,0.64,2.31),Vector3(-0.69,0.13,-0.88)],
	[Vector3(0.56,0.64,2.31),Vector3(0.69,0.13,-0.88)]]
static var _mat: Dictionary = {}
static var _box_meshes: Dictionary = {}
static var _tube_meshes: Dictionary = {}
var health := MAX_HP
var enabled := true
var pulse_count := 0
var _persistence: Dictionary
var _id := ""
var _player: Node3D
var _head: Node3D
var _rayfx: MeshInstance3D
var _core: MeshInstance3D
var _head_shapes: Array[CollisionShape3D] = []
var _battery := 0.0
var _flash := 0.0
var _charge := 0.0
var _idle_art: Node3D
var _idle_elbows: Array[Node3D] = []
var _idle_shoulders: Array[Node3D] = []
var _idle_phase := 0.0
var _idle_weight := 0.0
var _show_idle_art := true

func setup(key: String, state: Dictionary) -> void:
	_id = key
	_persistence = state
	health = float(state.get(key,MAX_HP))

func _ready() -> void:
	collision_layer = 1
	collision_mask = 0
	add_to_group(&"crackshot_target")
	_tube(self,0.83,1.01,0.22,Vector3(0,0.11,0),COLOR_METAL)
	_tube(self,0.68,0.72,0.20,Vector3(0,0.30,0),COLOR_TRIM)
	_tube(self,0.44,0.54,0.78,Vector3(0,0.70,0),COLOR_METAL)
	_tube(self,0.61,0.56,0.23,Vector3(0,1.11,0),COLOR_TRIM)
	_box_collision(self,Vector3(1.41,0.40,1.41),Transform3D(Basis.IDENTITY,Vector3(0,0.20,0)))
	_box_collision(self,Vector3(0.89,0.87,0.89),Transform3D(Basis.IDENTITY,Vector3(0,0.77,0)))
	_head = Node3D.new()
	_head.name = "TraversingPulseHead"
	_head.position.y = 1.27
	add_child(_head)
	_core = build_pulse_head(_head,COLOR_METAL,COLOR_TRIM,COLOR_PULSE)
	_head_shapes = add_head_collision(self,_head.transform)
	_build_idle_art()
	_rayfx = _block(self,Vector3.ONE,Vector3.ZERO,COLOR_PULSE)
	_rayfx.top_level = true
	_rayfx.hide()
	if health<=0.0:
		_destroy()

func aim_point() -> Vector3:
	return global_position+Vector3.UP*1.30

# Armored non-boss sentries keep their pedestal durability, but a hit
# on an actual fitted traversing head can finish them in one shot.
func is_sidearm_head_hit(shape_index: int) -> bool:
	if not enabled or shape_index<0:
		return false
	return shape_owner_get_owner(shape_find_owner(shape_index)) in _head_shapes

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
	_show_idle_art = true
	_advance_existing_state(delta)
	_animate_idle_art(delta)

func _advance_existing_state(delta: float) -> void:
	_flash = maxf(0.0,_flash-delta)
	_rayfx.visible = _flash>0.0
	_battery = maxf(0.0,_battery-delta)
	if not is_instance_valid(_player):
		_player = get_tree().get_first_node_in_group(&"player") as Node3D
	if not is_instance_valid(_player) or not _player.get(&"active") or not _player.has_method(&"take_damage"):
		_charge = 0.0
		return
	var low: bool = _player.get(&"is_crouched")==true
	var target := _player.global_position+Vector3.UP*(0.72 if low else 1.20)
	var origin := aim_point()
	var diff := target-origin
	if diff.length_squared()>LOCK_RANGE*LOCK_RANGE or diff.length_squared()<0.16:
		_charge = 0.0
		return
	var query := PhysicsRayQueryParameters3D.create(origin,target,1,[get_rid(),(_player as CollisionObject3D).get_rid()])
	if not get_world_3d().direct_space_state.intersect_ray(query).is_empty():
		_charge = 0.0
		return
	var direction := diff.normalized()
	if absf(direction.dot(Vector3.UP))>0.995:
		return
	_show_idle_art = false
	_head.look_at(target)
	for i in _head_shapes.size():
		_head_shapes[i].transform = _head.transform * Transform3D(Basis.IDENTITY,HEAD_COLLISION_PARTS[i][1])
	if _battery>0.0 or Awareness.fire_wave_recovering(_player):
		_charge = 0.0
		_core.scale = Vector3.ONE
		return
	var tell := 0.95 if low else 0.63
	_charge = minf(tell,_charge+delta)
	_core.scale = Vector3.ONE*(1.0+_charge*0.5)
	if _charge<tell or not Awareness.consume_turret_pulse(self,_player):
		# A capped, visible charge keeps tracking while the shared cadence
		# clears; the next tick still has to verify the actual sight line.
		return
	_charge = 0.0
	_battery = 0.63
	_flash = 0.09
	var muzzle := _head.to_global(EMITTER_TIP) if diff.length()>1.85 else origin
	var segment := target-muzzle
	if segment.length_squared()>0.001:
		_rayfx.global_transform = Transform3D(Basis(Quaternion(Vector3.UP,segment.normalized())).scaled_local(Vector3(0.046,segment.length(),0.046)),(muzzle+target)*0.5)
	_rayfx.show()
	pulse_count += 1
	if _player.has_method(&"take_damage_from"):
		_player.call(&"take_damage_from",8.0,muzzle)
	else:
		_player.call(&"take_damage",8.0)

# Additive animation for trim meshes only: no collider or gameplay pose reads this.
func _build_idle_art() -> void:
	_idle_phase = float(posmod(_id.hash(), 257)) / 257.0 * TAU
	_idle_art = Node3D.new()
	_idle_art.name = "IdleCowl"
	_idle_art.position = Vector3(0, 0.62, 0.23)
	_head.add_child(_idle_art)
	_block(_idle_art, Vector3(0.61, 0.13, 0.33), Vector3(0, 0.11, 0), COLOR_METAL.lightened(0.24))
	_block(_idle_art, Vector3(0.43, 0.05, 0.03), Vector3(0, 0.11, -0.17), COLOR_PULSE, true)
	for side: float in [-1.0, 1.0]:
		var shoulder := Node3D.new()
		shoulder.name = "LeftBrace" if side < 0.0 else "RightBrace"
		shoulder.position = Vector3(0.34 * side, 0.03, 0.04)
		_idle_art.add_child(shoulder)
		_idle_shoulders.append(shoulder)
		_tube(shoulder, 0.10, 0.10, 0.16, Vector3.ZERO, COLOR_TRIM)
		_block(shoulder, Vector3(0.29, 0.08, 0.11), Vector3(0.14 * side, 0, 0), COLOR_METAL.lightened(0.30))
		var elbow := Node3D.new()
		elbow.name = "Elbow"
		elbow.position.x = 0.28 * side
		shoulder.add_child(elbow)
		_idle_elbows.append(elbow)
		_tube(elbow, 0.076, 0.076, 0.13, Vector3.ZERO, COLOR_TRIM)
		_block(elbow, Vector3(0.10, 0.08, 0.26), Vector3(0, 0, -0.12), COLOR_METAL.lightened(0.30))
		_block(elbow, Vector3(0.07, 0.036, 0.08), Vector3(0, 0.05, -0.21), COLOR_PULSE, true)

func _animate_idle_art(delta: float) -> void:
	_idle_weight = move_toward(_idle_weight, 1.0 if _show_idle_art else 0.0, delta * 5.0)
	_idle_phase = fposmod(_idle_phase + delta * 1.35, TAU)
	_idle_art.rotation.y = sin(_idle_phase) * 0.91 * _idle_weight
	for i in _idle_elbows.size():
		var side := -1.0 if i == 0 else 1.0
		var swing := sin(_idle_phase + side * 1.1)
		_idle_shoulders[i].rotation.z = side * (0.18 + 0.20 * swing) * _idle_weight
		_idle_elbows[i].rotation.y = side * (0.31 + 0.33 * swing) * _idle_weight

static func build_pulse_head(holder: Node3D,hull: Color,trim: Color,pulse: Color,friendly: bool=false) -> MeshInstance3D:
	var steel := hull.lightened(0.18)
	var recess := hull.darkened(0.55)
	_block(holder,Vector3(0.99,0.53,0.94),Vector3(0,0.06,0.23),hull).name = "PulseReceiver"
	_block(holder,Vector3(0.74,0.09,0.68),Vector3(0,0.36,0.26),steel)
	_block(holder,Vector3(0.61,0.26,0.33),Vector3(0,-0.08,0.76),recess)
	var emitter_axis := Basis(Vector3.RIGHT,PI*0.5)
	_tube(holder,0.29,0.25,0.33,Vector3(0,0.08,-0.36),trim).basis = emitter_axis
	_tube(holder,0.16,0.19,1.02,Vector3(0,0.08,-0.91),steel).basis = emitter_axis
	_tube(holder,0.24,0.20,0.27,Vector3(0,0.08,-1.47),trim).basis = emitter_axis
	_tube(holder,0.18,0.19,0.12,Vector3(0,0.08,-1.62),recess).basis = emitter_axis
	var core := _tube(holder,0.115,0.115,0.034,EMITTER_TIP,pulse,true)
	core.name = "LuminousEmitter"
	core.basis = emitter_axis
	# Oversized twin fantasy projectors with angular ochre shields.
	var armor := Color("#e8ad41") if friendly else Color("#a66738")
	for side: float in [-1.0,1.0]:
		var x := side*0.69
		var shield := _block(holder,Vector3(0.48,0.81,1.07),Vector3(side*0.79,0.09,0.27),armor)
		shield.name = "DeflectorArmor"
		shield.rotation.z = side*0.22
		_block(holder,Vector3(0.21,0.69,0.77),Vector3(side*1.01,0.05,0.26),recess).rotation.z = side*0.22
		_block(holder,Vector3(0.079,0.072,0.63),Vector3(side*1.12,0.17,0.22),pulse,true)
		_tube(holder,0.28,0.27,0.59,Vector3(x,0.12,-0.29),trim).basis = emitter_axis
		_tube(holder,0.195,0.24,1.34,Vector3(x,0.12,-1.17),steel).basis = emitter_axis
		_tube(holder,0.24,0.21,0.37,Vector3(x,0.12,-1.82),recess).basis = emitter_axis
		_tube(holder,0.153,0.153,0.033,Vector3(x,0.12,-2.016),pulse,true).basis = emitter_axis
		_block(holder,Vector3(0.17,0.07,0.67),Vector3(x,0.39,-0.15),armor)
	_block(holder,Vector3(0.85,0.29,0.57),Vector3(0,0.44,0.40),recess).rotation.x = -0.16
	_block(holder,Vector3(0.55,0.098,0.042),Vector3(0,0.45,0.11),pulse,true)
	return core

static func add_head_collision(body: CollisionObject3D,pose: Transform3D=Transform3D.IDENTITY) -> Array[CollisionShape3D]:
	var parts: Array[CollisionShape3D] = []
	for p: Array in HEAD_COLLISION_PARTS:
		parts.append(_box_collision(body,p[0],pose*Transform3D(Basis.IDENTITY,p[1])))
	return parts

static func _box_collision(body: CollisionObject3D,size: Vector3,pose: Transform3D) -> CollisionShape3D:
	var box := BoxShape3D.new()
	box.size = size
	var cs := CollisionShape3D.new()
	cs.shape = box
	cs.transform = pose
	body.add_child(cs)
	return cs

static func _paint(color: Color,glowing: bool=false) -> Material:
	var key := Color(color,0.90) if glowing or color==COLOR_PULSE else color
	if not _mat.has(key):
		var material := StandardMaterial3D.new()
		material.albedo_color = color
		material.roughness = 0.68
		if glowing or color==COLOR_PULSE:
			material.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
		_mat[key] = material
	return _mat[key]

static func _block(parent: Node3D,size: Vector3,at: Vector3,color: Color,glowing: bool=false) -> MeshInstance3D:
	var node := MeshInstance3D.new()
	var key := [size,color,glowing]
	if not _box_meshes.has(key):
		var box := BoxMesh.new()
		box.size = size
		box.material = _paint(color,glowing)
		_box_meshes[key] = box
	node.mesh = _box_meshes[key]
	node.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	node.position = at
	parent.add_child(node)
	return node

static func _tube(parent: Node3D,upper: float,lower: float,height: float,at: Vector3,color: Color,glowing: bool=false) -> MeshInstance3D:
	var node := MeshInstance3D.new()
	var key := [upper,lower,height,color,glowing]
	if not _tube_meshes.has(key):
		var tube := CylinderMesh.new()
		tube.top_radius = upper
		tube.bottom_radius = lower
		tube.height = height
		tube.radial_segments = 10
		tube.rings = 1
		tube.material = _paint(color,glowing)
		_tube_meshes[key] = tube
	node.mesh = _tube_meshes[key]
	node.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	node.position = at
	parent.add_child(node)
	return node
