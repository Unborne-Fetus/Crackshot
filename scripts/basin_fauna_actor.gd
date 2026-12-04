extends CharacterBody3D
## A small independent wildlife controller. These animals aren't arena
## enemies, score targets, squad members or valid finisher/Deadlock locks.
signal defeated

const TERRITORIAL := 0
const DEFENSIVE := 1
const PASSIVE := 2
enum State { ROAM, CHASE, WINDUP, FLEE, RETURN, DOWN }
const SPECIES_NAMES := ["EMBERBACK", "GLASSHORN", "LUMAWING"]
const HEALTH := [105.0, 79.0, 34.0]
const MOVE_SPEED := [5.55, 4.55, 6.3]
const HEIGHTS := [1.42, 1.53, 1.03]
const RADII := [.53, .49, .35]
const BODY_HEAVE := [.055, .038, .105]
const ROAM_RADIUS := 13.0
const TERRITORY_RADIUS := 27.0
const LEASH := 34.0
const PROVOKED_TIME := 14.0
const WATER_CUTOFF := -2.62
const ROOF_GUARD_MASK := 16
const SCAN_DIRECTIONS := [0.0, .45, -.45, .94, -.94, 1.55, -1.55, 2.45, -2.45]
static var _meshes: Dictionary = {}
static var _paint: StandardMaterial3D
static var _emitter: StandardMaterial3D
var species := TERRITORIAL
var species_name := "EMBERBACK"
var home := Vector3.ZERO
var max_health := 105.0
var health := 105.0
var enabled := true
var behavior_state := State.ROAM
var player: Node3D
var _is_configured := false
var _simulating := true
var _provoked := 0.0
var _flee := 0.0
var _windup := 0.0
var _cooldown := 0.0
var _sense_at := 0.0
var _visible := false
var _steer_at := 0.0
var _steer := Vector3.ZERO
var _roam_pick := 0
var _roam_at := 0.0
var _roam_target := Vector3.ZERO
var _phase := 0.0
var _rig: Node3D
var _signal_mesh: MeshInstance3D
var _limbs: Array[MeshInstance3D] = []

func configure(kind: int, where: Vector3, actor: Node3D) -> void:
	# Can be called before insertion; the saved home is in world coordinates.
	species = clampi(kind,TERRITORIAL,PASSIVE)
	species_name = SPECIES_NAMES[species]
	home = where
	player = actor
	_is_configured = true
	if is_node_ready():
		_assemble()

func _ready() -> void:
	collision_layer = 2
	collision_mask = 1 | ROOF_GUARD_MASK
	floor_snap_length = .22
	floor_max_angle = deg_to_rad(44.0)
	if _is_configured:
		_assemble()
	else:
		set_physics_process(false)

func _assemble() -> void:
	if is_instance_valid(_rig):
		return
	global_position = home
	global_rotation.y = fposmod(home.x*.17+home.z*.39,TAU)
	_roam_target = home
	_roam_at = 0.1+fposmod(home.x*.13+home.z*.25,1.2)
	_sense_at = fposmod(home.x*.037+home.z*.052,.21)
	max_health = HEALTH[species]
	health = max_health
	var fit := CollisionShape3D.new()
	var hull := CapsuleShape3D.new()
	hull.height = HEIGHTS[species]
	hull.radius = RADII[species]
	fit.shape = hull
	fit.position = Vector3.UP*(hull.height*.5)
	add_child(fit)
	_build_visual()
	# These groups exist only for fauna-specific queries, not ordinary squad logic.
	add_to_group(&"basin_fauna")
	set_physics_process(enabled and _simulating)

func set_simulating(value: bool) -> void:
	if _simulating==value:
		return
	_simulating = value
	if is_node_ready() and _is_configured:
		set_physics_process(enabled and value)
	if not value:
		velocity = Vector3.ZERO
		_windup = 0.0
		_visible = false
		_sense_at = 0.0

func aim_point() -> Vector3:
	return global_position+Vector3.UP*(float(HEIGHTS[species])*.62)

func take_damage(amount: float) -> void:
	if not enabled or not _is_configured or amount<=0.0:
		return
	health = maxf(0.0,health-amount)
	if health<=0.0:
		enabled = false
		behavior_state = State.DOWN
		velocity = Vector3.ZERO
		collision_layer = 0
		collision_mask = 0
		set_physics_process(false)
		defeated.emit()
		if is_instance_valid(_rig) and not is_queued_for_deletion():
			var defeat := create_tween().set_parallel(true)
			defeat.tween_property(_rig,"rotation:z",1.31,.34).set_trans(Tween.TRANS_CUBIC).set_ease(Tween.EASE_OUT)
			defeat.tween_property(_rig,"position:y",-.19,.42)
			defeat.chain().tween_callback(hide).set_delay(.80)
		return
	match species:
		DEFENSIVE:
			_provoked = PROVOKED_TIME
			_sense_at = 0.0
		PASSIVE:
			_flee = 4.2
			_steer_at = 0.0

func _target_available() -> bool:
	if not is_instance_valid(player) or not player is CollisionObject3D or not player.is_inside_tree():
		return false
	var hp: Variant = player.get(&"health")
	var moving: Variant = player.get(&"active")
	return (hp==null or float(hp)>0.0) and (moving==null or moving==true)

func _target_center() -> Vector3:
	return player.global_position+Vector3.UP*(.56 if player.get(&"is_crouched")==true else .88)

func _sees_target() -> bool:
	if not _target_available():
		return false
	var eye := aim_point()
	var target := _target_center()
	if absf(target.y-eye.y)>4.5:
		return false
	var query := PhysicsRayQueryParameters3D.create(eye,target,1,[get_rid()])
	query.hit_from_inside = true
	return get_world_3d().direct_space_state.intersect_ray(query).get("collider")==player

func _physics_process(delta: float) -> void:
	if not enabled or not _is_configured:
		return
	_provoked = maxf(0.0,_provoked-delta)
	_flee = maxf(0.0,_flee-delta)
	_cooldown = maxf(0.0,_cooldown-delta)
	_sense_at -= delta
	var actor_near := _target_available()
	var offset := player.global_position-global_position if actor_near else Vector3.ZERO
	var vertical := absf(offset.y)
	offset.y = 0.0
	var distance := offset.length() if actor_near else INF
	var from_home := global_position-home
	from_home.y = 0.0
	var territory := from_home.length()
	var sense_limit := (10.0 if species==PASSIVE else TERRITORY_RADIUS)
	if not actor_near or distance>sense_limit or vertical>5.0:
		_visible = false
	elif _sense_at<=0.0:
		_sense_at = .16+fposmod(home.x*.06+home.z*.04,.10)
		_visible = _sees_target()
	var intent := Vector3.ZERO
	var heading := Vector3.ZERO
	var speed := 2.0
	if territory>LEASH:
		behavior_state = State.RETURN
		intent = -from_home.normalized()
		speed = 3.15
		_windup = 0.0
	elif species==PASSIVE and actor_near and ((_visible and distance<7.8) or _flee>0.0):
		behavior_state = State.FLEE
		intent = -offset.normalized()
		if intent.is_zero_approx():
			intent = global_basis.z
		# Bend away from the threat into the home tangent when near the limit.
		var outward := from_home.normalized()
		if territory>LEASH-5.0 and intent.dot(outward)>.12:
			intent = (intent-outward*maxf(.45,intent.dot(outward)+.2)).normalized()
		speed = MOVE_SPEED[species]
	elif species!=PASSIVE and actor_near and _visible and (species==TERRITORIAL or _provoked>0.0) and distance<sense_limit:
		var direction := offset.normalized()
		heading = direction
		var reach := 2.05 if species==DEFENSIVE else 2.45
		if _windup>0.0:
			behavior_state = State.WINDUP
			_windup = maxf(0.0,_windup-delta)
			if _windup<=0.0:
				# The target may dodge or duck behind real cover during a telegraph.
				if distance<=reach and vertical<1.2 and _sees_target() and player.has_method(&"take_damage"):
					player.call(&"take_damage",12.0 if species==TERRITORIAL else 8.0)
				_cooldown = 1.45 if species==TERRITORIAL else 1.85
		elif distance<reach*.93 and vertical<1.05 and _cooldown<=0.0:
			behavior_state = State.WINDUP
			_windup = .42 if species==TERRITORIAL else .55
		else:
			behavior_state = State.CHASE
			if distance>reach*.79:
				intent = direction
				speed = MOVE_SPEED[species]
	else:
		_windup = 0.0
		if territory>ROAM_RADIUS*1.55:
			behavior_state = State.RETURN
			intent = -from_home.normalized()
			speed = 3.15
		else:
			behavior_state = State.ROAM
			_roam_at -= delta
			if _roam_at<=0.0:
				_roam_pick += 1
				var angle := fposmod(home.x*.085+home.z*.049+float(_roam_pick)*2.39996,TAU)
				var radius := (0.31+fposmod(float(_roam_pick)*.171,.69))*ROAM_RADIUS
				_roam_target = home+Vector3(cos(angle),0,sin(angle))*radius
				_roam_at = 4.6+fposmod(float(_roam_pick)*.77,2.7)
				_steer_at = 0.0
			intent = _roam_target-global_position
			intent.y = 0.0
			if intent.length_squared()<1.2:
				intent = Vector3.ZERO
			else:
				intent = intent.normalized()
	if not intent.is_zero_approx():
		intent = _safe_step(intent,delta)
	else:
		_steer_at = 0.0
	if heading.is_zero_approx():
		heading = intent
	if heading.length_squared()>.07:
		global_rotation.y = lerp_angle(global_rotation.y,atan2(-heading.x,-heading.z),1.0-exp(-11.0*delta))
	var wanted := intent*speed
	velocity.x = move_toward(velocity.x,wanted.x,20.0*delta)
	velocity.z = move_toward(velocity.z,wanted.z,20.0*delta)
	var drift := Vector3(velocity.x,0.0,velocity.z)
	if is_on_floor() and drift.length_squared()>1.30:
		# The cached preferred direction can turn before the moving body
		# has actually braked. Protect the current drift as well, rather
		# than coasting over the edge while resolving that turn.
		var brake_look := .38+minf(.78,drift.length()*.12)
		if not _has_footing(global_position+drift.normalized()*brake_look):
			velocity.x = 0.0
			velocity.z = 0.0
			_steer_at = 0.0
	velocity.y = -.22 if is_on_floor() else maxf(-21.0,velocity.y-18.0*delta)
	move_and_slide()
	_update_rig(delta)

func _safe_step(wanted: Vector3,delta: float) -> Vector3:
	if not is_on_floor():
		return Vector3.ZERO
	_steer_at -= delta
	if _steer_at>0.0 and _steer.dot(wanted)>.77:
		return _steer
	_steer_at = .14
	_steer = Vector3.ZERO
	var at := global_position
	var world := get_world_3d().direct_space_state
	var exclude: Array[RID] = [get_rid()]
	if is_instance_valid(player) and player is CollisionObject3D:
		exclude.append((player as CollisionObject3D).get_rid())
	for turn: float in SCAN_DIRECTIONS:
		var next := wanted.rotated(Vector3.UP,turn)
		var point := at+next*(1.12+minf(.95,Vector2(velocity.x,velocity.z).length()*.15))
		var front := PhysicsRayQueryParameters3D.create(at+Vector3.UP*.48,point+Vector3.UP*.48,1|ROOF_GUARD_MASK,exclude)
		if not world.intersect_ray(front).is_empty():
			continue
		if not _has_footing(point):
			continue
		_steer = next
		break
	return _steer

func _has_footing(point: Vector3) -> bool:
	var exclude: Array[RID] = [get_rid()]
	if is_instance_valid(player) and player is CollisionObject3D:
		exclude.append((player as CollisionObject3D).get_rid())
	var query := PhysicsRayQueryParameters3D.create(point+Vector3.UP*.95,point-Vector3.UP*.95,1,exclude)
	var floor_hit := get_world_3d().direct_space_state.intersect_ray(query)
	if floor_hit.is_empty() or float(floor_hit.position.y)<WATER_CUTOFF or float(floor_hit.normal.y)<.68:
		return false
	var rise := float(floor_hit.position.y)-global_position.y
	return rise>=-.72 and rise<=.84

func _update_rig(delta: float) -> void:
	var velocity_2d := Vector2(velocity.x,velocity.z).length()
	_phase += delta*(4.0+velocity_2d*2.05)
	var intensity := smoothstep(.10,4.3,velocity_2d)
	var warn := 1.0 if behavior_state==State.WINDUP else 0.0
	_rig.position.y = float(BODY_HEAVE[species])*sin(_phase*(1.0 if species==PASSIVE else 2.0))*(.32+.68*intensity)
	_rig.rotation.x = -.15*warn + .04*intensity
	if is_instance_valid(_signal_mesh):
		_signal_mesh.scale = Vector3.ONE*(1.0+warn*(.25+.10*sin(_phase*1.6)))
	for i in _limbs.size():
		var side := -1.0 if i%2==0 else 1.0
		if species==PASSIVE:
			_limbs[i].rotation.z = side*(.12+sin(_phase*1.38)*(.24+.21*intensity))
		else:
			_limbs[i].rotation.x = sin(_phase+float(i%2)*PI+float(i/2)*1.8)*.42*intensity+.09*warn

func _build_visual() -> void:
	_rig = Node3D.new()
	_rig.name = "FaunaSilhouette"
	add_child(_rig)
	if not _meshes.has(species):
		_meshes[species] = _design(species)
	var art: Dictionary = _meshes[species]
	var torso := MeshInstance3D.new()
	torso.name = "Body"
	torso.mesh = art.body
	torso.material_override = _paint
	torso.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	_rig.add_child(torso)
	_signal_mesh = MeshInstance3D.new()
	_signal_mesh.name = "Bioluminescence"
	_signal_mesh.mesh = art.light
	_signal_mesh.material_override = _emitter
	_signal_mesh.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	_rig.add_child(_signal_mesh)
	for component: Array in art.limbs:
		var limb := MeshInstance3D.new()
		limb.mesh = component[0]
		limb.position = component[1]
		limb.material_override = _paint
		limb.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		_limbs.append(limb)
		_rig.add_child(limb)

static func _design(kind: int) -> Dictionary:
	if _paint==null:
		_paint = StandardMaterial3D.new()
		_paint.vertex_color_use_as_albedo = true
		_paint.roughness = .80
		_emitter = StandardMaterial3D.new()
		_emitter.vertex_color_use_as_albedo = true
		_emitter.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	var sphere := SphereMesh.new()
	sphere.radius = .5
	sphere.height = 1.0
	sphere.radial_segments = 9
	sphere.rings = 4
	var bevel := PrismMesh.new()
	bevel.size = Vector3.ONE
	var box := BoxMesh.new()
	box.size = Vector3.ONE
	var spike := CylinderMesh.new()
	spike.top_radius = .025
	spike.bottom_radius = .50
	spike.height = 1.0
	spike.radial_segments = 5
	spike.rings = 1
	var body := []
	var light := []
	var limbs := []
	if kind==TERRITORIAL:
		var ash := Color("#392b3b")
		var oxblood := Color("#844a48")
		var bronze := Color("#b97a4f")
		body.append([sphere,Vector3(.93,.75,1.70),Vector3(0,.76,.10),ash])
		body.append([sphere,Vector3(.80,.61,.69),Vector3(0,.75,-.81),oxblood])
		body.append([box,Vector3(.66,.26,.62),Vector3(0,.59,-1.13),ash])
		for i in 4:
			body.append([bevel,Vector3(.58-.070*i,.31,.37),Vector3(0,1.13-.041*i,-.46+.34*i),bronze,Vector3(.36,0,0)])
		body.append([spike,Vector3(.25,.77,.23),Vector3(0,.66,1.13),oxblood,Vector3(PI*.5,0,-.31)])
		for side: float in [-1.0,1.0]:
			body.append([spike,Vector3(.14,.49,.14),Vector3(side*.34,.55,-1.28),bronze,Vector3(-.65,0,side*.51)])
			light.append([sphere,Vector3(.10,.08,.11),Vector3(side*.29,.83,-1.07),Color("#ff783f")])
		for fore: float in [-1.0,1.0]:
			for side: float in [-1.0,1.0]:
				var shape := _fuse([[sphere,Vector3(.27,.55,.37),Vector3(0,-.18,0),ash],
					[box,Vector3(.24,.13,.34),Vector3(0,-.52,-.09),oxblood]])
				limbs.append([shape,Vector3(side*.37,.57,fore*.56)])
	elif kind==DEFENSIVE:
		var shell := Color("#4f5779")
		var iris := Color("#896da4")
		var flute := Color("#537d8c")
		body.append([sphere,Vector3(1.22,.86,1.14),Vector3(0,.76,.06),shell])
		body.append([sphere,Vector3(1.05,.41,1.09),Vector3(0,1.12,.08),iris])
		body.append([sphere,Vector3(.55,.49,.56),Vector3(0,.75,-.55),flute])
		body.append([bevel,Vector3(.61,.15,.42),Vector3(0,.55,-.71),shell])
		for side: float in [-1.0,1.0]:
			for j in 2:
				body.append([spike,Vector3(.15,.68-.13*j,.16),Vector3(side*(.23+.18*j),1.24,.18-.30*j),iris,Vector3(.34+j*.19,0,side*-.75)])
				light.append([sphere,Vector3(.08,.22,.10),Vector3(side*(.30+.17*j),1.23,-.02-.27*j),Color("#69fae8"),Vector3(.25,0,side*-.65)])
			light.append([sphere,Vector3(.08,.075,.08),Vector3(side*.16,.81,-.79),Color("#a6ffdd")])
		for fore: float in [-1.0,1.0]:
			for side: float in [-1.0,1.0]:
				var leg := _fuse([[spike,Vector3(.27,.61,.25),Vector3(side*.10,-.17,.04),iris,Vector3(.18,0,side*.60)],
					[box,Vector3(.22,.12,.37),Vector3(side*.19,-.43,-.02),flute]])
				limbs.append([leg,Vector3(side*.42,.49,fore*.32)])
	else:
		var pearl := Color("#bde9a8")
		var moss := Color("#44827e")
		var mist := Color("#78c6a7")
		body.append([sphere,Vector3(.37,.42,.89),Vector3(0,.58,0),moss])
		body.append([sphere,Vector3(.39,.35,.43),Vector3(0,.65,-.38),pearl])
		body.append([spike,Vector3(.12,.79,.12),Vector3(0,.57,.56),moss,Vector3(PI*.5,0,0)])
		body.append([bevel,Vector3(.25,.36,.22),Vector3(0,.74,.42),mist,Vector3(.03,0,.18)])
		for side: float in [-1.0,1.0]:
			light.append([sphere,Vector3(.097,.10,.097),Vector3(side*.12,.71,-.55),Color("#fcffba")])
			for i in 3:
				light.append([sphere,Vector3(.059,.035,.063),Vector3(side*.11,.746,.18-.11*i),Color("#93ffbf")])
			var wing := _fuse([[bevel,Vector3(.61,.075,.78),Vector3(side*.30,0,.03),mist,Vector3(.06,side*.24,0)],
				[bevel,Vector3(.53,.044,.54),Vector3(side*.63,.02,.10),pearl,Vector3(0,side*.39,side*.08)],
				[bevel,Vector3(.31,.045,.47),Vector3(side*.28,-.03,.27),moss,Vector3(.10,side*.12,0)]])
			limbs.append([wing,Vector3(side*.14,.67,-.03)])
	return {"body":_fuse(body),"light":_fuse(light),"limbs":limbs}

static func _fuse(parts: Array) -> ArrayMesh:
	var tool := SurfaceTool.new()
	tool.begin(Mesh.PRIMITIVE_TRIANGLES)
	for row: Array in parts:
		var piece: PrimitiveMesh = row[0]
		var dims: Vector3 = row[1]
		var offset: Vector3 = row[2]
		var tint: Color = row[3]
		var rot := Basis.from_euler(row[4]) if row.size()>4 else Basis.IDENTITY
		var arrays := piece.surface_get_arrays(0)
		var vertices: PackedVector3Array = arrays[Mesh.ARRAY_VERTEX]
		var normal: PackedVector3Array = arrays[Mesh.ARRAY_NORMAL]
		var ix: Variant = arrays[Mesh.ARRAY_INDEX]
		var ordered: bool = ix is PackedInt32Array and not ix.is_empty()
		var count: int = ix.size() if ordered else vertices.size()
		for i in count:
			var at: int = ix[i] if ordered else i
			tool.set_color(tint)
			tool.set_normal((rot*(normal[at]/dims)).normalized())
			tool.add_vertex(offset+rot*(vertices[at]*dims))
	return tool.commit()
