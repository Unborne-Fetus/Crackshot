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
const JUMP_SPEED := 9.35
const AIR_JUMP_SPEED := 7.35
const COYOTE_TIME := 0.115
const JUMP_BUFFER_TIME := 0.12
const BODY_RADIUS := 0.34
const STAND_HEIGHT := 1.82
const CROUCH_HEIGHT := 1.08
const EYE_STANDING := 1.65
const EYE_LOW := 0.93
const MAX_SPEED_FOV := 4.5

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
var aim_fov: float = 0.0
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
var _air_jump_available := true
var _landing_dip := 0.0
var _step_phase := 0.0
var _sprint_recovery := 0.0
var _camera_previous_position: Vector3
var _camera_current_position: Vector3
var _camera_roll := 0.0
var _hold_camera_below_ceiling := false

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
	camera.top_level = true
	_head.add_child(camera)
	camera.current = true
	_reset_view_samples()

func _unhandled_input(event: InputEvent) -> void:
	if not active or Input.mouse_mode != Input.MOUSE_MODE_CAPTURED:
		return
	if event is InputEventMouseMotion:
		_apply_mouse_motion(event)

func _apply_mouse_motion(event: InputEventMouseMotion) -> void:
	# Pixel-space input is independent of the browser's stretched viewport.
	var motion := event.screen_relative
	var focal_scale := tan(deg_to_rad(camera.fov * 0.5)) / tan(deg_to_rad(base_fov * 0.5))
	var sensitivity := look_sensitivity * clampf(focal_scale, 0.26, 1.0)
	rotation.y = wrapf(rotation.y - motion.x * sensitivity, -PI, PI)
	_pitch = clampf(_pitch - motion.y * sensitivity, deg_to_rad(-86.0), deg_to_rad(86.0))
	_head.rotation.x = _pitch
	_render_view()

func _process(_delta: float) -> void:
	if active:
		_render_view()

func _render_view() -> void:
	# Interpolate translation only. Mouse look never waits for a physics sample.
	var position_alpha := clampf(Engine.get_physics_interpolation_fraction(), 0.0, 1.0)
	var eye_position := _camera_previous_position.lerp(_camera_current_position, position_alpha)
	camera.global_transform = Transform3D(_head.global_basis * Basis(Vector3.BACK, _camera_roll), eye_position)

func _reset_view_samples() -> void:
	_camera_previous_position = _head.global_position
	_camera_current_position = _camera_previous_position
	_render_view()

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
	var jump_pressed := Input.is_action_just_pressed("jump")
	_sprint_recovery = maxf(0.0, _sprint_recovery - delta)
	_jump_buffer = maxf(0.0, _jump_buffer - delta)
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

	if _coyote > 0.0 and (jump_pressed or _jump_buffer > 0.0):
		velocity.y = JUMP_SPEED
		_jump_buffer = 0.0
		_coyote = 0.0
		is_sliding = false
	elif jump_pressed and _air_jump_available and not _landing_within_buffer():
		# Only a fresh airborne press can spend the second jump; a stored
		# landing press never qualifies. Do not alter planar momentum.
		velocity.y = maxf(AIR_JUMP_SPEED, minf(velocity.y + 1.2, JUMP_SPEED + 0.4))
		_air_jump_available = false
		_jump_buffer = 0.0
	else:
		if jump_pressed:
			_jump_buffer = JUMP_BUFFER_TIME
		if not was_grounded:
			velocity.y -= GRAVITY * delta
		elif velocity.y < 0.0:
			velocity.y = -0.2

	velocity.x = horizontal.x
	velocity.z = horizontal.z
	var vertical_before := velocity.y
	move_and_slide()
	var grounded_now := is_on_floor()
	if grounded_now:
		_air_jump_available = true
	if grounded_now and not was_grounded:
		_landing_dip = minf(0.071, absf(vertical_before) * 0.0042)
	_update_camera(delta, grounded_now)
	_camera_previous_position = _camera_current_position
	_camera_current_position = _head.global_position
	if _hold_camera_below_ceiling:
		# Do not blend a higher, pre-overhang height back into a low opening.
		_camera_previous_position.y = minf(_camera_previous_position.y, _camera_current_position.y)
	_update_movement_label(grounded_now)

func _landing_within_buffer() -> bool:
	if velocity.y >= 0.0:
		return false
	var drop := -velocity.y * JUMP_BUFFER_TIME + 0.5 * GRAVITY * JUMP_BUFFER_TIME * JUMP_BUFFER_TIME
	var hit := KinematicCollision3D.new()
	return test_move(global_transform, Vector3.DOWN * drop, hit) and hit.get_normal().dot(Vector3.UP) >= cos(floor_max_angle)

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
	var animated_view := camera_motion and aim_fov <= 0.0
	if grounded_now and not is_sliding and animated_view:
		_step_phase = fmod(_step_phase + planar_speed * 1.47 * delta, TAU)
		gait_amount = sin(_step_phase) * minf(planar_speed / SPRINT_SPEED, 1.0) * (0.013 if is_crouched else 0.025)
	_landing_dip = move_toward(_landing_dip, 0.0, delta * 0.51)
	var eye_y := EYE_LOW if is_crouched else EYE_STANDING
	var next_eye_y := lerpf(_head.position.y, eye_y + gait_amount - (_landing_dip if animated_view else 0.0), 1.0 - exp(-17.0 * delta))
	_hold_camera_below_ceiling = false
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
			_hold_camera_below_ceiling = true
	_head.position.y = next_eye_y
	var target_fov := clampf(aim_fov, 12.0, base_fov) if aim_fov > 0.0 else base_fov
	if animated_view:
		target_fov += inverse_lerp(WALK_SPEED, SLIDE_ENTRY_SPEED, clampf(planar_speed, WALK_SPEED, SLIDE_ENTRY_SPEED)) * MAX_SPEED_FOV
	var roll_goal := deg_to_rad(1.5) if is_sliding and animated_view else 0.0
	_camera_roll = lerpf(_camera_roll, roll_goal, 1.0 - exp(-10.0 * delta))
	camera.fov = lerpf(camera.fov, target_fov, 1.0 - exp(-8.0 * delta))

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
	_air_jump_available = true
	_landing_dip = 0.0
	_step_phase = 0.0
	_sprint_recovery = 0.0
	aim_fov = 0.0
	is_sliding = false
	is_sprinting = false
	is_crouched = false
	movement_state = "READY"
	if is_instance_valid(_capsule):
		_capsule.height = STAND_HEIGHT
		_body_shape.position.y = STAND_HEIGHT * 0.5
		_head.position.y = EYE_STANDING
		_head.rotation = Vector3.ZERO
		_camera_roll = 0.0
		camera.fov = base_fov
		_reset_view_samples()
	active = true
	health_changed.emit(health)
