extends SceneTree
const BodyRain := preload("res://tests/body_rain_regression.gd")
const BodyVisibility := preload("res://tests/body_visibility_regression.gd")
const LadderPitch := preload("res://tests/ladder_pitch_regression.gd")
const NavigationFit := preload("res://tests/navigation_fit_regression.gd")
const RewardRegression := preload("res://tests/reward_notice_regression.gd")

var failed := false
const Notes = preload("res://scripts/changelog.gd")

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
	var stamp := game.menu_card.get_node_or_null("PauseBuildStamp") as Label
	var grenade: Control = hud.get_node("GrenadeIcon")
	var weapon: Control = hud.get_node("WeaponPanel")
	var card: Control = game.menu.get_node("MenuCard")
	_check(not hud.has_node("ScorePanel") and game.score_label.get_parent()==card,
		label + ": play HUD stays clear while Pause retains the score")
	_check(is_instance_valid(stamp) and stamp.text.contains(game.version)
		and Rect2(Vector2.ZERO,card.size).encloses(stamp.get_rect()),
		label + ": the current build stamp fits inside the pause card")
	_check(game.minimap.offset_top<30.0 and (game.touch_mode or game.minimap.anchor_right==1.0),
		label + ": minimap stays in the top-right safe area")
	_check((hud.size - grenade.get_rect().end).is_equal_approx(Vector2(19, 19)) and grenade.size == Vector2(46, 46), label + ": compact grenade icon must stay bottom-right")
	_check(hud.get_node_or_null("ControlsPanel") == null and hud.get_node_or_null("StatusPanel") == null, label + ": no top-left panel or controls list")
	_check(weapon.size.x <= 260.0 and weapon.size.y <= 75.0, label + ": weapon panel stays compact")
	_check(absf(hud.size.y - weapon.get_rect().end.y - 19.0) < 0.1, label + ": weapon must stay bottom-left")
	_check(absf(card.get_rect().get_center().x - game.menu.size.x * 0.5) < 0.1, label + ": menu must be horizontally centered")
	_check(game.crosshair.size.is_equal_approx(hud.size), label + ": centered crosshair tracks the full screen")
	_check(game.wheel_overlay.size.is_equal_approx(hud.size), label + ": selector covers the full screen")

func _check_queue_status(game: Node) -> void:
	# The continuous capture surface is Windows only; construct its real
	# controls here without pairing, capturing, or contacting an inbox.
	if not is_instance_valid(game._playtest_stream_card):
		game._build_playtest_stream()
	var card: Control = game._playtest_stream_card
	var label: Label = game._playtest_stream_status
	var remember: CheckButton = game._playtest_stream_remember
	for status: String in [
		"Recording paused: 300-file limit (300 queued).\n300 paired. Waiting for inbox confirmation.",
		"Recording paused: 300-file limit (300 queued).\n300 paired. Inbox rejected pairing. Check the saved pairing.",
		"Recording paused: local write unavailable.\nCheck free space and folder access.",
	]:
		label.text = status + "\nAuto Report resumed from your saved preference."
		await process_frame
		var content := label.get_minimum_size()
		_check(content.x <= label.size.x and content.y <= label.size.y,
			"continuous playtest must fit the full warning and resume status")
		_check(remember.position.y >= label.get_rect().end.y + 2.0,
			"continuous playtest status must not cover the saved pairing toggle")
	for child: Control in card.get_children():
		_check(Rect2(Vector2.ZERO, card.size).encloses(child.get_rect()),
			"continuous playtest control extends outside its card: "+str(child.name))

	var confirm: Control = game._playtest_stream_clear_card
	game._playtest_stream_clear_summary.text = "299 queued reports for the active inbox.\nA report already sending is excluded.\n20 reports outside this queue will be kept."
	await process_frame
	for child: Control in confirm.get_children():
		_check(Rect2(Vector2.ZERO,confirm.size).encloses(child.get_rect()),
			"clear queue confirmation control extends outside its card: "+str(child.name))

func _check_changelog(game: Node) -> void:
	var fixture := """# Title
## Field Test 180 (v0.180.0)
- Future changes must not appear.
## Field Test 17 (v0.17.0)
- Out-of-order source is fine.
## Field Test 145 (v0.145.0)
- This exact build.
- [url]Never parsed as markup.[/url]
## Field Test 145 (v0.145.0)
- Duplicate heading.
## Field Test 144 hotfix (v0.144.1)
- Previous hotfix.
## Field Test test (v99999999999.0.0)
- Malformed must not appear.
## Controls
- Non-release documentation must not appear.
"""
	var parsed := Notes.parse(fixture,"0.145.0")
	_check(parsed.size()==3 and parsed[0].version=="0.145.0" and parsed[1].version=="0.144.1"
		and parsed[2].version=="0.17.0" and parsed[0].body.contains("[url]")
		and not parsed[0].body.contains("Future") and parsed[0].body.contains("Duplicate"),
		"changelog parses, orders and filters only current or earlier real release headings")
	_check(Notes.parse(fixture,"invalid").is_empty(),"changelog never guesses a running version")
	var bundled := Notes.read_for(game.version)
	_check(not bundled.is_empty() and bundled[0].version==game.version and not bundled[0].body.is_empty(),
		"the actual runtime has notes for the exact packaged game version")
	game._title_screen.buttons["TitleChangelog"].pressed.emit()
	await process_frame
	await process_frame
	var sections: Control = game._changelog_sections
	var scrolling: ScrollContainer = game._changelog_scroll
	_check(game._changelog_card.visible and not game.menu_card.visible and scrolling.has_focus(),
		"title menu has a direct changelog entry and focuses its scroll")
	for i in bundled.size():
		var heading := sections.get_node_or_null("ReleaseHeading"+str(i)) as Label
		var body := sections.get_node_or_null("ReleaseBody"+str(i)) as Label
		_check(heading!=null and heading.text.contains(bundled[i].version)
			and body!=null and body.text==bundled[i].summary,
			"each real local release has its own concise plain-text heading and summary in one scroll")
	game._changelog_detail.pressed.emit()
	await process_frame
	_check(game._changelog_full and game._changelog_detail.has_focus(),"full notes toggle is available and keeps keyboard focus")
	for i in bundled.size():
		var full_body := sections.get_node_or_null("ReleaseBody"+str(i)) as Label
		_check(full_body!=null and full_body.text==bundled[i].body,"full notes retain every distinct bundled change")
	game._changelog_detail.pressed.emit()
	await process_frame
	scrolling.grab_focus()
	_check(not game._changelog_full,"short notes restore the default view")
	_check(scrolling.scroll_vertical==0 and game._changelog_card.find_child("ChangelogOlder",true,false)==null
		and game._changelog_card.find_child("ChangelogNewer",true,false)==null,
		"scroll starts at the current release and has no pagination")
	_check(scrolling.get_v_scroll_bar().max_value>scrolling.get_v_scroll_bar().page,
		"complete historical text is scrollable instead of clipped")
	var down := InputEventAction.new()
	down.action = &"ui_down"
	down.pressed = true
	game._input(down)
	_check(scrolling.scroll_vertical>0,"keyboard/controller down scrolls continuously")
	var key := InputEventKey.new()
	key.pressed = true
	key.physical_keycode = KEY_END
	game._input(key)
	_check(scrolling.scroll_vertical>=scrolling.get_v_scroll_bar().max_value-scrolling.get_v_scroll_bar().page-1,
		"End reaches the oldest release without page switches")
	key.physical_keycode = KEY_HOME
	game._input(key)
	_check(scrolling.scroll_vertical==0,"Home returns to current build")
	var cancel := InputEventAction.new()
	cancel.action = &"ui_cancel"
	cancel.pressed = true
	game._input(cancel)
	_check(not game._changelog_card.visible and game._title_screen.visible and game._title_screen.buttons["TitleChangelog"].has_focus(),
		"keyboard or controller cancel returns to the exact title shortcut")
	game.options_button.pressed.emit()
	game._changelog_open.pressed.emit()
	_check(game._changelog_card.visible and not game.options_card.visible,"Options shortcut is preserved")
	game._changelog_back.pressed.emit()
	_check(game.options_card.visible and game._changelog_open.has_focus(),"Back returns focus to the Options shortcut")
	game._close_options()
	game._start(false)
	game._pause(false)
	game._changelog_menu_open.pressed.emit()
	_check(game._changelog_card.visible and not game.playing and not game.menu_card.visible,
		"the same one-click shortcut is available while paused with gameplay still stopped")
	game._changelog_back.pressed.emit()
	_check(game.menu_card.visible and not game.playing and game._changelog_menu_open.has_focus(),
		"Back restores focus to the actual pause menu without resuming")

func _check_modal_fit(game: Node) -> void:
	var panels: Array[Panel] = [game.graphics_card,game.options_card,game.menu_card,
		game._jukebox_card,game._playtest_card,game._title_report_card,
		game._playtest_stream_card,game._playtest_stream_clear_card,game.clear_card]
	for viewport_size: Vector2 in [Vector2(1152,648),Vector2(1512,648),Vector2(590,920),
		Vector2(320,640),Vector2(640,320),Vector2(1152,2045)]:
		game._layout_graphics_for(viewport_size)
		for panel: Panel in panels:
			if not is_instance_valid(panel):
				_check(false,"expected centered modal exists")
				continue
			var extent: Vector2 = panel.size*panel.scale
			_check(extent.x<=viewport_size.x*.92+.1 and extent.y<=viewport_size.y*.92+.1,
				str(panel.name)+": modal fits "+str(viewport_size))
			_check(panel.pivot_offset.is_equal_approx(panel.size*.5),
				str(panel.name)+": modal scales about its center")
			_check(panel.scale.x>0.0 and is_equal_approx(panel.scale.x,panel.scale.y),
				str(panel.name)+": aspect ratio and visibility are preserved")
	game._update_graphics_layout()

func _check_changelog_fit(game: Node) -> void:
	var panel: Control = game._changelog_card
	var visible: Rect2 = game.menu.get_rect()
	_check(visible.encloses(game._changelog_menu_open.get_global_rect()),
		"one-click shortcut fits its real viewport")
	_check(visible.encloses(panel.get_global_rect()),"changelog panel must fit its real viewport")
	for child: Control in panel.get_children():
		_check(Rect2(Vector2.ZERO,panel.size).encloses(child.get_rect()),
			"changelog control extends outside panel: "+str(child.name))



func _check_cosmetic_cache_lifetime(game: Node) -> void:
	var presentation: Node = game.arsenal
	presentation._clear_surface_marks()
	var first := StaticBody3D.new()
	game.add_child(first)
	presentation._mark_static_hit(first,Vector3.ZERO,Vector3.UP)
	_check(presentation._surface_marks.size()==1,"first cosmetic mark is tracked")
	first.free()
	_check(not is_instance_valid(presentation._surface_marks.front()),
		"deleting a parent leaves the reported stale cache reference")
	var second := StaticBody3D.new()
	game.add_child(second)
	presentation._mark_static_hit(second,Vector3.ZERO,Vector3.UP)
	_check(presentation._surface_marks.size()==1 and is_instance_valid(presentation._surface_marks.front()),
		"adding a cosmetic mark prunes a freed reference without a script error")
	second.free()
	presentation._clear_surface_marks()
	_check(presentation._surface_marks.is_empty(),"clear handles already-freed cosmetic marks")

func _run() -> void:
	_check(ProjectSettings.get_setting("display/window/stretch/aspect") == "expand", "project must use expand, not letterbox or stretch")
	var game: Node = load("res://main.tscn").instantiate()
	root.add_child(game)
	await _resize(Vector2i(1152, 648))
	_check_layout(game, "16:9")
	await _check_queue_status(game)
	_check_modal_fit(game)
	await _check_changelog(game)
	_check_changelog_fit(game)
	for zone: int in [game.ARENA.RangeId.TUTORIAL,game.ARENA.RangeId.PLATES,game.ARENA.RangeId.ROBOTS]:
		_check(game.meridian_zone_title(zone)=="MERIDIAN / "+game.RANGE_NAMES[zone],"training room retains its own identity under the Meridian hub")
	_check(not game.meridian_zone_title(game.ARENA.RangeId.STEALTH).begins_with("MERIDIAN / ")
		and game.arena.zone_enemies(game.ARENA.RangeId.STEALTH).is_empty(),"retired stealth zone does not present a live Meridian training room")
	_check(game.meridian_zone_title(game.ARENA.RangeId.WORLD)=="ASHFALL BASIN" and game.meridian_zone_title(-1)=="MERIDIAN","zone naming preserves the Basin and handles an uninitialized zone")
	var ordinary: Vector2 = game.hud.size
	await _resize(Vector2i(1512, 648))
	_check_layout(game, "21:9")
	_check_changelog_fit(game)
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
	await _resize(Vector2i(590,920))
	_check_changelog_fit(game)
	# Exercise distinct unlock emblems through the shared presentation suite.
	RewardRegression.check_notices(game,_check)
	await _resize(Vector2i(1152,648))
	RewardRegression.check_notices(game,_check)
	await _resize(Vector2i(1512,648))
	RewardRegression.check_notices(game,_check)
	# Include narrow status feedback alongside the shared layout checks.
	NavigationFit.check_layout(game,_check)
	# Shared checks include radio, lift prompts, wrapped destination titles, dialogue and report editor.
	_check_cosmetic_cache_lifetime(game)
	var ladder := Marker3D.new()
	game.add_child(ladder)
	LadderPitch.check_pitch(ladder,_check)
	ladder.free()
	BodyRain.check_finish(game.player._lower_suit,_check)
	# Exercise the imported garment independently of the gameplay state.
	var garment_body: Node3D = game.player._lower_suit
	BodyVisibility.check_slide_pose(garment_body,_check)
	if not failed:
		print("CRACKSHOT WIDESCREEN PASS: 16:9, 21:9, 4:3 and anchored overlays")
	quit(1 if failed else 0)
