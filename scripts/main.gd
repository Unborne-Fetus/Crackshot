extends Node3D

const PLAYER = preload("res://scripts/player.gd")
const ARSENAL = preload("res://scripts/arsenal.gd")
const ARENA = preload("res://scripts/arena.gd")

const AQUA := Color("#90f5ef")
const GOLD := Color("#ffcc73")
const INK := Color("#0a1620")
const PAPER := Color("#ecf5f7")
const MUTED := Color("#a2bbc4")
const CAPTURE_GRACE: float = 0.85
const ARM_DELAY: float = 0.12
const SLOT_LABELS := ["SHOTGUN", "AUTOMATIC", "PISTOL", "RIFLE"]
const AIM_FOV := [61.0, 53.0, 57.0, 36.0]
const WHEEL_ACCENT := [Color("#ffad66"), Color("#7de6df"), Color("#d2aaff"), Color("#92baff")]

var player
var arsenal
var arena
var current_range: int = ARENA.RangeId.PLATES
var _range_nodes: Dictionary = {}
var _started_ranges: Dictionary = {}
var playing: bool = false
var started: bool = false
var dead: bool = false
var arming_delay: float = 0.0
var capture_wait: float = 0.0
var capture_confirmed: bool = false
var fire_release_needed: bool = false
var wheel_open := false
var wheel_slot := 0
var wheel_motion := Vector2.ZERO
var aimed := false
var wheel_overlay: Control

var hud: Control
var menu: Control
var crosshair: Control
var hp: Label
var movement: Label
var score_label: Label
var target_hits: int = 0
var robot_down: bool = false
var robot_hits: int = 0
var breached: bool = false
var weapon: Label
var magazine: Label
var special: Label
var grenade: Label
var timer_bar: ProgressBar
var title_label: Label
var subhead: Label
var play_button: Button
var plate_range_button: Button
var robot_range_button: Button
var respawn_range_button: Button
var version: String = str(ProjectSettings.get_setting("application/config/version", "dev"))

func _ready() -> void:
	if OS.has_feature("web"):
		# Keep pointer motion packets discrete instead of bundling them by render frame.
		Input.use_accumulated_input = false
	_install_controls()
	_attach_range(current_range)
	player = PLAYER.new()
	player.position = arena.spawn_point
	add_child(player)
	player.health_changed.connect(_health_changed)
	player.died.connect(_player_died)
	arsenal = ARSENAL.new()
	add_child(arsenal)
	arsenal.setup(player, player.camera)
	_build_ui()
	_health_changed(player.health)
	_update_score()
	_pause(false)

func _attach_range(mode: int) -> void:
	var created := not _range_nodes.has(mode)
	if created:
		var stage = ARENA.new()
		stage.name = "PressureHall" if mode == ARENA.RangeId.PLATES else "SentryFoundry"
		_range_nodes[mode] = stage
	arena = _range_nodes[mode]
	add_child(arena)
	if created:
		arena.build(mode)
		arena.target_down.connect(_target_down)
		arena.enemy_down.connect(_robot_down)
		arena.wall_opened.connect(_wall_opened)
	arena.set_ai_active(false)

func select_range(mode: int) -> bool:
	if mode != ARENA.RangeId.PLATES and mode != ARENA.RangeId.ROBOTS:
		return false
	if mode == current_range:
		return false
	if playing:
		_pause(false)
	# Detaching the inactive range removes its world, bodies, and target groups
	# from the active physics space without throwing away practice progress.
	arena.set_ai_active(false)
	remove_child(arena)
	current_range = mode
	_attach_range(mode)
	var previous_slot: int = arsenal.slot
	player.reset_player(arena.spawn_point)
	arsenal.reset_arsenal()
	arsenal.select_weapon(previous_slot)
	started = bool(_started_ranges.get(current_range, false))
	dead = false
	_health_changed(player.health)
	_update_score()
	_pause(false)
	return true

func _exit_tree() -> void:
	# A detached arena is no longer a child, so release it explicitly at teardown.
	for stage in _range_nodes.values():
		if is_instance_valid(stage) and stage.get_parent() == null:
			stage.free()
	_range_nodes.clear()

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
	_physical(&"special", KEY_TAB)
	_physical(&"grenade", KEY_G)
	_physical(&"melee", KEY_F)
	_physical(&"lean_left", KEY_Q)
	_physical(&"lean_right", KEY_E)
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

func _input(event: InputEvent) -> void:
	if not playing or not capture_confirmed:
		return
	if event.is_action(&"special"):
		get_viewport().set_input_as_handled()
		return
	if event is InputEventMouseButton:
		match event.button_index:
			MOUSE_BUTTON_MIDDLE:
				if event.pressed and not wheel_open and arsenal.active:
					_open_weapon_wheel()
				elif not event.pressed and wheel_open:
					_close_weapon_wheel(true)
				get_viewport().set_input_as_handled()
			MOUSE_BUTTON_WHEEL_UP, MOUSE_BUTTON_WHEEL_DOWN:
				if event.pressed and arsenal.active:
					var step := 1 if event.button_index == MOUSE_BUTTON_WHEEL_DOWN else -1
					if wheel_open:
						wheel_slot = posmod(wheel_slot + step, SLOT_LABELS.size())
						wheel_motion = Vector2.ZERO
					else:
						arsenal.cycle_weapon(step)
				get_viewport().set_input_as_handled()
	elif event is InputEventMouseMotion and wheel_open:
		_move_weapon_wheel(event.relative)
		get_viewport().set_input_as_handled()

func _open_weapon_wheel() -> void:
	wheel_open = true
	player.clear_pending_mouse_look()
	wheel_slot = arsenal.slot
	wheel_motion = Vector2.ZERO
	arsenal.input_suspended = true
	_set_aim(false)
	wheel_overlay.show()
	wheel_overlay.queue_redraw()

func _move_weapon_wheel(relative: Vector2) -> void:
	wheel_motion = (wheel_motion + relative).limit_length(142.0)
	if wheel_motion.length_squared() >= 18.0 * 18.0:
		wheel_slot = posmod(roundi((wheel_motion.angle() + PI * 0.5) / (PI * 0.5)), SLOT_LABELS.size())
	wheel_overlay.queue_redraw()

func _close_weapon_wheel(equip: bool) -> void:
	if not wheel_open:
		return
	if equip:
		arsenal.select_weapon(wheel_slot)
		fire_release_needed = Input.is_action_pressed(&"fire")
		if fire_release_needed:
			arsenal.active = false
	wheel_open = false
	wheel_motion = Vector2.ZERO
	wheel_overlay.hide()
	arsenal.input_suspended = false

func _set_aim(value: bool) -> void:
	aimed = value
	arsenal.aiming = value
	player.aim_fov = AIM_FOV[arsenal.slot] if value else 0.0

func _unhandled_input(event: InputEvent) -> void:
	if event is InputEventKey and event.pressed and not event.echo and event.physical_keycode == KEY_ESCAPE:
		if playing:
			_pause(false)
			get_viewport().set_input_as_handled()

func _process(delta: float) -> void:
	if not is_instance_valid(arsenal):
		return
	if playing:
		_update_capture(delta)
	if wheel_open:
		wheel_overlay.queue_redraw()
	_set_aim(playing and capture_confirmed and arsenal.active and not wheel_open and not player.is_sprinting and not arsenal.is_melee_active() and not arsenal.is_super_handling() and Input.is_action_pressed(&"aim"))
	var state: Dictionary = arsenal.get_status()
	var remaining := float(state.get("super_remaining", 0.0))
	var duration := maxf(0.01, float(state.get("super_duration", 6.0)))
	var transformed := remaining > 0.0
	var display_name: String = str(state.get("weapon", "—"))
	weapon.text = display_name.to_upper()
	weapon.modulate = GOLD if transformed else PAPER
	var capacity := int(state.get("capacity", 0))
	if bool(state.get("melee_active", false)):
		magazine.text = "FINISHER  /  INVULNERABLE"
		magazine.modulate = GOLD
	elif player.is_sprinting and arsenal.slot != 2:
		magazine.text = "SPRINTING  /  PISTOL ONLY"
		magazine.modulate = MUTED
	elif bool(state.get("reloading", false)):
		var reload_pct := roundi(clampf(float(state.get("reload_progress", 0.0)), 0.0, 1.0) * 100.0)
		magazine.text = "RELOADING  %02d%%" % reload_pct if state.has("reload_progress") else "RELOADING"
		magazine.modulate = GOLD
	elif transformed:
		magazine.text = "SUPER ACTIVE"
		magazine.modulate = GOLD
	elif capacity > 0:
		var rounds := int(state.get("magazine", 0))
		magazine.text = "%02d / %02d   ∞ RESERVE" % [rounds, capacity]
		magazine.modulate = GOLD if rounds == 0 else PAPER
	else:
		magazine.text = "NO MAGAZINE"
		magazine.modulate = MUTED
	special.text = ("%s   %.1fs" % [str(state.get("super_name", "SUPER")).to_upper(), remaining]) if transformed else "TAB   SUPER READY"
	var grenade_wait := float(state.get("grenade_remaining", 0.0))
	if bool(state.get("grenade_aiming", false)):
		grenade.text = "RELEASE G  /  THROW"
	else:
		grenade.text = "HOLD G  /  GRENADE" if grenade_wait <= 0.0 else "G  /  GRENADE %.1fs" % grenade_wait
	timer_bar.value = remaining / duration if transformed else 1.0
	timer_bar.modulate = GOLD if transformed else AQUA
	movement.text = "%s   /   %04.1f m/s" % [str(player.get("movement_state")).to_upper(), Vector2(player.velocity.x, player.velocity.z).length()]
	crosshair.queue_redraw()

func _target_down() -> void:
	_update_score()

func _robot_down() -> void:
	_update_score()

func _wall_opened() -> void:
	_update_score()

func _update_score() -> void:
	target_hits = 0
	robot_hits = 0
	breached = false
	for plate in arena.targets:
		if plate.gone:
			target_hits += 1
	for bot in arena.enemies:
		if not bot.enabled:
			robot_hits += 1
	var missing_cells := 0
	var total_cells := 0
	for wall in arena.barriers:
		missing_cells += wall.broken_cell_count
		total_cells += wall.cells.size()
	breached = missing_cells > 0
	robot_down = arena.enemy_count > 0 and robot_hits == arena.enemy_count
	if not is_instance_valid(score_label):
		return
	var breach_status := "BREACH   •   %d/%d CELLS OUT" % [missing_cells, total_cells] if breached else "BREACH SEALED   •   ORANGE PANELS"
	if current_range == ARENA.RangeId.PLATES:
		score_label.text = "PRESSURE HALL   •   PLATES %d/%d\n%s" % [target_hits, int(arena.target_count), breach_status]
	else:
		score_label.text = "SENTRY FOUNDRY   •   ROBOTS %d/%d\n%s" % [robot_hits, int(arena.enemy_count), breach_status]

func _health_changed(value: float) -> void:
	if is_instance_valid(hp):
		hp.text = "HP  %03d" % ceili(maxf(0.0, value))
		hp.modulate = GOLD if value < 35.0 else PAPER

func _player_died() -> void:
	dead = true
	_pause(true)

func _start() -> void:
	if dead:
		_reset()
	started = true
	_started_ranges[current_range] = true
	dead = false
	playing = true
	arming_delay = ARM_DELAY
	capture_wait = CAPTURE_GRACE
	capture_confirmed = false
	fire_release_needed = Input.is_action_pressed(&"fire")
	menu.hide()
	hud.show()
	player.active = false
	arena.set_ai_active(false)
	arsenal.active = false
	play_button.release_focus()
	Input.mouse_mode = Input.MOUSE_MODE_CAPTURED

func _update_capture(delta: float) -> void:
	var captured: bool = Input.mouse_mode == Input.MOUSE_MODE_CAPTURED or DisplayServer.get_name() == "headless"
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
		arena.set_ai_active(true)
	arming_delay = maxf(0.0, arming_delay - delta)
	if fire_release_needed and not Input.is_action_pressed(&"fire"):
		fire_release_needed = false
	arsenal.active = arming_delay <= 0.0 and not fire_release_needed

func _notification(what: int) -> void:
	if what == NOTIFICATION_APPLICATION_FOCUS_OUT and playing:
		_pause(false)

func _reset() -> void:
	arena.reset_arena()
	player.reset_player(arena.spawn_point)
	arsenal.reset_arsenal()
	_update_score()
	dead = false
	_health_changed(player.health)

func _restart_pressed() -> void:
	_reset()
	_start()

func _respawn_targets() -> void:
	arsenal.cancel_finisher()
	arena.respawn_targets_and_enemies()
	_update_score()

func _update_range_buttons() -> void:
	if not is_instance_valid(plate_range_button):
		return
	var bots := current_range == ARENA.RangeId.ROBOTS
	plate_range_button.set_pressed_no_signal(not bots)
	robot_range_button.set_pressed_no_signal(bots)
	respawn_range_button.text = "RESPAWN ROBOTS" if bots else "RESET TARGET PLATES"

func _range_respawn_pressed() -> void:
	_respawn_targets()
	subhead.text = ("Sentries are back." if current_range == ARENA.RangeId.ROBOTS else "Target plates are back.") + " Your loadout is unchanged."

func _pause(on_death: bool) -> void:
	_close_weapon_wheel(false)
	_set_aim(false)
	playing = false
	capture_confirmed = false
	fire_release_needed = false
	player.active = false
	arsenal.active = false
	arena.set_ai_active(false)
	Input.mouse_mode = Input.MOUSE_MODE_VISIBLE
	hud.hide()
	menu.show()
	title_label.text = "SIGNAL LOST" if on_death else ("PAUSED" if started else "CRACKSHOT")
	var bots := current_range == ARENA.RangeId.ROBOTS
	var range_hint := "SENTRY FOUNDRY  /  10 LIVE ROBOTS" if bots else "PRESSURE HALL  /  PLATES ONLY"
	subhead.text = ("REDEPLOY TO " + str(arena.range_name).to_upper() + " OR SWITCH RANGES.") if on_death else range_hint
	play_button.text = "RESET + REDEPLOY" if on_death else ("RESUME RANGE" if started else ("ENTER ROBOT RANGE" if bots else "ENTER PLATE RANGE"))
	_update_range_buttons()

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

func _build_ui() -> void:
	var layer := CanvasLayer.new()
	add_child(layer)
	hud = Control.new()
	hud.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	hud.mouse_filter = Control.MOUSE_FILTER_IGNORE
	layer.add_child(hud)
	var panel := Panel.new()
	panel.mouse_filter = Control.MOUSE_FILTER_IGNORE
	panel.add_theme_stylebox_override("panel", _style(Color("#12222bed"), Color("#294856")))
	hud.add_child(panel)
	panel.name = "StatusPanel"
	_dock(panel, Vector2.ZERO, Vector2(24, 24), Vector2(250, 80))
	_place(_label(panel, "CRACKSHOT   /   v%s" % version, 15, AQUA), Vector2(15, 9), Vector2(225, 24))
	hp = _label(panel, "HP   100", 24)
	_place(hp, Vector2(14, 36), Vector2(104, 34))
	movement = _label(panel, "IDLE", 12, MUTED)
	_place(movement, Vector2(118, 41), Vector2(125, 24))

	var score := Panel.new()
	score.mouse_filter = Control.MOUSE_FILTER_IGNORE
	score.add_theme_stylebox_override("panel", _style(Color("#12222bed"), Color("#294856")))
	hud.add_child(score)
	score.name = "ScorePanel"
	_dock(score, Vector2(1, 0), Vector2(-284, 24), Vector2(260, 62))
	score_label = _label(score, "", 13, AQUA)
	_place(score_label, Vector2(13, 9), Vector2(228, 43))

	var bottom := Panel.new()
	bottom.mouse_filter = Control.MOUSE_FILTER_IGNORE
	bottom.add_theme_stylebox_override("panel", _style(Color("#12222bed"), Color("#294856")))
	hud.add_child(bottom)
	bottom.name = "WeaponPanel"
	_dock(bottom, Vector2(0, 1), Vector2(24, -145), Vector2(388, 121))
	weapon = _label(bottom, "SHOTGUN", 25)
	_place(weapon, Vector2(15, 4), Vector2(355, 37))
	magazine = _label(bottom, "", 13, MUTED)
	_place(magazine, Vector2(16, 40), Vector2(355, 22))
	special = _label(bottom, "TAB   SUPER READY", 14, AQUA)
	_place(special, Vector2(16, 66), Vector2(355, 22))
	timer_bar = ProgressBar.new()
	timer_bar.mouse_filter = Control.MOUSE_FILTER_IGNORE
	timer_bar.max_value = 1.0
	timer_bar.show_percentage = false
	timer_bar.add_theme_stylebox_override("background", _style(Color("#213742"), Color.TRANSPARENT, 2))
	timer_bar.add_theme_stylebox_override("fill", _style(Color.WHITE, Color.TRANSPARENT, 2))
	bottom.add_child(timer_bar)
	_place(timer_bar, Vector2(16, 99), Vector2(356, 6))

	var controls := Panel.new()
	controls.mouse_filter = Control.MOUSE_FILTER_IGNORE
	controls.add_theme_stylebox_override("panel", _style(Color("#12222bed"), Color("#294856")))
	hud.add_child(controls)
	controls.name = "ControlsPanel"
	_dock(controls, Vector2.ONE, Vector2(-357, -123), Vector2(333, 99))
	grenade = _label(controls, "HOLD G  /  GRENADE", 15, GOLD)
	_place(grenade, Vector2(12, 7), Vector2(306, 25))
	_place(_label(controls, "SCROLL SWAP  /  HOLD WHEEL SELECT", 12), Vector2(12, 31), Vector2(280, 20))
	_place(_label(controls, "RMB AIM  /  F MELEE  /  R RELOAD", 12, MUTED), Vector2(12, 50), Vector2(281, 17))

	_place(_label(controls, "Q / E  /  TOGGLE LEAN", 12, MUTED), Vector2(12, 71), Vector2(282, 17))

	crosshair = Control.new()
	crosshair.mouse_filter = Control.MOUSE_FILTER_IGNORE
	crosshair.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	hud.add_child(crosshair)
	crosshair.draw.connect(_draw_crosshair)
	wheel_overlay = Control.new()
	wheel_overlay.mouse_filter = Control.MOUSE_FILTER_IGNORE
	wheel_overlay.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	hud.add_child(wheel_overlay)
	wheel_overlay.draw.connect(_draw_weapon_wheel)
	wheel_overlay.hide()

	menu = Control.new()
	menu.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	layer.add_child(menu)
	var shade := ColorRect.new()
	shade.color = Color(0.02, 0.04, 0.055, 0.47)
	shade.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	menu.add_child(shade)
	var card := Panel.new()
	card.add_theme_stylebox_override("panel", _style(Color("#0b1a25f4"), Color("#33586a"), 16))
	menu.add_child(card)
	card.name = "MenuCard"
	_dock(card, Vector2(0.5, 0.5), Vector2(-354, -274), Vector2(708, 548))
	_place(_label(card, "FIELD TEST 07     •     v%s     •     DESKTOP BUILD" % version, 15, AQUA), Vector2(35, 26), Vector2(611, 27))
	title_label = _label(card, "CRACKSHOT", 70)
	_place(title_label, Vector2(29, 52), Vector2(625, 96))
	subhead = _label(card, "", 17, GOLD)
	_place(subhead, Vector2(35, 160), Vector2(608, 26))
	var explanation := _label(card, "Press Tab to transform your weapon. Switch guns to carry the\nsame super window across all four guns.", 18, PAPER)
	_place(explanation, Vector2(35, 204), Vector2(605, 61))
	var keyboard := _label(card, "WASD MOVE   /   SHIFT SPRINT   /   C SLIDE   /   SPACE DOUBLE JUMP\nLMB FIRE   /   RMB AIM   /   F MELEE   /   R RELOAD   /   HOLD G GRENADE\nQ / E TOGGLE LEAN   /   SCROLL SWAP   /   HOLD WHEEL TO SELECT\nSHIFT SPRINT  •  ONLY THE PISTOL CAN FIRE WHILE SPRINTING", 13, MUTED)
	_place(keyboard, Vector2(35, 263), Vector2(632, 66))
	_place(_label(card, "SELECT RANGE", 11, AQUA), Vector2(35, 336), Vector2(250, 17))
	var selector := ButtonGroup.new()
	plate_range_button = _menu_button(card, "PLATE RANGE   /   NO ENEMIES", Vector2(35, 356), Vector2(311, 41), false)
	plate_range_button.name = "PlateRangeButton"
	plate_range_button.toggle_mode = true
	plate_range_button.button_group = selector
	plate_range_button.pressed.connect(func() -> void: select_range(ARENA.RangeId.PLATES))
	robot_range_button = _menu_button(card, "ROBOT RANGE   /   LIVE TARGETS", Vector2(361, 356), Vector2(311, 41), false)
	robot_range_button.name = "RobotRangeButton"
	robot_range_button.toggle_mode = true
	robot_range_button.button_group = selector
	robot_range_button.pressed.connect(func() -> void: select_range(ARENA.RangeId.ROBOTS))
	for button: Button in [plate_range_button, robot_range_button]:
		button.add_theme_stylebox_override("pressed", _style(Color("#235553"), AQUA))
	play_button = _menu_button(card, "ENTER PLATE RANGE", Vector2(35, 413), Vector2(402, 52), true)
	play_button.name = "PlayRangeButton"
	play_button.pressed.connect(_start)
	var restart := _menu_button(card, "RESTART RANGE", Vector2(452, 413), Vector2(220, 52), false)
	restart.pressed.connect(_restart_pressed)
	respawn_range_button = _menu_button(card, "RESET TARGET PLATES", Vector2(35, 482), Vector2(637, 41), false)
	respawn_range_button.name = "RespawnRangeButton"
	respawn_range_button.pressed.connect(_range_respawn_pressed)
	_update_range_buttons()

func _menu_button(parent: Node, title: String, pos: Vector2, extent: Vector2, primary: bool) -> Button:
	var b := Button.new()
	b.text = title
	b.add_theme_font_size_override("font_size", 18)
	b.add_theme_color_override("font_color", INK if primary else PAPER)
	b.add_theme_color_override("font_hover_color", INK if primary else PAPER)
	b.add_theme_color_override("font_pressed_color", INK if primary else PAPER)
	b.add_theme_stylebox_override("normal", _style(AQUA if primary else Color("#182d39"), Color("#488391")))
	b.add_theme_stylebox_override("hover", _style(Color("#d1fffa") if primary else Color("#25485c"), AQUA))
	b.add_theme_stylebox_override("pressed", _style(Color("#68d6cf") if primary else Color("#142530"), AQUA))
	parent.add_child(b)
	_place(b, pos, extent)
	return b

func _draw_crosshair() -> void:
	if wheel_open:
		return
	var center := crosshair.size * 0.5
	if aimed:
		if arsenal.slot == 3:
			_draw_rifle_scope(center)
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
	for v in [Vector2.LEFT, Vector2.RIGHT, Vector2.UP, Vector2.DOWN]:
		crosshair.draw_line(center + v * 5.0, center + v * 10.0, color, 1.5, true)
	crosshair.draw_circle(center, 1.45, color)

func _draw_rifle_scope(center: Vector2) -> void:
	var radius := minf(center.x, center.y) * 0.81
	for segment in 80:
		var a := TAU * float(segment) / 80.0
		var b := TAU * float(segment + 1) / 80.0
		var a_dir := Vector2.from_angle(a)
		var b_dir := Vector2.from_angle(b)
		var extent := center.length() + 4.0
		crosshair.draw_colored_polygon(PackedVector2Array([center + a_dir * radius, center + a_dir * extent, center + b_dir * extent, center + b_dir * radius]), Color("#050c17f2"))
	crosshair.draw_arc(center, radius, 0.0, TAU, 80, Color("#97b9d2"), 2.0, true)
	crosshair.draw_arc(center, radius - 7.0, 0.0, TAU, 80, Color("#2c435e"), 1.0, true)
	for direction in [Vector2.LEFT, Vector2.RIGHT, Vector2.UP, Vector2.DOWN]:
		crosshair.draw_line(center + direction * 9.0, center + direction * radius * 0.88, Color("#aacde6b8"), 1.0, true)
	crosshair.draw_circle(center, 2.0, GOLD, true, -1.0, true)
	for tick in [20.0, 39.0, 58.0, 77.0]:
		crosshair.draw_line(center + Vector2(-4.0, tick), center + Vector2(4.0, tick), AQUA, 1.0, true)

func _draw_lock_brackets(at: Vector2) -> void:
	for x in [-1.0, 1.0]:
		for y in [-1.0, 1.0]:
			var corner := at + Vector2(x, y) * 16.0
			crosshair.draw_line(corner, corner - Vector2(x * 7, 0), GOLD, 2, true)
			crosshair.draw_line(corner, corner - Vector2(0, y * 7), GOLD, 2, true)
	crosshair.draw_circle(at, 2.5, GOLD, true, -1.0, true)

func _draw_weapon_wheel() -> void:
	var center := wheel_overlay.size * 0.5
	wheel_overlay.draw_rect(Rect2(Vector2.ZERO, wheel_overlay.size), Color("#050d18bd"))
	wheel_overlay.draw_circle(center, 151.0, Color("#0b1728ec"), true, -1.0, true)
	wheel_overlay.draw_arc(center, 154.0, 0.0, TAU, 64, Color("#526b8f"), 1.5, true)
	var font := ThemeDB.fallback_font
	for slot_idx in SLOT_LABELS.size():
		var direction := -PI * 0.5 + slot_idx * PI * 0.5
		var poly := PackedVector2Array()
		for step in range(13):
			var angle := direction + lerpf(-0.73, 0.73, float(step) / 12.0)
			poly.append(center + Vector2.from_angle(angle) * 148.0)
		for step in range(12, -1, -1):
			var angle := direction + lerpf(-0.73, 0.73, float(step) / 12.0)
			poly.append(center + Vector2.from_angle(angle) * 49.0)
		var accent: Color = WHEEL_ACCENT[slot_idx]
		var selected := slot_idx == wheel_slot
		wheel_overlay.draw_colored_polygon(poly, accent.darkened(0.64) if selected else Color("#162638"))
		wheel_overlay.draw_arc(center, 147.0, direction - 0.73, direction + 0.73, 16, accent if selected else Color("#2c4056"), 3.0 if selected else 1.0, true)
		var label_pos := center + Vector2.from_angle(direction) * 100.0
		var signum := "0%d" % (slot_idx + 1)
		var name: String = SLOT_LABELS[slot_idx]
		wheel_overlay.draw_string(font, label_pos + Vector2(-32, -5), signum, HORIZONTAL_ALIGNMENT_CENTER, 64, 11, accent)
		wheel_overlay.draw_string(font, label_pos + Vector2(-51, 15), name, HORIZONTAL_ALIGNMENT_CENTER, 102, 12, PAPER)
	wheel_overlay.draw_string(font, center + Vector2(-35, 4), "SELECT", HORIZONTAL_ALIGNMENT_CENTER, 70, 11, MUTED)
	wheel_overlay.draw_string(font, center + Vector2(-170, 183), "MOVE MOUSE OR SCROLL   /   RELEASE TO EQUIP", HORIZONTAL_ALIGNMENT_CENTER, 340, 13, PAPER)
