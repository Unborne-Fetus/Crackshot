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

var player
var arsenal
var arena
var playing: bool = false
var started: bool = false
var dead: bool = false
var arming_delay: float = 0.0
var capture_wait: float = 0.0
var capture_confirmed: bool = false
var fire_release_needed: bool = false

var hud: Control
var menu: Control
var crosshair: Control
var hp: Label
var movement: Label
var score_label: Label
var target_hits: int = 0
var robot_down: bool = false
var breached: bool = false
var weapon: Label
var magazine: Label
var special: Label
var grenade: Label
var timer_bar: ProgressBar
var title_label: Label
var subhead: Label
var play_button: Button

func _ready() -> void:
	_install_controls()
	arena = ARENA.new()
	add_child(arena)
	arena.build()
	arena.target_down.connect(_target_down)
	arena.enemy_down.connect(_robot_down)
	arena.wall_opened.connect(_wall_opened)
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
	_physical(&"special", KEY_Q)
	_physical(&"grenade", KEY_G)
	_physical(&"weapon_1", KEY_1)
	_physical(&"weapon_2", KEY_2)
	_physical(&"weapon_3", KEY_3)
	_physical(&"weapon_4", KEY_4)
	_physical(&"weapon_5", KEY_5)
	if not InputMap.has_action(&"fire"):
		InputMap.add_action(&"fire")
	var shot := InputEventMouseButton.new()
	shot.button_index = MOUSE_BUTTON_LEFT
	InputMap.action_add_event(&"fire", shot)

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
	var state: Dictionary = arsenal.get_status()
	var remaining := float(state.get("super_remaining", 0.0))
	var duration := maxf(0.01, float(state.get("super_duration", 6.0)))
	var transformed := remaining > 0.0
	weapon.text = str(state.get("weapon", "—")).to_upper()
	weapon.modulate = GOLD if transformed else PAPER
	var capacity := int(state.get("capacity", 0))
	if bool(state.get("reloading", false)):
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
	special.text = ("%s   %.1fs" % [str(state.get("super_name", "SUPER")).to_upper(), remaining]) if transformed else "Q   SUPER READY"
	grenade.text = "G   GRENADE READY" if float(state.get("grenade_remaining", 0.0)) <= 0.0 else "G   GRENADE   %.1fs" % float(state.get("grenade_remaining", 0.0))
	timer_bar.value = remaining / duration if transformed else 1.0
	timer_bar.modulate = GOLD if transformed else AQUA
	movement.text = "%s   /   %04.1f m/s" % [str(player.get("movement_state")).to_upper(), Vector2(player.velocity.x, player.velocity.z).length()]
	crosshair.queue_redraw()

func _target_down() -> void:
	target_hits += 1
	_update_score()

func _robot_down() -> void:
	robot_down = true
	_update_score()

func _wall_opened() -> void:
	breached = true
	_update_score()

func _update_score() -> void:
	if not is_instance_valid(score_label):
		return
	score_label.text = "TARGETS %d/%d   •   ROBOT %s\n%s" % [target_hits, int(arena.target_count), "DOWN" if robot_down else "ACTIVE", "BREACH OPEN" if breached else "BREACH SEALED"]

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
	target_hits = 0
	robot_down = false
	breached = false
	_update_score()
	dead = false
	_health_changed(player.health)

func _restart_pressed() -> void:
	_reset()
	_start()

func _pause(on_death: bool) -> void:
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
	subhead.text = "Reset the range and run it again." if on_death else ("Ready when you are." if started else "A FIRST-PERSON SUPER WEAPON TEST RANGE")
	play_button.text = "RESET + REDEPLOY" if on_death else ("RESUME" if started else "ENTER THE RANGE")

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
	_place(panel, Vector2(24, 24), Vector2(250, 80))
	_place(_label(panel, "CRACKSHOT / FIELD TEST 01", 15, AQUA), Vector2(15, 9), Vector2(225, 24))
	hp = _label(panel, "HP   100", 24)
	_place(hp, Vector2(14, 36), Vector2(104, 34))
	movement = _label(panel, "IDLE", 12, MUTED)
	_place(movement, Vector2(118, 41), Vector2(125, 24))

	var score := Panel.new()
	score.mouse_filter = Control.MOUSE_FILTER_IGNORE
	score.add_theme_stylebox_override("panel", _style(Color("#12222bed"), Color("#294856")))
	hud.add_child(score)
	_place(score, Vector2(868, 24), Vector2(260, 62))
	score_label = _label(score, "", 13, AQUA)
	_place(score_label, Vector2(13, 9), Vector2(228, 43))

	var bottom := Panel.new()
	bottom.mouse_filter = Control.MOUSE_FILTER_IGNORE
	bottom.add_theme_stylebox_override("panel", _style(Color("#12222bed"), Color("#294856")))
	hud.add_child(bottom)
	_place(bottom, Vector2(24, 503), Vector2(388, 121))
	weapon = _label(bottom, "SHOTGUN", 25)
	_place(weapon, Vector2(15, 4), Vector2(355, 37))
	magazine = _label(bottom, "", 13, MUTED)
	_place(magazine, Vector2(16, 40), Vector2(355, 22))
	special = _label(bottom, "Q   SUPER READY", 14, AQUA)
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
	_place(controls, Vector2(825, 548), Vector2(303, 76))
	grenade = _label(controls, "G   GRENADE READY", 15, GOLD)
	_place(grenade, Vector2(12, 7), Vector2(280, 25))
	_place(_label(controls, "1 SHOTGUN / 2 AUTO / 3 PISTOL", 12), Vector2(12, 31), Vector2(280, 20))
	_place(_label(controls, "4 MELEE / 5 LONG-RANGE / R RELOAD", 12, MUTED), Vector2(12, 50), Vector2(281, 17))

	crosshair = Control.new()
	crosshair.mouse_filter = Control.MOUSE_FILTER_IGNORE
	crosshair.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	hud.add_child(crosshair)
	crosshair.draw.connect(_draw_crosshair)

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
	_place(card, Vector2(234, 104), Vector2(684, 430))
	_place(_label(card, "FIELD TEST   /   01      •      DESKTOP BUILD", 15, AQUA), Vector2(35, 26), Vector2(611, 27))
	title_label = _label(card, "CRACKSHOT", 70)
	_place(title_label, Vector2(29, 52), Vector2(625, 96))
	subhead = _label(card, "", 17, GOLD)
	_place(subhead, Vector2(35, 160), Vector2(608, 26))
	var explanation := _label(card, "Press Q to transform your weapon. Switch guns to carry the\nsame super window across all five weapon roles.", 18, PAPER)
	_place(explanation, Vector2(35, 204), Vector2(605, 61))
	var keyboard := _label(card, "WASD MOVE   •   SHIFT SPRINT   •   C OR CTRL SLIDE / CROUCH\nSPACE JUMP   •   MOUSE FIRE   •   R RELOAD   •   G GRENADE", 13, MUTED)
	_place(keyboard, Vector2(35, 278), Vector2(606, 48))
	play_button = _menu_button(card, "ENTER THE RANGE", Vector2(35, 343), Vector2(358, 55), true)
	play_button.pressed.connect(_start)
	var restart := _menu_button(card, "RESET RANGE", Vector2(407, 343), Vector2(242, 55), false)
	restart.pressed.connect(_restart_pressed)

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
	var center := crosshair.size * 0.5
	var state: Dictionary = arsenal.get_status()
	var takes_hit := float(state.get("hit_flash", 0.0)) > 0.0
	var normal := Color(0.8, 0.98, 1.0, 0.91)
	var color := GOLD if float(state.get("super_remaining", 0.0)) > 0.0 else normal
	if takes_hit:
		for v in [Vector2(-1,-1), Vector2(1,-1), Vector2(-1,1), Vector2(1,1)]:
			crosshair.draw_line(center + v * 5.0, center + v * 10.0, GOLD, 2.0, true)
	for v in [Vector2.LEFT, Vector2.RIGHT, Vector2.UP, Vector2.DOWN]:
		crosshair.draw_line(center + v * 5.0, center + v * 10.0, color, 1.5, true)
	crosshair.draw_circle(center, 1.45, color)
