extends SceneTree

const GAME := preload("res://main.tscn")
var failures := 0

func _initialize() -> void:
	call_deferred("_run")

func check(value: bool, label: String) -> void:
	if not value:
		failures += 1
		printerr("PAUSE INTERACTION FAIL: ",label)

func _run() -> void:
	var game := GAME.instantiate()
	var suffix := str(Time.get_ticks_usec())
	game.campaign_save_path = "user://overlay-"+suffix+".cfg"
	game.reward_save_path = "user://overlay-rewards-"+suffix+".cfg"
	root.add_child(game)
	current_scene = game
	await process_frame
	check(game._title_screen.visible and not game.menu_card.visible,"title remains separate")
	game._start(false)
	game._pause(false)
	await process_frame
	check(game.menu_card.visible and not game._title_screen.visible and game.play_button.has_focus(),"actual pause opens the rail and focuses Resume")
	for viewport in [Vector2(1920,1080),Vector2(1152,648),Vector2(480,800),Vector2(440,260),Vector2(2560,1080)]:
		game._layout_pause_overlay_for(viewport)
		var card: Panel = game.menu_card
		var outer_margin := -card.offset_right
		var actual := card.size*card.scale
		var rect := Rect2(Vector2(viewport.x-outer_margin-actual.x,(viewport.y-actual.y)*.5),actual)
		check(card.anchor_right==1.0 and rect.get_center().x>viewport.x*.5 and Rect2(Vector2.ZERO,viewport).encloses(rect),
			"right edge stays in bounds at "+str(viewport))
		var resume: Control = game.play_button
		check(Rect2(Vector2.ZERO,card.size).encloses(resume.get_rect()),"Resume fits in the panel")
	game._open_options()
	check(game.options_card.visible and not game.menu_card.visible,"options is still a separate modal")
	game._close_options()
	check(not game.options_card.visible and game.menu_card.visible and game.options_button.has_focus(),"dismissal returns focus to options in the rail")
	for label in ["Pick up security keycard","Swipe security keycard","Tune relay channel","Transmit relay code"]:
		check(game._relay_prompt_actionable(label) and game._interact_prompt(label)=="[ X ]   "+label,label+" shows the bound key")
	for label in ["Retrieve the security keycard","Relay online","Terminal locked / defeat the commander","Linking relay  5%"]:
		check(not game._relay_prompt_actionable(label),"passive status has no button cue: "+label)
	var joy := InputEventJoypadButton.new()
	joy.button_index = JOY_BUTTON_X
	joy.pressed = true
	game._input(joy)
	check(joy.is_action_pressed(&"dispatch_relay") and game._interact_glyph()=="[ PAD X ]","controller glyph matches the actual bound interaction")
	var key := InputEventKey.new()
	key.physical_keycode = KEY_X
	key.pressed = true
	game._input(key)
	check(key.is_action_pressed(&"dispatch_relay") and game._interact_glyph()=="[ X ]","keyboard switches the prompt back to its real binding")
	game.touch_mode = true
	check(game._interact_glyph()=="[ USE ]","touch prompt matches its real button label")
	game.touch_mode = false
	game._start(false)
	check(game.playing and not game.menu.visible,"Resume rejoins the same session")
	game._pause(false)
	for models in [false,true]:
		game._enter_surface_workshop(models)
		var room: Node = game._surface_workshop
		check(is_instance_valid(room),"workshop entered from the pause rail")
		game._pause(false)
		check(game.menu_card.visible and game.main_menu_button.text=="LEAVE WORKSHOP" and not game.save_button.visible
			and game._surface_workshop==room and game.play_button.has_focus(),"Workshop pause is right-docked and does not offer campaign save")
		game.play_button.pressed.emit()
		check(game.playing and not game.menu.visible and game._surface_workshop==room,"Workshop resume preserves the existing room")
		game._pause(false)
		game.main_menu_button.pressed.emit()
	game.queue_free()
	await process_frame
	if failures==0:
		print("CRACKSHOT PAUSE INTERACTION PASS: right rail, responsive bounds, focus and real interaction glyphs")
	quit(int(failures>0))
