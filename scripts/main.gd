extends Node3D

const ShipIdentity := preload("res://scripts/ship_identity.gd")

const Binoculars := preload("res://scripts/field_binoculars.gd")
const Utility := preload("res://scripts/field_utility.gd")
const FrontierScore := preload("res://scripts/frontier_score.gd")
var frontier_score: FrontierScore

const FieldRadio := preload("res://scripts/field_radio.gd")
const MOBILE_TOUCH = preload("res://scripts/mobile_touch.gd")
var touch_mode := false:
	set(value):
		touch_mode = value
		_port_touch_previous_slot = -1
		if is_instance_valid(arena):
			arena.set_port_touch_guide(value)
var touch_controls: CanvasLayer
var _port_touch_previous_slot := -1

const WORLD_AMBIENCE = preload("res://scripts/world_ambience.gd")
var ambience: Node
const BASIN_WEATHER := preload("res://scripts/basin_weather.gd")
var _basin_weather: Node3D
var _keep_pause_weather := false
var _held_rain_finish := preload("res://scripts/held_rain_finish.gd").new()

const DAMAGE_FEEDBACK = preload("res://scripts/damage_feedback.gd")
var damage_feedback: Control
var health_bar: ProgressBar
var _last_wound_sound := -1000

const PLAYER = preload("res://scripts/player.gd")
const BIKE_VIEW := preload("res://scripts/motorcycle_presentation.gd")
const ARSENAL = preload("res://scripts/arsenal.gd")
const ARENA = preload("res://scripts/arena.gd")
const ATLAS = preload("res://scripts/basin_atlas.gd")
const ATLAS_BEACON = preload("res://scripts/atlas_beacon.gd")
var _atlas_beacon: MeshInstance3D
const MINIMAP = preload("res://scripts/hud_minimap.gd")
const FRAME_METER = preload("res://scripts/frame_meter.gd")
const TOWERS = preload("res://scripts/waypoint_towers.gd")
const WILDLIFE = preload("res://scripts/basin_wildlife.gd")
const SAVE = preload("res://scripts/campaign_save.gd")
const MAIN_FORTRESS := preload("res://scripts/main_objective_fortress.gd")
var main_fortress: MAIN_FORTRESS
const SURFACE_AGE = preload("res://scripts/surface_age.gd")
const HUB_POLISHER = preload("res://scripts/hub_cleaning_spray.gd")
const SURFACES = preload("res://scripts/surface_catalog.gd")
const SURFACE_WORKSHOP = preload("res://scripts/surface_workshop.gd")
const POLISH_DWELL := 1.65
const POLISH_REACH := 1.89
const PLAYTEST_REPORT = preload("res://scripts/playtest_report.gd")
const PLAYTEST_STREAM = preload("res://scripts/playtest_stream.gd")
const PLAYTEST_PAIRING = preload("res://scripts/playtest_pairing_store.gd")
const PLAYTEST_UPLOAD := "https://project-desk-game-api.r4f86c2gzg.chatgpt.site/v1/chunks"
const PLAYTEST_PAIR_PAGE := "https://crackshot-report-markup.r4f86c2gzg.chatgpt.site/pair"
const RETIRED_PLAYTEST_UPLOAD := "https://crackshot-playtest-inbox.r4f86c2gzg.chatgpt.site/v1/chunks"
const PLAYTEST_RECONNECT_NOTICE := "Reports moved to Project Desk. Select Start to reconnect.\nIf the saved token is rejected, get a new pairing token."
const MERIDIAN_WAYPOINT := &"meridian"
var waypoint_towers
var wildlife
var campaign_save_path := "user://crackshot_run_v1.cfg"
var _campaign: Dictionary = {}
var _last_saveable_spawn := Vector3.INF
const AUTOSAVE_INTERVAL := 15.0
var _autosave_elapsed := 0.0
var _surface_age := SURFACE_AGE.new()
var _polisher: Node3D
var _polish_held := false
var _polish_elapsed := 0.0
var _polish_complete_until := 0
var _polish_contact_ready := false
var _polish_finished := false
var _polish_retract := 0.0
var _hub_gear_override := false
var _hub_previous_gear: StringName = &""
var _surface_workshop: Node3D
var _workshop_button: Button
var _workshop_origin := Vector3.ZERO
var _workshop_pose := Vector3.ZERO
var _workshop_pitch := 0.0
var _workshop_started_before := false
var _workshop_hub_visit := false
const WorkshopElevator := preload("res://scripts/workshop_access_elevator.gd")
const WORKSHOP_TRANSIT_MIN_SECONDS := 3.0
const WORKSHOP_CONTROL_BEAT_SECONDS := .60
const WORKSHOP_CABIN_WALK_SPEED := 2.75
const WORKSHOP_TOP_POINT := Vector3(83.0,11.0,-55.0)
var _workshop_top_lift: WorkshopElevator
var _workshop_lower_lift: WorkshopElevator
var _workshop_transit := false
var _workshop_ride_station: WorkshopElevator
var _workshop_lift_visit := false
var _workshop_focus_lost := false
var _clearing_save := false
var save_button: Button
var main_menu_button: Button
var _autosave_menu_label: Label
var clear_save_button: Button
var clear_card: Panel
var _clear_cancel: Button
const BROWSER_QUALITY = preload("res://scripts/browser_quality.gd")
const GRAPHICS = preload("res://scripts/graphics_preferences.gd")
const HIGH_NOON_GRADE := preload("res://shaders/high_noon_grade.gdshader")
const WORLD = preload("res://scripts/open_world.gd")
const AWARENESS = preload("res://scripts/combat_awareness.gd")
const WINDOWS_UPDATES = preload("res://scripts/windows_updates.gd")
const WINDOWS_DISPLAY = preload("res://scripts/windows_display_preferences.gd")
var _windows_display_preferences: Node
const REWARD_SAVE := "user://commander_rewards.cfg"
const REWARD_LAYOUT := 2
var reward_save_path := REWARD_SAVE
const SELECTABLE_REWARDS := [&"minigun",&"rocket",&"grapple",&"motorcycle",&"glider"]
var commander_rewards: Dictionary = {}
var reward_mode: StringName

const AQUA := Color("#90f5ef")
const GOLD := Color("#ffcc73")
const INK := Color("#0a1620")
const PAPER := Color("#ecf5f7")
const MUTED := Color("#a2bbc4")
const CAPTURE_GRACE: float = 0.85
const ARM_DELAY: float = 0.12
const SLOT_LABELS := ["BREAKBEAM", "GRIDLINE", "BLONDIE'S GUN", "LONGBREATH"]
const ROLE_LABELS := ["CLOSE-RANGE IMPACT", "RAPID FIRE + STAGGER", "SPRINT FIRE", "PRECISION HEADSHOTS"]
const AIM_FOV := [61.0, 53.0, 57.0, 36.0]
const RIFLE_ZOOM := [2,4,6,8,10,11,12,13,14,15,16,17,18,19,20]
var rifle_zoom_index := 0
var _optics_timer := 0.0
const INDOOR_CAMERA_NEAR := .045
const OUTDOOR_CAMERA_NEAR := .095
const LONG_SCOPE_NEAR := .35
var _scope_near_query: PhysicsShapeQueryParameters3D
var boss_panel: Panel
var boss_title: Label
var boss_ability: Label
var boss_health: ProgressBar
var _in_combat := false
var _combat_activity_poll := 0.0
var _motorcycle_noise_wait := 0.0
var _boss_ink := Color.TRANSPARENT
const WHEEL_ACCENT := [Color("#ffad66"), Color("#7de6df"), Color("#d2aaff"), Color("#92baff")]

var player
var bike_view: Node3D
var lift_hint: Label
var _bike_visual_active := false
var _lift_poll := 0.0
const BUNK_REST_SECONDS := 2.95
const BUNK_COMMIT_SECONDS := 1.54
const BUNK_EYELID_SHADER := preload("res://shaders/meridian_rest_eyelids.gdshader")
var _bunk_eyelids: ColorRect
const SKY_BLOOM := preload("res://scripts/meridian_sky_bloom.gd")
var _sky_bloom: Node3D
var _bunk_entry_phase := -1
var _bunk_environment_was_active := false
var _bunk_entry_stall := 0.0
const BUNK_ENTRY_SPEED := 1.65
var _bunk_rest_elapsed := -1.0
var _bunk_rest_applied := false
var _bunk_rest_choice: Panel
var _bunk_cancel: Button
var _bunk_rest_target := ""
var _lift_hint_text := ""
var _interaction_joypad := false
var arsenal
var arena
var current_range: int = ARENA.RangeId.ATRIUM
# Leaving a local drill resets it after a brief grace period. Never use a
# world encounter reset for this: the Basin and campaign are persistent.
const TRAINING_ROOMS := [ARENA.RangeId.PLATES,ARENA.RangeId.ROBOTS,ARENA.RangeId.TUTORIAL,ARENA.RangeId.RACETRACK]
const TRAINING_EXIT_GRACE := 1.10
const TUTORIAL_RETURN_DWELL := 0.42
const VR_PRACTICE := preload("res://scripts/vr_onboarding.gd")
const HANNA_BOOT := preload("res://scripts/hanna_boot_terminal.gd")
var _vr_intro: Node3D
var _hanna_boot: CanvasLayer
# Explicit test seam for deterministic headless UI checks.
var _force_hanna_boot_for_test := false
var _vr_departure := false
var _tutorial_return_elapsed := 0.0
var _last_training_room := -1
var _training_exit_timers: Dictionary = {}
var _world_score_tick := 0.0
var _world_message := ""
var _world_message_time := 0.0
var _reward_notice: Panel
var _reward_notice_title: Label
var _reward_notice_detail: Label
var _reward_notice_mark: Label
var _reward_notice_emblem: Control
const RewardNoticeEmblem := preload("res://scripts/reward_notice_emblem.gd")
var _reward_notice_progress: ColorRect
var _reward_notice_time := 0.0
var _reward_notice_layout_key: Array = []
var _reward_notice_queue: Array[Dictionary] = []
const REWARD_NOTICE_DETAILS := {
	&"minigun": "HEAVY KIT  /  GEAR WHEEL",
	&"rocket": "SPECIAL KIT  /  GEAR WHEEL",
	&"grapple": "VERTICAL TRAVERSAL  /  GEAR WHEEL",
	&"impulse": "UPGRADE  /  EXTRA AIR JUMPS",
	&"glider": "AERIAL TRAVERSAL  /  GEAR WHEEL",
	&"aegis": "UPGRADE  /  DAMAGE RESISTANCE",
	&"motorcycle": "VEHICLE  /  GEAR WHEEL",
	&"trailblazer": "UPGRADE  /  SPRINT MOBILITY",
	&"overdrive": "UPGRADE  /  SLIDE MOBILITY",
	&"medweave": "UPGRADE  /  HEALTH RECOVERY",
	&"phase": "UPGRADE  /  DASH RECOVERY",
}
const REWARD_NOTICE_MARKS := {
	&"minigun": ["MG",Color("#e6b472")],
	&"rocket": ["RK",Color("#ed9e7a")],
	&"grapple": ["GR",Color("#90cedb")],
	&"impulse": ["IM",Color("#d6be86")],
	&"glider": ["GL",Color("#9bc6f1")],
	&"aegis": ["AE",Color("#c1b2ea")],
	&"motorcycle": ["MC",Color("#edb495")],
	&"trailblazer": ["TR",Color("#b2d8a2")],
	&"overdrive": ["OV",Color("#edd386")],
	&"medweave": ["MW",Color("#9be0c4")],
	&"phase": ["PH",Color("#d7b1ed")],
}
var _frontier_dialogue: Label
var _frontier_dialogue_poll := 0.0
var _frontier_dialogue_time := 0.0
var _browser_timer := 0.0
var _last_role_slot := -1
var _role_tip_remaining := 0.0
var _browser_quality := BROWSER_QUALITY.new()
const RANGE_NAMES := ["TARGET PRACTICE", "COMBAT SIM", "COMBAT SIM: TUTORIAL", "NORTH RAMP", "ASHFALL BASIN", ShipIdentity.ATRIUM, ShipIdentity.ATRIUM, ShipIdentity.CAPS + " RACETRACK"]
var playing: bool = false
var started: bool = false
var dead: bool = false
var arming_delay: float = 0.0
var capture_wait: float = 0.0
var capture_confirmed: bool = false
var fire_release_needed: bool = false
const WHEEL_HOLD_MS := 175
const RADIO_DOUBLE_TAP_MS := 300
const WHEEL_TIME_FACTOR := 0.24
var _wheel_pressed_at := -1
var _wheel_previous_time := 1.0
var _wheel_radio_previous_pitch := 1.0
var _wheel_owns_time := false
var _wheel_reveal := 0.0
var wheel_open := false
var wheel_slot := 0
var wheel_motion := Vector2.ZERO
var aimed := false
var wheel_overlay: Control
var gear_wheel: Control
var _gear_held_since := -1
var _gear_choices: Array[StringName] = []
var _gear_index := 0
var _gear_motion := Vector2.ZERO

var atlas: Control
var minimap: Control
var navigation_hint: Label
var navigation_title: Label
var _workshop_banks: PanelContainer
var _workshop_bank_choices: Array[Button] = []

var hud: Control
var menu: Control
const TITLE_SCREEN := preload("res://scripts/crackshot_title.gd")
var _title_screen: Panel
var menu_card: Panel
var options_card: Panel
var difficulty_picker: OptionButton
var jukebox_picker: OptionButton
var _jukebox_card: Panel
var _jukebox_ambience := -1
var options_button: Button
var graphics_card: Panel
var graphics_open: Button
const RELEASE_NOTES := preload("res://scripts/changelog.gd")
var _credits_card: Panel
var _credits_open: Button
var _credits_back: Button
var _changelog_open: Button
var _changelog_menu_open: Button
var _changelog_card: Panel
var _changelog_scroll: ScrollContainer
var _changelog_sections: VBoxContainer
var _changelog_back: Button
var _changelog_detail: Button
var _changelog_full := false
var _changelog_origin: Button
var _changelog_origin_panel: Panel
var graphics_profile: OptionButton
var graphics_controls: Dictionary = {}
var graphics_feedback: Label
var _graphics_labels: Dictionary = {}
var graphics_settings_path := "user://graphics_settings.cfg"
var _graphics := GRAPHICS.DEFAULTS.duplicate()
var _high_noon_overlay: ColorRect
var _high_noon_active := false
@onready var _startup_frame_limit := Engine.max_fps
var _playtest := PLAYTEST_REPORT.new()
var _playtest_folder := PLAYTEST_REPORT.FOLDER
var _playtest_button: Button
var _report_overlay: Control
var _report_context := "Title Screen"
var _report_previous_focus: Control
var _report_previous_pause := false
var _report_previous_mouse := Input.MOUSE_MODE_VISIBLE
var _context_report_open := false
var _boot_report_busy := false
var _boot_report_requested := false
var _boot_report_photo := PackedByteArray()
var _screen_report_press := -1
var _screen_report_generation := 0
var _screen_report_frame := PackedByteArray()
var _screen_report_context := ""
var _screen_report_popup: PopupMenu
var _report_inbox_button: Button
var _title_report_card: Panel
var _title_report_note: TextEdit
var _title_report_feedback: Label
var _title_report_send: Button
var _title_report_include_photo: CheckBox
var _title_report_screenshot := PackedByteArray()
var _title_report_capture_pending := false
var _title_report_pairing := false
var _playtest_card: Panel
var _playtest_opt_in: CheckButton
var _playtest_export: Button
var _playtest_feedback: Label
var _playtest_note: LineEdit
var _playtest_stream: Node
var _playtest_pairing: Node
var _playtest_stream_card: Panel
var _playtest_stream_url: LineEdit
var _playtest_stream_key: LineEdit
var _playtest_stream_remember: CheckButton
var _playtest_stream_status: Label
var _playtest_stream_error := ""
var _playtest_reconnect_token := ""
var _playtest_stream_open: Button
var _playtest_queue_view: PanelContainer
var _playtest_queue_open: Button
var _playtest_stream_clear_button: Button
var _playtest_stream_clear_card: Panel
var _playtest_stream_clear_summary: Label
var _playtest_stream_clear_cancel: Button
var _playtest_stream_clear_confirm: Button
var _playtest_stream_notice: Label
var _playtest_marker_hint: Label
var _playtest_marker_until := 0
const MARKER_HOLD_MS := 425
var _playtest_marker_pressed := -1
var _playtest_marker_editor_started := -1
var _playtest_marker_editor_closed := -1000
var _playtest_marker_editor: Panel
var _playtest_marker_text: LineEdit
var _playtest_marker_detail: Label
var _playtest_marker_was_active := false
var _playtest_marker_lift_view := false
var _playtest_marker_open_key_pending := false
var _playtest_marker_ai := false
var volume_slider: HSlider
var audio_settings_path := "user://audio_settings.cfg"
const VOLUME_BUSES: Array[StringName] = [&"Master", &"Music", &"SFX"]
const VOLUME_LABELS := ["MASTER VOLUME", "MUSIC VOLUME", "SOUND EFFECTS VOLUME"]
var _volume_levels := {&"Master":100, &"Music":100, &"SFX":100}
var _volume_labels: Dictionary = {}
var _volume_sliders: Dictionary = {}
var surface_wear_check: CheckButton
const TOGGLE_CONTROLS := [&"crouch",&"sprint",&"aim"]
const DEFAULT_HELD_ART_PRESET := 2 # Farline-only, matching the Options order.
var _held_art_preset := DEFAULT_HELD_ART_PRESET
var _control_toggles := {&"crouch":false,&"sprint":false,&"aim":false}
var _aim_latched := false
var control_toggle_buttons: Dictionary = {}
var crosshair: Control
var _binoculars_active := false
var _binoculars_step := 0
var _workshop_optics_step := 0
var _workshop_resume_optics := false
var _workshop_optics_model: Node3D
var _binoculars_slot := -1
var hp: Label
var utility_label: Label
var radio_status_label: Label
var utility_wheel: Control
var _utility_light: SpotLight3D
var _utility_radio: AudioStreamPlayer
var _utility_selected := Utility.FLASHLIGHT
var _utility_down_at := -1
var _radio_down_at := -1
var _radio_tap_deadline := -1
var _radio_tap_track := -1
var _radio_second_tap := false
var score_label: Label
var target_hits: int = 0
var robot_down: bool = false
var robot_hits: int = 0
var breached: bool = false
var weapon: Label
var magazine: Label
var special: Label
var grenade_icon: Control
var grenade_charge: float = 1.0
var grenade_live_hint := false
var timer_bar: ProgressBar
const SidearmTimeStop = preload("res://scripts/sidearm_time_stop.gd")
var _sidearm_time_stop := SidearmTimeStop.new()

var title_label: Label
var subhead: Label
var play_button: Button
var version: String = str(ProjectSettings.get_setting("application/config/version", "dev"))
# Headless tools can exercise the same staged startup without a native window.
var _force_desktop_boot_staging := false
var _world_layout_override := -1
var _desktop_boot_layer: CanvasLayer
var _desktop_boot_status: Label
var _world_entry_loading := false
var _world_entry_lost_focus := false
var _force_world_entry_cover_for_test := false


func _ready() -> void:
	if WINDOWS_UPDATES.handle_startup(get_tree()):
		set_process(false)
		set_physics_process(false)
		set_process_input(false)
		set_process_unhandled_input(false)
		return
	if WINDOWS_DISPLAY.supported():
		_windows_display_preferences = WINDOWS_DISPLAY.new()
		add_child(_windows_display_preferences)
		_windows_display_preferences.bind(get_tree().root)
	var web_start := OS.has_feature("web")
	var desktop_start := _force_desktop_boot_staging or (OS.has_feature("windows") and DisplayServer.get_name()!="headless")
	var staged_start := web_start or desktop_start
	touch_mode = MOBILE_TOUCH.detect()
	if staged_start:
		# Keep the first window paint interactive while expensive scene work
		# is staged. The title later renders in its own 3D viewport.
		get_viewport().disable_3d = true
		set_process(false)
		set_physics_process(false)
		_boot_report_busy = true
		set_process_input(true)
		set_process_unhandled_input(false)
		if desktop_start:
			_create_desktop_boot_cover()
		if web_start:
			Input.use_accumulated_input = false
		_startup_stage("Preparing the game")
		await get_tree().process_frame
		# SceneTree emits process_frame before drawing. A second boundary
		# lets the desktop compositor present the cover before texture work.
		if desktop_start:
			await get_tree().process_frame
	SURFACES.apply_render_atlases()
	_install_controls()
	arena = ARENA.new()
	arena._basin_layout_override = _world_layout_override
	arena.set_port_touch_guide(touch_mode)
	arena.sky_cycle_enabled = true
	arena.name = "PressureHall"
	add_child(arena)
	if staged_start:
		arena.set_physics_process(false)
		_startup_stage("Building " + ShipIdentity.NAME)
		await arena.build(true,desktop_start)
		_startup_stage("Setting up controls and equipment")
		await get_tree().process_frame
	else:
		arena.build()
	_install_workshop_top_lift()
	arena.target_down.connect(_target_down)
	arena.enemy_down.connect(_robot_down)
	arena.wall_opened.connect(_wall_opened)
	arena.set_ai_active(false)
	player = PLAYER.new()
	# Sample the rendered camera before the parent updates bike art and
	# other camera-relative presentation. Physics priorities stay unchanged.
	player.process_priority=-1
	player.position = arena.spawn_point
	if desktop_start:
		player.active = false
	add_child(player)
	player.health_changed.connect(_health_changed)
	player.damage_received.connect(_damage_received)
	player.footstep.connect(_report_footstep)
	player.ground_print_step.connect(_report_wilderness_print)
	player.ledge_mantled.connect(arena.record_port_mantle)
	player.surface_material_resolver = _contact_surface_id
	player.died.connect(_player_died)
	bike_view=BIKE_VIEW.new()
	player.add_child(bike_view)
	player.motorcycle_impact.connect(_motorcycle_hit)
	arsenal = ARSENAL.new()
	add_child(arsenal)
	arsenal.setup(player, player.camera)
	_held_rain_finish.install(player.camera.get_node("WeaponHands"))
	arsenal.grenade_detonated.connect(arena.open_world.emit_water_effect_ripple)
	arsenal.touch_input = touch_mode
	arsenal.awareness_squad = _combat_squad
	arsenal.neighboring_fire_listener = arena.report_foundry_doorway_shot
	arsenal.set(&"long_range_obstruction",arena.open_world.long_range_obstruction)
	if staged_start:
		_startup_stage("Surveying travel waypoints" if desktop_start else "Preparing saves and atlas")
		await get_tree().process_frame
	waypoint_towers = TOWERS.new()
	add_child(waypoint_towers)
	if desktop_start:
		await waypoint_towers.setup(arena.open_world,true)
	else:
		waypoint_towers.setup(arena.open_world)
	waypoint_towers.unlocked.connect(_waypoint_unlocked)
	waypoint_towers.commander_cleared.connect(_waypoint_guard_cleared)
	waypoint_towers.security_card_collected.connect(_waypoint_card_collected)
	main_fortress = arena.main_fortress
	if desktop_start:
		_startup_stage("Preparing saves and atlas")
		await get_tree().process_frame
	wildlife = WILDLIFE.new()
	add_child(wildlife)
	wildlife.setup(arena.open_world,player,waypoint_towers)
	arsenal.wildlife_projectile_listener = wildlife.report_projectile_pass
	arsenal.foliage_visual_listener = arena.pulse_leaf_shot
	wildlife.set_habitat_paused(true)
	wildlife.wildlife_defeated.connect(func(_id): _save_campaign(false))
	_campaign = SAVE.read(campaign_save_path)
	if is_instance_valid(main_fortress):
		main_fortress.set_progress(int(SAVE.number(_campaign.get("cinder_crown_progress",0),0)))
	_surface_age.hub_wear_changed.connect(arena.open_world.base.update_glass_wear)
	_surface_age.restore(_campaign.get("surface_age_seconds",0),_campaign.get("surface_hub_age_seconds",null))
	_restore_campaign_world()
	arena.open_world.commander_down.connect(_commander_reward)
	_load_rewards()
	_load_audio_settings()
	_graphics = GRAPHICS.read(graphics_settings_path)
	_apply_graphics()
	if OS.has_feature("windows") and not OS.has_feature("editor"):
		_install_playtest_stream()
	if desktop_start:
		_startup_stage("Preparing the title screen")
		await get_tree().process_frame
		await arena.open_world.prewarm_title_survey()
		await get_tree().process_frame
	_build_ui()
	var carnival_deck: Node3D = arena.open_world.base._new_hub
	if is_instance_valid(carnival_deck):
		_sky_bloom = SKY_BLOOM.new()
		carnival_deck.add_child(_sky_bloom)
		_sky_bloom.build()
	_basin_weather=BASIN_WEATHER.new()
	_basin_weather.name="BasinWeather"
	add_child(_basin_weather)
	_basin_weather.hide()
	if DisplayServer.get_name()!="headless":
		ambience = WORLD_AMBIENCE.new()
		ambience.name = "WorldAmbience"
		add_child(ambience)
		frontier_score = FrontierScore.new()
		add_child(frontier_score)
	if touch_mode:
		touch_controls = MOBILE_TOUCH.new()
		add_child(touch_controls)
		touch_controls.setup(player,func(): _pause(false),_touch_map_button,arsenal,_move_gear_wheel,_toggle_binoculars,_cycle_observation_zoom)
	var landing: Vector3 = waypoint_towers.recover_interior_checkpoint(_campaign_landing())
	if web_start:
		_startup_stage("Streaming the landing area")
		await arena.open_world.warm_web_spawn(landing)
		if touch_mode:
			_browser_quality.step = 3
		else:
			_browser_quality.step = 2
		_apply_render_scale()
	elif desktop_start:
		_startup_stage("Streaming the landing area")
		await arena.open_world.prepare_travel_ground(landing,func() -> bool: return is_inside_tree())
		arena.open_world.update_view(landing,false,true)
		arena.open_world.base.show()
	elif landing.is_equal_approx(arena.open_world.spawn_at_base()):
		arena.open_world.warm_base()
	else:
		# Continue may deploy outside. Keep the saved collision ring
		# warm instead of loading both sites.
		arena.set_physics_process(false)
		arena.open_world.update_view(landing,false,true)
		# Keep the Meridian available during inactive startup, including
		# for workshop access before entering the campaign.
		arena.open_world.base.show()
	# Resolve visible defenders before a saved fortress view can be
	# exposed. A new game or ordinary nonfortress save has no extra work.
	if not _campaign.is_empty():
		var enter_campaign: Button = _title_screen.buttons["PlayCampaign"]
		play_button.disabled = true
		enter_campaign.disabled = true
		await arena.open_world.prewarm_fortress_checkpoint(landing)
		enter_campaign.disabled = false
		play_button.disabled = false
	var initial_range: int = arena.zone_at(player.global_position)
	current_range = -1 if initial_range>=0 else ARENA.RangeId.ATRIUM
	_sync_zone()
	_health_changed(player.health)
	_update_score()
	_pause(false)
	if staged_start:
		set_process(true)
		set_physics_process(true)
		set_process_input(true)
		set_process_unhandled_input(true)
		_startup_stage("ready")
		if is_instance_valid(_desktop_boot_layer):
			get_viewport().disable_3d = false
			_desktop_boot_layer.queue_free()
		_boot_report_busy = false
		if _boot_report_requested:
			_open_context_report("Startup / Loading",true,_boot_report_photo)

func _create_desktop_boot_cover(layer_name := "DesktopStartup") -> void:
	_desktop_boot_layer = CanvasLayer.new()
	_desktop_boot_layer.name = layer_name
	_desktop_boot_layer.layer = 64
	add_child(_desktop_boot_layer)
	var cover := ColorRect.new()
	cover.color = Color("#10161c")
	_desktop_boot_layer.add_child(cover)
	cover.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	var copy := VBoxContainer.new()
	cover.add_child(copy)
	copy.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	copy.alignment = BoxContainer.ALIGNMENT_CENTER
	copy.add_theme_constant_override("separation",14)
	var title := Label.new()
	title.text = "CRACKSHOT"
	title.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	title.add_theme_font_size_override("font_size",46)
	title.add_theme_color_override("font_color",Color("#e6b781"))
	copy.add_child(title)
	_desktop_boot_status = Label.new()
	_desktop_boot_status.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_desktop_boot_status.add_theme_font_size_override("font_size",20)
	_desktop_boot_status.add_theme_color_override("font_color",Color("#c9d5de"))
	copy.add_child(_desktop_boot_status)

func _startup_stage(stage: String) -> void:
	if is_instance_valid(_desktop_boot_status):
		_desktop_boot_status.text = stage
	_browser_startup(stage)

func _browser_startup(stage: String) -> void:
	if not OS.has_feature("web"):
		return
	print("CRACKSHOT WEB BOOT: ",stage)
	var page := JavaScriptBridge.get_interface("window")
	if page != null:
		page.crackshotStage(stage)

static func meridian_zone_title(zone: int) -> String:
	if zone<0 or zone>=RANGE_NAMES.size():
		return ShipIdentity.CAPS
	if zone in [ARENA.RangeId.TUTORIAL,ARENA.RangeId.PLATES,ARENA.RangeId.ROBOTS]:
		return ShipIdentity.CAPS + " / " + RANGE_NAMES[zone]
	return RANGE_NAMES[zone]

func _sync_zone_view(at:Vector3,next_zone:int) -> void:
	if is_instance_valid(_surface_workshop):
		return
	var outdoor_light: bool = next_zone in [ARENA.RangeId.EXTERIOR,ARENA.RangeId.WORLD,ARENA.RangeId.RACETRACK] and not arena.open_world.command_arena_is_enclosed()
	arena.set_outdoor_view(outdoor_light,true,arena.surface_portal_light_mix(at,next_zone),
		arena.suppress_ramp_reflection_switch(at),at)
	arena.update_carrier_shadow_receiver(at)
	arena.open_world.base.update_exterior_glazing(player.camera.global_position)

func _sync_zone() -> void:
	# The covered galleries now sit below the Basin. Pause and other
	# world synchronizations must not treat them as exterior terrain
	# and keep its height fog after Workshop play resumes.
	if is_instance_valid(_surface_workshop):
		return
	var at: Vector3 = player.global_position
	var next_zone: int = arena.zone_at(at)
	_sync_zone_view(at,next_zone)
	if next_zone == current_range:
		return
	var previous_zone := current_range
	current_range = next_zone
	# The arrival ramp is a pedestrian transition into Meridian.
	# Reuse the ordinary dismount and its existing visual transition.
	if previous_zone==ARENA.RangeId.WORLD and next_zone==ARENA.RangeId.EXTERIOR and playing and capture_confirmed and not dead and player.motorcycle_active:
		player.use_traversal()
	_sync_hub_gear(previous_zone,next_zone)
	var outside := current_range in [ARENA.RangeId.ATRIUM,ARENA.RangeId.EXTERIOR,ARENA.RangeId.WORLD,ARENA.RangeId.RACETRACK]
	_apply_camera_graphics()
	# Better depth precision at long optical ranges; preserve close indoor
	# clearance for the first-person weapon and hands.
	player.camera.near = OUTDOOR_CAMERA_NEAR if outside else INDOOR_CAMERA_NEAR
	_update_score()

func _sync_hub_gear(previous: int,next: int) -> void:
	var in_hub := next in [ARENA.RangeId.ATRIUM,ARENA.RangeId.EXTERIOR]
	var was_hub := previous in [ARENA.RangeId.ATRIUM,ARENA.RangeId.EXTERIOR]
	if in_hub and not was_hub and not player.motorcycle_active and not _hub_gear_override:
		_hub_previous_gear=reward_mode
		_hub_gear_override=true
		_select_reward(&"")
	elif not in_hub and _hub_gear_override:
		_end_hub_polish()
		_hub_gear_override=false
		_select_reward(_hub_previous_gear)

func _tick_training_room_exits(delta: float) -> void:
	if not playing or not capture_confirmed or dead or atlas.visible or wheel_open or gear_wheel.visible or _lift_in_transit() or arsenal.is_melee_active():
		return
	var room := current_range if current_range in TRAINING_ROOMS else -1
	if room!=_last_training_room:
		if _last_training_room>=0:
			_training_exit_timers[_last_training_room] = TRAINING_EXIT_GRACE
		# Returning immediately (including across a doorway threshold) is
		# still the same visit, so don't remove targets in front of the player.
		_training_exit_timers.erase(room)
		_last_training_room = room
	for departed: int in _training_exit_timers.keys():
		var remaining := float(_training_exit_timers[departed])-delta
		if remaining>0.0:
			_training_exit_timers[departed] = remaining
			continue
		_training_exit_timers.erase(departed)
		if departed==ARENA.RangeId.RACETRACK:
			for dummy: CharacterBody3D in arena.zone_enemies(departed):
				dummy.call(&"reset_enemy")
		else:
			arena.reset_zone(departed)

func _tick_tutorial_return(delta: float) -> void:
	var pending: bool = current_range==ARENA.RangeId.TUTORIAL and arena.tutorial_dummies_remaining()>0
	if pending or not playing or not capture_confirmed or dead or not player.active or current_range!=ARENA.RangeId.TUTORIAL \
			or atlas.visible or atlas.travel_loading or wheel_open or gear_wheel.visible or utility_wheel.visible or _lift_in_transit() \
			or arsenal.is_melee_active() or player.motorcycle_active or not player.is_on_floor() \
			or not arena.at_tutorial_return_pad(player.global_position):
		_tutorial_return_elapsed = 0.0
		return
	_tutorial_return_elapsed += delta
	if _tutorial_return_elapsed<TUTORIAL_RETURN_DWELL:
		return
	_tutorial_return_elapsed = 0.0
	# The Atrium is already part of the loaded station. Unlike a remote
	# Atlas destination, this relocation needs neither a map or pointer swap.
	_deploy_base(false)
	fire_release_needed = true
	arsenal.active = false
	_update_score()
	_save_campaign(false)


func _load_rewards() -> void:
	var settings := ConfigFile.new()
	var has_file := settings.load(reward_save_path)==OK
	var legacy := has_file and int(settings.get_value("meta","layout",1))<REWARD_LAYOUT
	for id: StringName in WORLD.COMMANDER_REWARDS:
		var source := id
		# The old unlock follows the commander it was earned from.
		if legacy and id==&"motorcycle":
			source=&"impulse"
		elif legacy and id==&"impulse":
			source=&"motorcycle"
		if bool(settings.get_value("unlock",String(source),false)):
			commander_rewards[id] = true
	# The retired commander no longer gates basic overworld traversal.
	if is_instance_valid(main_fortress):
		commander_rewards[&"motorcycle"] = true
	var defeated := SAVE.as_dictionary(_campaign.get("defeated",{}))
	var recovered := false
	for site: int in [WORLD.LACUNA_SITE,WORLD.GHOSTLIGHT_SITE]:
		var id: StringName = WORLD.COMMANDER_REWARDS[WORLD.FORT_IDS.find(site)]
		if defeated.get("%d:0"%[WORLD.COMMANDER_ID+site],false) and not commander_rewards.has(id):
			commander_rewards[id]=true
			recovered=true
	player.commander_perks = commander_rewards
	if is_instance_valid(arena.open_world.base):
		arena.open_world.base.set_earned_gear_on_display(commander_rewards)
	var last := StringName(settings.get_value("loadout","reward","motorcycle" if is_instance_valid(main_fortress) else ""))
	if last in SELECTABLE_REWARDS and commander_rewards.has(last):
		if _hub_gear_override:
			_hub_previous_gear=last
		else:
			_select_reward(last)
	if legacy or recovered:
		_save_rewards()

func _save_rewards() -> void:
	var settings := ConfigFile.new()
	settings.set_value("meta","layout",REWARD_LAYOUT)
	for id: StringName in commander_rewards:
		settings.set_value("unlock",String(id),true)
	settings.set_value("loadout","reward",String(_hub_previous_gear if _hub_gear_override else reward_mode))
	if settings.save(reward_save_path)==OK:
		_flush_web_save()

func _commander_reward(title: String,id: StringName) -> void:
	var first := not commander_rewards.has(id)
	commander_rewards[id] = true
	player.commander_perks = commander_rewards
	if is_instance_valid(arena.open_world.base):
		arena.open_world.base.set_earned_gear_on_display(commander_rewards)
	if first and id in SELECTABLE_REWARDS:
		if _hub_gear_override:
			_hub_previous_gear=id
		else:
			_select_reward(id)
	_save_rewards()
	_world_message = ("UNLOCKED: " if first else "COMMANDER DOWN / ")+title.to_upper()
	_world_message_time = 5.0
	if first:
		_show_reward_notice(title,id)
	_save_campaign(false)

func _show_reward_notice(title: String,id: StringName) -> void:
	if not is_instance_valid(_reward_notice) or not REWARD_NOTICE_DETAILS.has(id):
		return
	_reward_notice_queue.append({"title": title.to_upper(), "id": id})
	if _reward_notice_time<=0.0:
		_advance_reward_notice()
	_tick_reward_notice(0.0)

func _advance_reward_notice() -> void:
	if _reward_notice_queue.is_empty():
		return
	var next: Dictionary = _reward_notice_queue.pop_front()
	_reward_notice_title.text = "UNLOCKED  /  "+String(next.title)
	_reward_notice_detail.text = REWARD_NOTICE_DETAILS[next.id]
	var appearance: Array = REWARD_NOTICE_MARKS[next.id]
	var accent: Color = appearance[1]
	_reward_notice_mark.text = appearance[0]
	_reward_notice_emblem.set_identity(next.id,accent)
	_reward_notice_mark.add_theme_color_override("font_color",accent)
	_reward_notice_title.add_theme_color_override("font_color",accent)
	_reward_notice.add_theme_stylebox_override("panel",_style(Color("#0b1a25e8"),accent,8))
	_reward_notice_progress.color = accent
	_reward_notice_time = 5.0
	_layout_reward_notice()

func _clear_reward_notices() -> void:
	_reward_notice_time = 0.0
	_reward_notice_queue.clear()
	if is_instance_valid(_reward_notice):
		_reward_notice.hide()

func _layout_reward_notice() -> void:
	if not is_instance_valid(_reward_notice):
		return
	_layout_reward_notice_for(hud.size)

func _layout_reward_notice_for(viewport_size: Vector2) -> void:
	# Keep enough logical width for the emblem and text, then fit the entire toast.
	var width := clampf(viewport_size.x-360.0,190.0,350.0)
	var margin := minf(8.0,viewport_size.y*.05)
	var top := minf(87.0,viewport_size.y*.6)
	for hint: Label in [navigation_title,navigation_hint]:
		if is_instance_valid(hint) and hint.visible:
			top = maxf(top,hint.offset_top+hint.size.y*hint.scale.y+margin)
	var key: Array = [viewport_size,width,top,_reward_notice_title.text,_reward_notice_detail.text]
	if key==_reward_notice_layout_key:
		_update_reward_notice_progress()
		return
	_reward_notice_layout_key = key
	var text_width := maxf(1.0,width-60.0)
	var title_font := _reward_notice_title.get_theme_font("font")
	var detail_font := _reward_notice_detail.get_theme_font("font")
	var title_height := maxf(23.0,title_font.get_multiline_string_size(_reward_notice_title.text,HORIZONTAL_ALIGNMENT_CENTER,text_width,13).y+4.0)
	var detail_height := maxf(19.0,detail_font.get_multiline_string_size(_reward_notice_detail.text,HORIZONTAL_ALIGNMENT_CENTER,text_width,10).y+4.0)
	var height := title_height+detail_height+11.0
	var factor := clampf(minf((viewport_size.x-minf(24.0,viewport_size.x*.12))/width,
		(viewport_size.y-top-margin)/height),.001,1.0)
	_reward_notice.pivot_offset = Vector2(width*.5,0)
	_reward_notice.scale = Vector2.ONE*factor
	_dock(_reward_notice,Vector2(.5,0),Vector2(-width*.5,top),Vector2(width,height))
	_place(_reward_notice_emblem,Vector2(13,6),Vector2(24,18))
	_place(_reward_notice_mark,Vector2(7,24),Vector2(36,height-33))
	_place(_reward_notice_title,Vector2(48,3),Vector2(text_width,title_height))
	_place(_reward_notice_detail,Vector2(48,3+title_height),Vector2(text_width,detail_height))
	_update_reward_notice_progress()

func _update_reward_notice_progress() -> void:
	var extent := _reward_notice.size
	_place(_reward_notice_progress,Vector2(8,extent.y-6),Vector2(maxf(0.0,extent.x-16)*clampf(_reward_notice_time/5.0,0.0,1.0),2))

func _tick_reward_notice(delta: float) -> void:
	if not is_instance_valid(_reward_notice):
		return
	var clear: bool = playing and capture_confirmed and not dead and not atlas.visible and not atlas.travel_loading \
		and not wheel_open and not gear_wheel.visible and not utility_wheel.visible and not _bunk_modal_active() \
		and not is_instance_valid(_surface_workshop) and not (is_instance_valid(_playtest_marker_editor) and _playtest_marker_editor.visible) \
		and not (is_instance_valid(_playtest_marker_hint) and _playtest_marker_hint.visible)
	if clear and _reward_notice_time>0.0:
		_reward_notice_time = maxf(0.0,_reward_notice_time-maxf(0.0,delta))
		if _reward_notice_time<=0.0:
			_advance_reward_notice()
		_layout_reward_notice()
	_reward_notice.visible = clear and _reward_notice_time>0.0

func _select_reward(id: StringName) -> void:
	reward_mode = id
	player.set_traversal_mode(id if id in [&"grapple",&"motorcycle",&"glider"] else &"")
	if arsenal.has_method(&"set_commander_reward"):
		arsenal.call(&"set_commander_reward",id if id in [&"minigun",&"rocket"] else &"")

func _unlocked_gear() -> Array[StringName]:
	var choices: Array[StringName] = [&""]
	for id: StringName in SELECTABLE_REWARDS:
		if commander_rewards.has(id):
			choices.append(id)
	return choices

func _gear_name(id: StringName) -> String:
	var index := WORLD.COMMANDER_REWARDS.find(id)
	return "Hub Cleaning Spray" if index<0 else WORLD.REWARD_NAMES[index]

func _equip_gear(id: StringName) -> void:
	if id==reward_mode:
		return
	if _hub_gear_override and id!=&"":
		_hub_gear_override=false
	_select_reward(id)
	_save_rewards()
	_world_message = "EQUIPPED: "+_gear_name(id).to_upper()
	_world_message_time = 3.0

func _cycle_reward() -> void:
	var choices := _unlocked_gear()
	_equip_gear(choices[posmod(choices.find(reward_mode)+1,choices.size())])

func _can_use_gear_wheel() -> bool:
	return playing and capture_confirmed and not dead and not wheel_open and not atlas.visible and not _lift_in_transit() and not arsenal.is_melee_active() and not arsenal.is_grenade_prepared()

func _begin_gear_press(now_ms: int = -1) -> void:
	if _gear_held_since<0 and not gear_wheel.visible and _can_use_gear_wheel():
		_gear_held_since = Time.get_ticks_msec() if now_ms<0 else now_ms

func _update_gear_hold(now_ms: int = -1) -> void:
	if not gear_wheel.visible and _gear_held_since<0:
		return
	if not _can_use_gear_wheel():
		_close_gear_wheel(false)
		return
	if gear_wheel.visible:
		return
	var now := Time.get_ticks_msec() if now_ms<0 else now_ms
	if now-_gear_held_since<WHEEL_HOLD_MS:
		return
	_gear_held_since = -1
	_gear_choices = _unlocked_gear()
	_gear_index = maxi(0,_gear_choices.find(reward_mode))
	_gear_motion = Vector2.ZERO
	_wheel_pressed_at = -1
	player.clear_pending_mouse_look()
	arsenal.input_suspended = true
	_set_aim(false)
	gear_wheel.show()
	gear_wheel.queue_redraw()

func _release_gear_press(now_ms: int = -1) -> void:
	_update_gear_hold(now_ms)
	if gear_wheel.visible:
		_close_gear_wheel(true)
	elif _gear_held_since>=0:
		_gear_held_since = -1
		_cycle_reward()

func _close_gear_wheel(equip: bool) -> void:
	_gear_held_since = -1
	if not is_instance_valid(gear_wheel) or not gear_wheel.visible:
		return
	var id := _gear_choices[_gear_index]
	gear_wheel.hide()
	_gear_choices.clear()
	_gear_motion = Vector2.ZERO
	arsenal.input_suspended = atlas.visible or wheel_open
	if equip and _can_use_gear_wheel() and (id==&"" or commander_rewards.has(id)):
		_equip_gear(id)
	fire_release_needed = Input.is_action_pressed(&"fire")
	if fire_release_needed:
		arsenal.active = false

func _move_gear_wheel(relative: Vector2) -> bool:
	if utility_wheel.visible:
		utility_wheel.steer(relative)
		return true
	if not gear_wheel.visible or not relative.is_finite():
		return false
	_gear_motion = (_gear_motion+relative).limit_length(160.0)
	if _gear_motion.length_squared()>=22.0*22.0:
		_gear_index = posmod(roundi((_gear_motion.angle()+PI*0.5)/TAU*_gear_choices.size()),_gear_choices.size())
	gear_wheel.queue_redraw()
	return true

func _step_gear_wheel(step: int) -> void:
	_gear_index = posmod(_gear_index+step,_gear_choices.size())
	_gear_motion = Vector2.ZERO
	gear_wheel.queue_redraw()

func _physical(action: StringName, key: Key) -> void:
	if not InputMap.has_action(action):
		InputMap.add_action(action)
	var e := InputEventKey.new()
	e.physical_keycode = key
	InputMap.action_add_event(action, e)

func _install_controls() -> void:
	_physical(&"move_forward", KEY_W)
	_physical(&"move_forward", KEY_UP)
	_physical(&"move_back", KEY_S)
	_physical(&"move_back", KEY_DOWN)
	_physical(&"move_left", KEY_A)
	_physical(&"move_left", KEY_LEFT)
	_physical(&"move_right", KEY_D)
	_physical(&"move_right", KEY_RIGHT)
	_physical(&"sprint", KEY_SHIFT)
	_physical(&"crouch", KEY_CTRL)
	_physical(&"crouch", KEY_C)
	_physical(&"jump", KEY_SPACE)
	_physical(&"reload", KEY_R)
	_physical(&"inspect", KEY_I)
	_physical(&"special", KEY_TAB)
	_physical(&"grenade", KEY_G)
	_physical(&"melee", KEY_F)
	_physical(&"dash", KEY_Q)
	_physical(&"atlas", KEY_M)
	_physical(&"dispatch_relay", KEY_X)
	var interact_button := InputEventJoypadButton.new()
	interact_button.button_index = JOY_BUTTON_X
	InputMap.action_add_event(&"dispatch_relay",interact_button)
	_physical(&"cycle_zoom",KEY_Z)
	_physical(&"field_binoculars",KEY_H)
	_physical(&"reward_cycle",KEY_B)
	_physical(&"reward_use",KEY_V)
	_physical(&"field_utility", KEY_E)
	_physical(&"field_radio_next", KEY_J)
	_physical(&"weapon_1", KEY_1)
	_physical(&"weapon_2", KEY_2)
	_physical(&"weapon_3", KEY_3)
	_physical(&"weapon_4", KEY_4)
	if not InputMap.has_action(&"fire"):
		InputMap.add_action(&"fire")
	var shot := InputEventMouseButton.new()
	shot.button_index = MOUSE_BUTTON_LEFT
	InputMap.action_add_event(&"fire", shot)

	if not InputMap.has_action(&"aim"):
		InputMap.add_action(&"aim")
	var aim_button := InputEventMouseButton.new()
	aim_button.button_index = MOUSE_BUTTON_RIGHT
	InputMap.action_add_event(&"aim", aim_button)

func _workshop_pause_pressed(event: InputEvent) -> bool:
	return (event is InputEventKey and event.pressed and not event.echo and event.physical_keycode==KEY_ESCAPE) \
		or (event is InputEventJoypadButton and event.pressed and event.button_index==JOY_BUTTON_START)

func _loading_report_context() -> String:
	if _workshop_transit:
		return "Workshop Elevator / Loading"
	return "World Entry / Loading" if _world_entry_loading else "Startup / Loading"


func _input(event: InputEvent) -> void:
	if event is InputEventJoypadButton and event.pressed:
		_interaction_joypad = true
	elif (event is InputEventKey or event is InputEventMouseButton) and event.is_pressed():
		_interaction_joypad = false
	if _boot_report_busy:
		if event is InputEventKey and not event.echo:
			if event.physical_keycode==KEY_N:
				if event.pressed:
					_mark_report_screen(_loading_report_context())
				else:
					_screen_report_press = -1
				get_viewport().set_input_as_handled()
			elif event.physical_keycode==KEY_F8 and event.pressed:
				_mark_report_screen(_loading_report_context())
				_open_held_screen_report(_screen_report_generation)
				get_viewport().set_input_as_handled()
		if _workshop_transit and not _workshop_focus_lost:
			# Movement axes are read directly from Input; only the look and
			# walking-touch events may reach the passenger controls.
			if touch_mode and (event is InputEventScreenTouch or event is InputEventScreenDrag):
				return
			if not touch_mode and player.active:
				var captured := Input.mouse_mode==Input.MOUSE_MODE_CAPTURED or DisplayServer.get_name()=="headless"
				if event is InputEventMouseMotion and captured:
					player._apply_mouse_motion(event,OS.has_feature("web"))
				elif event is InputEventMouseButton and event.button_index==MOUSE_BUTTON_LEFT and event.pressed and not captured:
					Input.mouse_mode = Input.MOUSE_MODE_CAPTURED
		if _world_entry_loading or _workshop_transit:
			get_viewport().set_input_as_handled()
		return
	if _handle_report_shortcut(event):
		get_viewport().set_input_as_handled()
		return
	if event.is_action_pressed(&"dispatch_relay") and not event.is_echo():
		var station := _ready_workshop_station()
		if station != null:
			if station == _workshop_top_lift:
				_ride_workshop_down(true)
			else:
				_ride_workshop_up()
			get_viewport().set_input_as_handled()
			return
	if is_instance_valid(_sky_bloom) and _sky_bloom.aiming and playing:
		if event.is_action_pressed(&"ui_cancel") or _workshop_pause_pressed(event):
			_close_sky_bloom()
		elif event.is_action_pressed(&"dispatch_relay") and not event.is_echo():
			_sky_bloom.request(SKY_BLOOM.Action.PLAYER)
		elif event.is_action_pressed(&"fire") and not event.is_echo():
			_sky_bloom.request(SKY_BLOOM.Action.BLOOM)
		elif event is InputEventMouseMotion or event is InputEventScreenDrag:
			return
		elif not event.is_action(&"fire") and not event.is_action(&"dispatch_relay"):
			# Ordinary movement/look stays available to aim or walk away.
			return
		get_viewport().set_input_as_handled()
		return
	if is_instance_valid(_title_report_card) and _title_report_card.is_visible_in_tree():
		if event.is_action_pressed(&"ui_cancel") or _workshop_pause_pressed(event):
			_close_title_report()
			get_viewport().set_input_as_handled()
		return
	if is_instance_valid(_jukebox_card) and _jukebox_card.is_visible_in_tree():
		if event.is_action_pressed(&"ui_cancel") or _workshop_pause_pressed(event):
			_close_jukebox()
			get_viewport().set_input_as_handled()
		return
	if is_instance_valid(_bunk_rest_choice) and _bunk_rest_choice.visible:
		if event.is_action_pressed(&"ui_cancel") or _workshop_pause_pressed(event):
			_end_bunk_rest(true)
			get_viewport().set_input_as_handled()
		return
	if _bunk_entry_phase>=0:
		if event.is_action_pressed(&"ui_cancel") or _workshop_pause_pressed(event):
			_end_bunk_rest(true)
		get_viewport().set_input_as_handled()
		return
	if _bunk_rest_elapsed>=0.0:
		if event.is_action_pressed(&"ui_cancel") or _workshop_pause_pressed(event) \
			or event.is_action_pressed(&"dispatch_relay"):
			_end_bunk_rest(true)
			get_viewport().set_input_as_handled()
		return
	if playing and is_instance_valid(_vr_intro):
		if event.is_action_pressed(&"ui_cancel") or _workshop_pause_pressed(event):
			_pause(false)
			get_viewport().set_input_as_handled()
		elif is_instance_valid(_hanna_boot) and (event is InputEventMouseMotion or event is InputEventScreenDrag):
			get_viewport().set_input_as_handled()
		# Leave Input movement and the player's look handling intact, but
		# bypass the normal campaign equipment/interaction dispatch.
		return
	if event.is_action_released(&"reward_use"):
		_polish_held = false
	if is_instance_valid(_playtest_marker_editor) and _playtest_marker_editor.visible:
		if _playtest_marker_open_key_pending and event is InputEventKey and event.physical_keycode==KEY_N:
			if not event.pressed:
				_playtest_marker_open_key_pending = false
			get_viewport().set_input_as_handled()
			return
		if event is InputEventKey and event.pressed and not event.echo and event.physical_keycode==KEY_ESCAPE:
			_finish_playtest_marker("",true,true)
			get_viewport().set_input_as_handled()
		# Other keys are left to the focused text box, not gameplay.
		return
	if is_instance_valid(_surface_workshop) and playing:
		if _workshop_directory_open():
			if event is InputEventJoypadButton and _workshop_pause_pressed(event):
				_set_workshop_directory(false)
				_pause(false)
				get_viewport().set_input_as_handled()
				return
			if event is InputEventKey and event.pressed and not event.echo:
				if event.physical_keycode in [KEY_ESCAPE,KEY_M]:
					_set_workshop_directory(false)
					get_viewport().set_input_as_handled()
				elif event.physical_keycode>=KEY_0 and event.physical_keycode<=KEY_7:
					_visit_material_bank(int(event.physical_keycode)-KEY_1)
					get_viewport().set_input_as_handled()
			return
		# The galleries have no campaign gear wheel. E/TOOLS directly
		# controls the local radio, and J/SKIP uses the same transport.
		if event.is_action(&"field_utility"):
			if event.is_action_pressed(&"field_utility") and not event.is_echo() and _can_use_workshop_radio():
				_jukebox_ambience = -1
				_utility_radio.toggle_station()
				_update_utility_label()
			get_viewport().set_input_as_handled()
			return
		if _handle_radio_track_input(event):
			get_viewport().set_input_as_handled()
			return
		if event.is_action_pressed(&"atlas") and not event.is_echo() and _materials_workshop():
			_set_workshop_directory(true)
			get_viewport().set_input_as_handled()
			return
		if event.is_action_pressed(&"reward_use") and not event.is_echo() and _surface_workshop.has_method(&"carry_toggle"):
			if capture_confirmed and player.active and not player.is_ladder_climbing and not _binoculars_active:
				_surface_workshop.carry_toggle(player.global_position,player.camera.global_transform)
			get_viewport().set_input_as_handled()
			return
		if _handle_observation_input(event):
			get_viewport().set_input_as_handled()
			return
		if _workshop_pause_pressed(event):
			_pause(false)
			get_viewport().set_input_as_handled()

		return
	if event is InputEventKey and event.pressed and not event.echo and event.physical_keycode==KEY_ESCAPE and is_instance_valid(_playtest_queue_view) and _playtest_queue_view.visible:
		_close_playtest_queue_view()
		get_viewport().set_input_as_handled()
		return
	if event is InputEventKey and event.pressed and not event.echo and event.physical_keycode==KEY_ESCAPE and is_instance_valid(_playtest_stream_clear_card) and _playtest_stream_clear_card.visible:
		_close_playtest_queue_clear()
		get_viewport().set_input_as_handled()
		return
	if event is InputEventKey and event.pressed and not event.echo and event.physical_keycode==KEY_ESCAPE and is_instance_valid(_playtest_stream_card) and _playtest_stream_card.visible:
		_close_playtest_stream()
		get_viewport().set_input_as_handled()
		return
	if event is InputEventKey and event.pressed and not event.echo and event.physical_keycode==KEY_ESCAPE and is_instance_valid(_playtest_card) and _playtest_card.visible:
		_close_playtest()
		get_viewport().set_input_as_handled()
		return
	if event is InputEventKey and event.pressed and not event.echo and event.physical_keycode==KEY_ESCAPE and is_instance_valid(clear_card) and clear_card.visible:
		_close_clear_save()
		get_viewport().set_input_as_handled()
		return
	# Retain the native Escape-to-close behavior of an open choice popup.
	if event is InputEventKey and event.pressed and not event.echo and event.physical_keycode==KEY_ESCAPE and is_instance_valid(graphics_card) and graphics_card.visible:
		for option: OptionButton in graphics_controls.values():
			if option.get_popup().visible:
				option.get_popup().hide()
				get_viewport().set_input_as_handled()
				return
		_close_graphics()
		get_viewport().set_input_as_handled()
		return
	if is_instance_valid(_credits_card) and _credits_card.visible:
		if event.is_action_pressed(&"ui_cancel") or _workshop_pause_pressed(event):
			_close_credits()
			get_viewport().set_input_as_handled()
		return
	if is_instance_valid(_changelog_card) and _changelog_card.visible:
		if event.is_action_pressed(&"ui_cancel"):
			_close_changelog()
			get_viewport().set_input_as_handled()
		elif event.is_action_pressed(&"ui_up",true) or event.is_action_pressed(&"ui_down",true):
			_changelog_scroll.scroll_vertical += -60 if event.is_action_pressed(&"ui_up",true) else 60
			get_viewport().set_input_as_handled()
		elif event is InputEventKey and event.pressed and event.physical_keycode in [KEY_PAGEUP,KEY_PAGEDOWN,KEY_HOME,KEY_END]:
			var key: int = event.physical_keycode
			if key in [KEY_HOME,KEY_END]:
				_changelog_scroll.scroll_vertical = 0 if key==KEY_HOME else int(_changelog_scroll.get_v_scroll_bar().max_value)
			else:
				_changelog_scroll.scroll_vertical += int(_changelog_scroll.size.y)*(1 if key==KEY_PAGEDOWN else -1)
			get_viewport().set_input_as_handled()
		# Tab and controller left/right still move focus between the
		# scroll area and Back without affecting the paused game.
		return
	# Handle Escape before a focused slider can consume it as ui_cancel.
	if event is InputEventKey and event.pressed and not event.echo and event.physical_keycode==KEY_ESCAPE and is_instance_valid(options_card) and options_card.visible:
		_close_options()
		get_viewport().set_input_as_handled()
		return
	if is_instance_valid(_surface_workshop) and not playing and menu_card.is_visible_in_tree() and _workshop_pause_pressed(event):
		_start(false)
		get_viewport().set_input_as_handled()
		return
	if not playing or not capture_confirmed:
		return
	if _lift_in_transit() and event.is_pressed() and (event.is_action(&"reward_use") or event.is_action(&"dispatch_relay")):
		get_viewport().set_input_as_handled()
		return
	if atlas.travel_loading:
		get_viewport().set_input_as_handled()
		return
	if event.is_action(&"field_utility"):
		if player.motorcycle_active:
			if event.is_action_pressed(&"field_utility") and not event.is_echo() and _can_use_radio_controls():
				_jukebox_ambience=-1
				_utility_radio.toggle_station()
				_update_utility_label()
		elif event.is_action_pressed(&"field_utility") and not event.is_echo():
			_begin_utility_press()
		elif event.is_action_released(&"field_utility"):
			_release_utility_press()
		get_viewport().set_input_as_handled()
		return
	if utility_wheel.visible:
		if touch_mode and (event is InputEventScreenTouch or event is InputEventScreenDrag):
			return
		if event is InputEventMouseMotion:
			utility_wheel.steer(event.relative)
		elif event is InputEventMouseButton and event.pressed:
			if event.button_index==MOUSE_BUTTON_WHEEL_UP:
				utility_wheel.step(-1)
			elif event.button_index==MOUSE_BUTTON_WHEEL_DOWN:
				utility_wheel.step(1)
		elif event is InputEventKey and event.pressed and not event.echo:
			match event.physical_keycode:
				KEY_A,KEY_LEFT: utility_wheel.choose(Utility.FLASHLIGHT)
				KEY_D,KEY_RIGHT: utility_wheel.choose(Utility.BINOCULARS)
				KEY_W,KEY_UP: utility_wheel.choose(Utility.RADIO)
				KEY_ESCAPE: _close_utility(false)
		get_viewport().set_input_as_handled()
		return
	if _handle_radio_track_input(event):
		get_viewport().set_input_as_handled()
		return
	if event.is_action(&"reward_cycle"):
		if event.is_action_pressed(&"reward_cycle") and not event.is_echo():
			_begin_gear_press()
		elif event.is_action_released(&"reward_cycle"):
			_release_gear_press()
		get_viewport().set_input_as_handled()
		return
	if gear_wheel.visible:
		if touch_mode and (event is InputEventScreenTouch or event is InputEventScreenDrag):
			return
		if event is InputEventMouseMotion:
			_move_gear_wheel(event.relative)
		elif event is InputEventMouseButton and event.pressed:
			if event.button_index==MOUSE_BUTTON_WHEEL_UP:
				_step_gear_wheel(-1)
			elif event.button_index==MOUSE_BUTTON_WHEEL_DOWN:
				_step_gear_wheel(1)
		elif event is InputEventKey and event.pressed and not event.echo:
			match event.physical_keycode:
				KEY_LEFT,KEY_UP: _step_gear_wheel(-1)
				KEY_RIGHT,KEY_DOWN: _step_gear_wheel(1)
				KEY_ESCAPE: _close_gear_wheel(false)
		get_viewport().set_input_as_handled()
		return
	if _handle_observation_input(event):
		get_viewport().set_input_as_handled()
		return
	if _binoculars_active and event.is_pressed() and not event.is_echo():
		for action: StringName in [&"fire",&"aim",&"reload",&"inspect",&"special",&"grenade",&"melee",&"weapon_1",&"weapon_2",&"weapon_3",&"weapon_4",&"reward_use",&"dispatch_relay"]:
			if event.is_action(action):
				_set_binoculars(false)
				break
		if event is InputEventMouseButton and event.button_index==MOUSE_BUTTON_MIDDLE:
			_set_binoculars(false)

	if not player.motorcycle_active and _control_toggles[&"aim"] and event.is_action_pressed(&"aim") and not event.is_echo() and not wheel_open and not atlas.visible:
		_aim_latched = not _aim_latched
		get_viewport().set_input_as_handled()
		return
	if event.is_action_pressed(&"cycle_zoom") and not event.is_echo() and arsenal.slot==3 and not wheel_open and not atlas.visible and not player.motorcycle_active:
		_step_rifle_zoom(1)
		get_viewport().set_input_as_handled()
		return
	if event.is_action_pressed(&"atlas") and not event.is_echo():
		if not wheel_open and not arsenal.is_melee_active():
			_set_atlas_open(not atlas.visible)
		get_viewport().set_input_as_handled()
		return
	if atlas.visible:
		if touch_mode and event is InputEventMouse:
			# Let the map receive true screen positions through normal GUI dispatch.
			return
		if event is InputEventKey and event.pressed and event.physical_keycode==KEY_ESCAPE:
			_set_atlas_open(false)
		else:
			atlas.handle_atlas_input(event)
			var pointing: bool = event is InputEventMouseMotion or (event is InputEventKey and event.pressed
				and not event.echo and event.physical_keycode in [KEY_LEFT,KEY_UP,KEY_RIGHT,KEY_DOWN])
			if current_range==ARENA.RangeId.TUTORIAL and pointing and atlas.has_practice_waypoint_focus():
				arena.record_port_atlas_practice(player.global_position,false,playing and capture_confirmed and not dead)
		if event is InputEventMouse or event is InputEventKey:
			get_viewport().set_input_as_handled()
		return
	if event.is_action_pressed(&"reward_use") and not event.is_echo() and not wheel_open and not atlas.visible:
		if arena.open_world.command_arena_active() and reward_mode in [&"motorcycle",&"glider"]:
			get_viewport().set_input_as_handled()
			return
		if reward_mode==&"" and not player.motorcycle_active:
			_polish_held = true
			get_viewport().set_input_as_handled()
			return
		if current_range==ARENA.RangeId.WORLD or player.motorcycle_active or (current_range==ARENA.RangeId.RACETRACK and reward_mode==&"motorcycle"):
			# A bike is not mountable on a docked or moving Skyway car.
			# Dismount remains available, and the lift call also dismounts.
			if player.motorcycle_active or (not _at_lift_station() and not _lift_in_transit()):
				player.use_traversal()
			get_viewport().set_input_as_handled()
			return
	if event.is_action(&"dispatch_relay"):
		if event.is_action_pressed(&"dispatch_relay") and not event.is_echo() and not atlas.visible and not wheel_open:
			if _use_main_fortress():
				get_viewport().set_input_as_handled()
				return
			if current_range==ARENA.RangeId.TUTORIAL and player.active and not dead and not arsenal.is_melee_active() \
					and arena.use_port_tutorial_relay(player.global_position,-player.camera.global_basis.z):
				_lift_poll = 0.0
				_tick_lift_hint(0.0)
				get_viewport().set_input_as_handled()
				return
			if _open_sky_bloom():
				get_viewport().set_input_as_handled()
				return
			if _can_use_jukebox():
				_open_jukebox()
				get_viewport().set_input_as_handled()
				return
			if _can_use_crew_bunk():
				_begin_bunk_rest()
				get_viewport().set_input_as_handled()
				return
			if _at_lift_station() and arena.open_world.base.call_racetrack_lift(player):
				_prepare_relocation()
				get_viewport().set_input_as_handled()
				return
			if current_range==ARENA.RangeId.WORLD and not arsenal.is_melee_active() and waypoint_towers.start_terminal(player):
				get_viewport().set_input_as_handled()
				return
			if current_range==ARENA.RangeId.WORLD and not arsenal.is_melee_active() and waypoint_towers.use_ghost_hoist(player):
				_prepare_relocation()
				get_viewport().set_input_as_handled()
				return
			if current_range==ARENA.RangeId.WORLD and _use_command_lift():
				get_viewport().set_input_as_handled()
				return
			if _talk_to_frontier_citizen():
				get_viewport().set_input_as_handled()
				return
			if current_range==ARENA.RangeId.WORLD and arena.open_world.try_survey(player.global_position):
				atlas.refresh_completed_surveys()
				_world_message = "DISPATCH RELAY ONLINE"
				_world_message_time = 3.0
				_update_score()
				_save_campaign(false)
		get_viewport().set_input_as_handled()
		return
	if event.is_action(&"special"):
		get_viewport().set_input_as_handled()
		return
	if event is InputEventMouseButton:
		match event.button_index:
			MOUSE_BUTTON_MIDDLE:
				if event.pressed:
					_begin_wheel_press()
				else:
					_release_wheel_press()
				get_viewport().set_input_as_handled()
			MOUSE_BUTTON_WHEEL_UP, MOUSE_BUTTON_WHEEL_DOWN:
				if event.pressed and _can_use_wheel():
					var step := 1 if event.button_index == MOUSE_BUTTON_WHEEL_DOWN else -1
					if wheel_open:
						wheel_slot = posmod(wheel_slot + step, SLOT_LABELS.size())
						wheel_motion = Vector2.ZERO
					elif arsenal.slot==3 and _wants_aim() and not player.is_sprinting:
						_step_rifle_zoom(-step)
					else:
						arsenal.cycle_weapon(step)
				get_viewport().set_input_as_handled()
	elif event is InputEventMouseMotion and wheel_open:
		_move_weapon_wheel(event.relative)
		get_viewport().set_input_as_handled()

func _can_use_wheel() -> bool:
	return playing and capture_confirmed and not dead and arsenal.active and not player.motorcycle_active \
		and not player.is_ladder_climbing and not player.is_relay_ladder_exiting() and not player.is_wall_climbing \
		and not player.is_mantling and not player.is_swimming and not atlas.visible and not atlas.travel_loading \
		and not gear_wheel.visible and not utility_wheel.visible and not _bunk_modal_active() \
		and not _lift_in_transit() and not arsenal.is_melee_active() and not arsenal.is_grenade_prepared()

func _begin_wheel_press(now_ms: int = -1) -> void:
	if _wheel_pressed_at<0 and not wheel_open and _can_use_wheel():
		_wheel_pressed_at = Time.get_ticks_msec() if now_ms<0 else now_ms

func _update_wheel_hold(now_ms: int = -1) -> void:
	if wheel_open:
		if not _can_use_wheel():
			_close_weapon_wheel(false)
		return
	if _wheel_pressed_at<0:
		return
	if not _can_use_wheel():
		_wheel_pressed_at = -1
		return
	var now := Time.get_ticks_msec() if now_ms<0 else now_ms
	if now-_wheel_pressed_at>=WHEEL_HOLD_MS:
		_wheel_pressed_at = -1
		_open_weapon_wheel()

func _release_wheel_press(now_ms: int = -1) -> void:
	_update_wheel_hold(now_ms)
	if wheel_open:
		_close_weapon_wheel(true)
	elif _wheel_pressed_at>=0:
		_wheel_pressed_at = -1
		arsenal.swap_last_weapon()

func _restore_wheel_time() -> void:
	if _wheel_owns_time:
		Engine.time_scale = _wheel_previous_time
		if is_instance_valid(_utility_radio):
			_utility_radio.pitch_scale = _wheel_radio_previous_pitch
		_wheel_owns_time = false

func _open_weapon_wheel() -> void:
	if wheel_open or not _can_use_wheel():
		return
	_wheel_previous_time = Engine.time_scale
	_wheel_owns_time = true
	Engine.time_scale = _wheel_previous_time*WHEEL_TIME_FACTOR
	if is_instance_valid(_utility_radio):
		_wheel_radio_previous_pitch = _utility_radio.pitch_scale
		_utility_radio.pitch_scale = _wheel_radio_previous_pitch*WHEEL_TIME_FACTOR
	_wheel_reveal = 0.0
	wheel_open = true
	player.clear_pending_mouse_look()
	wheel_slot = arsenal.slot
	wheel_motion = Vector2.ZERO
	arsenal.input_suspended = true
	_set_aim(false)
	wheel_overlay.show()
	wheel_overlay.queue_redraw()

func _move_weapon_wheel(relative: Vector2) -> void:
	if not relative.is_finite():
		return
	wheel_motion = (wheel_motion + relative).limit_length(142.0)
	if wheel_motion.length_squared() >= 18.0 * 18.0:
		wheel_slot = posmod(roundi((wheel_motion.angle() + PI * 0.5) / (PI * 0.5)), SLOT_LABELS.size())
	wheel_overlay.queue_redraw()

func _close_weapon_wheel(equip: bool) -> void:
	_wheel_pressed_at = -1
	_restore_wheel_time()
	if not wheel_open:
		return
	if equip and _can_use_wheel():
		arsenal.select_weapon(wheel_slot)
		fire_release_needed = Input.is_action_pressed(&"fire")
		if fire_release_needed:
			arsenal.active = false
	wheel_open = false
	wheel_motion = Vector2.ZERO
	wheel_overlay.hide()
	arsenal.input_suspended = atlas.visible or gear_wheel.visible or utility_wheel.visible or _bunk_modal_active()

func _exit_tree() -> void:
	_restore_wheel_time()
	if _high_noon_active:
		RenderingServer.global_shader_parameter_set(&"crackshot_high_noon",false)

func _step_rifle_zoom(direction: int) -> void:
	rifle_zoom_index = posmod(rifle_zoom_index+direction,RIFLE_ZOOM.size())
	if aimed:
		_set_aim(true)

func _rifle_fov() -> float:
	return rad_to_deg(2.0*atan(tan(deg_to_rad(player.base_fov*0.5))/float(RIFLE_ZOOM[rifle_zoom_index])))

func _paint_boss_bar() -> void:
	var commander: CharacterBody3D = arena.open_world.commander_in_combat(player.global_position)
	if not playing or not current_range in [ARENA.RangeId.WORLD,ARENA.RangeId.EXTERIOR] or not is_instance_valid(commander) or not commander.call(&"commander_engaged") or atlas.visible:
		boss_panel.hide()
		return
	boss_panel.show()
	boss_title.text = "%s      %d / %d" % [commander.commander_title,ceili(commander.health),ceili(commander.max_health)]
	boss_ability.text = commander.commander_ability if String(commander.commander_telegraph).is_empty() else commander.commander_telegraph
	boss_health.max_value = commander.max_health
	boss_health.value = commander.health
	if commander.commander_color!=_boss_ink:
		_boss_ink = commander.commander_color
		boss_title.modulate = _boss_ink.lightened(0.22)
		boss_health.add_theme_stylebox_override("fill",_style(_boss_ink,Color.TRANSPARENT,2))

func _can_use_utility() -> bool:
	return _can_use_gear_wheel() and not gear_wheel.visible and not atlas.travel_loading \
		and player.active and not player.motorcycle_active and not is_instance_valid(_surface_workshop)

func _can_use_workshop_radio() -> bool:
	return is_instance_valid(_surface_workshop) and playing and capture_confirmed and not dead and player.active \
		and not _workshop_directory_open() and not atlas.travel_loading and not (_playtest_marker_editor and _playtest_marker_editor.visible)

func _can_use_radio_controls() -> bool:
	var mounted: bool = player.motorcycle_active and _can_use_gear_wheel() and player.active and not gear_wheel.visible and not atlas.travel_loading
	return (_can_use_utility() or _can_use_workshop_radio() or mounted) and not utility_wheel.visible \
		and _bunk_rest_elapsed<0.0 and not (_playtest_marker_editor and _playtest_marker_editor.visible)

func _can_skip_field_radio() -> bool:
	return _can_use_radio_controls() and _utility_radio.can_skip()

func _cancel_radio_taps() -> void:
	_radio_down_at=-1
	_radio_tap_deadline=-1
	_radio_tap_track=-1
	_radio_second_tap=false

func _handle_radio_track_input(event: InputEvent) -> bool:
	if not event.is_action(&"field_radio_next"):
		return false
	if event.is_echo():
		return true
	# Touch and controller actions retain their existing one-tap behavior.
	if not event is InputEventKey:
		if event.is_pressed() and _can_skip_field_radio():
			_cancel_radio_taps()
			_utility_radio.skip_track()
		return true
	var now:=Time.get_ticks_msec()
	_update_radio_hold(now)
	if event.is_pressed():
		if _can_use_radio_controls() and _radio_down_at<0:
			_radio_down_at=now
			_radio_second_tap=_radio_tap_deadline>=now and _radio_tap_track==_utility_radio.track_index
			_radio_tap_deadline=-1
	else:
		if _radio_down_at>=0:
			_radio_down_at=-1
			if _can_skip_field_radio():
				if _radio_second_tap and _radio_tap_track==_utility_radio.track_index:
					_utility_radio.restart_track()
					_cancel_radio_taps()
				else:
					_radio_tap_track=_utility_radio.track_index
					_radio_tap_deadline=now+RADIO_DOUBLE_TAP_MS
			else:
				_cancel_radio_taps()
			_radio_second_tap=false
	return true

func _update_radio_hold(now_ms: int = -1) -> void:
	if _radio_down_at<0 and _radio_tap_deadline<0:
		return
	if not _can_use_radio_controls():
		_cancel_radio_taps()
		return
	var now := Time.get_ticks_msec() if now_ms<0 else now_ms
	if _radio_down_at>=0:
		if now-_radio_down_at>=WHEEL_HOLD_MS:
			_cancel_radio_taps()
			_show_radio_picker()
		return
	if _radio_tap_deadline>=0:
		if not _can_skip_field_radio() or _radio_tap_track!=_utility_radio.track_index:
			_cancel_radio_taps()
		elif now>=_radio_tap_deadline:
			_cancel_radio_taps()
			_utility_radio.skip_track()

func _begin_utility_press(now_ms: int = -1) -> void:
	if _utility_down_at<0 and not utility_wheel.visible and _can_use_utility():
		_utility_down_at = Time.get_ticks_msec() if now_ms<0 else now_ms

func _update_utility_hold(now_ms: int = -1) -> void:
	if _utility_down_at<0 and not utility_wheel.visible:
		return
	if not _can_use_utility():
		_close_utility(false)
		return
	if utility_wheel.visible:
		return
	var now := Time.get_ticks_msec() if now_ms<0 else now_ms
	if now-_utility_down_at<WHEEL_HOLD_MS:
		return
	_utility_down_at = -1
	_set_binoculars(false)
	_gear_held_since = -1
	_wheel_pressed_at = -1
	player.clear_pending_mouse_look()
	arsenal.input_suspended = true
	_set_aim(false)
	utility_wheel.begin(_utility_selected)

func _release_utility_press(now_ms: int = -1) -> void:
	_update_utility_hold(now_ms)
	if utility_wheel.visible:
		_close_utility(true)
	elif _utility_down_at>=0:
		_utility_down_at = -1
		_use_selected_utility()

func _close_utility(equip: bool) -> void:
	_utility_down_at = -1
	if not is_instance_valid(utility_wheel) or not utility_wheel.visible:
		return
	if equip and _can_use_utility():
		if _utility_selected!=utility_wheel.selection:
			if _utility_selected==Utility.RADIO:
				_utility_radio.stop_station()
			_utility_light.hide()
		if _utility_selected!=utility_wheel.selection:
			_utility_selected = utility_wheel.selection
			_save_settings()
		_update_utility_label()
	utility_wheel.hide()
	arsenal.input_suspended = atlas.visible or wheel_open or gear_wheel.visible
	fire_release_needed = Input.is_action_pressed(&"fire")
	if fire_release_needed:
		arsenal.active = false

func _use_selected_utility() -> void:
	if not _can_use_utility():
		return
	match _utility_selected:
		Utility.BINOCULARS:
			_toggle_binoculars()
		Utility.RADIO:
			_utility_radio.toggle_station()
		_:
			_set_binoculars(false)
			_utility_light.visible = not _utility_light.visible
	_update_utility_label()

func _update_utility_label() -> void:
	var in_workshop := is_instance_valid(_surface_workshop)
	var selection: int = Utility.RADIO if in_workshop else _utility_selected
	var title: String = Utility.TITLES[selection]
	var caption := ("%s %s" % ["RADIO" if touch_mode and in_workshop else ("KIT" if touch_mode else "E"),"" if touch_mode and in_workshop else title]).strip_edges()
	if utility_label.text!=caption:
		utility_label.text=caption
	var enabled: bool
	match selection:
		Utility.BINOCULARS: enabled = _binoculars_active
		Utility.RADIO: enabled = _utility_radio.tuned and not _utility_radio.manually_paused
		_: enabled = _utility_light.visible
	utility_label.modulate = AQUA if enabled else MUTED
	if is_instance_valid(radio_status_label):
		var status: String = _utility_radio.status_text()
		if not status.is_empty() and not touch_mode and _utility_radio.can_skip():
			status = "J SKIP / DOUBLE J RESTART / HOLD J CHOOSE  •  "+status
		_set_radio_status_text(status)

func _set_radio_status_text(status: String) -> bool:
	radio_status_label.visible = not status.is_empty()
	if radio_status_label.text==status:
		return false
	radio_status_label.text=status
	_layout_radio_status()
	return true

func _layout_radio_status() -> void:
	_layout_radio_status_for(get_viewport().get_visible_rect().size)

func _layout_atlas_for(visible_size: Vector2) -> void:
	if not is_instance_valid(atlas):
		return
	# Keep the atlas drawing and hit testing on the same logical canvas.
	# Very short windows previously suppressed the entire atlas draw.
	var prior_size: Vector2 = atlas.size
	atlas.scale = Vector2.ONE
	if visible_size.x<320.0 or visible_size.y<320.0:
		var logical := Vector2(640,480)
		var factor := clampf(minf(visible_size.x/logical.x,visible_size.y/logical.y),.001,1.0)
		_dock(atlas,Vector2(.5,.5),-logical*.5,logical)
		atlas.pivot_offset = logical*.5
		atlas.scale = Vector2.ONE*factor
	else:
		atlas.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
		atlas.pivot_offset = Vector2.ZERO
	atlas._restore_cursor_after_layout(prior_size)
	atlas.queue_redraw()

func _layout_atlas() -> void:
	_layout_atlas_for(get_viewport().get_visible_rect().size)

func _layout_minimap_for(visible_size: Vector2,mobile: bool) -> void:
	if not is_instance_valid(minimap):
		return
	var diameter := 112.0 if mobile else 160.0
	var side := minf(16.0 if mobile else 20.0,visible_size.x*.08)
	var top := minf(46.0,visible_size.y*.24) if mobile else minf(19.0,visible_size.y*.08)
	var factor := clampf(minf(visible_size.x*.38/diameter,
		(visible_size.y*.5-top)/diameter),.001,1.0)
	if is_instance_valid(boss_panel) and boss_panel.visible:
		var boss_width := boss_panel.size.x*boss_panel.scale.x
		var boss_left := (visible_size.x-boss_width)*.5
		var map_left := side if mobile else visible_size.x-side-diameter*factor
		var boss_bottom := boss_panel.offset_top+boss_panel.size.y*boss_panel.scale.y
		if top<boss_bottom and map_left<boss_left+boss_width and map_left+diameter*factor>boss_left:
			top = boss_bottom+minf(4.0,visible_size.y*.025)
			factor = minf(factor,clampf((visible_size.y*.5-top)/diameter,.001,1.0))
	var extent := Vector2.ONE*diameter
	if mobile:
		_dock(minimap,Vector2.ZERO,Vector2(side,top),extent)
		minimap.pivot_offset = Vector2.ZERO
	else:
		_dock(minimap,Vector2(1,0),Vector2(-diameter-side,top),extent)
		minimap.pivot_offset = Vector2(diameter,0)
	minimap.scale = Vector2.ONE*factor

func _layout_minimap() -> void:
	_layout_minimap_for(get_viewport().get_visible_rect().size,touch_mode)

func _layout_top_status_panel_for(visible_size: Vector2) -> void:
	if not is_instance_valid(boss_panel):
		return
	const EXTENT := Vector2(504,67)
	var margin := minf(16.0,minf(visible_size.x*.08,visible_size.y*.08))
	var factor := clampf(minf((visible_size.x-2.0*margin)/EXTENT.x,
		(visible_size.y*.4-margin)/EXTENT.y),.001,1.0)
	_dock(boss_panel,Vector2(.5,0),Vector2(-EXTENT.x*.5,margin),EXTENT)
	boss_panel.pivot_offset = Vector2(boss_panel.size.x*.5,0)
	boss_panel.scale = Vector2.ONE*factor

func _layout_top_status_panel() -> void:
	var visible_size := get_viewport().get_visible_rect().size
	_layout_top_status_panel_for(visible_size)
	if is_instance_valid(navigation_title):
		_layout_navigation_for(visible_size)
	_layout_minimap_for(visible_size,touch_mode)

func _layout_field_status_panel_for(visible_size: Vector2) -> float:
	var panel := hud.get_node_or_null("WeaponPanel") as Panel
	if not is_instance_valid(panel):
		return minf(92.0,visible_size.y*.5)
	const EXTENT := Vector2(254,71)
	var margin := minf(19.0,minf(visible_size.x*.08,visible_size.y*.08))
	var factor := clampf(minf((visible_size.x-2.0*margin)/EXTENT.x,
		(visible_size.y*.45-margin)/EXTENT.y),.001,1.0)
	_dock(panel,Vector2(0,1),Vector2(margin,-margin-EXTENT.y),EXTENT)
	panel.pivot_offset = Vector2(0,panel.size.y)
	panel.scale = Vector2.ONE*factor
	return margin+panel.size.y*factor+minf(2.0,visible_size.y*.02)

func _layout_radio_status_for(visible_size: Vector2) -> void:
	var bottom := _layout_field_status_panel_for(visible_size)
	var side := minf(20.0,visible_size.x*.1)
	var available_width := maxf(1.0,visible_size.x-2.0*side)
	var width := minf(254.0,maxf(160.0,available_width))
	var font := radio_status_label.get_theme_font("font")
	var point_size := radio_status_label.get_theme_font_size("font_size")
	var height := maxf(18.0,ceilf(font.get_multiline_string_size(
		radio_status_label.text,HORIZONTAL_ALIGNMENT_LEFT,width,point_size).y)+2.0)
	# Fit around the bottom-left pivot, preserving the full wrapped text.
	# Reserve the actual scaled status panel height, not a fixed desktop margin.
	var top := minf(8.0,visible_size.y*.05)
	var factor := clampf(minf(available_width/width,(visible_size.y-bottom-top)/height),.001,1.0)
	_dock(radio_status_label,Vector2(0,1),Vector2(side,-bottom-height),Vector2(width,height))
	radio_status_label.pivot_offset = Vector2(0,radio_status_label.size.y)
	radio_status_label.scale = Vector2.ONE*factor

func _layout_windows_update_notice_for(label: Label,visible_size: Vector2) -> void:
	# A short, fixed notification can keep one measured logical line.
	# Avoid the transient wrapped minimum height of a newly created Label.
	label.autowrap_mode = TextServer.AUTOWRAP_OFF
	label.scale = Vector2.ONE
	var font := label.get_theme_font("font")
	var point_size := label.get_theme_font_size("font_size")
	var width := maxf(400.0,ceilf(font.get_string_size(label.text,HORIZONTAL_ALIGNMENT_CENTER,-1,point_size).x)+8.0)
	var height := maxf(28.0,ceilf(font.get_height(point_size))+4.0)
	var side := minf(12.0,visible_size.x*.1)
	var bottom := minf(181.0,visible_size.y*.5)
	var top := minf(8.0,visible_size.y*.05)
	_dock(label,Vector2(.5,1),Vector2(-width*.5,-bottom-height),Vector2(width,height))
	label.size = Vector2(width,height)
	var extent := label.size
	var parent_size := label.get_parent_area_size()
	label.position = Vector2(parent_size.x*.5-extent.x*.5,parent_size.y-bottom-extent.y)
	label.pivot_offset = Vector2(extent.x*.5,extent.y)
	var factor := clampf(minf((visible_size.x-2.0*side)/extent.x,
		(visible_size.y-bottom-top)/extent.y),.001,1.0)
	label.scale = Vector2.ONE*factor

func _stop_utility() -> void:
	_cancel_radio_taps()
	_close_utility(false)
	_utility_light.hide()
	_set_binoculars(false)
	_update_utility_label()

# Called after modal handling; a room directory or recorder text field
# must consume its input without sending keys/wheel clicks to the lens.
func _handle_observation_input(event: InputEvent) -> bool:
	if event.is_action_pressed(&"field_binoculars") and not event.is_echo():
		_toggle_binoculars()
		return true
	if not _binoculars_active:
		return false
	if event is InputEventMouseButton and event.button_index in [MOUSE_BUTTON_WHEEL_UP,MOUSE_BUTTON_WHEEL_DOWN]:
		if event.pressed:
			_step_observation_zoom(1 if event.button_index==MOUSE_BUTTON_WHEEL_UP else -1)
		return true
	if event is InputEventMouseButton and event.button_index in [MOUSE_BUTTON_LEFT,MOUSE_BUTTON_RIGHT]:
		if event.pressed:
			_step_observation_zoom(1 if event.button_index==MOUSE_BUTTON_LEFT else -1)
		return true
	if event.is_action_pressed(&"cycle_zoom") and not event.is_echo():
		_cycle_observation_zoom()
		return true
	return false

func _can_use_binoculars() -> bool:
	var local := is_instance_valid(_surface_workshop)
	return playing and capture_confirmed and not dead and player.active \
		and (arsenal.active or local) and not _workshop_directory_open() \
		and not atlas.visible and not atlas.travel_loading and not wheel_open and not gear_wheel.visible and not utility_wheel.visible \
		and not player.motorcycle_active and not player.is_ladder_climbing and not player.is_wall_climbing \
		and not player.is_mantling and not player.is_swimming and not player.is_sprinting and not _lift_in_transit() \
		and not arsenal.is_melee_active() and not arsenal.is_grenade_prepared() and not arsenal.is_super_handling()

func _toggle_binoculars() -> void:
	if not _binoculars_active and _can_use_binoculars():
		if not is_instance_valid(_surface_workshop):
			_utility_light.hide()
			if _utility_selected!=Utility.BINOCULARS:
				_utility_selected = Utility.BINOCULARS
				_save_settings()
		_set_binoculars(true)
	else:
		_set_binoculars(false)
	_update_utility_label()

func _cycle_observation_zoom() -> void:
	if _binoculars_active:
		_step_observation_zoom(1,true)
	elif touch_mode and not is_instance_valid(_surface_workshop) and arsenal.slot==3 and not player.motorcycle_active:
		_step_rifle_zoom(1)

func _step_observation_zoom(direction: int, wrap: bool = false) -> void:
	if not _binoculars_active:
		return
	var workshop := is_instance_valid(_surface_workshop)
	var count := Binoculars.steps(workshop).size()
	var next_step := (_workshop_optics_step if workshop else _binoculars_step)+direction
	next_step = posmod(next_step,count) if wrap else clampi(next_step,0,count-1)
	if workshop:
		_workshop_optics_step = next_step
	else:
		var changed := _binoculars_step!=next_step
		_binoculars_step = next_step
		if changed and playing and capture_confirmed and not dead and current_range==ARENA.RangeId.TUTORIAL:
			arena.record_port_field_practice(player.global_position,ARENA.TUTORIAL_OPTICS_ZOOM)
	_set_aim(false)
	crosshair.queue_redraw()

func _set_binoculars(enabled: bool) -> void:
	if _binoculars_active==enabled:
		return
	_binoculars_active = enabled
	_binoculars_slot = arsenal.slot if enabled else -1
	arsenal.observing = enabled
	_aim_latched = false
	_set_aim(false)
	if is_instance_valid(crosshair):
		crosshair.queue_redraw()
	if is_instance_valid(touch_controls):
		touch_controls.refresh_optics()
	_update_utility_label()

func _tick_binoculars() -> void:
	if not _binoculars_active:
		return
	if not _can_use_binoculars() or _binoculars_slot!=arsenal.slot:
		_set_binoculars(false)
		return
	if touch_mode and not is_instance_valid(_surface_workshop):
		for action: StringName in [&"fire",&"aim",&"reload",&"special",&"grenade",&"melee",&"weapon_1",&"weapon_2",&"weapon_3",&"weapon_4",&"reward_use",&"dispatch_relay"]:
			if Input.is_action_pressed(action):
				_set_binoculars(false)
				return


func _wants_aim() -> bool:
	return _aim_latched if _control_toggles[&"aim"] else Input.is_action_pressed(&"aim")

func _set_aim(value: bool) -> void:
	value = value and not _binoculars_active
	aimed = value
	arsenal.aiming = value
	player.observation_fov = _binoculars_active
	if _binoculars_active:
		var local := is_instance_valid(_surface_workshop)
		player.aim_fov = Binoculars.fov(player.base_fov,_workshop_optics_step if local else _binoculars_step,local)
	elif value:
		player.aim_fov = _rifle_fov() if arsenal.slot==3 else AIM_FOV[arsenal.slot]
	else:
		player.aim_fov = 0.0

func _update_scope_depth_precision() -> void:
	var camera: Camera3D = player.camera
	var outdoors := current_range in [ARENA.RangeId.ATRIUM,ARENA.RangeId.EXTERIOR,ARENA.RangeId.WORLD,ARENA.RangeId.RACETRACK]
	var clip := OUTDOOR_CAMERA_NEAR if outdoors else INDOOR_CAMERA_NEAR
	if aimed and arsenal.slot==3 and camera.far>4000.0 and camera.fov<22.0 \
			and current_range in [ARENA.RangeId.WORLD,ARENA.RangeId.EXTERIOR]:
		# Compatibility's extended horizon loses depth precision in a long
		# scope: adjacent distant rock faces show a false hairline. Move only
		# this narrow lens's near plane, and only with a clear eye volume so
		# a close wall, actor or moving gate cannot be clipped away.
		if _scope_near_query==null:
			var eye := SphereShape3D.new()
			eye.radius = LONG_SCOPE_NEAR+.045
			_scope_near_query = PhysicsShapeQueryParameters3D.new()
			_scope_near_query.shape = eye
			_scope_near_query.exclude = [player.get_rid()]
		_scope_near_query.transform = Transform3D(Basis.IDENTITY,camera.global_position)
		if camera.get_world_3d().direct_space_state.intersect_shape(_scope_near_query,1).is_empty():
			clip = LONG_SCOPE_NEAR
	if not is_equal_approx(camera.near,clip):
		camera.near = clip

func _unhandled_input(event: InputEvent) -> void:
	if event is InputEventKey and event.pressed and not event.echo and event.physical_keycode == KEY_ESCAPE:
		if playing:
			_pause(false)
			get_viewport().set_input_as_handled()

func _near_frontier_citizen() -> Node3D:
	if current_range!=ARENA.RangeId.WORLD or not playing or not capture_confirmed or dead \
			or player.motorcycle_active or atlas.visible or wheel_open or gear_wheel.visible or utility_wheel.visible \
			or is_instance_valid(_surface_workshop) or (is_instance_valid(_playtest_marker_editor) and _playtest_marker_editor.visible):
		return null
	var best := 4.0*4.0
	var result: Node3D
	for candidate: Node in get_tree().get_nodes_in_group(&"friendly_frontier_citizen"):
		var citizen := candidate as Node3D
		if not is_instance_valid(citizen) or citizen.is_queued_for_deletion() or not citizen.is_visible_in_tree():
			continue
		var distance := citizen.global_position.distance_squared_to(player.global_position)
		if distance<=best:
			best = distance
			result = citizen
	return result

func _talk_to_frontier_citizen() -> bool:
	var citizen := _near_frontier_citizen()
	if not is_instance_valid(citizen):
		return false
	var line := String(citizen.get_meta(&"frontier_dialogue",""))
	if line.is_empty():
		return false
	_frontier_dialogue_time = 6.0
	_frontier_dialogue.text = "%s\n%s"%[str(citizen.get_meta(&"frontier_speaker","FRONTIER CITIZEN")),line]
	_update_frontier_dialogue_layout()
	_frontier_dialogue.show()
	return true

func _tick_frontier_dialogue(delta: float) -> void:
	if not is_instance_valid(_frontier_dialogue):
		return
	if not playing or not capture_confirmed or dead or atlas.visible or player.motorcycle_active or current_range!=ARENA.RangeId.WORLD:
		_frontier_dialogue_time = 0.0
		_frontier_dialogue.hide()
		return
	if _frontier_dialogue_time>0.0:
		_frontier_dialogue_time = maxf(0.0,_frontier_dialogue_time-delta)
		return
	_frontier_dialogue_poll -= delta
	if _frontier_dialogue_poll>0.0:
		return
	_frontier_dialogue_poll = .18
	var citizen := _near_frontier_citizen()
	_frontier_dialogue.visible = is_instance_valid(citizen)
	if _frontier_dialogue.visible:
		var prompt := "%s  /  TALK TO %s"%["USE" if touch_mode else "X",str(citizen.get_meta(&"frontier_speaker","FRONTIER CITIZEN"))]
		if _frontier_dialogue.text!=prompt:
			_frontier_dialogue.text=prompt
			_update_frontier_dialogue_layout()

func _update_frontier_dialogue_layout() -> void:
	_layout_frontier_dialogue_for(get_viewport().get_visible_rect().size)

func _layout_frontier_dialogue_for(viewport_size: Vector2) -> void:
	var width := minf(480.0,maxf(1.0,viewport_size.x-32.0))
	var font := _frontier_dialogue.get_theme_font("font")
	var point_size := _frontier_dialogue.get_theme_font_size("font_size")
	var height := maxf(82.0,ceilf(font.get_multiline_string_size(
		_frontier_dialogue.text,HORIZONTAL_ALIGNMENT_CENTER,width,point_size).y)+8.0)
	var margin := minf(84.0,viewport_size.y*.25)
	var factor := clampf((viewport_size.y-margin-8.0)/height,.001,1.0)
	_frontier_dialogue.pivot_offset = Vector2(width*.5,0)
	_frontier_dialogue.scale = Vector2.ONE*factor
	_dock(_frontier_dialogue,Vector2(.5,1),Vector2(-width*.5,-margin-height*factor),Vector2(width,height))

func _combat_squad() -> StringName:
	match current_range:
		ARENA.RangeId.ROBOTS: return &"foundry"
		ARENA.RangeId.TUTORIAL: return &"tutorial"
		ARENA.RangeId.WORLD, ARENA.RangeId.EXTERIOR: return &"wild"
		_: return &""

func _contact_surface_id(collider: Object, point: Vector3, _shape_index: int, normal: Vector3) -> int:
	if is_instance_valid(_surface_workshop):
		return SURFACES.id(&"concrete")
	if not is_instance_valid(collider) or not collider is Node:
		return -1
	var body: Node = collider
	var kind := String(body.name)
	var world: Node3D = arena.open_world
	if normal.y > .56 and world.road_supports_travel(point):
		return SURFACES.id(&"road_aggregate")
	if kind.begins_with("TerrainCollision"):
		return SURFACES.id(&"fractured_rock" if normal.y < .72 else &"dry_clay")
	if current_range==ARENA.RangeId.WORLD or current_range==ARENA.RangeId.EXTERIOR:
		if kind.begins_with("Tunnel"):
			return SURFACES.id(&"streaked_slabs")
		if kind.begins_with("Fortress") or kind.begins_with("Frontier"):
			return SURFACES.id(&"cinder_block")
		return -1
	return SURFACES.id(&"meridian_steel" if normal.y < .37 else &"rubber")

func _report_wilderness_print(point:Vector3,direction:Vector3,left:bool,gait:StringName) -> void:
	if not playing or dead or is_instance_valid(_surface_workshop) or not is_instance_valid(arena):
		return
	if arena.zone_at(point) not in [ARENA.RangeId.WORLD,ARENA.RangeId.EXTERIOR]:
		return
	arena.open_world.record_wilderness_print(point,direction,left,gait,arena._environment_motion_seconds)

func _report_footstep(gait: StringName) -> void:
	if is_instance_valid(_surface_workshop):
		return
	var squad := _combat_squad()
	if playing and squad!=&"" and not dead:
		AWARENESS.report_footstep(player,gait,squad)

func _tick_combat_activity(delta: float) -> void:
	var squad := _combat_squad()
	if not playing or dead or atlas.visible or wheel_open or gear_wheel.visible or squad==&"":
		_in_combat = false
		_combat_activity_poll = 0.0
		_motorcycle_noise_wait = 0.0
		return
	if player.motorcycle_active and player.active and capture_confirmed and squad==&"wild":
		_motorcycle_noise_wait -= delta
		if _motorcycle_noise_wait<=0.0:
			_motorcycle_noise_wait = 1.10
			AWARENESS.report_motorcycle(player,player.motorcycle_speed(),player.is_motorcycle_boosting(),squad)
	else:
		_motorcycle_noise_wait = 0.0
	_combat_activity_poll -= delta
	if _combat_activity_poll > 0.0:
		return
	_combat_activity_poll = 0.15
	_in_combat = false
	for unit: Node in get_tree().get_nodes_in_group(&"arena_enemy"):
		if AWARENESS._squad(unit)==squad and unit.has_method(&"is_pursuing") and unit.call(&"is_pursuing"):
			_in_combat = true
			break

func _direct_frontier_score() -> void:
	if not is_instance_valid(frontier_score):
		return
	# Title/settings share the menu cue; pause, death and workshops do not.
	if not started and not playing and not dead and not is_instance_valid(_surface_workshop):
		frontier_score.direct(true,FrontierScore.Mood.ROAM,"",true)
		return
	var mood := FrontierScore.Mood.ROAM
	if _in_combat or boss_panel.visible:
		mood = FrontierScore.Mood.FIGHT
	elif player.motorcycle_active:
		mood = FrontierScore.Mood.RIDE
	var individual_score := FrontierScore.manual_title(_jukebox_ambience-100)
	# Gallery listeners shouldn't inherit campaign music. Keep an explicit
	# jukebox selection available, just as with the independently tuned radio.
	var gallery_score := is_instance_valid(_surface_workshop) and individual_score.is_empty()
	var enabled: bool = playing and capture_confirmed and not dead and not atlas.travel_loading and not _bunk_modal_active() and not is_instance_valid(_vr_intro) and not gallery_score
	var suspended: bool = is_instance_valid(ambience) and ambience._playback_suspended
	frontier_score.direct(enabled and (_jukebox_ambience<0 or not individual_score.is_empty()) and not _utility_radio.suppresses_ambient_weather() and not suspended,mood,individual_score)

func _tick_world_ambience(in_bore: bool) -> void:
	if not is_instance_valid(ambience):
		return
	var bed := WORLD_AMBIENCE.Zone.INTERIOR
	# The standalone galleries live off-map, so the last world range
	# must not supply their weather or leave an active bed on Pause.
	if not is_instance_valid(_surface_workshop):
		if current_range==ARENA.RangeId.ATRIUM:
			bed = WORLD_AMBIENCE.Zone.DECK
		elif current_range in [ARENA.RangeId.EXTERIOR,ARENA.RangeId.WORLD,ARENA.RangeId.RACETRACK]:
			bed = WORLD_AMBIENCE.Zone.BASIN
			if current_range==ARENA.RangeId.RACETRACK and is_instance_valid(arena.open_world):
				var carrier: Node3D = arena.open_world.base
				var hub: Node3D = carrier._new_hub if is_instance_valid(carrier) else null
				if is_instance_valid(hub) and hub.track_canopy_covers(player.camera.global_position):
					bed = WORLD_AMBIENCE.Zone.INTERIOR
	if _utility_radio.tuned and _jukebox_ambience>=0:
		_jukebox_ambience=-1
	ambience.set_manual_selection(_jukebox_ambience if _jukebox_ambience<100 else -1)
	var wanted := playing and capture_confirmed and not dead
	ambience.set_scene(bed,wanted,_utility_radio.suppresses_ambient_weather(),in_bore)

func _process(delta: float) -> void:
	if _world_entry_loading or _workshop_transit or not is_instance_valid(arsenal):
		return
	_direct_frontier_score()
	if is_instance_valid(_vr_intro) and playing:
		_tick_vr_practice(delta)
		return
	_sync_sidearm_time_stop()
	if playing and not dead and current_range==ARENA.RangeId.TUTORIAL:
		# Watch ordinary controls only; do not open a menu, alter equipment or
		# turn this optional practice into another tutorial exit condition.
		var practiced := int(atlas.visible) | (int(gear_wheel.visible)<<1) | (int(utility_wheel.visible)<<2) | (int(_binoculars_active)<<3)
		arena.record_port_field_practice(player.global_position,practiced)
		if capture_confirmed:
			var handled := int(wheel_open) | (int(aimed)<<1) | (int(arsenal.is_inspecting())<<2)
			if touch_mode:
				# Credit an actual equipment change or accepted LOAD, not a
				# button tap that cannot change the current equipment.
				var equipped: int = arsenal.slot
				var switched := _port_touch_previous_slot>=0 and equipped!=_port_touch_previous_slot
				var loading: bool = Input.is_action_pressed(&"reload") and arsenal._reload_remaining>0.0
				handled = int(switched) | (int(aimed)<<1) | (int(loading)<<2)
				_port_touch_previous_slot = equipped
			arena.record_port_controls_practice(player.global_position,handled)
		else:
			_port_touch_previous_slot = -1
	else:
		_port_touch_previous_slot = -1
	_tick_frontier_dialogue(delta)
	_tick_reward_notice(delta)

	if is_instance_valid(_utility_radio):
		_utility_radio.set_suspended(not playing or not capture_confirmed or dead or atlas.travel_loading or _bunk_modal_active() or (_playtest_marker_editor and _playtest_marker_editor.visible))
	var party_song: bool=is_instance_valid(_utility_radio) and _utility_radio.rainbow_requested()
	var storm_song: bool=is_instance_valid(_utility_radio) and _utility_radio.storm_requested()
	var kickstart_song: bool=is_instance_valid(_utility_radio) and _utility_radio.kickstart_show_requested()
	var party_delta: float=delta if playing and capture_confirmed else 0.0
	# The Pause overlay is still looking at the same world. Suspending
	# audio must not momentarily switch that world to an indoor or dry sky.
	var freeze_pause_weather := _keep_pause_weather and not capture_confirmed and not dead
	if not _sidearm_time_stop.active:
		arena.set_radio_environment(party_song,storm_song or (freeze_pause_weather and arena._radio_storm),party_delta,kickstart_song)
	if is_instance_valid(_utility_radio) and is_instance_valid(arena.open_world) and is_instance_valid(arena.open_world.base):
		var hub: Node3D = arena.open_world.base._new_hub
		var meridian: Node3D = arena.open_world.base
		if is_instance_valid(hub) and not _sidearm_time_stop.active:
			var salute: float = _utility_radio.festival_accent_age()
			hub.set_underside_rainbow(party_song,party_delta,kickstart_song)
			meridian.update_sentry_party(hub._rainbow_phase,hub._party_strength)
			meridian.update_sentry_sky_salute(salute)
			hub.set_party_view_distance(player.camera.far)
			arena.open_world.update_settlement_party_beacons(arena._radio_party_phase,arena._radio_party_strength,party_delta,player.camera.far,player.camera.global_position)
		elif not _sidearm_time_stop.active:
			meridian.update_sentry_sky_salute(-1.0)
		if is_instance_valid(hub) and is_instance_valid(_surface_workshop) and _surface_workshop.has_method(&"update_map_show"):
			_surface_workshop.update_map_show(hub)
	var in_bore: bool = playing and capture_confirmed and not dead and current_range==ARENA.RangeId.WORLD \
		and not is_instance_valid(_surface_workshop) and is_instance_valid(arena.open_world) \
		and arena.open_world.listener_under_bore_roof(player.camera.global_position)
	if is_instance_valid(_basin_weather):
		var editing: bool = is_instance_valid(_playtest_marker_editor) and _playtest_marker_editor.visible
		var outdoors: bool = playing and capture_confirmed and not dead and not atlas.travel_loading and not is_instance_valid(_surface_workshop) and current_range in [ARENA.RangeId.EXTERIOR,ARENA.RangeId.WORLD,ARENA.RangeId.RACETRACK] and arena._applied_outdoor_mix>.95
		var rain_song: bool = is_instance_valid(_utility_radio) and _utility_radio.rain_requested()
		var world_held := _sidearm_time_stop.active
		# Radio transport can keep playing in player time, but its next
		# weather preset cannot clear a frozen shower before the world resumes.
		var clear_for_show := (party_song or kickstart_song) and not world_held
		_basin_weather.tick(delta,player.camera.global_position,arena._basin_clock,outdoors,rain_song or storm_song,editing or world_held or freeze_pause_weather,clear_for_show,in_bore)
		var body: Node3D = player.first_person_rig()
		if playing and capture_confirmed and not editing and not _bunk_modal_active():
			var rain_exposure: float = _basin_weather.intensity if outdoors and not in_bore else 0.0
			if is_instance_valid(body):
				body.update_rain_finish(delta,rain_exposure)
			_held_rain_finish.update(delta,rain_exposure)
		if not editing and not world_held:
			if clear_for_show:
				# Clear stale outdoor overcast before the observer reaches a window.
				arena.set_rain_overcast(0.0)
			elif outdoors:
				arena.set_rain_overcast(_basin_weather.intensity)
		if is_instance_valid(arena.open_world):
			arena.open_world.set_rain_wetness(_basin_weather.ground_wetness)
	var quarters := _crew_quarters()
	arsenal.atrium_held_barrier = quarters._wall_mirrors if is_instance_valid(quarters) and current_range==ARENA.RangeId.ATRIUM else null
	# The close-quarters mirror fit owns held-gear depth in the Atrium.
	# Don't re-fit against the panel backing or surrounding room meshes.
	arsenal.held_scenery_clearance = current_range!=ARENA.RangeId.ATRIUM
	if is_instance_valid(quarters):
		# A reload or forced relocation into the chamber must open the exit.
		if _bunk_entry_phase<0 and _bunk_rest_elapsed<0.0 and not (is_instance_valid(_bunk_rest_choice) and _bunk_rest_choice.visible) and playing and quarters.pod_contains_feet(player.global_position):
			quarters.set_pod_open(true)
		if not _sidearm_time_stop.active:
			quarters.tick_pod_door(delta)
		var describing: bool = is_instance_valid(_playtest_marker_editor) and _playtest_marker_editor.visible
		var television := quarters.get_node_or_null("CrewBunk/ExteriorTelevision")
		if is_instance_valid(television):
			television.set_time_frozen(_sidearm_time_stop.active)
			television.set_presentation_enabled(playing and capture_confirmed and not dead and not describing and not atlas.travel_loading and not _bunk_modal_active() and current_range==ARENA.RangeId.ATRIUM and not is_instance_valid(_surface_workshop))
		var mirror_quality: int = int(_graphics[&"mirrors"])
		quarters.tick_display_mirror(delta,player.camera.global_position,playing and (capture_confirmed or describing) and current_range==ARENA.RangeId.ATRIUM and not is_instance_valid(_surface_workshop) and mirror_quality!=0,describing,mirror_quality,int(_graphics[&"edge_smoothing"])==1,-player.camera.global_basis.z)
	if _bunk_entry_phase>=0:
		return
	if _bunk_rest_elapsed>=0.0:
		_tick_bunk_rest(delta)
		return
	if is_instance_valid(_bunk_rest_choice) and _bunk_rest_choice.visible:
		return
	if is_instance_valid(_playtest_marker_hint) and _playtest_marker_hint.visible and Time.get_ticks_msec()>=_playtest_marker_until:
		_playtest_marker_hint.hide()
	_tick_playtest_marker_hold()
	if is_instance_valid(_playtest_marker_editor) and _playtest_marker_editor.visible:
		# The lift keeps moving independently of input. Follow its view
		# continuously without changing the saved report's original pose,
		# activating movement, or updating equipment while the editor owns focus.
		if _playtest_marker_lift_view:
			_sync_zone_view(player.global_position,arena.zone_at(player.global_position))
		# Keep the stationary display feeds alive without animating
		# previews or advancing movement while the report is described.
		if playing and is_instance_valid(_surface_workshop) and not _materials_workshop():
			_surface_workshop.tick_display_mirrors(delta,player.camera.global_position,not _workshop_directory_open() and int(_graphics[&"mirrors"])!=0)
		return
	if playing and not _workshop_directory_open():
		_update_capture(delta)
	_tick_world_ambience(in_bore)
	if is_instance_valid(_surface_workshop):
		if playing:
			_tick_surface_workshop()
		return
	_tick_bike_view(delta)
	_tick_lift_hint(delta)
	if is_instance_valid(touch_controls):
		touch_controls.set_mode(playing and capture_confirmed and not dead and not wheel_open,atlas.visible,current_range==ARENA.RangeId.TUTORIAL)
		touch_controls.set_radio_skip(_can_skip_field_radio())
	_update_wheel_hold()
	_update_gear_hold()
	_update_utility_hold()
	_update_radio_hold()
	if player.motorcycle_active and _utility_light.visible:
		_utility_light.hide()
		_update_utility_label()
	_sync_zone()
	if not _sidearm_time_stop.active:
		_tick_training_room_exits(delta)
		_tick_tutorial_return(delta)
	var playtest_active := playing and capture_confirmed and not dead and not atlas.visible and not wheel_open and not gear_wheel.visible and not utility_wheel.visible and not _lift_in_transit()
	var hull_rain := 0.0
	if is_instance_valid(_basin_weather) and current_range in [ARENA.RangeId.EXTERIOR,ARENA.RangeId.WORLD]:
		var local_eye: Vector3 = arena.open_world.base.to_local(player.camera.global_position)
		if Vector2(local_eye.x,local_eye.z).length_squared()<220.0*220.0:
			hull_rain = _basin_weather.intensity
	_surface_age.advance(delta,playtest_active and player.active and not atlas.travel_loading and not _sidearm_time_stop.active,hull_rain)
	_tick_hub_polisher(delta,playtest_active)
	if playtest_active:
		var now := Time.get_ticks_msec()
		var fps := Engine.get_frames_per_second()
		_playtest.tick(player,meridian_zone_title(current_range),now,fps)
		if is_instance_valid(_playtest_stream) and _playtest_stream.enabled:
			_playtest_stream.tick(player,meridian_zone_title(current_range),now,fps,get_viewport())
	else:
		_playtest.inactive()
		if is_instance_valid(_playtest_stream) and _playtest_stream.enabled:
			_playtest_stream.inactive()
	if is_instance_valid(_playtest_stream_card) and _playtest_stream_card.visible:
		_refresh_playtest_stream_status()
	_update_browser_quality(delta)
	_update_atlas()
	_tick_autosave(delta)
	if current_range in [ARENA.RangeId.WORLD,ARENA.RangeId.RACETRACK]:
		_world_message_time = maxf(0.0,_world_message_time-delta)
		_world_score_tick -= delta
		if _world_score_tick <= 0.0:
			_world_score_tick = 0.3
			_update_score()
	if wheel_open:
		_wheel_reveal = minf(1.0,_wheel_reveal+delta*8.6/maxf(Engine.time_scale,0.01))
		wheel_overlay.queue_redraw()
	_tick_binoculars()
	_set_aim(playing and capture_confirmed and arsenal.active and not wheel_open and not gear_wheel.visible and not utility_wheel.visible and not player.is_sprinting and not player.motorcycle_active and not arsenal.is_melee_active() and not arsenal.is_super_handling() and not arsenal.is_grenade_prepared() and _wants_aim())
	_update_scope_depth_precision()
	_optics_timer -= delta
	if _optics_timer<=0.0:
		_optics_timer = 0.11
		var scope_active: bool = (_binoculars_active or (aimed and arsenal.slot==3)) and current_range==ARENA.RangeId.WORLD
		if not _sidearm_time_stop.active:
			arena.open_world.warm_optics(player.camera.global_position,-player.camera.global_basis.z,scope_active)
	_paint_boss_bar()
	_tick_combat_activity(delta)
	if _last_role_slot != arsenal.slot:
		_last_role_slot = arsenal.slot
		_role_tip_remaining = 1.5
	_role_tip_remaining = maxf(0.0, _role_tip_remaining - delta)
	var state: Dictionary = arsenal.get_status()
	var remaining := float(state.get("super_remaining", 0.0))
	var duration := maxf(0.01, float(state.get("super_duration", 6.0)))
	var transformed := remaining > 0.0
	weapon.text = str(state.get("reward_weapon") if state.get("reward_weapon")!=null else SLOT_LABELS[arsenal.slot])
	weapon.modulate = GOLD if transformed else PAPER
	var capacity := int(state.get("capacity", 0))
	var rounds := int(state.get("magazine", 0))
	if bool(state.get("melee_active", false)):
		magazine.text = "FINISHER"
		magazine.modulate = GOLD
	elif bool(state.get("reloading", false)):
		magazine.text = "RELOAD"
		magazine.modulate = GOLD
	elif bool(state.get("temporary_mag",false)):
		magazine.text = "%02d / %02d" % [rounds, capacity]
		magazine.modulate = GOLD
	elif bool(state.get("coolant",false)):
		magazine.text = "COOLANT"
		magazine.modulate = GOLD
	elif bool(state.get("infinite_mag",false)):
		var heat := float(state.get("heat",0.0))
		magazine.text = "OVERHEAT" if bool(state.get("overheated",false)) else "HEAT %02d%%"%roundi(heat*100.0)
		magazine.modulate = GOLD if heat>0.72 else PAPER
	elif bool(state.get("time_stop",false)):
		magazine.text = "%02d / %02d" % [rounds, capacity]
		magazine.modulate = GOLD
	elif transformed:
		magazine.text = "SUPER"
		magazine.modulate = GOLD
	else:
		magazine.text = "%02d / %02d" % [rounds, capacity]
		magazine.modulate = GOLD if rounds == 0 else PAPER
	var earned_charge := float(state.get("super_charge",0.0))
	var super_status := "SUPER READY" if earned_charge>=ARSENAL.SUPER_CHARGE_MAX else "SUPER  %d%%"%floori(earned_charge)
	special.text = "%s  %.1fs"%[str(state.get("super_name","SUPER")),remaining] if transformed else (ROLE_LABELS[arsenal.slot] if _role_tip_remaining>0.0 else super_status)
	var grenade_wait := float(state.get("grenade_remaining", 0.0))
	var cooldown := maxf(0.01, float(state.get("grenade_cooldown", 3.0)))
	var next_grenade_charge: float = clampf(1.0 - grenade_wait / cooldown, 0.0, 1.0)
	var next_grenade_hint := bool(state.get("grenade_aiming", false)) or bool(state.get("grenade_pending", false))
	if not is_equal_approx(grenade_charge, next_grenade_charge) or next_grenade_hint != grenade_live_hint:
		grenade_charge = next_grenade_charge
		grenade_live_hint = next_grenade_hint
		grenade_icon.queue_redraw()
	var heat_bar := bool(state.get("infinite_mag",false)) and not transformed
	timer_bar.value = remaining/duration if transformed else (float(state.get("heat",0.0)) if heat_bar else earned_charge/float(ARSENAL.SUPER_CHARGE_MAX))
	timer_bar.modulate = GOLD if transformed or (heat_bar and timer_bar.value>0.72) else AQUA
	grenade_icon.visible=not player.motorcycle_active
	if player.motorcycle_active:
		weapon.text=arena.open_world.MOTORCYCLE_DISPLAY_NAME
		weapon.modulate=PAPER
		magazine.text="%02d MPH"%roundi(player.motorcycle_speed()*2.23693629)
		magazine.modulate=AQUA
		special.text="%s BOOST  %d%%  /  %s OFF"%["HOLD" if touch_mode else "SHIFT",roundi(player.motorcycle_nitrous_fraction()*100.0),"GEAR" if touch_mode else "V"]
		timer_bar.value=player.motorcycle_nitrous_fraction()
		timer_bar.modulate=GOLD if player.is_motorcycle_boosting() else AQUA
	crosshair.queue_redraw()

func _lift_in_transit() -> bool:
	if is_instance_valid(arena) and is_instance_valid(arena.open_world) and arena.open_world.outpost_lift_carrying():
		return true
	if is_instance_valid(waypoint_towers) and waypoint_towers.carrying_hoist_rider():
		return true
	var base: Node3D = arena.open_world.base
	return is_instance_valid(base) and base.has_method(&"racetrack_lift_in_transit") and bool(base.call(&"racetrack_lift_in_transit"))

func _at_lift_station() -> bool:
	var base: Node3D = arena.open_world.base
	return is_instance_valid(base) and base.has_method(&"racetrack_lift_prompt") and not String(base.call(&"racetrack_lift_prompt",player.global_position)).is_empty()

func _can_polish_hub() -> bool:
	if reward_mode!=&"" or player.motorcycle_active or player.is_swimming or player.is_sprinting \
			or not player.is_on_floor() or arsenal.is_melee_active() or arsenal.is_grenade_prepared():
		return false
	if current_range not in [ARENA.RangeId.ATRIUM,ARENA.RangeId.EXTERIOR]:
		return false
	var base: Node3D = arena.open_world.base
	var zone: StringName = base.new_hub_zone(player.global_position)
	return zone in [&"hub",&"museum",&"arrival_ramp",&"port_deck",&"skybridge"]


func _polish_raycast(from: Vector3, to: Vector3, deck: StaticBody3D) -> Dictionary:
	var ray := PhysicsRayQueryParameters3D.create(from,to,1,[player.get_rid()])
	var hit: Dictionary = player.get_world_3d().direct_space_state.intersect_ray(ray)
	if hit.is_empty():
		return {}
	var collider:=hit.collider as StaticBody3D
	var rebuilt:Node3D=arena.open_world.base._new_hub
	if collider==null or (collider!=deck and (not is_instance_valid(rebuilt) or not rebuilt.is_ancestor_of(collider))):
		return {}
	var normal: Vector3 = hit.normal
	if normal.y>=.74:
		hit["polish_kind"] = &"floor"
		return hit
	if current_range!=ARENA.RangeId.ATRIUM or absf(normal.y)>.18:
		return {}
	# Only authored hub steel walls/frames and glazing qualify, never props
	# in front of them. Raycast the nearest solid; do not skip obstacles.
	var owner := collider.shape_find_owner(int(hit.shape))
	var shape := collider.shape_owner_get_owner(owner)
	if not is_instance_valid(shape):
		return {}
	var kind: StringName = shape.get_meta(&"hub_polish_kind",&"")
	if kind not in [&"wall",&"window"]:
		return {}
	hit["polish_kind"] = kind
	return hit

func _polisher_contacts(seconds: float) -> Array[Dictionary]:
	if not _can_polish_hub():
		return []
	var cam: Camera3D = player.camera
	var eye := cam.global_position
	var forward := -cam.global_basis.z
	var deck: StaticBody3D = arena.open_world.base._body
	var center := _polish_raycast(eye,eye+forward*POLISH_REACH,deck)
	if center.is_empty():
		return []
	var kind: StringName = center.polish_kind
	if kind==&"floor" and forward.y>-.53:
		return []
	if kind!=&"floor" and forward.dot(center.normal)>-.53:
		return []
	var position: Vector3 = center.position
	var normal: Vector3 = center.normal
	var side := cam.global_basis.x.slide(normal).normalized()
	var arc := sin(seconds*11.0)*.066
	var brush := position+side*(.175+arc)
	var cloth := position-side*(.185+arc*.83)
	# Read both contacts off actual collision. If a sweep runs beyond the
	# edge or crosses another prop, a floating brush is never presented.
	var a := _polish_raycast(eye,brush-normal*.07,deck)
	var b := _polish_raycast(eye,cloth-normal*.07,deck)
	for contact in [a,b]:
		if contact.is_empty() or contact.polish_kind!=kind or eye.distance_to(contact.position)>POLISH_REACH:
			return []
		if kind!=&"floor" and (normal.dot(contact.normal)<.96 or absf(normal.dot(contact.position-position))>.035):
			return []
		# Don't span glazing and a mullion, or two separate panes.
		if kind==&"window" and (contact.shape!=center.shape or contact.collider!=center.collider):
			return []
	return [a,b]

func _tick_hub_polisher(delta: float, controls_active: bool) -> void:
	if not controls_active or not player.active:
		_polish_held = false
	if not _polish_held:
		if controls_active and player.active and is_instance_valid(_polisher) and _polisher.visible and _can_polish_hub():
			_polish_retract += minf(delta,.25)
			if _polish_retract<.18:
				_polisher.retract_tools(delta)
				_surface_age.preview_hub_polish(0.0)
				return
		_end_hub_polish()
		return
	_polish_retract=0.0
	# Holding the tool against a wall or window now requests a short,
	# collision-resolved walk instead of stretching the cosmetic arms.
	# Manual movement, a jump, or release can always override the assist.
	player.polish_approach = Vector3.ZERO
	var contacts := _polisher_contacts(_polish_elapsed)
	if contacts.is_empty() and _can_polish_hub():
		var eye: Vector3 = player.camera.global_position
		var forward: Vector3 = -player.camera.global_basis.z
		var deck: StaticBody3D = arena.open_world.base._body
		var approach := _polish_raycast(eye,eye+forward*2.65,deck)
		if not approach.is_empty() and approach.polish_kind in [&"wall",&"window"]:
			var normal: Vector3 = approach.normal
			var distance := (eye-Vector3(approach.position)).dot(normal)
			if forward.dot(normal)<-.53 and distance>POLISH_REACH-.18:
				_end_hub_polish(false)
				var inward := Vector3(-normal.x,0,-normal.z).normalized()
				player.polish_approach = inward*clampf((distance-.85)*.85,0.0,.28)
				return
	_polish_contact_ready = not contacts.is_empty()
	if not _polish_contact_ready:
		_end_hub_polish(false)
		return
	if not is_instance_valid(_polisher):
		_polisher = HUB_POLISHER.new()
		_polisher.model_artist = arsenal._model_artist
		player.camera.add_child(_polisher)
	_polisher.show()
	arsenal.hub_polisher_active = true
	_polish_elapsed += minf(delta,.25)
	var left: Vector3 = player.first_person_shoulder(-1.0)
	var right: Vector3 = player.first_person_shoulder(1.0)
	var cam: Camera3D = player.camera
	if not left.is_finite():
		left = player.global_position+Vector3.UP*.99-cam.global_basis.x*.28
	if not right.is_finite():
		right = player.global_position+Vector3.UP*.99+cam.global_basis.x*.28
	_polisher.animate_contact(_polish_elapsed,contacts[0].position,contacts[0].normal,
		contacts[1].position,contacts[1].normal,cam,left,right,smoothstep(0.0,.18,_polish_elapsed))
	if _polish_finished:
		return
	_surface_age.preview_hub_polish(clampf(_polish_elapsed/POLISH_DWELL,0.0,1.0))
	if _polish_elapsed < POLISH_DWELL:
		return
	_surface_age.polish_hub()
	_polish_finished = true
	_polish_complete_until = Time.get_ticks_msec()+2400
	_save_campaign(false)

func _end_hub_polish(release_input: bool = true) -> void:
	if is_instance_valid(player):
		player.polish_approach = Vector3.ZERO
	_surface_age.preview_hub_polish(0.0)
	if release_input:
		_polish_held = false
	_polish_contact_ready = false
	_polish_elapsed = 0.0
	_polish_finished=false
	_polish_retract=0.0
	if is_instance_valid(_polisher):
		_polisher.hide()
	if is_instance_valid(arsenal):
		arsenal.hub_polisher_active = false

func _crew_quarters() -> Node3D:
	var base: Node3D = arena.open_world.base
	return base._quarters if is_instance_valid(base) else null

func _bunk_modal_active() -> bool:
	return _bunk_entry_phase>=0 or _bunk_rest_elapsed>=0.0 or (is_instance_valid(_bunk_rest_choice) and _bunk_rest_choice.visible)

func _can_use_crew_bunk() -> bool:
	if _bunk_modal_active() or not playing or not capture_confirmed or dead or current_range!=ARENA.RangeId.ATRIUM \
		or atlas.visible or wheel_open or gear_wheel.visible or utility_wheel.visible or player.motorcycle_active \
		or player._finisher_locked or arsenal.is_melee_active() or arsenal.is_grenade_prepared() or _lift_in_transit():
		return false
	var quarters := _crew_quarters()
	return is_instance_valid(quarters) and quarters.can_rest(player.global_position)

func _build_pod_rest_ui() -> void:
	var blackout := CanvasLayer.new()
	blackout.layer = 42
	add_child(blackout)
	var surface := Control.new()
	blackout.add_child(surface)
	surface.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	surface.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_bunk_eyelids = ColorRect.new()
	_bunk_eyelids.name = "RestEyelids"
	_bunk_eyelids.mouse_filter = Control.MOUSE_FILTER_IGNORE
	var lid_material := ShaderMaterial.new()
	lid_material.shader = BUNK_EYELID_SHADER
	_bunk_eyelids.material = lid_material
	surface.add_child(_bunk_eyelids)
	_bunk_eyelids.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	_bunk_eyelids.hide()
	_bunk_rest_choice = Panel.new()
	_bunk_rest_choice.name = "ChargingPodRestTime"
	_bunk_rest_choice.add_theme_stylebox_override("panel",_style(Color("#0b1a25fa"),Color("#33586a"),16))
	surface.add_child(_bunk_rest_choice)
	_dock(_bunk_rest_choice,Vector2(.5,.5),Vector2(-210,-92),Vector2(420,184))
	_place(_label(_bunk_rest_choice,"CHARGING POD / REST UNTIL",21),Vector2(20,16),Vector2(380,38))
	for i in 2:
		var target := "DAWN" if i==0 else "DUSK"
		var choice := _menu_button(_bunk_rest_choice,["DAWN  /  07:00","DUSK  /  19:00"][i],Vector2(20+i*195,66),Vector2(185,45),false)
		choice.name = target
		choice.pressed.connect(_start_pod_rest.bind(target))
	var leave := _menu_button(_bunk_rest_choice,"LEAVE POD",Vector2(20,123),Vector2(380,41),false)
	leave.pressed.connect(_end_bunk_rest.bind(true))
	_bunk_rest_choice.hide()
	_bunk_cancel = _menu_button(surface,"CANCEL REST",Vector2.ZERO,Vector2(195,45),false)
	_dock(_bunk_cancel,Vector2(.5,1),Vector2(-97.5,-75),Vector2(195,45))
	_bunk_cancel.pressed.connect(_end_bunk_rest.bind(true))
	_bunk_cancel.hide()
	get_viewport().size_changed.connect(_update_pod_rest_layout)
	_update_pod_rest_layout()

func _update_pod_rest_layout() -> void:
	_layout_pod_rest_for(get_viewport().get_visible_rect().size)

func _layout_pod_rest_for(visible_size: Vector2) -> void:
	_fit_centered_card(_bunk_rest_choice,visible_size)
	if not is_instance_valid(_bunk_cancel):
		return
	const EXTENT := Vector2(195,45)
	var factor := clampf(minf(visible_size.x*.92/EXTENT.x,visible_size.y*.50/EXTENT.y),.001,1.0)
	var margin := minf(30.0,visible_size.y*.08)
	_bunk_cancel.pivot_offset = EXTENT*.5
	_bunk_cancel.scale = Vector2.ONE*factor
	_dock(_bunk_cancel,Vector2(.5,1),Vector2(-EXTENT.x*.5,-margin-EXTENT.y*.5*(1.0+factor)),EXTENT)

func _begin_bunk_rest() -> void:
	if not _can_use_crew_bunk():
		return
	var quarters := _crew_quarters()
	if not is_instance_valid(_bunk_eyelids):
		_build_pod_rest_ui()
	_set_aim(false)
	_set_binoculars(false)
	arsenal.observing = true
	arsenal.input_suspended = true
	arsenal.active = false
	player.clear_stance_input()
	player.set_finisher_locked(true)
	# The choice and scripted approach are one modal sequence. Freeze the
	# normal day cycle until a rest choice commits or the player leaves.
	_bunk_environment_was_active = arena._environment_motion_active
	arena.set_environment_motion_active(false)
	if is_instance_valid(touch_controls):
		touch_controls.set_mode(false,false)
	hud.hide()
	lift_hint.hide()
	_lift_hint_text = ""
	_playtest.inactive()
	if is_instance_valid(_playtest_stream) and _playtest_stream.enabled:
		_playtest_stream.inactive()
	_bunk_entry_stall = 0.0
	if quarters.inside_rest_pod(player.global_position):
		_bunk_entry_phase = 5
	else:
		_bunk_entry_phase = 0
		quarters.set_pod_open(true)

func _sync_sidearm_time_stop() -> void:
	if not is_instance_valid(arsenal):
		return
	var describing := is_instance_valid(_playtest_marker_editor) and _playtest_marker_editor.visible
	var freeze_world: bool = playing and capture_confirmed and not dead and not atlas.travel_loading \
		and player.active and not player.motorcycle_active and not describing and not _bunk_modal_active() \
		and not is_instance_valid(_surface_workshop) \
		and arsenal.sidearm_time_stop_active()
	_sidearm_time_stop.set_active(freeze_world,[arena,waypoint_towers,wildlife])

func _can_open_sky_bloom() -> bool:
	return is_instance_valid(_sky_bloom) and playing and capture_confirmed and not dead \
		and not atlas.visible and not wheel_open and not gear_wheel.visible and not utility_wheel.visible \
		and not _bunk_modal_active() and not _lift_in_transit() and not is_instance_valid(_surface_workshop) \
		and not player.motorcycle_active and player.is_on_floor() and not player._finisher_locked \
		and not arsenal.is_melee_active() and not arsenal.is_grenade_prepared() and _sky_bloom.can_begin(player.global_position)

func _open_sky_bloom() -> bool:
	if not _can_open_sky_bloom():
		return false
	_set_aim(false)
	_set_binoculars(false)
	arsenal._cancel_input()
	arsenal.input_suspended = true
	_sky_bloom.aiming = true
	_lift_poll = 0.0
	return true

func _close_sky_bloom() -> void:
	if not is_instance_valid(_sky_bloom) or not _sky_bloom.aiming:
		return
	_sky_bloom.stop()
	_release_sky_bloom_controls()

func _release_sky_bloom_controls() -> void:
	arsenal.input_suspended = false
	fire_release_needed = Input.is_action_pressed(&"fire")
	if fire_release_needed:
		arsenal.active = false
	_lift_poll = 0.0

func _tick_sky_bloom(delta: float) -> void:
	if not is_instance_valid(_sky_bloom) or not _sky_bloom.aiming:
		return
	if not _can_open_sky_bloom():
		_close_sky_bloom()
		return
	_sky_bloom.tick_aim(player,-player.camera.global_basis.z,PLAYER.GRAVITY,delta)
	if not _sky_bloom.aiming:
		_release_sky_bloom_controls()

func _passive_super_allowed() -> bool:
	# Passive charge is suspended in boss encounters, not ordinary play.
	# Preserve the existing modal and equipment suspension rules.
	return playing and capture_confirmed and not dead and not atlas.travel_loading \
		and not _bunk_modal_active() and not arsenal.input_suspended and not is_instance_valid(_vr_intro) \
		and not is_instance_valid(_surface_workshop) and not boss_panel.visible \
		and not arena.open_world.command_arena_active()

func _physics_process(delta: float) -> void:
	if _workshop_transit:
		_tick_workshop_passenger(delta)
		return
	if _world_entry_loading:
		return
	if playing and capture_confirmed and not dead and is_instance_valid(arena) and is_instance_valid(arena.open_world):
		var world = arena.open_world
		var command_arrival: int = world.step_outpost_lift(delta,player)
		if command_arrival!=0:
			if command_arrival<0:
				_last_saveable_spawn = world.command_lift_position(world._outpost_lift_site) if world._outpost_lift_site>=0 else player.global_position
			world.update_view(player.global_position,true)
			_lift_poll = 0.0
			_sync_zone()
			_update_score()
	if is_instance_valid(arsenal):
		arsenal.tick_passive_super(delta,_passive_super_allowed())
	if is_instance_valid(arena) and (current_range==ARENA.RangeId.TUTORIAL or arena._tutorial_light_focus>0.0) \
			and is_instance_valid(_utility_light) and is_instance_valid(player):
		var drilling: bool = playing and capture_confirmed and not dead and player.active \
			and current_range==ARENA.RangeId.TUTORIAL and not player.motorcycle_active \
			and not is_instance_valid(_surface_workshop) and not arsenal.input_suspended \
			and not (_playtest_marker_editor and _playtest_marker_editor.visible)
		arena.track_port_tutorial_light(delta,_utility_light,player,drilling)
	_tick_sky_bloom(delta)
	_sync_sidearm_time_stop()
	if _bunk_entry_phase>=0:
		_tick_bunk_entry(delta)

func _tick_bunk_entry(delta: float) -> void:
	var quarters := _crew_quarters()
	if not playing or dead or not is_instance_valid(quarters):
		_end_bunk_rest(false)
		return
	if _bunk_entry_phase==0:
		if not quarters.pod_fully_open():
			return
		_bunk_entry_phase = 1 if quarters.rest_needs_alignment(player.global_position) else 2
	if _bunk_entry_phase==5:
		var yaw: float = quarters.rest_door_yaw()
		player.rotation.y=rotate_toward(player.rotation.y,yaw,4.5*clampf(delta,0.0,.10))
		if absf(wrapf(yaw-player.rotation.y,-PI,PI))>.025:
			return
		player.rotation.y=yaw
		_bunk_entry_phase=3
		quarters.set_pod_open(false)
		return
	if _bunk_entry_phase==3:
		if not quarters.pod_fully_closed():
			return
		_bunk_entry_phase = -1
		Input.mouse_mode = Input.MOUSE_MODE_VISIBLE
		_bunk_rest_choice.show()
		_bunk_rest_choice.get_node(arena.basin_rest_target()).grab_focus()
		return
	# Phase four is the post-rest departure. Keep the same collision-aware
	# walk and camera sampling used on entry; never teleport across the door.
	var leaving := _bunk_entry_phase==4
	if leaving and not quarters.pod_fully_open():
		return
	var target: Vector3 = quarters.rest_exit_point(player.global_position) if leaving else quarters.rest_entry_point(player.global_position,_bunk_entry_phase==1)
	var before: Vector3 = player.global_position
	var displacement := target-before
	if displacement.length()<=.035:
		if leaving:
			_end_bunk_rest(true)
		elif _bunk_entry_phase==1:
			_bunk_entry_phase = 2
		elif quarters.inside_rest_pod(before):
			_bunk_entry_phase = 5
		else:
			_end_bunk_rest(true)
		return
	var step := displacement.limit_length(BUNK_ENTRY_SPEED*clampf(delta,0.0,.10))
	if step.is_zero_approx():
		return
	player.rotation.y = rotate_toward(player.rotation.y,atan2(-step.x,-step.z),4.5*delta)
	player.move_and_collide(step)
	var travelled: Vector3 = player.global_position-before
	player.advance_finisher_camera(travelled)
	player._sample_lower_suit_feet()
	_bunk_entry_stall = _bunk_entry_stall+delta if travelled.length()<step.length()*.15 else 0.0
	if _bunk_entry_stall>.35:
		_end_bunk_rest(true)

func _start_pod_rest(target: String) -> void:
	var quarters := _crew_quarters()
	if not is_instance_valid(_bunk_rest_choice) or not _bunk_rest_choice.visible or not is_instance_valid(quarters):
		return
	if not quarters.inside_rest_pod(player.global_position) or not playing or dead or target not in ["DAWN","DUSK"]:
		_end_bunk_rest(true)
		return
	_bunk_rest_choice.hide()
	_playtest.inactive()
	if is_instance_valid(_playtest_stream) and _playtest_stream.enabled:
		_playtest_stream.inactive()
	_bunk_rest_elapsed = 0.0
	_bunk_rest_target = target
	_bunk_rest_applied = false
	quarters.set_pod_open(false)
	_bunk_eyelids.show()
	_bunk_cancel.show()
	_bunk_cancel.grab_focus()
	_tick_bunk_rest(0.0)

func _tick_bunk_rest(delta: float) -> void:
	_bunk_rest_elapsed += maxf(0.0,delta)
	var t := _bunk_rest_elapsed
	var lids := smoothstep(.70,1.20,t)*(1.0-smoothstep(1.86,2.25,t))
	(_bunk_eyelids.material as ShaderMaterial).set_shader_parameter(&"closure",lids)
	if not _bunk_rest_applied and t>=BUNK_COMMIT_SECONDS:
		_bunk_rest_applied = true
		arena.skip_basin_rest(_bunk_rest_target)
		arsenal.super_charge = ARSENAL.SUPER_CHARGE_MAX
		arena.open_world.reset_encounters(true)
		_save_campaign(false)
	if t>=1.84:
		_crew_quarters().set_pod_open(true)
	if t>=BUNK_REST_SECONDS and _crew_quarters().pod_fully_open():
		_bunk_rest_elapsed = -1.0
		_bunk_entry_phase = 4
		_bunk_entry_stall = 0.0
		_bunk_eyelids.hide()
		_bunk_cancel.hide()
		Input.mouse_mode = Input.MOUSE_MODE_VISIBLE if touch_mode else Input.MOUSE_MODE_CAPTURED

func _end_bunk_rest(return_to_game: bool) -> void:
	var choosing := is_instance_valid(_bunk_rest_choice) and _bunk_rest_choice.visible
	if _bunk_rest_elapsed<0.0 and _bunk_entry_phase<0 and not choosing:
		return
	_bunk_entry_phase = -1
	_bunk_entry_stall = 0.0
	var quarters := _crew_quarters()
	if is_instance_valid(quarters):
		quarters.set_pod_open(true)
	_bunk_rest_elapsed = -1.0
	_bunk_rest_choice.hide()
	_bunk_cancel.hide()
	_bunk_eyelids.hide()
	player.set_finisher_locked(false)
	arena.set_environment_motion_active(return_to_game and playing and capture_confirmed and not dead and _bunk_environment_was_active)
	_bunk_environment_was_active = false
	arsenal.observing = false
	arsenal.input_suspended = false
	if return_to_game:
		fire_release_needed = Input.is_action_pressed(&"fire")
		arsenal.active = arming_delay<=0.0 and not fire_release_needed
		Input.mouse_mode = Input.MOUSE_MODE_VISIBLE if touch_mode else Input.MOUSE_MODE_CAPTURED
		if is_instance_valid(touch_controls):
			touch_controls.set_mode(playing and capture_confirmed and not dead,false)
		hud.show()
		_lift_poll = 0.0
		_tick_lift_hint(0.0)
	if _vr_departure:
		_commit_vr_pod_exit(quarters)

func _interact_glyph() -> String:
	if touch_mode:
		return "[ USE ]"
	for event in InputMap.action_get_events(&"dispatch_relay"):
		if _interaction_joypad and event is InputEventJoypadButton:
			var glyphs := {JOY_BUTTON_A:"A",JOY_BUTTON_B:"B",JOY_BUTTON_X:"X",JOY_BUTTON_Y:"Y"}
			if glyphs.has(event.button_index):
				return "[ PAD %s ]" % glyphs[event.button_index]
		elif not _interaction_joypad and event is InputEventKey:
			var key: int = event.physical_keycode if event.physical_keycode!=0 else event.keycode
			if key!=0:
				return "[ %s ]" % OS.get_keycode_string(key).to_upper()
	return "[ USE ]"

func _use_main_fortress() -> bool:
	if current_range!=ARENA.RangeId.WORLD or not is_instance_valid(main_fortress) or not player.active \
			or dead or player.motorcycle_active or arsenal.is_melee_active():
		return false
	var activated := main_fortress.activate(player.global_position)
	if activated==0:
		return false
	_world_message = main_fortress.title().to_upper() if activated==2 else "CIRCUIT STEP COMPLETE"
	_world_message_time = 4.0
	_lift_poll = 0.0
	_tick_lift_hint(0.0)
	if activated==2:
		_last_saveable_spawn = main_fortress.checkpoint()
		_save_campaign(false)
	return true


func _interact_prompt(text: String) -> String:
	return "%s   %s" % [_interact_glyph(),text]

func _relay_prompt_actionable(prompt: String) -> bool:
	for prefix in ["Hack","Tune relay","Transmit relay","Swipe security keycard","Pick up security keycard"]:
		if prompt.begins_with(prefix):
			return true
	return false

func _tick_lift_hint(delta: float) -> void:
	_lift_poll-=delta
	if not is_instance_valid(lift_hint) or _lift_poll>0.0:
		return
	_lift_poll=.18
	if main_menu_button.visible:
		main_menu_button.disabled = _lift_in_transit()
	var prompt := ""
	var station := _ready_workshop_station()
	if station != null:
		prompt = _interact_prompt("Enter Workshop" if station == _workshop_top_lift else "Return to " + ShipIdentity.NAME)
	if prompt.is_empty() and playing and capture_confirmed and not atlas.visible and not dead and player.active \
			and current_range==ARENA.RangeId.TUTORIAL and not arsenal.is_melee_active():
		var drill_prompt: String = arena.port_tutorial_relay_prompt(player.global_position,-player.camera.global_basis.z)
		if not drill_prompt.is_empty():
			prompt = _interact_prompt(drill_prompt)
	if prompt.is_empty() and playing and capture_confirmed and not atlas.visible and current_range==ARENA.RangeId.WORLD \
			and is_instance_valid(main_fortress) and player.active and not dead and not player.motorcycle_active:
		var objective_prompt := main_fortress.prompt(player.global_position)
		if not objective_prompt.is_empty():
			prompt = objective_prompt if objective_prompt.ends_with(" first") or objective_prompt=="Station online" else _interact_prompt(objective_prompt)
	var base: Node3D=arena.open_world.base
	if prompt.is_empty() and playing and capture_confirmed and not atlas.visible and base.has_method(&"racetrack_lift_prompt"):
		prompt=String(base.call(&"racetrack_lift_prompt",player.global_position))
		if prompt.begins_with("Ride ") or prompt.begins_with("Call "):
			prompt=_interact_prompt(prompt)
	if prompt.is_empty() and playing and capture_confirmed and not atlas.visible and current_range==ARENA.RangeId.WORLD:
		prompt=waypoint_towers.terminal_prompt(player.global_position)
		if _relay_prompt_actionable(prompt):
			prompt=_interact_prompt(prompt)
	if prompt.is_empty() and playing and capture_confirmed and not atlas.visible and current_range==ARENA.RangeId.WORLD:
		prompt=waypoint_towers.hoist_prompt(player.global_position)
		if not prompt.is_empty() and not prompt.begins_with("Board"):
			prompt=_interact_prompt(prompt)
	if prompt.is_empty() and playing and capture_confirmed and not atlas.visible and current_range==ARENA.RangeId.WORLD:
		var command: String = arena.open_world.command_lift_prompt(player.global_position)
		if command.begins_with("Call ") or command.begins_with("Ride ") or command.begins_with("Descend "):
			prompt = _interact_prompt(command)
		elif command.begins_with("Board "):
			prompt = command
	if is_instance_valid(_sky_bloom) and _sky_bloom.aiming:
		if _sky_bloom.preview_clear:
			prompt = "FIRE: SPARKS · USE: RIDE" if touch_mode else "FIRE: SPARKS   /   X: RIDE   /   ESC: CANCEL"
		else:
			prompt = "AIM DOWN THE LIT DECK"
	elif prompt.is_empty() and _can_open_sky_bloom():
		prompt = _interact_prompt("Sky Bloom arcade")
	if prompt.is_empty() and _can_use_jukebox():
		prompt = _interact_prompt(ShipIdentity.NAME + " jukebox")
	if prompt.is_empty() and _can_use_crew_bunk():
		prompt = _interact_prompt("Rest in charging pod")
	if _lift_hint_text!=prompt:
		_lift_hint_text=prompt
		lift_hint.text=prompt
		lift_hint.visible=not prompt.is_empty()
		_update_lift_hint_layout()

func _update_lift_hint_layout() -> void:
	_layout_lift_hint_for(get_viewport().get_visible_rect().size)

func _layout_lift_hint_for(viewport_size: Vector2) -> void:
	var width := minf(560.0,maxf(1.0,viewport_size.x-32.0))
	var font := lift_hint.get_theme_font("font")
	var point_size := lift_hint.get_theme_font_size("font_size")
	var height := maxf(29.0,ceilf(font.get_multiline_string_size(
		lift_hint.text,HORIZONTAL_ALIGNMENT_CENTER,width,point_size).y)+6.0)
	# The lower-center prompt must remain visible even in a short window.
	var margin := minf(8.0,viewport_size.y*.05)
	var factor := clampf((viewport_size.y-2.0*margin)/height,.001,1.0)
	var top := minf(110.0,viewport_size.y*.5-margin-height*factor)
	lift_hint.pivot_offset = Vector2(width*.5,0)
	lift_hint.scale = Vector2.ONE*factor
	_dock(lift_hint,Vector2(.5,.5),Vector2(-width*.5,top),Vector2(width,height))

func _tick_bike_view(delta: float) -> void:
	if not is_instance_valid(bike_view):
		return
	bike_view.set_party_headlight(arena._radio_party_phase,arena._radio_lighting_strength,arena._radio_lighting_red,arena._radio_red_mix)
	bike_view.set_show_engine_mix(arena._radio_lighting_strength*arena._radio_red_mix)
	var mounted: bool=player.motorcycle_active
	var audible:=playing and capture_confirmed and not dead
	if _bike_visual_active!=mounted:
		_bike_visual_active=mounted
		bike_view.set_mounted(mounted,audible,true)
		if mounted:
			_close_weapon_wheel(false)
			_aim_latched=false
			_set_aim(false)
		_update_score()
	if mounted:
		var throttle:=maxf(0.0,player._bike_throttle()) if audible else 0.0
		var steering:=Input.get_axis(&"move_left",&"move_right") if audible else 0.0
		bike_view.update_ride(delta,player.motorcycle_speed()/PLAYER.MOTORCYCLE_SPEED,throttle,steering,audible)
		bike_view.seat_mounted_view()
	else:
		bike_view.tick_dismount_visual(delta,audible)

func _motorcycle_hit(_speed: float) -> void:
	if is_instance_valid(bike_view):
		bike_view.ram_impact()
	_update_score()

func _update_browser_quality(delta: float) -> void:
	if not OS.has_feature("web") or int(_graphics[&"resolution"])!=0:
		return
	var view := get_viewport()
	if current_range not in [ARENA.RangeId.WORLD,ARENA.RangeId.EXTERIOR,ARENA.RangeId.ATRIUM,ARENA.RangeId.RACETRACK]:
		if not is_equal_approx(view.scaling_3d_scale, 1.0):
			view.scaling_3d_scale = 1.0
			_browser_quality.suspend()
		_browser_timer = 0.0
		return
	if not playing or not capture_confirmed or atlas.visible:
		_browser_quality.suspend()
		_browser_timer = 0.0
		return
	_browser_timer += delta
	var scale_target := _browser_quality.scale()
	if _browser_timer >= 1.0:
		_browser_timer = 0.0
		scale_target = _browser_quality.submit(float(Engine.get_frames_per_second()))
	if not is_equal_approx(view.scaling_3d_scale, scale_target):
		view.scaling_3d_scale = scale_target

var _starter_route := preload("res://scripts/starter_route_guidance.gd").new()

func _update_atlas() -> void:
	if atlas.visible and (not playing or not capture_confirmed or dead or arsenal.is_melee_active()):
		_set_atlas_open(false)
	if not is_instance_valid(navigation_hint):
		return
	var hud_clear := playing and capture_confirmed and not dead and not atlas.visible and not wheel_open and not gear_wheel.visible and not utility_wheel.visible
	var show_pin: bool = hud_clear and current_range==ARENA.RangeId.WORLD and atlas.navigation_pin.is_finite()
	if show_pin and not is_instance_valid(_atlas_beacon):
		_atlas_beacon = ATLAS_BEACON.new()
		arena.open_world.add_child(_atlas_beacon)
	if is_instance_valid(_atlas_beacon):
		_atlas_beacon.update_pin(arena.open_world,atlas.navigation_pin,player.global_position,
			player.camera.global_position,show_pin)
	var destination: String = atlas.navigation_pin_title.to_upper() if show_pin else ""
	var hint := ""
	if not show_pin and hud_clear:
		if _polish_finished and _polish_held:
			hint = "HUB CLEAN · RELEASE TO PUT TOOLS AWAY"
		elif Time.get_ticks_msec()<_polish_complete_until:
			hint = "HUB FINISH RESTORED"
		elif _polish_elapsed>0.0:
			hint = "POLISHING %s  %d%%" % [ShipIdentity.CAPS, mini(99,roundi(100.0*_polish_elapsed/POLISH_DWELL))]
		elif _polish_held and not _polish_contact_ready:
			hint = "MOVE CLOSE AND AIM AT HUB FLOOR, WALL OR WINDOW"
		elif _can_polish_hub():
			hint = "AIM AT A HUB SURFACE AND HOLD GEAR" if touch_mode else "AIM AT A HUB SURFACE AND HOLD V TO POLISH"
	if show_pin:
		var forward: Vector3 = -player.camera.global_basis.z
		# A rider can look away from the road. Turn advice follows the
		# handlebars, not free look (or a nearly vertical first-person view).
		if player.motorcycle_active or Vector2(forward.x,forward.z).length_squared()<.01:
			forward = -player.global_basis.z
		hint = atlas.navigation_hint(player.global_position,forward,destination.is_empty())
		if is_instance_valid(_atlas_beacon) and _atlas_beacon.beyond_clip(player.camera.global_position,player.camera.far):
			destination += ("  /  " if not destination.is_empty() else "")+"DISTANT PIN"
	if hud_clear and current_range==ARENA.RangeId.WORLD:
		var guide: Dictionary = waypoint_towers.nearest_command_guide(player.global_position)
		if guide.is_empty():
			guide = arena.open_world.nearest_command_guide(player.global_position)
		if not guide.is_empty():
			var target: Vector3 = guide.target
			var offset3: Vector3 = target-player.global_position
			var horizontal := Vector2(offset3.x,-offset3.z)
			# Preserve ordinary pins when they point elsewhere; the world sign
			# is still visible and the Atlas can pin the exact boss entrance.
			var target_map: Vector2 = arena.open_world._map(target)
			if not show_pin or atlas.navigation_pin.distance_squared_to(target_map)<20.0*20.0:
				var distance := horizontal.length()
				var facing: Vector3 = -player.camera.global_basis.z
				if player.motorcycle_active or Vector2(facing.x,facing.z).length_squared()<.01:
					facing = -player.global_basis.z
				destination = String(guide.title)
				if bool(guide.climb) and guide.get("hoist",false):
					hint = "ORE HOIST / %.0f FT UP" % (float(guide.height)*3.28084) if distance<12.0 else "ORE HOIST  /  "+ATLAS.relative_direction(horizontal,facing,distance)
				elif bool(guide.climb):
					hint = "CLIMB LADDER / %.0f FT UP"%(float(guide.height)*3.28084) if distance<12.0 or player.is_ladder_climbing else "LADDER  /  "+ATLAS.relative_direction(horizontal,facing,distance)
				elif distance<=3.0 and arena.open_world.command_lift_site(player.global_position)>=0:
					var action := "VISIT COMMAND TOWER" if guide.get("secured_tower",false) else "ENTER BOSS ARENA"
					hint = ("USE" if touch_mode else "X")+"  /  "+action
				elif guide.get("terminal",false) and distance<=5.0:
					hint = "APPROACH LINK TERMINAL"
				elif distance<=5.0 and guide.get("rooftop",false):
					hint = "WALK INTO SUMMIT ARENA"
				else:
					hint = ATLAS.relative_direction(horizontal,facing,distance)
		if is_instance_valid(main_fortress) and main_fortress.progress<MAIN_FORTRESS.NAMES.size() and not show_pin:
			var offset: Vector3 = main_fortress.target(player.global_position)-player.global_position
			var distance := Vector2(offset.x,offset.z).length()
			var facing: Vector3 = -player.camera.global_basis.z
			if player.motorcycle_active or Vector2(facing.x,facing.z).length_squared()<.01:
				facing = -player.global_basis.z
			destination = "MAIN OBJECTIVE  /  "+main_fortress.title().to_upper()
			hint = ATLAS.relative_direction(Vector2(offset.x,-offset.z),facing,distance)
		# Only fill an otherwise empty HUD. Personal pins, nearby boss
		# approaches and all existing objective prompts keep their priority.
		if not is_instance_valid(main_fortress) and destination.is_empty() and hint.is_empty() and not arena.open_world.command_arena_active():
			var forward: Vector3 = -player.camera.global_basis.z
			if player.motorcycle_active or Vector2(forward.x,forward.z).length_squared()<.01:
				forward = -player.global_basis.z
			var starter: Dictionary = _starter_route.sample(arena.open_world,waypoint_towers,player.global_position,forward)
			destination = starter.get("title","")
			hint = starter.get("hint","")
	_set_navigation_text(destination,hint)
	if is_instance_valid(minimap):
		minimap.visible = hud_clear \
			and current_range in [ARENA.RangeId.WORLD, ARENA.RangeId.EXTERIOR, ARENA.RangeId.ATRIUM]

func _set_navigation_text(destination: String,hint: String) -> void:
	var changed := navigation_title.text!=destination or navigation_hint.text!=hint
	navigation_title.text = destination
	navigation_hint.text = hint
	navigation_title.visible = not destination.is_empty()
	navigation_hint.visible = not hint.is_empty()
	if changed:
		_update_navigation_layout()

func _update_navigation_layout() -> void:
	_layout_navigation_for(get_viewport().get_visible_rect().size)

func _layout_navigation_for(visible_size: Vector2) -> void:
	# The logical canvas stays wide on portrait phones. Enlarge the
	# labels rather than asking players to read four-pixel turn directions.
	var scale := clampf(visible_size.x/440.0,1.0,3.0) if visible_size.y>visible_size.x else 1.0
	var title_size := roundi(13.0*scale)
	var hint_size := roundi(14.0*scale)
	navigation_title.add_theme_font_size_override("font_size",title_size)
	navigation_hint.add_theme_font_size_override("font_size",hint_size)
	var title_font := navigation_title.get_theme_font("font")
	var hint_font := navigation_hint.get_theme_font("font")
	var wanted := maxf(360.0*scale,maxf(
		title_font.get_string_size(navigation_title.text,HORIZONTAL_ALIGNMENT_LEFT,-1,title_size).x,
		hint_font.get_string_size(navigation_hint.text,HORIZONTAL_ALIGNMENT_LEFT,-1,hint_size).x)+16.0)
	var margin := minf(320.0,visible_size.x*.28) if visible_size.x>=visible_size.y else 32.0
	var available_width := maxf(1.0,visible_size.x-minf(margin,visible_size.x*.28))
	# A minimum logical line width prevents hundreds of wrapped lines and
	# stale minimum-height constraints when returning from a tiny viewport.
	var width := minf(wanted,maxf(360.0,available_width))
	var hint_height := maxf(23.0*scale,hint_font.get_multiline_string_size(
		navigation_hint.text,HORIZONTAL_ALIGNMENT_CENTER,width,hint_size).y+6.0)
	var title_height := ceilf(maxf(20.0*scale,title_font.get_multiline_string_size(
		navigation_title.text,HORIZONTAL_ALIGNMENT_CENTER,width,title_size).y+2.0))
	navigation_title.scale = Vector2.ONE
	navigation_hint.scale = Vector2.ONE
	_dock(navigation_title,Vector2(.5,0),Vector2(-width*.5,70*scale),Vector2(width,title_height))
	# Label minimum size and pixel snapping can expand the assigned rectangle.
	# Place the next line after the actual bottom, with a small visual gap.
	var hint_top := ceilf(maxf(70*scale+title_height,navigation_title.offset_bottom))+2.0
	_dock(navigation_hint,Vector2(.5,0),Vector2(-width*.5,hint_top),Vector2(width,ceilf(hint_height)))
	# Compress the whole vertical stack, not the text rectangles, so wrapped
	# lines remain intact and a compact window still has room for notices.
	# Capture both complete logical rectangles before changing any offsets.
	# Changing a single Control offset can temporarily resize that control.
	var title_extent := navigation_title.size
	var hint_extent := navigation_hint.size
	var title_top := navigation_title.offset_top
	var gap := 2.0
	var text_height := title_extent.y+gap+hint_extent.y
	var limit := visible_size.y*.6-2.0
	var reserved := 0.0
	if is_instance_valid(boss_panel) and boss_panel.visible:
		reserved = ceilf(boss_panel.offset_top+boss_panel.size.y*boss_panel.scale.y+minf(5.0,visible_size.y*.025))
	var factor := clampf(minf(minf(limit/maxf(1.0,title_top+text_height),
		(limit-reserved)/maxf(1.0,text_height)),available_width/maxf(title_extent.x,hint_extent.x)),.001,1.0)
	var scaled_title_top := maxf(reserved,floorf(title_top*factor))
	var scaled_hint_top := ceilf(scaled_title_top+title_extent.y*factor+gap*factor)
	_dock(navigation_title,Vector2(.5,0),Vector2(-title_extent.x*.5,scaled_title_top),title_extent)
	_dock(navigation_hint,Vector2(.5,0),Vector2(-hint_extent.x*.5,scaled_hint_top),hint_extent)
	for line: Label in [navigation_title,navigation_hint]:
		line.pivot_offset = Vector2(line.size.x*.5,0)
		line.scale = Vector2.ONE*factor
	_layout_reward_notice()

func _sync_modal_directional_input() -> void:
	if is_instance_valid(player):
		var reading_map := atlas.is_visible_in_tree()
		var picking_gear := gear_wheel.is_visible_in_tree() or (is_instance_valid(utility_wheel) and utility_wheel.is_visible_in_tree())
		player.directional_input_suspended = reading_map or picking_gear
		player.atlas_forward_only = reading_map and not picking_gear

func _set_atlas_open(value: bool) -> void:
	if value and is_instance_valid(_sky_bloom) and _sky_bloom.aiming:
		return
	if atlas.visible==value or atlas.travel_loading or (value and (gear_wheel.visible or _lift_in_transit())):
		return
	if current_range==ARENA.RangeId.TUTORIAL:
		# Opening a fresh map also discards any unfinished practice attempt.
		arena.record_port_atlas_practice(player.global_position,true,not value and playing and capture_confirmed and not dead)
	atlas.practice_touch_map = value and touch_mode and current_range==ARENA.RangeId.TUTORIAL \
		and playing and capture_confirmed and not dead and arena.can_practice_port_atlas(player.global_position)
	atlas.visible = value
	atlas.travel_blocked_hint = ""
	if is_instance_valid(touch_controls):
		touch_controls.set_mode(playing and capture_confirmed and not dead,value)
	player.clear_pending_mouse_look()
	arsenal.input_suspended = value or wheel_open
	if value:
		_update_atlas_waypoints()
		# The signed tutorial return uses the ordinary Atlas travel route.
		# Opening the map still never travels without a selection.
		if arena.at_tutorial_return(player.global_position):
			atlas.focus_unlocked_waypoint(MERIDIAN_WAYPOINT)
	elif Input.is_action_pressed(&"fire"):
		fire_release_needed = true
		arsenal.active = false

func _update_atlas_waypoints() -> void:
	var origin: Vector3 = arena.open_world.spawn_at_base()
	var points: Array = [{"id":MERIDIAN_WAYPOINT,"title":ShipIdentity.ATRIUM,"map":arena.open_world._map(origin),"unlocked":true}]
	points.append_array(waypoint_towers.records())
	points.append_array(arena.open_world.command_tower_records())
	atlas.set_waypoints(points)

func _waypoint_guard_cleared(_id:StringName) -> void:
	_world_message = "GUARD DOWN / RETRIEVE SECURITY KEYCARD"
	_world_message_time = 6.0
	_update_atlas_waypoints()
	_update_score()
	_save_campaign(false)

func _waypoint_card_collected(_id:StringName) -> void:
	_world_message = "KEYCARD RECOVERED / SWIPE AT SUMMIT TERMINAL"
	_world_message_time = 5.0
	_save_campaign(false)

func _waypoint_unlocked(id: StringName) -> void:
	_world_message = "WAYPOINT UNLOCKED / "+waypoint_towers.get_title(id)
	_world_message_time = 5.0
	_update_atlas_waypoints()
	_update_score()
	_save_campaign(false)

func _use_command_lift() -> bool:
	if not player.active or player.motorcycle_active or arsenal.is_melee_active() or _lift_in_transit():
		return false
	var world = arena.open_world
	if not world.use_outpost_lift(player):
		return false
	if world.outpost_lift_carrying():
		if not world.command_arena_active():
			_last_saveable_spawn = world.command_lift_position(world._outpost_lift_site)
		_prepare_relocation()
	_lift_poll = 0.0
	return true

func _atlas_travel(id: StringName) -> void:
	if not playing or dead or not atlas.visible or atlas.travel_loading or wheel_open or arsenal.is_melee_active() or _lift_in_transit():
		return
	if arena.open_world.command_arena_active() and not arena.open_world.command_tower_can_depart():
		atlas.travel_blocked_hint = "LEAVE THE SUMMIT ARENA FIRST" if arena.open_world.active_relay_room()!=null else "RETURN TO THE COMMAND LIFT FIRST"
		atlas.queue_redraw()
		return
	if current_range==ARENA.RangeId.TUTORIAL:
		var remaining: int = arena.tutorial_dummies_remaining()
		if remaining>0:
			atlas.travel_blocked_hint = "CLEAR THE LIVE-FIRE DRILL  /  %d LEFT"%remaining
			atlas.queue_redraw()
			return
	atlas.travel_blocked_hint = ""
	var world: Node3D = arena.open_world
	var tower_site: int = world.command_tower_waypoint_site(id)
	var landing: Vector3 = world.spawn_at_base() if id==MERIDIAN_WAYPOINT else waypoint_towers.landing(id)
	if tower_site>=0:
		landing=world.command_lift_position(tower_site)
	if not landing.is_finite():
		return
	atlas.travel_loading = true
	atlas.queue_redraw()
	var arena_was_streaming: bool = arena.is_physics_processing()
	var player_was_active: bool = player.active
	arena.set_physics_process(false)
	player.active = false
	arsenal.active = false
	var prepared: bool = await arena.open_world.prepare_travel_ground(landing,func() -> bool: return playing and atlas.visible and not dead,true)
	atlas.travel_loading = false
	arena.set_physics_process(arena_was_streaming and (playing or not OS.has_feature("web")))
	if playing and capture_confirmed and not dead:
		player.active = player_was_active
	if not prepared or not playing or dead:
		return
	_prepare_relocation()
	if world.command_tower_can_depart():
		world.close_command_arena()
	world.update_view(landing,false,true)
	var checkpoint := landing
	if tower_site>=0:
		var summit: Vector3 = world.command_tower_arrival(tower_site)
		if summit.is_finite():
			landing=summit
	player.relocate_player(landing)
	_last_saveable_spawn = checkpoint
	fire_release_needed = true
	arsenal.active = false
	_sync_zone()
	_world_message = "COMMAND TOWER ARRIVAL" if tower_site>=0 else "WAYPOINT ARRIVAL"
	_world_message_time = 3.0
	_update_score()
	_save_campaign(false)


func _restore_campaign_world() -> void:
	if _campaign.is_empty():
		return
	var world = arena.open_world
	world._defeated.merge(SAVE.as_dictionary(_campaign.get("defeated",{})),true)
	world._secured.merge(SAVE.as_dictionary(_campaign.get("secured",{})),true)
	world._fort_wounds.merge(SAVE.as_dictionary(_campaign.get("wounded",{})),true)
	world._commander_hp.merge(SAVE.as_dictionary(_campaign.get("boss_health",{})),true)
	world._fort_damage.merge(SAVE.as_dictionary(_campaign.get("damage",{})),true)
	var unlocked: Variant = _campaign.get("waypoints",[])
	if unlocked is Array:
		waypoint_towers.set_unlocked(unlocked)
	var ready_relays:Variant=_campaign.get("relay_pending",[])
	if ready_relays is Array:
		waypoint_towers.set_pending(ready_relays,SAVE.as_dictionary(_campaign.get("relay_dropped_cards",{})))
	var removed_fauna: Variant = _campaign.get("wildlife_defeated",[])
	if removed_fauna is Array:
		wildlife.set_defeated(removed_fauna)

func _campaign_landing() -> Vector3:
	var world = arena.open_world
	if not _campaign.is_empty():
		var position: Vector3 = _campaign.position
		if world.contains_position(position) and position.y>=-4.0 and absf(position.y)<=1400.0:
			if SAVE.number(_campaign.get("fort_layout_epoch",0),0)<world.FORT_LAYOUT_EPOCH:
				position = world.relocate_legacy_checkpoint(position)
			if SAVE.number(_campaign.get("ghostlight_layout_epoch",0),0)<world.GHOSTLIGHT_LAYOUT_EPOCH:
				position = world.relocate_previous_ghostlight_checkpoint(position)
			const TWIN_KEELS_TRACK_EPOCH := 3
			var room_epoch: float = SAVE.number(_campaign.get("meridian_rooms_epoch",0),0)
			var legacy_rooms := room_epoch<ARENA.MERIDIAN_ROOMS_EPOCH
			# Use the original track cutover, independent of future room changes.
			# A valid older racer should not hit the broad former-room fallback.
			if room_epoch<TWIN_KEELS_TRACK_EPOCH:
				var old_track := _recover_legacy_meridian_oval(position)
				if old_track.is_finite():
					return old_track
			if SAVE.number(_campaign.get("meridian_ramp_epoch",0),0)<world.base.CHECKPOINT_EPOCH:
				position = _migrate_meridian_checkpoint(position)
			position = world.base.recover_north_ramp_checkpoint(position)
			if legacy_rooms:
				position = arena.recover_meridian_room_checkpoint(position)
			if not bool(_campaign.get("cinder_crown_layout",false)):
				position = world.recover_retired_overworld_checkpoint(position)
			return world.base.recover_racetrack_checkpoint(position)
	return world.spawn_at_base()

# The old centered oval (through Field Test 333) and its first round
# replacement (334) used the same 37 m floor on the carrier transform.
# Room epoch 3 starts the displaced Twin Keels ring; never shift its saves.
func _recover_legacy_meridian_oval(world_position: Vector3) -> Vector3:
	const TWIN := preload("res://scripts/meridian_twin_keels.gd")
	var base: Node3D = arena.open_world.base
	var hub: Node3D = base._new_hub
	if not is_instance_valid(hub):
		return Vector3.INF
	var previous := base.to_local(world_position)
	if absf(previous.y-37.0)>.26:
		return Vector3.INF
	var horizontal := Vector2(previous.x,previous.z)
	var oval_radius := Vector2(maxf(0.0,absf(previous.x)-44.0),previous.z).length()
	var circle_radius := horizontal.length()
	var old_oval := oval_radius>=44.90 and oval_radius<=75.10
	var old_circle := circle_radius>=44.90 and circle_radius<=75.10
	var old_pit := previous.x>=-.10 and previous.x<=36.10 and previous.z>=-45.10 and previous.z<=-4.15
	# The old upper cabin and its infield apron don't have a corresponding
	# place in the new infield. Use the real elevated port apron outside
	# the moving platform and its automatic gate.
	if old_pit and not old_oval and not old_circle:
		return hub.to_global(Vector3(-76.0,TWIN.TRACK_Y+.055,0.0))
	if not old_oval and not old_circle:
		return Vector3.INF
	var radius := clampf(oval_radius if old_oval else circle_radius,TWIN.ROAD_INNER+2.0,TWIN.ROAD_OUTER-2.0)
	var projected := horizontal.normalized()*radius
	return hub.to_global(Vector3(projected.x,TWIN.TRACK_Y+.055,projected.y))

# v0.143 and older stored absolute X/Y/Z. Translate elevated structure
# checkpoints once, but do not change Basin pavement, travel, or rewards.
func _migrate_meridian_checkpoint(position: Vector3) -> Vector3:
	var base: Node3D = arena.open_world.base
	var rise: float = base.FLIGHT_RISE
	var legacy := base.to_local(position+Vector3.UP*rise)
	var ramp_top: Vector3 = base.RAMP_TOP
	var old_foot: Vector3 = base.LEGACY_RAMP_FOOT
	if absf(legacy.x)<base.RAMP_WIDTH*.5 and legacy.z>=ramp_top.z-.15 and legacy.z<=old_foot.z:
		var t := clampf(inverse_lerp(ramp_top.z,old_foot.z,legacy.z),0.0,1.0)
		var rise_contact := ramp_top.lerp(old_foot,t)
		if absf(legacy.y-rise_contact.y)<.32:
			var new_contact: Vector3 = ramp_top.lerp(base.RAMP_FOOT,t)
			return base.to_global(new_contact+Vector3(legacy.x,maxf(0.02,legacy.y-rise_contact.y),0))
	if absf(legacy.x)<base.RAMP_WIDTH*.5 and legacy.z>old_foot.z and legacy.z<base.RAMP_FOOT.z and absf(legacy.y)<.35:
		# Old arrival saves in the part now crossed by the ramp should
		# continue on the same plaza, not spawn beneath the entrance.
		return base.to_global(Vector3(legacy.x,base.RAMP_FOOT.y+.035,base.RAMP_APRON_END+.4))
	var shifted := position+Vector3.UP*rise
	var zone: int = arena.zone_at(shifted)
	if zone in [ARENA.RangeId.ATRIUM,ARENA.RangeId.TUTORIAL,ARENA.RangeId.PLATES,ARENA.RangeId.ROBOTS,ARENA.RangeId.RACETRACK]:
		return shifted
	if _checkpoint_in_meridian_hull(shifted):
		return shifted
	# Roofs and walkable fixtures are outside room zones. Require an exact
	# elevated structural support below the projected feet, not a nearby tile.
	if absf(legacy.x)<171.0 and absf(legacy.z)<118.0 and legacy.y>=base.DECK_TOP-.15:
		var probe := PhysicsRayQueryParameters3D.create(shifted+Vector3.UP*.12,shifted-Vector3.UP*.24,1,[player.get_rid()])
		var hit: Dictionary = player.get_world_3d().direct_space_state.intersect_ray(probe)
		var collider := hit.get("collider") as Node
		if is_instance_valid(collider) and (base.is_ancestor_of(collider) \
				or (arena.is_ancestor_of(collider) and not arena.open_world.is_ancestor_of(collider))):
			return shifted
	return position

# Repair only a checkpoint embedded in Meridian's solid hull. A small
# crouched probe avoids misclassifying a valid low-clearance or deck save.
func _checkpoint_in_meridian_hull(feet: Vector3) -> bool:
	var base: Node3D = arena.open_world.base
	if not is_instance_valid(base):
		return false
	var legacy := base.to_local(feet)
	var legacy_bounds := absf(legacy.x)<=64.0 and absf(legacy.z)<=41.0 and legacy.y>=5.0 and legacy.y<=24.0
	var hull := base.get_node_or_null("HoverStationCollision") as StaticBody3D
	var hub: Node3D = base._new_hub
	var modern_bounds := false
	if is_instance_valid(hub):
		var local := hub.to_local(feet)
		# Hull, glass bridges and lift landings form one station, but the
		# distant Basin must not pay for a physics query on every Continue.
		modern_bounds = absf(local.x)<=118.0 and local.z>=-113.0 and local.z<=152.0 and local.y>=hub.dry_ramp_foot().y-.25 and local.y<=34.0
	if not (legacy_bounds and is_instance_valid(hull)) and not modern_bounds:
		return false
	var shape := CapsuleShape3D.new()
	var probe := PhysicsShapeQueryParameters3D.new()
	probe.shape=shape
	probe.exclude=[player.get_rid()]
	var space: PhysicsDirectSpaceState3D = player.get_world_3d().direct_space_state
	if legacy_bounds and is_instance_valid(hull):
		# The pre-Twin-Keels body has no per-wall metadata.
		shape.radius = PLAYER.BODY_RADIUS*.92
		shape.height = PLAYER.CROUCH_HEIGHT-.04
		probe.transform=Transform3D(Basis.IDENTITY,feet+Vector3.UP*(.07+shape.height*.5))
		probe.collision_mask=hull.collision_layer
		for hit: Dictionary in space.intersect_shape(probe,16):
			if hit.get("collider")==hull:
				return true
	if not modern_bounds:
		return false
	# A smaller core above the feet proves penetration, not touch contact.
	# Only tagged, upright shell panels/glazing qualify. Road and stair
	# contacts, beams under the player's feet, equipment and lift movement
	# must not invalidate otherwise walkable checkpoint positions.
	shape.radius=PLAYER.BODY_RADIUS*.70
	shape.height=.60
	probe.transform=Transform3D(Basis.IDENTITY,feet+Vector3.UP*.66)
	probe.collision_mask=1
	var temporary_gate := hub.get_node_or_null("PortGlassLift/UpperLiftGateBody")
	for hit: Dictionary in space.intersect_shape(probe,24):
		var body := hit.get("collider") as StaticBody3D
		if not is_instance_valid(body) or body is AnimatableBody3D or body==temporary_gate or not hub.is_ancestor_of(body):
			continue
		var owner := body.shape_owner_get_owner(body.shape_find_owner(int(hit["shape"]))) as CollisionShape3D
		if not is_instance_valid(owner) or not owner.shape is BoxShape3D:
			continue
		var kind: StringName = owner.get_meta(&"hub_polish_kind",&"")
		var box := owner.shape as BoxShape3D
		if kind in [&"wall",&"window"] and box.size.y>=1.25 and owner.global_basis.y.normalized().dot(Vector3.UP)>.98:
			return true
	return false

func _resolved_campaign_landing() -> Vector3:
	var landing: Vector3 = waypoint_towers.recover_interior_checkpoint(_campaign_landing())
	return arena.open_world.spawn_at_base() if _checkpoint_in_meridian_hull(landing) else landing


func _load_campaign_player() -> bool:
	if _campaign.is_empty():
		return false
	_prepare_relocation()
	var landing := _resolved_campaign_landing()
	arena.open_world.update_view(landing,false,true)
	waypoint_towers.update_view(landing,true)
	player.relocate_player(landing+Vector3.UP*0.06)
	_last_saveable_spawn = landing
	atlas.note_exploration(landing)
	player.health = clampf(SAVE.number(_campaign.get("health",100.0),100.0),1.0,100.0)
	player.shield_kills = clampi(int(SAVE.number(_campaign.get("shield_kills",0),0)),0,PLAYER.SHIELD_KILL_COST)
	arsenal.super_charge = clampf(SAVE.number(_campaign.get("super_charge",0),0),0.0,ARSENAL.SUPER_CHARGE_MAX)
	var ammo: Variant = _campaign.get("ammo",[])
	if ammo is Array:
		for i in mini(ammo.size(),arsenal.magazines.size()):
			arsenal.magazines[i] = clampi(int(SAVE.number(ammo[i],0)),0,int(ARSENAL.WEAPONS[i].capacity))
	arsenal.select_weapon(clampi(int(SAVE.number(_campaign.get("weapon",0),0)),0,3))
	_health_changed(player.health)
	_sync_zone()
	return true

func _tick_autosave(delta: float) -> void:
	if is_instance_valid(_vr_intro) or _vr_departure:
		return
	if not playing or not capture_confirmed or dead or _clearing_save or _lift_in_transit() or arena.open_world.command_arena_active():
		return
	atlas.note_exploration(player.global_position)
	_autosave_elapsed = minf(AUTOSAVE_INTERVAL,_autosave_elapsed+delta)
	if not player.is_on_floor() or player.is_swimming or player.global_position.y<-4.0 or arsenal.is_melee_active():
		return
	_last_saveable_spawn = player.global_position
	if _autosave_elapsed>=AUTOSAVE_INTERVAL:
		_save_campaign(false)
		# On storage failure do not retry a synchronous write every frame.
		_autosave_elapsed=0.0

func _flush_web_save() -> void:
	if OS.has_feature("web") and JavaScriptBridge.has_method(&"force_fs_sync"):
		JavaScriptBridge.call(&"force_fs_sync")

func _save_campaign(manual: bool) -> bool:
	if is_instance_valid(_vr_intro) or _vr_departure or _workshop_transit or is_instance_valid(_surface_workshop):
		return false
	if not started or dead or _clearing_save:
		if manual:
			subhead.text = "DEPLOY BEFORE SAVING"
		return false
	var world = arena.open_world
	var checkpoint: Vector3 = _last_saveable_spawn if _last_saveable_spawn.is_finite() else world.spawn_at_base()
	if is_instance_valid(atlas):
		atlas.note_exploration(checkpoint)
	var bosses: Dictionary = world._commander_hp.duplicate()
	if not world.command_arena_active() and is_instance_valid(world._commander) and world._commander.enabled:
		bosses[world._commander_site] = world._commander.health
	var data := {
		"atlas_pin":atlas.checkpoint_pin() if is_instance_valid(atlas) else {},
		"atlas_exploration":atlas.checkpoint_exploration() if is_instance_valid(atlas) else PackedByteArray(),
		"cinder_crown_progress":main_fortress.progress if is_instance_valid(main_fortress) else 0,
		"cinder_crown_layout":is_instance_valid(main_fortress),
		"position":checkpoint,"meridian_ramp_epoch":world.base.CHECKPOINT_EPOCH,"meridian_rooms_epoch":ARENA.MERIDIAN_ROOMS_EPOCH,"fort_layout_epoch":world.FORT_LAYOUT_EPOCH,"ghostlight_layout_epoch":world.GHOSTLIGHT_LAYOUT_EPOCH,"health":player.health,"shield_kills":player.shield_kills,"super_charge":arsenal.super_charge,
		"surface_age_seconds":_surface_age.checkpoint(),"surface_hub_age_seconds":_surface_age.hub_checkpoint(),
		"weapon":arsenal.slot,"ammo":arsenal.magazines.duplicate(),
		"waypoints":waypoint_towers.unlocked_ids(),"relay_pending":waypoint_towers.pending_ids(),"relay_dropped_cards":waypoint_towers.dropped_cards(),"wildlife_defeated":wildlife.defeated_ids(),"defeated":world._defeated.duplicate(),
		"secured":world._secured.duplicate(),"wounded":world._fort_wounds.duplicate(),
		"boss_health":bosses,"damage":world._fort_damage.duplicate(true)}
	var changed := data!=_campaign
	var ok := not changed or SAVE.write(campaign_save_path,data)
	if ok:
		_campaign = data
		_autosave_elapsed=0.0
		if changed:
			_flush_web_save()
	if manual:
		subhead.text = "CHECKPOINT SAVED" if ok else "SAVE FAILED"
	return ok

func _manual_save_pressed() -> void:
	_save_campaign(true)

func _target_down() -> void:
	_update_score()

func _robot_down() -> void:
	_update_score()

func _wall_opened() -> void:
	_update_score()

func _update_score() -> void:
	target_hits = 0
	robot_hits = 0
	var nearby_targets: Array = arena.zone_targets(current_range)
	for plate in nearby_targets:
		if plate.gone:
			target_hits += 1
	var nearby_bots: Array = arena.zone_enemies(current_range)
	for bot in nearby_bots:
		if not bot.enabled:
			robot_hits += 1
	var missing_cells := 0
	var total_cells := 0
	for wall in arena.zone_barriers(current_range):
		missing_cells += wall.broken_cell_count
		total_cells += wall.cells.size()
	breached = missing_cells > 0
	robot_down = not nearby_bots.is_empty() and robot_hits == nearby_bots.size()
	if not is_instance_valid(score_label):
		return
	var zone_name := meridian_zone_title(current_range)
	var plates := "PLATES %d/%d" % [target_hits, nearby_targets.size()]
	var threats := "%s %d/%d" % ["REMNANTS" if current_range in [ARENA.RangeId.WORLD,ARENA.RangeId.EXTERIOR] else "DUMMIES", robot_hits, nearby_bots.size()]
	if current_range == ARENA.RangeId.WORLD:
		var site_name: String = arena.open_world.current_site_title()
		var relay: String = arena.open_world.survey_at(player.global_position)
		var command: String = arena.open_world.command_lift_prompt(player.global_position)
		var displayed_area: int = int(arena.open_world.map_area_sq_miles()) if arena.open_world.has_method(&"map_area_sq_miles") else 40
		var status := threats if not nearby_bots.is_empty() and site_name != ShipIdentity.EXCHANGE else "%d SQ MI"%displayed_area
		if not relay.is_empty():
			status = relay
		if not command.is_empty():
			status = command
		if _world_message_time>0.0:
			status = _world_message
		else:
			var relay_id: StringName = waypoint_towers.nearest_locked(player.global_position)
			if relay_id!=&"" and command.is_empty():
				status = "RELAY READY / HACK SUMMIT TERMINAL" if relay_id in waypoint_towers.pending_ids() else "RELAY LOCKED / DEFEAT SUMMIT COMMANDER"
		var controls := "M  /  ATLAS"
		if not commander_rewards.is_empty():
			controls += "   HOLD B / GEAR WHEEL" if not touch_mode else "   HOLD KIT / GEAR WHEEL"
		if reward_mode in [&"grapple",&"motorcycle",&"glider"]:
			controls += "   V / USE"
		score_label.text = site_name + "  /  " + status + "\n" + controls
	elif current_range == ARENA.RangeId.TUTORIAL:
		score_label.text = "%s  /  %s\n%s" % [zone_name, plates, threats]
	elif current_range == ARENA.RangeId.RACETRACK:
		var instructions: String = ("KIT / EQUIP   GEAR / RIDE" if touch_mode else "B / EQUIP BIKE   V / RIDE") if commander_rewards.has(&"motorcycle") else (arena.open_world.MOTORCYCLE_DISPLAY_NAME+": GHOSTLIGHT STOOP")
		if player.motorcycle_active:
			instructions = "STICK / UP: THROTTLE  DOWN: BRAKE, THEN REVERSE" if touch_mode else "W / THROTTLE  A D / TURN  S / BRAKE, THEN REVERSE"
		score_label.text = (ShipIdentity.CAPS + " TRACK  /  %s
%s")%[threats,instructions]
	elif current_range == ARENA.RangeId.ATRIUM:
		score_label.text = ShipIdentity.ATRIUM + "
PORT TRAINING  /  STARBOARD MUSEUM  /  RAMP EXIT"
	else:
		score_label.text = "%s  /  %s" % [zone_name, plates if current_range == ARENA.RangeId.PLATES else threats]
	if breached:
		var divider := "   •   " if current_range == ARENA.RangeId.TUTORIAL else "\n"
		score_label.text += divider + "%d/%d CELLS OUT" % [missing_cells, total_cells]

func _health_changed(value: float) -> void:
	if is_instance_valid(hp):
		hp.text = "HP %03d" % ceili(maxf(0.0, value))
		hp.modulate = Color("#ff8873") if value < 35.0 else PAPER
	if is_instance_valid(health_bar):
		health_bar.value = value
		health_bar.modulate = Color("#ff6655") if value<35.0 else Color("#91e5c8")
	if is_instance_valid(damage_feedback):
		damage_feedback.set_life(value)

func _damage_received(amount: float, bearing: Vector2) -> void:
	if is_instance_valid(damage_feedback):
		damage_feedback.impact(amount,bearing)
	var now := Time.get_ticks_msec()
	if is_instance_valid(arsenal) and now-_last_wound_sound>=155:
		_last_wound_sound = now
		arsenal.play_player_wound(player.health<35.0)

func _player_died() -> void:
	arena.open_world.abort_outpost_lift()
	arena.open_world.clear_pursuers()
	dead = true
	_pause(true)

func _start_campaign_from_title() -> void:
	if _clearing_save or _world_entry_loading:
		return
	if not started and _campaign.is_empty():
		_vr_intro=VR_PRACTICE.new()
		add_child(_vr_intro)
		_vr_intro.build()
		_start(false)
		player.reset_player(_vr_intro.start_position())
		arsenal.observing = true
		hud.hide()
		if DisplayServer.get_name()!="headless" or _force_hanna_boot_for_test:
			_show_hanna_boot()
		return
	if not started and _has_world_entry_cover():
		await _cover_world_entry(_resolved_campaign_landing(),func() -> void: _start())
	else:
		_start()


func _has_world_entry_cover() -> bool:
	return _force_world_entry_cover_for_test or (OS.has_feature("windows") and DisplayServer.get_name()!="headless")


func _cover_world_entry(landing: Vector3, enter: Callable, from_vr := false) -> void:
	if _world_entry_loading:
		return
	_world_entry_loading = true
	_world_entry_lost_focus = false
	_boot_report_busy = true
	var previously_active: bool = player.active
	player.active = false
	_create_desktop_boot_cover("DesktopWorldEntry")
	_startup_stage("Preparing the world")
	# Leave 3D enabled behind the opaque cover so the first actual world
	# draws land before control is handed over.
	await get_tree().process_frame
	await get_tree().process_frame
	await arena.open_world.prepare_travel_ground(landing,func() -> bool: return is_inside_tree() and _world_entry_loading)
	_startup_stage("Entering the world")
	enter.call()
	# Advance nearby scenery without exposing the initial hitch or
	# running player simulation. Don't wait for the entire horizon.
	for i in 5:
		await get_tree().process_frame
		arena.open_world.update_view(landing,false)
	await get_tree().process_frame
	_desktop_boot_layer.hide()
	_desktop_boot_layer.queue_free()
	_desktop_boot_layer = null
	_desktop_boot_status = null
	_boot_report_busy = false
	_world_entry_loading = false
	if _world_entry_lost_focus and playing:
		_pause(false)
	elif from_vr and playing and capture_confirmed:
		player.active = previously_active
	if _boot_report_requested:
		_open_context_report("World Entry / Loading",true,_boot_report_photo)


func _show_hanna_boot() -> void:
	# reset_player() makes the actor active; the terminal owns entry instead.
	player.active = false
	_hanna_boot = CanvasLayer.new()
	_hanna_boot.layer = 75
	add_child(_hanna_boot)
	var terminal := HANNA_BOOT.new()
	terminal.completed.connect(_close_hanna_boot.bind(true))
	_hanna_boot.add_child(terminal)
	if is_instance_valid(touch_controls):
		touch_controls.set_mode(false,false)
	# Keep the existing capture gesture in Web builds, where capture
	# cannot be reacquired after voiceover except during player input.
	if not OS.has_feature("web"):
		Input.mouse_mode = Input.MOUSE_MODE_VISIBLE

func _close_hanna_boot(enter_practice: bool) -> void:
	if not is_instance_valid(_hanna_boot):
		return
	_hanna_boot.hide()
	_hanna_boot.queue_free()
	_hanna_boot = null
	if enter_practice and playing and not touch_mode and not OS.has_feature("web"):
		Input.mouse_mode = Input.MOUSE_MODE_CAPTURED

func _tick_vr_practice(delta: float) -> void:
	if is_instance_valid(_hanna_boot):
		return
	_update_capture(delta)
	if not playing or not capture_confirmed:
		return
	if is_instance_valid(touch_controls):
		touch_controls.set_mode(true,false)
	var feet: Vector3 = player.global_position
	if _vr_intro.outside(feet):
		player.relocate_player(_vr_intro.start_position())
		return
	if _vr_intro.update_progress(feet,not player.is_on_floor(),touch_mode):
		_begin_vr_pod_departure()

func _discard_vr_practice() -> void:
	_close_hanna_boot(false)
	if is_instance_valid(_vr_intro):
		_vr_intro.queue_free()
	_vr_intro = null

func _begin_vr_pod_departure() -> void:
	if _has_world_entry_cover():
		var quarters := _crew_quarters()
		var landing: Vector3 = quarters.first_wake_feet() if is_instance_valid(quarters) else arena.open_world.spawn_at_base()
		await _cover_world_entry(landing,_depart_vr_to_pod,true)
	else:
		_depart_vr_to_pod()


func _depart_vr_to_pod() -> void:
	_discard_vr_practice()
	var quarters := _crew_quarters()
	if not is_instance_valid(quarters):
		_deploy_base(false)
		_save_campaign(false)
		hud.show()
		return
	if not is_instance_valid(_bunk_eyelids):
		_build_pod_rest_ui()
	player.relocate_player(quarters.first_wake_feet())
	player.rotation.y = quarters.rest_door_yaw()
	player._reset_view_samples()
	player.set_finisher_locked(true)
	arsenal.observing = true
	arsenal.input_suspended = true
	arsenal.active = false
	_vr_departure = true
	_bunk_entry_phase = 4
	_bunk_entry_stall = 0.0
	# Reuse the real post-rest door and collision-aware departure.
	# Training doesn't advance the clock or reset the campaign world.
	_bunk_environment_was_active = true
	quarters.set_pod_open(true)
	if is_instance_valid(touch_controls):
		touch_controls.set_mode(false,false)

func _commit_vr_pod_exit(quarters: Node3D) -> void:
	_vr_departure = false
	if playing and capture_confirmed and not dead:
		arena.set_physics_process(true)
		arena.set_ai_active(true)
		wildlife.set_habitat_paused(false)
	if not is_instance_valid(quarters):
		_deploy_base(false)
	elif quarters.pod_contains_feet(player.global_position):
		# Cancellation, focus loss or a blocked animation must never save
		# inside the chamber or leave a locked first-run character.
		player.relocate_player(quarters.rest_exit_point(player.global_position))
		player.rotation.y = quarters.rest_door_yaw()
		player._reset_view_samples()
	_last_saveable_spawn = player.global_position
	_world_message = "WELCOME TO THE " + ShipIdentity.CAPS
	_world_message_time = 3.0
	_sync_zone()
	_save_campaign(false)

func _start(use_world_entry: bool = true) -> void:
	if _clearing_save:
		return
	if is_instance_valid(_jukebox_card) and _jukebox_card.visible:
		_jukebox_card.hide()
		menu_card.show()
	var new_run := not started and _campaign.is_empty() and use_world_entry
	if is_instance_valid(damage_feedback):
		damage_feedback.clear_impacts()
	if dead:
		if use_world_entry:
			_deploy_base(true)
		else:
			_reset()
	elif not started and use_world_entry:
		if not _load_campaign_player():
			_deploy_base(true)
	started = true
	dead = false
	playing = true
	_apply_visual_style()
	arming_delay = ARM_DELAY
	capture_wait = CAPTURE_GRACE
	capture_confirmed = false
	fire_release_needed = Input.is_action_pressed(&"fire")
	menu.hide()
	hud.visible = not is_instance_valid(_vr_intro)
	player.active = false
	arena.set_ai_active(false)
	arsenal.active = false
	play_button.release_focus()
	if touch_mode:
		Input.mouse_mode = Input.MOUSE_MODE_VISIBLE
	else:
		Input.mouse_mode = Input.MOUSE_MODE_CAPTURED
	if is_instance_valid(_hanna_boot):
		_hanna_boot.get_child(0).set_suspended(false)
		if not OS.has_feature("web"):
			Input.mouse_mode = Input.MOUSE_MODE_VISIBLE
	if OS.has_feature("web"):
		get_viewport().disable_3d = false
	if new_run:
		_save_campaign(false)

func _update_capture(delta: float) -> void:
	var captured: bool = touch_mode or Input.mouse_mode == Input.MOUSE_MODE_CAPTURED or DisplayServer.get_name() == "headless"
	_apply_capture_state(delta, captured)

func _apply_capture_state(delta: float, captured: bool) -> void:
	if not captured:
		capture_wait -= delta
		if capture_confirmed or capture_wait <= 0.0:
			var failed_to_capture := not capture_confirmed
			_pause(false)
			if failed_to_capture:
				subhead.text = "Click Resume to give the game mouse control."
		return
	if not capture_confirmed:
		capture_confirmed = true
		player.active = true
		var campaign_play := not is_instance_valid(_surface_workshop) and not is_instance_valid(_vr_intro)
		arena.set_physics_process(campaign_play)
		if OS.has_feature("web") and campaign_play:
			print("CRACKSHOT WEB BOOT: deployed into ", meridian_zone_title(current_range))
		arena.set_environment_motion_active(campaign_play)
		arena.set_ai_active(campaign_play)
		wildlife.set_habitat_paused(not campaign_play)
		if not campaign_play and _workshop_resume_optics:
			_workshop_resume_optics = false
			if _can_use_binoculars():
				_set_binoculars(true)
	arming_delay = maxf(0.0, arming_delay - delta)
	if fire_release_needed and not Input.is_action_pressed(&"fire"):
		fire_release_needed = false
	arsenal.active = not is_instance_valid(_vr_intro) and not is_instance_valid(_surface_workshop) and arming_delay <= 0.0 and not fire_release_needed and not player.motorcycle_active

func _notification(what: int) -> void:
	if what in [NOTIFICATION_APPLICATION_FOCUS_IN,NOTIFICATION_APPLICATION_RESUMED]:
		if _world_entry_loading:
			_world_entry_lost_focus = false
		if _workshop_transit:
			_workshop_focus_lost = false
			_enable_workshop_passenger()
	if what in [NOTIFICATION_APPLICATION_FOCUS_OUT,NOTIFICATION_APPLICATION_PAUSED]:
		_screen_report_press = -1
		if _workshop_transit:
			_workshop_focus_lost = true
			player.active = false
			if is_instance_valid(touch_controls):
				touch_controls.set_mode(false,false)
			return
		if _world_entry_loading:
			_world_entry_lost_focus = true
			return
	if what in [NOTIFICATION_APPLICATION_FOCUS_OUT,NOTIFICATION_APPLICATION_PAUSED] and playing and not _context_report_open:
		_pause(false)
	elif what==NOTIFICATION_WM_CLOSE_REQUEST and playing and not dead:
		_save_campaign(false)

func _reset() -> void:
	_tutorial_return_elapsed = 0.0
	_last_training_room = -1
	_training_exit_timers.clear()
	arsenal.reset_arsenal()
	arena.reset_arena()
	player.reset_player(arena.spawn_point)
	current_range = -1
	_sync_zone()
	_update_score()
	dead = false
	_health_changed(player.health)

func _install_workshop_top_lift() -> void:
	var hub: Node3D = arena.open_world.base._new_hub
	if not is_instance_valid(hub):
		return
	_workshop_top_lift = WorkshopElevator.new()
	_workshop_top_lift.name = "WorkshopElevator"
	_workshop_top_lift.position = WORKSHOP_TOP_POINT
	hub.add_child(_workshop_top_lift)
	_workshop_top_lift.set_status("UNDERGROUND WORKSHOP")
	_workshop_top_lift.set_doors(true)


func _workshop_underground_origin() -> Vector3:
	var world: Node3D = arena.open_world
	var hub: Node3D = world.base._new_hub
	var plan := hub.to_global(Vector3(-45.0,0,-20.0))
	# Include both galleries, their connecting hall and the tall infrastructure wing.
	var footprint := Rect2(-115,-115,310,320)
	var low := INF
	var columns := ceili(footprint.size.x/8.0)
	var rows := ceili(footprint.size.y/8.0)
	for row in rows+1:
		for column in columns+1:
			var offset := footprint.position+footprint.size*Vector2(float(column)/columns,float(row)/rows)
			var surface: float = world._rendered_height(world._map(plan+Vector3(offset.x,0,offset.y)))
			low = minf(low,surface)
	plan.y = low-20.0
	return plan


func _ready_workshop_station() -> WorkshopElevator:
	if not playing or not capture_confirmed or not player.active or dead or atlas.visible or wheel_open \
		or gear_wheel.visible or utility_wheel.visible or player.motorcycle_active or _workshop_directory_open() \
		or _workshop_transit or _world_entry_loading or is_instance_valid(_vr_intro):
		return null
	var station := _workshop_lower_lift if is_instance_valid(_surface_workshop) else _workshop_top_lift
	if not is_instance_valid(station) or not station.doors_fully_open():
		return null
	var feet := station.to_local(player.global_position)
	if absf(feet.x)<1.22 and absf(feet.y)<.38 and feet.z>-.94 and feet.z<1.28:
		return station
	return null


func _begin_workshop_transit() -> void:
	_workshop_transit = true
	_workshop_focus_lost = false
	_boot_report_busy = true
	player.active = false
	player.clear_pending_mouse_look()
	arsenal.active = false
	arena.set_physics_process(false)
	arena.set_ai_active(false)
	wildlife.set_habitat_paused(true)
	if is_instance_valid(touch_controls):
		touch_controls.set_mode(false,false)
	lift_hint.hide()
	hud.hide()


func _workshop_cabin_feet(local_feet: Vector3) -> Vector3:
	# Leave a margin for the entire capsule, the handrails and the moving
	# leaves even while the actual doorway is still closing/opening.
	return Vector3(clampf(local_feet.x,-1.26,1.26),.035,clampf(local_feet.z,-1.23,1.24))


func _workshop_passenger_pose(station: WorkshopElevator) -> Vector3:
	var local := station.to_local(player.global_position)
	return Vector3(local.x,wrapf(player.rotation.y-station.global_rotation.y,-PI,PI),local.z)


func _enable_workshop_passenger() -> void:
	if _workshop_focus_lost or not is_instance_valid(_workshop_ride_station):
		return
	player.set_lift_passenger(true)
	player.directional_input_suspended = false
	player.atlas_forward_only = false
	player.active = true
	if is_instance_valid(touch_controls):
		touch_controls.set_elevator_mode(true)
		touch_controls.set_mode(touch_mode,false)


func _place_workshop_passenger(station: WorkshopElevator,pose: Vector3,pitch: float) -> void:
	_workshop_ride_station = station
	player.relocate_player(station.to_global(_workshop_cabin_feet(Vector3(pose.x,0.,pose.z))))
	player.rotation.y = station.global_rotation.y+pose.y
	player._pitch = pitch
	player._head.rotation.x = pitch
	player._reset_view_samples()
	_enable_workshop_passenger()


func _tick_workshop_passenger(delta: float) -> void:
	if _workshop_focus_lost or not is_instance_valid(_workshop_ride_station) or not player.lift_passenger:
		return
	var station := _workshop_ride_station
	var local: Vector3 = station.to_local(player.global_position)
	var wish: Vector3 = station.global_basis.inverse()*player.lift_walk_wish()
	player.global_position = station.to_global(_workshop_cabin_feet(local+wish*WORKSHOP_CABIN_WALK_SPEED*delta))
	player._update_view_samples_after_motion(delta)


func _workshop_motion_cue(station: WorkshopElevator,direction: int,started_usec: int=0) -> void:
	if station.has_method(&"set_travel_cue"):
		var elapsed := (Time.get_ticks_usec()-started_usec)/1000000.0 if started_usec>0 else 0.0
		station.call(&"set_travel_cue",direction,elapsed)


func _wait_for_workshop_minimum(started_usec: int, started_frame: int) -> void:
	var deadline_usec := started_usec + int(WORKSHOP_TRANSIT_MIN_SECONDS*1000000.0)
	var deadline_frame := started_frame + ceili(WORKSHOP_TRANSIT_MIN_SECONDS*Engine.physics_ticks_per_second)
	var control_beat_end := Engine.get_physics_frames()+ceili(WORKSHOP_CONTROL_BEAT_SECONDS*Engine.physics_ticks_per_second)
	# Loading still counts toward the minimum. If it took nearly the whole
	# ride, leave a short playable beat before opening the destination.
	# Headless fixed-FPS fixtures can otherwise finish in simulated time.
	var headless := DisplayServer.get_name()=="headless"
	while Engine.get_physics_frames()<control_beat_end or (Time.get_ticks_usec()<deadline_usec \
		and (not headless or Engine.get_physics_frames()<deadline_frame)):
		await get_tree().physics_frame


func _finish_workshop_transit() -> void:
	_workshop_transit = false
	_workshop_ride_station = null
	_boot_report_busy = false
	player.set_lift_passenger(false)
	if is_instance_valid(touch_controls):
		touch_controls.set_elevator_mode(false)
		touch_controls.set_mode(touch_mode and playing and capture_confirmed and not _workshop_focus_lost,false)
	if playing and _workshop_focus_lost:
		_pause(false)
	elif playing:
		hud.show()
		_lift_poll = 0.
		player.active = capture_confirmed
	if _boot_report_requested:
		_open_context_report("Workshop Elevator / Loading",true,_boot_report_photo)


func _board_workshop_station(station: WorkshopElevator,keep_pose: bool) -> void:
	var pose := _workshop_passenger_pose(station) if keep_pose else Vector3(0.,PI,.10)
	_place_workshop_passenger(station,pose,player._pitch if keep_pose else 0.)


func _open_workshop_models() -> void:
	_ride_workshop_down()


func _ride_workshop_down(from_hub: bool=false) -> void:
	if _workshop_transit or _world_entry_loading or _clearing_save or dead or player.motorcycle_active \
		or _lift_in_transit() or is_instance_valid(_surface_workshop) or not is_instance_valid(_workshop_top_lift):
		return
	if from_hub and _ready_workshop_station()!=_workshop_top_lift:
		return
	if not from_hub and playing:
		return
	var prior_position: Vector3 = player.global_position
	var prior_pose: Vector3 = player.rotation
	var prior_pitch: float = player._pitch
	_prepare_relocation()
	_begin_workshop_transit()
	var ride_started_usec := Time.get_ticks_usec()
	var ride_started_frame := Engine.get_physics_frames()
	# A browser needs the originating click for pointer lock, not the
	# resumed coroutine after the covered transfer.
	if not touch_mode:
		Input.mouse_mode = Input.MOUSE_MODE_CAPTURED
	menu.hide()
	_board_workshop_station(_workshop_top_lift,from_hub)
	get_viewport().disable_3d = false
	_workshop_top_lift.set_status("LOADING WORKSHOP")
	_workshop_top_lift.set_doors(false)
	while not _workshop_top_lift.doors_fully_closed():
		await get_tree().physics_frame
	var cue_started := Time.get_ticks_usec()
	_workshop_motion_cue(_workshop_top_lift,-1,cue_started)
	# Render closed doors and the loading panel before the room is built.
	await get_tree().process_frame
	await get_tree().process_frame
	var arrival_pose := _workshop_passenger_pose(_workshop_top_lift)
	var arrival_pitch: float = player._pitch
	_enter_surface_workshop(true,from_hub)
	_workshop_motion_cue(_workshop_top_lift,0)
	if not is_instance_valid(_surface_workshop):
		_workshop_top_lift.set_doors(true)
		_finish_workshop_transit()
		return
	_workshop_origin = prior_position
	_workshop_pose = prior_pose
	_workshop_pitch = prior_pitch
	_workshop_lift_visit = true
	_place_workshop_passenger(_workshop_lower_lift,arrival_pose,arrival_pitch)
	_workshop_lower_lift.set_status("UNDERGROUND WORKSHOP")
	_workshop_motion_cue(_workshop_lower_lift,-1,cue_started)
	# Keep the closed cabin visible for a draw before the destination
	# opens. The handoff changes location, not the elevator's height.
	await get_tree().process_frame
	await get_tree().process_frame
	await _wait_for_workshop_minimum(ride_started_usec,ride_started_frame)
	_workshop_motion_cue(_workshop_lower_lift,0)
	_workshop_lower_lift.set_doors(true)
	while not _workshop_lower_lift.doors_fully_open():
		await get_tree().physics_frame
	_finish_workshop_transit()


func _ride_workshop_up() -> void:
	if _workshop_transit or not is_instance_valid(_surface_workshop) \
		or not is_instance_valid(_workshop_lower_lift) or not is_instance_valid(_workshop_top_lift):
		return
	var hub_visit := _workshop_hub_visit
	var already_in_cabin := playing and capture_confirmed
	_begin_workshop_transit()
	var ride_started_usec := Time.get_ticks_usec()
	var ride_started_frame := Engine.get_physics_frames()
	if not touch_mode:
		Input.mouse_mode = Input.MOUSE_MODE_CAPTURED
	menu.hide()
	_board_workshop_station(_workshop_lower_lift,already_in_cabin)
	_workshop_lower_lift.set_status("RETURNING TO " + ShipIdentity.CAPS)
	_workshop_lower_lift.set_doors(false)
	while not _workshop_lower_lift.doors_fully_closed():
		await get_tree().physics_frame
	var cue_started := Time.get_ticks_usec()
	_workshop_motion_cue(_workshop_lower_lift,1,cue_started)
	await get_tree().process_frame
	await get_tree().process_frame
	var arrival_pose := _workshop_passenger_pose(_workshop_lower_lift)
	var arrival_pitch: float = player._pitch
	var prior_position := _workshop_origin
	var prior_pose := _workshop_pose
	var prior_pitch := _workshop_pitch
	_workshop_origin = _workshop_top_lift.board_point()
	_workshop_pose = Vector3(0,_workshop_top_lift.global_rotation.y+PI,0)
	_workshop_pitch = 0.
	_workshop_motion_cue(_workshop_lower_lift,0)
	_exit_surface_workshop()
	_place_workshop_passenger(_workshop_top_lift,arrival_pose,arrival_pitch)
	_workshop_hub_visit = false
	_sync_zone()
	_apply_camera_graphics()
	_workshop_top_lift.set_status(ShipIdentity.CAPS + "  /  STARBOARD DECK")
	_workshop_motion_cue(_workshop_top_lift,1,cue_started)
	await get_tree().process_frame
	await get_tree().process_frame
	await _wait_for_workshop_minimum(ride_started_usec,ride_started_frame)
	_workshop_motion_cue(_workshop_top_lift,0)
	_workshop_top_lift.set_doors(true)
	while not _workshop_top_lift.doors_fully_open():
		await get_tree().physics_frame
	_workshop_top_lift.set_status("UNDERGROUND WORKSHOP")
	if hub_visit:
		_start(false)
		_apply_capture_state(0.,true)
	else:
		player.relocate_player(prior_position)
		player.rotation = prior_pose
		player._pitch = prior_pitch
		player._head.rotation.x = prior_pitch
		player._reset_view_samples()
		_sync_zone()
		_pause(false)
	_finish_workshop_transit()


func _enter_surface_workshop(models: bool=false, from_hub: bool=false) -> void:
	if (playing and not from_hub) or is_instance_valid(_surface_workshop) or dead or _clearing_save or player.motorcycle_active or _lift_in_transit():
		return
	if from_hub and not _workshop_transit:
		return
	_workshop_hub_visit = from_hub
	_workshop_origin = player.global_position
	_workshop_pose = player.rotation
	_workshop_pitch = player._pitch
	_workshop_started_before = started
	_prepare_relocation()
	var model_room: Script = load("res://scripts/workshop_model_room.gd")
	_surface_workshop = model_room.new()
	_surface_workshop.include_materials = true
	_surface_workshop.terrain_source = arena.open_world
	_surface_workshop.waypoint_records = waypoint_towers.records() if is_instance_valid(waypoint_towers) else []
	_surface_workshop.position = _workshop_underground_origin()
	add_child(_surface_workshop)
	_workshop_lower_lift = WorkshopElevator.new()
	_workshop_lower_lift.name = "UndergroundReturnElevator"
	_workshop_lower_lift.position = Vector3(-3.48,0,5.69)
	_workshop_lower_lift.rotation.y = PI
	_surface_workshop.add_child(_workshop_lower_lift)
	_surface_workshop.show_elevator_wayfinding()
	_workshop_lower_lift.set_status("RETURN TO " + ShipIdentity.CAPS)
	_workshop_lower_lift.set_doors(not _workshop_transit)
	arsenal.workshop_observer = true
	_workshop_optics_model = Binoculars.lowered_model()
	player.camera.add_child(_workshop_optics_model)
	_workshop_optics_model.hide()
	arena.set_ai_active(false)
	arena.set_physics_process(false)
	wildlife.set_habitat_paused(true)
	arena.set_outdoor_view(false)
	player.enclosed_workshop = true
	var entry: Vector3 = _workshop_lower_lift.board_point()
	if not _workshop_transit:
		entry = _surface_workshop.entry_position() if models else _surface_workshop.materials_gallery.entry_position()
	player.relocate_player(entry)
	if models and not _workshop_transit:
		player.rotation.y = -PI/6.0
		player._pitch = -.13
		player._head.rotation.x = -.13
		player._reset_view_samples()
	_apply_camera_graphics()
	if from_hub:
		arsenal.active = false
		arena.set_environment_motion_active(false)
	else:
		_start(false)


func _materials_workshop() -> bool:
	return is_instance_valid(_surface_workshop) and _surface_workshop.materials_at(player.global_position)

func _workshop_directory_open() -> bool:
	return is_instance_valid(_workshop_banks) and _workshop_banks.is_visible_in_tree()

func _touch_map_button() -> void:
	if _materials_workshop():
		_set_workshop_directory(not _workshop_directory_open())
	elif not is_instance_valid(_surface_workshop):
		_set_atlas_open(not atlas.visible)

func _set_workshop_directory(value: bool) -> void:
	if not _materials_workshop() or not playing:
		return
	if value:
		if not capture_confirmed or (_playtest_marker_editor and _playtest_marker_editor.visible):
			return
		_end_playtest_marker_hold()
		_set_binoculars(false)
		if not is_instance_valid(_workshop_banks):
			_build_workshop_directory()
		_workshop_banks.show()
		_workshop_bank_choices[_surface_workshop.bank_at(player.global_position)+1].grab_focus()
		player.active = false
		player.velocity = Vector3.ZERO
		player.clear_stance_input()
		player.clear_pending_mouse_look()
		if is_instance_valid(touch_controls):
			touch_controls.set_mode(false,false)
		Input.mouse_mode = Input.MOUSE_MODE_VISIBLE
	elif _workshop_directory_open():
		_workshop_banks.hide()
		player.active = capture_confirmed
		player.clear_pending_mouse_look()
		Input.mouse_mode = Input.MOUSE_MODE_VISIBLE if touch_mode else Input.MOUSE_MODE_CAPTURED

func _visit_material_bank(bank: int) -> void:
	if not _workshop_directory_open() or not _materials_workshop() or bank< -1 or bank>=SURFACE_WORKSHOP.ROW_COUNTS.size():
		return
	player.relocate_player(_surface_workshop.bank_landing(bank))
	_set_workshop_directory(false)

func _build_workshop_directory() -> void:
	# Lifetime bound to the separate materials room, not the campaign HUD.
	var canvas := CanvasLayer.new()
	canvas.layer = 18
	_surface_workshop.add_child(canvas)
	var midpoint := CenterContainer.new()
	midpoint.mouse_filter = Control.MOUSE_FILTER_IGNORE
	canvas.add_child(midpoint)
	midpoint.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	_workshop_banks = PanelContainer.new()
	_workshop_banks.name = "MaterialBankDirectory"
	_workshop_banks.add_theme_stylebox_override(&"panel",_style(Color("#14252ef2"),Color("#779b98"),12))
	midpoint.add_child(_workshop_banks)
	var margin := MarginContainer.new()
	_workshop_banks.add_child(margin)
	for edge: String in ["top","bottom","left","right"]:
		margin.add_theme_constant_override("margin_"+edge,16)
	var stack := VBoxContainer.new()
	stack.custom_minimum_size.x = 318
	stack.add_theme_constant_override(&"separation",8)
	margin.add_child(stack)
	_label(stack,"MATERIAL BANKS",20)
	_label(stack,"Select a bank to land in its walking aisle.",13,Color("#c5d9db"))
	_label(stack,"0–7: jump to bank     M / Esc: close",11,Color("#b6c3c4"))
	var choices := GridContainer.new()
	choices.columns = 2
	choices.add_theme_constant_override(&"h_separation",8)
	choices.add_theme_constant_override(&"v_separation",8)
	stack.add_child(choices)
	for bank in range(-1,SURFACE_WORKSHOP.ROW_COUNTS.size()):
		var button := Button.new()
		button.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		button.custom_minimum_size.y = 44
		button.add_theme_font_size_override(&"font_size",12)
		button.text_overrun_behavior = TextServer.OVERRUN_TRIM_ELLIPSIS
		button.text = "0  ·  Entrance" if bank<0 else "%d  ·  %s" % [bank+1,SURFACE_WORKSHOP.BANK_NAMES[bank]]
		button.pressed.connect(_visit_material_bank.bind(bank))
		choices.add_child(button)
		_workshop_bank_choices.append(button)
	var close := Button.new()
	close.text = "Keep walking"
	close.custom_minimum_size.y = 39
	close.pressed.connect(_set_workshop_directory.bind(false))
	stack.add_child(close)

func _tick_surface_workshop() -> void:
	var in_materials := _materials_workshop()
	var clip: float = 200.0 if in_materials else _surface_workshop.detail_camera_far()
	if not is_equal_approx(player.camera.far,clip):
		player.camera.far = clip
	_tick_lift_hint(get_process_delta_time())
	arena.set_physics_process(false)
	arsenal.active = false
	_tick_binoculars()
	if is_instance_valid(_workshop_optics_model):
		var carrying: bool = _surface_workshop.is_carrying_specimen()
		_workshop_optics_model.visible = playing and capture_confirmed and player.active and not _binoculars_active \
			and not carrying and not player.is_ladder_climbing and not player.is_wall_climbing and not player.is_mantling
	if is_instance_valid(touch_controls):
		touch_controls.set_workshop_mode(true,in_materials)
		touch_controls.set_mode(playing and capture_confirmed and not _workshop_directory_open(),false)
		touch_controls.set_radio_skip(_can_skip_field_radio())
	_update_utility_label()
	if is_instance_valid(minimap):
		minimap.hide()
	boss_panel.hide()
	_surface_workshop.carry_tick(player.camera.global_transform)
	if _surface_workshop.gallery_link_at(player.global_position):
		_set_navigation_text("SURFACE WORKSHOP / GALLERY LINK","MODELS: BASIN MAP & RETURN ELEVATOR    /    MATERIALS: SURFACE BANKS")
		return
	if not in_materials:
		_surface_workshop.update_case(player.global_position,-player.camera.global_basis.z)
		_surface_workshop.animate_previews(get_process_delta_time())
		_surface_workshop.tick_display_mirrors(get_process_delta_time(),player.camera.global_position,capture_confirmed and not _workshop_directory_open() and int(_graphics[&"mirrors"])!=0)
		var title: String = _surface_workshop.active_title()
		var help := "OPTICS  /  RADIO  /  PAUSE MENU" if touch_mode else "H: OPTICS  /  E: RADIO  /  ESC: PAUSE"
		if not touch_mode:
			help += "   /   N: MARK · HOLD N: REPORT"
		if _ready_workshop_station() == _workshop_lower_lift and is_instance_valid(_workshop_lower_lift):
			help += "   /   USE ELEVATOR TO RETURN"
		var carry_hint: String = _surface_workshop.carry_hint(player.global_position,player.camera.global_transform) if not touch_mode and not _binoculars_active else ""
		_set_navigation_text("SURFACE WORKSHOP / MODELS",carry_hint if not carry_hint.is_empty() else ("CHOOSE ANY OF FOUR WINGS" if title.is_empty() else title.to_upper())+"   /   "+help)
		return
	var id: int = _surface_workshop.surface_id_at(player.global_position)
	var actions := "OPTICS  /  RADIO  /  BANKS  /  PAUSE MENU" if touch_mode else "H: OPTICS  /  E: RADIO  /  M: BANKS  /  ESC: PAUSE"
	if not touch_mode:
		actions += "  /  N: MARK · HOLD N: REPORT"
	if _ready_workshop_station() == _workshop_lower_lift and is_instance_valid(_workshop_lower_lift):
		actions += "  /  USE ELEVATOR TO RETURN"
	_set_navigation_text("SURFACE WORKSHOP / MATERIALS",actions if id<0 or id>=SURFACES.NAMES.size() else SURFACES.NAMES[id].to_upper()+"   /   "+actions)

func _exit_surface_workshop() -> void:
	if not is_instance_valid(_surface_workshop):
		return
	# Leave the campaign and its auto-save exactly where we found them.
	if _surface_workshop.has_method(&"reset_carried_specimen"):
		_surface_workshop.reset_carried_specimen()
	_set_binoculars(false)
	_workshop_resume_optics = false
	_workshop_optics_step = 0
	arsenal.workshop_observer = false
	if is_instance_valid(_workshop_optics_model):
		_workshop_optics_model.hide()
		_workshop_optics_model.queue_free()
	_workshop_optics_model = null
	playing = false
	capture_confirmed = false
	player.relocate_player(_workshop_origin)
	player.rotation = _workshop_pose
	player._pitch = _workshop_pitch
	player._head.rotation.x = _workshop_pitch
	player._reset_view_samples()
	started = _workshop_started_before
	_surface_workshop.hide()
	_surface_workshop.queue_free()
	_surface_workshop = null
	_workshop_lower_lift = null
	_workshop_lift_visit = false
	player.enclosed_workshop = false
	_update_utility_label()
	_workshop_banks = null
	_workshop_bank_choices.clear()
	if is_instance_valid(touch_controls):
		touch_controls.set_workshop_mode(false,false)
	current_range = -1

func _prepare_relocation() -> void:
	_close_sky_bloom()
	_stop_utility()
	_aim_latched = false
	_close_weapon_wheel(false)
	atlas.hide()
	arsenal.input_suspended = false
	arsenal.cancel_finisher()
	arsenal._cancel_input()
	_set_aim(false)

func _deploy_base(restock: bool) -> void:
	arena.open_world.close_command_arena()
	_prepare_relocation()
	if restock:
		arsenal.reset_arsenal()
	arena.open_world.warm_base()
	var landing: Vector3 = arena.open_world.spawn_at_base()
	_last_saveable_spawn = landing
	if restock:
		player.reset_player(landing)
	else:
		player.relocate_player(landing)
	_world_message = "BASE ARRIVAL"
	_world_message_time = 2.0
	_sync_zone()

func _respawn_targets() -> void:
	arsenal.cancel_finisher()
	_sync_zone()
	arena.respawn_targets_and_enemies(current_range)
	_update_score()

func _return_to_title() -> void:
	if _workshop_transit:
		return
	if is_instance_valid(_surface_workshop) and _workshop_lift_visit:
		_ride_workshop_up()
		return
	_keep_pause_weather = false
	_clear_reward_notices()
	if is_instance_valid(_surface_workshop):
		var hub_visit := _workshop_hub_visit
		_exit_surface_workshop()
		_workshop_hub_visit=false
		if hub_visit:
			_sync_zone()
			_apply_camera_graphics()
			_start(false)
		else:
			_pause(false)
		return
	if is_instance_valid(_vr_intro):
		_discard_vr_practice()
		arsenal.observing = false
		_deploy_base(false)
		started=false
		dead=false
		_pause(false)
		return
	if _lift_in_transit():
		return
	if started and not dead and not _save_campaign(false):
		subhead.text = "AUTOSAVE FAILED. TRY SAVE NOW."
		return
	if dead:
		player.reset_player(arena.open_world.spawn_at_base())
	started=false
	dead=false
	_pause(false)

func _has_local_save() -> bool:
	for path: String in [campaign_save_path,reward_save_path]:
		for suffix: String in ["",".previous",".pending"]:
			if FileAccess.file_exists(path+suffix):
				return true
	return false

func _ask_clear_save() -> void:
	if started or is_instance_valid(_surface_workshop) or _clearing_save or not _has_local_save():
		return
	_hide_menu_entry()
	clear_card.show()
	_clear_cancel.grab_focus()

func _close_clear_save() -> void:
	if _clearing_save:
		return
	clear_card.hide()
	_show_menu_entry("TitleClearSave", clear_save_button)

func _confirm_clear_save() -> void:
	if not clear_card.visible or started or _clearing_save:
		return
	var fresh := load(scene_file_path) as PackedScene
	if fresh==null or get_tree().current_scene!=self:
		_close_clear_save()
		_title_screen.status.text="COULD NOT RESTART. SAVE KEPT."
		return
	_clearing_save=true
	if not SAVE.clear([campaign_save_path,reward_save_path]):
		_clearing_save=false
		_close_clear_save()
		_title_screen.status.text="COULD NOT CLEAR SAVE. TRY AGAIN."
		return
	_flush_web_save()
	# Rebuild streamed districts, destructible pieces and wildlife from
	# scratch. None of the deleted progress survives in live world nodes.
	_replace_cleared_scene.call_deferred(fresh)

func _replace_cleared_scene(fresh: PackedScene) -> void:
	var next := fresh.instantiate()
	next.campaign_save_path=campaign_save_path
	next.reward_save_path=reward_save_path
	next.audio_settings_path=audio_settings_path
	next.graphics_settings_path=graphics_settings_path
	get_tree().change_scene_to_node(next)

func _pause(on_death: bool) -> void:
	if on_death:
		_keep_pause_weather = false
	elif playing:
		_keep_pause_weather = started and not is_instance_valid(_surface_workshop) and not is_instance_valid(_vr_intro)
	if is_instance_valid(_hanna_boot):
		_hanna_boot.get_child(0).set_suspended(true)
	_close_sky_bloom()
	_sidearm_time_stop.set_active(false,[])
	var workshop_pause := is_instance_valid(_surface_workshop) and not on_death
	if workshop_pause and playing:
		if is_instance_valid(_workshop_optics_model):
			_workshop_optics_model.hide()
		_workshop_resume_optics = _binoculars_active
		_set_workshop_directory(false)
		player.clear_pending_mouse_look()
	_end_bunk_rest(false)
	if on_death:
		_clear_reward_notices()
		_utility_radio.clear_station_with_fade()
		_jukebox_ambience=-1
	else:
		_utility_radio.set_suspended(true)
	_stop_utility()
	_end_hub_polish()
	if is_instance_valid(_playtest_marker_editor) and _playtest_marker_editor.visible:
		_finish_playtest_marker("",false)
	else:
		_end_playtest_marker_hold()
	if not workshop_pause:
		_exit_surface_workshop()
	_playtest_marker_hint.hide()
	_close_gear_wheel(false)
	var now := Time.get_ticks_msec()
	if not workshop_pause and playing and capture_confirmed and not atlas.visible and not wheel_open and now-_playtest_marker_editor_closed>=200:
		_playtest.capture(get_viewport(),now)
	_playtest.inactive()
	if workshop_pause and is_instance_valid(_playtest_stream) and _playtest_stream.enabled:
		_playtest_stream.inactive()
	if not workshop_pause and playing and capture_confirmed and not on_death and not dead:
		_tick_autosave(0.0)
		_save_campaign(false)
	if is_instance_valid(touch_controls):
		touch_controls.set_mode(false,false)
	_aim_latched = false
	player.clear_stance_input()
	_close_weapon_wheel(false)
	atlas.hide()
	arsenal.input_suspended = false
	_set_aim(false)
	playing = false
	_apply_visual_style()
	if is_instance_valid(bike_view):
		bike_view.stop_audio()
	arena.set_environment_motion_active(false)
	capture_confirmed = false
	fire_release_needed = false
	player.active = false
	arsenal.active = false
	arena.set_ai_active(false)
	wildlife.set_habitat_paused(true)
	if OS.has_feature("web"):
		arena.set_physics_process(false)
	Input.mouse_mode = Input.MOUSE_MODE_VISIBLE
	hud.hide()
	menu.show()
	title_label.text = "SIGNAL LOST" if on_death else ("PAUSED" if started else "CRACKSHOT")
	_sync_zone()
	subhead.text = meridian_zone_title(current_range)
	play_button.text = "REDEPLOY" if on_death else ("RESUME" if started else ("CONTINUE" if not _campaign.is_empty() else "NEW GAME"))
	save_button.visible = started
	save_button.disabled = dead
	main_menu_button.visible = started
	main_menu_button.disabled = _lift_in_transit()
	clear_save_button.visible = not started
	clear_save_button.disabled = not _has_local_save()
	_workshop_button.disabled = dead or player.motorcycle_active or _lift_in_transit()
	_workshop_button.visible = not workshop_pause
	main_menu_button.text = "LEAVE WORKSHOP" if workshop_pause else "MAIN MENU"
	_autosave_menu_label.text = "CAMPAIGN UNCHANGED" if workshop_pause else "AUTOSAVE ON"
	if is_instance_valid(_vr_intro):
		subhead.text = "CHARGING POD / VIRTUAL PRACTICE"
		save_button.hide()
		_workshop_button.hide()
		_autosave_menu_label.text = "CHECKPOINT AFTER PRACTICE"
	if workshop_pause:
		subhead.text = "SURFACE WORKSHOP / MATERIALS" if _materials_workshop() else "SURFACE WORKSHOP / MODELS"
		main_menu_button.show()
		main_menu_button.disabled = false
		save_button.hide()
		clear_save_button.hide()
	if not started and not on_death:
		subhead.text = "CHECKPOINT AVAILABLE" if not _campaign.is_empty() else ShipIdentity.ATRIUM + "  /  ASHFALL BASIN"
	if menu_card.visible or _title_screen.visible:
		_show_menu_entry("PlayCampaign", play_button)

func _style(color: Color, border: Color, radius: int = 9) -> StyleBoxFlat:
	var box := StyleBoxFlat.new()
	box.bg_color = color
	box.border_color = border
	box.set_border_width_all(1)
	box.set_corner_radius_all(radius)
	return box

func _label(parent: Node, content: String, size: int, ink: Color = PAPER) -> Label:
	var l := Label.new()
	l.text = content
	l.add_theme_font_size_override("font_size", size)
	l.add_theme_color_override("font_color", ink)
	l.mouse_filter = Control.MOUSE_FILTER_IGNORE
	parent.add_child(l)
	return l

func _place(node: Control, pos: Vector2, extent: Vector2) -> void:
	node.position = pos
	node.size = extent

# Expanded viewports show more world, while anchored controls keep their original margins.
func _dock(node: Control, anchor: Vector2, offset: Vector2, extent: Vector2) -> void:
	node.anchor_left = anchor.x
	node.anchor_top = anchor.y
	node.anchor_right = anchor.x
	node.anchor_bottom = anchor.y
	node.offset_left = offset.x
	node.offset_top = offset.y
	node.offset_right = offset.x + extent.x
	node.offset_bottom = offset.y + extent.y

func _load_audio_settings() -> void:
	var config := ConfigFile.new()
	_held_art_preset = DEFAULT_HELD_ART_PRESET
	if config.load(audio_settings_path)==OK:
		player.set_difficulty(config.get_value(&"gameplay",&"difficulty",1))
		var preset: Variant = config.get_value(&"presentation",&"held_art",DEFAULT_HELD_ART_PRESET)
		if preset is int and preset>=0 and preset<=3:
			_held_art_preset = preset
		var saved_utility:Variant=config.get_value(&"controls",&"field_utility",Utility.FLASHLIGHT)
		if saved_utility is int and saved_utility>=Utility.FLASHLIGHT and saved_utility<=Utility.RADIO:
			_utility_selected=saved_utility
		else:
			_utility_selected=Utility.FLASHLIGHT
		for bus_name: StringName in VOLUME_BUSES:
			var saved: Variant = config.get_value(&"audio",String(bus_name).to_lower(),100)
			if (saved is float or saved is int) and is_finite(float(saved)):
				_volume_levels[bus_name] = clampi(roundi(float(saved)),0,100)
		_surface_age.set_enabled(config.get_value(&"world",&"surface_wear",true)==true)
		for action: StringName in TOGGLE_CONTROLS:
			_control_toggles[action] = config.get_value(&"controls",action,false)==true
			if action!=&"aim":
				player.set_movement_toggle(action,_control_toggles[action])
	if is_instance_valid(arena):
		arena.set_port_crouch_toggle(_control_toggles[&"crouch"])
	_apply_held_art_preset()
	for bus_name: StringName in VOLUME_BUSES:
		_apply_volume(bus_name)

func _apply_volume(bus_name: StringName) -> void:
	var bus := AudioServer.get_bus_index(bus_name)
	if bus<0:
		return
	var level: int = _volume_levels[bus_name]
	AudioServer.set_bus_mute(bus,level==0)
	AudioServer.set_bus_volume_db(bus,linear_to_db(maxf(float(level)/100.0,0.0001)))

func _volume_changed(value: float, bus_name: StringName) -> void:
	_volume_levels[bus_name] = clampi(roundi(value),0,100)
	_volume_labels[bus_name].text = "%d%%" % _volume_levels[bus_name]
	_apply_volume(bus_name)
	_save_settings()

func _reset_audio_levels() -> void:
	# Update the three buses and their controls together, saving once.
	# Other preferences remain unchanged.
	for bus_name: StringName in VOLUME_BUSES:
		_volume_levels[bus_name] = 100
		_volume_sliders[bus_name].set_value_no_signal(100)
		_volume_labels[bus_name].text = "100%"
		_apply_volume(bus_name)
	_save_settings()

func _surface_wear_changed(enabled: bool) -> void:
	_surface_age.set_enabled(enabled)
	_save_settings()

func _toggle_control_changed(enabled: bool, action: StringName) -> void:
	_control_toggles[action] = enabled
	if action==&"aim":
		_aim_latched = false
	else:
		player.set_movement_toggle(action,enabled)
		if action==&"crouch" and is_instance_valid(arena):
			arena.set_port_crouch_toggle(enabled)
	_save_settings()

func _apply_held_art_preset() -> void:
	if not is_instance_valid(arsenal):
		return
	var args := OS.get_cmdline_user_args()
	arsenal._held_art_large_sidearm = bool(_held_art_preset&1) or args.has(arsenal.HELD_ART_SIDEARM_ARG)
	arsenal._held_art_large_sniper = bool(_held_art_preset&2) or args.has(arsenal.HELD_ART_SNIPER_ARG)

func _held_art_changed(index: int) -> void:
	_held_art_preset = clampi(index,0,3)
	_apply_held_art_preset()
	_save_settings()

func _difficulty_changed(index: int) -> void:
	player.set_difficulty(index)
	_save_settings()

func _save_settings() -> void:
	var config := ConfigFile.new()
	config.set_value(&"gameplay",&"difficulty",player.difficulty)
	config.set_value(&"presentation",&"held_art",_held_art_preset)
	for bus_name: StringName in VOLUME_BUSES:
		config.set_value(&"audio",String(bus_name).to_lower(),_volume_levels[bus_name])
	config.set_value(&"world",&"surface_wear",_surface_age.enabled)
	config.set_value(&"controls",&"field_utility",_utility_selected)
	for action: StringName in TOGGLE_CONTROLS:
		config.set_value(&"controls",action,_control_toggles[action])
	config.save(audio_settings_path)

func _windows_graphics() -> bool:
	return OS.has_feature("windows") and not OS.has_feature("web")

func _apply_camera_graphics() -> void:
	# The training bays share the Atrium's real Basin horizon through windows
	# and open doorways. Zone changes affect lighting and near clearance, not
	# the existing far view budget. Only the separate preview workshop is local.
	var clip := GRAPHICS.outdoor_clip(int(_graphics[&"distance"]),_windows_graphics())
	if is_instance_valid(_surface_workshop):
		clip = 200.0 if _materials_workshop() else float(_surface_workshop.detail_camera_far())
	if not is_equal_approx(player.camera.far,clip):
		player.camera.far = clip

func _apply_render_scale() -> void:
	var choice := int(_graphics[&"resolution"])
	if choice==0:
		get_viewport().scaling_3d_scale = _browser_quality.scale() if OS.has_feature("web") else 1.0
	else:
		get_viewport().scaling_3d_scale = GRAPHICS.SCALES[choice]

func _apply_edge_smoothing() -> void:
	# Leave the web renderer and the 2D HUD on their existing paths.
	var viewport := get_viewport()
	var selected := int(_graphics[&"edge_smoothing"])==1 and not OS.has_feature("web")
	var quality := Viewport.MSAA_4X if selected else Viewport.MSAA_DISABLED
	if viewport.msaa_3d!=quality:
		viewport.msaa_3d = quality

func _apply_visual_style() -> void:
	# Keep the title screen neutral. The live scene can preview the setting
	# underneath the pause menu, whose controls are composited above the grade.
	var enabled := started and int(_graphics[&"visual_style"])==1
	if enabled==_high_noon_active:
		return
	_high_noon_active=enabled
	RenderingServer.global_shader_parameter_set(&"crackshot_high_noon",enabled)
	if enabled and not is_instance_valid(_high_noon_overlay):
		var layer:=CanvasLayer.new()
		layer.name="HighNoonSceneGrade"
		layer.layer=-4
		add_child(layer)
		var grade:=ColorRect.new()
		grade.mouse_filter=Control.MOUSE_FILTER_IGNORE
		var mat:=ShaderMaterial.new()
		mat.shader=HIGH_NOON_GRADE
		grade.material=mat
		layer.add_child(grade)
		grade.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
		_high_noon_overlay=grade
	if is_instance_valid(_high_noon_overlay):
		_high_noon_overlay.visible=enabled

func _apply_graphics() -> void:
	_apply_visual_style()
	var native := _windows_graphics()
	var distance := int(_graphics[&"distance"])
	arena.open_world.set_graphics_horizon(GRAPHICS.horizon_radius(distance,native))
	arena.open_world.set_far_canopy_allowed(distance!=1)
	arena.open_world.set_graphics_ground_foliage(int(_graphics[&"ground_foliage"]))
	var shadow := int(_graphics[&"shadows"])
	arena.set_sun_shadow_enabled(shadow==2 or (shadow==0 and not OS.has_feature("web")))
	player.camera_motion = int(_graphics[&"camera_motion"])==1
	if is_instance_valid(bike_view):
		bike_view.set_mirror_quality(int(_graphics[&"mirrors"]))
	_apply_camera_graphics()
	_browser_quality.suspend()
	_browser_timer = 0.0
	_apply_render_scale()
	_apply_edge_smoothing()
	if not OS.has_feature("web"):
		var limit := GRAPHICS.frame_limit(int(_graphics[&"frame_limit"]),false)
		Engine.max_fps = _startup_frame_limit if limit==0 else limit

func _graphics_changed(index: int,key: StringName) -> void:
	var value := GRAPHICS.normalize(key,index)
	if OS.has_feature("web") and (key in [&"edge_smoothing",&"frame_limit"] or (key==&"mirrors" and value==2)):
		return
	if _graphics.get(key)==value:
		return
	_graphics[key] = value
	_sync_graphics_choices()
	_commit_graphics("Graphics applied and saved.",key==&"visual_style")

func _sync_graphics_choices() -> void:
	var native := _windows_graphics()
	for key: StringName in graphics_controls:
		var shown := int(_graphics[key])
		if key==&"distance" and shown==3 and not native:
			shown = 2
		if key in [&"edge_smoothing",&"frame_limit"] and OS.has_feature("web"):
			shown = 0
		if key==&"mirrors" and shown==2 and OS.has_feature("web"):
			shown = 1
		graphics_controls[key].select(shown)
	graphics_profile.select(GRAPHICS.matching_profile(_graphics,native))

func _apply_graphics_profile(id: int) -> void:
	var values := GRAPHICS.profile(id,_windows_graphics())
	if values.is_empty():
		return
	_graphics.merge(values,true)
	_sync_graphics_choices()
	_commit_graphics("%s graphics saved."%GRAPHICS.PROFILE_NAMES[id])

func _commit_graphics(success: String,style_only := false) -> void:
	if style_only:
		_apply_visual_style()
	else:
		_apply_graphics()
	var ok := GRAPHICS.write(graphics_settings_path,_graphics)
	if ok:
		_flush_web_save()
	graphics_feedback.text = success if ok else "Applied for this session. Could not save."

func _open_graphics() -> void:
	if not options_card.visible:
		return
	options_card.hide()
	graphics_feedback.text = "Scene settings only. Menus and the HUD stay sharp."
	graphics_card.show()
	graphics_profile.grab_focus()

func _close_graphics() -> void:
	graphics_card.hide()
	options_card.show()
	graphics_open.grab_focus()

func _reset_graphics() -> void:
	_graphics = GRAPHICS.DEFAULTS.duplicate()
	_sync_graphics_choices()
	_commit_graphics("Graphics defaults restored.")

func _museum_crossing() -> int:
	if not playing or not capture_confirmed or dead or atlas.visible or wheel_open or gear_wheel.visible or utility_wheel.visible or player.motorcycle_active or _lift_in_transit() or is_instance_valid(_surface_workshop) or _bunk_rest_elapsed>=0.0:
		return -1
	var quarters := _crew_quarters()
	return int(quarters.museum_crossing_at(player.global_position)) if is_instance_valid(quarters) else -1

func _can_use_jukebox() -> bool:
	if not playing or not capture_confirmed or dead or current_range!=ARENA.RangeId.ATRIUM or atlas.visible or wheel_open or gear_wheel.visible or utility_wheel.visible or player.motorcycle_active or _bunk_rest_elapsed>=0.0 or _lift_in_transit() or (is_instance_valid(_playtest_marker_editor) and _playtest_marker_editor.visible):
		return false
	var quarters := _crew_quarters()
	return is_instance_valid(quarters) and quarters.can_use_jukebox(player.global_position)

func _open_jukebox() -> void:
	if not _can_use_jukebox():
		return
	_show_radio_picker()

func _show_radio_picker() -> void:
	_pause(false)
	menu_card.hide()
	_jukebox_card.show()
	_sync_jukebox_picker()
	jukebox_picker.grab_focus()

func _close_jukebox() -> void:
	_jukebox_card.hide()
	menu_card.show()
	_start(false)

func _sync_jukebox_picker() -> void:
	if not is_instance_valid(jukebox_picker) or not is_instance_valid(_utility_radio):
		return
	var id: int = _utility_radio.track_index if _utility_radio.tuned else (-1 if _jukebox_ambience<0 else 100+_jukebox_ambience)
	jukebox_picker.select(jukebox_picker.get_item_index(id))

func _choose_show_track(title: String) -> void:
	if not is_instance_valid(_jukebox_card) or not _jukebox_card.is_visible_in_tree() or playing or dead:
		return
	for index in FieldRadio.Catalogue.TRACKS.size():
		if FieldRadio.Catalogue.TRACKS[index][0]==title:
			_choose_jukebox(jukebox_picker.get_item_index(index))
			return

func _choose_jukebox(item: int) -> void:
	if not is_instance_valid(_utility_radio) or playing or dead or not _jukebox_card.is_visible_in_tree():
		_sync_jukebox_picker()
		return
	if item<0 or item>=jukebox_picker.item_count:
		_sync_jukebox_picker()
		return
	var id := jukebox_picker.get_item_id(item)
	if id<0:
		_utility_radio.stop_station()
		_jukebox_ambience=-1
	elif id>=100:
		_utility_radio.stop_station()
		_jukebox_ambience=id-100
	else:
		_jukebox_ambience=-1
		_utility_radio.set_suspended(true)
		_utility_radio.select_track(id)
	_sync_jukebox_picker()

func _hide_menu_entry() -> void:
	menu_card.hide()
	_title_screen.hide()

func _show_menu_entry(title_action: String, pause_action: Button) -> void:
	var front_door := not started and not dead and not is_instance_valid(_surface_workshop)
	menu.get_node("TitleModalBackdrop").visible = front_door
	menu_card.visible = not front_door
	_title_screen.visible = front_door
	if front_door:
		_title_screen.update_campaign(not _campaign.is_empty(),_has_local_save())
		if menu.visible:
			_title_screen.buttons[title_action].grab_focus()
	elif menu.visible:
		pause_action.grab_focus()

func _open_options() -> void:
	if playing or not menu.visible:
		return
	_hide_menu_entry()
	options_card.show()
	volume_slider.grab_focus()

func _close_options() -> void:
	options_card.hide()
	_show_menu_entry("TitleOptions",options_button)

func _handle_report_shortcut(event: InputEvent) -> bool:
	if not event is InputEventKey or event.echo or not is_instance_valid(_report_overlay):
		return false
	var key: int = event.physical_keycode
	if key!=KEY_F8 and key!=KEY_N:
		return false
	if _title_report_card.visible or _title_report_pairing or _playtest_marker_editor.visible:
		return false
	if _title_report_capture_pending:
		return true
	if not event.pressed:
		if key==KEY_N and _screen_report_press>=0:
			_screen_report_press = -1
			return true
		if key==KEY_N and _playtest_marker_pressed>=0:
			_end_playtest_marker_hold()
			return true
		return false
	var focus := get_viewport().gui_get_focus_owner()
	if key==KEY_N and (focus is LineEdit or focus is TextEdit or event.ctrl_pressed or event.alt_pressed or event.meta_pressed):
		return false
	if key==KEY_N and not OS.has_feature("web") and playing and capture_confirmed and not dead \
		and not atlas.visible and not atlas.travel_loading and not wheel_open and not gear_wheel.visible \
		and not utility_wheel.visible and not _workshop_directory_open() and not _bunk_modal_active() \
		and not is_instance_valid(_vr_intro) and not (is_instance_valid(_sky_bloom) and _sky_bloom.aiming) \
		and (_playtest.enabled or (is_instance_valid(_playtest_stream) and _playtest_stream.enabled)):
		_begin_playtest_marker()
		if _playtest_marker_pressed>=0:
			return true
	if key==KEY_N:
		_mark_report_screen(_current_report_context())
	elif _title_screen.is_visible_in_tree() and not started and not playing:
		_open_title_report()
	else:
		_open_context_report()
	return true

func _mark_report_screen(context: String, popup: PopupMenu = null) -> void:
	if _screen_report_press>=0 or _boot_report_requested:
		return
	_screen_report_press = Time.get_ticks_msec()
	_screen_report_generation += 1
	_screen_report_context = context
	_screen_report_popup = popup
	# Capture the rendered game frame at the key-down, not when the hold
	# crosses the threshold. A tap keeps one in-memory bookmark, not an upload.
	_screen_report_frame = PackedByteArray()
	if context not in ["Inbox Settings","Report Queue"]:
		_screen_report_frame = PLAYTEST_REPORT.capture_title_screenshot(get_viewport())
	if _boot_report_busy:
		if is_instance_valid(_desktop_boot_status):
			_desktop_boot_status.text += " · Moment marked"
	elif is_instance_valid(_playtest_marker_hint):
		_show_playtest_marker_hint("IMPORTANT MOMENT MARKED")
	get_tree().create_timer(float(MARKER_HOLD_MS)*.001,true,false,true).timeout.connect(
		_open_held_screen_report.bind(_screen_report_generation))

func _open_held_screen_report(generation: int) -> void:
	if _screen_report_press<0 or generation!=_screen_report_generation:
		return
	_screen_report_press = -1
	if is_instance_valid(_screen_report_popup):
		_screen_report_popup.hide()
	_screen_report_popup = null
	if _boot_report_busy:
		_boot_report_requested = true
		_boot_report_photo = _screen_report_frame
		return
	if is_instance_valid(_playtest_marker_hint):
		_playtest_marker_hint.hide()
	if not _title_report_card.visible and not _title_report_capture_pending:
		_open_context_report(_screen_report_context,true,_screen_report_frame)

func _current_report_context() -> String:
	for entry: Array in [
		[_playtest_stream_card,"Inbox Settings"],[_playtest_stream_clear_card,"Report Queue"],
		[_playtest_queue_view,"Report Queue"],[_playtest_card,"Playtest Reporting"],
		[graphics_card,"Graphics Settings"],[options_card,"Settings"],[clear_card,"Save Options"],
		[_changelog_card,"Changelog"],[_credits_card,"Credits"],[_jukebox_card,"Jukebox"]]:
		if is_instance_valid(entry[0]) and entry[0].is_visible_in_tree():
			return entry[1]
	if dead:
		return "Death / Redeploy"
	if atlas.travel_loading:
		return "Loading / Travel"
	if atlas.visible:
		return "Atlas"
	if _workshop_directory_open():
		return "Workshop Directory"
	if _bunk_modal_active():
		return "Crew Quarters / Rest"
	if is_instance_valid(_vr_intro):
		return "Opening Tutorial"
	if not playing:
		if _title_screen.is_visible_in_tree():
			return "Title Screen"
		return "Pause Menu" if started else "Front Menu"
	return meridian_zone_title(current_range)

func _open_context_report(context := "", use_marked_frame := false, marked_frame := PackedByteArray()) -> void:
	if _playtest_marker_pressed>=0:
		_end_playtest_marker_hold(true)
	_report_context = _current_report_context() if context.is_empty() else context
	_report_previous_focus = get_viewport().gui_get_focus_owner()
	_report_previous_mouse = Input.mouse_mode
	_report_previous_pause = get_tree().paused
	_context_report_open = true
	_title_report_capture_pending = true
	get_tree().paused = true
	_title_report_screenshot.clear()
	# Never photograph inbox configuration, which can contain account details.
	if use_marked_frame:
		_title_report_screenshot = marked_frame
		_boot_report_photo = PackedByteArray()
		_boot_report_requested = false
	elif _report_context not in ["Inbox Settings","Report Queue"] and DisplayServer.get_name()!="headless":
		await RenderingServer.frame_post_draw
		_title_report_screenshot = PLAYTEST_REPORT.capture_title_screenshot(get_viewport())
	_title_report_capture_pending = false
	_configure_report_screenshot()
	Input.mouse_mode = Input.MOUSE_MODE_VISIBLE
	_show_title_report_editor()

func _configure_report_screenshot() -> void:
	_title_report_include_photo.disabled = _title_report_screenshot.is_empty()
	_title_report_include_photo.set_pressed_no_signal(not _title_report_screenshot.is_empty())
	var label := "title-screen screenshot" if _report_context=="Title Screen" else "screenshot"
	_title_report_include_photo.text = ("Include "+label) if not _title_report_screenshot.is_empty() else ("No "+label+" available")

func _open_title_report() -> void:
	if started or playing or not _title_screen.is_visible_in_tree() or _title_report_capture_pending:
		return
	_report_context = "Title Screen"
	_title_report_screenshot.clear()
	if DisplayServer.get_name()!="headless":
		# Wait for the live title to finish drawing before hiding it. No
		# prior menu, report text, pairing form or desktop can be captured.
		_title_report_capture_pending = true
		await RenderingServer.frame_post_draw
		_title_report_capture_pending = false
		if started or playing or not _title_screen.is_visible_in_tree():
			return
		_title_report_screenshot = PLAYTEST_REPORT.capture_title_screenshot(get_viewport())
	_configure_report_screenshot()
	_hide_menu_entry()
	_show_title_report_editor()

func _show_title_report_editor() -> void:
	_report_overlay.show()
	_title_report_card.show()
	_title_report_note.placeholder_text = "What happened on the title screen?" if _report_context=="Title Screen" else "What happened? · "+_report_context
	if is_instance_valid(_report_inbox_button):
		_report_inbox_button.visible = not _context_report_open
	_refresh_title_report_pairing()
	_title_report_note.grab_focus()

func _refresh_title_report_pairing() -> void:
	var paired: bool = is_instance_valid(_playtest_stream) and _playtest_stream.can_send_title_report()
	_title_report_send.disabled = not paired
	_title_report_feedback.text = "Sends to your paired inbox. Export saves a local copy." if paired else (
		"Reconnect to Project Desk in Inbox Settings, or export a copy." if not _playtest_reconnect_token.is_empty() else (
			"Export a copy, or pair an inbox to send from here." if is_instance_valid(_playtest_stream) else "Export the report to share it."))

func _close_title_report() -> void:
	_title_report_card.hide()
	_report_overlay.hide()
	_title_report_note.clear()
	_title_report_screenshot.clear()
	if _context_report_open:
		_context_report_open = false
		if is_instance_valid(_report_previous_focus) and _report_previous_focus.is_visible_in_tree():
			_report_previous_focus.grab_focus()
		_report_previous_focus = null
		Input.mouse_mode = _report_previous_mouse
		get_tree().paused = _report_previous_pause
		return
	_show_menu_entry("TitlePlaytest",_playtest_button)

func _submit_title_report(send: bool) -> void:
	if not _title_report_card.is_visible_in_tree():
		return
	var description := _title_report_note.text.strip_edges()
	var limits := _playtest_description_limits()
	var reason: String = _playtest.description_error(description,limits.x,limits.y)
	if description.is_empty() or not reason.is_empty():
		_title_report_feedback.text = "Write a description first." if description.is_empty() else reason
		_title_report_note.grab_focus()
		return
	var photo := _title_report_screenshot if _title_report_include_photo.button_pressed else PackedByteArray()
	if send:
		if not is_instance_valid(_playtest_stream):
			return
		reason = _playtest_stream.queue_title_report(description,photo,_report_context)
		if not reason.is_empty():
			_title_report_feedback.text = reason
			return
		_title_report_note.clear()
		_title_report_screenshot.clear()
		_title_report_include_photo.set_pressed_no_signal(false)
		_title_report_include_photo.disabled = true
		_title_report_include_photo.text = "Screenshot attached to the queued report" if not photo.is_empty() else "No screenshot attached"
		_title_report_feedback.text = "Queued for your inbox. You can check delivery in Inbox Settings."
	else:
		var exported := PLAYTEST_REPORT.export_title_report(version,description,_playtest_folder,photo,_report_context)
		if exported.is_empty():
			_title_report_feedback.text = "Couldn't export the report. Your draft is still here."
			return
		_title_report_feedback.text = "Report exported. Attach the JSON when you share feedback."
		if not str(exported.folder).is_empty() and DisplayServer.get_name()!="headless":
			OS.shell_open(exported.folder)

func _build_title_report() -> void:
	_title_report_card = Panel.new()
	_title_report_card.name = "TitleReportCard"
	_title_report_card.add_theme_stylebox_override("panel",_style(Color("#261c21"),Color("#a6785f"),16))
	var layer := CanvasLayer.new()
	layer.layer = 100
	add_child(layer)
	_report_overlay = preload("res://scripts/quick_report_overlay.gd").new()
	layer.add_child(_report_overlay)
	_report_overlay.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	_report_overlay.process_mode = Node.PROCESS_MODE_ALWAYS
	_report_overlay.dismiss.connect(_close_title_report)
	_report_overlay.add_child(_title_report_card)
	_report_overlay.hide()
	_dock(_title_report_card,Vector2(.5,.5),Vector2(-250,-204),Vector2(500,408))
	_place(_label(_title_report_card,"REPORT ISSUE",32),Vector2(29,19),Vector2(442,43))
	_place(_label(_title_report_card,"Description, build info, and an optional game screenshot.",14,AQUA),Vector2(29,65),Vector2(442,28))
	_title_report_note = TextEdit.new()
	_title_report_note.name = "TitleReportDescription"
	_title_report_note.placeholder_text = "What happened on the title screen?"
	_title_report_note.wrap_mode = TextEdit.LINE_WRAPPING_BOUNDARY
	_title_report_card.add_child(_title_report_note)
	_place(_title_report_note,Vector2(29,101),Vector2(442,120))
	_title_report_include_photo = CheckBox.new()
	_title_report_include_photo.name = "IncludeTitleScreenshot"
	_title_report_include_photo.add_theme_font_size_override("font_size",14)
	_title_report_card.add_child(_title_report_include_photo)
	_place(_title_report_include_photo,Vector2(29,224),Vector2(442,31))
	_title_report_feedback = _label(_title_report_card,"",13,GOLD)
	_title_report_feedback.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	_place(_title_report_feedback,Vector2(29,258),Vector2(442,45))
	var back := _menu_button(_title_report_card,"BACK",Vector2(29,310),Vector2(98,38),false)
	back.pressed.connect(_close_title_report)
	var download := _menu_button(_title_report_card,"EXPORT REPORT",Vector2(137,310),Vector2(163,38),false)
	download.name = "ExportTitleReport"
	download.pressed.connect(_submit_title_report.bind(false))
	_title_report_send = _menu_button(_title_report_card,"SEND REPORT",Vector2(310,310),Vector2(161,38),true)
	_title_report_send.name = "SendTitleReport"
	_title_report_send.visible = is_instance_valid(_playtest_stream)
	_title_report_send.pressed.connect(_submit_title_report.bind(true))
	if is_instance_valid(_playtest_stream):
		var inbox := _menu_button(_title_report_card,"INBOX SETTINGS / QUEUE",Vector2(29,357),Vector2(442,34),false)
		_report_inbox_button = inbox
		inbox.pressed.connect(func():
			_title_report_pairing = true
			_title_report_card.hide()
			_report_overlay.hide()
			_open_playtest_stream())
	_title_report_card.hide()

func _open_playtest() -> void:
	if playing or not menu.visible:
		return
	_hide_menu_entry()
	_playtest_card.show()
	_playtest_note.clear()
	_playtest_feedback.text = ""
	_playtest_export.disabled = not _playtest.has_recording()
	_playtest_opt_in.grab_focus()

func _close_playtest() -> void:
	_playtest_card.hide()
	_show_menu_entry("TitlePlaytest",_playtest_button)

func _playtest_opt_toggled(enabled: bool) -> void:
	_playtest.set_enabled(enabled)
	_playtest_export.disabled = not _playtest.has_recording()
	_playtest_feedback.text = "Resume and reproduce the issue, then pause to export." if enabled else "Recording off. In-memory evidence cleared."

func _export_playtest() -> void:
	var exported := _playtest.export_file(version,_playtest_note.text,_playtest_folder)
	if exported.is_empty():
		_playtest_feedback.text = "No report saved. Record gameplay first, or retry."
		return
	_playtest_feedback.text = "Attach the Crackshot-playtest JSON in your ChatGPT chat."
	if not str(exported.folder).is_empty() and DisplayServer.get_name()!="headless":
		OS.shell_open(exported.folder)

func _begin_playtest_marker() -> void:
	if _playtest_marker_pressed>=0:
		return
	var ms := Time.get_ticks_msec()
	var fps := Engine.get_frames_per_second()
	var in_workshop := is_instance_valid(_surface_workshop)
	var in_models := in_workshop and not _materials_workshop()
	var actor: CharacterBody3D = null if in_models else player
	var zone: String = meridian_zone_title(current_range)
	if in_models:
		zone = _surface_workshop.workshop_context()
		var specimen: String = _surface_workshop.active_title()
		if not specimen.is_empty():
			zone += " / "+specimen
	elif in_workshop:
		zone = "Surface Workshop / Materials"
		var id: int = _surface_workshop.surface_id_at(player.global_position)
		if id>=0 and id<SURFACES.NAMES.size():
			zone += " / "+SURFACES.NAMES[id]
	zone = zone.left(80)
	var manual: bool = _playtest.begin_important(actor,zone,ms,fps)
	if manual:
		# Preserve the marked frame even when continuous sampling is suspended.
		_playtest.capture(get_viewport(),ms,true)
	var streamed := false
	if is_instance_valid(_playtest_stream):
		streamed = _playtest_stream.begin_important(actor,zone,ms,fps,get_viewport())
	if manual or streamed:
		_playtest_marker_pressed = ms
	elif ms<_playtest_marker_until:
		return
	_show_playtest_marker_hint("IMPORTANT MOMENT MARKED" if (manual or streamed) else "NO ACTIVE PLAYTEST RECORDING")

func _update_playtest_hint_layout() -> void:
	_layout_playtest_hint_for(get_viewport().get_visible_rect().size)

func _layout_playtest_hint_for(viewport_size: Vector2) -> void:
	var width := minf(380.0,maxf(1.0,viewport_size.x-32.0))
	var font := _playtest_marker_hint.get_theme_font("font")
	var point_size := _playtest_marker_hint.get_theme_font_size("font_size")
	var height := maxf(23.0,ceilf(font.get_multiline_string_size(
		_playtest_marker_hint.text,HORIZONTAL_ALIGNMENT_CENTER,width,point_size).y)+6.0)
	var margin := minf(8.0,viewport_size.y*.05)
	var factor := clampf((viewport_size.y-2.0*margin)/height,.001,1.0)
	var top := minf(115.0,viewport_size.y-margin-height*factor)
	_playtest_marker_hint.pivot_offset = Vector2(width*.5,0)
	_playtest_marker_hint.scale = Vector2.ONE*factor
	_dock(_playtest_marker_hint,Vector2(.5,0),Vector2(-width*.5,top),Vector2(width,height))

func _show_playtest_marker_hint(message: String) -> void:
	_playtest_marker_hint.text = message
	_update_playtest_hint_layout()
	_playtest_marker_until = Time.get_ticks_msec()+1800
	_playtest_marker_hint.show()

func _end_playtest_marker_hold(cancel := false, description := "", editor_elapsed := 0) -> bool:
	var ms := _playtest_marker_pressed
	_playtest_marker_pressed = -1
	var described := false
	if ms>=0:
		if cancel:
			_playtest.cancel_important(ms)
			if is_instance_valid(_playtest_stream):
				_playtest_stream.cancel_important(ms)
				_playtest_stream.skip_editor_time(editor_elapsed)
		else:
			if _playtest.commit_important(ms):
				var limits := _playtest_description_limits()
				described = _playtest.describe_important(ms,description,limits.y,limits.x)
			if is_instance_valid(_playtest_stream) and _playtest_stream.commit_important(ms):
				described = _playtest_stream.describe_important(ms,description) or described
	_playtest.skip_editor_time(editor_elapsed)
	if is_instance_valid(_playtest_stream):
		_playtest_stream.hold_marker_draft(false)
		# Workshop reports are explicit bookmarks, not continuous recording.
		if is_instance_valid(_surface_workshop):
			_playtest_stream.inactive()
	return described

func _tick_playtest_marker_hold(now_ms: int = -1) -> void:
	if _playtest_marker_pressed<0 or _playtest_marker_editor.visible:
		return
	if not playing or not capture_confirmed or dead or atlas.visible or wheel_open or gear_wheel.visible:
		_end_playtest_marker_hold()
		return
	var now := Time.get_ticks_msec() if now_ms<0 else now_ms
	if now-_playtest_marker_pressed<MARKER_HOLD_MS:
		return
	_playtest_marker_editor_started = Time.get_ticks_msec()
	_playtest_marker_was_active = player.active
	_playtest_marker_lift_view = _lift_in_transit()
	_playtest_marker_ai = arena._ai_requested
	arena.set_environment_motion_active(false)
	player.set_report_pose_frozen(true)
	player.active = false
	arena.set_ai_active(false)
	wildlife.set_habitat_paused(true)
	arsenal.input_suspended = true
	arsenal.active = false
	_set_aim(false)
	player.clear_pending_mouse_look()
	_playtest_marker_hint.hide()
	_playtest_marker_editor.show()
	if is_instance_valid(bike_view):
		bike_view.stop_audio()
	if is_instance_valid(_utility_radio):
		_utility_radio.set_suspended(true)
	if is_instance_valid(ambience):
		ambience.set_playback_suspended(true)
	_playtest_marker_open_key_pending = true
	_playtest_marker_text.clear()
	var limits := _playtest_description_limits()
	# An invalid paste must remain visible and editable, not silently truncate.
	_playtest_marker_text.max_length = 0
	_playtest_marker_text.placeholder_text = "Describe what happened · %d words max" % limits.x
	_update_playtest_description_count("")

	Input.mouse_mode = Input.MOUSE_MODE_VISIBLE
	_playtest_marker_text.grab_focus()

func _update_playtest_marker_layout() -> void:
	_layout_playtest_marker_for(get_viewport().get_visible_rect().size)

func _layout_playtest_marker_for(viewport_size: Vector2) -> void:
	const EXTENT := Vector2(430,188)
	var available := viewport_size-Vector2(minf(24.0,viewport_size.x*.5),minf(24.0,viewport_size.y*.5))
	_playtest_marker_editor.scale=Vector2.ONE*clampf(minf(available.x/EXTENT.x,available.y/EXTENT.y),.001,1.0)

func _playtest_description_limits() -> Vector2i:
	if is_instance_valid(_playtest_stream) and _playtest_stream.enabled and not _playtest_stream._endpoint.is_empty():
		return Vector2i(_playtest_stream.description_word_limit,_playtest_stream.description_byte_limit)
	return Vector2i(PLAYTEST_REPORT.IMPORTANT_DESCRIPTION_WORDS,PLAYTEST_REPORT.IMPORTANT_DESCRIPTION_LIMIT)

func _update_playtest_description_count(value: String) -> void:
	var limits := _playtest_description_limits()
	var error: String = _playtest.description_error(value,limits.x,limits.y)
	_playtest_marker_detail.text = error if not error.is_empty() else "%d/%d words · %d/%d bytes" % [_playtest.description_word_count(value),limits.x,value.to_utf8_buffer().size(),limits.y]

func _finish_playtest_marker(description: String, resume: bool, cancel := false) -> void:
	if not _playtest_marker_editor.visible:
		return
	if not cancel:
		var limits := _playtest_description_limits()
		var reason: String = _playtest.description_error(description,limits.x,limits.y)
		if not reason.is_empty():
			_playtest_marker_detail.text = reason
			_playtest_marker_text.grab_focus()
			return
	var elapsed := Time.get_ticks_msec()-_playtest_marker_editor_started
	var described := _end_playtest_marker_hold(cancel,description,elapsed)
	if not cancel and is_instance_valid(_playtest_stream):
		# Persist the original chunk before later gameplay changes its window.
		_playtest_stream.inactive()
	_playtest_marker_text.release_focus()
	_playtest_marker_editor.hide()
	_playtest_marker_lift_view = false
	if is_instance_valid(ambience):
		ambience.set_playback_suspended(false)
	_playtest_marker_editor_closed = Time.get_ticks_msec()
	_playtest_marker_text.clear()
	arsenal.input_suspended = false
	if resume and playing and not dead:
		player.active = _playtest_marker_was_active
		arena.set_environment_motion_active(capture_confirmed and not is_instance_valid(_surface_workshop))
		arena.set_ai_active(_playtest_marker_ai)
		wildlife.set_habitat_paused(not capture_confirmed or is_instance_valid(_surface_workshop))
		fire_release_needed = true
		Input.mouse_mode = Input.MOUSE_MODE_VISIBLE if touch_mode else Input.MOUSE_MODE_CAPTURED
		_show_playtest_marker_hint("MARK CANCELED" if cancel else ("DESCRIPTION SAVED" if described else "IMPORTANT MOMENT MARKED"))
	player.set_report_pose_frozen(false)

func _install_playtest_stream() -> void:
	_playtest_stream = PLAYTEST_STREAM.new()
	_playtest_stream.version = version
	add_child(_playtest_stream)
	_playtest_pairing = PLAYTEST_PAIRING.new()
	add_child(_playtest_pairing)
	_playtest_pairing.restored.connect(_resume_playtest_stream)
	_playtest_pairing.status_changed.connect(func(_note: String):
		if is_instance_valid(_playtest_stream_status):
			_refresh_playtest_stream_status()
	)
	_playtest_pairing.restore()

func _resume_playtest_stream(url: String,key: String) -> void:
	if url.nocasecmp_to(RETIRED_PLAYTEST_UPLOAD)==0:
		# The old origin is retired. Keep the token only in memory until
		# Start is explicitly selected for the new Project Desk endpoint.
		# Existing clips stay bound to their original URL and token.
		_playtest_reconnect_token = key
		if is_instance_valid(_playtest_stream_url):
			_playtest_stream_url.text = PLAYTEST_UPLOAD
			_playtest_stream_remember.set_pressed_no_signal(true)
			_refresh_playtest_stream_status()
		if is_instance_valid(_title_report_card) and _title_report_card.is_visible_in_tree():
			_refresh_title_report_pairing()
		return
	if not _playtest_stream.configure(true,url,key):
		return
	if is_instance_valid(_playtest_stream_url):
		_playtest_stream_url.text = url
		_playtest_stream_remember.set_pressed_no_signal(true)
		_refresh_playtest_stream_status()
	if is_instance_valid(_title_report_card) and _title_report_card.is_visible_in_tree():
		_refresh_title_report_pairing()

func _open_playtest_stream() -> void:
	_playtest_stream_notice.text = "Clear both fields for local-only recording."
	_playtest_card.hide()
	_playtest_stream_card.show()
	_playtest_stream_error = ""
	_refresh_playtest_stream_status()
	_playtest_stream_url.grab_focus()

func _close_playtest_stream() -> void:
	_playtest_stream.cancel_queue_clear()
	_playtest_stream_clear_card.hide()
	_playtest_stream_key.clear()
	_playtest_stream_card.hide()
	if _title_report_pairing:
		_title_report_pairing = false
		_show_title_report_editor()
		return
	_playtest_card.show()
	_playtest_stream_open.grab_focus()

func _open_playtest_queue_view() -> void:
	_playtest_stream_card.hide()
	_playtest_queue_view.open()

func _close_playtest_queue_view() -> void:
	_playtest_queue_view.hide()
	_playtest_stream_card.show()
	_refresh_playtest_stream_status()
	_playtest_queue_open.grab_focus()

func _ask_playtest_queue_clear() -> void:
	if not _playtest_stream_card.visible:
		return
	var preview: Dictionary = _playtest_stream.begin_queue_clear()
	if preview.is_empty():
		_playtest_stream_notice.text = "No active queue available to clear."
		return
	var scope := "the active inbox" if preview.paired else "local-only recording"
	var message := "%d queued report%s for %s." % [preview.count,"" if preview.count==1 else "s",scope]
	if preview.sending>0:
		message += "\nA report already sending is excluded."
	message += "\n%d report%s outside this queue will be kept." % [preview.other,"" if preview.other==1 else "s"]
	_playtest_stream_clear_summary.text = message
	_playtest_stream_clear_confirm.disabled = preview.count==0
	_playtest_stream_card.hide()
	_playtest_stream_clear_card.show()
	_playtest_stream_clear_cancel.grab_focus()

func _close_playtest_queue_clear() -> void:
	_playtest_stream.cancel_queue_clear()
	_playtest_stream_clear_card.hide()
	_playtest_stream_card.show()
	_refresh_playtest_stream_status()
	_playtest_stream_clear_button.grab_focus()

func _confirm_playtest_queue_clear() -> void:
	if not _playtest_stream_clear_card.visible or _playtest_stream_clear_confirm.disabled:
		return
	var outcome: Dictionary = _playtest_stream.confirm_queue_clear()
	_close_playtest_queue_clear()
	if not outcome.valid:
		_playtest_stream_notice.text = "Queue changed. No reports were deleted."
	elif outcome.kept>0:
		_playtest_stream_notice.text = "%d deleted here; %d not removed." % [outcome.removed,outcome.kept]
	else:
		_playtest_stream_notice.text = "%d local report%s deleted." % [outcome.removed,"" if outcome.removed==1 else "s"]

func _enable_playtest_stream() -> void:
	var url := _playtest_stream_url.text.strip_edges()
	var key := _playtest_stream_key.text.strip_edges()
	if key.is_empty() and not url.is_empty():
		key = _playtest_stream.current_pairing_token(url)
		if key.is_empty() and url==PLAYTEST_UPLOAD:
			key = _playtest_reconnect_token
	if _playtest_stream.configure(true,url,key):
		_playtest_reconnect_token = ""
		_playtest_stream_key.clear()
		_playtest_stream_error = ""
		if _playtest_stream_remember.button_pressed:
			_playtest_pairing.remember(url,key)
		else:
			_playtest_pairing.forget()
	else:
		_playtest_stream_error = "Enter a valid HTTPS inbox and token, or leave both blank."
	_refresh_playtest_stream_status()

func _disable_playtest_stream() -> void:
	_playtest_reconnect_token = ""
	_playtest_stream.configure(false,"","")
	_playtest_stream_error = ""
	_playtest_stream_key.clear()
	_playtest_stream_remember.set_pressed_no_signal(false)
	_playtest_pairing.forget()
	_refresh_playtest_stream_status()

func _refresh_playtest_stream_status() -> void:
	_playtest_stream_clear_button.disabled = not _playtest_stream.enabled
	var label: String = _playtest_stream_error if not _playtest_stream_error.is_empty() else _playtest_stream.status_text()
	if _playtest_stream_error.is_empty():
		if not _playtest_reconnect_token.is_empty():
			label += "\n"+PLAYTEST_RECONNECT_NOTICE
		elif not _playtest_pairing.note.is_empty():
			label += "\n"+_playtest_pairing.note
	if _playtest_stream_status.text!=label:
		_playtest_stream_status.text = label

func _build_playtest_stream() -> void:
	_playtest_stream_card = Panel.new()
	_playtest_stream_card.name = "ContinuousPlaytestCard"
	_playtest_stream_card.add_theme_stylebox_override("panel",_style(Color("#0b1a25f4"),Color("#33586a"),16))
	menu.add_child(_playtest_stream_card)
	_dock(_playtest_stream_card,Vector2(.5,.5),Vector2(-250,-271),Vector2(500,542))
	_place(_label(_playtest_stream_card,"CONTINUOUS PLAYTEST",31),Vector2(29,21),Vector2(442,47))
	_place(_label(_playtest_stream_card,"Captures game data and images only. A confirmed receipt\nremoves the matching local chunk.",13,AQUA),Vector2(29,76),Vector2(442,48))
	_playtest_stream_url = LineEdit.new()
	_playtest_stream_url.name = "PlaytestInbox"
	_playtest_stream_url.placeholder_text = "HTTPS upload address"
	_playtest_stream_url.text = PLAYTEST_UPLOAD
	_playtest_stream_url.max_length = 512
	_playtest_stream_card.add_child(_playtest_stream_url)
	_place(_playtest_stream_url,Vector2(29,133),Vector2(442,41))
	_playtest_stream_key = LineEdit.new()
	_playtest_stream_key.name = "PlaytestPairingToken"
	_playtest_stream_key.placeholder_text = "Upload pairing token (optional for local-only recording)"
	_playtest_stream_key.max_length = 192
	_playtest_stream_key.secret = true
	_playtest_stream_card.add_child(_playtest_stream_key)
	_place(_playtest_stream_key,Vector2(29,185),Vector2(442,41))
	_playtest_stream_status = _label(_playtest_stream_card,"Automatic reports off",14,GOLD)
	_place(_playtest_stream_status,Vector2(29,236),Vector2(442,74))
	_playtest_stream_remember = CheckButton.new()
	if not _playtest_reconnect_token.is_empty():
		_playtest_stream_remember.set_pressed_no_signal(true)
	_playtest_stream_remember.name = "RememberAutoReport"
	_playtest_stream_remember.text = "KEEP AUTO REPORT ON AFTER RESTART"
	_playtest_stream_remember.add_theme_font_size_override("font_size",13)
	_playtest_stream_card.add_child(_playtest_stream_remember)
	_place(_playtest_stream_remember,Vector2(29,313),Vector2(442,32))
	_playtest_stream_remember.toggled.connect(func(keep: bool):
		if not keep:
			_playtest_pairing.forget()
	)
	_playtest_stream_notice = _label(_playtest_stream_card,"Clear both fields for local-only recording.",13,AQUA)
	_place(_playtest_stream_notice,Vector2(29,348),Vector2(442,24))
	var pairing := _menu_button(_playtest_stream_card,"GET PAIRING TOKEN",Vector2(29,378),Vector2(216,38),false)
	pairing.pressed.connect(func(): OS.shell_open(PLAYTEST_PAIR_PAGE))
	_playtest_stream_clear_button = _menu_button(_playtest_stream_card,"CLEAR QUEUED REPORTS",Vector2(255,378),Vector2(216,38),false)
	_playtest_stream_clear_button.name = "ClearQueuedReports"
	_playtest_stream_clear_button.add_theme_font_size_override("font_size",14)
	_playtest_stream_clear_button.disabled = true
	_playtest_stream_clear_button.pressed.connect(_ask_playtest_queue_clear)
	_playtest_queue_open = _menu_button(_playtest_stream_card,"VIEW QUEUED CLIPS",Vector2(29,425),Vector2(442,38),false)
	_playtest_queue_open.name = "ViewQueuedPlaytestClips"
	_playtest_queue_open.pressed.connect(_open_playtest_queue_view)
	var back := _menu_button(_playtest_stream_card,"BACK",Vector2(29,476),Vector2(137,44),false)
	back.pressed.connect(_close_playtest_stream)
	var stop := _menu_button(_playtest_stream_card,"STOP",Vector2(178,476),Vector2(137,44),false)
	stop.pressed.connect(_disable_playtest_stream)
	var start := _menu_button(_playtest_stream_card,"START",Vector2(327,476),Vector2(144,44),true)
	start.pressed.connect(_enable_playtest_stream)
	_playtest_stream_card.hide()
	_playtest_stream_clear_card = Panel.new()
	_playtest_stream_clear_card.name = "ClearQueuedReportsConfirmation"
	_playtest_stream_clear_card.add_theme_stylebox_override("panel",_style(Color("#0b1a25f4"),Color("#896548"),16))
	menu.add_child(_playtest_stream_clear_card)
	_dock(_playtest_stream_clear_card,Vector2(.5,.5),Vector2(-250,-139),Vector2(500,278))
	_place(_label(_playtest_stream_clear_card,"CLEAR QUEUED REPORTS?",27),Vector2(29,24),Vector2(442,44))
	_playtest_stream_clear_summary = _label(_playtest_stream_clear_card,"",15,GOLD)
	_place(_playtest_stream_clear_summary,Vector2(29,78),Vector2(442,64))
	_place(_label(_playtest_stream_clear_card,"Deletes these copies on this device only.\nSent reports, the inbox and your settings are unchanged.",13,AQUA),Vector2(29,154),Vector2(442,47))
	_playtest_stream_clear_cancel = _menu_button(_playtest_stream_clear_card,"CANCEL",Vector2(29,212),Vector2(150,42),false)
	_playtest_stream_clear_cancel.pressed.connect(_close_playtest_queue_clear)
	_playtest_stream_clear_confirm = _menu_button(_playtest_stream_clear_card,"DELETE LOCAL REPORTS",Vector2(189,212),Vector2(282,42),false)
	_playtest_stream_clear_confirm.pressed.connect(_confirm_playtest_queue_clear)
	_playtest_stream_clear_card.hide()
	_playtest_queue_view = preload("res://scripts/playtest_queue_view.gd").new()
	menu.add_child(_playtest_queue_view)
	_playtest_queue_view.setup(_playtest_stream)
	_playtest_queue_view.closed.connect(_close_playtest_queue_view)
	_update_graphics_layout()

func _build_playtest() -> void:
	_playtest_card = Panel.new()
	_playtest_card.name = "PlaytestReportCard"
	_playtest_card.add_theme_stylebox_override("panel",_style(Color("#0b1a25f4"),Color("#33586a"),16))
	menu.add_child(_playtest_card)
	_dock(_playtest_card,Vector2(.5,.5),Vector2(-250,-185),Vector2(500,370))
	_place(_label(_playtest_card,"PLAYTEST REPORT",32),Vector2(29,22),Vector2(442,45))
	_place(_label(_playtest_card,"Keep the last 35 seconds in memory and capture one\ngame frame when you pause. No audio or desktop capture.",13,AQUA),
		Vector2(29,77),Vector2(442,51))
	_playtest_opt_in = CheckButton.new()
	_playtest_opt_in.name = "RecordPlaytest"
	_playtest_opt_in.text = "RECORD GAMEPLAY DIAGNOSTICS (THIS SESSION)"
	_playtest_opt_in.add_theme_font_size_override("font_size",13)
	_playtest_card.add_child(_playtest_opt_in)
	_place(_playtest_opt_in,Vector2(29,130),Vector2(442,44))
	_playtest_opt_in.toggled.connect(_playtest_opt_toggled)
	_playtest_note = LineEdit.new()
	_playtest_note.name = "ReportNote"
	_playtest_note.placeholder_text = "What went wrong? (optional)"
	_playtest_note.max_length = 300
	_playtest_card.add_child(_playtest_note)
	_place(_playtest_note,Vector2(29,183),Vector2(442,43))
	_place(_label(_playtest_card,"Exports locally. Nothing is sent until you attach the file.",13,AQUA),Vector2(29,236),Vector2(442,24))
	_playtest_feedback = _label(_playtest_card,"",13,GOLD)
	_place(_playtest_feedback,Vector2(29,263),Vector2(442,28))
	var back := _menu_button(_playtest_card,"BACK",Vector2(29,305),Vector2(148,44),false)
	back.pressed.connect(_close_playtest)
	_playtest_export = _menu_button(_playtest_card,"EXPORT REPORT",Vector2(188,305),Vector2(283,44),true)
	_playtest_export.name = "ExportPlaytest"
	_playtest_export.pressed.connect(_export_playtest)
	if is_instance_valid(_playtest_stream):
		_dock(_playtest_card,Vector2(.5,.5),Vector2(-250,-209),Vector2(500,418))
		_playtest_stream_open = _menu_button(_playtest_card,"CONTINUOUS PLAYTEST…",Vector2(29,359),Vector2(442,42),false)
		_playtest_stream_open.pressed.connect(_open_playtest_stream)
		_build_playtest_stream()
	_playtest_card.hide()

func _build_options() -> void:
	options_card = Panel.new()
	options_card.name = "OptionsCard"
	options_card.add_theme_stylebox_override("panel",_style(Color("#0b1a25f4"),Color("#33586a"),16))
	menu.add_child(options_card)
	_dock(options_card,Vector2(0.5,0.5),Vector2(-250,-292),Vector2(500,584))
	_place(_label(options_card,"OPTIONS",44),Vector2(29,18),Vector2(280,57))
	graphics_open = _menu_button(options_card,"GRAPHICS ›",Vector2(303,26),Vector2(166,43),false)
	graphics_open.name = "OpenGraphics"
	graphics_open.pressed.connect(_open_graphics)
	for i in VOLUME_BUSES.size():
		var bus_name: StringName = VOLUME_BUSES[i]
		var y := 87.0 + 56.0*i
		_place(_label(options_card,VOLUME_LABELS[i],14,AQUA),Vector2(31,y),Vector2(265,24))
		var value_label := _label(options_card,"%d%%" % _volume_levels[bus_name],15,GOLD)
		value_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
		_place(value_label,Vector2(378,y),Vector2(91,24))
		_volume_labels[bus_name] = value_label
		var slider := HSlider.new()
		slider.name = ["MasterVolume","MusicVolume","EffectsVolume"][i]
		slider.accessibility_name = VOLUME_LABELS[i].capitalize()
		slider.tooltip_text = ["All audio. Zero mutes the entire game.","Music and radio volume, relative to Master.","Sound effects and ambience, relative to Master."][i]
		slider.max_value = 100
		slider.step = 1
		slider.value = _volume_levels[bus_name]
		slider.add_theme_stylebox_override("slider",_style(Color("#1a2d3a"),Color("#34505a"),4))
		slider.add_theme_stylebox_override("grabber_area",_style(Color("#4b9b9d"),Color.TRANSPARENT,4))
		slider.add_theme_stylebox_override("grabber_area_highlight",_style(Color("#73bfc0"),Color.TRANSPARENT,4))
		options_card.add_child(slider)
		_place(slider,Vector2(30,y+23),Vector2(440,30))
		_volume_sliders[bus_name] = slider
		slider.value_changed.connect(_volume_changed.bind(bus_name))
		if i==0:
			volume_slider = slider
	for i in TOGGLE_CONTROLS.size():
		var action: StringName = TOGGLE_CONTROLS[i]
		var button := CheckButton.new()
		button.name = "Toggle"+String(action).capitalize()
		button.text = "TOGGLE "+String(action).to_upper()
		button.accessibility_name = "Toggle "+String(action)
		button.add_theme_font_size_override("font_size",15)
		button.add_theme_color_override("font_color",PAPER)
		button.button_pressed = _control_toggles[action]
		options_card.add_child(button)
		_place(button,Vector2(30,258+i*41),Vector2(440,37))
		button.toggled.connect(_toggle_control_changed.bind(action))
		control_toggle_buttons[action] = button
	surface_wear_check = CheckButton.new()
	surface_wear_check.name = "SurfaceWear"
	surface_wear_check.text = "SURFACE DEGRADATION"
	surface_wear_check.accessibility_name = "Surface degradation"
	surface_wear_check.tooltip_text = "Cosmetic wear builds up while playing. Turning it off hides and pauses wear without resetting your progress."
	surface_wear_check.button_pressed = _surface_age.enabled
	surface_wear_check.add_theme_font_size_override("font_size",15)
	surface_wear_check.add_theme_color_override("font_color",PAPER)
	options_card.add_child(surface_wear_check)
	_place(surface_wear_check,Vector2(30,381),Vector2(267,37))
	surface_wear_check.toggled.connect(_surface_wear_changed)
	_jukebox_card = Panel.new()
	_jukebox_card.name = "MeridianJukebox"
	_jukebox_card.add_theme_stylebox_override("panel",_style(Color("#0b1a25fa"),Color("#33586a"),16))
	menu.add_child(_jukebox_card)
	_dock(_jukebox_card,Vector2(.5,.5),Vector2(-250,-137),Vector2(500,274))
	_place(_label(_jukebox_card,"RADIO TRACK PICKER",26),Vector2(28,18),Vector2(444,39))
	_place(_label(_jukebox_card,"RADIO / ORIGINAL SCORE / AMBIENCE",13,AQUA),Vector2(28,62),Vector2(444,25))
	jukebox_picker = OptionButton.new()
	jukebox_picker.name = "JukeboxTrack"
	jukebox_picker.accessibility_name = "Choose a radio track for gameplay"
	jukebox_picker.tooltip_text = "Choose an installed track or turn the radio off. Playback resumes when gameplay resumes."
	jukebox_picker.clip_text = true
	jukebox_picker.add_item("RADIO OFF / AUTOMATIC AMBIENCE",-1)
	for index in FieldRadio.Catalogue.TRACKS.size():
		var song: Array = FieldRadio.Catalogue.TRACKS[index]
		jukebox_picker.add_item("%s / %s"%[song[0],song[1]],index)
	# OptionButton assigns implicit IDs for -1. Explicitly reserve a negative ID for Off.
	jukebox_picker.set_item_id(0,-1)
	for index in WORLD_AMBIENCE.JUKEBOX_TRACKS.size():
		jukebox_picker.add_item(WORLD_AMBIENCE.JUKEBOX_TRACKS[index],100+index)
	for index in FrontierScore.manual_track_count():
		jukebox_picker.add_item("SCORE / "+FrontierScore.manual_display_title(index),200+index)
	jukebox_picker.select(0)
	_jukebox_card.add_child(jukebox_picker)
	_place(jukebox_picker,Vector2(28,99),Vector2(444,41))
	_style_graphics_selector(jukebox_picker,false)
	jukebox_picker.item_selected.connect(_choose_jukebox)
	var ymca_show := _menu_button(_jukebox_card,"YMCA",Vector2(28,153),Vector2(213,42),false)
	ymca_show.name="QuickYMCA"
	ymca_show.pressed.connect(_choose_show_track.bind("YMCA"))
	var kickstart_show := _menu_button(_jukebox_card,"KICKSTART MY HEART",Vector2(259,153),Vector2(213,42),false)
	kickstart_show.name="QuickKickstart"
	kickstart_show.pressed.connect(_choose_show_track.bind("Kickstart My Heart"))
	var done := _menu_button(_jukebox_card,"RETURN TO GAME",Vector2(28,212),Vector2(444,42),false)
	done.pressed.connect(_close_jukebox)
	_jukebox_card.hide()
	_place(_label(options_card,"DIFFICULTY",14,AQUA),Vector2(30,434),Vector2(110,23))
	difficulty_picker = OptionButton.new()
	difficulty_picker.name = "Difficulty"
	difficulty_picker.accessibility_name = "Gameplay difficulty"
	difficulty_picker.tooltip_text = "Changes damage taken and health recovery. Takes effect when you resume."
	difficulty_picker.clip_text = true
	var tiers := ["Easy","Normal","Hard"]
	for i in tiers.size():
		difficulty_picker.add_item("%s: %s"%[tiers[i],player.DIFFICULTY_TITLES[i]],i)
	difficulty_picker.select(player.difficulty)
	difficulty_picker.item_selected.connect(_difficulty_changed)
	options_card.add_child(difficulty_picker)
	_place(difficulty_picker,Vector2(140,422),Vector2(329,39))
	_style_graphics_selector(difficulty_picker,false)
	var reset_audio := _menu_button(options_card,"RESET AUDIO",Vector2(307,386),Vector2(163,29),false)
	reset_audio.name = "ResetAudio"
	reset_audio.accessibility_name = "Restore all three audio levels to defaults"
	reset_audio.tooltip_text = "Restore Master, Music and Sound Effects to 100%. Other settings are preserved."
	reset_audio.pressed.connect(_reset_audio_levels)
	_place(_label(options_card,"HELD ART",14,AQUA),Vector2(30,482),Vector2(110,23))
	var art_picker := OptionButton.new()
	art_picker.name = "HeldArtPreview"
	art_picker.accessibility_name = "First-person held art framing"
	art_picker.tooltip_text = "Changes held art framing only. Aim, camera, and controls are unchanged."
	art_picker.clip_text = true
	for name: String in ["Standard","Sidearm 2×","Farline 1.75×","Both enlarged"]:
		art_picker.add_item(name)
	art_picker.select(_held_art_preset)
	options_card.add_child(art_picker)
	_place(art_picker,Vector2(140,470),Vector2(329,39))
	_style_graphics_selector(art_picker,false)
	art_picker.item_selected.connect(_held_art_changed)
	var back := _menu_button(options_card,"BACK",Vector2(29,524),Vector2(210,44),false)
	_changelog_open = _menu_button(options_card,"CHANGELOG ›",Vector2(251,524),Vector2(220,44),false)
	_changelog_open.name = "OpenChangelog"
	_changelog_open.accessibility_name = "Open the local game changelog"
	_changelog_open.pressed.connect(_open_changelog.bind(options_card,_changelog_open))
	back.name = "OptionsBack"
	back.pressed.connect(_close_options)
	options_card.hide()
	_build_changelog()
	_build_graphics_options()

func _build_credits() -> void:
	_credits_card = Panel.new()
	_credits_card.name = "CreditsCard"
	_credits_card.add_theme_stylebox_override("panel",_style(Color("#0b1a25fa"),Color("#33586a"),16))
	menu.add_child(_credits_card)
	_place(_label(_credits_card,"CREDITS",32),Vector2(28,20),Vector2(444,45))
	_place(_label(_credits_card,"MODEL CREDITS",13,AQUA),Vector2(29,70),Vector2(442,24))
	const MODEL_CREDITS := [
		["Kel-Tec KS7","Vasily","KelTecKS7Credit","VasilyCredit"],
		["Desert Tech MDR","D_U","DesertTechMDRCredit","DUCredit"],
		["Soyuz + Apollo","Yevheniia Lenda","SoyuzApolloCredit","YevheniiaLendaCredit"],
		["Anton Chigurh weapon","Salkov","CinemaPropCredit","SalkovCredit"],
	]
	for i in MODEL_CREDITS.size():
		var entry: Array = MODEL_CREDITS[i]
		var y := 107.0 + float(i)*43.0
		var model := _label(_credits_card,entry[0],20,PAPER)
		model.name = entry[2]
		_place(model,Vector2(29,y),Vector2(244,34))
		var author := _label(_credits_card,entry[1],20,GOLD)
		author.name = entry[3]
		author.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
		_place(author,Vector2(279,y),Vector2(192,34))
	for entry: Array in [
		["Original source","https://sketchfab.com/models/7dbca7b376be42a997e1b07116b99e5e/embed","CinemaCreditSource"],
		["CC BY 4.0","https://creativecommons.org/licenses/by/4.0/","CinemaCreditLicense"],
	]:
		var link := LinkButton.new()
		link.name = entry[2]
		link.text = entry[0]
		link.uri = entry[1]
		link.add_theme_font_size_override("font_size",15)
		link.add_theme_color_override("font_color",AQUA)
		_credits_card.add_child(link)
		_place(link,Vector2(29 if entry[2]=="CinemaCreditSource" else 147,266),Vector2(112,23))
	_credits_back = _menu_button(_credits_card,"BACK",Vector2(29,304),Vector2(123,47),false)
	_credits_back.name = "CreditsBack"
	_credits_back.pressed.connect(_close_credits)
	_credits_card.hide()
	get_viewport().size_changed.connect(_update_credits_layout)
	_update_credits_layout()

func _update_credits_layout() -> void:
	_layout_credits_for(get_viewport().get_visible_rect().size)

func _layout_credits_for(visible_size: Vector2) -> void:
	const CARD := Vector2(500,376)
	_dock(_credits_card,Vector2(.5,.5),-CARD*.5,CARD)
	_credits_card.pivot_offset = CARD*.5
	var available := visible_size-Vector2(minf(28.0,visible_size.x*.5),minf(28.0,visible_size.y*.5))
	_credits_card.scale = Vector2.ONE*clampf(minf(available.x/CARD.x,available.y/CARD.y),.001,1.0)

func _open_credits() -> void:
	if playing or not menu.visible or not (menu_card.visible or _title_screen.visible):
		return
	_hide_menu_entry()
	_credits_card.show()
	_credits_back.grab_focus()

func _close_credits() -> void:
	_credits_card.hide()
	_show_menu_entry("TitleCredits",_credits_open)

func _build_changelog() -> void:
	_changelog_card = Panel.new()
	_changelog_card.name = "ChangelogCard"
	_changelog_card.add_theme_stylebox_override("panel",_style(Color("#0b1a25fa"),Color("#33586a"),16))
	menu.add_child(_changelog_card)
	_place(_label(_changelog_card,"CHANGELOG",32),Vector2(26,16),Vector2(478,46))
	_place(_label(_changelog_card,"RUNNING BUILD  v%s  /  OFFLINE NOTES" % version,13,AQUA),
		Vector2(28,65),Vector2(475,24))
	_changelog_scroll = ScrollContainer.new()
	_changelog_scroll.name = "ReleaseNotesScroll"
	_changelog_scroll.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	_changelog_scroll.focus_mode = Control.FOCUS_ALL
	_changelog_scroll.accessibility_name = "Scrollable release history, newest first"
	_changelog_card.add_child(_changelog_scroll)
	_place(_changelog_scroll,Vector2(28,101),Vector2(487,278))
	var space := MarginContainer.new()
	space.add_theme_constant_override("margin_right",15)
	space.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	space.mouse_filter = Control.MOUSE_FILTER_PASS
	_changelog_scroll.add_child(space)
	_changelog_sections = VBoxContainer.new()
	_changelog_sections.name = "ReleaseSections"
	_changelog_sections.add_theme_constant_override("separation",9)
	_changelog_sections.mouse_filter = Control.MOUSE_FILTER_PASS
	space.add_child(_changelog_sections)
	_changelog_back = _menu_button(_changelog_card,"BACK",Vector2(28,398),Vector2(123,49),false)
	_changelog_back.name = "ChangelogBack"
	_changelog_back.pressed.connect(_close_changelog)
	_changelog_detail = _menu_button(_changelog_card,"FULL NOTES",Vector2(166,398),Vector2(170,49),false)
	_changelog_detail.name = "ReleaseDetailToggle"
	_changelog_detail.pressed.connect(_toggle_changelog_detail)
	_changelog_scroll.focus_neighbor_left = _changelog_scroll.get_path_to(_changelog_back)
	_changelog_scroll.focus_neighbor_right = _changelog_scroll.get_path_to(_changelog_detail)
	_changelog_back.focus_neighbor_left = _changelog_back.get_path_to(_changelog_scroll)
	_changelog_back.focus_neighbor_right = _changelog_back.get_path_to(_changelog_detail)
	_changelog_detail.focus_neighbor_left = _changelog_detail.get_path_to(_changelog_back)
	_changelog_detail.focus_neighbor_right = _changelog_detail.get_path_to(_changelog_scroll)
	_changelog_card.hide()
	get_viewport().size_changed.connect(_update_changelog_layout)
	_update_changelog_layout()

func _update_changelog_layout() -> void:
	_layout_changelog_for(get_viewport().get_visible_rect().size)

func _layout_changelog_for(visible_size: Vector2) -> void:
	const CARD_SIZE := Vector2(544,473)
	_dock(_changelog_card,Vector2(.5,.5),-CARD_SIZE*.5,CARD_SIZE)
	_changelog_card.pivot_offset = CARD_SIZE*.5
	var max_scale := 1.6 if visible_size.y>visible_size.x else 1.0
	var scale_factor := clampf(minf(visible_size.x/CARD_SIZE.x,visible_size.y/CARD_SIZE.y)*.91,.001,max_scale)
	_changelog_card.scale = Vector2.ONE*scale_factor

func _open_changelog(origin_panel: Panel, origin_button: Button) -> void:
	if not origin_panel.visible or playing:
		return
	_changelog_origin_panel = origin_panel
	_changelog_origin = origin_button
	if _changelog_sections.get_child_count()==0:
		_build_changelog_sections()
	origin_panel.hide()
	_changelog_card.show()
	_changelog_scroll.scroll_vertical = 0
	_changelog_scroll.grab_focus()

func _close_changelog() -> void:
	_changelog_card.hide()
	if is_instance_valid(_changelog_origin_panel):
		_changelog_origin_panel.show()
	if is_instance_valid(_changelog_origin):
		_changelog_origin.grab_focus()

func _toggle_changelog_detail() -> void:
	_changelog_full = not _changelog_full
	_changelog_detail.text = "SHORT NOTES" if _changelog_full else "FULL NOTES"
	for child in _changelog_sections.get_children():
		_changelog_sections.remove_child(child)
		child.queue_free()
	_build_changelog_sections()
	_changelog_scroll.scroll_vertical = 0
	_changelog_detail.grab_focus()

func _build_changelog_sections() -> void:
	var entries := RELEASE_NOTES.read_for(version)
	if entries.is_empty():
		_label(_changelog_sections,"Notes are not available for this build.",17,PAPER)
		return
	for i in entries.size():
		var entry: Dictionary = entries[i]
		if i>0:
			var divider := HSeparator.new()
			divider.mouse_filter = Control.MOUSE_FILTER_IGNORE
			_changelog_sections.add_child(divider)
		var heading := _label(_changelog_sections,"v%s" % entry.version,20,GOLD)
		heading.name = "ReleaseHeading"+str(i)
		heading.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
		var body := _label(_changelog_sections,entry.body if _changelog_full else entry.summary,17,PAPER)
		body.name = "ReleaseBody"+str(i)
		body.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
		body.add_theme_constant_override("line_spacing",4)

func _build_graphics_options() -> void:
	graphics_card = Panel.new()
	graphics_card.name = "GraphicsOptions"
	graphics_card.add_theme_stylebox_override("panel",_style(Color("#0b1a25f4"),Color("#33586a"),16))
	menu.add_child(graphics_card)
	_dock(graphics_card,Vector2(.5,.5),Vector2(-250,-199),Vector2(500,398))
	_place(_label(graphics_card,"GRAPHICS",42),Vector2(29,18),Vector2(206,57))
	graphics_profile = OptionButton.new()
	graphics_profile.name = "GraphicsProfile"
	graphics_profile.accessibility_name = "Graphics quality preset"
	graphics_profile.tooltip_text = "Change rendering quality together. Visual style, camera motion, edge smoothing and frame rate are kept."
	graphics_card.add_child(graphics_profile)
	for title: String in GRAPHICS.PROFILE_NAMES:
		graphics_profile.add_item(title)
	graphics_profile.set_item_disabled(GRAPHICS.CUSTOM_PROFILE,true)
	graphics_profile.item_selected.connect(_apply_graphics_profile)
	var items := [
		["3D RESOLUTION",["Auto (recommended)","60%","75%","90%","100%"]],
		["TERRAIN DISTANCE",["Default","Short","Standard","Extended"]],
		["SUN SHADOWS",["Platform default","Off","On"]],
		["BIKE MIRRORS",["Off","Live","Sharper (desktop)"]],
		["GROUND FOLIAGE",["Full","Reduced","Sparse"]],
		["EDGE SMOOTHING",["Off","4× MSAA"]],
		["CAMERA MOTION",["Reduced","Standard"]],
		["FRAME RATE LIMIT",["Default","30 FPS","60 FPS","120 FPS"]],
		["VISUAL STYLE",["Original","High Noon Tricolor"]],
	]
	for i in GRAPHICS.KEYS.size():
		var key: StringName = GRAPHICS.KEYS[i]
		var y := 88.0+float(i)*42.0
		var label: String = items[i][0]
		var title_label := _label(graphics_card,label,14,AQUA)
		_graphics_labels[key] = title_label
		_place(title_label,Vector2(30,y+6),Vector2(206,24))
		var button := OptionButton.new()
		button.name = "Graphics_"+String(key)
		button.accessibility_name = label.to_lower().capitalize()
		button.add_theme_font_size_override("font_size",15)
		for title: String in items[i][1]:
			button.add_item(title)
		if key==&"distance" and not _windows_graphics():
			button.set_item_disabled(3,true)
			button.set_item_tooltip(3,"Extended terrain is for the Windows executable.")
		if key==&"mirrors":
			button.set_item_disabled(2,OS.has_feature("web"))
			button.set_item_tooltip(2,"Higher resolution and smoother capture transitions. Optional, with a higher peak GPU cost.")
		if key==&"ground_foliage":
			button.tooltip_text = "Draw fewer small plants without changing solid trees or the map."
		if key==&"edge_smoothing":
			button.disabled = OS.has_feature("web")
			button.tooltip_text = "Available in the desktop build." if button.disabled else "Smooth jagged 3D outlines. Uses more GPU power; turn off if frames drop."
		if key==&"frame_limit":
			button.disabled = OS.has_feature("web")
			button.tooltip_text = "The browser controls frame pacing." if button.disabled else "Set an upper limit for rendered frames. Default leaves pacing to your display."
		if key==&"visual_style":
			button.tooltip_text = "High Noon Tricolor gives the 3D scene a crimson, cream and ink look. It does not change gameplay."
		graphics_card.add_child(button)
		_place(button,Vector2(245,y),Vector2(223,34))
		button.item_selected.connect(_graphics_changed.bind(key))
		graphics_controls[key] = button
	_sync_graphics_choices()
	graphics_feedback = _label(graphics_card,"Scene settings only. Menus and the HUD stay sharp.",13,MUTED)
	_place(graphics_feedback,Vector2(30,342),Vector2(440,25))
	var reset := _menu_button(graphics_card,"RESET DEFAULTS",Vector2(29,375),Vector2(211,43),false)
	reset.name = "GraphicsDefaults"
	reset.pressed.connect(_reset_graphics)
	var back := _menu_button(graphics_card,"BACK",Vector2(257,375),Vector2(212,43),false)
	back.name = "GraphicsBack"
	back.pressed.connect(_close_graphics)
	graphics_card.hide()
	get_viewport().size_changed.connect(_update_graphics_layout)
	_update_graphics_layout()

func _update_graphics_layout() -> void:
	_layout_graphics_for(get_viewport().get_visible_rect().size)

# Centered dialogs keep their authored control sizes and fit as a unit.
func _fit_centered_card(panel: Panel,visible_size: Vector2,maximum: float = 1.0) -> void:
	if not is_instance_valid(panel) or panel.size.x<=0.0 or panel.size.y<=0.0:
		return
	panel.pivot_offset = panel.size*.5
	var limit := minf(visible_size.x*.92/panel.size.x,visible_size.y*.92/panel.size.y)
	panel.scale = Vector2.ONE*clampf(limit,.001,maximum)

func _layout_pause_overlay_for(visible_size: Vector2) -> void:
	if not is_instance_valid(menu_card):
		return
	const EXTENT := Vector2(500,532)
	var margin := clampf(visible_size.x*.032,8.0,34.0)
	var wide := visible_size.x>=visible_size.y
	var available_width := visible_size.x*(.43 if wide else .92)
	var factor := clampf(minf(available_width/EXTENT.x,(visible_size.y-2.0*margin)/EXTENT.y),.001,.84)
	# Keep the game view open to the left. In a tall window the
	# proportional size reduces naturally but the card still docks right.
	_dock(menu_card,Vector2(1,.5),Vector2(-EXTENT.x-margin,-EXTENT.y*.5),EXTENT)
	menu_card.pivot_offset = Vector2(EXTENT.x,EXTENT.y*.5)
	menu_card.scale = Vector2.ONE*factor

func _layout_graphics_for(visible_size: Vector2) -> void:
	if not is_instance_valid(graphics_card):
		return
	var portrait := visible_size.y>visible_size.x
	var stride := 64.0 if portrait else 42.0
	var extra := stride*maxi(0,GRAPHICS.KEYS.size()-6)
	var height := (612.0 if portrait else 440.0)+extra
	var row_height := 61.0 if portrait else 34.0
	_dock(graphics_card,Vector2(.5,.5),Vector2(-250,-height*.5),Vector2(500,height))
	_fit_centered_card(graphics_card,visible_size,2.15 if portrait else 1.0)
	# Keep both the entry points and every secondary fixed-size dialog
	# inside the same safe area, including unusually short windows.
	var entry_max := maxf(1.0,graphics_card.scale.x) if portrait else 1.0
	_fit_centered_card(options_card,visible_size,entry_max)
	_layout_pause_overlay_for(visible_size)
	for panel: Panel in [_jukebox_card,_playtest_card,_title_report_card,
		_playtest_stream_card,_playtest_stream_clear_card,clear_card]:
		_fit_centered_card(panel,visible_size)
	_place(graphics_profile,Vector2(245,17 if portrait else 29),Vector2(223,row_height))
	_style_graphics_selector(graphics_profile,portrait)
	if is_instance_valid(jukebox_picker):
		_style_graphics_selector(jukebox_picker,false)
	for i in GRAPHICS.KEYS.size():
		var key: StringName = GRAPHICS.KEYS[i]
		var y := 88.0+i*stride
		var label: Label = _graphics_labels[key]
		var control: OptionButton = graphics_controls[key]
		label.add_theme_font_size_override("font_size",18 if portrait else 14)
		_style_graphics_selector(control,portrait)
		_place(label,Vector2(30,y+(16 if portrait else 6)),Vector2(206,28))
		_place(control,Vector2(245,y),Vector2(223,row_height))
	graphics_feedback.add_theme_font_size_override("font_size",16 if portrait else 13)
	var feedback_y := (487.0 if portrait else 342.0)+extra
	_place(graphics_feedback,Vector2(30,feedback_y),Vector2(440,31))
	var foot := (535.0 if portrait else 375.0)+extra
	var foot_height := 61 if portrait else 43
	_place(graphics_card.get_node("GraphicsDefaults"),Vector2(29,foot),Vector2(211,foot_height))
	_place(graphics_card.get_node("GraphicsBack"),Vector2(257,foot),Vector2(212,foot_height))

func _report_from_menu_popup(event: InputEvent, popup: PopupMenu) -> void:
	if not event is InputEventKey or event.echo or _title_report_capture_pending or _title_report_card.visible:
		return
	if event.physical_keycode==KEY_N:
		popup.set_input_as_handled()
		if event.pressed:
			_mark_report_screen(_current_report_context(),popup)
		else:
			_screen_report_press = -1
	elif event.physical_keycode==KEY_F8 and event.pressed:
		popup.set_input_as_handled()
		_mark_report_screen(_current_report_context(),popup)
		_open_held_screen_report(_screen_report_generation)

func _style_graphics_selector(control: OptionButton,portrait: bool) -> void:
	var popup := control.get_popup()
	var report_callback := _report_from_menu_popup.bind(popup)
	if not popup.window_input.is_connected(report_callback):
		popup.window_input.connect(report_callback)
	control.add_theme_font_size_override("font_size",20 if portrait else 15)
	control.get_popup().add_theme_font_size_override("font_size",20 if portrait else 15)
	if portrait:
		control.get_popup().add_theme_constant_override("v_separation",24)
	else:
		control.get_popup().remove_theme_constant_override("v_separation")

func _build_ui() -> void:
	var layer := CanvasLayer.new()
	add_child(layer)
	hud = Control.new()
	hud.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	hud.mouse_filter = Control.MOUSE_FILTER_IGNORE
	layer.add_child(hud)
	var frame_meter := FRAME_METER.new()
	frame_meter.name = "FrameMeter"
	frame_meter.position = Vector2(16,12)
	frame_meter.mouse_filter = Control.MOUSE_FILTER_IGNORE
	frame_meter.add_theme_font_size_override("font_size",13)
	frame_meter.add_theme_color_override("font_color",PAPER)
	frame_meter.add_theme_color_override("font_outline_color",Color("#101d26"))
	frame_meter.add_theme_constant_override("outline_size",5)
	hud.add_child(frame_meter)
	damage_feedback = DAMAGE_FEEDBACK.new()
	damage_feedback.name = "IncomingDamage"
	hud.add_child(damage_feedback)
	damage_feedback.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	_utility_radio = FieldRadio.new()
	_utility_radio.name = "FieldRadio"
	add_child(_utility_radio)
	player.motorcycle_radio_boost = _utility_radio.kickstart_playing
	player.motorcycle_party_charge = _utility_radio.rainbow_requested
	_utility_radio.station_changed.connect(_update_utility_label)
	_utility_light = SpotLight3D.new()
	_utility_light.name = "FieldFlashlight"
	_utility_light.light_color = Color("#fff0d2")
	_utility_light.light_energy = 3.4
	_utility_light.spot_range = 28.0
	_utility_light.spot_angle = 32.0
	_utility_light.shadow_enabled = false
	player.camera.add_child(_utility_light)
	_utility_light.hide()

	_frontier_dialogue = _label(hud,"",15,AQUA)
	_frontier_dialogue.name = "FrontierDialogue"
	_frontier_dialogue.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	_frontier_dialogue.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_frontier_dialogue.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	_frontier_dialogue.add_theme_color_override("font_outline_color",Color("#12212d"))
	_frontier_dialogue.add_theme_constant_override("outline_size",5)
	get_viewport().size_changed.connect(_update_frontier_dialogue_layout)
	_update_frontier_dialogue_layout()
	_frontier_dialogue.hide()
	_reward_notice = Panel.new()
	_reward_notice.name = "RewardUnlockNotice"
	_reward_notice.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_reward_notice.add_theme_stylebox_override("panel",_style(Color("#0b1a25e8"),Color("#c3a16c"),8))
	hud.add_child(_reward_notice)
	_reward_notice_title = _label(_reward_notice,"",13,GOLD)
	_reward_notice_detail = _label(_reward_notice,"",10,PAPER)
	_reward_notice_emblem = RewardNoticeEmblem.new()
	_reward_notice_emblem.name = "UnlockEmblem"
	_reward_notice_emblem.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_reward_notice.add_child(_reward_notice_emblem)
	_reward_notice_mark = _label(_reward_notice,"",15,GOLD)
	_reward_notice_mark.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_reward_notice_mark.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	_reward_notice_progress = ColorRect.new()
	_reward_notice_progress.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_reward_notice.add_child(_reward_notice_progress)
	for line: Label in [_reward_notice_title,_reward_notice_detail]:
		line.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
		line.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
		line.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	_layout_reward_notice()
	hud.resized.connect(_layout_reward_notice)
	_reward_notice.hide()
	var bottom := Panel.new()
	bottom.mouse_filter = Control.MOUSE_FILTER_IGNORE
	bottom.add_theme_stylebox_override("panel", _style(Color("#0e1a26e0"), Color("#294856")))
	hud.add_child(bottom)
	bottom.name = "WeaponPanel"
	_dock(bottom, Vector2(0, 1), Vector2(19, -90), Vector2(254, 71))
	weapon = _label(bottom, SLOT_LABELS[0], 19)
	_place(weapon, Vector2(12, 5), Vector2(132, 27))
	magazine = _label(bottom, "", 14, MUTED)
	magazine.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
	_place(magazine, Vector2(142, 7), Vector2(99, 25))
	hp = _label(bottom, "HP 100", 12)
	_place(hp, Vector2(12, 34), Vector2(53, 17))
	health_bar = ProgressBar.new()
	health_bar.name = "HealthMeter"
	health_bar.mouse_filter = Control.MOUSE_FILTER_IGNORE
	health_bar.max_value = 100.0
	health_bar.show_percentage = false
	health_bar.add_theme_stylebox_override("background",_style(Color("#314452"),Color.TRANSPARENT,2))
	health_bar.add_theme_stylebox_override("fill",_style(Color.WHITE,Color.TRANSPARENT,2))
	bottom.add_child(health_bar)
	_place(health_bar,Vector2(12,51),Vector2(55,4))
	utility_label = _label(bottom, "", 11, MUTED)
	utility_label.name = "FieldUtility"
	_place(utility_label, Vector2(69, 35), Vector2(59, 19))
	radio_status_label = _label(hud, "", 10, PAPER)
	radio_status_label.name = "FieldRadioStatus"
	radio_status_label.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	radio_status_label.text_overrun_behavior = TextServer.OVERRUN_NO_TRIMMING
	get_viewport().size_changed.connect(_layout_radio_status)
	_layout_radio_status()
	_update_utility_label()
	special = _label(bottom, "SUPER  0%", 11, AQUA)
	special.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
	_place(special, Vector2(124, 35), Vector2(117, 19))
	timer_bar = ProgressBar.new()
	timer_bar.mouse_filter = Control.MOUSE_FILTER_IGNORE
	timer_bar.max_value = 1.0
	timer_bar.show_percentage = false
	timer_bar.add_theme_stylebox_override("background", _style(Color("#213742"), Color.TRANSPARENT, 2))
	timer_bar.add_theme_stylebox_override("fill", _style(Color.WHITE, Color.TRANSPARENT, 2))
	bottom.add_child(timer_bar)
	_place(timer_bar, Vector2(12, 60), Vector2(230, 3))

	grenade_icon = Control.new()
	grenade_icon.name = "GrenadeIcon"
	grenade_icon.mouse_filter = Control.MOUSE_FILTER_IGNORE
	hud.add_child(grenade_icon)
	_dock(grenade_icon, Vector2.ONE, Vector2(-65, -65), Vector2(46, 46))
	grenade_icon.draw.connect(_draw_grenade_icon)

	crosshair = Control.new()
	crosshair.mouse_filter = Control.MOUSE_FILTER_IGNORE
	crosshair.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	hud.add_child(crosshair)
	crosshair.draw.connect(_draw_crosshair)
	lift_hint = _label(hud,"",17,AQUA)
	lift_hint.horizontal_alignment=HORIZONTAL_ALIGNMENT_CENTER
	lift_hint.add_theme_constant_override("outline_size",6)
	lift_hint.add_theme_color_override("font_outline_color",Color("#101d26"))
	lift_hint.autowrap_mode=TextServer.AUTOWRAP_WORD_SMART
	get_viewport().size_changed.connect(_update_lift_hint_layout)
	_update_lift_hint_layout()
	lift_hint.hide()
	wheel_overlay = Control.new()
	wheel_overlay.mouse_filter = Control.MOUSE_FILTER_IGNORE
	wheel_overlay.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	hud.add_child(wheel_overlay)
	wheel_overlay.draw.connect(_draw_weapon_wheel)
	wheel_overlay.hide()
	gear_wheel = Control.new()
	gear_wheel.name = "CommanderGearWheel"
	gear_wheel.mouse_filter = Control.MOUSE_FILTER_IGNORE
	gear_wheel.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	hud.add_child(gear_wheel)
	gear_wheel.draw.connect(_draw_gear_wheel)
	gear_wheel.hide()
	atlas = ATLAS.new()
	atlas.name = "BasinAtlas"
	atlas.terrain = arena.open_world
	atlas.main_fortress = main_fortress
	atlas.actor = player
	hud.add_child(atlas)
	atlas.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	get_viewport().size_changed.connect(_layout_atlas)
	_layout_atlas()
	atlas.travel_requested.connect(_atlas_travel)
	atlas.practice_marker_tapped.connect(func():
		if current_range==ARENA.RangeId.TUTORIAL and atlas.practice_touch_map:
			arena.record_port_atlas_practice(player.global_position,false,playing and capture_confirmed and not dead))
	atlas.hide()
	atlas.visibility_changed.connect(_sync_modal_directional_input)
	utility_wheel = Utility.new()
	utility_wheel.name = "UtilityGearWheel"
	utility_wheel.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	hud.add_child(utility_wheel)
	utility_wheel.hide()
	utility_wheel.visibility_changed.connect(_sync_modal_directional_input)
	gear_wheel.visibility_changed.connect(_sync_modal_directional_input)
	_update_atlas_waypoints()
	atlas.restore_exploration(_campaign.get("atlas_exploration"))
	atlas.restore_pin(_campaign.get("atlas_pin",{}))
	atlas.pin_changed.connect(func(): _save_campaign(false))
	navigation_title = _label(hud,"",13,Color("#fa8fea"))
	navigation_title.name = "NavigationPinDestination"
	navigation_title.mouse_filter = Control.MOUSE_FILTER_IGNORE
	navigation_title.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	navigation_title.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	navigation_title.add_theme_constant_override("outline_size",5)
	navigation_title.add_theme_color_override("font_outline_color",Color("#101d26"))
	navigation_title.hide()
	navigation_hint = _label(hud,"",14,Color("#fa8fea"))
	navigation_hint.name = "NavigationPinHint"
	navigation_hint.mouse_filter = Control.MOUSE_FILTER_IGNORE
	navigation_hint.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	navigation_hint.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	navigation_hint.add_theme_constant_override("outline_size",5)
	navigation_hint.add_theme_color_override("font_outline_color",Color("#101d26"))
	navigation_hint.hide()
	get_viewport().size_changed.connect(_update_navigation_layout)
	_update_navigation_layout()
	minimap = MINIMAP.new()
	minimap.name = "BasinMinimap"
	minimap.terrain = arena.open_world
	minimap.actor = player
	minimap.atlas = atlas
	hud.add_child(minimap)
	get_viewport().size_changed.connect(_layout_minimap)
	_layout_minimap()
	minimap.hide()
	# The model gallery renders above the gameplay HUD.
	var marker_layer := CanvasLayer.new()
	marker_layer.layer = 80
	add_child(marker_layer)
	_playtest_marker_hint = _label(marker_layer,"",14,Color("#fa8fea"))
	_playtest_marker_hint.name = "PlaytestMarkerHint"
	_playtest_marker_hint.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_playtest_marker_hint.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_playtest_marker_hint.add_theme_constant_override("outline_size",5)
	_playtest_marker_hint.add_theme_color_override("font_outline_color",Color("#101d26"))
	_playtest_marker_hint.autowrap_mode=TextServer.AUTOWRAP_WORD_SMART
	get_viewport().size_changed.connect(_update_playtest_hint_layout)
	_update_playtest_hint_layout()
	_playtest_marker_hint.hide()
	_playtest_marker_editor = Panel.new()
	_playtest_marker_editor.name = "PlaytestMarkerDescription"
	_playtest_marker_editor.add_theme_stylebox_override("panel",_style(Color("#0e1a26f8"),Color("#986f9f"),9))
	marker_layer.add_child(_playtest_marker_editor)
	_playtest_marker_editor.pivot_offset=Vector2(215,94)
	_dock(_playtest_marker_editor,Vector2(.5,.5),Vector2(-215,-94),Vector2(430,188))
	_place(_label(_playtest_marker_editor,"DESCRIBE THIS MOMENT",20),Vector2(18,11),Vector2(390,30))
	_playtest_marker_detail = _label(_playtest_marker_editor,"Keep without text, save a description, or cancel with Esc.",12,MUTED)
	_place(_playtest_marker_detail,Vector2(18,43),Vector2(390,23))
	_playtest_marker_text = LineEdit.new()
	_playtest_marker_text.name = "MarkerText"
	_playtest_marker_text.max_length = 0
	_playtest_marker_text.placeholder_text = "What happened?"
	_playtest_marker_editor.add_child(_playtest_marker_text)
	_place(_playtest_marker_text,Vector2(18,75),Vector2(394,38))
	_playtest_marker_text.text_changed.connect(_update_playtest_description_count)
	_playtest_marker_text.text_submitted.connect(func(value: String): _finish_playtest_marker(value,true))
	var marker_cancel := _menu_button(_playtest_marker_editor,"CANCEL MARK",Vector2(18,129),Vector2(111,42),false)
	var marker_keep := _menu_button(_playtest_marker_editor,"KEEP MARK",Vector2(138,129),Vector2(103,42),false)
	var marker_save := _menu_button(_playtest_marker_editor,"SAVE DESCRIPTION",Vector2(250,129),Vector2(162,42),true)
	for button: Button in [marker_cancel,marker_keep,marker_save]:
		button.add_theme_font_size_override("font_size",14)
	marker_cancel.name = "CancelPlaytestMark"
	marker_keep.name = "KeepPlaytestMark"
	marker_cancel.pressed.connect(func(): _finish_playtest_marker("",true,true))
	marker_keep.pressed.connect(func(): _finish_playtest_marker("",true))
	marker_save.pressed.connect(func(): _finish_playtest_marker(_playtest_marker_text.text,true))
	get_viewport().size_changed.connect(_update_playtest_marker_layout)
	_update_playtest_marker_layout()
	_playtest_marker_editor.hide()

	boss_panel = Panel.new()
	boss_panel.name = "CommanderBossBar"
	boss_panel.mouse_filter = Control.MOUSE_FILTER_IGNORE
	boss_panel.add_theme_stylebox_override("panel",_style(Color("#100e1def"),Color("#6f5569"),8))
	hud.add_child(boss_panel)
	_dock(boss_panel,Vector2(0.5,0),Vector2(-252,16),Vector2(504,67))
	boss_title = _label(boss_panel,"",19,PAPER)
	boss_title.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_place(boss_title,Vector2(8,3),Vector2(488,25))
	boss_ability = _label(boss_panel,"",11,MUTED)
	boss_ability.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_place(boss_ability,Vector2(8,26),Vector2(488,15))
	boss_health = ProgressBar.new()
	boss_health.mouse_filter = Control.MOUSE_FILTER_IGNORE
	boss_health.show_percentage = false
	boss_health.add_theme_stylebox_override("background",_style(Color("#292430"),Color.TRANSPARENT,2))
	boss_panel.add_child(boss_health)
	_place(boss_health,Vector2(10,45),Vector2(484,14))
	get_viewport().size_changed.connect(_layout_top_status_panel)
	boss_panel.hide()
	boss_panel.visibility_changed.connect(_layout_top_status_panel)
	_layout_top_status_panel()


	menu = Control.new()
	menu.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	layer.add_child(menu)
	var shade := ColorRect.new()
	shade.color = Color(0.02, 0.04, 0.055, 0.25)
	shade.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	menu.add_child(shade)
	var front_backing := ColorRect.new()
	front_backing.name = "TitleModalBackdrop"
	front_backing.color = Color("#161116")
	front_backing.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	menu.add_child(front_backing)
	front_backing.hide()
	_title_screen = TITLE_SCREEN.new()
	menu.add_child(_title_screen)
	var title_nav := {
		"PlayCampaign": ["NEW GAME  →",_start_campaign_from_title],
		"TitleOptions": ["OPTIONS",_open_options],
		"TitleWorkshop": ["WORKSHOP",_open_workshop_models],
		"TitleChangelog": ["CHANGELOG",func():
			_open_changelog(_title_screen,_title_screen.buttons["TitleChangelog"])],
		"TitleCredits": ["CREDITS",_open_credits],
		"TitlePlaytest": ["REPORT ISSUE",_open_title_report],
	}
	var packaged_windows := OS.has_feature("windows") and not OS.has_feature("editor")
	if packaged_windows:
		title_nav["TitleUpdates"] = ["CHECK FOR UPDATES",func(): pass]
	title_nav["TitleClearSave"] = ["CLEAR SAVE",_ask_clear_save]
	_title_screen.build_title(version,title_nav,arena.open_world,_play_menu_confirmation)
	menu.visibility_changed.connect(func():
		if menu.visible:
			front_backing.visible = not started and not dead and not is_instance_valid(_surface_workshop)
	)
	var card := Panel.new()
	card.add_theme_stylebox_override("panel", _style(Color("#0b1a25f9"), Color("#517d82"), 12))
	menu.add_child(card)
	card.name = "MenuCard"
	menu_card = card
	_layout_pause_overlay_for(get_viewport().get_visible_rect().size)
	var edge := ColorRect.new()
	edge.color = Color("#64b6ad")
	edge.mouse_filter = Control.MOUSE_FILTER_IGNORE
	card.add_child(edge)
	_place(edge,Vector2(14,21),Vector2(3,490))
	var field_test := version.get_slice(".",1)
	var build_label := "FIELD TEST %s    /    v%s" % [field_test,version] if field_test.is_valid_int() else "BUILD    /    %s" % version
	var build_stamp := _label(card,build_label,15,AQUA)
	build_stamp.name = "PauseBuildStamp"
	_place(build_stamp, Vector2(29,26), Vector2(440,25))
	title_label = _label(card, "CRACKSHOT", 58)
	_place(title_label, Vector2(25, 65), Vector2(447, 73))
	subhead = _label(card, "", 16, GOLD)
	_place(subhead, Vector2(29, 135), Vector2(440, 22))
	# Detailed zone/score information no longer competes with the live map.
	score_label = _label(card, "", 10, MUTED)
	score_label.name = "PausedFieldStatus"
	score_label.text_overrun_behavior = TextServer.OVERRUN_TRIM_ELLIPSIS
	_place(score_label, Vector2(29, 158), Vector2(440, 31))
	play_button = _menu_button(card, "ENTER", Vector2(29, 190), Vector2(442, 52), true)
	play_button.name = "PlayRangeButton"
	play_button.pressed.connect(_start)
	main_menu_button = _menu_button(card,"MAIN MENU",Vector2(258,255),Vector2(213,44),false)
	main_menu_button.name="ReturnToTitle"
	main_menu_button.pressed.connect(_return_to_title)
	clear_save_button = _menu_button(card,"CLEAR SAVE",Vector2(258,255),Vector2(213,44),false)
	clear_save_button.name="ClearSave"
	clear_save_button.pressed.connect(_ask_clear_save)
	_autosave_menu_label = _label(card,"AUTOSAVE ON",13,AQUA)
	_place(_autosave_menu_label,Vector2(30,263),Vector2(205,36))
	options_button = _menu_button(card,"OPTIONS",Vector2(29,311),Vector2(213,44),false)
	options_button.name = "OpenOptions"
	options_button.pressed.connect(_open_options)
	if OS.has_feature("windows") and not OS.has_feature("editor"):
		var update_button := _menu_button(card,"CHECK FOR UPDATES",Vector2(258,311),Vector2(213,44),false)
		var updates := WINDOWS_UPDATES.new()
		add_child(updates)
		var update_notice := _label(hud, "UPDATE READY   /   INSTALL FROM PAUSE MENU", 13, AQUA)
		update_notice.name = "WindowsUpdateNotice"
		update_notice.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
		_layout_windows_update_notice_for(update_notice,get_viewport().get_visible_rect().size)
		get_viewport().size_changed.connect(func():
			_layout_windows_update_notice_for(update_notice,get_viewport().get_visible_rect().size)
		)
		update_notice.hide()
		updates.update_staged.connect(func(_version: String):
			if playing:
				update_notice.show()
				get_tree().create_timer(6.0,true,false,true).timeout.connect(update_notice.hide,CONNECT_ONE_SHOT)
		)
		updates.before_relaunch = func() -> bool:
			if is_instance_valid(_surface_workshop) or _lift_in_transit():
				return false
			if started and not dead and not _save_campaign(false):
				return false
			if is_instance_valid(_playtest_stream) and _playtest_stream.enabled:
				_playtest_stream.inactive()
			if is_instance_valid(_windows_display_preferences):
				_windows_display_preferences.persist()
			return true
		updates.bind_button(update_button,version,_title_screen.buttons["TitleUpdates"])
	else:
		var compass := _label(card,"WEST: RANGES  /  EAST: TUTORIAL\nNORTH: EXIT",11,AQUA)
		compass.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
		_place(compass,Vector2(258,311),Vector2(213,44))
	save_button = _menu_button(card,"SAVE NOW",Vector2(29,365),Vector2(213,44),false)
	save_button.name = "SaveCheckpoint"
	save_button.pressed.connect(_manual_save_pressed)
	_playtest_button = _menu_button(card,"PLAYTEST REPORT",Vector2(258,365),Vector2(213,44),false)
	_playtest_button.name = "OpenPlaytestReport"
	_playtest_button.pressed.connect(_open_playtest)
	_workshop_button = _menu_button(card,"WORKSHOP",Vector2(29,420),Vector2(442,42),false)
	_workshop_button.name = "SurfaceWorkshop"
	_workshop_button.pressed.connect(_open_workshop_models)
	_changelog_menu_open = _menu_button(card,"CHANGELOG ›",Vector2(29,474),Vector2(213,42),false)
	_changelog_menu_open.name = "OpenMenuChangelog"
	_changelog_menu_open.accessibility_name = "Open the local game changelog"
	_changelog_menu_open.pressed.connect(_open_changelog.bind(card,_changelog_menu_open))
	_credits_open = _menu_button(card,"CREDITS ›",Vector2(258,474),Vector2(213,42),false)
	_credits_open.name = "OpenCredits"
	_credits_open.accessibility_name = "Open game credits"
	_credits_open.pressed.connect(_open_credits)
	_build_credits()
	_build_options()
	_build_playtest()
	_build_title_report()
	clear_card=Panel.new()
	clear_card.name="ClearSaveConfirmation"
	clear_card.add_theme_stylebox_override("panel",_style(Color("#0b1a25f4"),Color("#a4615c"),16))
	menu.add_child(clear_card)
	_dock(clear_card,Vector2(.5,.5),Vector2(-250,-137),Vector2(500,274))
	_place(_label(clear_card,"Clear your save?",38),Vector2(29,24),Vector2(442,55))
	_place(_label(clear_card,"This permanently deletes your checkpoint,
commander rewards, and waypoint unlocks.
Settings and controls are kept.",17,MUTED),Vector2(30,93),Vector2(440,86))
	_clear_cancel=_menu_button(clear_card,"KEEP SAVE",Vector2(29,197),Vector2(213,46),true)
	_clear_cancel.pressed.connect(_close_clear_save)
	var erase := _menu_button(clear_card,"CLEAR PROGRESS",Vector2(258,197),Vector2(213,46),false)
	erase.name="ConfirmClearProgress"
	erase.add_theme_color_override("font_color",Color("#ffaaa2"))
	erase.pressed.connect(_confirm_clear_save)
	clear_card.hide()
	_update_graphics_layout()
	# All entry-only state and actions are rendered by the separate title.
	menu_card.hide()
	_show_menu_entry("PlayCampaign",play_button)

func _draw_grenade_icon() -> void:
	var center := Vector2(23, 23)
	var ready := grenade_charge >= 0.999
	var tone := Color("#718591").lerp(GOLD, 0.68 * grenade_charge)
	if ready:
		tone = GOLD if not grenade_live_hint else Color("#ffe9b7")
	grenade_icon.draw_circle(center, 22.0, Color("#101c28e8"), true, -1.0, true)
	grenade_icon.draw_arc(center, 21.0, 0.0, TAU, 32, Color("#354958"), 1.0, true)
	if grenade_charge > 0.01:
		grenade_icon.draw_arc(center, 21.0, -PI * 0.5, -PI * 0.5 + TAU * grenade_charge, 32, tone, 1.4, true)
	var capsule := PackedVector2Array([Vector2(19, 14), Vector2(27, 14), Vector2(31, 19), Vector2(31, 28), Vector2(27, 33), Vector2(19, 33), Vector2(15, 28), Vector2(15, 19)])
	grenade_icon.draw_colored_polygon(capsule, tone)
	grenade_icon.draw_rect(Rect2(20, 9, 6, 4), tone)
	grenade_icon.draw_line(Vector2(25, 10), Vector2(32, 12), tone, 1.6, true)
	grenade_icon.draw_line(Vector2(17, 23), Vector2(29, 23), Color("#263647"), 1.4, true)
	grenade_icon.draw_line(Vector2(18, 27), Vector2(28, 27), Color("#263647"), 1.0, true)

func _menu_button(parent: Node, title: String, pos: Vector2, extent: Vector2, primary: bool) -> Button:
	var b := Button.new()
	b.text = title
	b.add_theme_font_size_override("font_size", 18)
	b.add_theme_color_override("font_color", INK if primary else PAPER)
	b.add_theme_color_override("font_focus_color", INK if primary else PAPER)
	b.add_theme_color_override("font_hover_color", INK if primary else PAPER)
	b.add_theme_color_override("font_pressed_color", INK if primary else PAPER)
	b.add_theme_stylebox_override("normal", _style(AQUA if primary else Color("#182d39"), Color("#488391")))
	b.add_theme_stylebox_override("hover", _style(Color("#d1fffa") if primary else Color("#25485c"), AQUA))
	b.add_theme_stylebox_override("pressed", _style(Color("#68d6cf") if primary else Color("#142530"), AQUA))
	parent.add_child(b)
	b.pressed.connect(_play_menu_confirmation)
	_place(b, pos, extent)
	return b

func _play_menu_confirmation() -> void:
	if is_instance_valid(arsenal):
		arsenal.play_menu_tone()

func _draw_crosshair() -> void:
	if wheel_open or gear_wheel.visible or utility_wheel.visible or player.motorcycle_active:
		return
	var center := crosshair.size * 0.5
	if _binoculars_active:
		var local := is_instance_valid(_surface_workshop)
		Binoculars.draw_mask(crosshair,_workshop_optics_step if local else _binoculars_step,touch_mode,local)
		return
	if is_instance_valid(_surface_workshop):
		crosshair.draw_circle(center,1.6,Color("#c3d7dba8"))
		return
	if aimed:
		if arsenal.slot == 3:
			_draw_rifle_scope(center,arsenal.scope_overlay_opacity())
		else:
			for side in [-1.0, 1.0]:
				var middle := center + Vector2(side * 10.0, 4.0)
				crosshair.draw_line(middle, middle + Vector2(0.0, -7.0), AQUA, 1.5, true)
	if arsenal.slot == 2:
		for world_point: Vector3 in arsenal.get_lock_points():
			_draw_lock_brackets(player.camera.unproject_position(world_point))
	var state: Dictionary = arsenal.get_status()
	var takes_hit := float(state.get("hit_flash", 0.0)) > 0.0
	var normal := Color(0.8, 0.98, 1.0, 0.91)
	var color := GOLD if float(state.get("super_remaining", 0.0)) > 0.0 else normal
	if player.is_sprinting and arsenal.slot != 2:
		color = Color(MUTED, 0.35)
	if takes_hit:
		for v in [Vector2(-1,-1), Vector2(1,-1), Vector2(-1,1), Vector2(1,1)]:
			crosshair.draw_line(center + v * 5.0, center + v * 10.0, GOLD, 2.0, true)
	if aimed and arsenal.slot == 3:
		return
	var inner: float = 5.0
	if bool(state.get("sprint_pistol_spread", false)):
		# Show the actual sprint spread in screen space instead of suggesting
		# the same precision as a settled pistol. The Camera3D keeps height.
		var focal_pixels: float = center.y / maxf(tan(deg_to_rad(player.camera.fov * 0.5)), 0.01)
		inner = maxf(12.0, focal_pixels * ARSENAL.SPRINT_PISTOL_SPREAD)
	for v in [Vector2.LEFT, Vector2.RIGHT, Vector2.UP, Vector2.DOWN]:
		crosshair.draw_line(center + v * inner, center + v * (inner + 5.0), color, 1.5, true)
	crosshair.draw_circle(center, 1.45, color)

func _draw_rifle_scope(center: Vector2,opacity: float) -> void:
	if opacity<=0.0:
		return
	var radius := minf(center.x, center.y) * 0.81
	var display := "%d×   Z / WHEEL"%RIFLE_ZOOM[rifle_zoom_index]
	crosshair.draw_string(ThemeDB.fallback_font,center+Vector2(radius*0.38,radius*0.70),display,HORIZONTAL_ALIGNMENT_LEFT,-1,16,Color(AQUA,AQUA.a*opacity))
	for segment in 80:
		var a := TAU * float(segment) / 80.0
		var b := TAU * float(segment + 1) / 80.0
		var a_dir := Vector2.from_angle(a)
		var b_dir := Vector2.from_angle(b)
		var extent := center.length() + 4.0
		crosshair.draw_colored_polygon(PackedVector2Array([center + a_dir * radius, center + a_dir * extent, center + b_dir * extent, center + b_dir * radius]), Color(Color("#050c17f2"),Color("#050c17f2").a*opacity))
	crosshair.draw_arc(center, radius, 0.0, TAU, 80, Color(Color("#97b9d2"),Color("#97b9d2").a*opacity), 2.0, true)
	crosshair.draw_arc(center, radius - 7.0, 0.0, TAU, 80, Color(Color("#2c435e"),Color("#2c435e").a*opacity), 1.0, true)
	for direction in [Vector2.LEFT, Vector2.RIGHT, Vector2.UP, Vector2.DOWN]:
		crosshair.draw_line(center + direction * 9.0, center + direction * radius * 0.88, Color(Color("#aacde6b8"),Color("#aacde6b8").a*opacity), 1.0, true)
	crosshair.draw_circle(center, 2.0, Color(GOLD,GOLD.a*opacity), true, -1.0, true)
	for tick in [20.0, 39.0, 58.0, 77.0]:
		crosshair.draw_line(center + Vector2(-4.0, tick), center + Vector2(4.0, tick), Color(AQUA,AQUA.a*opacity), 1.0, true)

func _draw_lock_brackets(at: Vector2) -> void:
	for x in [-1.0, 1.0]:
		for y in [-1.0, 1.0]:
			var corner := at + Vector2(x, y) * 16.0
			crosshair.draw_line(corner, corner - Vector2(x * 7, 0), GOLD, 2, true)
			crosshair.draw_line(corner, corner - Vector2(0, y * 7), GOLD, 2, true)
	crosshair.draw_circle(at, 2.5, GOLD, true, -1.0, true)

func _wheel_glyph(slot_idx: int,origin: Vector2,ink: Color,scale_factor: float) -> void:
	# Four original schematic silhouettes; a shape cue still works without color.
	var profile := PackedVector2Array()
	match slot_idx:
		0:
			profile = PackedVector2Array([Vector2(-26,-3),Vector2(-12,-3),Vector2(-7,-8),Vector2(23,-8),Vector2(23,-1),Vector2(7,-1),Vector2(7,4),Vector2(-5,4),Vector2(-9,10),Vector2(-16,10),Vector2(-16,3),Vector2(-26,4)])
		1:
			profile = PackedVector2Array([Vector2(-28,-6),Vector2(-17,-6),Vector2(-12,-11),Vector2(10,-11),Vector2(10,-7),Vector2(26,-7),Vector2(26,-3),Vector2(13,-3),Vector2(10,1),Vector2(7,1),Vector2(5,11),Vector2(-1,10),Vector2(0,1),Vector2(-6,1),Vector2(-9,10),Vector2(-14,10),Vector2(-12,0),Vector2(-28,5)])
		2:
			profile = PackedVector2Array([Vector2(-15,-9),Vector2(4,-9),Vector2(4,-7),Vector2(24,-7),Vector2(24,-1),Vector2(3,-1),Vector2(0,2),Vector2(-4,2),Vector2(-7,11),Vector2(-15,11),Vector2(-13,0),Vector2(-17,0)])
		_:
			profile = PackedVector2Array([Vector2(-33,-4),Vector2(-19,-4),Vector2(-13,-8),Vector2(6,-8),Vector2(10,-5),Vector2(32,-5),Vector2(32,-2),Vector2(8,-2),Vector2(1,2),Vector2(-7,2),Vector2(-10,9),Vector2(-15,9),Vector2(-13,0),Vector2(-33,5)])
	for i in profile.size():
		profile[i] = origin+profile[i]*scale_factor
	wheel_overlay.draw_colored_polygon(profile,ink)
	if slot_idx==3:
		wheel_overlay.draw_line(origin+Vector2(-13,-13)*scale_factor,origin+Vector2(9,-13)*scale_factor,ink,3.0*scale_factor,true)

func _draw_weapon_wheel() -> void:
	var center := wheel_overlay.size*0.5
	var reveal := smoothstep(0.0,1.0,_wheel_reveal)
	var ui_scale := minf(1.0,wheel_overlay.size.y/480.0)
	var radius := lerpf(158.0,173.0,reveal)*ui_scale
	wheel_overlay.draw_rect(Rect2(Vector2.ZERO,wheel_overlay.size),Color(0.018,0.032,0.045,reveal*0.53))
	wheel_overlay.draw_circle(center,radius,Color("#081521f6"),true,-1.0,true)
	wheel_overlay.draw_arc(center,radius+5.0,0.0,TAU,96,Color("#588195a6"),1.2,true)
	for tick in 48:
		var way := Vector2.from_angle(float(tick)*TAU/48.0)
		var length := 8.0 if tick%6==0 else 3.0
		wheel_overlay.draw_line(center+way*(radius+8.0),center+way*(radius+8.0+length),Color("#75a3b17b"),1.0,true)
	var font := ThemeDB.fallback_font
	for slot_idx in SLOT_LABELS.size():
		var angle := -PI*0.5+slot_idx*PI*0.5
		var selected := slot_idx==wheel_slot
		var accent: Color = WHEEL_ACCENT[slot_idx]
		var inner := radius*0.37
		var outer := radius-3.0
		var poly := PackedVector2Array()
		for step in range(17):
			poly.append(center+Vector2.from_angle(angle+lerpf(-0.73,0.73,float(step)/16.0))*outer)
		for step in range(16,-1,-1):
			poly.append(center+Vector2.from_angle(angle+lerpf(-0.73,0.73,float(step)/16.0))*inner)
		wheel_overlay.draw_colored_polygon(poly,Color("#142634").lerp(accent,0.23 if selected else 0.035))
		wheel_overlay.draw_arc(center,outer-2.0,angle-0.70,angle+0.70,28,accent if selected else Color("#375563"),3.3 if selected else 1.3,true)
		wheel_overlay.draw_arc(center,inner+2.0,angle-0.65,angle+0.65,24,Color(accent,0.72 if selected else 0.19),1.2,true)
		var label_at := center+Vector2.from_angle(angle)*radius*0.67
		_wheel_glyph(slot_idx,label_at+Vector2(0,-13),accent if selected else Color("#87a1ad"),ui_scale*0.92)
		wheel_overlay.draw_string(font,label_at+Vector2(-54,13),SLOT_LABELS[slot_idx],HORIZONTAL_ALIGNMENT_CENTER,108,12,PAPER if selected else MUTED)
		if slot_idx==arsenal.slot:
			wheel_overlay.draw_circle(label_at+Vector2(0,24),2.4,AQUA,true,-1.0,true)
	var accent: Color = WHEEL_ACCENT[wheel_slot]
	wheel_overlay.draw_circle(center,radius*0.34,Color("#102332"),true,-1.0,true)
	wheel_overlay.draw_arc(center,radius*0.30,-2.4,-0.73,18,Color(accent,0.64),1.4,true)
	wheel_overlay.draw_arc(center,radius*0.30,0.73,2.4,18,Color(accent,0.64),1.4,true)
	wheel_overlay.draw_string(font,center+Vector2(-50,-4),"SLOW TIME",HORIZONTAL_ALIGNMENT_CENTER,100,11,accent)
	wheel_overlay.draw_string(font,center+Vector2(-45,13),"%02d / 04"%(wheel_slot+1),HORIZONTAL_ALIGNMENT_CENTER,90,14,PAPER)
	wheel_overlay.draw_string(font,center+Vector2(-162,radius+35.0),"RELEASE TO EQUIP    /    QUICK TAP: LAST WEAPON",HORIZONTAL_ALIGNMENT_CENTER,324,12,PAPER)

func _draw_gear_wheel() -> void:
	if _gear_choices.is_empty():
		return
	var size := gear_wheel.size
	var center := size*.5
	var radius := clampf(minf(size.x,size.y)*.34,50.0,204.0)
	var ink := Color("#f0d0a7")
	var font := ThemeDB.fallback_font
	gear_wheel.draw_rect(Rect2(Vector2.ZERO,size),Color("#101521ac"))
	gear_wheel.draw_circle(center,radius,Color("#131922f5"),true,-1,true)
	gear_wheel.draw_arc(center,radius+5.0,0.0,TAU,96,Color("#cea96b99"),1.5,true)
	var sector := TAU/float(_gear_choices.size())
	for i in _gear_choices.size():
		var angle := i*sector-PI*.5
		var selected := i==_gear_index
		var outer := radius-3.0
		var inner := radius*.40
		var arc := sector*.44
		var points := PackedVector2Array()
		for j in 25:
			points.append(center+Vector2.from_angle(angle+lerpf(-arc,arc,float(j)/24.0))*outer)
		for j in range(24,-1,-1):
			points.append(center+Vector2.from_angle(angle+lerpf(-arc,arc,float(j)/24.0))*inner)
		gear_wheel.draw_colored_polygon(points,Color("#7a4e35") if selected else Color("#26303d"))
		gear_wheel.draw_arc(center,outer-2.0,angle-arc,angle+arc,32,ink if selected else Color("#677685"),2.5 if selected else 1.1,true)
		var at := center+Vector2.from_angle(angle)*radius*.70
		var label := _gear_name(_gear_choices[i])
		var parts := label.split(" ")
		var px := 13 if radius>153 else 10
		for line in parts.size():
			gear_wheel.draw_string(font,at+Vector2(-54,px*(line-(parts.size()-1)*.5)+4),parts[line].to_upper(),HORIZONTAL_ALIGNMENT_CENTER,108,px,PAPER if selected else MUTED)
		if _gear_choices[i]==reward_mode:
			gear_wheel.draw_circle(at+Vector2(0,px*parts.size()+5),2.2,AQUA,true,-1,true)
	gear_wheel.draw_string(font,center+Vector2(-80,1),"GEAR",HORIZONTAL_ALIGNMENT_CENTER,160,18,ink)
	gear_wheel.draw_string(font,center+Vector2(-80,20),"COMMANDER KIT",HORIZONTAL_ALIGNMENT_CENTER,160,9,MUTED)
	var hint := "DRAG  /  RELEASE KIT TO EQUIP" if touch_mode else "MOVE MOUSE OR USE ARROWS  /  RELEASE B TO EQUIP"
	gear_wheel.draw_string(font,center+Vector2(-255,radius+28),hint,HORIZONTAL_ALIGNMENT_CENTER,510,11,PAPER)
