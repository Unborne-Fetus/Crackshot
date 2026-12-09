extends SceneTree
const Game := preload("res://main.tscn")
var failures := 0

func _initialize() -> void:
	call_deferred("_run")

func _check(ok: bool, subject: String) -> void:
	if not ok:
		failures += 1
		printerr("CRACKSHOT CREDITS FAIL: ",subject)

func _run() -> void:
	var game := Game.instantiate()
	game.campaign_save_path = "user://credits-test-campaign.cfg"
	game.reward_save_path = "user://credits-test-rewards.cfg"
	root.add_child(game)
	await process_frame
	var title_open := game._title_screen.buttons.get("TitleCredits") as Button
	var open_button := game.menu_card.get_node_or_null("OpenCredits") as Button
	_check(title_open!=null and title_open.is_visible_in_tree(),"credits are accessible from the main menu")
	if open_button==null or title_open==null:
		quit(1)
		return
	var credits: Panel = game._credits_card
	_check(not credits.visible,"credits start closed")
	title_open.pressed.emit()
	_check(credits.is_visible_in_tree() and not game.menu_card.visible and not game.playing,"credits show without unpausing")
	var actual: Array[String] = []
	for child in credits.get_children():
		if child is Label:
			actual.append(child.text)
	_check(actual==["CREDITS","MODEL CREDITS","Kel-Tec KS7","Vasily","Desert Tech MDR","D_U","Soyuz + Apollo","Yevheniia Lenda","Anton Chigurh weapon","Salkov"],"only requested credits appear in correct order")
	var source := credits.get_node_or_null("CinemaCreditSource") as LinkButton
	var license := credits.get_node_or_null("CinemaCreditLicense") as LinkButton
	_check(source!=null and source.is_visible_in_tree()
		and source.uri=="https://sketchfab.com/models/7dbca7b376be42a997e1b07116b99e5e/embed"
		and license!=null and license.text=="CC BY 4.0"
		and license.uri=="https://creativecommons.org/licenses/by/4.0/","visible exhibit source and license remain available in Credits")
	_check(game._credits_back.has_focus(),"Back receives menu focus")
	var escape := InputEventAction.new()
	escape.action = &"ui_cancel"
	escape.pressed = true
	game._input(escape)
	_check(not credits.visible and game._title_screen.visible and title_open.has_focus(),"Escape closes and restores focus")
	_check(not open_button.get_rect().intersects(game._changelog_menu_open.get_rect()),"Credits and Changelog have distinct clickable bounds")
	_check(game._changelog_menu_open.visible,"Changelog stays accessible")
	game._layout_credits_for(Vector2(360,240))
	_check(credits.scale.x<1.0 and (credits.size*credits.scale).x<=332.0 and (credits.size*credits.scale).y<=212.0,"compact menu scales to viewport")
	game._start(false)
	await process_frame
	game._open_credits()
	_check(not credits.visible and game.playing,"credits do not open in active gameplay")
	game._pause(false)
	open_button.pressed.emit()
	_check(credits.is_visible_in_tree() and not game.playing,"credits are accessible in pause")
	game._credits_back.pressed.emit()
	_check(not credits.visible and game.menu_card.is_visible_in_tree() and not game.playing,"Back stays in the pause menu")
	game.queue_free()
	await process_frame
	if failures==0:
		print("CRACKSHOT CREDITS PASS")
	quit(int(failures>0))
