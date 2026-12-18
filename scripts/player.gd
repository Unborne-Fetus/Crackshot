extends CharacterBody3D
## First-person locomotion with feet-local collision, steerable slides, and no weapon-driven movement.

signal health_changed(value: float)
signal traversal_motion(kind: StringName, strength: float, lean: float)
signal damage_received(amount: float, bearing: Vector2)
signal died
signal footstep(gait: StringName)
signal ground_print_step(point: Vector3, direction: Vector3, left: bool, gait: StringName)
signal ledge_mantled(at: Vector3)
signal motorcycle_impact(speed: float)

const FIELD_AUDIO = preload("res://scripts/field_audio.gd")
const SURFACE_ACOUSTICS = preload("res://scripts/surface_acoustics.gd")
const LOWER_SUIT = preload("res://scripts/first_person_body.gd")
const SWIM_ART = preload("res://scripts/swim_presentation.gd")

const WALK_SPEED := 8.2
const SPRINT_SPEED := 13.4112 # 30 mph; 1 world unit = 1 metre.
const MOTORCYCLE_SPEED := 71.5264 # 160 mph; separate from on-foot sprint speed.
const MOTORCYCLE_ACCEL := 17.0
const MOTORCYCLE_NITROUS_SPEED := MOTORCYCLE_SPEED*1.15
const MOTORCYCLE_NITROUS_ACCEL := 26.0
const MOTORCYCLE_NITROUS_SECONDS := 4.0
const MOTORCYCLE_NITROUS_REFILL_SECONDS := 8.0
const MOTORCYCLE_NITROUS_COAST := 10.0
const MOTORCYCLE_BRAKE := 24.0
const MOTORCYCLE_HIGH_SPEED_BRAKE := 40.0
const MOTORCYCLE_REVERSE_SPEED := 7.15264 # 16 mph, for maneuvering rather than ramming.
const MOTORCYCLE_REVERSE_ACCEL := 10.0
const MOTORCYCLE_STEERING := 2.1
const MOTORCYCLE_LOOK_LIMIT := PI * 0.43
const MOTORCYCLE_ENEMY_LAYER := 2
const MOTORCYCLE_IMPACT_RETENTION := 0.75
const CROUCH_SPEED := 4.15
const SWIM_SPEED := 4.45
const SWIM_EYE_CLEARANCE := .23
const SWIM_MAX_RISE := 5.7
const SLIDE_MIN_SPEED := 8.8
const SLIDE_ENTRY_SPEED := SPRINT_SPEED + 1.5
const SLIDE_ACCELERATION := 5.2
const SLIDE_FLAT_BRAKE := 6.2 # Directional input steers; only a slope can sustain a slide.
const SLIDE_COAST_BRAKE := 12.0
const SLIDE_STOP_SPEED := 3.0
const SLIDE_GRADE_DEADZONE := 0.055 # Ignore minor floor seams and travel across the contour.
const SLIDE_SPEED_LIMIT := 20.1168 # 45 mph, applied only during a grounded slide.
const SLIDE_OVERDRIVE_MULTIPLIER := 1.30
const GROUND_ACCEL := 47.0
const GROUND_BRAKE := 58.0
const AIR_ACCEL := 14.5
const GRAVITY := 26.0
const JUMP_SPEED := 9.35
const AIR_JUMP_SPEED := 7.35
const WALL_CLIMB_SPEED := 5.25
const WALL_CLIMB_ACCELERATION := 22.0
const WALL_CLIMB_PRESS := 3.6
const WALL_CLIMB_REACH := 0.18
const MANTLE_RISE := 0.62
const MANTLE_CLEARANCE := 0.045
const MANTLE_DISTANCE := 0.92
const MANTLE_SUPPORT_SIDE := 0.20
const MANTLE_DURATION := 0.30
const COYOTE_TIME := 0.115
const JUMP_BUFFER_TIME := 0.12
const BODY_RADIUS := 0.34
const AUTO_STEP_HEIGHT := 0.56
const AUTO_STEP_MIN := 0.085
const AUTO_STEP_CLEARANCE := 0.035
const AUTO_STEP_PROBE_DISTANCE := BODY_RADIUS + 0.32
const STAND_HEIGHT := 1.82
const CROUCH_HEIGHT := 1.08
const EYE_STANDING := 1.65
const EYE_LOW := 0.93
const MAX_SPEED_FOV := 4.5
const DASH_SPEED := 22.0
const DASH_DURATION := 0.16
const DASH_COOLDOWN := 0.85
const SHIELD_KILL_COST := 5
const SHIELD_DURATION := 4.0
const VIEW_CLEARANCE := 0.095
const WALK_STRIDE := 2.60
const SLIDE_AUDIO_RELEASE_DB_PER_SECOND := 420.0
const SLIDE_AUDIO_SURFACE_BLEND_SECONDS := .080
const SPRINT_STRIDE := 3.35
const CROUCH_STRIDE := 2.15
const WALK_BOB_HEIGHT := 0.026
const SPRINT_BOB_HEIGHT := 0.065
const CROUCH_BOB_HEIGHT := 0.012
const BOB_BLEND_RATE := 12.0
const ADS_BOB_SCALE := 0.22
enum Difficulty { EASY, NORMAL, HARD }
var difficulty: int = Difficulty.NORMAL
const DIFFICULTY_TITLES := ["The Ballad of Colts & Slugs", "No Planet for Old Bots", "The Mode With No Name"]
const DIFFICULTY_DAMAGE := [0.65, 1.0, 1.45]
const DIFFICULTY_REGEN_DELTA := [-0.85, 0.0, 1.50]
const DIFFICULTY_REGEN_RATE := [1.25, 1.0, 0.67]

const HEALTH_REGEN_DELAY := 2.5
const MEDWEAVE_DELAY_BONUS := 0.75
const HEALTH_REGEN_RATE := 48.0
const RECOIL_ADS_SCALE := 0.55
const RECOIL_CROUCH_SCALE := 0.70
const RECOIL_APPLY_RATE := 42.0
const RECOIL_PITCH_LIMIT := 0.24
const RECOIL_YAW_LIMIT := 0.13
# Browser pointer-lock/coordinate recentering can emit a viewport-sized mouse
# packet. Keep deliberate rapid mouse input, but never turn a full screen in
# one underlying event. Desktop mouse handling is unmodified.
const WEB_CAPTURE_MAX_DELTA := Vector2(700.0, 480.0)
const WEB_LOOK_RATE := 11.5
const WEB_LOOK_FRAME_LIMIT := 0.24

@export_range(0.0005, 0.008, 0.0001) var look_sensitivity := 0.00205
@export_range(55.0, 100.0, 1.0) var base_fov := 76.0
@export var camera_motion := true

var _report_pose_frozen := false
var lift_passenger := false
var active := true:
	set(value):
		if active and not value:
			_motorcycle_nitrous_active = false
			polish_approach = Vector3.ZERO
			# Buffered presses belong to the active input session, not the pause menu.
			_jump_buffer = 0.0
			_end_dash(true)
			_end_mantle()
			clear_pending_mouse_look()
			_recoil_pending = Vector2.ZERO
			if is_instance_valid(_step_audio):
				_step_audio.stop()
			if is_instance_valid(_landing_audio):
				_landing_audio.stop()
			if is_instance_valid(_climb_audio):
				_climb_audio.stop()
			if is_instance_valid(_swim_audio):
				_swim_audio.stop()
			_climb_contact_progress = 1.0
			if is_instance_valid(_lower_suit) and not _report_pose_frozen:
				_lower_suit.hide_for_action()
		if not active and value and _dash_button_held():
			_dash_needs_release = true
		active = value
var health := 100.0
var shield_kills := 0
var shield_remaining := 0.0
var _regen_wait := 0.0
var _melee_invulnerable := false
var camera: Camera3D
var aim_fov: float = 0.0
var reload_presentation_zoom := 0.0
var observation_fov := false
var movement_state := "READY"
var is_sprinting := false
var is_sliding := false
# Modal navigation can claim arrows without freezing collisions or gravity.
var directional_input_suspended := false
# A short, optional movement request from the held station polisher.
# This uses the ordinary grounded controller and never moves the camera directly.
var polish_approach := Vector3.ZERO
var atlas_forward_only := false
var is_crouched := false
var is_swimming := false
var toggle_crouch_enabled := false
var toggle_sprint_enabled := false
var _crouch_latched := false
var _sprint_latched := false

func set_movement_toggle(mode: StringName,enabled: bool) -> void:
	if mode==&"crouch":
		toggle_crouch_enabled = enabled
		_crouch_latched = false
	elif mode==&"sprint":
		toggle_sprint_enabled = enabled
		_sprint_latched = false

func clear_stance_input() -> void:
	_crouch_latched = false
	_sprint_latched = false
const LADDER_SPEED := 9.1
const LADDER_MOUNT_RANGE := 1.45
const LADDER_FOOT_CLEARANCE := .025
var is_ladder_climbing := false
var ladder_climb_axis := 0.0
var _relay_ladder: Marker3D
var _ladder_regrab := 0.0
var _ladder_dismounting := false

var is_wall_climbing := false
var is_mantling := false
var mantle_progress := 0.0
var _mantle_origin := Vector3.ZERO
var _mantle_lift := Vector3.ZERO
var _mantle_cross := Vector3.ZERO
var _wall_climb_blocked := false
# Collision authors can put crackshot_surface_id on a shape or the body.
# Position-driven renderer swaps can also supply an exact shared resolver.
var surface_material_resolver: Callable
var _wall_audio_collider: Object
var _wall_audio_position := Vector3.ZERO
var _wall_audio_normal := Vector3.ZERO
var _wall_audio_shape := -1
var _climb_audio: AudioStreamPlayer3D
var _climb_sound_take := 0
var _climb_contact_progress := 1.0
var _climb_contact_cooldown := 0.0
var _landing_take := 0
var _last_landing_surface_id := -1
var _last_step_surface_id := -1
var _last_climb_surface_id := -1

var _head: Node3D
var _lower_suit: Node3D
var _swim_art: Node3D
var _swim_audio: AudioStreamPlayer3D
var _swim_stroke_take := 0
var _suit_feet_previous := Vector3.ZERO
var _suit_feet_current := Vector3.ZERO
var _body_shape: CollisionShape3D
var _capsule: CapsuleShape3D
var _stand_probe: CapsuleShape3D
var _pitch := 0.0
var _web_look_pending := Vector2.ZERO
var _jump_buffer := 0.0
var _coyote := 0.0
var _air_jumps_used := 0
var _air_jump_available: bool:
	get: return _air_jumps_used < (3 if commander_perks.has(&"impulse") else 1)
var _landing_dip := 0.0
var _bob_phase := 0.0
var _bob_strength := 0.0
var _step_distance := 0.0
var _step_audio: AudioStreamPlayer3D
var _slide_audio: AudioStreamPlayer3D
var _slide_audio_outgoing: AudioStreamPlayer3D
var _slide_audio_blend := 1.0
var _landing_audio: AudioStreamPlayer3D
var _step_index := 0
var _sprint_recovery := 0.0
var _step_view_offset := Vector3.ZERO
var _camera_previous_position: Vector3
var _camera_current_position: Vector3
var _rendered_eye_position: Vector3
var _camera_roll := 0.0
var _camera_roll_target := 0.0
var _recoil_pending := Vector2.ZERO
var _finisher_locked := false
var _finisher_physics_eye := Vector3.ZERO
var _finisher_camera_offset := Vector3.ZERO
var _finisher_camera_angles := Vector3.ZERO
var _camera_fov_target := 76.0
var _hold_camera_below_ceiling := false
var _dash_direction := Vector3.ZERO
var _dash_remaining := 0.0
var _dash_cooldown := 0.0
var _air_dash_available := true
var _dash_needs_release := false
var commander_perks: Dictionary = {}
var traversal_mode: StringName
var motorcycle_active := false
var _grapple_time := 0.0
var _grapple_point := Vector3.ZERO
var _motorcycle_added_enemy_mask := false
var _frontier_ground: Node3D
var enclosed_workshop := false
var _pavement_snap_remaining := 0.0
var _bike_drift_blend := 0.0
var motorcycle_radio_boost: Callable
var motorcycle_party_charge: Callable
var _motorcycle_nitrous := 1.0
var _motorcycle_nitrous_active := false
var _motorcycle_nitrous_spent := false
var _bike_contact_normal := Vector3.ZERO
var _bike_contact_age := 1.0

func set_traversal_mode(mode: StringName) -> void:
	traversal_mode = mode
	_set_motorcycle_active(false)
	_grapple_time = 0.0

func _set_motorcycle_active(riding: bool) -> void:
	if motorcycle_active == riding:
		return
	motorcycle_active = riding
	_motorcycle_nitrous_active = false
	if riding:
		is_swimming = false
	_pavement_snap_remaining = 0.0
	_bike_drift_blend = 0.0
	_bike_contact_normal = Vector3.ZERO
	_bike_contact_age = 1.0
	if not riding:
		floor_snap_length = .32
		floor_constant_speed = false
	velocity = Vector3.ZERO
	if riding:
		_motorcycle_added_enemy_mask = not get_collision_mask_value(MOTORCYCLE_ENEMY_LAYER)
		set_collision_mask_value(MOTORCYCLE_ENEMY_LAYER, true)
		clear_stance_input()
		_leave_relay_ladder()
		_end_dash(true)
		_grapple_time = 0.0
		is_wall_climbing = false
		is_sprinting = false
		is_sliding = false
		_jump_buffer = 0.0
		_coyote = 0.0
		_step_distance = 0.0
		if is_instance_valid(_step_audio):
			_step_audio.stop()
	else:
		if _motorcycle_added_enemy_mask:
			set_collision_mask_value(MOTORCYCLE_ENEMY_LAYER, false)
			_motorcycle_added_enemy_mask = false
		if is_instance_valid(_head):
			rotation.y = wrapf(rotation.y + _head.rotation.y, -PI, PI)
			_head.rotation.y = 0.0

func motorcycle_speed() -> float:
	return Vector2(velocity.x, velocity.z).length() if motorcycle_active else 0.0

func motorcycle_nitrous_fraction() -> float:
	return 1.0 if _party_charge_available() else _motorcycle_nitrous

func _party_charge_available() -> bool:
	return motorcycle_party_charge.is_valid() and bool(motorcycle_party_charge.call())

func is_motorcycle_boosting() -> bool:
	return motorcycle_active and _motorcycle_nitrous_active

func _update_motorcycle_nitrous(delta: float, grounded: bool, throttle: float, speed: float) -> void:
	var held := InputMap.has_action(&"sprint") and Input.is_action_pressed(&"sprint")
	_motorcycle_nitrous_active = false
	if directional_input_suspended:
		return
	# Song bonus is an independent arcade charge pool. Preserve the
	# ordinary charge and depletion latch when the bonus expires.
	if _party_charge_available():
		_motorcycle_nitrous_active=held and grounded and throttle>=.3 and speed>=-.05
		return
	if not held:
		_motorcycle_nitrous_spent = false
		_motorcycle_nitrous = minf(1.0,_motorcycle_nitrous+delta/MOTORCYCLE_NITROUS_REFILL_SECONDS)
		return
	if not grounded or throttle<.3 or speed<-.05 or _motorcycle_nitrous_spent or _motorcycle_nitrous<=0.0:
		return
	_motorcycle_nitrous_active = true
	_motorcycle_nitrous = maxf(0.0,_motorcycle_nitrous-delta/MOTORCYCLE_NITROUS_SECONDS)
	_motorcycle_nitrous_spent = _motorcycle_nitrous<=.0001


## Earlier, directional request for a gate in the path of a fast bike.
func approaching_gate(gate_basis: Basis, gate_space: Vector3, half_width: float) -> bool:
	if not active or not motorcycle_active:
		return false
	var travel := gate_basis.inverse()*Vector3(velocity.x,0.0,velocity.z)
	if absf(travel.z)<9.0:
		return false
	var crossing := -gate_space.z/travel.z
	return crossing>0.0 and crossing<.38 and absf(gate_space.x+crossing*travel.x)<half_width

func use_traversal() -> bool:
	if not active or _finisher_locked or is_swimming:
		return false
	if traversal_mode==&"motorcycle":
		if not motorcycle_active:
			if not is_on_floor() or is_mantling or is_ladder_climbing or _motorcycle_in_deep_water(global_position):
				return false
			_set_low(false)
			if is_crouched:
				# A bike cannot be mounted in a crawlspace.
				return false
		# A deliberate dismount retains half the arcade travel velocity.
		# Forced water/death/reset exits retain their existing zero-velocity path.
		var inherited := velocity * .5 if motorcycle_active else Vector3.ZERO
		_set_motorcycle_active(not motorcycle_active)
		if not motorcycle_active:
			velocity = inherited
		return true
	if traversal_mode!=&"grapple" or _grapple_time>0.0:
		return false
	var origin := camera.global_position
	var cast := PhysicsRayQueryParameters3D.create(origin,origin-camera.global_basis.z*72.0,1,[get_rid()])
	var latch := get_world_3d().direct_space_state.intersect_ray(cast)
	if latch.is_empty() or origin.distance_to(latch.position)<4.0:
		return false
	_grapple_point = latch.position+latch.normal*0.85
	_grapple_time = 1.45
	return true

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
	_stand_probe.radius = BODY_RADIUS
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
	camera.set_cull_mask_value(LOWER_SUIT.REFLECTION_HEAD_LAYER,false)
	camera.top_level = true
	_head.add_child(camera)
	camera.current = true
	_camera_fov_target = base_fov
	_lower_suit = LOWER_SUIT.new()
	_lower_suit.name = "PlayerSuit"
	_lower_suit.top_level = true
	add_child(_lower_suit)
	_reset_view_samples()
	_make_footsteps()

func _unhandled_input(event: InputEvent) -> void:
	if not active or _finisher_locked or Input.mouse_mode != Input.MOUSE_MODE_CAPTURED:
		return
	if event is InputEventMouseMotion:
		_apply_mouse_motion(event, OS.has_feature("web"))

func _apply_mouse_motion(event: InputEventMouseMotion, guard_web_capture: bool = false) -> void:
	# Pixel-space input is independent of the browser's stretched viewport.
	if _finisher_locked:
		return
	var motion := event.screen_relative
	if not motion.is_finite():
		return
	if guard_web_capture and (absf(motion.x) >= WEB_CAPTURE_MAX_DELTA.x or absf(motion.y) >= WEB_CAPTURE_MAX_DELTA.y):
		return
	var focal_scale := tan(deg_to_rad(camera.fov * 0.5)) / tan(deg_to_rad(base_fov * 0.5))
	var sensitivity := look_sensitivity * clampf(focal_scale, 0.018 if observation_fov else 0.04, 1.0)
	var angles := motion * sensitivity
	if guard_web_capture:
		# Browsers may deliver several normal pointer-lock packets together.
		# Preserve their total angle, but apply it once per drawn frame with a cap.
		_web_look_pending += angles
	else:
		_apply_look_angles(angles)

func _apply_look_angles(angles: Vector2) -> void:
	if motorcycle_active:
		# Free look works without changing the steering angle or traction.
		_head.rotation.y = clampf(_head.rotation.y - angles.x, -MOTORCYCLE_LOOK_LIMIT, MOTORCYCLE_LOOK_LIMIT)
	else:
		rotation.y = wrapf(rotation.y - angles.x, -PI, PI)
	_pitch = clampf(_pitch - angles.y, deg_to_rad(-86.0), deg_to_rad(86.0))
	_head.rotation.x = _pitch
	# Do not resample translation at the mouse event rate: only the latest aim
	# changes here; screen translation belongs to the render-frame path.
	camera.global_basis = _view_basis()

func _drain_pending_mouse_look(delta: float) -> void:
	if _web_look_pending.is_zero_approx():
		return
	var budget := clampf(delta * WEB_LOOK_RATE, 0.0, WEB_LOOK_FRAME_LIMIT)
	var applied := _web_look_pending.limit_length(budget)
	_web_look_pending -= applied
	_apply_look_angles(applied)

func clear_pending_mouse_look() -> void:
	_web_look_pending = Vector2.ZERO

func _process(delta: float) -> void:
	if active:
		if not _finisher_locked:
			_drain_pending_mouse_look(delta)
			_update_weapon_recoil(delta)
			_camera_roll = lerpf(_camera_roll, _camera_roll_target, 1.0 - exp(-12.0 * delta))
		# The scope overlay disappears during a finish; smoothly release the
		# matching optical zoom without touching the locked camera orientation.
		var view_fov := base_fov if _finisher_locked else _camera_fov_target
		if not _finisher_locked and camera_motion and not observation_fov:
			view_fov = lerpf(view_fov,base_fov-8.0,clampf(reload_presentation_zoom,0.0,1.0))
		camera.fov = lerpf(camera.fov, view_fov, 1.0 - exp(-9.0 * delta))
		_render_view()
	_update_lower_suit(delta)
	_tick_swim_presentation(delta)
	_tick_slide_audio(delta)

func _tick_slide_audio(delta: float = 1.0/60.0) -> void:
	if not is_instance_valid(_slide_audio):
		return
	var speed := Vector2(velocity.x,velocity.z).length()
	var can_play := active and not motorcycle_active and not is_swimming and not _finisher_locked and not directional_input_suspended
	var sliding_now := can_play and is_sliding and is_on_floor() and speed>.15
	if not sliding_now:
		# Release both lanes if the slide ends mid-seam. Pause, swim,
		# riding and finishers must still silence both immediately.
		_release_slide_voice(_slide_audio,can_play,delta)
		_release_slide_voice(_slide_audio_outgoing,can_play,delta)
		return
	# A narrow collider seam can stay grounded for a physics tick without
	# a fresh slide collision. Don't introduce a third, invented surface.
	var contact := _floor_audio_contact()
	var loop := _slide_audio.stream as AudioStreamWAV if contact==null and _slide_audio.playing else null
	if loop==null:
		var surface := -1 if contact==null else _contact_surface_id(contact.get_collider(),
			contact.get_position(),contact.get_collider_shape_index(),contact.get_normal())
		loop=SURFACE_ACOUSTICS.slide_loop(surface)
	var speed_mix := clampf(speed/18.0,0.0,1.0)
	var gain := lerpf(-28.0,-13.0,speed_mix)
	var pitch := lerpf(.78,1.25,speed_mix)
	# Both crossfade lanes follow the same moving contact.
	var source := global_position+Vector3.UP*.10 if contact==null else contact.get_position()+contact.get_normal()*.08
	_slide_audio.global_position=source
	_slide_audio_outgoing.global_position=source
	_mix_slide_surface(loop,gain,pitch,delta)

func _mix_slide_surface(loop: AudioStreamWAV,gain: float,pitch: float,delta: float) -> void:
	var lanes_changed := false
	if not _slide_audio.playing:
		_slide_audio.stream=loop
		_slide_audio.volume_db=gain
		_slide_audio.pitch_scale=pitch
		_slide_audio.play()
		_slide_audio_blend=1.0
		_release_slide_voice(_slide_audio_outgoing,false,0.0)
	elif _slide_audio.stream!=loop:
		if _slide_audio_outgoing.playing and _slide_audio_outgoing.stream==loop:
			var old_in := _slide_audio
			_slide_audio=_slide_audio_outgoing
			_slide_audio_outgoing=old_in
			_slide_audio_blend=1.0-_slide_audio_blend
			lanes_changed=true
		elif not _slide_audio_outgoing.playing:
			# Equal timestamps are not equal sample amplitudes in two
			# different surface loops. Keep the old signal alive while
			# the new one starts quiet, without another material lookup.
			var spare := _slide_audio_outgoing
			_slide_audio_outgoing=_slide_audio
			_slide_audio=spare
			_slide_audio_blend=0.0
			lanes_changed=true
			_slide_audio.stream=loop
			_slide_audio.volume_db=-60.0
			_slide_audio.pitch_scale=pitch
			_slide_audio.play(_slide_audio_outgoing.get_playback_position())
		# When a third material falls inside one short fade, keep both
		# existing signals until a slot is silent, then take live contact.
	if _slide_audio_outgoing.playing:
		if not lanes_changed:
			_slide_audio_blend=move_toward(_slide_audio_blend,1.0,maxf(0.0,delta)/SLIDE_AUDIO_SURFACE_BLEND_SECONDS)
		var phase := _slide_audio_blend*PI*.5
		_slide_audio_outgoing.pitch_scale=pitch
		_slide_audio_outgoing.volume_db=gain+linear_to_db(maxf(.0008,cos(phase)))
		_slide_audio.volume_db=gain+linear_to_db(maxf(.0008,sin(phase)))
		if phase>=PI*.5-.0001:
			_release_slide_voice(_slide_audio_outgoing,false,0.0)
	else:
		_slide_audio.volume_db=gain
	_slide_audio.pitch_scale=pitch

func _release_slide_voice(voice: AudioStreamPlayer3D, fade: bool, delta: float) -> void:
	if fade and voice.playing:
		voice.volume_db=move_toward(voice.volume_db,-60.0,SLIDE_AUDIO_RELEASE_DB_PER_SECOND*maxf(0.0,delta))
		if voice.volume_db>-60.0:
			return
	voice.stop()
	voice.volume_db=-60.0

func _tick_swim_presentation(delta: float) -> void:
	var showing := active and is_swimming and not motorcycle_active and not _finisher_locked
	if showing and not is_instance_valid(_swim_art):
		_swim_art=SWIM_ART.new()
		camera.add_child(_swim_art)
	if not is_instance_valid(_swim_art):
		return
	var pace := clampf(Vector2(velocity.x,velocity.z).length()/SWIM_SPEED,0.0,1.0)
	var phase_before: float = _swim_art.phase
	_swim_art.tick(delta,showing,pace)
	if not is_instance_valid(_swim_audio):
		return
	if not showing or directional_input_suspended:
		if _swim_audio.playing:
			_swim_audio.stop()
		return
	var traveled := get_real_velocity()
	var traveled_pace := clampf(Vector2(traveled.x,traveled.z).length()/SWIM_SPEED,0.0,1.0)
	if minf(traveled_pace,pace)<.22:
		return
	# Each hand starts pulling back at phase PI/2 of its own stroke.
	# Observe the actual animation phase, including wrap; never queue a
	# backlog after a hitch or emit splashes for stationary treading.
	var phase_after: float = _swim_art.phase
	var advanced := fposmod(phase_after-phase_before,TAU)
	var until_pull := fposmod(PI*.5-phase_before,PI)
	if until_pull<=0.0 or until_pull>advanced:
		return
	_swim_audio.stream = FIELD_AUDIO.sample(&"swim_stroke",_swim_stroke_take%4)
	_swim_audio.volume_db = lerpf(-25.0,-17.0,traveled_pace)
	var side := 1.0 if cos(phase_after)>0.0 else -1.0
	_swim_audio.global_position=to_global(Vector3(.42*side,.86,-.48))
	_swim_stroke_take += 1
	_swim_audio.play()

func set_report_pose_frozen(enabled: bool) -> void:
	_report_pose_frozen=enabled
	if not enabled:
		_update_lower_suit(0.0)

func _update_lower_suit(delta: float) -> void:
	if _report_pose_frozen or not is_instance_valid(_lower_suit):
		return
	var yaw_frame := global_basis.orthonormalized()
	# The torso follows the same translation interpolation as the eye,
	# but not pitch, recoil, view roll, or procedural camera offsets.
	var alpha := clampf(Engine.get_physics_interpolation_fraction(),0.0,1.0)
	var feet := _suit_feet_previous.lerp(_suit_feet_current,alpha)
	var render_root := Transform3D(yaw_frame,feet)
	if not active or motorcycle_active or is_swimming or _finisher_locked or is_wall_climbing or is_ladder_climbing or is_mantling:
		# Climbing and finisher hands still belong to this skeleton, so move
		# its render bounds with the actor even with the on-foot pose hidden.
		_lower_suit.global_transform = render_root
		_lower_suit.hide_for_action()
		return
	_lower_suit.pose(render_root,yaw_frame.inverse()*velocity,
		_bob_phase,is_on_floor(),is_crouched,is_sliding,is_sprinting,delta)

func motorcycle_presentation_offset() -> Vector3:
	# Bike art otherwise inherits the latest collision-body transform, a
	# whole simulation tick ahead of the first-person camera at high speed.
	if not motorcycle_active:
		return Vector3.ZERO
	var alpha := clampf(Engine.get_physics_interpolation_fraction(),0.0,1.0)
	var feet := _suit_feet_previous.lerp(_suit_feet_current,alpha)
	# Use the actual rendered eye for horizontal translation, not a second
	# sample of the physics body. Preserve the independent terrain height.
	if is_instance_valid(camera):
		feet.x=camera.global_position.x
		feet.z=camera.global_position.z
	return global_basis.inverse() * (feet - global_position)

func first_person_rig() -> Node3D:
	return _lower_suit

func first_person_shoulder(side: float) -> Vector3:
	return _lower_suit.shoulder_anchor(side) if is_instance_valid(_lower_suit) else Vector3.INF

func _view_basis() -> Basis:
	return _apply_finisher_angles(_base_view_basis())

func _base_view_basis() -> Basis:
	return _head.global_basis * Basis(Vector3.BACK, _camera_roll)

func _apply_finisher_angles(base: Basis) -> Basis:
	return base if _finisher_camera_angles.is_zero_approx() else base * Basis.from_euler(_finisher_camera_angles)

func apply_weapon_recoil(pitch_radians: float, yaw_radians: float) -> void:
	## Queue real shot recoil. Positive pitch is up; positive yaw turns left.
	var incoming := Vector2(pitch_radians, yaw_radians)
	if not active or _finisher_locked or not incoming.is_finite():
		return
	var scale := RECOIL_ADS_SCALE if aim_fov > 0.0 else 1.0
	if is_crouched:
		scale *= RECOIL_CROUCH_SCALE
	_recoil_pending += incoming * scale
	_recoil_pending.x = clampf(_recoil_pending.x, -RECOIL_PITCH_LIMIT, RECOIL_PITCH_LIMIT)
	_recoil_pending.y = clampf(_recoil_pending.y, -RECOIL_YAW_LIMIT, RECOIL_YAW_LIMIT)

func _update_weapon_recoil(delta: float) -> void:
	if _recoil_pending.is_zero_approx():
		_recoil_pending = Vector2.ZERO
		return
	# Commit the impulse to aim in increments. A quiet gun never pulls the view
	# back to its old aim, and manual look remains available during the kick.
	var applied := _recoil_pending * (1.0 - exp(-RECOIL_APPLY_RATE * delta))
	_recoil_pending -= applied
	_apply_look_angles(Vector2(-applied.y, -applied.x))

func set_finisher_locked(value: bool) -> void:
	if _finisher_locked == value:
		return
	_finisher_locked = value
	if not value:
		_dash_needs_release = _dash_button_held()
		return
	# Freeze the last rendered camera anchor, not either end of a physics blend.
	# From here the caller alone controls the optional cinematic offsets.
	_finisher_physics_eye = _camera_current_position
	_camera_previous_position = _rendered_eye_position
	_camera_current_position = _rendered_eye_position
	_camera_fov_target = base_fov
	_end_mantle()
	_end_dash(true)
	velocity = Vector3.ZERO
	_jump_buffer = 0.0
	_recoil_pending = Vector2.ZERO
	clear_pending_mouse_look()
	if is_instance_valid(_step_audio):
		_step_audio.stop()

func advance_finisher_camera(travel: Vector3) -> void:
	## Report the actual body displacement from this cinematic physics tick.
	if not _finisher_locked or not travel.is_finite():
		return
	_camera_previous_position = _camera_current_position
	_finisher_physics_eye += travel
	_camera_current_position = _finisher_physics_eye

func set_finisher_camera(offset: Vector3, rotation_offset: Vector3) -> void:
	## Caller animates and clears these view-local offsets, without steering the player.
	if not offset.is_finite() or not rotation_offset.is_finite():
		return
	_finisher_camera_offset = offset
	_finisher_camera_angles = rotation_offset
	if is_instance_valid(camera):
		_render_view()

func _render_view() -> void:
	# Interpolate translation only. Mouse look never waits for a physics sample.
	var position_alpha := clampf(Engine.get_physics_interpolation_fraction(), 0.0, 1.0)
	_rendered_eye_position = _camera_previous_position.lerp(_camera_current_position, position_alpha)
	var base := _base_view_basis()
	var eye_position := _rendered_eye_position + base * _finisher_camera_offset
	camera.global_transform = Transform3D(_apply_finisher_angles(base), eye_position)

func _reset_view_samples() -> void:
	_suit_feet_current = global_position
	_suit_feet_previous = global_position
	_step_view_offset = Vector3.ZERO
	_camera_previous_position = _head.global_position
	_camera_current_position = _camera_previous_position
	_render_view()

# The elevator owns the cabin-relative feet pose while travelling.
# Retain normal mouse look and directional-input handling, but do not
# run the ordinary world-space locomotion controller against its floor.
func set_lift_passenger(value:bool) -> void:
	lift_passenger=value
	velocity=Vector3.ZERO
	if value:
		clear_stance_input()
		_end_dash(true)
		_end_mantle()
		_leave_relay_ladder()
		is_wall_climbing=false
		is_sliding=false
		is_sprinting=false
		_jump_buffer=0.0
		_set_low(false)
		movement_state="READY"

func lift_walk_wish() -> Vector3:
	if not active or not lift_passenger:
		return Vector3.ZERO
	var axes:=_walking_input()
	var wish:=global_basis.x*axes.x+global_basis.z*axes.y
	wish.y=0.0
	return wish.limit_length()

func _physics_process(delta: float) -> void:
	if not active:
		return
	_climb_contact_cooldown = maxf(0.0,_climb_contact_cooldown-delta)
	_tick_health_regen(delta)
	shield_remaining = maxf(0.0, shield_remaining - delta)
	_dash_cooldown = maxf(0.0, _dash_cooldown - delta)
	if lift_passenger:
		return
	if _finisher_locked:
		_climb_contact_progress = 1.0
		if _dash_button_held():
			_dash_needs_release = true
		return
	if is_mantling:
		_climb_contact_progress = 1.0
		_tick_mantle(delta)
		return
	var was_grounded := is_on_floor()
	var move_input := _walking_input()
	var facing := transform.basis
	var wish := (facing.x * move_input.x + facing.z * move_input.y).limit_length()
	if was_grounded and not directional_input_suspended and not motorcycle_active and not is_sliding and wish.length_squared()<.0001 \
			and not Input.is_action_pressed(&"jump") and not Input.is_action_pressed(&"sprint") and _dash_remaining<=0.0:
		wish = polish_approach.limit_length(.28)
	if motorcycle_active:
		_climb_contact_progress = 1.0
		_tick_motorcycle(delta, was_grounded)
		_update_view_bob(delta, global_position, false)
		_update_view_samples_after_motion(delta)
		if motorcycle_active:
			movement_state = "MOTORCYCLE"
		else:
			_update_movement_label(is_on_floor())
		return
	if _tick_swim(delta,wish):
		_climb_contact_progress = 1.0
		return
	if _tick_relay_ladder(delta,move_input,wish):
		_tick_climb_surface_audio(delta,true,0.0 if _ladder_dismounting else absf(ladder_climb_axis))
		_sample_lower_suit_feet()
		_update_camera(delta)
		_camera_previous_position = _camera_current_position
		_camera_current_position = _head.global_position
		_update_movement_label(false)
		return
	var horizontal := Vector3(velocity.x, 0.0, velocity.z)
	var speed_before := horizontal.length()
	var crouch_edge := Input.is_action_just_pressed(&"crouch")
	if toggle_crouch_enabled and crouch_edge:
		_crouch_latched = not _crouch_latched
	if toggle_sprint_enabled and Input.is_action_just_pressed(&"sprint"):
		_sprint_latched = not _sprint_latched
	var crouch_button := Input.is_action_pressed(&"crouch")
	var crouch_held := _crouch_latched if toggle_crouch_enabled else crouch_button
	var sprint_held := _sprint_latched if toggle_sprint_enabled else Input.is_action_pressed(&"sprint")
	var wants_forward := move_input.y < -0.24
	var jump_pressed := Input.is_action_just_pressed("jump")
	if not _dash_button_held():
		_dash_needs_release = false
	if InputMap.has_action(&"dash") and Input.is_action_just_pressed(&"dash") and not _dash_needs_release:
		_dash_needs_release = true
		if _dash_cooldown <= 0.0 and (was_grounded or _air_dash_available):
			_dash_direction = wish.normalized() if wish.length_squared() > 0.0025 else -facing.z
			_dash_direction.y = 0.0
			_dash_direction = _dash_direction.normalized()
			_dash_remaining = DASH_DURATION
			traversal_motion.emit(&"dash",1.0,facing.x.dot(_dash_direction))
			_dash_cooldown = DASH_COOLDOWN*(0.65 if commander_perks.has(&"phase") else 1.0)
			# A simultaneous jump/dash is an air burst, not a second free air charge.
			if not was_grounded or jump_pressed:
				_air_dash_available = false
			is_sliding = false
	_sprint_recovery = maxf(0.0, _sprint_recovery - delta)
	_jump_buffer = maxf(0.0, _jump_buffer - delta)
	_coyote = COYOTE_TIME if was_grounded else maxf(0.0, _coyote - delta)

	var floor_normal := get_floor_normal() if was_grounded else Vector3.UP
	var moving_uphill := _slide_grade(horizontal, floor_normal) > SLIDE_GRADE_DEADZONE
	if not moving_uphill and not directional_input_suspended and _dash_remaining <= 0.0 and crouch_edge and crouch_button and crouch_held and was_grounded and speed_before >= SLIDE_MIN_SPEED and (is_sprinting or sprint_held):
		is_sliding = true
		traversal_motion.emit(&"slide",.75+.25*clampf(speed_before/SPRINT_SPEED,0.0,1.0),0.0)
		horizontal = horizontal.normalized() * maxf(speed_before, SLIDE_ENTRY_SPEED)
	# The crouch latch controls posture only, not slide entitlement.
	if is_sliding and (not crouch_button or not crouch_held or not was_grounded or directional_input_suspended or moving_uphill):
		is_sliding = false
		if moving_uphill and crouch_button and crouch_held:
			horizontal = horizontal.limit_length(CROUCH_SPEED)

	_set_low(crouch_held or is_sliding)
	is_sprinting = sprint_held and wants_forward and not is_crouched and not is_sliding and _sprint_recovery <= 0.0
	if is_sliding:
		var direction := horizontal.normalized()
		var intended := wish.normalized()
		var driving := wish.length_squared() > 0.0025 and direction.dot(intended) > -0.70
		if driving:
			var blended := direction.lerp(intended, minf(delta * 3.6, 0.22))
			if blended.length_squared() > 0.004:
				direction = blended.normalized()
		var grade := _slide_grade(direction, floor_normal)
		if grade > SLIDE_GRADE_DEADZONE:
			# A sideways slide can turn uphill even on the same contact.
			is_sliding = false
			horizontal = direction * minf(CROUCH_SPEED,horizontal.length())
		elif grade < -SLIDE_GRADE_DEADZONE:
			# Keep downhill propulsion and its existing 45 mph cap.
			var acceleration := SLIDE_ACCELERATION * (SLIDE_OVERDRIVE_MULTIPLIER if commander_perks.has(&"overdrive") else 1.0)
			horizontal = direction * minf(SLIDE_SPEED_LIMIT,horizontal.length() + acceleration * delta)
		else:
			# On level ground steering cannot keep feeding sprint momentum.
			# Blend straight into ordinary crouch pace without a new slide edge.
			var brake := SLIDE_FLAT_BRAKE if driving else SLIDE_COAST_BRAKE
			var slide_speed := maxf(0.0,minf(horizontal.length(),SLIDE_SPEED_LIMIT)-brake*delta)
			var end_speed := CROUCH_SPEED if driving else SLIDE_STOP_SPEED
			horizontal = direction * slide_speed
			if slide_speed <= end_speed:
				is_sliding = false
				if not driving:
					horizontal = Vector3.ZERO
	elif was_grounded:
		var target_speed := CROUCH_SPEED if is_crouched else (SPRINT_SPEED if is_sprinting else WALK_SPEED)
		if commander_perks.has(&"trailblazer") and is_sprinting:
			target_speed *= 1.09
		var accel := GROUND_ACCEL if wish.length_squared() > 0.0001 else GROUND_BRAKE
		horizontal = horizontal.move_toward(wish * target_speed, delta * accel)
	elif wish.length_squared() > 0.0025:
		# Air control preserves any earned launch speed, and still lets you steer.
		var air_cap := maxf(SPRINT_SPEED if is_sprinting else WALK_SPEED, horizontal.length())
		var target := wish * air_cap
		horizontal = horizontal.move_toward(target, AIR_ACCEL * delta)

	var climb_wall := Vector3.ZERO
	var jump_held := Input.is_action_pressed(&"jump")
	if not jump_held:
		_wall_climb_blocked = false
	if jump_held and not jump_pressed and not was_grounded and not _wall_climb_blocked and not is_crouched and _dash_remaining<=0.0 and _grapple_time<=0.0 and not motorcycle_active and move_input.y<0.38:
		climb_wall = _wall_climb_normal(-facing.z)
	if is_wall_climbing and not climb_wall.is_zero_approx() and _try_begin_mantle(-climb_wall):
		_tick_mantle(delta)
		return
	is_wall_climbing = not climb_wall.is_zero_approx()
	if is_wall_climbing:
		# Push gently into the same real surface, preserving lateral steering.
		horizontal = -climb_wall * WALL_CLIMB_PRESS + wish.slide(climb_wall)*2.1
		velocity.y = move_toward(velocity.y, WALL_CLIMB_SPEED, WALL_CLIMB_ACCELERATION*delta)
		_coyote = 0.0
		_jump_buffer = 0.0
	elif _coyote > 0.0 and (jump_pressed or _jump_buffer > 0.0):
		velocity.y = JUMP_SPEED
		traversal_motion.emit(&"jump",.84,0.0)
		_jump_buffer = 0.0
		_coyote = 0.0
		is_sliding = false
	elif jump_pressed and _air_jump_available and not _landing_within_buffer():
		# Only a fresh airborne press can spend an air jump; a stored
		# landing press never qualifies. Do not alter planar momentum.
		velocity.y = maxf(AIR_JUMP_SPEED+(1.7 if commander_perks.has(&"impulse") else 0.0), minf(velocity.y + 1.2, JUMP_SPEED + 0.4))
		_air_jumps_used += 1
		traversal_motion.emit(&"air_jump",1.0,0.0)
		_jump_buffer = 0.0
	else:
		if jump_pressed:
			_jump_buffer = JUMP_BUFFER_TIME
		if not was_grounded:
			velocity.y -= GRAVITY * delta
		elif velocity.y < 0.0:
			velocity.y = -0.2

	if traversal_mode==&"glider" and not was_grounded and velocity.y<-3.6 and InputMap.has_action(&"reward_use") and Input.is_action_pressed(&"reward_use"):
		velocity.y = -3.6
		horizontal = horizontal.move_toward((wish if wish.length_squared()>0.01 else -facing.z)*15.0,20.0*delta)
	if _grapple_time>0.0:
		_grapple_time = maxf(0.0,_grapple_time-delta)
		var pull := _grapple_point-(global_position+Vector3.UP)
		if pull.length()<1.85:
			_grapple_time = 0.0
		else:
			var boost := pull.normalized()*28.0
			horizontal = Vector3(boost.x,0,boost.z)
			velocity.y = boost.y
	var dashed := _dash_remaining > 0.0
	if dashed:
		# Preserve vertical movement and let the actual capsule resolve every step.
		horizontal = _dash_direction * DASH_SPEED * minf(1.0, _dash_remaining / delta)
	velocity.x = horizontal.x
	velocity.z = horizontal.z
	var vertical_before := velocity.y
	var feet_before := global_position
	var auto_stepped := false
	if was_grounded and wants_forward and not jump_pressed and velocity.y<=0.0 and not is_crouched and not is_sliding and not dashed and not motorcycle_active and _grapple_time<=0.0:
		auto_stepped = _try_auto_step(wish.normalized())
	move_and_slide()
	if auto_stepped and not is_on_floor():
		apply_floor_snap()
	var grounded_now := is_on_floor()
	# Catch an uphill ramp on the very tick it replaces a flat contact.
	if is_sliding and grounded_now and _slide_grade(horizontal,get_floor_normal()) > SLIDE_GRADE_DEADZONE:
		is_sliding = false
		var on_grade := Vector3(velocity.x,0.0,velocity.z).limit_length(CROUCH_SPEED)
		velocity.x = on_grade.x
		velocity.y = minf(velocity.y,0.0)
		velocity.z = on_grade.z
	if is_sliding and grounded_now and is_on_wall():
		var resolved := Vector3(velocity.x,0.0,velocity.z)
		if resolved.dot(horizontal.normalized())<1.2:
			# The wall spent the slide's momentum. Leave the player crouched,
			# rather than letting a held crouch relaunch toward the camera.
			is_sliding = false
			velocity.x = 0.0
			velocity.z = 0.0
	if is_wall_climbing and (grounded_now or is_on_ceiling()):
		is_wall_climbing = false
		# Once obstructed overhead, release Space before grabbing again.
		_wall_climb_blocked = is_on_ceiling()
	if not grounded_now:
		is_sliding = false
	if dashed:
		_dash_remaining = maxf(0.0, _dash_remaining - delta)
		if is_on_wall() or _dash_remaining <= 0.0001:
			_end_dash(false)
	if grounded_now:
		_air_jumps_used = 0
		_air_dash_available = true
	if grounded_now and not was_grounded:
		_landing_dip = minf(0.071, absf(vertical_before) * 0.0042)
		if vertical_before < -3.1:
			traversal_motion.emit(&"land",smoothstep(2.6,14.0,absf(vertical_before)),0.0)
		_play_landing(-vertical_before)
	_tick_climb_surface_audio(delta,false,maxf(0.0,global_position.y-feet_before.y)/(delta*WALL_CLIMB_SPEED) if is_wall_climbing else 0.0)
	var steady_ground := was_grounded and grounded_now and not dashed
	_update_footsteps(feet_before, steady_ground)
	_update_view_bob(delta, feet_before, steady_ground)
	_update_view_samples_after_motion(delta)
	_update_movement_label(grounded_now)

func _slide_grade(direction: Vector3, normal: Vector3) -> float:
	# For a floor normal, planar dot > 0 points downhill. Divide by its
	# vertical component for the signed rise per unit of movement.
	return -direction.normalized().dot(Vector3(normal.x,0.0,normal.z)) / maxf(normal.y,.01)

func _walking_input() -> Vector2:
	if atlas_forward_only:
		return Vector2(0.0,-Input.get_action_strength(&"move_forward"))
	if directional_input_suspended:
		return Vector2.ZERO
	return Input.get_vector(&"move_left",&"move_right",&"move_forward",&"move_back")

func _bike_throttle() -> float:
	if atlas_forward_only:
		return Input.get_action_strength(&"move_forward")
	return 0.0 if directional_input_suspended else Input.get_axis(&"move_back",&"move_forward")

func _tick_swim(delta: float,wish: Vector3) -> bool:
	if enclosed_workshop:
		return false
	var surface := INF
	if global_position.y<0.0:
		if not is_instance_valid(_frontier_ground):
			_frontier_ground = get_tree().get_first_node_in_group(&"frontier_ground") as Node3D
		if is_instance_valid(_frontier_ground) and _frontier_ground.has_method(&"pedestrian_water_surface_at"):
			surface = float(_frontier_ground.call(&"pedestrian_water_surface_at",global_position,is_swimming))
	if not is_finite(surface):
		if is_swimming:
			is_swimming = false
			floor_snap_length = .32
		return false
	if not is_swimming:
		_set_low(false)
		is_swimming = true
		_leave_relay_ladder()
		_end_dash(true)
		_grapple_time = 0.0
		_coyote = 0.0
		_jump_buffer = 0.0
		if is_instance_valid(_step_audio):
			_step_audio.stop()
	is_sprinting = false
	is_sliding = false
	is_wall_climbing = false
	# Use the physical capsule for movement. The buoyancy aims for a
	# readable surface view rather than letting feet run on the lakebed.
	floor_snap_length = 0.0
	var planar := Vector3(velocity.x,0,velocity.z).move_toward(wish*SWIM_SPEED,delta*16.0)
	var eye_height := EYE_LOW if is_crouched else EYE_STANDING
	var target_feet := surface-eye_height+SWIM_EYE_CLEARANCE
	var vertical := clampf((target_feet-global_position.y)*4.5,-2.10,SWIM_MAX_RISE)
	velocity = Vector3(planar.x,move_toward(velocity.y,vertical,delta*33.0),planar.z)
	move_and_slide()
	_update_view_bob(delta,global_position,false)
	_update_view_samples_after_motion(delta)
	movement_state = "SWIM"
	return true

func _motorcycle_in_deep_water(at: Vector3) -> bool:
	if not is_instance_valid(_frontier_ground):
		_frontier_ground = get_tree().get_first_node_in_group(&"frontier_ground") as Node3D
	return is_instance_valid(_frontier_ground) and bool(_frontier_ground.call(&"motorcycle_deep_water_at",at))

func _tick_motorcycle(delta: float, grounded: bool) -> void:
	_bike_contact_age += delta
	var flat := Vector3(velocity.x, 0.0, velocity.z)
	if _motorcycle_in_deep_water(global_position):
		# An old submerged pose cannot start a submerged ride.
		_set_motorcycle_active(false)
		velocity.x = 0.0
		velocity.z = 0.0
		return
	var road := is_instance_valid(_frontier_ground) and bool(_frontier_ground.call(&"road_supports_travel",global_position))
	_pavement_snap_remaining = (.14 if road else .11) if grounded else maxf(0.0,_pavement_snap_remaining-delta)
	# Give rough ground a short suspension-follow window too, without
	# snapping across deep water or adding speed to the bike.
	floor_snap_length = (1.12 if road else .78) if _pavement_snap_remaining>0.0 else .32
	floor_constant_speed = true
	if not grounded and _pavement_snap_remaining>0.0 and velocity.y<=.0:
		apply_floor_snap()
		grounded = is_on_floor()
	if grounded:
		# Read the axes separately: a steering input must not reduce throttle.
		var throttle := _bike_throttle()
		var steering := 0.0 if directional_input_suspended else Input.get_axis(&"move_left", &"move_right")
		var speed := flat.length()
		if flat.dot(-global_basis.z) < 0.0:
			speed = -speed
		if absf(speed) > 0.05 or absf(throttle) > 0.05:
			var reversing := speed < -0.05 or (absf(speed) <= 0.05 and throttle < 0.0)
			var turn_rate := lerpf(MOTORCYCLE_STEERING, 1.42, clampf(absf(speed) / MOTORCYCLE_SPEED, 0.0, 1.0))
			rotation.y = wrapf(rotation.y - steering * turn_rate * delta * (-1.0 if reversing else 1.0), -PI, PI)
		_update_motorcycle_nitrous(delta,true,throttle,speed)
		var radio_multiplier := 2.0 if motorcycle_radio_boost.is_valid() and bool(motorcycle_radio_boost.call()) else 1.0
		var normal_limit := MOTORCYCLE_SPEED * radio_multiplier
		var forward_limit := MOTORCYCLE_NITROUS_SPEED * radio_multiplier if _motorcycle_nitrous_active else normal_limit
		var target := throttle * (MOTORCYCLE_REVERSE_SPEED if throttle < 0.0 else forward_limit)
		# Stop at zero first when swapping direction, even with a large frame delta.
		if speed * target < 0.0:
			target = 0.0
		var brake := MOTORCYCLE_BRAKE
		if throttle < 0.0 and speed > 0.0:
			var fast := smoothstep(40.2336, MOTORCYCLE_SPEED, speed)
			brake = lerpf(brake, MOTORCYCLE_HIGH_SPEED_BRAKE, fast) * (1.0 - throttle * 0.55)
		var rate := brake
		if absf(target) > absf(speed):
			rate = MOTORCYCLE_REVERSE_ACCEL if target < 0.0 else (MOTORCYCLE_NITROUS_ACCEL if _motorcycle_nitrous_active else MOTORCYCLE_ACCEL) * radio_multiplier
		elif not _motorcycle_nitrous_active and speed>normal_limit and speed<=MOTORCYCLE_NITROUS_SPEED*radio_multiplier+.1 and throttle>.99:
			# As the boost expires, ease back to normal cruise speed.
			rate = MOTORCYCLE_NITROUS_COAST
		speed = move_toward(speed, target, rate * delta)
		var heading := -global_basis.z
		var drift_requested := throttle<-.45 and absf(steering)>.25 and speed>23.0
		_bike_drift_blend = move_toward(_bike_drift_blend,1.0 if drift_requested else 0.0,
			delta*(6.0 if drift_requested else 7.0))
		# Deliberate fast brake/steer keeps a bounded amount of the
		# existing travel direction. It does not add speed or turn in air.
		if _bike_drift_blend>0.0 and speed>0.0 and flat.length_squared()>.01:
			var slip := clampf(heading.signed_angle_to(flat.normalized(),Vector3.UP),-.48,.48)
			flat = heading.rotated(Vector3.UP,slip*exp(-delta*lerpf(22.0,3.7,_bike_drift_blend)))*speed
		else:
			flat = heading*speed
		velocity.y = -0.2
	else:
		_bike_drift_blend = 0.0
		_update_motorcycle_nitrous(delta,false,0.0,0.0)
		velocity.y -= GRAVITY * delta
	velocity.x = flat.x
	velocity.z = flat.z
	var before := global_position
	var expected_drop := maxf(0.0,-velocity.y*delta)
	move_and_slide()
	# A close plant/ground contact can make the physics solver depenetrate
	# downwards by over a metre while reporting no such downward velocity.
	# Keep the prior safe pose only for that impossible motion through terrain.
	if before.y-global_position.y>expected_drop+.30 and is_instance_valid(_frontier_ground) \
			and bool(_frontier_ground.call(&"crossed_solid_ground",before,global_position)):
		var away := _bike_contact_normal if _bike_contact_age<.35 else -flat.normalized()
		global_position = _restore_motorcycle_footing(before,away)
		velocity = Vector3.ZERO
		apply_floor_snap()
		return
	if _motorcycle_in_deep_water(global_position):
		if grounded:
			# Stop at the usable ford edge. Undo at most this physics tick;
			# keep the bike mounted so the rider can steer or reverse away.
			global_position = before
			velocity = Vector3.ZERO
			apply_floor_snap()
		else:
			# If the rider jumps/falls directly into deep water, dismount
			# locally. Preserve fall velocity and ordinary on-foot physics.
			_set_motorcycle_active(false)
			velocity.x = 0.0
			velocity.z = 0.0
		return
	# Resolve real blocking contacts in order; a floor or a ramp does not count.
	# Destroyed collision shapes are removed before the following physics tick.
	if flat.length_squared() <= 0.01:
		return
	var direction := flat.normalized()
	var forward_impact := direction.dot(-global_basis.z) > 0.0
	for i in get_slide_collision_count():
		var contact := get_slide_collision(i)
		for j in contact.get_collision_count():
			var other := contact.get_collider(j) as Node
			var normal := contact.get_normal(j)
			if not is_instance_valid(other) or absf(normal.y) > .52 or direction.dot(normal) >= -.09:
				continue
			if other.name==&"GrowthCollision":
				_bike_contact_normal = Vector3(normal.x,0,normal.z).normalized()
				_bike_contact_age = 0.0
			var breached := false
			if forward_impact and direction.dot(normal) < -.23 and other.is_in_group(&"arena_breach") and other.has_method(&"motorcycle_breach"):
				breached = bool(other.call(&"motorcycle_breach", contact.get_position(j), direction, global_position.y))
			if forward_impact and not breached and other.is_in_group(&"arena_enemy") and other.has_method(&"take_damage") and other.get(&"enabled"):
				if other.has_method(&"take_motorcycle_hit"):
					var closing := -flat.dot(normal)/MOTORCYCLE_SPEED
					var hit := bool(other.call(&"take_motorcycle_hit",closing))
					breached = not bool(other.get(&"enabled"))
					if hit and not breached:
						motorcycle_impact.emit(flat.length())
				else:
					other.call(&"take_damage", float(other.get(&"health")) * 4.0)
					breached = true
			if breached:
				# Keep the approach direction across the breach rather than inheriting
				# the zero or sideways velocity returned by the physics solver.
				velocity.x = flat.x * MOTORCYCLE_IMPACT_RETENTION
				velocity.z = flat.z * MOTORCYCLE_IMPACT_RETENTION
				motorcycle_impact.emit(flat.length())
			else:
				_bike_drift_blend = 0.0
				# An indestructible surface may redirect the bike but never lets it
				# pass into cover. Retain 75% of the tangential component only.
				velocity.x *= MOTORCYCLE_IMPACT_RETENTION
				velocity.z *= MOTORCYCLE_IMPACT_RETENTION
			return

	_retain_bike_ground_speed(flat,before,delta,grounded)

## A trimesh edge can report both a walkable face and its underside.
## The solver sometimes zeroes velocity on paved or natural terrain.
## Preserve only speed justified by the sweep or an independently clear path.
func _retain_bike_ground_speed(command: Vector3,before: Vector3,delta: float,grounded: bool) -> void:
	if not is_on_floor() or delta<=0.0 or not is_instance_valid(_frontier_ground):
		return
	var speed := command.length()
	if speed<16.0 or Vector2(velocity.x,velocity.z).length()>speed*.67:
		return
	var direction := command/speed
	var moved := global_position-before
	# The prior tick can briefly miss contact at the same seam. Allow
	# recontact after a shallow drop, but not on a genuine jump landing.
	if not grounded and absf(moved.y)>.18:
		return
	moved.y = 0.0
	var forward := moved.dot(direction)
	var target_run := speed*delta
	if forward<target_run*.12 or (moved-direction*forward).length_squared()>pow(target_run*.16,2.0):
		return
	var had_floor := false
	var had_backface := false
	for i in get_slide_collision_count():
		var hit := get_slide_collision(i)
		for j in hit.get_collision_count():
			var other := hit.get_collider(j) as Node
			if not is_instance_valid(other) or other.name!=&"TerrainCollision" or not _frontier_ground.is_ancestor_of(other):
				return
			var normal_y := hit.get_normal(j).y
			if absf(normal_y)<.72:
				return
			had_floor = had_floor or normal_y>.72
			had_backface = had_backface or normal_y<-.72
	if not had_floor or not had_backface:
		return
	var verified_run := forward
	if forward<target_run*.92:
		if not grounded or not _bike_seam_clearance(direction*(target_run-forward)):
			return
		verified_run = target_run
	var kept := direction*minf(speed,verified_run/delta)
	velocity.x = kept.x
	velocity.z = kept.z

## For a seam that cut the sweep short, verify the untraveled part without
## moving the rider. A floor ray checks slope/contact type; a lifted capsule
## sweep vetoes obstacles even when the original contacts were all terrain.
func _bike_seam_clearance(planar: Vector3) -> bool:
	var destination := global_position+planar
	var state := get_world_3d().direct_space_state
	var query := PhysicsRayQueryParameters3D.create(destination+Vector3.UP*.60,
		destination-Vector3.UP*.60,collision_mask,[get_rid()])
	var hit := state.intersect_ray(query)
	if hit.is_empty():
		return false
	var other := hit.collider as Node
	var normal: Vector3 = hit.normal
	var floor: Vector3 = hit.position
	var rise := floor.y-global_position.y
	if not is_instance_valid(other) or other.name!=&"TerrainCollision" or not _frontier_ground.is_ancestor_of(other) \
			or normal.y<.85 or absf(rise)>.12+planar.length()*.45 or _motorcycle_in_deep_water(floor):
		return false
	var raised := global_transform
	raised.origin.y += .14
	return not test_move(raised,planar+Vector3.UP*rise,null,safe_margin)

func _restore_motorcycle_footing(before: Vector3,away: Vector3) -> Vector3:
	if not away.is_zero_approx():
		var query := PhysicsShapeQueryParameters3D.new()
		query.shape = _capsule
		query.collision_mask = collision_mask
		query.exclude = [get_rid()]
		for distance: float in [.40,.65,.90]:
			var candidate: Vector3 = _frontier_ground.call(&"nearby_recovery_ground",before+away*distance)
			if not candidate.is_finite():
				continue
			query.transform = Transform3D(Basis.IDENTITY,candidate+_body_shape.position)
			if get_world_3d().direct_space_state.intersect_shape(query,1).is_empty():
				return candidate
	return before+Vector3.UP*.035

func _sample_lower_suit_feet() -> void:
	_suit_feet_previous = _suit_feet_current
	_suit_feet_current = global_position

func _update_view_samples_after_motion(delta: float) -> void:
	_sample_lower_suit_feet()
	_update_camera(delta)
	_camera_previous_position = _camera_current_position
	_step_view_offset *= exp(-17.0*delta)
	_camera_current_position = _head.global_position + _step_view_offset
	if _hold_camera_below_ceiling:
		# Do not blend a higher, pre-overhang height back into a low opening.
		_camera_previous_position.y = minf(_camera_previous_position.y, _camera_current_position.y)

func _tick_relay_ladder(delta: float, axes: Vector2, wish: Vector3) -> bool:
	_ladder_regrab = maxf(0.0,_ladder_regrab-delta)
	ladder_climb_axis = 0.0
	if not is_instance_valid(_relay_ladder):
		is_ladder_climbing = false
		_ladder_dismounting = false
		if _ladder_regrab>0.0 or absf(axes.y)<.21 or motorcycle_active or _dash_remaining>0.0 or _grapple_time>0.0:
			return false
		var best := LADDER_MOUNT_RANGE*LADDER_MOUNT_RANGE
		for marker: Node in get_tree().get_nodes_in_group(&"relay_ladder"):
			var ladder := marker as Marker3D
			if not is_instance_valid(ladder) or ladder.is_queued_for_deletion():
				continue
			var offset := global_position-ladder.global_position
			var rise: float = ladder.get_meta(&"rise")
			var distance := Vector2(offset.x,offset.z).length_squared()
			if distance>best or offset.y<-.34 or offset.y>rise+.72:
				continue
			# An optional narrow access bay must not attract visitors from
			# either marked walking lane alongside its ladder.
			if ladder.has_meta(&"mount_half_width") \
					and absf(offset.dot(ladder.global_basis.x.normalized()))>float(ladder.get_meta(&"mount_half_width")):
				continue
			# The museum's near shaft sits on a through aisle. Ascend only
			# when approaching its rungs from the south, not walking through
			# the gallery toward its next exhibit. Existing ladders are unchanged.
			if ladder.get_meta(&"north_approach_only",false) and offset.y<rise-.8:
				if offset.z<.10 or wish.z>-.30:
					continue
			# Backing past the bottom is just walking. Mounting to descend
			# here would immediately dismount and lock out the next climb.
			if axes.y>0.0 and offset.y<=LADDER_FOOT_CLEARANCE:
				continue
			var toward := Vector3(-offset.x,0,-offset.z)
			if toward.length_squared()>.05 and wish.dot(toward.normalized())<.18 and offset.y<rise-.8:
				continue
			if offset.z<-.25 and (offset.y<rise-.8 or wish.z<.21):
				continue
			# Don't pull a player back off the summit while they move into it.
			if offset.y>rise-.34 and axes.y<-.21:
				continue
			_relay_ladder = ladder
			best = distance
		if not is_instance_valid(_relay_ladder):
			return false
		is_ladder_climbing = true
	if _relay_ladder.is_queued_for_deletion() or Vector2(global_position.x-_relay_ladder.global_position.x,global_position.z-_relay_ladder.global_position.z).length_squared()>2.6*2.6:
		_leave_relay_ladder()
		return false
	if Input.is_action_just_pressed(&"jump") or (absf(axes.x)>.62 and absf(axes.y)<.32):
		var launch := wish*3.5
		_leave_relay_ladder()
		velocity = launch if not Input.is_action_just_pressed(&"jump") else launch+Vector3(0,4.7,2.0)
		if not launch.is_zero_approx():
			move_and_slide()
		return true
	is_wall_climbing = false
	is_sliding = false
	is_sprinting = false
	_set_low(false)
	velocity = Vector3.ZERO
	var base := _relay_ladder.global_position
	var top := base.y+float(_relay_ladder.get_meta(&"rise"))
	if _ladder_dismounting:
		var exit := Vector3(base.x,top+.18,base.z-1.74)
		var remaining := exit-global_position
		if remaining.length()<=.08:
			_leave_relay_ladder()
			velocity = Vector3(0,-.65,-2.2)
		else:
			move_and_collide(remaining.limit_length(4.0*delta))
		return true
	var align := Vector3(base.x-global_position.x,0,base.z-global_position.z)
	var up := -axes.y*LADDER_SPEED
	# Mounting from the summit must clear the deck before moving down.
	if align.length()>.24 and global_position.y>=top-.08 and up<0.0:
		up=0.0
	if up<0.0 and global_position.y<=base.y+LADDER_FOOT_CLEARANCE:
		_leave_relay_ladder()
		velocity = wish*2.6
		return false
	if up>0.0 and global_position.y>=top+.17:
		_ladder_dismounting = true
		return true
	var previous_y := global_position.y
	move_and_collide(align.limit_length(7.3*delta)+Vector3.UP*up*delta)
	ladder_climb_axis = clampf((global_position.y-previous_y)/maxf(delta*LADDER_SPEED,0.001),-1.0,1.0)
	return true

func is_relay_ladder_exiting() -> bool:
	return is_ladder_climbing and _ladder_dismounting

func relay_ladder_for_pose() -> Marker3D:
	# During the summit walk-off the visible hands fade back to the weapon.
	if not is_ladder_climbing or _ladder_dismounting or not is_instance_valid(_relay_ladder):
		return null
	return _relay_ladder

func _leave_relay_ladder() -> void:
	_relay_ladder = null
	is_ladder_climbing = false
	ladder_climb_axis = 0.0
	_ladder_dismounting = false
	_ladder_regrab = .48

func _wall_climb_normal(heading: Vector3) -> Vector3:
	# Check current capsule contact, not a stale collision or a distant ray.
	_wall_audio_collider = null
	var direction := Vector3(heading.x,0.0,heading.z).normalized()
	var hit := KinematicCollision3D.new()
	if not test_move(global_transform,direction*WALL_CLIMB_REACH,hit):
		return Vector3.ZERO
	for i in hit.get_collision_count():
		var collider := hit.get_collider(i) as CollisionObject3D
		var normal := hit.get_normal(i)
		if is_instance_valid(collider) and not collider.is_in_group(&"basin_boundary") \
				and (collider.collision_layer & 1)!=0 and absf(normal.y)<0.23 and normal.dot(direction)<-0.57:
			_wall_audio_collider = collider
			_wall_audio_position = hit.get_position(i)
			_wall_audio_normal = normal
			_wall_audio_shape = hit.get_collider_shape_index(i)
			return Vector3(normal.x,0.0,normal.z).normalized()
	return Vector3.ZERO

func _try_begin_mantle(inward: Vector3) -> bool:
	# Probe the top only after a real wall-climbing contact. Forward, rear
	# and side samples reject rails and corners with no room to stand.
	var from := global_transform
	var feet := from.origin
	var cross := inward*MANTLE_DISTANCE
	var landing := feet+cross
	var strafe := inward.cross(Vector3.UP)*MANTLE_SUPPORT_SIDE
	var surface_ray := PhysicsRayQueryParameters3D.create(
		landing+Vector3.UP*(MANTLE_RISE+MANTLE_CLEARANCE),landing+Vector3.DOWN*.12,
		1,[get_rid()])
	var world := get_world_3d().direct_space_state
	var walkable := cos(floor_max_angle)
	var top := world.intersect_ray(surface_ray)
	if top.is_empty() or Vector3(top.normal).y<walkable:
		return false
	var top_y := Vector3(top.position).y
	var rise := top_y-feet.y
	if rise<-.06 or rise>MANTLE_RISE:
		return false
	var lift := Vector3.UP*maxf(.008,rise+MANTLE_CLEARANCE)
	var lifted := Transform3D(from.basis,feet+lift)
	# Check the full standing capsule, including the approach and overhead,
	# before beginning the animation. Actual movement is also swept every tick.
	if test_move(from,lift) or test_move(lifted,cross):
		return false
	for spot: Vector3 in [landing+strafe,landing-strafe,landing-inward*.20,landing+inward*.20]:
		surface_ray.from = Vector3(spot.x,top_y+.12,spot.z)
		surface_ray.to = Vector3(spot.x,top_y-.12,spot.z)
		var support := world.intersect_ray(surface_ray)
		if support.is_empty() or Vector3(support.normal).y<walkable or absf(Vector3(support.position).y-top_y)>.105:
			return false
	_mantle_origin = feet
	_mantle_lift = lift
	_mantle_cross = cross
	mantle_progress = 0.0
	is_mantling = true
	is_wall_climbing = false
	is_sprinting = false
	is_sliding = false
	_jump_buffer = 0.0
	_coyote = 0.0
	return true

func _tick_mantle(delta: float) -> void:
	if _dash_button_held():
		_dash_needs_release = true
	mantle_progress = minf(1.0,mantle_progress+delta/MANTLE_DURATION)
	var at := _mantle_origin+_mantle_lift*smoothstep(0.0,.43,mantle_progress) \
		+_mantle_cross*smoothstep(.43,1.0,mantle_progress)
	# Do not cross even diagonally until the lift is complete. A physics
	# tick can straddle the bend, so finish lifting as a separate sweep.
	var vertical := Vector3.UP*(at.y-global_position.y)
	var planar := Vector3(at.x-global_position.x,0.0,at.z-global_position.z)
	velocity = Vector3.ZERO
	if (vertical.length_squared()>0.00000001 and move_and_collide(vertical)!=null) or (planar.length_squared()>0.00000001 and move_and_collide(planar)!=null):
		_wall_climb_blocked = true
		_end_mantle()
	elif mantle_progress>=1.0:
		_end_mantle()
		# Settle gently on the actual geometry; a destroyed ledge remains
		# fallable and never grants an extra jump until a floor is reached.
		velocity.y = -0.5
		move_and_slide()
		if not is_on_floor():
			apply_floor_snap()
		if is_on_floor():
			_air_jumps_used = 0
			_air_dash_available = true
			ledge_mantled.emit(global_position)
	_update_view_bob(delta,global_position,false)
	_sample_lower_suit_feet()
	_update_camera(delta)
	_camera_previous_position = _camera_current_position
	_step_view_offset *= exp(-17.0*delta)
	_camera_current_position = _head.global_position+_step_view_offset
	_update_movement_label(not is_mantling and is_on_floor())

func _end_mantle() -> void:
	is_mantling = false
	mantle_progress = 0.0

func _try_auto_step(direction: Vector3) -> bool:
	# Do not cast every frame while walking. First confirm that the previous
	# swept motion met an actual face in the direction the player is holding.
	if not is_on_wall() or direction.length_squared()<0.1:
		return false
	var blocked_forward := false
	for i in get_slide_collision_count():
		var wall := get_slide_collision(i)
		var normal := wall.get_normal()
		if absf(normal.y)<cos(floor_max_angle) and normal.dot(direction)<-0.38:
			blocked_forward = true
			break
	if not blocked_forward:
		return false

	var from := global_transform
	var feet := from.origin
	var world := get_world_3d().direct_space_state
	var walkable := cos(floor_max_angle)
	var landing := feet+direction*AUTO_STEP_PROBE_DISTANCE
	# Two top samples reject railings/knife edges and surfaces that aren't floors.
	var top := PhysicsRayQueryParameters3D.create(landing+Vector3.UP*(AUTO_STEP_HEIGHT+AUTO_STEP_CLEARANCE),landing+Vector3.DOWN*0.10,1,[get_rid()])
	var surface := world.intersect_ray(top)
	if surface.is_empty() or Vector3(surface.normal).dot(Vector3.UP)<walkable:
		return false
	var rise := float(Vector3(surface.position).y-feet.y)
	if rise<AUTO_STEP_MIN or rise>AUTO_STEP_HEIGHT:
		return false
	top.from += direction*0.20
	top.to += direction*0.20
	var support := world.intersect_ray(top)
	if support.is_empty() or Vector3(support.normal).dot(Vector3.UP)<walkable or absf(Vector3(support.position).y-Vector3(surface.position).y)>0.105:
		return false

	# Both full capsule sweeps must pass before moving the player. Commit the
	# same short path through the physics solver, then let the floor snap settle.
	var lift := Vector3.UP*(rise+AUTO_STEP_CLEARANCE)
	var lifted := Transform3D(from.basis,feet+lift)
	var cross := direction*AUTO_STEP_PROBE_DISTANCE
	if test_move(from,lift) or test_move(lifted,cross):
		return false
	var start := global_position
	if move_and_collide(lift)!=null:
		return false
	move_and_collide(cross)
	var travel := global_position-start
	# Ease the eye onto the ledge rather than snapping after the capsule.
	_head.position.y -= travel.y
	_step_view_offset -= Vector3(travel.x,0.0,travel.z)
	if travel.y > .18:
		traversal_motion.emit(&"step",clampf(travel.y/.57,.28,1.0),0.0)
	return travel.y>=AUTO_STEP_MIN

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
	# Trim the bottom of the probe so its clearance check does not hit the
	# supporting floor, but keep the height and radius of the standing head.
	var probe_center := STAND_HEIGHT - _stand_probe.height * 0.5 + 0.006
	query.transform = Transform3D(Basis.IDENTITY, global_position + Vector3.UP * probe_center)
	query.collision_mask = collision_mask
	query.exclude = [get_rid()]
	return get_world_3d().direct_space_state.intersect_shape(query, 1).is_empty()

func _update_view_bob(delta: float, feet_before: Vector3, grounded: bool) -> void:
	var target := 0.0
	if grounded and not is_sliding:
		var traveled := global_position - feet_before
		var distance := Vector2(traveled.x, traveled.z).length()
		if distance > 0.0001:
			var stride := CROUCH_STRIDE if is_crouched else (SPRINT_STRIDE if is_sprinting else WALK_STRIDE)
			var gait_speed := CROUCH_SPEED if is_crouched else (SPRINT_SPEED if is_sprinting else WALK_SPEED)
			var gait_height := CROUCH_BOB_HEIGHT if is_crouched else (SPRINT_BOB_HEIGHT if is_sprinting else WALK_BOB_HEIGHT)
			_bob_phase = fposmod(_bob_phase + TAU * distance / stride, TAU)
			if camera_motion:
				var pace := smoothstep(0.5, gait_speed, distance / maxf(0.0001, delta))
				target = gait_height * pace * (ADS_BOB_SCALE if aim_fov > 0.0 else 1.0)
	# Keep phase on stop, takeoff and slides. Fade the envelope instead of
	# resetting to a different part of the stride or adding a camera rotation.
	_bob_strength = lerpf(_bob_strength, target, 1.0 - exp(-BOB_BLEND_RATE * delta))

func _update_camera(delta: float) -> void:
	var planar_speed := Vector2(velocity.x, velocity.z).length()
	var animated_view := camera_motion and aim_fov <= 0.0
	_landing_dip = move_toward(_landing_dip, 0.0, delta * 0.51)
	var eye_y := EYE_LOW if is_crouched else EYE_STANDING
	var bob := -cos(_bob_phase) * _bob_strength
	var next_eye_y := lerpf(_head.position.y, eye_y + bob - (_landing_dip if animated_view else 0.0), 1.0 - exp(-17.0 * delta))
	_hold_camera_below_ceiling = false
	if is_crouched and next_eye_y > EYE_LOW + 0.06:
		# The capsule lowers instantly; don't let the smoothing send the camera
		# through a low overhang when we crouch or slide at the last moment.
		var ceiling_ray := PhysicsRayQueryParameters3D.create(
			global_position + Vector3.UP * EYE_LOW,
			global_position + Vector3.UP * (next_eye_y + VIEW_CLEARANCE),
			collision_mask,
			[get_rid()]
		)
		var overhead := get_world_3d().direct_space_state.intersect_ray(ceiling_ray)
		if not overhead.is_empty():
			var ceiling_point: Vector3 = overhead["position"]
			next_eye_y = maxf(EYE_LOW, ceiling_point.y - global_position.y - VIEW_CLEARANCE)
			_hold_camera_below_ceiling = true
	_head.position.y = next_eye_y
	# The observation lens can reach below the ordinary weapon FOV floor.
	var min_fov := 1.0 if observation_fov else 2.0
	var target_fov := clampf(aim_fov, min_fov, base_fov) if aim_fov > 0.0 else base_fov
	if animated_view:
		target_fov += inverse_lerp(WALK_SPEED, SLIDE_ENTRY_SPEED, clampf(planar_speed, WALK_SPEED, SLIDE_ENTRY_SPEED)) * MAX_SPEED_FOV
	_camera_roll_target = deg_to_rad(1.5) if is_sliding and animated_view else 0.0
	_camera_fov_target = target_fov

func _dash_button_held() -> bool:
	return InputMap.has_action(&"dash") and Input.is_action_pressed(&"dash")

func _end_dash(block_held_input: bool) -> void:
	if _dash_remaining > 0.0 or not _dash_direction.is_zero_approx():
		var planar := Vector2(velocity.x, velocity.z).limit_length(SPRINT_SPEED)
		velocity.x = planar.x
		velocity.z = planar.y
	_dash_remaining = 0.0
	_dash_direction = Vector3.ZERO
	if block_held_input and _dash_button_held():
		_dash_needs_release = true

func _update_footsteps(feet_before: Vector3, grounded: bool) -> void:
	if not grounded or is_sliding:
		_step_distance = 0.0
		return
	var travel := global_position - feet_before
	var distance := Vector2(travel.x, travel.z).length()
	if distance < 0.009:
		return
	var stride := CROUCH_STRIDE if is_crouched else (SPRINT_STRIDE if is_sprinting else WALK_STRIDE)
	_step_distance += distance
	if _step_distance < stride:
		return
	_step_distance = fmod(_step_distance, stride)
	var gait: StringName = &"crouch" if is_crouched else (&"sprint" if is_sprinting else &"walk")
	var take := _step_index % 4
	_last_step_surface_id = _underfoot_material()
	if _wet_ground_audio():
		_step_audio.stream = FIELD_AUDIO.sample(&"wade",take)
	elif _last_step_surface_id>=0:
		_step_audio.stream = SURFACE_ACOUSTICS.sample(_last_step_surface_id,false,take)
	else:
		_step_audio.stream = FIELD_AUDIO.sample(_underfoot_surface(),take)
	_step_audio.volume_db = -21.0 if is_crouched else (-13.0 if is_sprinting else -16.0)
	_step_audio.pitch_scale = 0.93 if is_crouched else (1.06 if is_sprinting else 1.0)
	var foot_side := -.16 if _step_index%2==0 else .16
	_step_audio.global_position=_feet_audio_point(foot_side)
	_step_index += 1
	_step_audio.play()
	footstep.emit(gait)
	# Only natural terrain collision can send a print. Floors, decks,
	# ladders, water movement and sliding retain their original behavior.
	var direction:=Vector3(travel.x,0.,travel.z).normalized()
	var offset:=Vector3(-direction.z,0.,direction.x)*foot_side
	var landing:=global_position+offset
	# Godot's floor snap can report grounded without a slide collision
	# on this exact frame. Check the planted foot just once per stride.
	var query:=PhysicsRayQueryParameters3D.create(landing+Vector3.UP*.29,
		landing-Vector3.UP*.56,collision_mask,[get_rid()])
	var contact:=get_world_3d().direct_space_state.intersect_ray(query)
	if not contact.is_empty():
		var ground:=contact.collider as Node3D
		if ground!=null and String(ground.name).begins_with("TerrainCollision"):
			ground_print_step.emit(contact.position,direction,foot_side<0.0,gait)


func _contact_surface_id(collider: Object, at: Vector3, shape_index: int, normal: Vector3) -> int:
	if not is_instance_valid(collider):
		return -1
	if collider is CollisionObject3D and shape_index>=0:
		var owner_id: int = collider.shape_find_owner(shape_index)
		var shape: Object = collider.shape_owner_get_owner(owner_id)
		if is_instance_valid(shape) and shape.has_meta(&"crackshot_surface_id"):
			var shape_id: Variant = shape.get_meta(&"crackshot_surface_id")
			if shape_id is int and SURFACE_ACOUSTICS.valid_id(shape_id):
				return shape_id
	if collider.has_meta(&"crackshot_surface_id"):
		var body_id: Variant = collider.get_meta(&"crackshot_surface_id")
		if body_id is int and SURFACE_ACOUSTICS.valid_id(body_id):
			return body_id
	if surface_material_resolver.is_valid():
		var result: Variant = surface_material_resolver.call(collider,at,shape_index,normal)
		if result is int and SURFACE_ACOUSTICS.valid_id(result):
			return result
	return -1

func _underfoot_material() -> int:
	var hit := _floor_audio_contact()
	if hit==null:
		return -1
	return _contact_surface_id(hit.get_collider(),hit.get_position(),hit.get_collider_shape_index(),hit.get_normal())

func _floor_audio_contact() -> KinematicCollision3D:
	if not is_on_floor():
		return null
	var best: KinematicCollision3D
	var alignment := .0
	for i in get_slide_collision_count():
		var hit := get_slide_collision(i)
		if hit.get_normal().dot(up_direction) < cos(floor_max_angle+.01):
			continue
		var score := hit.get_normal().dot(get_floor_normal())
		if score > alignment:
			alignment = score
			best = hit
	return best

func _tick_climb_surface_audio(delta: float, ladder: bool, movement: float) -> void:
	# Use resolved movement instead of the weapon view. Workshop disables
	# weapons completely, but physically moving up a sample still makes sound.
	if movement < .04:
		if not is_wall_climbing and not is_ladder_climbing:
			_climb_contact_progress = 1.0
		return
	_climb_contact_progress += delta * minf(movement,1.0) * (3.36 if ladder else 3.82)
	if _climb_contact_progress < 1.0 or _climb_contact_cooldown > 0.0:
		return
	_climb_contact_progress = fmod(_climb_contact_progress,1.0)
	_climb_contact_cooldown = .16
	_play_climb_surface_contact(ladder)

func _play_climb_surface_contact(ladder: bool) -> void:
	if not is_instance_valid(_climb_audio):
		return
	_last_climb_surface_id = -1
	if ladder and is_instance_valid(_relay_ladder):
		_last_climb_surface_id = _contact_surface_id(_relay_ladder,global_position,-1,Vector3.ZERO)
	elif not ladder and (is_wall_climbing or is_mantling) and is_instance_valid(_wall_audio_collider):
		_last_climb_surface_id = _contact_surface_id(_wall_audio_collider,_wall_audio_position,_wall_audio_shape,_wall_audio_normal)
	var clip := SURFACE_ACOUSTICS.sample(_last_climb_surface_id,true,_climb_sound_take)
	_climb_audio.stream = clip if clip!=null else FIELD_AUDIO.sample(&"rung" if ladder else &"wall_grip")
	_climb_audio.volume_db = -20.0 if clip!=null else -23.0
	_climb_audio.pitch_scale = 1.0
	var reach := to_global(Vector3(0,.95,-.48))
	if ladder and is_instance_valid(_relay_ladder):
		var base := _relay_ladder.global_position
		reach=Vector3(base.x,reach.y,base.z)
	elif not ladder and (is_wall_climbing or is_mantling) and is_instance_valid(_wall_audio_collider):
		reach=_wall_audio_position+_wall_audio_normal*.08
	_climb_audio.global_position=reach
	_climb_sound_take += 1
	_climb_audio.play()

func _underfoot_surface() -> StringName:
	var contact := _floor_audio_contact()
	return FIELD_AUDIO.surface(contact.get_collider()) if contact!=null else &"stone"

## Water foley follows the actual struck terrain, not the camera altitude.
## Hard bridge and indoor contacts retain their authored material playback.
func _wet_ground_audio() -> bool:
	var contact := _floor_audio_contact()
	if contact==null or is_swimming:
		return false
	var collider := contact.get_collider() as Node
	if not is_instance_valid(collider) or collider.name!=&"TerrainCollision":
		return false
	if not is_instance_valid(_frontier_ground):
		_frontier_ground=get_tree().get_first_node_in_group(&"frontier_ground") as Node3D
	# The ripple predicate tolerates a point .12 m above the water plane.
	# Raise the contact .16 m so only genuinely submerged ground can splash.
	const SUBMERGENCE_PROBE := Vector3.UP*.16
	return is_instance_valid(_frontier_ground) and _frontier_ground.has_method(&"water_disturbance_contact_at") \
		and bool(_frontier_ground.call(&"water_disturbance_contact_at",contact.get_position()+SUBMERGENCE_PROBE))

func _play_landing(speed: float) -> void:
	if speed<3.8 or not is_instance_valid(_landing_audio):
		return
	var force := smoothstep(3.8,17.0,speed)
	_last_landing_surface_id = _underfoot_material()
	var clip := FIELD_AUDIO.sample(&"wade",_landing_take%4) if _wet_ground_audio() \
		else SURFACE_ACOUSTICS.landing(_last_landing_surface_id,_landing_take)
	if clip==null:
		var surface := _underfoot_surface()
		clip = FIELD_AUDIO.sample(&"land",(1 if surface==&"metal" else (2 if surface==&"grit" else 0)))
	_landing_take += 1
	_landing_audio.stream = clip
	_landing_audio.volume_db = lerpf(-24.0,-12.0,force)
	_landing_audio.pitch_scale = lerpf(1.16,0.83,force)
	_landing_audio.global_position=_feet_audio_point(0.0)
	_landing_audio.play()

func _feet_audio_point(side: float) -> Vector3:
	var contact := _floor_audio_contact()
	var floor_point := global_position if contact==null else contact.get_position()
	return floor_point+Vector3.UP*.10+global_basis.x.normalized()*side

func _contact_audio(label: String) -> AudioStreamPlayer3D:
	var voice := AudioStreamPlayer3D.new()
	voice.name=label
	voice.bus=&"SFX"
	# The listener's own body stays at normal gain up close. Each cue
	# holds at its original contact instead of following the camera.
	voice.unit_size=2.5
	voice.max_distance=16.0
	voice.panning_strength=1.0
	add_child(voice)
	voice.top_level=true
	voice.global_position=global_position
	return voice

func _make_footsteps() -> void:
	_step_audio=_contact_audio("FootstepAudio")
	_slide_audio=_contact_audio("SlideFoley")
	_slide_audio.volume_db=-60.0
	_slide_audio_outgoing=_contact_audio("SlideFoleyAlternate")
	_slide_audio_outgoing.volume_db=-60.0
	_landing_audio=_contact_audio("LandingAudio")
	_swim_audio=_contact_audio("SwimStrokeFoley")
	_climb_audio=_contact_audio("ClimbSurfaceAudio")

func _update_movement_label(grounded_now: bool) -> void:
	if _dash_remaining > 0.0:
		movement_state = "DASH"
	elif is_ladder_climbing:
		movement_state = "LADDER"
	elif is_mantling:
		movement_state = "MANTLE"
	elif is_wall_climbing:
		movement_state = "CLIMB"
	elif not grounded_now:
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

func set_melee_invulnerable(value: bool) -> void:
	_melee_invulnerable = value

func add_melee_kill() -> void:
	if active and health > 0.0:
		shield_kills = mini(SHIELD_KILL_COST, shield_kills + 1)

func activate_energy_shield() -> bool:
	if not active or health <= 0.0 or _finisher_locked or shield_remaining > 0.0 or shield_kills < SHIELD_KILL_COST:
		return false
	shield_kills -= SHIELD_KILL_COST
	shield_remaining = SHIELD_DURATION+(2.0 if commander_perks.has(&"aegis") else 0.0)
	return true

func set_difficulty(value: Variant) -> void:
	difficulty = int(value) if value is int and value in [Difficulty.EASY, Difficulty.NORMAL, Difficulty.HARD] else Difficulty.NORMAL

func take_damage(amount: float) -> void:
	take_damage_from(amount,Vector3.INF)

func take_damage_from(amount: float, source: Vector3) -> void:
	if not active or health <= 0.0 or amount <= 0.0 or _melee_invulnerable or shield_remaining > 0.0:
		return
	var previous := health
	# Keep the earned Aegis reward useful without an activatable shield.
	var resistance := .88 if commander_perks.has(&"aegis") else 1.0
	health = maxf(0.0, health - amount*resistance*float(DIFFICULTY_DAMAGE[difficulty]))
	_regen_wait = HEALTH_REGEN_DELAY+float(DIFFICULTY_REGEN_DELTA[difficulty])-(MEDWEAVE_DELAY_BONUS if commander_perks.has(&"medweave") else 0.0)
	var bearing := Vector2.ZERO
	if source.is_finite():
		var offset := source-global_position
		offset.y = 0.0
		var basis := global_basis.orthonormalized()
		bearing = Vector2(basis.x.dot(offset),basis.z.dot(offset)).normalized()
	health_changed.emit(health)
	damage_received.emit(previous-health,bearing)
	if health <= 0.0:
		active = false
		_set_motorcycle_active(false)
		velocity = Vector3.ZERO
		died.emit()

func _tick_health_regen(delta: float) -> void:
	if not active or health <= 0.0 or health >= 100.0 or delta <= 0.0:
		return
	if not is_instance_valid(_frontier_ground):
		_frontier_ground = get_tree().get_first_node_in_group(&"frontier_ground") as Node3D
	if (is_instance_valid(_frontier_ground) and _frontier_ground.has_method(&"commander_blocks_regen_at")
			and bool(_frontier_ground.call(&"commander_blocks_regen_at",global_position))):
		return
	var time_to_heal := maxf(0.0, delta - _regen_wait)
	_regen_wait = maxf(0.0, _regen_wait - delta)
	if time_to_heal <= 0.0:
		return
	health = minf(100.0, health + time_to_heal * HEALTH_REGEN_RATE * float(DIFFICULTY_REGEN_RATE[difficulty]))
	health_changed.emit(health)

func reset_player(at: Vector3) -> void:
	lift_passenger=false
	_motorcycle_nitrous = 1.0
	_motorcycle_nitrous_active = false
	_motorcycle_nitrous_spent = false
	_leave_relay_ladder()
	_ladder_regrab = 0.0
	clear_stance_input()
	_end_mantle()
	is_wall_climbing = false
	_wall_climb_blocked = false
	set_traversal_mode(traversal_mode)
	global_position = at
	rotation = Vector3.ZERO
	velocity = Vector3.ZERO
	health = 100.0
	_regen_wait = 0.0
	_melee_invulnerable = false
	_finisher_locked = false
	_finisher_physics_eye = Vector3.ZERO
	_finisher_camera_offset = Vector3.ZERO
	_finisher_camera_angles = Vector3.ZERO
	_pitch = 0.0
	clear_pending_mouse_look()
	_recoil_pending = Vector2.ZERO
	_jump_buffer = 0.0
	_coyote = 0.0
	_air_jumps_used = 0
	_landing_dip = 0.0
	_bob_phase = 0.0
	_bob_strength = 0.0
	_step_distance = 0.0
	_step_index = 0
	_end_dash(false)
	_dash_cooldown = 0.0
	_air_dash_available = true
	_dash_needs_release = _dash_button_held()
	shield_kills = 0
	shield_remaining = 0.0
	if is_instance_valid(_step_audio):
		_step_audio.stop()
	_sprint_recovery = 0.0
	aim_fov = 0.0
	reload_presentation_zoom = 0.0
	observation_fov = false
	is_sliding = false
	is_sprinting = false
	is_crouched = false
	movement_state = "READY"
	is_swimming = false
	if is_instance_valid(_swim_audio):
		_swim_audio.stop()
	floor_snap_length = .32
	if is_instance_valid(_capsule):
		_capsule.height = STAND_HEIGHT
		_body_shape.position.y = STAND_HEIGHT * 0.5
		_head.position.y = EYE_STANDING
		_head.rotation = Vector3.ZERO
		_camera_roll = 0.0
		_camera_roll_target = 0.0
		_camera_fov_target = base_fov
		camera.fov = base_fov
		_reset_view_samples()
	active = true
	health_changed.emit(health)

func relocate_player(at: Vector3) -> void:
	_bike_drift_blend = 0.0
	lift_passenger=false
	_leave_relay_ladder()
	_ladder_regrab = 0.0
	clear_stance_input()
	_end_mantle()
	is_wall_climbing = false
	_wall_climb_blocked = false
	set_traversal_mode(traversal_mode)
	is_swimming = false
	if is_instance_valid(_swim_audio):
		_swim_audio.stop()
	floor_snap_length = .32
	# An evac does not refill health, magazines, or movement/shield resources.
	global_position = at
	rotation = Vector3.ZERO
	velocity = Vector3.ZERO
	_pitch = 0.0
	_head.rotation = Vector3.ZERO
	_coyote = 0.0
	_jump_buffer = 0.0
	_end_dash(false)
	_bob_strength = 0.0
	_landing_dip = 0.0
	_recoil_pending = Vector2.ZERO
	is_sprinting = false
	is_sliding = false
	clear_pending_mouse_look()
	_reset_view_samples()
