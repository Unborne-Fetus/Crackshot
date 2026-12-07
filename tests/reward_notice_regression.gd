extends RefCounted
## Live reward HUD regression shared by the Windows and widescreen suites.

static func check_notices(game: Node, check: Callable) -> void:
	var previous_playing: bool = game.playing
	var previous_capture: bool = game.capture_confirmed
	game.playing = true
	game.capture_confirmed = true
	game._clear_reward_notices()
	var details := {}
	for i in game.WORLD.COMMANDER_REWARDS.size():
		var id: StringName = game.WORLD.COMMANDER_REWARDS[i]
		var title: String = game.WORLD.REWARD_NAMES[i]
		game._show_reward_notice(title,id)
		check.call(game._reward_notice.visible and game._reward_notice_title.text.ends_with(title.to_upper()),
			"every earned upgrade displays its own name in the live HUD")
		var detail: String = game._reward_notice_detail.text
		check.call(not detail.is_empty() and not details.has(detail),"every upgrade has distinct descriptive notice text")
		details[detail] = true
		check.call(Rect2(Vector2.ZERO,game.hud.size).encloses(game._reward_notice.get_rect()),
			"reward toast stays inside viewport")
		for line: Label in [game._reward_notice_title,game._reward_notice_detail]:
			check.call(Rect2(Vector2.ZERO,game._reward_notice.size).encloses(line.get_rect()),
				"reward text fits inside its notice")
		game._tick_reward_notice(5.0)
	game._show_reward_notice("First",&"impulse")
	game._show_reward_notice("Second",&"glider")
	check.call(game._reward_notice_title.text.ends_with("FIRST") and game._reward_notice_queue.size()==1,
		"simultaneous unlocks retain the first announcement and queue the next")
	game._tick_reward_notice(5.0)
	check.call(game._reward_notice_title.text.ends_with("SECOND") and game._reward_notice_queue.is_empty(),
		"the queued reward appears after the first expires")
	var prior_hint: bool = game.navigation_hint.visible
	var prior_title: bool = game.navigation_title.visible
	game.navigation_hint.show()
	game.navigation_title.show()
	game._tick_reward_notice(0.0)
	check.call(not game._reward_notice.get_rect().intersects(game.navigation_hint.get_rect())
		and not game._reward_notice.get_rect().intersects(game.navigation_title.get_rect()),
		"reward notice moves below the active navigation labels")
	game.navigation_hint.visible = prior_hint
	game.navigation_title.visible = prior_title
	game._playtest_marker_hint.show()
	game._tick_reward_notice(2.0)
	check.call(not game._reward_notice.visible and is_equal_approx(game._reward_notice_time,5.0),
		"report prompt temporarily takes priority over reward announcement")
	game._playtest_marker_hint.hide()
	game.atlas.show()
	game._tick_reward_notice(2.0)
	check.call(not game._reward_notice.visible and is_equal_approx(game._reward_notice_time,5.0),
		"modal map defers rather than consuming a notice")
	game.atlas.hide()
	game._tick_reward_notice(1.0)
	check.call(game._reward_notice.visible and is_equal_approx(game._reward_notice_time,4.0),
		"closing map restores the announcement")
	game._tick_reward_notice(4.1)
	check.call(not game._reward_notice.visible and is_zero_approx(game._reward_notice_time),
		"notice expires without retaining a permanent HUD panel")
	game._show_reward_notice("Reset",&"glider")
	game._show_reward_notice("Queued",&"phase")
	game._clear_reward_notices()
	check.call(game._reward_notice_queue.is_empty() and not game._reward_notice.visible,
		"clearing the campaign presentation discards stale pending notices")
	game.playing = previous_playing
	game.capture_confirmed = previous_capture

