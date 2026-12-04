extends CharacterBody3D
## A small independent wildlife controller. These animals aren't arena
## enemies, score targets, squad members or valid finisher/Deadlock locks.
signal defeated

const Art = preload("res://scripts/basin_fauna_meshes.gd")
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
static var _paint: Material
static var _emitter: Material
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
	# Match the projecting head and rump to the lofted anatomy. Do not put a
	# single oversized box across empty spaces between legs, tail or wings.
	if species == TERRITORIAL:
		_add_body_lobe(Vector3(0,.60,-.58),.26)
		_add_body_lobe(Vector3(0,.81,.59),.32)
	elif species == DEFENSIVE:
		_add_body_lobe(Vector3(0,.66,-.89),.35)
		_add_body_lobe(Vector3(0,.78,.68),.37)
	else:
		_add_body_lobe(Vector3(0,.65,-.36),.13)
	_build_visual()
	# These groups exist only for fauna-specific queries, not ordinary squad logic.
	add_to_group(&"basin_fauna")
	set_physics_process(enabled and _simulating)

func _add_body_lobe(at: Vector3, radius: float) -> void:
	var fit := CollisionShape3D.new()
	var sphere := SphereShape3D.new()
	sphere.radius = radius
	fit.shape = sphere
	fit.position = at
	add_child(fit)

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
	var strike := (1.0 - _windup/(.42 if species==TERRITORIAL else .55))*warn
	match species:
		TERRITORIAL:
			_rig.rotation.x = -.16 * warn + .31 * pow(strike,4.0)
			_rig.position.z = -.29 * pow(strike,5.0)
		DEFENSIVE:
			_rig.rotation.x = .23 * warn - .34 * pow(strike,6.0)
			_rig.position.z = -.24 * pow(strike,5.0)
		PASSIVE:
			_rig.rotation.x = -.11 * intensity - .035 * cos(_phase*1.35)
			_rig.position.y += .29 * smoothstep(.22,.95,intensity)
	for i in _limbs.size():
		var side := -1.0 if i%2==0 else 1.0
		var row := float(i >> 1)
		var cycle := _phase + float(i%2)*PI + row*PI
		if species==PASSIVE:
			var flutter := sin(_phase*(1.38+row*.09) - row*.85)
			_limbs[i].rotation.z = side*(.14 + flutter*(.25+.39*intensity))
			_limbs[i].rotation.y = side*(.09*flutter - row*.16)
		elif species==TERRITORIAL:
			_limbs[i].rotation.x = sin(cycle)*.30*intensity - (.15 if row==1.0 else -.08)*warn
			_limbs[i].rotation.z = side*(.10*intensity*cos(cycle)+warn*.095)
		else:
			_limbs[i].rotation.x = sin(cycle)*.21*intensity + (.17 if row==1.0 else -.05)*warn
			_limbs[i].position.y = (.60 + row*.05) + maxf(0.0,cos(cycle))*.11*intensity

func _build_visual() -> void:
	_rig = Node3D.new()
	_rig.name = "FaunaSilhouette"
	add_child(_rig)
	if _paint==null:
		var materials := Art.palette()
		_paint = materials[0]
		_emitter = materials[1]
	if not _meshes.has(species):
		_meshes[species] = Art.build(species)
	var art: Dictionary = _meshes[species]
	var torso := MeshInstance3D.new()
	torso.name = "Body"
	torso.mesh = art.body
	torso.material_override = _paint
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
