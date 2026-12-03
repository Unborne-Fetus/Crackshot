extends CharacterBody3D
## First-person locomotion with feet-local collision, steerable slides, and no weapon-driven movement.

signal health_changed(value: float)
signal died

const WALK_SPEED := 8.2
const SPRINT_SPEED := 12.2
const CROUCH_SPEED := 4.15
const SLIDE_MIN_SPEED := 8.8
const SLIDE_ENTRY_SPEED := 13.7
const SLIDE_MAX_TIME := 0.77
const GROUND_ACCEL := 47.0
const GROUND_BRAKE := 58.0
const AIR_ACCEL := 14.5
const GRAVITY := 26.0
const JUMP_SPEED := 8.1
const COYOTE_TIME := 0.115
const JUMP_BUFFER_TIME := 0.12
const BODY_RADIUS := 0.34
const STAND_HEIGHT := 1.82
const CROUCH_HEIGHT := 1.08
const EYE_STANDING := 1.65
const EYE_LOW := 0.93

@export_range(0.0005, 0.008, 0.0001) var look_sensitivity := 0.00205
@export_range(55.0, 100.0, 1.0) var base_fov := 76.0
@export var camera_motion := true

var active := true:
	set(value):
		if active and not value:
			# Buffered presses belong to the active input session, not the pause menu.
			_jump_buffer = 0.0
		active = value
var health := 100.0
var camera: Camera3D
var movement_state := "READY"
var is_sprinting := false
var is_sliding := false
var is_crouched := false

var _head: Node3D
var _body_shape: CollisionShape3D
var _capsule: CapsuleShape3D
var _stand_probe: CapsuleShape3D
var _pitch := 0.0
var _slide_time := 0.0
var _jump_buffer := 0.0
var _coyote := 0.0
var _landing_dip := 0.0
var _step_phase := 0.0
var _sprint_recovery := 0.0

func _ready() -> void:
	add_to_group("player")
	floor_snap_length = 0.32
	floor_max_angle = deg_to_rad(52.0)
	_body_shape = CollisionShape3D.new()
	_body_shape.name = "BodyCapsule"
	_capsule = CapsuleShape3D.new()
	_capsule.radius = BODY_RADIUS
	_capsule.height = STAND_HEIGHT
	_body_shape.shape = _capsule
	_body_shape.position.y = STAND_HEIGHT * 0.5
	add_child(_body_shape)
	_stand_probe = CapsuleShape3D.new()
	_stand_probe.radius = BODY_RADIUS - 0.016
	_stand_probe.height = STAND_HEIGHT - 0.06

	_head = Node3D.new()
	_head.name = "Eyes"
	_head.position.y = EYE_STANDING
	add_child(_head)
	camera = Camera3D.new()
	camera.name = "ViewCamera"
	camera.fov = base_fov
	camera.near = 0.045
	camera.far = 160.0
	_head.add_child(camera)
	camera.current = true

func _unhandled_input(event: InputEvent) -> void:
	if not active or Input.mouse_mode != Input.MOUSE_MODE_CAPTURED:
		return
	if event is InputEventMouseMotion:
		rotation.y = wrapf(rotation.y - event.relative.x * look_sensitivity, -PI, PI)
		_pitch = clampf(_pitch - event.relative.y * look_sensitivity, deg_to_rad(-86.0), deg_to_rad(86.0))
		_head.rotation.x = _pitch

func _physics_process(delta: float) -> void:
	if not active:
		return
	var was_grounded := is_on_floor()
	var move_input := Input.get_vector("move_left", "move_right", "move_forward", "move_back")
	var facing := transform.basis
	var wish := (facing.x * move_input.x + facing.z * move_input.y).limit_length()
	var horizontal := Vector3(velocity.x, 0.0, velocity.z)
	var speed_before := horizontal.length()
	var crouch_held := Input.is_action_pressed("crouch")
	var sprint_held := Input.is_action_pressed("sprint")
	var wants_forward := move_input.y < -0.24
	_sprint_recovery = maxf(0.0, _sprint_recovery - delta)
	_jump_buffer = JUMP_BUFFER_TIME if Input.is_action_just_pressed("jump") else maxf(0.0, _jump_buffer - delta)
	_coyote = COYOTE_TIME if was_grounded else maxf(0.0, _coyote - delta)

	if Input.is_action_just_pressed("crouch") and was_grounded and speed_before >= SLIDE_MIN_SPEED and (is_sprinting or sprint_held):
		is_sliding = true
		_slide_time = SLIDE_MAX_TIME
		horizontal = horizontal.normalized() * maxf(speed_before, SLIDE_ENTRY_SPEED)
	if is_sliding:
		_slide_time -= delta
		if _slide_time <= 0.0 or not crouch_held or not was_grounded or speed_before < CROUCH_SPEED * 1.22:
			is_sliding = false

	_set_low(crouch_held or is_sliding)
	is_sprinting = sprint_held and wants_forward and not is_crouched and not is_sliding and _sprint_recovery <= 0.0
	if is_sliding:
		# Steer without replacing speed or snapping the camera to the slide direction.
		if wish.length_squared() > 0.0025 and horizontal.normalized().dot(wish.normalized()) > -0.70:
			var blended := horizontal.normalized().lerp(wish.normalized(), minf(delta * 3.6, 0.22))
			if blended.length_squared() > 0.004:
				horizontal = blended.normalized() * horizontal.length()
		horizontal = horizontal.move_toward(Vector3.ZERO, delta * 6.4)
	elif was_grounded:
		var target_speed := CROUCH_SPEED if is_crouched else (SPRINT_SPEED if is_sprinting else WALK_SPEED)
		var accel := GROUND_ACCEL if wish.length_squared() > 0.0001 else GROUND_BRAKE
		horizontal = horizontal.move_toward(wish * target_speed, delta * accel)
	elif wish.length_squared() > 0.0025:
		# Air control preserves any earned launch speed, and still lets you steer.
		var air_cap := maxf(SPRINT_SPEED if is_sprinting else WALK_SPEED, horizontal.length())
		var target := wish * air_cap
		horizontal = horizontal.move_toward(target, AIR_ACCEL * delta)

	if _jump_buffer > 0.0 and _coyote > 0.0:
		velocity.y = JUMP_SPEED
		_jump_buffer = 0.0
		_coyote = 0.0
		is_sliding = false
	elif not was_grounded:
		velocity.y -= GRAVITY * delta
	elif velocity.y < 0.0:
		velocity.y = -0.2

	velocity.x = horizontal.x
	velocity.z = horizontal.z
	var vertical_before := velocity.y
	move_and_slide()
	var grounded_now := is_on_floor()
	if grounded_now and not was_grounded:
		_landing_dip = minf(0.071, absf(vertical_before) * 0.0042)
	_update_camera(delta, grounded_now)
	_update_movement_label(grounded_now)

func _set_low(low: bool) -> void:
	if is_crouched == low:
		return
	if not low and not _ceiling_clear():
		return
	is_crouched = low
	var height := CROUCH_HEIGHT if low else STAND_HEIGHT
	_capsule.height = height
	_body_shape.position.y = height * 0.5

func _ceiling_clear() -> bool:
	var query := PhysicsShapeQueryParameters3D.new()
	query.shape = _stand_probe
	query.transform = Transform3D(Basis.IDENTITY, global_position + Vector3(0.0, STAND_HEIGHT * 0.5 + 0.006, 0.0))
	query.collision_mask = collision_mask
	query.exclude = [get_rid()]
	return get_world_3d().direct_space_state.intersect_shape(query, 1).is_empty()

func _update_camera(delta: float, grounded_now: bool) -> void:
	var planar_speed := Vector2(velocity.x, velocity.z).length()
	var gait_amount := 0.0
	if grounded_now and not is_sliding and camera_motion:
		_step_phase = fmod(_step_phase + planar_speed * 1.47 * delta, TAU)
		gait_amount = sin(_step_phase) * minf(planar_speed / SPRINT_SPEED, 1.0) * (0.013 if is_crouched else 0.025)
	_landing_dip = move_toward(_landing_dip, 0.0, delta * 0.51)
	var eye_y := EYE_LOW if is_crouched else EYE_STANDING
	var next_eye_y := lerpf(_head.position.y, eye_y + gait_amount - (_landing_dip if camera_motion else 0.0), 1.0 - exp(-17.0 * delta))
	if is_crouched and next_eye_y > EYE_LOW + 0.06:
		# The capsule lowers instantly; don't let the smoothing send the camera
		# through a low overhang when we crouch or slide at the last moment.
		var ceiling_ray := PhysicsRayQueryParameters3D.create(
			global_position + Vector3.UP * EYE_LOW,
			global_position + Vector3.UP * (next_eye_y + 0.07),
			collision_mask,
			[get_rid()]
		)
		var overhead := get_world_3d().direct_space_state.intersect_ray(ceiling_ray)
		if not overhead.is_empty():
			var ceiling_point: Vector3 = overhead["position"]
			next_eye_y = maxf(EYE_LOW, ceiling_point.y - global_position.y - 0.07)
	_head.position.y = next_eye_y
	var target_fov := base_fov
	if camera_motion:
		if is_sliding:
			target_fov += 9.0
		elif is_sprinting:
			target_fov += 7.0
	var roll_goal := deg_to_rad(3.0) if is_sliding and camera_motion else 0.0
	camera.rotation.z = lerpf(camera.rotation.z, roll_goal, 1.0 - exp(-13.0 * delta))
	camera.fov = lerpf(camera.fov, target_fov, 1.0 - exp(-11.0 * delta))

func _update_movement_label(grounded_now: bool) -> void:
	if not grounded_now:
		movement_state = "AIRBORNE"
	elif is_sliding:
		movement_state = "SLIDE"
	elif is_crouched:
		movement_state = "CROUCH"
	elif is_sprinting:
		movement_state = "SPRINT"
	elif Vector2(velocity.x, velocity.z).length_squared() > 0.25:
		movement_state = "WALK"
	else:
		movement_state = "READY"

func interrupt_sprint(seconds: float = 0.28) -> void:
	_sprint_recovery = maxf(_sprint_recovery, seconds)
	is_sprinting = false

func take_damage(amount: float) -> void:
	if not active or health <= 0.0 or amount <= 0.0:
		return
	health = maxf(0.0, health - amount)
	health_changed.emit(health)
	if health <= 0.0:
		active = false
		velocity = Vector3.ZERO
		died.emit()

func reset_player(at: Vector3) -> void:
	global_position = at
	rotation = Vector3.ZERO
	velocity = Vector3.ZERO
	health = 100.0
	_pitch = 0.0
	_slide_time = 0.0
	_jump_buffer = 0.0
	_coyote = 0.0
	_landing_dip = 0.0
	_step_phase = 0.0
	_sprint_recovery = 0.0
	is_sliding = false
	is_sprinting = false
	is_crouched = false
	movement_state = "READY"
	if is_instance_valid(_capsule):
		_capsule.height = STAND_HEIGHT
		_body_shape.position.y = STAND_HEIGHT * 0.5
		_head.position.y = EYE_STANDING
		_head.rotation = Vector3.ZERO
		camera.rotation = Vector3.ZERO
		camera.fov = base_fov
	active = true
	health_changed.emit(health)
