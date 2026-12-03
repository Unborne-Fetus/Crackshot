extends SceneTree

var failed := false

func _initialize() -> void:
	call_deferred("_run")

func _check(ok: bool, message: String) -> void:
	if not ok:
		failed = true
		push_error(message)

func _resize(to: Vector2i) -> void:
	root.size = to
	await process_frame
	await process_frame

func _check_layout(game: Node, label: String) -> void:
	var hud: Control = game.hud
	var score: Control = hud.get_node("ScorePanel")
	var grenade: Control = hud.get_node("GrenadeIcon")
	var weapon: Control = hud.get_node("WeaponPanel")
	var card: Control = game.menu.get_node("MenuCard")
	_check(absf(hud.size.x - score.get_rect().end.x - 19.0) < 0.1, label + ": score must stay top-right")
	_check((hud.size - grenade.get_rect().end).is_equal_approx(Vector2(19, 19)) and grenade.size == Vector2(46, 46), label + ": compact grenade icon must stay bottom-right")
	_check(hud.get_node_or_null("ControlsPanel") == null and hud.get_node_or_null("StatusPanel") == null, label + ": no top-left panel or controls list")
	_check(weapon.size.x <= 260.0 and weapon.size.y <= 75.0, label + ": weapon panel stays compact")
	_check(absf(hud.size.y - weapon.get_rect().end.y - 19.0) < 0.1, label + ": weapon must stay bottom-left")
	_check(absf(card.get_rect().get_center().x - game.menu.size.x * 0.5) < 0.1, label + ": menu must be horizontally centered")
	_check(game.crosshair.size.is_equal_approx(hud.size), label + ": centered crosshair tracks the full screen")
	_check(game.wheel_overlay.size.is_equal_approx(hud.size), label + ": selector covers the full screen")

func _run() -> void:
	_check(ProjectSettings.get_setting("display/window/stretch/aspect") == "expand", "project must use expand, not letterbox or stretch")
	var game: Node = load("res://main.tscn").instantiate()
	root.add_child(game)
	await _resize(Vector2i(1152, 648))
	_check_layout(game, "16:9")
	var ordinary: Vector2 = game.hud.size
	await _resize(Vector2i(1512, 648))
	_check_layout(game, "21:9")
	_check(game.hud.size.x > ordinary.x + 300.0 and is_equal_approx(game.hud.size.y, ordinary.y), "21:9 must reveal extra width at same rendering height")
	_check(game.player.camera.keep_aspect == Camera3D.KEEP_HEIGHT, "wider aspect should retain vertical field of view")
	await _resize(Vector2i(1152, 864))
	_check_layout(game, "4:3")
	_check(game.hud.size.y > ordinary.y + 170.0, "taller window should expand height without clipping controls")
	_check(game.menu.get_node("MenuCard").get_node_or_null("PlateRangeButton") == null and game.menu.get_node("MenuCard").get_node_or_null("RobotRangeButton") == null, "pause has no separate range select")
	game.arsenal.grenade_remaining = 3.0
	game._process(0.0)
	_check(game.grenade_charge <= 0.001, "grenade icon starts dim during the cooldown")
	game.arsenal.grenade_remaining = 0.0
	game._process(0.0)
	_check(game.grenade_charge >= 0.999, "grenade icon is fully colored when ready")
	if not failed:
		print("CRACKSHOT WIDESCREEN PASS: 16:9, 21:9, 4:3 and anchored overlays")
	quit(1 if failed else 0)
