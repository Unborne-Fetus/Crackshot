extends SceneTree
const GAME := preload("res://main.tscn")
const PREFS := "user://qa_difficulty_modes.cfg"
var failures := 0

func _initialize() -> void:
	call_deferred("_run")

func check(ok: bool, detail: String) -> void:
	if not ok:
		failures += 1
		printerr("DIFFICULTY FAIL: ",detail)

func _run() -> void:
	DirAccess.remove_absolute(PREFS)
	var game = GAME.instantiate()
	game.audio_settings_path = PREFS
	root.add_child(game)
	await process_frame
	game.options_button.pressed.emit()
	var picker := game.options_card.get_node("Difficulty") as OptionButton
	check(game.options_card.visible and picker.is_visible_in_tree() and picker.item_count==3 and picker.selected==1,
		"main menu Options defaults to Normal on a fresh profile")
	check(picker.get_item_text(0)=="Easy: The Ballad of Colts & Slugs"
		and picker.get_item_text(1)=="Normal: No Planet for Old Bots"
		and picker.get_item_text(2)=="Hard: The Mode With No Name","all mode titles appear in the selector")
	var player = game.player
	for tier in 3:
		picker.select(tier)
		picker.item_selected.emit(tier)
		player.active = true
		player.health = 100.0
		player.take_damage(40.0)
		var hurt: float = [74.0,60.0,42.0][tier]
		var delay: float = [1.65,2.50,4.0][tier]
		var rate: float = [60.0,48.0,32.16][tier]
		check(is_equal_approx(player.health,hurt) and is_equal_approx(player._regen_wait,delay),"damage and recovery delay for tier %d"%tier)
		player._tick_health_regen(delay)
		check(is_equal_approx(player.health,hurt),"no healing before the tier delay")
		player._tick_health_regen(.2)
		check(is_equal_approx(player.health,hurt+.2*rate),"healing speed for tier %d"%tier)
	game.options_card.get_node("ResetAudio").pressed.emit()
	var cfg := ConfigFile.new()
	check(cfg.load(PREFS)==OK and cfg.get_value("gameplay","difficulty",-1)==2,"difficulty persists through audio reset")
	game.free()
	var continued = GAME.instantiate()
	continued.audio_settings_path = PREFS
	root.add_child(continued)
	await process_frame
	check(continued.player.difficulty==2 and continued.difficulty_picker.selected==2,"Hard restores on a fresh instance")
	continued.player.set_difficulty("broken")
	check(continued.player.difficulty==1,"unrecognized stored values fall back to Normal")
	continued.free()
	DirAccess.remove_absolute(PREFS)
	if failures==0:
		print("CRACKSHOT DIFFICULTY PASS: names, balance, reset isolation and persistence")
	quit(int(failures>0))
