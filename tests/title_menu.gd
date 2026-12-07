extends SceneTree
const Game := preload("res://main.tscn")

var errors: int

func _initialize() -> void:
	call_deferred("_run")

func check(assertion: bool, what: String) -> void:
	if not assertion:
		errors += 1
		printerr("TITLE MENU FAIL: ",what)

func _run() -> void:
	var game := Game.instantiate()
	var suffix := str(Time.get_ticks_usec())
	game.campaign_save_path = "user://title-test-"+suffix+".cfg"
	game.reward_save_path = "user://title-test-rewards-"+suffix+".cfg"
	root.add_child(game)
	current_scene = game
	await process_frame
	var title: Panel = game._title_screen
	var play: Button = title.buttons["PlayCampaign"]
	check(title.is_visible_in_tree() and not game.menu_card.is_visible_in_tree(),"real title is visible, not the pause card")
	check(title.viewport_art.texture!=null and title.viewport_art.is_visible_in_tree(),"original Ashfall illustration is present")
	check(play.has_focus() and play.text.begins_with("NEW GAME"),"keyboard starts on the actual new campaign action")
	check(play.get_node(play.focus_neighbor_bottom)==title.buttons["TitleOptions"],"explicit keyboard/controller navigation")
	title.buttons["TitleOptions"].pressed.emit()
	check(game.options_card.is_visible_in_tree() and not title.visible and not game.playing,"Options is the real options card and suppresses the title")
	game._close_options()
	check(title.visible and title.buttons["TitleOptions"].has_focus(),"Options returns to title focus")
	title.buttons["TitleChangelog"].pressed.emit()
	check(game._changelog_card.is_visible_in_tree() and not title.visible,"Changelog opens from title")
	game._close_changelog()
	check(title.visible and title.buttons["TitleChangelog"].has_focus(),"Changelog returns to title focus")
	title.update_campaign(true,true)
	check(play.text.begins_with("CONTINUE") and title.buttons["TitleClearSave"].visible,"existing campaign is represented as Continue with a separate clear action")
	for viewport: Vector2 in [Vector2(1152,648),Vector2(648,1152),Vector2(648,648),Vector2(2520,1080)]:
		title.size = viewport
		await process_frame
		check(Rect2(Vector2.ZERO,viewport).encloses(title.actions.get_rect()),"action bounds at %s"%viewport)
		check(title.actions.get_rect().end.y<title.build.position.y,"actions leave room for build info at %s"%viewport)
	play.pressed.emit()
	check(game.playing and game.started and not title.is_visible_in_tree(),"Play runs the real campaign callback")
	game._pause(false)
	check(game.menu_card.is_visible_in_tree() and not title.visible and game.play_button.text=="RESUME","Pause retains Resume instead of showing Title")
	game._return_to_title()
	check(title.is_visible_in_tree() and not game.menu_card.visible and not game.playing,"returning from play restores the title")
	game.queue_free()
	await process_frame
	for path: String in ["user://title-test-"+suffix+".cfg","user://title-test-rewards-"+suffix+".cfg"]:
		for ending: String in ["",".pending",".previous"]:
			DirAccess.remove_absolute(ProjectSettings.globalize_path(path+ending))
	if errors==0:
		print("CRACKSHOT TITLE MENU PASS: original Ashfall art, distinct Pause, real setup/navigation, portrait and widescreen")
	quit(int(errors>0))
