extends RefCounted
## Live reward HUD regression shared by the Windows and widescreen suites.

static func check_notices(game: Node, check: Callable) -> void:
	var previous_playing: bool = game.playing
	var previous_capture: bool = game.capture_confirmed
	game.playing = true
	game.capture_confirmed = true
	game._clear_reward_notices()
	var details := {}
	var marks := {}
	var emblems := {}
	for i in game.WORLD.COMMANDER_REWARDS.size():
		var id: StringName = game.WORLD.COMMANDER_REWARDS[i]
		var title: String = game.WORLD.REWARD_NAMES[i]
		game._show_reward_notice(title,id)
		check.call(game._reward_notice.visible and game._reward_notice_title.text.ends_with(title.to_upper()),
			"every earned upgrade displays its own name in the live HUD")
		var detail: String = game._reward_notice_detail.text
		check.call(not detail.is_empty() and not details.has(detail),"every upgrade has distinct descriptive notice text")
		details[detail] = true
		var mark: String = game._reward_notice_mark.text
		check.call(not mark.is_empty() and not marks.has(mark),"each reward has its own visible identifier")
		marks[mark] = true
		var emblem: Control = game._reward_notice_emblem
		var pattern: Array = emblem.PATTERNS.get(id,[])
		var signature := str(pattern)
		check.call(emblem.identity==id and pattern.size()>=3 and not emblems.has(signature),
			"every unlock has its own visible geometric emblem")
		emblems[signature]=true
		check.call(Rect2(Vector2.ZERO,game._reward_notice.size).encloses(emblem.get_rect())
			and not emblem.get_rect().intersects(game._reward_notice_mark.get_rect()),
			"unlock emblem stays inside its card and separate from the identifier")
		check.call(emblem.accent==game._reward_notice_title.get_theme_color("font_color"),
			"emblem uses the current unlock accent")
		var accent: Color = game._reward_notice_title.get_theme_color("font_color")
		check.call(accent==game._reward_notice_mark.get_theme_color("font_color") and accent==game._reward_notice_progress.color,
			"all accents agree for the current reward")
		for line: Label in [game._reward_notice_title,game._reward_notice_detail]:
			var font := line.get_theme_font("font")
			var font_size := line.get_theme_font_size("font_size")
			check.call(line.size.y>=font.get_multiline_string_size(line.text,HORIZONTAL_ALIGNMENT_CENTER,line.size.x,font_size).y,
				"reward description and title are fully visible without ellipsis")
		var full_width: float = game._reward_notice_progress.size.x
		game._tick_reward_notice(1.0)
		check.call(is_equal_approx(game._reward_notice_progress.size.x,full_width*.8),"notice progress follows the actual remaining time")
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

