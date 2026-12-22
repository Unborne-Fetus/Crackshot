extends Node3D
## The player owns one wall-clock special window, independent of the active gun.
## All rendering meshes and effects here are built from original shapes.

const SUPER_DURATION: float = 6.0
const SUPER_CHARGE_MAX := 100
const SUPER_PASSIVE_INTERVAL := 3.0 # One point per three active seconds outside boss fights.
const SUPER_ENEMY_DAMAGE_RATE := .10
const SUPER_BOSS_DAMAGE_RATE := .025
const GRENADE_COOLDOWN: float = 3.0
const GRENADE_TAP_MAX: float = 0.17
const GRENADE_DOUBLE_WINDOW: float = 0.24
const GRENADE_THROW_RANGE_SCALE: float = 1.5
const GRENADE_ROLL_SPEED: float = 11.0
const GRENADE_ROLL_FUSE: float = 1.10
const GRENADE_ROLL_HEIGHT: float = 0.112
const FIRE_BUFFER_WINDOW: float = 0.14
## Reach to the collider surface from the player chest, not the enemy center.
const MELEE_REACH: float = 2.15
const MELEE_COOLDOWN: float = 1.47
const MELEE_DURATION: float = 1.34
const MELEE_IMPACT: float = 0.76
const MELEE_RECOVERY_START: float = 1.02
const FIELD_AUDIO := preload("res://scripts/field_audio.gd")
const WeaponHandling := preload("res://scripts/viewmodel_choreography.gd")
const WeaponInspect := preload("res://scripts/weapon_inspect.gd")
const SuitSleeve := preload("res://scripts/suit_sleeve.gd")
const FINISHERS := preload("res://scripts/finishers.gd")
const BLAST_RADIUS := 4.4
# Ground-plane area doubles at the square root of two, not twice the radius.
const GRENADE_SPLASH_RADIUS := BLAST_RADIUS*1.4142135623730951
const GRENADE_HEARING_RADIUS := 30.0
const BLAST_CORE_DAMAGE := 195.0
const BLAST_EDGE_DAMAGE := 76.0
const BLAST_COVER_LAYER := 1 # Solid level geometry, not crowd bodies or cosmetic debris.
const GRENADE_STEP: float = 1.0 / 60.0
const GRENADE_STEPS: int = 180
const GRENADE_GRAVITY := Vector3(0.0, -16.0, 0.0)
const LOCK_RANGE: float = 23.0
const LOCK_CONE_COS: float = 0.945 # About 19 degrees off center.
const DEADLOCK_MAX_TARGETS: int = 3
const SHOTGUN_SUPER_DAMAGE_SCALE := 1.5
const SHOTGUN_SUPER_SPREAD_SCALE := .45
const SPRINT_PISTOL_SPREAD: float = 0.048

signal pistol_fired
signal grenade_detonated(point: Vector3)
const REST_POSE := Vector3(0.31, -0.25, -0.54)
# Hip-only framing; aim optics and authored stock finishers keep their own alignment.
# Camera-space X values center each rendered barrel after its existing
# hip roll. Depth and height retain the established hand/readability fit.
const HIP_VIEW_X := [0.039,0.024,0.002,0.040]
const HIP_DUAL_X := .294
const HAND_HELD_NUDGE := [Vector3(0,.021,-.096),Vector3(0,.020,-.070),
	Vector3(0,-.013,-.162),Vector3(0,.015,-.100)]
const HAND_HELD_ROLL := [Vector3(-.035,.055,-.04),Vector3(-.025,.035,-.03),
	Vector3(-.020,.005,-.036),Vector3(-.025,.042,-.031)]
const CHEST_POSE := Vector3(0.17, -0.402, -0.51)
const DEADLOCK_INTERVAL: float = 0.22
const RECOIL_PITCH := [0.061, 0.009, 0.023, 0.076]
const RECOIL_YAW := [0.011, 0.0045, 0.005, 0.009]
const PISTOL_SLOT: int = 2
const SUPER_DEPLOY_TIME: float = 0.72
const SUPER_REVERT_TIME: float = 0.64
const DESTRUCTION_TIERS := [3, 1, 0, 2]
const SOFT_COVER_DEPTH := [0.16,0.31,0.22,0.51]
const SOFT_COVER_DAMAGE := [0.31,0.50,0.40,0.65]
const BREACH_PUNCH_DURATION := 0.29
var _breach_hand_time := 0.0
const Awareness = preload("res://scripts/combat_awareness.gd")
var awareness_squad: Callable
var neighboring_fire_listener: Callable
var wildlife_projectile_listener: Callable
var foliage_visual_listener: Callable
const FALL_OFF_START := [3.8, 29.0, 12.0, 220.0]
const FALL_OFF_FLOOR := [0.13, 0.50, 0.44, 0.97]
const RIFLE_RANGE := 3000.0
const SHOTGUN_CAPACITY := 16
const SHOTGUN_SEMI_INTERVAL := 0.30
const AUTO_HEAT_PER_SHOT := 0.0435
const AUTO_COOL_DELAY := 0.20
const AUTO_COOL_RATE := 0.72
const AUTO_RECOVERY_TEMP := 0.12
const LETHAL_HEAD_DAMAGE := 1000000.0
const VIEW_KICK := [1.50, 0.63, 1.0, 1.68]
const VIEW_RETURN := [6.7, 13.0, 8.0, 5.8]
const REPORT_VOLUME := [-7.0, -11.5, -8.0, -6.5]
const REPORT_TAKES: Array[StringName] = [&"scatter",&"automatic",&"pistol",&"long"]
var _report_takes := {}
const DEADLOCK_DAMAGE := 180.0
const SHOTGUN_PRESSURE_RANGE := 9.0
const SHOTGUN_CONTACT_LIM := 2.65
const HEAVY_CONVERSION_TIME := 0.60
const SAW_FIRE_READY := 0.84
const RIFLE_FIRE_READY := 0.83
const CONVERSION_REVERT_READY := 0.20
const RIFLE_CAPACITY := 12
const RIFLE_SUPER_CAPACITY := 12
const DUAL_PISTOL_INTERVAL := 0.16
const AUTO_PRESSURE_WINDOW := 0.40
const AUTO_PRESSURE_HITS := 3
const MAX_PRESSURE_RECORDS := 64
const GridlineFinish := preload("res://scripts/gridline_finish.gd")
const GridlineOpalite := preload("res://scripts/gridline_opalite.gd")
const Viewmodels = preload("res://scripts/arsenal_models.gd")
const WEAPONS := [
	{"name": "Breakbeam", "super": "CLOSE COLLAPSE", "detail": "Semi-automatic. Super: +50% pellet damage with a much tighter spread.", "capacity": SHOTGUN_CAPACITY, "reload": 0.88, "interval": SHOTGUN_SEMI_INTERVAL, "damage": 35.0, "range": 46.5, "spread": 0.087, "pellets": 10, "auto": false, "accent": Color("#ffb36d")},
	{"name": "Gridline", "super": "COLD CIRCUIT", "detail": "Burst fire to manage heat. Coolant prevents overheating until the conversion ends.", "capacity": 40, "reload": 0.92, "interval": 0.064, "damage": 23.0, "range": 186.0, "spread": 0.018, "pellets": 1, "auto": true, "accent": Color("#64e9d0")},
	{"name": "Blondie's Gun", "super": "TIME STOP", "detail": "One clean hit takes down a regular enemy. Time Stop freezes the world while you move and fire.", "capacity": 6, "reload": 1.5, "interval": 0.25, "damage": 31.0, "range": 96.0, "spread": 0.012, "pellets": 1, "auto": false, "accent": Color("#c09cff")},
	{"name": "Longbreath", "super": "THROUGH LINE", "detail": "Head hits refill the magazine. Super: twice the rate and 50% more damage.", "capacity": RIFLE_CAPACITY, "reload": 1.04, "interval": 0.82, "damage": 116.0, "range": RIFLE_RANGE, "spread": 0.0, "pellets": 1, "auto": false, "accent": Color("#8ab8ff")},
]
const WEAPON_ACTIONS := [&"weapon_1", &"weapon_2", &"weapon_3", &"weapon_4"]

var active: bool = true:
	set(value):
		active = value
		if not value:
			_cancel_input()
var aiming: bool = false
var _aim_blend: float = 0.0
var _scope_presentation_blend := 0.0
var _inspect_elapsed := -1.0
var _inspect_enhanced := false
var _inspect_hot_auto := false
var _inspect_shell_mark := -1
var _inspect_rng := RandomNumberGenerator.new()
var _inspect_last_offset := Vector3.ZERO
var _suit_last_offset := Vector3.ZERO
var _mirror_last_offset := Vector3.ZERO
var _scenery_last_offset := Vector3.ZERO
var held_scenery_clearance := true
var _scenery_query := PhysicsRayQueryParameters3D.new()
var _hip_draw_last_offset := Vector3.ZERO
const HIP_DRAW_SECONDS := .38
const HIP_STOW_SECONDS := .34
const HIP_STOW_HANDOFF := .68
var _hip_animation := 0
var _hip_elapsed := 0.0
var _hip_render_slot := 0
var _hip_outgoing_pose := Transform3D.IDENTITY
var _hip_stow_visible := false
var atrium_held_barrier: Node3D
const ATRIUM_HELD_LAYER := preload("res://scripts/atrium_wall_mirrors.gd").HELD_VIEW_LAYER
var _sprint_blend: float = 0.0
var _super_blend: float = 0.0
var _grenade_stow: float = 0.0
const UTILITY_RELEASE_TIME := 0.30
var _utility_hand: Node3D
var _utility_canister: Node3D
var _utility_emitter: MeshInstance3D
var _grenade_release_visual := 0.0
var _grenade_rolled_visual := false
var _last_shield_visual := 0.0
var _shield_raise_visual := 0.0
var touch_input := false
var _modal_input_suspended := false
var workshop_observer := false:
	set(value):
		workshop_observer = value
		if is_instance_valid(_view):
			_view.visible = _weapon_visible()
var observing := false:
	set(value):
		observing = value
		if value:
			_cancel_input()
		if is_instance_valid(_view):
			_view.visible = _weapon_visible()
var hub_polisher_active := false:
	set(value):
		if hub_polisher_active == value:
			return
		hub_polisher_active = value
		if value:
			_cancel_input()
		if is_instance_valid(_view):
			_view.visible = _weapon_visible()
var input_suspended: bool:
	get:
		return _modal_input_suspended or hub_polisher_active or observing
	set(value):
		_modal_input_suspended = value
		if value:
			_cancel_input()
var pistol_only := false
var reload_disabled := false
var trigger_locked := false
var holstered := false
var slot: int = 0
var last_weapon_slot := -1
var magazines: Array[int] = [SHOTGUN_CAPACITY, 40, int(WEAPONS[PISTOL_SLOT]["capacity"]), RIFLE_CAPACITY]
var super_remaining: float = 0.0
var super_charge := 0.0
var _super_passive_elapsed := 0.0
var _temporary_rifle_mag := RIFLE_SUPER_CAPACITY
var _reloading_temporary := false
var _pistol_shot_side := 0
var _next_pistol_side := 0
var _conversion_fire_remaining := 0.0
var grenade_remaining: float = 0.0
var hit_flash: float = 0.0
var _melee_remaining: float = 0.0
var _melee_elapsed: float = MELEE_DURATION
var _finisher_style: int = 0
var _finisher_sidearm_visible := false
var _next_finisher: int = 0
const MELEE_CHAIN_LIMIT := 3
const MELEE_CHAIN_DISTANCE := 4.75
const MELEE_CHAIN_SPEED := 17.0
var _melee_chain_count := 0
var _melee_chain_queued := false
var _melee_chain_target: CollisionObject3D
var _melee_chain_time := 0.0
var _melee_killed := false
var _melee_target: CollisionObject3D
const TRAVERSAL_VIEW = preload("res://scripts/traversal_view.gd")
var _motion_beat: StringName = &""
var _motion_time := 0.0
var _motion_force := 0.0
var _motion_lean := 0.0
const TRAVERSAL_HANDOFF_SECONDS := .105
var _motion_visible_position := Vector3.ZERO
var _motion_visible_rotation := Vector3.ZERO
var _motion_handoff_position := Vector3.ZERO
var _motion_handoff_rotation := Vector3.ZERO
var _gait_clock := 0.0
const CLIMB_POSE = preload("res://scripts/climb_pose.gd")
var _climb_phase := .24
var _mantle_pose := 0.0
var _climb_blend := 0.0
var _glove: Node3D
var _melee_boot: Node3D
var _melee_palm: Node3D
var _grab_glove: Node3D
var _grab_fingers: Array[Node3D] = []
var _palm_fingers: Array[Node3D] = []
var _ladder_rest_blend := 0.0
var _left_hold_pose: Dictionary = {}
var _right_hold_pose: Dictionary = {}
var _suit_links: Array[Node3D] = []
var _continuous_sleeves: Array[MeshInstance3D] = []
var _player_skin: Node3D
var _finisher_basis := Basis.IDENTITY
var _finisher_direction := Vector3.ZERO
var _finisher_approach: float = 0.0
var _finisher_focus := Vector3.ZERO
var _grenade_aiming: bool = false
var _grenade_pressed: bool = false
var _grenade_hold_elapsed: float = 0.0
var _grenade_pending: float = 0.0
var _arc_dots: Array[MeshInstance3D] = []
var _impact_marker: MeshInstance3D
var _locks: Array[Dictionary] = []
var _deadlock_queue: Array[WeakRef] = []
var _shot_cooldowns: Array[float] = [0.0, 0.0, 0.0, 0.0]
var _reload_remaining: float = 0.0
var _reload_slot: int = -1
var _reload_duration := 0.0
const SIDEARM_CASE_PHASE := Viewmodels.ColtNavy.DROP_PHASE
const SIDEARM_CASE_COUNT := 6
const SIDEARM_CASE_LIMIT := 24
var _sidearm_cases: Array[Dictionary] = []
var _sidearm_case_mesh: CylinderMesh
var _sidearm_case_lip: TorusMesh
var _sidearm_case_inset: CylinderMesh
var _reload_shell_count := 0
var _equip_remaining: float = 0.0
var _pending_fire_remaining: float = 0.0
var _shot_pose: float = 0.0
var _auto_heat := 0.0
var _auto_cooling_delay := 0.0
var _auto_overheated := false
var long_range_obstruction: Callable
var _empty_notice: float = 0.0
const COMBAT_RESIDUE := preload("res://scripts/combat_residue.gd")
var _combat_residue: Node3D
var _actor: CharacterBody3D
var _camera: Camera3D
var _view: Node3D
var _held_art: Node3D
const HELD_ART_WIDTH := 1.25
const HeldArtLayout := preload("res://scripts/held_art_layout.gd")
const HELD_ART_SIDEARM_ARG := "--large-held-sidearm"
const HELD_ART_SNIPER_ARG := "--large-held-sniper"
var _held_art_large_sidearm: bool = false
var _held_art_large_sniper: bool = false
var _held_art_size: float = 1.0
var _barrel_end: Node3D
var _second_barrel_end: Node3D
var _models: Array[Node3D] = []
var _viewmodel_rigs: Array[Dictionary] = []
var _model_artist: RefCounted
var _gridline_opalite: RefCounted
const ProjectileFeedback := preload("res://scripts/projectile_feedback.gd")
var _effects: Array[Dictionary] = []
var _impact_feedback := ProjectileFeedback.new()
var _surface_marks: Array[MeshInstance3D] = []
var _shot_visuals: Array[Dictionary] = []
var _grenades: Array[Dictionary] = []
var _commander_rockets: Array[Dictionary] = []
var _commander_reward: StringName = &""
var _rotor_angle := 0.0
var _i: int = 0
var _role_clock := 0.0
var _auto_pressure: Dictionary = {}
var _rng := RandomNumberGenerator.new()
var _sound: AudioStreamPlayer
var _sound_random := RandomNumberGenerator.new()

func setup(player: CharacterBody3D, camera: Camera3D) -> void:
	if pistol_only:
		slot = PISTOL_SLOT
	_actor = player
	_combat_residue = COMBAT_RESIDUE.new()
	_combat_residue.name = &"CombatResidue"
	add_child(_combat_residue)
	if player.has_signal(&"traversal_motion"):
		player.connect(&"traversal_motion",_play_traversal_motion)
	_camera = camera
	# The actor publishes the interpolated camera at its normal process
	# priority. Resolve muzzle FX only after that camera's render pose.
	process_priority = maxi(process_priority,player.process_priority+1)
	_view = Node3D.new()
	_view.name = "WeaponHands"
	_camera.add_child(_view)
	_view.position = _hip_view_pose()
	# Width applies to first-person art, fitted hands and their visual cues
	# only. Camera, animated poses, and gameplay rays live outside this node.
	_held_art = Node3D.new()
	_held_art.name = "HeldArtFraming"
	_view.add_child(_held_art)
	var presentation_args := OS.get_cmdline_user_args()
	_held_art_large_sidearm = presentation_args.has(HELD_ART_SIDEARM_ARG)
	_held_art_large_sniper = presentation_args.has(HELD_ART_SNIPER_ARG)
	_barrel_end = Node3D.new()
	_held_art.add_child(_barrel_end)
	_second_barrel_end = Node3D.new()
	_second_barrel_end.name = "SecondaryMuzzle"
	_held_art.add_child(_second_barrel_end)
	_build_viewmodels()
	for visual: VisualInstance3D in _view.find_children("*","VisualInstance3D",true,false):
		# A zero mask suppresses superseded cosmetics kept for pose and state.
		# Do not revive them when routing the held view around Atrium mirrors.
		if visual.layers!=0:
			visual.layers=1<<(ATRIUM_HELD_LAYER-1)
	_build_melee_glove()
	_build_utility_hand()
	_bind_player_skin()
	if not pistol_only:
		_build_arc()
	_build_audio()
	_show_slot()

func set_commander_reward(id: StringName) -> void:
	if pistol_only:
		return
	# The world grants the reward; an empty ID restores the standard kit.
	if id not in [&"", &"minigun", &"rocket"] or id == _commander_reward:
		return
	_commander_reward = id
	_cancel_input()
	if id != &"":
		select_weapon(1 if id == &"minigun" else 0)
		_equip_remaining = maxf(_equip_remaining, 0.13)
	_show_slot()

func _reward_active(id: StringName) -> bool:
	return _commander_reward == id and slot == (1 if id == &"minigun" else 0)

func _reward_form() -> float:
	return 1.0 if _reward_active(&"minigun") or _reward_active(&"rocket") else _super_blend

func sidearm_time_stop_active() -> bool:
	return slot == PISTOL_SLOT and super_remaining > 0.0

func _infinite_auto() -> bool:
	return slot==1 and not _reward_active(&"minigun")

func _coolant_active() -> bool:
	return _infinite_auto() and super_remaining>0.0

func _temporary_mag_active() -> bool:
	return slot==3 and super_remaining>0.0

func get_status() -> Dictionary:
	var spec: Dictionary = WEAPONS[slot]
	var reload_progress: float = 0.0
	if _reload_slot >= 0 and _reload_remaining > 0.0:
		reload_progress = 1.0 - _reload_remaining / _reload_duration
	var reward: Variant = "Warden Minigun" if _reward_active(&"minigun") else ("Siege Rocket" if _reward_active(&"rocket") else null)
	return {"weapon": spec["name"] if reward == null else reward, "reward_weapon": reward, "magazine": _temporary_rifle_mag if _temporary_mag_active() else magazines[slot],
		"capacity": RIFLE_SUPER_CAPACITY if _temporary_mag_active() else spec["capacity"],
		"time_stop": sidearm_time_stop_active(), "temporary_mag": _temporary_mag_active(), "coolant": _coolant_active(),
		"reloading": _reload_remaining > 0.0, "reload_progress": reload_progress,
		"infinite_mag": _infinite_auto(), "heat": _auto_heat if _infinite_auto() else 0.0,
		"overheated": _infinite_auto() and not _coolant_active() and _auto_overheated,
		"super_remaining": super_remaining, "super_duration": SUPER_DURATION, "super_charge": super_charge,
		"grenade_remaining": grenade_remaining, "grenade_aiming": _grenade_aiming,
		"grenade_cooldown": GRENADE_COOLDOWN, "grenade_pending": _grenade_pending > 0.0,
		"melee_remaining": _melee_remaining, "melee_active": is_melee_active(), "hit_flash": hit_flash, "super_name": spec["super"],
		"sprint_fire_blocked": _stance_blocks_fire(), "deadlock_active": not _deadlock_queue.is_empty(),
		"sprint_pistol_spread": slot == PISTOL_SLOT and is_sprinting(),
		"detail": spec["detail"], "empty": _empty_notice > 0.0}

func reset_arsenal() -> void:
	if is_instance_valid(_combat_residue):
		_combat_residue.clear()
	_breach_hand_time = 0.0
	magazines.assign([SHOTGUN_CAPACITY, 40, int(WEAPONS[PISTOL_SLOT]["capacity"]), RIFLE_CAPACITY])
	_temporary_rifle_mag = RIFLE_SUPER_CAPACITY
	_reloading_temporary = false
	_pistol_shot_side = 0
	_next_pistol_side = 0
	_conversion_fire_remaining = 0.0
	for e: Dictionary in _effects:
		if is_instance_valid(e["mesh"]):
			e["mesh"].queue_free()
	for g: Dictionary in _grenades:
		if is_instance_valid(g["mesh"]):
			g["mesh"].queue_free()
	for r: Dictionary in _commander_rockets:
		if is_instance_valid(r["mesh"]):
			r["mesh"].queue_free()
	_effects.clear()
	_clear_surface_marks()
	for case in _sidearm_cases:
		if is_instance_valid(case.node):
			case.node.queue_free()
	_sidearm_cases.clear()
	_shot_visuals.clear()
	_grenades.clear()
	_commander_rockets.clear()
	_auto_pressure.clear()
	_role_clock = 0.0
	_cancel_input()
	_melee_remaining = 0.0
	_finish_melee()
	_aim_blend = 0.0
	_scope_presentation_blend = 0.0
	_sprint_blend = 0.0
	_grenade_stow = 0.0
	_grenade_release_visual = 0.0
	_shield_raise_visual = 0.0
	_last_shield_visual = 0.0
	_super_blend = 0.0
	slot = PISTOL_SLOT if pistol_only else 0
	last_weapon_slot = -1
	super_remaining = 0.0
	super_charge = 0
	_super_passive_elapsed = 0.0
	grenade_remaining = 0.0
	hit_flash = 0.0
	_shot_cooldowns.fill(0.0)
	_auto_heat = 0.0
	_auto_cooling_delay = 0.0
	_auto_overheated = false
	_reload_remaining = 0.0
	_reload_slot = -1
	_equip_remaining = 0.0
	_pending_fire_remaining = 0.0
	_empty_notice = 0.0
	_shot_pose = 0.0
	_hip_animation = 0
	_hip_render_slot = slot
	if _hip_stow_visible and _models.size()>PISTOL_SLOT:
		_models[PISTOL_SLOT].transform = Transform3D.IDENTITY
	_hip_stow_visible = false
	_show_slot()

func swap_last_weapon() -> void:
	if last_weapon_slot>=0:
		select_weapon(last_weapon_slot)

func select_weapon(index: int) -> void:
	if pistol_only or index < 0 or index >= WEAPONS.size() or index == slot or super_remaining > 0.0 or is_melee_active():
		return
	_cancel_inspect()
	last_weapon_slot = slot
	_reloading_temporary = false
	slot = index
	_super_blend = 0.0
	_start_conversion_fire_wait()
	_locks.clear()
	_deadlock_queue.clear()
	_equip_remaining = 0.13
	_reload_remaining = 0.0
	_reload_slot = -1
	_pending_fire_remaining = 0.0
	_shot_pose = 0.0
	_empty_notice = 0.0
	_show_slot()
	if active and not input_suspended and Input.mouse_mode==Input.MOUSE_MODE_CAPTURED:
		_play_sound(&"equip",1.03 if index==PISTOL_SLOT else 0.87,-24.0)

func cycle_weapon(step: int) -> void:
	select_weapon(posmod(slot + step, WEAPONS.size()))

func activate_super() -> bool:
	if pistol_only:
		return false
	if not active or input_suspended or super_remaining > 0.0 or is_melee_active() or super_charge<SUPER_CHARGE_MAX:
		return false
	_cancel_inspect()
	super_charge = 0
	_super_passive_elapsed = 0.0
	super_remaining = SUPER_DURATION
	_temporary_rifle_mag = RIFLE_SUPER_CAPACITY
	_reloading_temporary = false
	_pistol_shot_side = 0
	_next_pistol_side = 0
	_auto_heat = 0.0
	_auto_cooling_delay = 0.0
	_auto_overheated = false
	_reload_remaining = 0.0
	_reload_slot = -1
	_pending_fire_remaining = 0.0
	_start_conversion_fire_wait()
	_empty_notice = 0.0
	_show_slot()
	_play_sound(&"charge", 1.0, -18.0)
	return true

func reload_weapon() -> bool:
	if reload_disabled:
		return false
	_cancel_inspect()
	var spec: Dictionary = WEAPONS[slot]
	var temporary := _temporary_mag_active()
	if not active or input_suspended or _infinite_auto() or (super_remaining > 0.0 and not temporary and not sidearm_time_stop_active()) or _reload_remaining > 0.0 or is_melee_active():
		return false
	if (temporary and _temporary_rifle_mag>=RIFLE_SUPER_CAPACITY) or (not temporary and magazines[slot]>=int(spec["capacity"])):
		return false
	_reloading_temporary = temporary
	_reload_slot = slot
	_reload_shell_count = int(spec["capacity"])-magazines[slot] if slot==0 and not _reward_active(&"rocket") else 0
	_reload_duration = float(spec["reload"])+float(maxi(0,_reload_shell_count-2))*.22
	_reload_remaining = _reload_duration
	_play_sound(&"reload", 1.0, -16.0)
	return true

func tick_passive_super(delta: float, roaming: bool) -> void:
	if super_charge>=SUPER_CHARGE_MAX or super_remaining>0.0:
		_super_passive_elapsed = 0.0
		return
	if not roaming or delta<=0.0 or not is_finite(delta):
		return
	_super_passive_elapsed += delta
	var earned := floori((_super_passive_elapsed+0.000001)/SUPER_PASSIVE_INTERVAL)
	if earned>0:
		_super_passive_elapsed = maxf(0.0,_super_passive_elapsed-earned*SUPER_PASSIVE_INTERVAL)
		super_charge = minf(super_charge+earned,SUPER_CHARGE_MAX)

func tick_timers(delta: float) -> void:
	_breach_hand_time = maxf(0.0,_breach_hand_time-delta)
	var auto_cooling_time := maxf(0.0,delta-_auto_cooling_delay)
	_auto_cooling_delay = maxf(0.0,_auto_cooling_delay-delta)
	_auto_heat = maxf(0.0,_auto_heat-auto_cooling_time*AUTO_COOL_RATE)
	if _auto_heat<=AUTO_RECOVERY_TEMP:
		_auto_overheated = false
	var was_super: bool = super_remaining > 0.0
	super_remaining = maxf(super_remaining - delta, 0.0)
	_conversion_fire_remaining = maxf(0.0,_conversion_fire_remaining-delta)
	if was_super and super_remaining<=0.0:
		if _reloading_temporary:
			_reload_remaining = 0.0
			_reload_slot = -1
			_reloading_temporary = false
		if _is_heavy_conversion():
			_conversion_fire_remaining = maxf(0.0,_super_blend-CONVERSION_REVERT_READY)*SUPER_REVERT_TIME
			_pending_fire_remaining = 0.0
	grenade_remaining = maxf(grenade_remaining - delta, 0.0)
	_tick_grenade_input(delta)
	_melee_remaining = maxf(_melee_remaining - delta, 0.0)
	if _melee_chain_time>0.0:
		_tick_melee_chain(delta)
	elif is_melee_active():
		var previous: float = _melee_elapsed
		_melee_elapsed = minf(_melee_elapsed + delta, MELEE_DURATION)
		_tick_finisher(previous, delta)
		if previous < MELEE_IMPACT and _melee_elapsed >= MELEE_IMPACT:
			_resolve_melee_hit()
		if _melee_elapsed >= MELEE_DURATION:
			var follow := _melee_killed and _melee_chain_queued
			_finish_melee(follow)
			if follow:
				if not _begin_melee_chain():
					_melee_chain_count = 0
	hit_flash = maxf(hit_flash - delta, 0.0)
	for index: int in _shot_cooldowns.size():
		_shot_cooldowns[index] = maxf(_shot_cooldowns[index] - delta, 0.0)
	_equip_remaining = maxf(_equip_remaining - delta, 0.0)
	_empty_notice = maxf(_empty_notice - delta, 0.0)
	_shot_pose = maxf(_shot_pose - delta * float(VIEW_RETURN[slot]), 0.0)
	if _reload_remaining > 0.0:
		var before_reload := _reload_remaining
		_reload_remaining = maxf(_reload_remaining - delta, 0.0)
		if _reload_slot>=0:
			var full := _reload_duration
			var drop := full * (1.0 - SIDEARM_CASE_PHASE)
			if _reload_slot == PISTOL_SLOT and before_reload > drop and _reload_remaining <= drop:
				_drop_sidearm_cases()
			if _reload_shell_count>0 and _reload_slot==0:
				for i in _reload_shell_count:
					var seat := full*(1.0-WeaponHandling.shell_seat_phase(i,_reload_shell_count))
					if before_reload>seat and _reload_remaining<=seat:
						# Each visible insertion commits once. Swapping or firing
						# during the next pickup retains this already seated shell.
						magazines[0] = mini(SHOTGUN_CAPACITY,magazines[0]+1)
						_play_sound(&"shell_seat" if i%2==0 else &"seat",1.06 if i%2==0 else .90,-18.0)
			else:
				var seat := full*float([0.43,0.34,0.335,0.31][_reload_slot])
				if before_reload>seat and _reload_remaining<=seat:
					_play_sound(&"seat",1.20 if _reload_slot==PISTOL_SLOT else 0.90,-16.0)
			var close := full*float([0.05,0.085,0.16,0.062][_reload_slot])
			if before_reload>close and _reload_remaining<=close:
				_play_sound(&"close_action",0.82 if _reload_slot==3 else 1.03,-18.0)
		if _reload_remaining == 0.0 and _reload_slot >= 0:
			if _reloading_temporary:
				_temporary_rifle_mag = RIFLE_SUPER_CAPACITY
				_reloading_temporary = false
			else:
				magazines[_reload_slot] = int(WEAPONS[_reload_slot]["capacity"])
			_reload_slot = -1
			_empty_notice = 0.0
	if was_super != (super_remaining > 0.0):
		_cancel_inspect()
		_locks.clear()
		_deadlock_queue.clear()
		_show_slot()
	if _stance_blocks_fire():
		_pending_fire_remaining = 0.0
	if _pending_fire_remaining > 0.0:
		var remaining: float = _pending_fire_remaining
		_pending_fire_remaining = maxf(remaining - delta, 0.0)
		if active and not input_suspended and delta <= remaining + 0.0001 and _fire_lock_remaining() <= 0.0:
			_pending_fire_remaining = 0.0
			fire_weapon()
	elif not _deadlock_queue.is_empty():
		if not _lock_eligible():
			_deadlock_queue.clear()
		elif _fire_lock_remaining() <= 0.0:
			_fire_next_deadlock_shot()

func is_sprinting() -> bool:
	return is_instance_valid(_actor) and "is_sprinting" in _actor and bool(_actor.get("is_sprinting"))

func _motorcycle_active() -> bool:
	return is_instance_valid(_actor) and "motorcycle_active" in _actor and bool(_actor.get("motorcycle_active"))

func _swim_active() -> bool:
	return is_instance_valid(_actor) and "is_swimming" in _actor and bool(_actor.get("is_swimming"))

func _stance_blocks_fire() -> bool:
	return _motorcycle_active() or _swim_active() or (slot != PISTOL_SLOT and is_sprinting())

## Includes the short double-tap decision window: the grenade is still in hand.
func is_grenade_prepared() -> bool:
	return _grenade_aiming or _grenade_pressed or _grenade_pending > 0.0

func _is_heavy_conversion() -> bool:
	return slot==3 or (slot==0 and not _reward_active(&"rocket"))

func _start_conversion_fire_wait() -> void:
	var ready_fraction := RIFLE_FIRE_READY if slot==3 else SAW_FIRE_READY
	_conversion_fire_remaining = HEAVY_CONVERSION_TIME*ready_fraction if super_remaining>0.0 and _is_heavy_conversion() else 0.0

func _ordinary_fire_lock() -> float:
	return maxf(_breach_hand_time,maxf(_shot_cooldowns[slot], maxf(_equip_remaining,_reload_remaining)))

func _fire_lock_remaining() -> float:
	return maxf(_conversion_fire_remaining,_ordinary_fire_lock())

## Accept a quick trigger press near the end of a weapon lock, but never queue
## a distant shot early in a reload. A false return means nothing fired yet.
func request_fire() -> bool:
	if trigger_locked:
		return false
	_cancel_inspect()
	if not _deadlock_queue.is_empty():
		return false
	if _stance_blocks_fire() or is_grenade_prepared():
		_pending_fire_remaining = 0.0
		return false
	if not active or input_suspended or not is_instance_valid(_camera) or is_melee_active():
		return false
	if slot==0 and _reload_slot==0 and _reload_remaining>0.0 and _reload_shell_count>0 and magazines[0]>0:
		_reload_remaining = 0.0
		_reload_slot = -1
		_reload_shell_count = 0
		# Leave a short return-to-ready beat; preserve the existing rate limit.
		_equip_remaining = maxf(_equip_remaining,.11)
		_pending_fire_remaining = _fire_lock_remaining()+FIRE_BUFFER_WINDOW
		return false
	var lock_time: float = _fire_lock_remaining()
	if lock_time <= 0.0:
		return fire_weapon()
	if _conversion_fire_remaining>0.0 and _ordinary_fire_lock()<=_conversion_fire_remaining+FIRE_BUFFER_WINDOW:
		# Remember one trigger through the brief receiver work. Swap/reload,
		# grenade prep, pause, or loss of the super can still cancel the intent.
		_pending_fire_remaining = lock_time+FIRE_BUFFER_WINDOW
	elif lock_time <= FIRE_BUFFER_WINDOW:
		_pending_fire_remaining = FIRE_BUFFER_WINDOW
	return false

func _physics_process(delta: float) -> void:
	_tick_effects(delta)
	_tick_sidearm_cases(delta)
	if not active:
		return
	_role_clock += delta
	var has_pointer: bool = is_instance_valid(_camera) and (touch_input or Input.mouse_mode == Input.MOUSE_MODE_CAPTURED) and not input_suspended
	if _climb_active() or _motorcycle_active():
		has_pointer = false
	if pistol_only:
		tick_timers(delta)
		if has_pointer:
			if Input.is_action_just_pressed(&"reload"):
				reload_weapon()
			if Input.is_action_just_pressed(&"inspect"):
				inspect_weapon()
			if Input.is_action_just_pressed(&"fire"):
				request_fire()
		return
	if has_pointer:
		# Changing weapons wins over a pending trigger on the outgoing weapon.
		for i: int in range(WEAPON_ACTIONS.size()):
			if Input.is_action_just_pressed(WEAPON_ACTIONS[i]):
				select_weapon(i)
		# A new G press takes priority over a buffered shot maturing this frame.
		# It also claims a second tap before the single-tap timer can expire.
		if Input.is_action_just_pressed(&"grenade"):
			press_grenade()
	else:
		_cancel_input()
	tick_timers(delta)
	if not sidearm_time_stop_active():
		_tick_grenades(delta)
		_tick_commander_rockets(delta)
	if not has_pointer:
		return
	if Input.is_action_just_pressed(&"special"):
		activate_super()
	if Input.is_action_just_pressed(&"reload"):
		reload_weapon()
	_tick_melee_input()
	if InputMap.has_action(&"inspect") and Input.is_action_just_pressed(&"inspect"):
		inspect_weapon()
	if Input.is_action_just_released(&"grenade"):
		release_grenade_input()
	elif _grenade_aiming and Input.is_action_pressed(&"grenade"):
		_draw_grenade_arc()
	refresh_pistol_lock()
	if Input.is_action_just_pressed(&"fire"):
		request_fire()
	elif bool(WEAPONS[slot]["auto"]) and Input.is_action_pressed(&"fire"):
		fire_weapon()

func _cancel_input() -> void:
	_cancel_inspect()
	_pending_fire_remaining = 0.0
	_locks.clear()
	_deadlock_queue.clear()
	_cancel_grenade_input()

func _tick_melee_input() -> void:
	if not Input.is_action_just_pressed(&"melee"):
		return
	_cancel_inspect()
	if is_melee_active():
		queue_melee_followup()
	else:
		melee_attack()

func _process(delta: float) -> void:
	if not is_instance_valid(_view):
		return
	_view.scale = Vector3.ONE
	var climbing := _climb_active() and active and not input_suspended and not is_melee_active() and _breach_hand_time<=0.0
	var ladder := climbing and ("is_ladder_climbing" in _actor) and bool(_actor.get(&"is_ladder_climbing"))
	# An explicit relay summit step-off releases both the weapon and hands together.
	if ladder and _actor.has_method(&"is_relay_ladder_exiting") and bool(_actor.call(&"is_relay_ladder_exiting")):
		climbing = false
	_climb_blend = move_toward(_climb_blend,1.0 if climbing else 0.0,delta*(12.0 if climbing else 9.0))
	var melee_lower := sin(PI*_breach_hand_time/BREACH_PUNCH_DURATION)*0.60
	if is_melee_active():
		melee_lower = smoothstep(0.0, 0.085, _melee_elapsed) * (1.0 - smoothstep(MELEE_RECOVERY_START, MELEE_DURATION, _melee_elapsed))
	_grenade_stow = move_toward(_grenade_stow, 1.0 if is_grenade_prepared() else 0.0, delta * 9.0)
	var sidearm_finish := _melee_elapsed<MELEE_DURATION and _melee_chain_time<=0.0 and FINISHERS.uses_sidearm(_finisher_style)
	_sync_finisher_sidearm(sidearm_finish)
	var draw_slot := PISTOL_SLOT if sidearm_finish else slot
	var stock_sweep := _melee_elapsed<MELEE_DURATION and FINISHERS.uses_weapon(_finisher_style)
	var equip := 1.0-smoothstep(0.0,1.0,1.0-clampf(_equip_remaining/0.13,0.0,1.0))
	var dip: float = (0.0 if stock_sweep else equip*0.24 + melee_lower * 0.52) + smoothstep(0.0, 1.0, _grenade_stow) * 0.26
	var loading: bool = _reload_remaining > 0.0 and _reload_slot == slot
	var reload_fraction: float = 1.0 - _reload_remaining / _reload_duration if loading else 0.0
	var sidearm_closeup := smoothstep(.015,.23,reload_fraction)*(1.0-smoothstep(.84,.995,reload_fraction))
	if is_instance_valid(_actor) and "reload_presentation_zoom" in _actor:
		_actor.reload_presentation_zoom = sidearm_closeup if loading and slot == PISTOL_SLOT and active and not input_suspended and _weapon_visible() else 0.0
	var hands_working := _handling_reload(slot,reload_fraction) if loading and slot != PISTOL_SLOT else Vector3.ZERO
	var target_super: float = 1.0 if super_remaining > 0.0 and slot != PISTOL_SLOT else 0.0
	var deploy_time := HEAVY_CONVERSION_TIME if _is_heavy_conversion() else SUPER_DEPLOY_TIME
	var form_time: float = deploy_time if target_super > 0.0 else SUPER_REVERT_TIME
	_super_blend = move_toward(_super_blend, target_super, delta / form_time)
	var tucking: bool = active and (_melee_chain_time>0.0 or (_stance_blocks_fire() and not is_super_handling()))
	_sprint_blend = move_toward(_sprint_blend, 1.0 if tucking else 0.0, delta * (8.0 if tucking else 10.0))
	var chest: float = smoothstep(0.0, 1.0, _sprint_blend)
	if _viewmodel_rigs.size() > draw_slot:
		var rig: Dictionary = _viewmodel_rigs[draw_slot]
		if rig.has("inspect_restore"):
			WeaponInspect.clear_parts(rig)
		if sidearm_finish:
			# Same in-game prop and fitted hands, but no ammo or slot side effects.
			var pulse := clampf(1.0-(_melee_elapsed-MELEE_IMPACT)/.14,0.0,1.0) \
				if FINISHERS.sidearm_pulse(_finisher_style) and _melee_elapsed>=MELEE_IMPACT else 0.0
			_model_artist.apply_pose(rig,0.0,false,pulse,1.0)
			_model_artist.apply_form(rig,0.0,pulse)
		else:
			rig["temporary_reload"] = _reloading_temporary
			_model_artist.apply_pose(rig,reload_fraction,loading,_shot_pose,1.0-clampf(_equip_remaining/0.13,0.0,1.0),maxi(1,_reload_shell_count))
			_pose_super_form(rig)
			if _reward_active(&"minigun"):
				_rotor_angle = fposmod(_rotor_angle + delta*24.0*_shot_pose,TAU)
			_model_artist.update_reward_shell(rig,_reward_active(&"minigun") or _reward_active(&"rocket"),_rotor_angle)
			if slot==1:
				_model_artist.apply_automatic_heat(rig,_auto_heat if _infinite_auto() else 0.0)
				GridlineFinish.sync_heat(rig)
	var bob_intensity: float = 0.0
	if is_instance_valid(_actor):
		bob_intensity = clampf(Vector2(_actor.velocity.x, _actor.velocity.z).length() * 0.0019, 0.0, 0.020)
	# Distance-driven gear sway uses the feet's cycle. Holding still, pause,
	# and airborne movement do not advance a walking loop.
	if active and not input_suspended and is_instance_valid(_actor) and _actor.is_on_floor():
		var horizontal_speed := Vector2(_actor.velocity.x,_actor.velocity.z).length()
		var stride := 2.30 if is_sprinting() else 1.40
		_gait_clock = fposmod(_gait_clock+delta*TAU*horizontal_speed/stride,TAU)
	var t := _gait_clock
	_aim_blend = lerpf(_aim_blend, 1.0 if aiming and active and not input_suspended and not loading and not is_sprinting() and not is_melee_active() and not is_super_handling() and not is_grenade_prepared() else 0.0, 1.0 - exp(-delta * 24.0))
	# Presentation alone reveals the scope after the held rig starts rising.
	# It does not alter the instantaneous requested aim or camera zoom.
	if slot==3:
		_scope_presentation_blend = move_toward(_scope_presentation_blend,
			1.0 if aiming and active and not input_suspended else 0.0,delta/.14)
	else:
		_scope_presentation_blend = 0.0
	bob_intensity *= lerpf(1.0, 0.32, _aim_blend)
	# Finish inspection before choosing the carry pose so the final
	# inspection frame and the newly visible rest pose agree.
	var inspection := _tick_inspect(delta)
	var hip := _hip_view_pose()
	# Keep the revolver and its hammer visible between shots. This carry
	# pose blends back to the original sight, inspect and reload anchors.
	var carry := 0.
	if pistol_only and not is_inspecting():
		carry = 1.-sidearm_closeup
		var aspect := _camera.get_viewport().get_visible_rect().size.aspect()
		var offset := minf(.224,aspect*.188)
		hip += Vector3(offset,.064,.174)*carry
		carry *= 1.-_aim_blend
	# Pull the Farline prop and its fitted gloves closer to the body on
	# the ordinary carry pose, not the camera, optics, or reload animation.
	var settled_farline_carry := slot==3 and active and not input_suspended \
		and not loading and not is_inspecting() and not is_grenade_prepared() \
		and not is_super_handling() and not is_melee_active()
	if settled_farline_carry:
		hip += Vector3(0.0,-.014,.025)
	var rest: Vector3 = hip.lerp(Vector3(0.042, -0.163, -0.56) if slot != 3 else Vector3(0.042, -0.080, -0.58), _aim_blend)
	rest = rest.lerp(CHEST_POSE, chest)
	var changeover: float = sin(PI * _super_blend)
	var target_pos := rest + Vector3(sin(t)*bob_intensity-hands_working.y*0.065+equip*0.14,(.5-absf(cos(t)))*bob_intensity-dip-changeover*0.047+hands_working.z*0.025,_shot_pose*0.12*float(VIEW_KICK[slot])+changeover*0.035+equip*0.07)
	var stock_pose: Dictionary = FINISHERS.hands(_finisher_style, _melee_elapsed / MELEE_DURATION) if stock_sweep else {}
	var movement := _tick_traversal_motion(delta,loading)
	if stock_sweep:
		target_pos = REST_POSE + (stock_pose.weapon_pos as Vector3)
	else:
		target_pos += (movement.pos as Vector3)+Vector3(.03,-.63,.14)*smoothstep(0.0,1.0,_climb_blend)
	# Smooth the ordinary grip pose independently; don't feed last frame's
	# inspection offset back into movement/draw/cancel recovery.
	_view.position = (_view.position-_inspect_last_offset-_suit_last_offset-_mirror_last_offset-_scenery_last_offset-_hip_draw_last_offset).lerp(target_pos, 1.0 - exp(-delta * (44.0 if stock_sweep else 24.0)))
	var rifle_tuck := Vector3(0.20, 0.91, -0.42) * chest
	_view.rotation = Vector3(_shot_pose * 0.12 * float(VIEW_KICK[slot]) + dip*1.3-hands_working.x*0.15+changeover*0.18, hands_working.y*0.24-equip*0.23, sin(t)*bob_intensity*0.55-hands_working.z*0.33+changeover*0.13-equip*0.25) + rifle_tuck
	if stock_sweep:
		_view.rotation = stock_pose.weapon_rot
	else:
		_view.rotation += (movement.rot as Vector3)+Vector3(HAND_HELD_ROLL[slot])*(1.0-_aim_blend)*(1.0-chest)
	if carry>0.:
		var sway := sin(_role_clock*2.54) if _actor.camera_motion else 0.
		var breath := sin(_role_clock*3.06) if _actor.camera_motion else 0.
		_view.rotation += Vector3(.054+.009*breath+_shot_pose*.19,.113+.017*sway,-.095+.023*breath-.105*_shot_pose)*carry
	if _inspect_hot_auto and is_inspecting() and _viewmodel_rigs.size()>slot:
		_model_artist.apply_automatic_fumble(_viewmodel_rigs[slot],_inspect_elapsed/WeaponInspect.duration(slot,false))
	if is_inspecting() and slot in [PISTOL_SLOT,3] and _viewmodel_rigs.size()>slot:
		var temporary := _temporary_mag_active()
		WeaponInspect.pose_parts(_viewmodel_rigs[slot],slot,_inspect_elapsed,_inspect_enhanced,
			_temporary_rifle_mag if temporary else magazines[slot],
			RIFLE_SUPER_CAPACITY if temporary else int(WEAPONS[slot]["capacity"]))
		var counter := _viewmodel_rigs[slot].get("inspect_readout") as Label3D
		if is_instance_valid(counter):
			counter.layers=1<<(ATRIUM_HELD_LAYER-1)
	_inspect_last_offset = inspection.origin
	_view.position += _inspect_last_offset
	_view.basis = _view.basis*inspection.basis
	_apply_finisher_hands()
	_update_utility_hand(delta)
	_apply_climb_hands(delta,climbing,ladder)
	# The authored relay gesture owns the foreground while it is actually
	# on screen. Do not leave a second camera-mounted hand or suit arm.
	if _relay_action_presentation():
		for overlay: Node3D in [_glove,_grab_glove,_melee_palm,_melee_boot,_utility_hand]:
			overlay.hide()
	_view.visible = _weapon_visible()
	_update_hip_presentation(delta)
	_update_held_art_framing(delta,draw_slot,loading)
	_clear_held_gear_from_suit()
	if _inspect_shell_mark>=0 and is_inspecting() and slot==0 and _viewmodel_rigs.size()>slot:
		_model_artist.apply_shotgun_inspection(_viewmodel_rigs[slot],_inspect_elapsed/WeaponInspect.duration(slot,false),_inspect_shell_mark,_camera.global_position)
	_fit_held_at_mirror()
	_align_reward_muzzle()
	_clear_held_gear_from_scenery()
	# Place the Farline cutaway only after the actual held art reaches its
	# final world transform for this frame.
	if slot==3 and is_inspecting() and _view.visible and _viewmodel_rigs.size()>slot:
		WeaponInspect.fit_farline_window(_viewmodel_rigs[slot],_inspect_enhanced,_camera)
	_flush_shot_visuals()
	_update_suit_links()
	if _gridline_opalite!=null:
		_gridline_opalite.tick(delta,slot==1 and active and not input_suspended and _view.visible and not _reward_active(&"minigun"),
			super_remaining/SUPER_DURATION)
		if slot==1 and _viewmodel_rigs.size()>1:
			Viewmodels.GridlineConcept.update_liquid(_viewmodel_rigs[1],super_remaining/SUPER_DURATION,_gridline_opalite.tilt)

func _update_held_art_framing(delta: float, role: int, loading: bool) -> void:
	_held_art.position = Vector3.ZERO
	# Keep existing staged body-accessory handoffs at their authored size.
	if is_melee_active() or _hip_animation!=0 or _hip_stow_visible:
		_held_art_size = 1.0
		_held_art.scale = Vector3.ONE
		return
	var target := 1.0
	# Preserve the authored sight pose and dual-sidearm silhouette exactly.
	if aiming or _aim_blend>.04 or (role==PISTOL_SLOT and _super_blend>.08):
		_held_art_size = 1.0
		_held_art.scale = Vector3(HELD_ART_WIDTH,1.0,1.0)
		return
	if active and not input_suspended and not loading and not is_inspecting() \
		and not is_grenade_prepared() and not is_super_handling() and _climb_blend<.15:
		if role==PISTOL_SLOT and _held_art_large_sidearm:
			target = 2.0
		elif role==3 and _held_art_large_sniper:
			target = 1.75
	_held_art_size = move_toward(_held_art_size,target,maxf(0.0,delta)*8.0)
	# Magnify along the holder's image-facing axes, not depth. Lengthening
	# toward the eye can push the back of a prop through the near plane.
	_held_art.scale = Vector3(HELD_ART_WIDTH*_held_art_size,_held_art_size,1.0)
	if _held_art_size<=1.001 or role not in [PISTOL_SLOT,3] or _viewmodel_rigs.size()<=role:
		return
	var rig: Dictionary = _viewmodel_rigs[role]
	var chassis: Node3D = rig.chassis
	if not rig.has("large_art_bounds") and target>1.0 and chassis.is_visible_in_tree():
		rig["large_art_bounds"] = HeldArtLayout.mesh_bounds(chassis)
	var bounds: AABB = rig.get("large_art_bounds",AABB())
	var travel := smoothstep(1.0,2.0 if role==PISTOL_SLOT else 1.75,_held_art_size)
	_held_art.position = HeldArtLayout.fit(_camera,_held_art,chassis,bounds,travel)

func _sync_finisher_sidearm(present: bool) -> void:
	if present==_finisher_sidearm_visible or _models.size()<=PISTOL_SLOT:
		return
	_finisher_sidearm_visible = present
	_hip_animation = 0
	_hip_stow_visible = false
	_models[PISTOL_SLOT].transform = Transform3D.IDENTITY
	for i in _models.size():
		_models[i].visible = i==(PISTOL_SLOT if present else slot)
	if not present:
		_show_slot()

func _rendered_slot() -> int:
	return PISTOL_SLOT if _hip_stow_visible or _finisher_sidearm_visible else slot

func _update_hip_presentation(delta: float) -> void:
	_hip_draw_last_offset = Vector3.ZERO
	if not is_instance_valid(_player_skin) or _models.size()<=PISTOL_SLOT:
		return
	var pistol := _models[PISTOL_SLOT]
	if _hip_stow_visible:
		# Return the existing rig to its ordinary local pose before using it again.
		pistol.transform = Transform3D.IDENTITY
		pistol.visible = slot==PISTOL_SLOT
		_models[slot].show()
		_hip_stow_visible = false
	var held_sidearm := _rendered_slot()==PISTOL_SLOT and _view.visible
	var point: Vector3 = _player_skin.hip_draw_reference()
	var allows_animation := active and not input_suspended and _view.visible and point.is_finite() \
		and not aiming and not is_inspecting() and not is_melee_active() \
		and not is_grenade_prepared() and _reload_remaining<=0.0 and _shot_pose<=0.0
	if _hip_render_slot!=slot and not holstered:
		if allows_animation and (slot==PISTOL_SLOT or _hip_render_slot==PISTOL_SLOT):
			_hip_animation = 1 if slot==PISTOL_SLOT else -1
			_hip_elapsed = 0.0
		elif _hip_animation>0:
			_hip_animation = 0
		_hip_render_slot = slot
	if not allows_animation:
		_hip_animation = 0
	if _hip_animation==0:
		_player_skin.update_hip_sidearm(not held_sidearm,1.0)
		if held_sidearm:
			_hip_outgoing_pose = _view.transform
		return
	var duration := HIP_DRAW_SECONDS if _hip_animation>0 else HIP_STOW_SECONDS
	if pistol_only:
		duration = .245
	_hip_elapsed = minf(_hip_elapsed+maxf(0.0,delta),duration)
	var t := _hip_elapsed/duration
	var near_hip := _camera.to_local(point)+Vector3(.04,.08,-.06)
	near_hip.z = minf(near_hip.z,-.26)
	if _hip_animation>0:
		_player_skin.update_hip_sidearm(false,1.0)
		var rise := smoothstep(.05,.96,t)
		var arc := sin(PI*rise)
		_hip_draw_last_offset = ((near_hip-_view.position)*(1.0-rise)
			+Vector3(.085,.035,-.09)*arc).limit_length(.68)
		_view.position += _hip_draw_last_offset
		if pistol_only:
			# Roll the cylinder outward to clear the belt, sweep forward
			# and settle the sights. Shooting cancels the motion immediately.
			_view.rotation += Vector3(-.64*(1.-rise)+.084*arc,.26*arc,-.48*arc)
		else:
			_view.rotation.z -= .21*arc
		_hip_outgoing_pose = _view.transform
	elif t<HIP_STOW_HANDOFF:
		# One rig at a time: the old pistol and its hand go down together.
		# The selected slot and its normal input readiness have already changed.
		_player_skin.update_hip_sidearm(false,1.0)
		var lower := smoothstep(0.0,HIP_STOW_HANDOFF,t)
		var target := Transform3D(Basis.from_euler(Vector3(.19,.26,-.26)),near_hip)
		var outgoing := _hip_outgoing_pose.interpolate_with(target,lower)
		outgoing.origin += Vector3(.12,.02,-.035)*sin(PI*lower)
		pistol.transform = _view.transform.affine_inverse()*outgoing
		_models[slot].hide()
		pistol.show()
		_hip_stow_visible = true
	else:
		# At the handoff, only the Belt accessory handle finishes settling.
		var settle := smoothstep(HIP_STOW_HANDOFF,1.0,t)
		_player_skin.update_hip_sidearm(true,settle)
		_hip_draw_last_offset = Vector3(.035,-.22,.04)*(1.0-settle)
		_view.position += _hip_draw_last_offset
	if t>=1.0:
		_hip_animation = 0

func _fit_held_at_mirror() -> void:
	_mirror_last_offset = Vector3.ZERO
	var draw_slot := _rendered_slot()
	if not is_instance_valid(atrium_held_barrier) or not _view.visible or draw_slot>=_models.size():
		return
	var shrink: float = atrium_held_barrier.held_clearance_scale(_camera.global_position,_models[draw_slot])
	if shrink<1.0:
		_mirror_last_offset = _view.position*(shrink-1.0)
		_view.position += _mirror_last_offset
		_view.scale = Vector3.ONE*shrink

# Keep the prop and both hands together when the real world occludes the
# viewmodel. This adjusts draw transforms only, never the shot/aim origin.
func _clear_held_gear_from_scenery() -> void:
	_scenery_last_offset = Vector3.ZERO
	var rendered_slot := _rendered_slot()
	if not held_scenery_clearance or is_instance_valid(atrium_held_barrier) or not _view.visible \
		or _viewmodel_rigs.size()<=rendered_slot or not is_instance_valid(_barrel_end):
		return
	var space := get_world_3d().direct_space_state
	var eye := _camera.global_position
	var rig: Dictionary = _viewmodel_rigs[rendered_slot]
	_scenery_query.collision_mask = BLAST_COVER_LAYER
	_scenery_query.exclude = _exclusions()
	_scenery_query.hit_from_inside = true
	_scenery_query.from = eye
	var allowed := _held_scenery_room(space,eye,rig)
	if allowed<.17:
		_view.hide()
		return
	# A clear ordinary carry is never changed. For a partly blocked carry,
	# turn the supported prop sideways across the chest before using depth
	# compression. Inspect/reload/transfer still keep their authored poses.
	var can_fold := not _hip_stow_visible and not is_inspecting() and not is_melee_active() \
		and not is_grenade_prepared() and not is_super_handling() and _reload_remaining<=0.0 \
		and _climb_blend<.15 and _hip_animation==0
	if allowed<.94 and can_fold:
		var normal_pose := _view.transform
		var amount := smoothstep(.0,.40,1.0-allowed)
		var sideways := Vector3(.038,-.070,-.012)*amount
		_view.position += sideways
		_view.rotation += Vector3(-.07,1.31,-.14)*amount
		var folded := _held_scenery_room(space,eye,rig)
		if folded>allowed+.025:
			_scenery_last_offset=sideways
			allowed=folded
		else:
			_view.transform=normal_pose
	# Collision is still authoritative in acute corners and during special
	# animations. No preceding frame can distort the clear-space rig.
	if allowed<.999:
		var compression := _view.position*(allowed-1.0)
		_scenery_last_offset += compression
		_view.position += compression
		_view.scale *= allowed

func _held_scenery_room(space:PhysicsDirectSpaceState3D,eye:Vector3,rig:Dictionary) -> float:
	var tip: Vector3 = rig.chassis.to_global(rig.muzzle) if _hip_stow_visible or _finisher_sidearm_visible else _barrel_end.global_position
	var beside := _camera.global_basis.x*.067*_view.scale.x*_held_art.scale.x
	var above := _camera.global_basis.y*.048*_view.scale.y*_held_art.scale.y
	var probes := PackedVector3Array([tip,tip+beside+above,tip-beside])
	# Display-only clearance follows the decorative Longbreath trim too.
	var trim := (rig.chassis as Node3D).get_node_or_null(^"LongbreathDecorativeKeels") as Node3D
	if is_instance_valid(trim) and trim.is_visible_in_tree():
		probes.append(trim.to_global(Vector3(-.044,.006,-1.087)))
		probes.append(trim.to_global(Vector3(.044,.006,-1.087)))

	if rig.get("secondary",null)!=null and rig.secondary.visible and not _hip_stow_visible and not _finisher_sidearm_visible:
		probes.append(_second_barrel_end.global_position)
	for hand: Node3D in [rig.firing,rig.offhand]:
		if hand.visible:
			probes.append(hand.to_global(Vector3(0,-.02,.08)))
	var allowed := 1.0
	for probe in probes:
		var reach := eye.distance_to(probe)
		if reach<=.05:
			continue
		_scenery_query.to = probe
		var contact := space.intersect_ray(_scenery_query)
		if not contact.is_empty():
			allowed=minf(allowed,clampf((eye.distance_to(contact.position)-.028)/reach,0.0,1.0))
	return allowed

func _hip_view_pose() -> Vector3:
	var pose := REST_POSE+Vector3(HAND_HELD_NUDGE[slot])
	pose.x = HIP_VIEW_X[slot]
	if slot==PISTOL_SLOT:
		# Center the complete pair as the offhand pistol unfolds, not its
		# right-hand bore alone. Existing ADS and stock poses are separate.
		pose.x = lerpf(pose.x,HIP_DUAL_X,smoothstep(.10,.61,_super_blend))
	return pose

func _clear_held_gear_from_suit() -> void:
	_suit_last_offset = Vector3.ZERO
	if not is_instance_valid(_player_skin):
		return
	# This separate camera child receives a fresh animated position each frame.
	if _utility_hand.is_visible_in_tree():
		var utility_probes := PackedVector3Array([_utility_hand.to_global(Vector3(0,-.09,.19)),
			_utility_hand.to_global(Vector3(0,-.09,-.08))])
		_utility_hand.global_position += _player_skin.held_gear_clearance(_camera,utility_probes)
	var rendered_slot := _rendered_slot()
	if not _view.visible or _viewmodel_rigs.size()<=rendered_slot:
		return
	var rig: Dictionary = _viewmodel_rigs[rendered_slot]
	var probes := PackedVector3Array([_models[rendered_slot].global_position])
	for hand: Node3D in [rig.firing,rig.offhand]:
		if hand.visible:
			probes.append(hand.to_global(Vector3(0,-.016,.058)))
			probes.append(hand.to_global(Vector3(0,-.016,.170)))
	# Draw the whole grip/weapon assembly clear together; shifting only the
	# wrists would pull the hands off their controls. This is render-only.
	var offset: Vector3 = _player_skin.held_gear_clearance(_camera,probes)
	_suit_last_offset = _view.get_parent().global_basis.inverse()*offset
	_view.position += _suit_last_offset

func _relay_action_presentation() -> bool:
	if not is_instance_valid(_camera):
		return false
	var relay_hand := _camera.get_node_or_null(^"RelayActionHand") as Node3D
	return relay_hand!=null and relay_hand.visible

func scope_overlay_opacity() -> float:
	return smoothstep(.32,.90,_scope_presentation_blend) if slot==3 and aiming and active and not input_suspended and not _relay_action_presentation() else 0.0

func set_holstered(value: bool) -> void:
	holstered = value
	_view.visible = _weapon_visible()
	if value:
		_hip_render_slot = -1 # Start the existing hip draw on the next reveal.

func _weapon_visible() -> bool:
	if holstered:
		return false
	if workshop_observer or observing or hub_polisher_active or _motorcycle_active() or _relay_action_presentation():
		return false
	# Surface swimming owns the stroke rig and blocks fire separately.
	# Shallow wading keeps the normal view and combat controls.
	if _swim_active() or scope_overlay_opacity()>=.98:
		return false
	if is_melee_active():
		return _melee_chain_time<=0.0 and FINISHERS.uses_weapon(_finisher_style)
	return _breach_hand_time<=0.0 and _climb_blend<.92

func _play_traversal_motion(beat: StringName, strength: float, lean: float) -> void:
	if beat==&"dash":
		_cancel_inspect()
	if not active or input_suspended or is_melee_active():
		return
	# A landing or second jump can interrupt a distinct, already bent pose.
	# Start from what was last drawn, not from a fresh resting transform.
	_motion_handoff_position = _motion_visible_position
	_motion_handoff_rotation = _motion_visible_rotation
	_motion_beat = beat
	_motion_time = 0.0
	_motion_force = strength
	_motion_lean = lean

func _clear_traversal_motion() -> Dictionary:
	_motion_beat = &""
	_motion_visible_position = Vector3.ZERO
	_motion_visible_rotation = Vector3.ZERO
	return {"pos":Vector3.ZERO,"rot":Vector3.ZERO}

func _tick_traversal_motion(delta: float, handling: bool) -> Dictionary:
	if not active or input_suspended or TRAVERSAL_VIEW.duration(_motion_beat)<=0.0 or _climb_active() or is_melee_active():
		return _clear_traversal_motion()
	_motion_time += delta
	if _motion_time >= TRAVERSAL_VIEW.duration(_motion_beat):
		return _clear_traversal_motion()
	var emphasis := lerpf(1.0,.22,_aim_blend)*(.47 if handling or is_grenade_prepared() else 1.0)
	var pose := TRAVERSAL_VIEW.response(_motion_beat,_motion_time,_motion_force*emphasis,_motion_lean)
	_motion_visible_position = pose.pos
	_motion_visible_rotation = pose.rot
	if _motion_time<TRAVERSAL_HANDOFF_SECONDS and (_motion_handoff_position.length_squared()>.000025
		or _motion_handoff_rotation.length_squared()>.0001):
		var weight := smoothstep(0.0,TRAVERSAL_HANDOFF_SECONDS,_motion_time)
		_motion_visible_position = _motion_handoff_position.lerp(_motion_visible_position,weight)
		_motion_visible_rotation = _motion_handoff_rotation.lerp(_motion_visible_rotation,weight)
	return {"pos":_motion_visible_position,"rot":_motion_visible_rotation}

func _climb_active() -> bool:
	return is_instance_valid(_actor) and ((("is_wall_climbing" in _actor) and _actor.get(&"is_wall_climbing"))
		or (("is_ladder_climbing" in _actor) and _actor.get(&"is_ladder_climbing"))
		or (("is_mantling" in _actor) and _actor.get(&"is_mantling")))

func _apply_climb_hands(delta: float, climbing: bool, ladder: bool) -> void:
	if not is_instance_valid(_grab_glove) or not is_instance_valid(_melee_palm):
		return
	var relay: Marker3D
	if ladder and _actor.has_method(&"relay_ladder_for_pose"):
		# Missing contact geometry falls back to the ordinary hand cycle.
		relay = _actor.call(&"relay_ladder_for_pose") as Marker3D
	var axis := float(_actor.get(&"ladder_climb_axis")) if ladder and "ladder_climb_axis" in _actor else 1.0
	if _climb_blend<=0.0 or is_melee_active() or _breach_hand_time>0.0:
		_mantle_pose = 0.0
		_ladder_rest_blend = 0.0
		_left_hold_pose.clear()
		_right_hold_pose.clear()
		return
	if climbing:
		_mantle_pose = float(_actor.get(&"mantle_progress")) if "mantle_progress" in _actor and bool(_actor.get(&"is_mantling")) else 0.0
	elif _mantle_pose>0.0:
		# Keep the palms at the end of the push while the weapon draws again.
		_mantle_pose = move_toward(_mantle_pose,1.0,delta*14.0)
	if climbing and _mantle_pose<=0.0 and absf(axis)>.04:
		_climb_phase = fposmod(_climb_phase + delta*(1.68 if ladder else 1.91)*axis,1.0)
	var left := CLIMB_POSE.sample(-1.0,_climb_phase,ladder,false)
	var right := CLIMB_POSE.sample(1.0,_climb_phase,ladder,false)
	if is_instance_valid(relay):
		var resting := absf(axis)<.045
		_ladder_rest_blend = move_toward(_ladder_rest_blend,1.0 if resting else 0.0,delta*8.0)
		var eye := _camera.global_transform
		left = CLIMB_POSE.relay(-1.0,eye,relay,left,_ladder_rest_blend)
		right = CLIMB_POSE.relay(1.0,eye,relay,right,_ladder_rest_blend)
		_left_hold_pose = left
		_right_hold_pose = right
	elif not climbing and not _left_hold_pose.is_empty():
		left = _left_hold_pose
		right = _right_hold_pose
	else:
		_ladder_rest_blend = 0.0
		_left_hold_pose.clear()
		_right_hold_pose.clear()
	if _mantle_pose>0.0:
		left = CLIMB_POSE.pull_up(-1.0,_mantle_pose,left)
		right = CLIMB_POSE.pull_up(1.0,_mantle_pose,right)
	var grip := smoothstep(0.0,1.0,_climb_blend)
	_grab_glove.position = Vector3(-.36,-.82,-.41).lerp(left.at,grip)
	_melee_palm.position = Vector3(.36,-.82,-.41).lerp(right.at,grip)
	_grab_glove.quaternion = Quaternion.IDENTITY.slerp(Quaternion.from_euler(left.rot),grip)
	_melee_palm.quaternion = Quaternion.IDENTITY.slerp(Quaternion.from_euler(right.rot),grip)
	for i in _grab_fingers.size():
		_grab_fingers[i].rotation.x = float(left.curl)*grip*(.85+.05*i)
	for i in _palm_fingers.size():
		_palm_fingers[i].rotation.x = float(right.curl)*grip*(.85+.05*i)
	_grab_glove.visible = bool(left.get("visible",true))
	_melee_palm.visible = bool(right.get("visible",true))
	_glove.hide()
	_utility_hand.hide()

static func _handling_reload(index: int,t: float) -> Vector3:
	var seat := smoothstep(0.05,0.31,t)*(1.0-smoothstep(0.69,1.0,t))
	var cycle := smoothstep(0.66,0.80,t)*(1.0-smoothstep(0.83,1.0,t))
	var snap := smoothstep(0.58,0.65,t)*(1.0-smoothstep(0.66,0.77,t))
	match index:
		0: return Vector3(cycle*1.2,seat*0.35,seat*0.59)
		2: return Vector3(cycle*0.92,seat*0.42,seat*1.24+snap*0.17)
		3: return Vector3(cycle*0.73,seat*0.91+cycle*0.36,seat*0.74)
		_: return Vector3(cycle*0.57,seat*0.73,seat*0.91+snap*0.32)

func is_inspecting() -> bool:
	return _inspect_elapsed>=0.0

func inspect_weapon() -> bool:
	if is_inspecting() or not _inspection_available():
		return false
	_inspect_elapsed = 0.0
	_inspect_enhanced = super_remaining>0.0 and slot != PISTOL_SLOT
	_inspect_hot_auto = _infinite_auto() and not _inspect_enhanced and _auto_heat>=.36
	_inspect_shell_mark = _inspect_rng.randi_range(0,Viewmodels.INSPECT_SHELL_CASES.size()-1) if slot==0 and not _inspect_enhanced and not _reward_active(&"rocket") else -1
	return true

func _inspection_available() -> bool:
	if not active or input_suspended or not is_instance_valid(_view) or aiming or is_melee_active() or is_super_handling():
		return false
	if is_sprinting() or _climb_active() or is_grenade_prepared() or _fire_lock_remaining()>0.0:
		return false
	return not is_instance_valid(_actor) or not ("movement_state" in _actor) or _actor.get(&"movement_state")!="DASH"

func _cancel_inspect() -> void:
	if is_inspecting() and _viewmodel_rigs.size()>slot:
		WeaponInspect.clear_parts(_viewmodel_rigs[slot])
	_inspect_elapsed = -1.0
	_inspect_hot_auto = false
	_inspect_shell_mark = -1

func _tick_inspect(delta: float) -> Transform3D:
	if not is_inspecting():
		return Transform3D.IDENTITY
	if not _inspection_available():
		_cancel_inspect()
		return Transform3D.IDENTITY
	_inspect_elapsed += delta
	if _inspect_elapsed>=WeaponInspect.duration(slot,_inspect_enhanced):
		_cancel_inspect()
		return Transform3D.IDENTITY
	return WeaponInspect.sample(slot,_inspect_elapsed,_inspect_enhanced)

func is_super_handling() -> bool:
	if is_melee_active():
		return false
	var destination := 1.0 if super_remaining > 0.0 and slot != PISTOL_SLOT else 0.0
	return absf(_super_blend - destination) > 0.001

func _apply_finisher_hands() -> void:
	if not is_instance_valid(_glove) or not is_instance_valid(_grab_glove):
		return
	if not is_melee_active() or _melee_chain_time>0.0:
		_glove.visible = _breach_hand_time>0.0
		if _glove.visible:
			var phase := 1.0-_breach_hand_time/BREACH_PUNCH_DURATION
			var thrust := smoothstep(0.0,0.25,phase)*(1.0-smoothstep(0.30,1.0,phase))
			_glove.position = Vector3(0.30,-0.33,-0.39).lerp(Vector3(0.012,-0.15,-0.77),thrust)
			_glove.rotation = Vector3(-0.10+0.26*thrust,0.12,-0.28)
		_grab_glove.hide()
		_melee_boot.hide()
		_melee_palm.hide()
		return
	var pose: Dictionary = FINISHERS.hands(_finisher_style, _melee_elapsed / MELEE_DURATION)
	_glove.visible = pose.right_visible and not pose.right_palm
	_grab_glove.visible = pose.left_visible
	_melee_palm.visible = pose.right_palm
	_melee_boot.visible = _finisher_style==FINISHERS.BOOT
	_grab_glove.position = _frame_finisher_hand(pose.left)
	_grab_glove.rotation = pose.left_rotation
	_glove.position = _frame_finisher_hand(pose.right)
	_glove.rotation = pose.right_rotation
	_melee_palm.position = _glove.position
	_melee_palm.rotation = pose.right_rotation
	_melee_boot.position = pose.boot
	_melee_boot.rotation = pose.boot_rotation
	for finger: Node3D in _grab_fingers:
		finger.rotation.x = pose.finger_angle
	for finger: Node3D in _palm_fingers:
		finger.rotation.x = -.10

# Keep longer authored windups distinct, but do not render a stretched
# overhead elbow across the center of the fight at narrow or wide FOV.
func _frame_finisher_hand(at: Vector3) -> Vector3:
	# Lower very high reaches without shifting ordinary contact off target.
	var high := maxf(0.0,at.y+.02)
	at.y -= high*(1.0-.46/(1.0+high*3.8))
	at.y -= smoothstep(-.44,.03,at.y)*.112
	at.z = lerpf(at.z,-.72,.17)
	at.x = clampf(at.x,-.71,.71)
	return at

func _tick_finisher(previous: float, delta: float) -> void:
	if not is_instance_valid(_actor):
		return
	var t := _melee_elapsed
	if _finisher_style==FINISHERS.EMPTY_SIDEARM and is_instance_valid(_melee_target):
		for phase: float in FINISHERS.EMPTY_CLICK_BEATS:
			var beat := phase*MELEE_DURATION
			if previous<beat and t>=beat:
				_play_sound(&"finisher_click",1.0,-13.0,FINISHERS.empty_click())
	var motion: float = smoothstep(0.0, 0.26, t) - smoothstep(0.0, 0.26, previous)
	var feet_before: Vector3 = _actor.global_position
	if _finisher_approach > 0.0 and motion > 0.0:
		_actor.move_and_collide(_finisher_direction * _finisher_approach * motion)
	if _finisher_approach > 0.0 and _actor.has_method(&"advance_finisher_camera"):
		_actor.call(&"advance_finisher_camera", _actor.global_position - feet_before)
	var brace := smoothstep(0.04, 0.29, t) * (1.0 - smoothstep(0.81, 1.08, t))
	var impact := 0.0
	if t >= MELEE_IMPACT:
		var hit_time: float = t - MELEE_IMPACT
		impact = smoothstep(0.0, 0.035, hit_time) * cos(hit_time * 20.0) * exp(-hit_time * 10.0)
	# A visual feint can move the shell without dealing damage.
	var early_beat := FINISHERS.preview_beat(_finisher_style, t / MELEE_DURATION)
	var lowering := smoothstep(FINISHERS.shutdown_start(_finisher_style), MELEE_DURATION, t)
	if is_instance_valid(_melee_target):
		if _melee_target.has_method(&"pose_finisher"):
			_melee_target.call(&"pose_finisher", brace * FINISHERS.brace_scale(_finisher_style), impact * FINISHERS.impact_scale(_finisher_style) + early_beat * 0.38, lowering, t / MELEE_DURATION)
		if _actor.has_method(&"set_finisher_camera"):
			var aim: Vector3 = _finisher_basis.inverse() * (_aim_point(_melee_target) + Vector3.UP * 0.10 - _camera.global_position)
			var depth: float = maxf(0.15, -aim.z)
			var desired := Vector3(clampf(atan2(aim.y, depth), -0.46, 0.42), clampf(-atan2(aim.x, depth), -0.57, 0.57), 0.0)
			_finisher_focus = _finisher_focus.lerp(desired, 1.0 - exp(-12.0 * delta))
			var focus_weight := smoothstep(0.02, 0.24, t) * (1.0 - lowering)
			var camera_scale := 0.23 if "camera_motion" in _actor and not bool(_actor.get("camera_motion")) else 1.0
			var offset := FINISHERS.camera_offset(_finisher_style, brace, impact) * camera_scale
			var accent := FINISHERS.camera_angle(_finisher_style, brace, impact, early_beat) * camera_scale
			_actor.call(&"set_finisher_camera", offset, _finisher_focus * focus_weight + accent)

func _aim_point(node: Node3D) -> Vector3:
	if node.has_method(&"aim_point"):
		return node.call(&"aim_point")
	return node.global_position + (Vector3.UP * 0.9 if node.is_in_group(&"arena_enemy") else Vector3.ZERO)

func _clear_line(origin: Vector3, point: Vector3, collider: CollisionObject3D) -> bool:
	var test: Dictionary = _ray(origin, point, _exclusions())
	return not test.is_empty() and test.get("collider") == collider

func _lock_eligible() -> bool:
	return false # Time Stop keeps manual aiming; the previous burst is retired.

func _valid_lock(body: CollisionObject3D) -> Dictionary:
	if not is_instance_valid(body) or body.is_queued_for_deletion() or not body.is_visible_in_tree() or not body.has_method(&"take_damage"):
		return {}
	if "health" in body and float(body.get("health")) <= 0.0:
		return {}
	var point: Vector3 = _aim_point(body)
	var offset: Vector3 = point - _camera.global_position
	var distance: float = offset.length()
	if distance < 0.05 or distance > LOCK_RANGE or _camera.is_position_behind(point):
		return {}
	var alignment: float = -_camera.global_basis.z.dot(offset / distance)
	if alignment < LOCK_CONE_COS:
		return {}
	var screen: Rect2 = _camera.get_viewport().get_visible_rect().grow(-10.0)
	if not screen.has_point(_camera.unproject_position(point)) or not _clear_line(_camera.global_position, point, body):
		return {}
	var score: float = alignment - distance * 0.0012
	return {"body": body, "point": point, "score": score}

func refresh_pistol_lock() -> void:
	_locks.clear()
	if not _lock_eligible():
		return
	if not _deadlock_queue.is_empty():
		for target: WeakRef in _deadlock_queue:
			var lock: Dictionary = _valid_lock(target.get_ref() as CollisionObject3D)
			if not lock.is_empty():
				_locks.append(lock)
		return
	# Plates are useful for testing, but do not steal a live encounter's burst.
	for group: StringName in [&"arena_enemy", &"crackshot_target"]:
		for candidate: Node in get_tree().get_nodes_in_group(group):
			var lock: Dictionary = _valid_lock(candidate as CollisionObject3D)
			if not lock.is_empty():
				_locks.append(lock)
		if not _locks.is_empty():
			_locks.sort_custom(func(a: Dictionary, b: Dictionary) -> bool: return a["score"] > b["score"])
			if _locks.size() > DEADLOCK_MAX_TARGETS:
				_locks.resize(DEADLOCK_MAX_TARGETS)
			return

func get_lock_points() -> Array[Vector3]:
	var points: Array[Vector3] = []
	if not _lock_eligible():
		return points
	for lock: Dictionary in _locks:
		var body: Variant = lock["body"]
		if is_instance_valid(body) and not body.is_queued_for_deletion() and body.is_visible_in_tree():
			points.append(lock["point"])
	return points

func _fire_next_deadlock_shot() -> bool:
	if not _lock_eligible():
		_deadlock_queue.clear()
		return false
	while not _deadlock_queue.is_empty():
		var target: WeakRef = _deadlock_queue.front()
		var body := target.get_ref() as CollisionObject3D
		var lock: Dictionary = _valid_lock(body)
		if lock.is_empty():
			_deadlock_queue.pop_front()
			continue
		var fired: bool = _fire_round(lock)
		# Remove a resolved target immediately; never fire a cleanup shot into
		# empty air or keep an old burst alive after all targets have gone.
		if fired and _valid_lock(body).is_empty():
			_deadlock_queue.pop_front()
		return fired
	return false

func is_melee_active() -> bool:
	return _melee_elapsed < MELEE_DURATION or _melee_chain_time>0.0

func queue_melee_followup() -> bool:
	if not active or input_suspended or _melee_elapsed>=MELEE_DURATION or _melee_chain_queued or _melee_chain_count>=MELEE_CHAIN_LIMIT:
		return false
	_melee_chain_queued = true
	return true

func _finish_melee(keep_chain_count: bool=false) -> void:
	_melee_chain_queued = false
	_melee_chain_target = null
	_melee_chain_time = 0.0
	_melee_killed = false
	if not keep_chain_count:
		_melee_chain_count = 0
	_melee_elapsed = MELEE_DURATION
	_sync_finisher_sidearm(false)
	if is_instance_valid(_melee_target) and _melee_target.has_method(&"end_finisher"):
		_melee_target.call(&"end_finisher")
	_melee_target = null
	if is_instance_valid(_actor):
		if _actor.has_method(&"set_melee_invulnerable"):
			_actor.call(&"set_melee_invulnerable", false)
		if _actor.has_method(&"set_finisher_camera"):
			_actor.call(&"set_finisher_camera", Vector3.ZERO, Vector3.ZERO)
		if _actor.has_method(&"set_finisher_locked"):
			_actor.call(&"set_finisher_locked", false)
	if is_instance_valid(_glove):
		_glove.hide()
	if is_instance_valid(_grab_glove):
		_grab_glove.hide()
	if is_instance_valid(_melee_boot):
		_melee_boot.hide()
	if is_instance_valid(_melee_palm):
		_melee_palm.hide()
	if is_instance_valid(_view):
		_view.visible = _weapon_visible()
	if is_instance_valid(_glove):
		_update_suit_links()

func _exit_tree() -> void:
	_finish_melee()

func cancel_finisher() -> void:
	if is_melee_active():
		_finish_melee()
		_melee_remaining = 0.0

func _melee_contact(body: CollisionObject3D, reach: float, require_facing: bool) -> Dictionary:
	if not is_instance_valid(body) or not body.is_visible_in_tree() or not body.has_method(&"take_damage"):
		return {}
	var eyes: Vector3 = _camera.global_position
	var chest: Vector3 = _actor.global_position + Vector3.UP * clampf(eyes.y - _actor.global_position.y - 0.32, 0.64, 1.12)
	var point: Vector3 = _aim_point(body)
	var sight: Vector3 = point - eyes
	if sight.length_squared() < 0.0001 or (require_facing and -_camera.global_basis.z.dot(sight.normalized()) < 0.70):
		return {}
	var direction: Vector3 = point - chest
	direction.y = 0.0
	if direction.length_squared() < 0.0001:
		return {}
	var hit: Dictionary = _ray(chest, chest + direction.normalized() * reach, _exclusions())
	if hit.is_empty() or hit.get("collider") != body or not _clear_line(eyes, point, body):
		return {}
	return hit

# One target, one safe landing tile. A roof, intervening ledge, or occupied
# approach rejects the dive instead of teleporting the player through it.
func melee_attack(quiet: bool=false) -> bool:
	if pistol_only:
		return false
	# Keep older callers harmless: quiet executions are no longer a game action.
	if quiet:
		return false
	_cancel_inspect()
	if not active or input_suspended or not is_instance_valid(_camera) or not is_instance_valid(_actor) or _melee_remaining > 0.0:
		return false
	var nearest: float = INF
	var target: CollisionObject3D
	for candidate: Node in get_tree().get_nodes_in_group(&"arena_enemy"):
		var body := candidate as CollisionObject3D
		if is_instance_valid(body) and body.has_method(&"can_be_finished") and not body.call(&"can_be_finished"):
			continue
		var hit: Dictionary = _melee_contact(body, MELEE_REACH, true)
		if hit.is_empty():
			continue
		var contact: Vector3 = hit["position"]
		var distance: float = _actor.global_position.distance_squared_to(contact)
		if distance < nearest:
			target = body
			nearest = distance
	if not is_instance_valid(target):
		return _try_melee_breach()
	_melee_chain_count = 0
	return _start_melee(target)

func _start_melee(target: CollisionObject3D) -> bool:
	_cancel_input()
	_melee_killed = false
	_melee_chain_queued = false
	_reload_remaining = 0.0
	_reload_slot = -1
	_melee_target = target
	if magazines[PISTOL_SLOT] <= 0:
		_finisher_style = FINISHERS.EMPTY_SIDEARM
	else:
		_finisher_style = int(FINISHERS.SIDEARM_STYLES[_next_finisher % FINISHERS.SIDEARM_STYLES.size()])
		_next_finisher = (_next_finisher + 1) % FINISHERS.SIDEARM_STYLES.size()
	_melee_remaining = MELEE_COOLDOWN
	_melee_elapsed = 0.0
	_finisher_basis = _camera.global_basis
	_finisher_focus = Vector3.ZERO
	_finisher_approach = 0.0
	if target.has_method(&"begin_finisher"):
		target.call(&"begin_finisher",_actor.global_position)
		var flat := target.global_position - _actor.global_position
		flat.y = 0.0
		_finisher_direction = flat.normalized()
		_finisher_approach = clampf(flat.length() - 1.0, 0.0, 1.35)
	if _actor.has_method(&"set_finisher_locked"):
		_actor.call(&"set_finisher_locked", true)
	if _actor.has_method(&"set_melee_invulnerable"):
		_actor.call(&"set_melee_invulnerable", true)
	Awareness.report_finisher(_actor,target,MELEE_DURATION)
	return true

func _begin_melee_chain() -> bool:
	if not active or input_suspended or not is_instance_valid(_actor) or not is_instance_valid(_camera) or _melee_chain_count>=MELEE_CHAIN_LIMIT:
		return false
	var start: Vector3 = _actor.global_position
	var best := MELEE_CHAIN_DISTANCE
	var target: CollisionObject3D
	for candidate in get_tree().get_nodes_in_group(&"arena_enemy"):
		var body := candidate as CollisionObject3D
		if not _chain_target_valid(body):
			continue
		var step: Vector3 = body.global_position-start
		if absf(step.y)>0.58:
			continue
		step.y = 0.0
		var distance := step.length()
		if distance>=best or not _clear_line(_camera.global_position,_aim_point(body),body):
			continue
		var travel := step.normalized()*maxf(0.0,distance-1.1)
		if _actor.test_move(_actor.global_transform,travel):
			continue
		# Reject gaps, high steps and different floor levels along the sprint.
		var safe := true
		for sample in range(1,ceili(travel.length()/0.65)+1):
			var foot := start+travel.normalized()*minf(travel.length(),float(sample)*0.65)
			if not _chain_has_floor(foot):
				safe = false
				break
		if not safe:
			continue
		target = body
		best = distance
	if not is_instance_valid(target):
		return false
	_melee_chain_target = target
	_melee_chain_time = 0.68
	_finisher_basis = _camera.global_basis
	_finisher_focus = Vector3.ZERO
	_melee_chain_count += 1
	_melee_remaining = MELEE_COOLDOWN
	_cancel_input()
	if _actor.has_method(&"set_finisher_locked"):
		_actor.call(&"set_finisher_locked",true)
	if _actor.has_method(&"set_melee_invulnerable"):
		_actor.call(&"set_melee_invulnerable",true)
	return true

func _chain_target_valid(body: CollisionObject3D) -> bool:
	return is_instance_valid(body) and body.is_visible_in_tree() and body.get(&"enabled")!=false and (not body.has_method(&"can_be_finished") or body.call(&"can_be_finished"))

func _chain_has_floor(foot: Vector3) -> bool:
	var floor_query := PhysicsRayQueryParameters3D.create(foot+Vector3.UP*0.30,foot-Vector3.UP*0.50,1,_exclusions())
	var floor_hit := get_world_3d().direct_space_state.intersect_ray(floor_query)
	return not floor_hit.is_empty() and (floor_hit.normal as Vector3).y>0.60

func _tick_melee_chain(delta: float) -> void:
	_melee_chain_time -= delta
	var target := _melee_chain_target
	if _melee_chain_time<=0.0 or not _chain_target_valid(target) or not is_instance_valid(_actor) or not _clear_line(_camera.global_position,_aim_point(target),target):
		_finish_melee()
		return
	var start: Vector3 = _actor.global_position
	var direction: Vector3 = target.global_position-start
	if absf(direction.y)>0.58:
		_finish_melee()
		return
	direction.y = 0.0
	var distance := direction.length()
	if distance<=1.35 and not _melee_contact(target,MELEE_REACH,false).is_empty():
		_melee_chain_time = 0.0
		_melee_chain_target = null
		_start_melee(target)
		return
	var step := direction.normalized()*minf(MELEE_CHAIN_SPEED*delta,maxf(0.0,distance-1.13))
	if step.is_zero_approx() or not _chain_has_floor(start+step) or _actor.move_and_collide(step)!=null:
		_finish_melee()
		return
	if _actor.has_method(&"advance_finisher_camera"):
		_actor.call(&"advance_finisher_camera",_actor.global_position-start)
	if _actor.has_method(&"set_finisher_camera"):
		var local_dir := _finisher_basis.inverse()*direction.normalized()
		var direction_yaw := clampf(-atan2(local_dir.x,-local_dir.z),-1.32,1.32)
		_finisher_focus.y = lerpf(_finisher_focus.y,direction_yaw,1.0-exp(-12.0*delta))
		var bob := sin((0.68-_melee_chain_time)*38.0)*0.037
		if "camera_motion" in _actor and not bool(_actor.get("camera_motion")):
			bob *= 0.23
		_actor.call(&"set_finisher_camera",Vector3(0,bob,0),_finisher_focus)

func _award_super_for_damage(target: Node,before_health: float) -> void:
	if (super_remaining>0.0 or before_health<=0.0 or not is_finite(before_health) or not is_instance_valid(target)
			or not target.has_meta(&"super_combat_credit") or not ("health" in target)):
		return
	var after_health := float(target.get(&"health"))
	if not is_finite(after_health):
		return
	# Credit health actually lost, not the requested damage or an
	# overkill amount. Protected targets and repeated zero-HP hits give none.
	var applied := before_health-clampf(after_health,0.0,before_health)
	var rate := SUPER_BOSS_DAMAGE_RATE if target.has_method(&"commander_engaged") else SUPER_ENEMY_DAMAGE_RATE
	super_charge = minf(SUPER_CHARGE_MAX,super_charge+applied*rate)

func _damage_player_target(target: Node,amount: float,at := Vector3.INF,visual_direction := Vector3.ZERO) -> void:
	var before := float(target.get(&"health")) if "health" in target else 0.0
	target.call(&"take_damage",amount)
	_award_super_for_damage(target,before)
	if before<=0.0 or not is_instance_valid(target) or not is_instance_valid(_combat_residue) or not at.is_finite() or not target is Node3D:
		return
	var after := float(target.get(&"health"))
	if after<before:
		_combat_residue.add_impact(target,at,visual_direction,after<=0.0)

func _resolve_melee_hit() -> void:
	if not is_instance_valid(_camera) or not is_instance_valid(_actor):
		return
	var hit: Dictionary = _melee_contact(_melee_target, MELEE_REACH + 0.30, false)
	if hit.is_empty():
		return
	var contact: Vector3 = hit["position"]
	var health_before := float(_melee_target.get("health")) if "health" in _melee_target else 0.0
	_melee_target.call(&"take_damage", 1000000.0)
	Awareness.report_injury(_melee_target,contact)
	_award_super_for_damage(_melee_target,health_before)
	_melee_killed = health_before>0.0 and float(_melee_target.get("health")) <= 0.0
	if _melee_killed and _actor.has_method(&"add_melee_kill"):
		_actor.call(&"add_melee_kill")
	var weight := FINISHERS.impact_pitch(_finisher_style)
	var tint := FINISHERS.impact_tint(_finisher_style)
	if FINISHERS.uses_sidearm(_finisher_style):
		var pulse := FINISHERS.sidearm_pulse(_finisher_style)
		_play_sound(&"pistol" if pulse else &"close_impact",weight,-10.0)
		if pulse and _view.visible and _viewmodel_rigs.size()>PISTOL_SLOT:
			var sidearm: Dictionary = _viewmodel_rigs[PISTOL_SLOT]
			_puff(sidearm.chassis.to_global(sidearm.muzzle),tint,.044,.062,.22,null,.37)
	else:
		_play_sound(&"blade",weight,-8.0)
	hit_flash = 0.28
	# A soft contact flash plus short flecks exposes the target instead of
	# covering it with two giant opaque polygons at punching distance.
	_puff(contact,tint,.061,.09,.39,null,.28)
	var basis := _camera.global_basis
	for index in 5:
		var azimuth := TAU*float(index)/5.0+.13
		var along := (basis.x*cos(azimuth)+basis.y*sin(azimuth))
		var distance := .048+float(index%3)*.016
		_puff(contact+along*distance,Color("#ebbf91"),.009+float(index%2)*.003,.10+.01*index,.22,null,.61)


func fire_weapon() -> bool:
	if trigger_locked:
		return false
	_cancel_inspect()
	if _climb_active():
		return false
	if _stance_blocks_fire() or is_grenade_prepared():
		_pending_fire_remaining = 0.0
		return false
	if not active or input_suspended or not is_instance_valid(_camera) or _fire_lock_remaining() > 0.0 or is_melee_active():
		return false
	if not _deadlock_queue.is_empty():
		return false
	if _lock_eligible():
		refresh_pistol_lock()
		for lock: Dictionary in _locks:
			_deadlock_queue.append(weakref(lock["body"]))
		if not _deadlock_queue.is_empty():
			return _fire_next_deadlock_shot()
	return _fire_round({})

func _fire_round(locked: Dictionary) -> bool:
	_pending_fire_remaining = 0.0
	if _motorcycle_active() or is_grenade_prepared():
		return false
	var spec: Dictionary = WEAPONS[slot]
	var is_super: bool = super_remaining > 0.0
	var thermal := _infinite_auto()
	var coolant := _coolant_active()
	var temporary := _temporary_mag_active()
	if thermal and not coolant and _auto_overheated:
		return false
	if (temporary and _temporary_rifle_mag<=0) or (not thermal and (not is_super or sidearm_time_stop_active()) and magazines[slot]<=0):
		_empty_notice = 0.55
		reload_weapon()
		return false
	if temporary:
		_temporary_rifle_mag -= 1
	elif not thermal and (not is_super or sidearm_time_stop_active()):
		magazines[slot] -= 1
	if thermal and not coolant:
		_auto_heat = minf(1.0,_auto_heat+AUTO_HEAT_PER_SHOT)
		_auto_cooling_delay = AUTO_COOL_DELAY
		if _auto_heat>=1.0:
			_auto_overheated = true
			_play_sound(&"overheat",1.0,-12.0)
	if _reward_active(&"rocket"):
		return _fire_commander_rocket(is_super)
	if slot==PISTOL_SLOT:
		pistol_fired.emit()
	var interval: float = float(spec["interval"])
	var damage: float = float(spec["damage"])
	var shot_range: float = float(spec["range"])
	var spread: float = float(spec["spread"])
	var pellets: int = int(spec["pellets"])
	var pierce: int = 2 if slot == 3 else 1
	if is_super:
		match slot:
			0:
				damage *= SHOTGUN_SUPER_DAMAGE_SCALE
				spread *= SHOTGUN_SUPER_SPREAD_SCALE
			3:
				damage *= 1.5
				interval *= 0.5
	if _reward_active(&"minigun"):
		interval = 0.033 if is_super else 0.045
		damage = 20.0
		spread = 0.012
	if slot == PISTOL_SLOT and is_sprinting():
		spread = SPRINT_PISTOL_SPREAD
	elif aiming:
		spread *= 0.72
	_shot_cooldowns[slot] = interval
	_shot_pose = 1.0
	_pistol_shot_side = 0
	_i += 1
	var report: StringName = [&"scatter", &"automatic", &"pistol", &"long"][slot]
	var report_gain := float(REPORT_VOLUME[slot])+(2.0 if is_super else 0.0)
	if _reward_active(&"minigun"):
		report = &"minigun"
		report_gain -= 1.5
	_play_sound(report, 0.80 if is_super else 1.0, report_gain)
	var gun_color: Color = spec["accent"]
	if is_super:
		gun_color = gun_color.lerp(Color.WHITE, 0.32)
	var origin: Vector3 = _camera.global_position
	var visuals: Array[Dictionary] = []
	var trail_tip := Vector3.INF
	var nearby_path_tip := Vector3.INF
	var basis: Basis = _camera.global_basis
	var forward: Vector3 = -basis.z
	if not locked.is_empty():
		forward = (Vector3(locked["point"]) - origin).normalized()
	var breached_this_shot: Dictionary = {}
	var pressure_this_shot: Dictionary = {}
	var cues: Dictionary = {}
	var falloff_start := float(FALL_OFF_START[slot]) * shot_range / float(spec["range"])
	var falloff_floor := 0.80 if not locked.is_empty() else float(FALL_OFF_FLOOR[slot])
	for i: int in range(pellets):
		var offset := Vector2.ZERO
		if pellets > 1 and i > 0:
			var angle: float = float(i - 1) * 2.39996323 + float(_i % 3) * 0.2
			var radius: float = sqrt(float(i) / float(pellets - 1)) * spread
			offset = Vector2(cos(angle), sin(angle)) * radius
		elif pellets == 1 and spread > 0.0:
			offset = Vector2(_rng.randf_range(-spread, spread), _rng.randf_range(-spread, spread))
		var direction: Vector3 = (forward + basis.x * offset.x + basis.y * offset.y).normalized()
		var end: Vector3 = _damage_ray(origin, direction, shot_range, damage, pierce, gun_color,
			falloff_start, falloff_floor, int(DESTRUCTION_TIERS[slot]), breached_this_shot, slot, is_super, pressure_this_shot, cues)
		if i==0:
			nearby_path_tip = end
			if wildlife_projectile_listener.is_valid():
				wildlife_projectile_listener.call(origin,end)
			if foliage_visual_listener.is_valid():
				foliage_visual_listener.call(origin,end)
			if slot in [0,PISTOL_SLOT,3]:
				trail_tip = end
		# Full-length energy art belongs only to Gridline. Kinetic
		# Supers and the earned minigun retain local muzzle/impact cues.
		if _uses_gridline_beam() and i==0:
			visuals.append({"end":end,"life":.044 if is_super else .030,"radius":.018 if is_super else .009})
	_flush_combat_cues(cues,origin)
	_report_fire(origin,float([70.0,59.0,39.0,105.0][slot]))
	Awareness.report_nearby_pass(_actor,origin,nearby_path_tip,cues)
	var flare := float([0.19,0.071,0.026,0.17][slot])
	_queue_shot_visual(origin,forward,gun_color,flare+(0.07 if is_super and slot!=PISTOL_SLOT else 0.0),visuals,
		0.0 if _uses_gridline_beam() else float([.10,.071,.067,.085][slot]),{},_pistol_shot_side,trail_tip)
	if is_instance_valid(_actor) and _actor.has_method(&"apply_weapon_recoil"):
		var yaw_sign: float = -1.0 if _i % 2 == 0 else 1.0
		_actor.call(&"apply_weapon_recoil", float(RECOIL_PITCH[slot]), yaw_sign * float(RECOIL_YAW[slot]))
	return true

func _report_fire(origin: Vector3,reach: float) -> void:
	var squad := _current_awareness_squad()
	if squad == &"" and reach > 0.0 and neighboring_fire_listener.is_valid():
		neighboring_fire_listener.call(origin,reach)
	else:
		Awareness.report_gunshot(_actor,origin,reach,squad,true)

func _current_awareness_squad() -> StringName:
	return awareness_squad.call() if awareness_squad.is_valid() else &"training"

func _fire_commander_rocket(enhanced: bool) -> bool:
	var origin := _camera.global_position
	var direction := -_camera.global_basis.z
	var projectile := Node3D.new()
	projectile.name = "SiegePulse"
	add_child(projectile)
	projectile.global_position = origin
	projectile.look_at(origin+direction)
	var core := _mat(Color("#ffc882"),0.36,0.46,2.1)
	var casing := _mat(Color("#714b3c"),0.72,0.30)
	_cylinder(projectile,Vector3.ZERO,0.092,0.092,0.50,casing,Vector3(PI*0.5,0,0),8)
	_cylinder(projectile,Vector3(0,0,-0.245),0.001,0.089,0.19,core,Vector3(PI*0.5,0,0),8)
	_cylinder(projectile,Vector3(0,0,0.26),0.10,0.10,0.065,core,Vector3(PI*0.5,0,0),8)
	# Its position is simulated on the original eye-relative aim ray. Only
	# the visual follows the barrel on the first few metres of the launch.
	projectile.hide()
	var flight := {"mesh":projectile,"dir":direction,"remaining":1.95,"enhanced":enhanced,
		"origin":origin,"position":origin,"visual_offset":Vector3.ZERO}
	_commander_rockets.append(flight)
	_queue_shot_visual(origin,direction,Color("#ffc882"),.19,[],0.0,flight)
	_shot_cooldowns[slot] = 0.84 if enhanced else 1.02
	_shot_pose = 1.0
	_play_sound(&"rocket",0.91,-9.0)
	_report_fire(origin,88.0)
	if _actor.has_method(&"apply_weapon_recoil"):
		_actor.call(&"apply_weapon_recoil",0.074,0.0)
	return true

func _tick_commander_rockets(delta: float) -> void:
	for i in range(_commander_rockets.size()-1,-1,-1):
		var r: Dictionary = _commander_rockets[i]
		var projectile: Node3D = r["mesh"]
		if not is_instance_valid(projectile):
			_commander_rockets.remove_at(i)
			continue
		var start: Vector3 = r["position"]
		var finish := start + Vector3(r["dir"])*delta*75.0
		var hit := _ray(start,finish,_exclusions(),true)
		r["remaining"] = float(r["remaining"])-delta
		if not hit.is_empty():
			var collider := hit["collider"] as Node
			var cues: Dictionary = {}
			if is_instance_valid(collider) and collider.has_method(&"take_damage"):
				_record_combat_cue(collider,hit["position"],cues)
				var direct_head := _is_enemy_head(collider,int(hit.get("shape",-1)))
				var direct_damage := (254.0 if bool(r["enhanced"]) else 220.0)
				if collider.has_method(&"scale_projectile_hit"):
					direct_damage = float(collider.call(&"scale_projectile_hit",direct_damage,4,direct_head))
				elif direct_head:
					direct_damage = LETHAL_HEAD_DAMAGE
				_damage_player_target(collider,direct_damage,hit.position,r.dir)
			_explode(Vector3(hit["position"])+Vector3(hit["normal"])*0.055,cues,r.origin)
		elif float(r["remaining"])>0.0:
			r["position"] = finish
			_update_rocket_draw(r)
			continue
		projectile.queue_free()
		_commander_rockets.remove_at(i)

func _update_rocket_draw(flight: Dictionary) -> void:
	var projectile := flight.get("mesh") as Node3D
	if not is_instance_valid(projectile) or projectile.is_queued_for_deletion():
		return
	var advanced := Vector3(flight["origin"]).distance_to(Vector3(flight["position"]))
	projectile.global_position = Vector3(flight["position"])+Vector3(flight["visual_offset"])*(1.0-smoothstep(0.0,6.0,advanced))

func _try_melee_breach() -> bool:
	if not active or input_suspended or not is_instance_valid(_camera) or not is_instance_valid(_actor) or _breach_hand_time>0.0 or is_grenade_prepared():
		return false
	var eyes := _camera.global_position
	var line := -_camera.global_basis.z
	var contact := _ray(eyes,eyes+line*1.95,_exclusions(),true)
	if contact.is_empty():
		return false
	var wall := contact.get("collider") as Node3D
	if not is_instance_valid(wall) or not wall.is_in_group(&"arena_breach") or not wall.has_method(&"damage_at"):
		return false
	# The hand and the camera must have a clear path to the same breach.
	var shoulder: Vector3 = _actor.global_position+Vector3.UP*clampf(eyes.y-_actor.global_position.y-0.30,0.53,1.23)
	var point: Vector3 = contact["position"]
	var hand_hit := _ray(shoulder,point+line*0.06,_exclusions(),true)
	if hand_hit.is_empty() or hand_hit.get("collider")!=wall:
		return false
	_breach_hand_time = BREACH_PUNCH_DURATION
	if bool(wall.call(&"damage_at",80.0,point,0.40,1)):
		hit_flash = maxf(hit_flash,0.14)
	_play_sound(&"close_impact",0.88,-13.0)
	_puff(point,Color("#d9be9a"),0.17,0.20)
	return true

func _is_enemy_head(collider: Node,shape_index: int) -> bool:
	return collider.is_in_group(&"arena_enemy") and collider.has_method(&"is_head_hit") and bool(collider.call(&"is_head_hit",shape_index))

func _damage_ray(origin: Vector3, direction: Vector3, shot_range: float, damage: float, pierce: int, tint: Color,
		falloff_start: float = -1.0, falloff_floor: float = 1.0, destruction_tier: int = -1, breached_this_shot: Dictionary = {},
		role: int = -1, role_super: bool = false, pressure_this_shot: Dictionary = {}, cues: Variant = null) -> Vector3:
	var end: Vector3 = origin + direction * shot_range
	if role>=0 and long_range_obstruction.is_valid():
		end = long_range_obstruction.call(origin,end)
	var from: Vector3 = origin
	var excluded: Array[RID] = _exclusions()
	var cover_crossed := false
	var penetration_scale := 1.0
	var n := 0
	while n<pierce:
		var found: Dictionary = _ray(from, end, excluded, role == 0)
		if found.is_empty():
			return end
		var collider: Node = found["collider"] as Node
		var point: Vector3 = found["position"]
		var surface_normal: Vector3 = found.get("normal",-direction)
		if not is_instance_valid(collider):
			return point
		var effective_damage := damage*penetration_scale
		if falloff_start >= 0.0:
			var fraction: float = clampf(inverse_lerp(falloff_start, shot_range, origin.distance_to(point)), 0.0, 1.0)
			effective_damage *= lerpf(1.0, falloff_floor, fraction)
		if collider.is_in_group(&"arena_breach") and collider.has_method(&"damage_at"):
			var exit := Vector3.INF
			if not cover_crossed and role>=0 and role<SOFT_COVER_DEPTH.size() and collider.has_method(&"ballistic_exit"):
				exit = collider.call(&"ballistic_exit",point,direction,float(SOFT_COVER_DEPTH[role]))
			var tier: int = destruction_tier
			var key: int = collider.get_instance_id()
			# A shotgun's first pellet on this panel creates the full-tier
			# opening. Additional pellets stay local rather than overlapping big holes.
			if tier == 3:
				if breached_this_shot.has(key):
					tier = 0
				else:
					breached_this_shot[key] = true
			var radius: float = clampf(0.06 + (effective_damage - 10.0) * 0.0011, 0.06, 0.18)
			if tier >= 0:
				radius = float([0.055, 0.40, 0.70, 1.30][tier])
			if bool(collider.call(&"damage_at", effective_damage, point, radius, tier)):
				hit_flash = 0.13
			_surface_report(breached_this_shot, collider, point, true)
			_projectile_contact(point,surface_normal,Color("#e6bd90"),.060,.15)
			if exit.is_finite() and origin.distance_squared_to(exit)<origin.distance_squared_to(end):
				var check := excluded.duplicate()
				check.append(found["rid"])
				# A second collider in the slab cannot be skipped even if
				# it overlaps the back of the authored soft panel.
				if _ray(point+direction*0.002,exit,check,true).is_empty():
					excluded = check
					cover_crossed = true
					penetration_scale = float(SOFT_COVER_DAMAGE[role])
					_projectile_contact(exit,direction,Color("#e6bd90"),.050,.13)
					from = exit
					continue
			return point
		if collider.has_method(&"take_damage"):
			var distance := origin.distance_to(point)
			var critical := not cover_crossed and role in [0,1,2,3] and (role!=0 or distance<=SHOTGUN_CONTACT_LIM) and _is_enemy_head(collider,int(found.get("shape",-1)))
			var resolved_shape := int(found.get("shape",-1))
			var sentry_head := role==PISTOL_SLOT and not cover_crossed and collider.has_method(&"is_sidearm_head_hit") \
				and bool(collider.call(&"is_sidearm_head_hit",resolved_shape))
			critical = critical or sentry_head
			if role == 3:
				effective_damage *= pow(0.72, n)
				if critical:
					if _temporary_mag_active():
						_temporary_rifle_mag = RIFLE_SUPER_CAPACITY
					else:
						magazines[3] = int(WEAPONS[3]["capacity"])
					_empty_notice = 0.0
			if collider.has_method(&"scale_projectile_hit"):
				effective_damage = float(collider.call(&"scale_projectile_hit",effective_damage,role,critical))
			elif critical:
				effective_damage = maxf(effective_damage,LETHAL_HEAD_DAMAGE)
			# Contact requires a real unobstructed pellet/body intersection,
			# including an arm or head, never a radius kill or a proximity sweep.
			# Any such pellet carries the whole contact impact so spread, pose
			# and the narrow fitted hitboxes cannot turn a hit into a chip.
			var contact := not cover_crossed and role==0 and distance <= SHOTGUN_CONTACT_LIM and _is_regular_enemy(collider)
			if contact or (role==PISTOL_SLOT and not cover_crossed and _allows_sidearm_finish(collider,critical,sentry_head)):
				effective_damage = maxf(effective_damage,float(collider.get("health"))+1.0)
			var heavy_impact := role==0 and distance<=SHOTGUN_PRESSURE_RANGE and not pressure_this_shot.has(collider.get_instance_id())
			var was_alive := collider.is_in_group(&"arena_enemy") and "health" in collider and float(collider.get("health"))>0.0
			_damage_player_target(collider,effective_damage,point,-direction)
			if was_alive:
				if cues is Dictionary:
					cues[collider.get_instance_id()] = [collider,point]
				else:
					Awareness.report_injury(collider as Node3D,point,origin)
			if critical or heavy_impact:
				var impact_tint := Color("#ffe39b") if critical or contact else tint.lightened(0.38)
				_projectile_contact(point,surface_normal,impact_tint,.105 if contact else .075,.15)
				if not breached_this_shot.has(&"body_audio"):
					breached_this_shot[&"body_audio"] = true
					_play_sound(&"critical" if critical else &"close_impact", 1.0, -16.0)
			elif not breached_this_shot.has(&"body_audio") and is_instance_valid(_camera) and _camera.global_position.distance_squared_to(point)<38.0*38.0:
				breached_this_shot[&"body_audio"] = true
				FIELD_AUDIO.spatial(self,&"hit_body",point,-15.5,38.0)
			if role in [0,1] and not collider.is_in_group(&"arena_enemy"):
				pressure_this_shot[collider.get_instance_id()] = true
			if role == 0 or role == 1:
				_apply_weapon_pressure(collider, direction, origin.distance_to(point), role, role_super, pressure_this_shot)
			hit_flash = 0.24 if critical or contact else maxf(hit_flash, 0.13)
			_projectile_contact(point,surface_normal,tint,.055,.115)
			if n + 1 < pierce and (role != 3 or collider.is_in_group(&"arena_enemy")):
				excluded.append(found["rid"])
				from = point + direction * 0.018
				n += 1
				continue
		else:
			_surface_report(breached_this_shot, collider, point)
			_projectile_contact(point,surface_normal,Color("#e6bd90"),.044,.10)
			if _marks_kinetic_scenery(role) and collider is StaticBody3D and not collider.is_in_group(&"arena_enemy"):
				_mark_static_hit(collider,point,surface_normal)
		return point
	return end

# Directional visual feedback on the existing resolved hit; it has no
# collision and never affects damage, penetration, spread, or ammo.
func _projectile_contact(at: Vector3, normal: Vector3, tint: Color, size: float, life: float) -> void:
	var fx := _impact_feedback.chips(tint)
	add_child(fx)
	fx.global_transform = ProjectileFeedback.pose(at,normal,size)
	_effects.append({"mesh":fx,"life":life,"total":life,"grow":0.0,"opacity":.68})

# Reward minigun uses Gridline's slot but fires kinetic rounds. Actual
# Gridline energy, explosive rockets and character hitboxes remain excluded.
func _marks_kinetic_scenery(role:int) -> bool:
	return role in [0,PISTOL_SLOT,3] or (role==1 and _reward_active(&"minigun"))

func _mark_static_hit(surface: StaticBody3D, at: Vector3, normal: Vector3) -> void:
	if not normal.is_finite() or normal.length_squared()<.5:
		return
	while not _surface_marks.is_empty() and (not is_instance_valid(_surface_marks.front()) or _surface_marks.size()>=ProjectileFeedback.MARK_CAP):
		# A freed parent can leave an invalid reference in the cosmetic cache.
		# Check the reference before assigning it to a typed object variable.
		if is_instance_valid(_surface_marks.front()):
			_surface_marks.front().queue_free()
		_surface_marks.remove_at(0)
	var mark := _impact_feedback.mark()
	surface.add_child(mark)
	mark.global_transform = ProjectileFeedback.pose(at,normal,.024)
	_surface_marks.append(mark)

func _clear_surface_marks() -> void:
	for i in _surface_marks.size():
		if is_instance_valid(_surface_marks[i]):
			_surface_marks[i].queue_free()
	_surface_marks.clear()

func _is_regular_enemy(collider: Node) -> bool:
	return collider is CharacterBody3D and collider.is_in_group(&"arena_enemy") and "health" in collider \
		and float(collider.get("health"))>0.0 and not ("is_commander" in collider and bool(collider.get(&"is_commander")))

func _allows_sidearm_finish(collider: Node, critical: bool, sentry_head: bool) -> bool:
	if not ("health" in collider) or float(collider.get(&"health"))<=0.0 \
		or ("is_commander" in collider and bool(collider.get(&"is_commander"))):
		return false
	if _is_regular_enemy(collider):
		return not ("sidearm_headshot_only" in collider and bool(collider.get(&"sidearm_headshot_only"))) or critical
	if sentry_head:
		return true
	return collider is CharacterBody3D and collider.has_method(&"is_active_hostile") \
		and bool(collider.call(&"is_active_hostile"))

func _surface_report(shot: Dictionary, collider: Node, point: Vector3, breach: bool = false) -> void:
	if not is_instance_valid(_camera) or _camera.global_position.distance_squared_to(point)>58.0*58.0:
		return
	var cue := FIELD_AUDIO.impact(collider,breach)
	var bank: Dictionary = shot.get(&"surface_audio",{})
	# Suppress rapid overlapping pellets on the same material and bound mixed surfaces.
	if bank.size()>=2 or bank.has(cue):
		return
	bank[cue] = true
	shot[&"surface_audio"] = bank
	FIELD_AUDIO.spatial(self,cue,point,-14.0 if breach else -17.5,58.0)

func _record_combat_cue(node: Node, point: Vector3, cues: Dictionary) -> void:
	if node.is_in_group(&"arena_enemy") and "health" in node and float(node.get("health"))>0.0:
		cues[node.get_instance_id()] = [node,point]

func _flush_combat_cues(cues: Dictionary, shooter: Vector3) -> void:
	# Resolve the wounded survivors first, so another pellet's explosion or
	# injury doesn't scatter a guard who was hit by this very same shot.
	if shooter.is_finite():
		for cue: Array in cues.values():
			var body: Node = cue[0]
			if is_instance_valid(body) and body.has_method(&"register_projectile_hit"):
				body.call(&"register_projectile_hit",shooter)
	for cue: Array in cues.values():
		Awareness.report_injury(cue[0] as Node3D,cue[1])

func _apply_weapon_pressure(body: Node, direction: Vector3, distance: float, role: int, enhanced: bool, hit_this_round: Dictionary) -> void:
	if not body.is_in_group(&"arena_enemy") or not body.has_method(&"apply_shot_pressure"):
		return
	var key := body.get_instance_id()
	if hit_this_round.has(key):
		return
	hit_this_round[key] = true
	if role == 0:
		if distance <= SHOTGUN_PRESSURE_RANGE:
			var closeness := 1.0 - distance / SHOTGUN_PRESSURE_RANGE
			body.call(&"apply_shot_pressure", direction, 0.42 + closeness * 0.24, (2.4 + closeness * 4.7) * (1.23 if enhanced else 1.0))
		return
	# This is per target, never a debuff placed by the pistol or the shared super.
	var entry: Vector2 = _auto_pressure.get(key, Vector2(0.0, -1.0))
	var hits := int(entry.x) + 1 if _role_clock <= entry.y else 1
	if hits >= AUTO_PRESSURE_HITS:
		_auto_pressure.erase(key)
		body.call(&"apply_shot_pressure", direction, 0.46 if enhanced else 0.39, 0.0)
		return
	if _auto_pressure.size() >= MAX_PRESSURE_RECORDS and not _auto_pressure.has(key):
		_auto_pressure.erase(_auto_pressure.keys()[0])
	_auto_pressure[key] = Vector2(float(hits), _role_clock + AUTO_PRESSURE_WINDOW)

func _grenade_launch() -> Dictionary:
	var direction: Vector3 = -_camera.global_basis.z
	var from: Vector3 = _camera.global_position
	var origin: Vector3 = from + direction * 0.32
	var wall: Dictionary = _ray(from, origin, _exclusions())
	if not wall.is_empty():
		origin = from
	var motion: Vector3 = Vector3(direction.x * 22.5, direction.y * 16.0 + 1.25, direction.z * 22.5)
	if is_instance_valid(_actor):
		motion += _actor.velocity * Vector3(0.26, 0.10, 0.26)
	motion *= Vector3(GRENADE_THROW_RANGE_SCALE, 1.0, GRENADE_THROW_RANGE_SCALE)
	return {"origin": origin, "velocity": motion}

func _grenade_position(launch: Dictionary, step: int) -> Vector3:
	var t: float = float(step) * GRENADE_STEP
	var origin: Vector3 = launch["origin"]
	var motion: Vector3 = launch["velocity"]
	return origin + motion * t + GRENADE_GRAVITY * (0.5 * t * t)

## First press previews immediately; only quick releases are deferred. A second
## press in the short window claims the action, so its release cannot throw.
func press_grenade() -> bool:
	if _grenade_pressed:
		return false
	if _grenade_pending > 0.0:
		_grenade_pending = 0.0
		return roll_grenade()
	if not begin_grenade_aim():
		return false
	_grenade_pressed = true
	_grenade_hold_elapsed = 0.0
	return true

func release_grenade_input() -> bool:
	if not _grenade_pressed:
		return false
	_grenade_pressed = false
	if _grenade_hold_elapsed >= GRENADE_TAP_MAX:
		return release_grenade()
	_cancel_grenade_aim()
	_grenade_pending = GRENADE_DOUBLE_WINDOW
	return false

func _tick_grenade_input(delta: float) -> void:
	if _grenade_pressed:
		_grenade_hold_elapsed += delta
	if _grenade_pending > 0.0:
		_grenade_pending = maxf(0.0, _grenade_pending - delta)
		if _grenade_pending == 0.0:
			throw_grenade()

func _cancel_grenade_input() -> void:
	_grenade_pressed = false
	_grenade_hold_elapsed = 0.0
	_grenade_pending = 0.0
	_cancel_grenade_aim()

func begin_grenade_aim() -> bool:
	if pistol_only:
		return false
	if not active or input_suspended or not is_instance_valid(_camera) or grenade_remaining > 0.0 or is_melee_active():
		return false
	_grenade_aiming = true
	_pending_fire_remaining = 0.0
	_deadlock_queue.clear()
	_locks.clear()
	_draw_grenade_arc()
	return true

func release_grenade() -> bool:
	if not _grenade_aiming:
		return false
	_cancel_grenade_aim()
	return throw_grenade()

func _cancel_grenade_aim() -> void:
	_grenade_aiming = false
	for dot: MeshInstance3D in _arc_dots:
		if is_instance_valid(dot):
			dot.hide()
	if is_instance_valid(_impact_marker):
		_impact_marker.hide()

## Preview and live grenade share this exact stepped ballistic path and ray mask.
func get_grenade_prediction() -> Dictionary:
	if not is_instance_valid(_camera):
		return {}
	var launch: Dictionary = _grenade_launch()
	var points := PackedVector3Array([launch["origin"]])
	var normal := Vector3.UP
	var has_impact: bool = false
	var query := PhysicsRayQueryParameters3D.new()
	query.exclude = _exclusions()
	query.collide_with_areas = false
	var space: PhysicsDirectSpaceState3D = get_world_3d().direct_space_state
	for step: int in range(1, GRENADE_STEPS + 1):
		var finish: Vector3 = _grenade_position(launch, step)
		query.from = points[points.size() - 1]
		query.to = finish
		var hit: Dictionary = space.intersect_ray(query)
		if not hit.is_empty():
			points.append(hit["position"])
			normal = hit["normal"]
			has_impact = true
			break
		points.append(finish)
	return {"points": points, "normal": normal, "has_impact": has_impact}

func _draw_grenade_arc() -> void:
	var preview: Dictionary = get_grenade_prediction()
	if preview.is_empty():
		return
	var points: PackedVector3Array = preview["points"]
	for index: int in range(_arc_dots.size()):
		var mark: int = 2 + index * 4
		var dot: MeshInstance3D = _arc_dots[index]
		dot.visible = mark < points.size()
		if dot.visible:
			dot.global_position = points[mark]
	_impact_marker.visible = bool(preview["has_impact"])
	if _impact_marker.visible:
		var normal: Vector3 = preview["normal"]
		_impact_marker.global_position = points[points.size() - 1] + normal * 0.020
		_impact_marker.global_basis = Basis(Quaternion(Vector3.UP, normal))

func throw_grenade() -> bool:
	if not _can_launch_grenade():
		return false
	return _spawn_grenade(_grenade_launch())

func roll_grenade() -> bool:
	if not _can_launch_grenade():
		return false
	var forward: Vector3 = -_camera.global_basis.z
	var direction := Vector3(forward.x, 0.0, forward.z)
	if direction.length_squared() < 0.0001:
		forward = -_actor.global_basis.z if is_instance_valid(_actor) else Vector3.FORWARD
		direction = Vector3(forward.x, 0.0, forward.z)
	direction = direction.normalized()
	var roll_velocity := direction * GRENADE_ROLL_SPEED
	var origin: Vector3 = _camera.global_position
	if is_instance_valid(_actor):
		# Carry the entire horizontal sprint, strafe or slide velocity.
		# This samples motion without modifying the actor's movement state.
		roll_velocity += _actor.velocity * Vector3(1.0, 0.0, 1.0)
		origin.y = minf(origin.y, _actor.global_position.y + 0.30)
	if not roll_velocity.is_zero_approx():
		direction = roll_velocity.normalized()
	var floor_hit: Dictionary = _roll_floor(origin, 0.42)
	if not floor_hit.is_empty():
		origin.y = float(floor_hit["position"].y) + GRENADE_ROLL_HEIGHT
	return _spawn_grenade({"origin": origin, "roll": true, "direction": direction, "roll_speed": roll_velocity.length(), "fall_speed": 0.0})

func _can_launch_grenade() -> bool:
	if pistol_only:
		return false
	return active and not input_suspended and is_instance_valid(_camera) and grenade_remaining <= 0.0 and not is_melee_active()

func _spawn_grenade(launch: Dictionary) -> bool:
	_cancel_grenade_input()
	_grenade_release_visual = UTILITY_RELEASE_TIME
	_grenade_rolled_visual = bool(launch.get("roll",false))
	grenade_remaining = GRENADE_COOLDOWN
	var shell := Node3D.new()
	shell.name = "PulseGrenade"
	add_child(shell)
	shell.global_position = launch["origin"]
	var navy: StandardMaterial3D = _mat(Color("#222e42"), 0.36, 0.4)
	var glow: StandardMaterial3D = _mat(Color("#ffad57"), 0.69, 0.35, 2.6)
	_cylinder(shell, Vector3.ZERO, 0.095, 0.095, 0.22, navy, Vector3.ZERO, 8)
	_cylinder(shell, Vector3(0, -0.074, 0), 0.102, 0.102, 0.038, glow, Vector3.ZERO, 8)
	_cylinder(shell, Vector3(0, 0.070, 0), 0.102, 0.102, 0.035, glow, Vector3.ZERO, 8)
	_box(shell, Vector3(0, 0.123, 0), Vector3(0.073, 0.047, 0.068), glow)
	launch.merge({"mesh": shell, "step": 0, "accumulated": 0.0, "awareness_squad": _current_awareness_squad()})
	_grenades.append(launch)
	_play_sound(&"reload", 1.31, -20.0)
	return true

func _tick_grenades(delta: float) -> void:
	for index: int in range(_grenades.size() - 1, -1, -1):
		var item: Dictionary = _grenades[index]
		var visual: Node3D = item["mesh"]
		if not is_instance_valid(visual):
			_grenades.remove_at(index)
			continue
		if item.get("roll", false):
			if _tick_roll(item, visual, delta):
				visual.queue_free()
				_grenades.remove_at(index)
			continue
		var step: int = item["step"]
		var remaining: float = float(item["accumulated"]) + delta
		var detonated: bool = false
		var exclude: Array[RID] = _exclusions()
		while remaining + 0.000001 >= GRENADE_STEP and step < GRENADE_STEPS:
			var start: Vector3 = _grenade_position(item, step)
			step += 1
			var finish: Vector3 = _grenade_position(item, step)
			var hit: Dictionary = _ray(start, finish, exclude)
			if not hit.is_empty():
				var point: Vector3 = hit["position"]
				var normal: Vector3 = hit["normal"]
				_detonate_grenade(item,point,normal)
				detonated = true
				break
			visual.global_position = finish
			remaining -= GRENADE_STEP
		if detonated or step >= GRENADE_STEPS:
			visual.queue_free()
			_grenades.remove_at(index)
			continue
		item["step"] = step
		item["accumulated"] = maxf(remaining, 0.0)
		visual.rotate_x(delta * 9.0)
		visual.rotate_z(delta * 4.0)

func _roll_floor(at: Vector3, depth: float) -> Dictionary:
	var hit: Dictionary = _ray(at + Vector3.UP * 0.08, at - Vector3.UP * depth, _exclusions())
	if not hit.is_empty() and Vector3(hit["normal"]).y >= 0.56:
		return hit
	return {}

func _tick_roll(item: Dictionary, visual: Node3D, delta: float) -> bool:
	var remaining: float = float(item["accumulated"]) + delta
	var step: int = item["step"]
	var direction: Vector3 = item["direction"]
	var launch_speed: float = item["roll_speed"]
	var right := direction.cross(Vector3.UP)
	var exclude: Array[RID] = _exclusions()
	while remaining + 0.000001 >= GRENADE_STEP:
		step += 1
		var previous: Vector3 = visual.global_position
		var distance: float = launch_speed * GRENADE_STEP * lerpf(1.0, 0.60, float(step) * GRENADE_STEP / GRENADE_ROLL_FUSE)
		var next: Vector3 = previous + direction * distance
		var floor_hit: Dictionary = _roll_floor(next, 0.29)
		if not floor_hit.is_empty():
			item["fall_speed"] = 0.0
			next.y = float(floor_hit["position"].y) + GRENADE_ROLL_HEIGHT
		else:
			item["fall_speed"] = float(item["fall_speed"]) + absf(GRENADE_GRAVITY.y) * GRENADE_STEP
			next.y -= float(item["fall_speed"]) * GRENADE_STEP
		# Account for the little rolling game's visible width and leading edge.
		for lateral: float in [0.0, -0.080, 0.080]:
			var edge: Vector3 = right * lateral
			var hit: Dictionary = _ray(previous + edge, next + edge + direction * 0.094, exclude)
			if not hit.is_empty():
				var point: Vector3 = hit["position"]
				_detonate_grenade(item,point,hit["normal"])
				return true
		visual.global_position = next
		visual.global_rotate(right, -distance / GRENADE_ROLL_HEIGHT)
		if float(step) * GRENADE_STEP >= GRENADE_ROLL_FUSE:
			_detonate_grenade(item,next)
			return true
		remaining -= GRENADE_STEP
	item["step"] = step
	item["accumulated"] = maxf(remaining, 0.0)
	return false

func _detonate_grenade(item: Dictionary,point: Vector3,normal: Vector3=Vector3.ZERO) -> void:
	_explode(point+normal*0.04,{},Vector3.INF,GRENADE_SPLASH_RADIUS)
	# A missed blast is still a noise cue, not a sighting. Use the launch
	# room's squad even if the player crosses a doorway before detonation.
	Awareness.report_gunshot(_actor,point,GRENADE_HEARING_RADIUS,StringName(item.get("awareness_squad",&"")))
	grenade_detonated.emit(point)

func _build_arc() -> void:
	var glow: StandardMaterial3D = _mat(Color("#ffc782"), 0.0, 0.60, 1.9)
	var dot := SphereMesh.new()
	dot.radius = 0.035
	dot.height = 0.070
	dot.radial_segments = 6
	dot.rings = 3
	for index: int in range(45):
		var mark: MeshInstance3D = _part(self, Vector3.ZERO, dot, glow, Vector3.ZERO)
		mark.hide()
		_arc_dots.append(mark)
	var ring := TorusMesh.new()
	ring.inner_radius = 0.27
	ring.outer_radius = 0.37
	ring.rings = 12
	ring.ring_segments = 8
	_impact_marker = _part(self, Vector3.ZERO, ring, glow, Vector3.ZERO)
	_impact_marker.hide()

func _build_utility_hand() -> void:
	_utility_hand = Node3D.new()
	_utility_hand.name = "UtilityHand"
	_camera.add_child(_utility_hand)
	var charcoal := _mat(Color("#203343"),0.30,0.58)
	var amber := _mat(Color("#dda65d"),0.52,0.48)
	var edge := _mat(Color("#415462"),0.40,0.47)
	var energy := _mat(Color("#7ef6ea"),0.42,0.41,1.4)
	# Keep the proven gesture/gear root fixed. A copy of the shared padded
	# left glove wraps the canister, with its fabric cuff meeting the sleeve.
	var grip: Node3D = _model_artist.build_field_glove(_utility_hand,"UtilityFieldGlove",true,false).node
	grip.position = Vector3(.020,-.010,-.022)
	grip.rotation.z = PI-.23
	grip.show()
	_utility_emitter = _box(_utility_hand,Vector3(0,0.018,0.074),Vector3(0.093,0.019,0.13),energy)
	_utility_canister = Node3D.new()
	_utility_canister.name = "RackedPulseCanister"
	_utility_hand.add_child(_utility_canister)
	# Seat the cosmetic pulse cell in the curled glove, not out past its thumb.
	_utility_canister.position = Vector3(0.005,0.049,-0.094)
	_utility_canister.rotation = Vector3(0.16,0.0,-0.14)
	_cylinder(_utility_canister,Vector3.ZERO,0.044,0.044,0.108,charcoal,Vector3.ZERO,12).name = "CellShell"
	_cylinder(_utility_canister,Vector3(0,0.057,0),0.034,0.044,0.012,edge,Vector3.ZERO,12).name = "UpperShoulder"
	_cylinder(_utility_canister,Vector3(0,-0.057,0),0.044,0.035,0.012,edge,Vector3.ZERO,12).name = "LowerShoulder"
	_cylinder(_utility_canister,Vector3(0,0.039,0),0.045,0.045,0.007,amber,Vector3.ZERO,12).name = "AccentBand"
	_box(_utility_canister,Vector3(0,0.017,0.043),Vector3(0.014,0.012,0.005),energy).name = "ReadyPip"
	_utility_hand.hide()

const HELD_CELL_POSITION := Vector3(-0.31,-0.235,-0.57)
const HELD_CELL_ROTATION := Vector3(-0.49,-0.17,-0.19)

func _update_utility_hand(delta: float) -> void:
	if not is_instance_valid(_utility_hand):
		return
	var shield: float = float(_actor.get(&"shield_remaining")) if is_instance_valid(_actor) and "shield_remaining" in _actor else 0.0
	if shield>_last_shield_visual+0.05:
		_shield_raise_visual = 0.34
	_last_shield_visual = shield
	if not active or input_suspended or is_melee_active() or _breach_hand_time>0.0:
		_utility_hand.hide()
		_grenade_release_visual = 0.0
		_shield_raise_visual = 0.0
		return
	_grenade_release_visual = maxf(0.0,_grenade_release_visual-delta)
	_shield_raise_visual = maxf(0.0,_shield_raise_visual-delta)
	_utility_canister.visible = is_grenade_prepared()
	_utility_emitter.visible = false
	if _utility_canister.visible:
		var rise := smoothstep(0.0,1.0,_grenade_stow)
		_utility_hand.position = Vector3(-0.48,-0.68,-0.39).lerp(HELD_CELL_POSITION,rise)
		_utility_hand.rotation = Vector3(-0.2,0.37,0.21).lerp(HELD_CELL_ROTATION,rise)
	elif _grenade_release_visual>0.0:
		var t := 1.0-_grenade_release_visual/UTILITY_RELEASE_TIME
		var snap := smoothstep(0.0,0.19,t)
		var drop := smoothstep(0.32,1.0,t)
		var reach := Vector3(-0.04,-0.41,-0.83) if _grenade_rolled_visual else Vector3(-0.11,0.06,-0.86)
		_utility_hand.position = HELD_CELL_POSITION.lerp(reach,snap).lerp(Vector3(-0.54,-0.68,-0.36),drop)
		var ending := Vector3(0.84,0.15,0.11) if _grenade_rolled_visual else Vector3(-1.44,-0.23,-0.29)
		_utility_hand.rotation = HELD_CELL_ROTATION.lerp(ending,snap).lerp(Vector3.ZERO,drop)
	elif _shield_raise_visual>0.0:
		var t := 1.0-_shield_raise_visual/0.34
		var lift := smoothstep(0.0,0.27,t)*(1.0-smoothstep(0.58,1.0,t))
		_utility_emitter.visible = true
		_utility_hand.position = Vector3(-0.54,-0.64,-0.38).lerp(Vector3(-0.30,-0.25,-0.62),lift)
		_utility_hand.rotation = Vector3(-1.3*lift,-0.17,-0.62*lift)
	else:
		_utility_hand.hide()
		return
	_utility_hand.show()

func _build_melee_glove() -> void:
	_glove = _model_artist.build_field_glove(_camera,"MeleeGlove",false,false).node
	var grab: Dictionary = _model_artist.build_field_glove(_camera,"FinisherBraceHand",true,true)
	_grab_glove = grab.node
	_grab_fingers.assign(grab.fingers)
	var palm: Dictionary = _model_artist.build_field_glove(_camera,"FinisherOpenPalm",false,true)
	_melee_palm = palm.node
	_palm_fingers.assign(palm.fingers)
	_melee_boot = _model_artist.build_field_boot(_camera)
	for name: String in ["LeftUpperSleeve","LeftForearm","RightUpperSleeve","RightForearm","KickThigh","KickShin"]:
		_suit_links.append(_model_artist.build_suit_link(_camera,name,_suit_links.size()%2==1,_suit_links.size()>=4))
	for side in ["LeftContinuousSleeve","RightContinuousSleeve"]:
		var sleeve := SuitSleeve.new()
		sleeve.name = side
		_camera.add_child(sleeve)
		_continuous_sleeves.append(sleeve)
	for i in 4:
		(_suit_links[i].get_child(0) as MeshInstance3D).hide()


func _bind_player_skin() -> void:
	if not _actor.has_method(&"first_person_rig"):
		return
	_player_skin = _actor.first_person_rig()
	if not is_instance_valid(_player_skin):
		return
	var controls: Array[Node3D] = [_glove,_grab_glove,_melee_palm,_melee_boot,_utility_hand,
		_suit_links[4],_suit_links[5]]
	for rig: Dictionary in _viewmodel_rigs:
		if rig.is_empty():
			continue
		controls.append(rig.offhand)
		controls.append(rig.firing)
	# The grenade and shield emitter remain equipment; their hand is skin.
	var equipment: Array[Node3D] = [_utility_emitter,_utility_canister]
	_player_skin.bind_performance_sources(controls,equipment)
	for sleeve in _continuous_sleeves:
		sleeve.layers = 0


func _fit_suit_link(link: Node3D,from: Vector3,to: Vector3) -> void:
	var span := to-from
	if span.length_squared()<.00001:
		link.hide()
		return
	var axis := span.normalized()
	var forward := Vector3.FORWARD.slide(axis)
	if forward.length_squared()<.01:
		forward = Vector3.RIGHT.slide(axis)
	var z := forward.normalized()
	var frame := Basis(axis.cross(z).normalized(),axis,z).scaled_local(Vector3(1.0,span.length(),1.0))
	link.transform = Transform3D(frame,(from+to)*.5)
	link.show()

func _connect_suit_limb(index: int,hand: Node3D,root_pos: Vector3,bend: Vector3,offset: Vector3) -> void:
	if not is_instance_valid(hand) or not hand.is_visible_in_tree():
		_suit_links[index].hide()
		_suit_links[index+1].hide()
		return
	var wrist := _camera.to_local(hand.to_global(offset))
	var elbow := root_pos.lerp(wrist,.54)+bend
	_fit_suit_link(_suit_links[index],root_pos,elbow)
	_fit_suit_link(_suit_links[index+1],elbow,wrist)

func _update_suit_links() -> void:
	if _suit_links.size()!=6 or not is_instance_valid(_camera):
		return
	var left := _grab_glove
	var right := _melee_palm if _melee_palm.visible else _glove
	var wrist := Vector3(0,-.026,.19)
	var rendered_slot := _rendered_slot()
	if _view.visible and not left.visible and not right.visible and _viewmodel_rigs.size()>rendered_slot and not is_grenade_prepared():
		var rig: Dictionary = _viewmodel_rigs[rendered_slot]
		left = rig.offhand
		right = rig.firing
	if is_instance_valid(_player_skin) and _utility_hand.is_visible_in_tree():
		left = _utility_hand
	var staged := _finisher_sidearm_visible or right==_glove or right==_melee_palm or left==_grab_glove
	_connect_suit_limb(0,left,Vector3(-.28,-.64,.12),Vector3(-.05,-.09,-.04),wrist)
	_connect_suit_limb(2,right,Vector3(.32,-.65,.14),Vector3(.05,-.09,-.055),wrist)
	_draw_sleeve(0,left,staged)
	_draw_sleeve(1,right,staged)
	_connect_suit_limb(4,_melee_boot,Vector3(.22,-.89,.10),Vector3(.16,-.20,-.03),Vector3(0,.036,.082))
	if is_instance_valid(_player_skin):
		_player_skin.sync_performance_sources()

func _draw_sleeve(index: int,hand: Node3D,staged: bool) -> void:
	var sleeve := _continuous_sleeves[index]
	if not is_instance_valid(hand) or not hand.is_visible_in_tree():
		sleeve.hide()
		if is_instance_valid(_player_skin):
			_player_skin.set_arm_performance(index,_camera,PackedVector3Array())
		return
	var side := -1.0 if index==0 else 1.0
	# Weapon elbows collect below the frame; battle/climb reaches use wider
	# shoulder anchors. The outer sleeve never starts as a detached cuff.
	var tip := _camera.to_local(hand.to_global(Vector3(0,-.016,.058)))
	var shoulder := (Vector3(side*.35+tip.x*.22,-.83,-.14) if staged
		else Vector3(.16 if index==0 else .44,-.83,-.15))
	var upper := shoulder+Vector3(side*.068 if staged else .106,-.034,-.16)
	var steep_up := smoothstep(.44,.94,-_camera.global_basis.z.y)
	# At a steep downward glance the physical lower chest enters view.
	# Bend to its shoulder seams while keeping level free aim unchanged.
	var glance := smoothstep(.66,.96,_camera.global_basis.z.y)
	if not staged and (glance>0.0 or is_instance_valid(_player_skin)) and is_instance_valid(_actor) and _actor.has_method(&"first_person_shoulder"):
		var seam: Vector3 = _actor.first_person_shoulder(side)
		if seam.is_finite():
			var at := _camera.to_local(seam)
			var elbow := at.lerp(tip,.40)+Vector3(side*.074,-.049,.034)
			# An off-camera shoulder can fall behind the near plane when
			# craning upward. Keep the on-screen forearm connected to its
			# wrist, but guide the unseen sleeve away from that cut plane.
			var attachment := 1.0-steep_up if is_instance_valid(_player_skin) else glance
			shoulder = shoulder.lerp(at,attachment)
			upper = upper.lerp(elbow,attachment)
	var hand_run := _camera.to_local(hand.to_global(Vector3(0,-.016,.170)))-tip
	var natural := (shoulder-tip).normalized()
	# Follow the wrist as it straightens, but do not run the whole arm
	# backwards into an extreme hooked palm.
	var follow := smoothstep(-.27,.79,natural.dot(hand_run.normalized()))
	var toward_shoulder := natural.lerp(hand_run.normalized(),.55*follow).normalized()
	var lower := tip+toward_shoulder*.155+Vector3(side*.023,-.022,0.0)
	if is_instance_valid(_player_skin) and steep_up>.0:
		var safe_depth := -_camera.near-.084
		shoulder.z = lerpf(shoulder.z,minf(shoulder.z,safe_depth),steep_up)
		upper.z = lerpf(upper.z,minf(upper.z,safe_depth),steep_up)
		lower.z = lerpf(lower.z,minf(lower.z,safe_depth),steep_up)
	sleeve.pose(shoulder,upper,lower,tip,.062 if index==0 else .071)
	if is_instance_valid(_player_skin):
		_player_skin.set_arm_performance(index,_camera,PackedVector3Array([shoulder,upper,lower,tip]))

func _explode(origin: Vector3,cues: Dictionary={},shooter: Vector3=Vector3.INF,reach: float=BLAST_RADIUS) -> void:
	_play_sound(&"blast", 1.0, -11.5)
	# Damage is sampled per target. Other enemies never absorb someone else's
	# splash; only level cover blocks the blast, not bodies or loose debris.
	var visited: Dictionary = {}
	var excluded := _exclusions()
	for group: StringName in [&"arena_enemy", &"crackshot_target", &"basin_fauna"]:
		for candidate: Node in get_tree().get_nodes_in_group(group):
			var node := candidate as Node3D
			if not is_instance_valid(node) or not node.is_visible_in_tree() or not node.has_method(&"take_damage"):
				continue
			var id := node.get_instance_id()
			if visited.has(id):
				continue
			visited[id] = true
			var target: Vector3 = _aim_point(node)
			var distance := origin.distance_to(target)
			if distance > reach or _blast_has_cover(origin,target,node,excluded):
				continue
			var damage := lerpf(BLAST_CORE_DAMAGE,BLAST_EDGE_DAMAGE,minf(distance/BLAST_RADIUS,1.0))
			if distance>BLAST_RADIUS:
				damage = BLAST_EDGE_DAMAGE*(1.0-smoothstep(BLAST_RADIUS,reach,distance))
			if damage<=0.0:
				continue
			_record_combat_cue(node,target,cues)
			_damage_player_target(node,damage,target,target-origin)
			hit_flash = 0.17
	_flush_combat_cues(cues,shooter)
	for wall: Node in get_tree().get_nodes_in_group(&"arena_breach"):
		if wall.has_method(&"blast_at") and int(wall.call(&"blast_at", origin, 1.44, 190.0)) > 0:
			hit_flash = 0.17
	_puff(origin, Color("#ffb750"), 1.40, 0.40, 2.5)
	_puff(origin, Color("#faedbd"), 0.68, 0.14, 1.1)
	_puff(origin, Color("#f4684e"), 1.92, 0.33, 2.6)

func _blast_has_cover(origin: Vector3, target: Vector3, candidate: Node3D, excluded: Array[RID]) -> bool:
	if origin.is_equal_approx(target):
		return false
	var query := PhysicsRayQueryParameters3D.create(origin,target,BLAST_COVER_LAYER,excluded)
	var solid := get_world_3d().direct_space_state.intersect_ray(query)
	return not solid.is_empty() and solid.get("collider")!=candidate

func _exclusions() -> Array[RID]:
	var result: Array[RID] = []
	if is_instance_valid(_actor):
		result.append(_actor.get_rid())
	return result

func _ray(from: Vector3, end: Vector3, excluded: Array[RID], catch_contact: bool = false) -> Dictionary:
	if from.is_equal_approx(end):
		return {}
	var query := PhysicsRayQueryParameters3D.create(from,end,0xffffffff & ~16,excluded) # 16 is the NPC-only roof boundary.
	query.collide_with_areas = false
	query.hit_from_inside = catch_contact
	return get_world_3d().direct_space_state.intersect_ray(query)

func _align_reward_muzzle() -> void:
	if _viewmodel_rigs.size()<=slot or not (_reward_active(&"rocket") or _reward_active(&"minigun")):
		return
	var shell := _viewmodel_rigs[slot].get("reward_shell") as Node3D
	if not is_instance_valid(shell):
		return
	# Use a fitted bore rather than the stock shotgun/auto muzzle. The
	# minigun joint rotates, so the local bore follows its live pose.
	var bore := Vector3(.047,0,-.263) if _reward_active(&"minigun") else Vector3(0,.052,-.534)
	_barrel_end.position = _held_art.to_local(shell.to_global(bore))

func _uses_gridline_beam() -> bool:
	return slot==1 and not _reward_active(&"minigun")

func _queue_shot_visual(origin: Vector3, aim: Vector3, tint: Color, flare: float,
		lines: Array[Dictionary], smoke: float, rocket: Dictionary = {}, side: int=0, trail_tip: Vector3=Vector3.INF) -> void:
	var barrel := _second_barrel_end if side==1 else _barrel_end
	_shot_visuals.append({"aim":aim,"tint":tint,"flare":flare,"lines":lines,
		"smoke":smoke,"rocket":rocket,"slot":slot,"reward":_commander_reward,"side":side,
		"gridline_optic":_uses_gridline_beam(), "trail_tip":trail_tip,
		"fallback":barrel.global_position if is_instance_valid(barrel) else origin})

func _flush_shot_visuals() -> void:
	if _shot_visuals.is_empty() or not is_instance_valid(_barrel_end):
		return
	for shot: Dictionary in _shot_visuals:
		var barrel := _second_barrel_end if int(shot["side"])==1 else _barrel_end
		# A gun swapped between the physics tick and this rendered frame
		# shouldn't flash from the incoming weapon.
		var same_weapon: bool = int(shot["slot"])==slot and shot["reward"]==_commander_reward
		var at: Vector3 = barrel.global_position if same_weapon else shot["fallback"]
		var aim: Vector3 = shot["aim"]
		for line: Dictionary in shot["lines"]:
			var end: Vector3 = line["end"]
			# Point-blank impacts can sit closer than the model's muzzle.
			# Never draw a backwards tracer through the viewmodel.
			if shot["gridline_optic"] and (end-at).dot(aim)>0.025:
				_tracer(at,end,line["life"],line["radius"])
		var trail_tip: Vector3 = shot["trail_tip"]
		if trail_tip.is_finite():
			_kinetic_streak(at,trail_tip,aim)
		var flight: Dictionary = shot["rocket"]
		if not flight.is_empty() and is_instance_valid(flight.get("mesh")):
			var mesh: Node3D = flight["mesh"]
			if not mesh.is_queued_for_deletion():
				flight["visual_offset"] = at-Vector3(flight["origin"])
				_update_rocket_draw(flight)
				mesh.show()
		if same_weapon:
			_flash_at_barrel(barrel,shot["tint"],shot["flare"],shot["gridline_optic"])
			if int(shot["slot"])==0 and flight.is_empty():
				_eject_shotgun_case()
		if float(shot["smoke"])>0.0:
			_shot_wisp(at,aim,float(shot["smoke"]))
	_shot_visuals.clear()

func _shot_wisp(at: Vector3,aim: Vector3,size: float) -> void:
	var width := clampf(size*2.4,.17,.34)
	var wisp := _impact_feedback.wisp(width)
	add_child(wisp)
	wisp.global_position = at+aim*.19+Vector3.UP*.085
	var lifetime := .29
	_effects.append({"mesh":wisp,"life":lifetime,"total":lifetime,"grow":0.0,
		"scale_base":width,"opacity":.34,"velocity":aim*.63+Vector3.UP*.51})

func _kinetic_streak(muzzle: Vector3, hit: Vector3, aim: Vector3) -> void:
	var travel := hit-muzzle
	if travel.dot(aim)<.48 or travel.length_squared()<.24:
		return # Never draw backward or through a point-blank surface.
	var ray := travel.normalized()
	var reach := travel.length()
	# One short warm glint per trigger pull, not a connected energy beam.
	var length := minf(4.0,reach*.32)
	var leading := minf(reach-.025,7.0)
	var midpoint := muzzle+ray*(leading-length*.5)
	var streak := _impact_feedback.streak()
	add_child(streak)
	streak.global_transform = Transform3D(Basis(Quaternion(Vector3.UP,ray)),midpoint)
	streak.scale.y = length
	var seconds := .138
	_effects.append({"mesh":streak,"life":seconds,"total":seconds,"grow":0.0,
		"opacity":.86,"velocity":ray*minf(21.0,maxf(0.0,reach-leading-.025)/seconds)})

func _tracer(from: Vector3, end: Vector3, life: float, radius: float) -> void:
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
	var optic := _mat(GridlineOpalite.TRACER_ALBEDO,0.0,0.5,GridlineOpalite.TRACER_EMISSION)
	optic.emission=GridlineOpalite.WINE_CRIMSON
	mesh_instance.material_override=optic
	mesh_instance.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	mesh_instance.name = "ShotTracer"
	add_child(mesh_instance)
	var basis := Basis(Quaternion(Vector3.UP, direction.normalized()))
	mesh_instance.global_transform = Transform3D(basis, (end + from) * 0.5)
	_effects.append({"mesh": mesh_instance, "life": life, "total": life, "grow": 0.0})

func _flash_at_barrel(barrel: Node3D, tint: Color, size: float, energy: bool) -> void:
	var flash := MeshInstance3D.new()
	var shape := CylinderMesh.new()
	shape.top_radius = size*.52
	shape.bottom_radius = size*.045
	shape.height = size*1.5
	shape.radial_segments = 5
	shape.rings = 0
	flash.mesh = shape
	flash.name = "MuzzleFlash"
	flash.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	flash.material_override = _mat(tint if energy else tint.lerp(Color("#ec934c"),.64),0.0,.65,.82)
	barrel.add_child(flash)
	flash.position.z = -shape.height*.38
	flash.rotation.x = PI*.5
	_effects.append({"mesh":flash,"life":.043,"total":.043,"grow":0.0})

func _puff(at: Vector3, tint: Color, radius: float, life: float, grow: float = 1.0, mount: Node3D = null, opacity: float=1.0) -> void:
	var mesh_instance := MeshInstance3D.new()
	var geometry := SphereMesh.new()
	geometry.radius = radius
	geometry.height = radius * 2.0
	geometry.radial_segments = 8
	geometry.rings = 4
	mesh_instance.mesh = geometry
	var material := _mat(tint,0.0,.8,1.8*opacity)
	if opacity < 1.0:
		# Material alpha, not GeometryInstance transparency, works in the
		# compatibility renderer used by the Web build.
		material.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
		material.albedo_color.a = opacity
	mesh_instance.material_override = material
	mesh_instance.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	if is_instance_valid(mount):
		mesh_instance.name = "MuzzleFlash"
		mount.add_child(mesh_instance)
		mesh_instance.position = at
	else:
		add_child(mesh_instance)
		mesh_instance.global_position = at
	_effects.append({"mesh": mesh_instance, "life": life, "total": life, "grow":grow,"opacity":opacity})

# Decorative world-space particles, not ammunition, projectiles, or pickups.
func _drop_sidearm_cases() -> void:
	if not is_instance_valid(_camera) or not is_instance_valid(_view):
		return
	if _sidearm_case_mesh == null:
		_sidearm_case_mesh = CylinderMesh.new()
		_sidearm_case_mesh.top_radius = .013
		_sidearm_case_mesh.bottom_radius = .017
		_sidearm_case_mesh.height = .071
		_sidearm_case_mesh.radial_segments = 20
		# Scene-only effect art. Leave the capped base but give the
		# discarded prop an open end instead of a painted-on dark dot.
		_sidearm_case_mesh.cap_top = false
		_sidearm_case_mesh.material = _mat(Color("#b98b4a"), .78, .32)
		_sidearm_case_lip = TorusMesh.new()
		_sidearm_case_lip.inner_radius = .010
		_sidearm_case_lip.outer_radius = .015
		_sidearm_case_lip.rings = 20
		_sidearm_case_lip.ring_segments = 8
		_sidearm_case_lip.material = _mat(Color("#e0b779"),.80,.30)
		_sidearm_case_inset = CylinderMesh.new()
		_sidearm_case_inset.top_radius = .0108
		_sidearm_case_inset.bottom_radius = .0108
		_sidearm_case_inset.height = .018
		_sidearm_case_inset.radial_segments = 20
		_sidearm_case_inset.rings = 0
		_sidearm_case_inset.cap_top = false
		var lining := _mat(Color("#594538"),.27,.76)
		lining.cull_mode = BaseMaterial3D.CULL_DISABLED
		_sidearm_case_inset.material = lining
	var right := _camera.global_basis.x.normalized()
	var ahead := -_camera.global_basis.z
	ahead = Vector3(ahead.x, 0, ahead.z).normalized()
	if ahead.is_zero_approx():
		ahead = Vector3.UP.cross(right)
	var feed: Node3D = _viewmodel_rigs[PISTOL_SLOT].get("feed")
	var face: Node3D = _viewmodel_rigs[PISTOL_SLOT].get("seated_visual")
	var art_origin := face.global_position if is_instance_valid(face) else (feed.global_position if is_instance_valid(feed) else _view.global_position)
	# Capture resolved world velocity once. Cases remain independent when the
	# player stops, turns, lands, or changes direction later in the animation.
	var inherited := _actor.get_real_velocity() if is_instance_valid(_actor) else Vector3.ZERO
	var origin := art_origin
	var distance := clampf((origin - _camera.global_position).dot(ahead), .38, .70)
	origin = Vector3(origin.x, minf(origin.y, _camera.global_position.y + .15), origin.z)
	origin += ahead * (distance - (origin - _camera.global_position).dot(ahead))
	for i in SIDEARM_CASE_COUNT:
		if _sidearm_cases.size() >= SIDEARM_CASE_LIMIT:
			var oldest: Dictionary = _sidearm_cases.pop_front()
			oldest.node.queue_free()
		var case_mesh := MeshInstance3D.new()
		case_mesh.name = "SpentCase"
		case_mesh.mesh = _sidearm_case_mesh
		case_mesh.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		for part in [["Rim",_sidearm_case_lip,.035],["DarkInset",_sidearm_case_inset,.026]]:
			var accent := MeshInstance3D.new()
			accent.name = part[0]
			accent.mesh = part[1]
			accent.position.y = part[2]
			accent.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
			case_mesh.add_child(accent)
		add_child(case_mesh)
		case_mesh.top_level = true
		var offset := right * (.009 * (i - 2.5))
		if is_instance_valid(face) and i<face.get_child_count():
			var bit := face.get_child(i) as Node3D
			offset = bit.global_position-art_origin
		case_mesh.global_position = origin + offset
		_sidearm_cases.append({"node": case_mesh, "life": 3.5, "bounces": 0,
			"velocity": inherited + ahead * (.78 + .14 * (i % 3)) + right * (.29 * (i - 2.5)) + Vector3.DOWN * (.42 + .19 * i),
			"spin": Vector3(7.0 + i, 3.0 - i, -5.0 + 2 * i)})

func _eject_shotgun_case() -> void:
	if not is_instance_valid(_camera) or _viewmodel_rigs.is_empty():
		return
	var rig: Dictionary = _viewmodel_rigs[0]
	var chassis: Node3D = rig.get("chassis")
	var feed: Node3D = rig.get("feed")
	if not is_instance_valid(chassis) or not is_instance_valid(feed):
		return
	if _sidearm_cases.size()>=SIDEARM_CASE_LIMIT:
		var oldest: Dictionary = _sidearm_cases.pop_front()
		oldest.node.queue_free()
	# Reuse the actual game's red-and-brass reload prop as a cosmetic loose case.
	var casing := feed.duplicate(0) as Node3D
	casing.name = "SpentShotgunCase"
	add_child(casing)
	casing.top_level = true
	var near_port: Vector3 = rig.feed_home
	near_port.x = .10
	near_port.y = .015
	casing.global_transform = Transform3D(chassis.global_basis,chassis.to_global(near_port))
	casing.show()
	for child: Node in casing.get_children():
		if child is GeometryInstance3D:
			child.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	var inherited := _actor.get_real_velocity() if is_instance_valid(_actor) else Vector3.ZERO
	_sidearm_cases.append({"node":casing,"life":2.4,"bounces":0,
		"velocity":inherited+_camera.global_basis.x*2.25+Vector3.UP*.67-_camera.global_basis.z*.22,
		"spin":Vector3(-8.5,4.0,7.5)})

func _tick_sidearm_cases(delta: float) -> void:
	if _sidearm_cases.is_empty():
		return
	var space := get_world_3d().direct_space_state
	var exclude: Array[RID] = []
	if is_instance_valid(_actor):
		exclude.append(_actor.get_rid())
	for index in range(_sidearm_cases.size() - 1, -1, -1):
		var fx: Dictionary = _sidearm_cases[index]
		var case_mesh: Node3D = fx.node
		fx.life = float(fx.life) - delta
		if fx.life <= 0.0:
			case_mesh.queue_free()
			_sidearm_cases.remove_at(index)
			continue
		if case_mesh is MeshInstance3D:
			case_mesh.transparency = 1.0 - smoothstep(0.0, .35, float(fx.life))
		if fx.bounces >= 2:
			continue
		var velocity: Vector3 = fx.velocity + Vector3.DOWN * 12.0 * delta
		var start := case_mesh.global_position
		var finish := start + velocity * delta
		var hit := space.intersect_ray(PhysicsRayQueryParameters3D.create(start, finish, 1, exclude))
		case_mesh.rotation += Vector3(fx.spin) * delta
		if not hit.is_empty():
			var normal: Vector3 = hit.normal
			finish = Vector3(hit.position) + normal * .018
			velocity = velocity.bounce(normal) * .32
			if normal.y > .50:
				fx.bounces += 1
				if fx.bounces == 2:
					case_mesh.rotation = Vector3(0, case_mesh.rotation.y, PI * .5)
		case_mesh.global_position = finish
		fx.velocity = velocity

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
		if e.has("scale_base"):
			model.scale = Vector3.ONE*float(e["scale_base"])*(1.0+.90*progress)
		if e.has("velocity"):
			model.global_position += Vector3(e["velocity"])*delta
		var opacity: float = e.get("opacity",1.0)
		if opacity<1.0:
			var material := model.material_override as StandardMaterial3D
			material.albedo_color.a = opacity*(1.0-progress*progress)
		else:
			model.transparency = progress*progress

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
		if _models[idx] != null:
			_models[idx].visible = idx == slot
	if _viewmodel_rigs.size() > slot:
		var rig: Dictionary = _viewmodel_rigs[slot]
		_pose_super_form(rig)
		_model_artist.update_reward_shell(rig,_reward_active(&"minigun") or _reward_active(&"rocket"),_rotor_angle)
		_align_reward_muzzle()

func _pose_super_form(rig: Dictionary) -> void:
	var rewarded := _reward_active(&"minigun") or _reward_active(&"rocket")
	_barrel_end.position = _model_artist.apply_form(rig,_reward_form(),_shot_pose,_pistol_shot_side,rewarded)
	if slot==PISTOL_SLOT:
		_second_barrel_end.position = _model_artist.secondary_muzzle(rig)

func _build_viewmodels() -> void:
	_model_artist = Viewmodels.new()
	for index: int in range(WEAPONS.size()):
		if pistol_only and index != PISTOL_SLOT:
			# Keep authored handling indices without constructing unused rigs.
			_models.append(null)
			_viewmodel_rigs.append({})
			continue
		var spec: Dictionary = WEAPONS[index]
		var rig: Dictionary = _model_artist.build(index, spec["name"], spec["accent"],true,index==PISTOL_SLOT)
		var model: Node3D = rig["model"]
		_held_art.add_child(model)
		if index==1:
			GridlineFinish.apply(rig)
			_gridline_opalite=GridlineOpalite.new()
			_gridline_opalite.install(rig)
			Viewmodels.GridlineConcept.install(rig)
		_models.append(model)
		_viewmodel_rigs.append(rig)

# Bounded playback; samples are authored in the shared palette and cached.
func _build_audio(allow_headless: bool = false) -> void:
	if is_instance_valid(_sound) or (DisplayServer.get_name()=="headless" and not allow_headless):
		return
	_sound_random.seed = 60421
	_sound = AudioStreamPlayer.new()
	_sound.bus = &"SFX"
	_sound.name = "WeaponAudio"
	add_child(_sound)
	if DisplayServer.get_name()!="headless":
		_warm_sounds.call_deferred()

func _warm_sounds() -> void:
	for cue in FIELD_AUDIO.Palette.WARM_CUES:
		await get_tree().process_frame
		FIELD_AUDIO.sample(cue)
	for take in range(1,4):
		for cue in [&"stone",&"metal",&"grit",&"land",&"scatter",&"automatic",&"pistol",&"long"]:
			await get_tree().process_frame
			FIELD_AUDIO.sample(cue,take)

func play_menu_tone() -> void:
	_play_sound(&"menu",1.0,-24.0)

func play_player_wound(critical_health: bool) -> void:
	_play_sound(&"wound",.76 if critical_health else .98,-7.0)

func _play_sound(key: StringName, rate: float, loudness: float, authored_clip: AudioStreamWAV = null) -> void:
	if not is_instance_valid(_sound):
		return
	var take := int(_report_takes.get(key,0)) if key in REPORT_TAKES else 0
	var clip := authored_clip if authored_clip!=null else FIELD_AUDIO.sample(key,take)
	if key in REPORT_TAKES:
		_report_takes[key] = (take+1)%4
	if not is_instance_valid(clip):
		return
	# A shared hard voice cap also covers sustained minigun fire on mobile.
	if _sound.get_child_count()>=8:
		var oldest := _sound.get_child(0)
		_sound.remove_child(oldest)
		oldest.queue_free()
	var voice := AudioStreamPlayer.new()
	voice.bus = &"SFX"
	voice.name = String(key)
	voice.stream = clip
	voice.pitch_scale = rate * _sound_random.randf_range(0.97, 1.04)
	voice.volume_db = loudness
	_sound.add_child(voice)
	voice.finished.connect(voice.queue_free)
	var purge := Timer.new()
	purge.one_shot = true
	voice.add_child(purge)
	purge.timeout.connect(voice.queue_free)
	purge.start(clip.get_length()/voice.pitch_scale+.18)
	voice.play()
