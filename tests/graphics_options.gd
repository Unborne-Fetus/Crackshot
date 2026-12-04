extends SceneTree
const Game := preload("res://main.tscn")
const Graphics := preload("res://scripts/graphics_preferences.gd")
var failures := 0

func _initialize() -> void:
	call_deferred("_run")

func check(ok: bool,label: String) -> void:
	if not ok:
		failures += 1
		printerr("CRACKSHOT GRAPHICS OPTIONS FAIL: ",label)

func choose(game: Node,key: StringName,id: int) -> void:
	var option: OptionButton = game.graphics_controls[key]
	option.select(id)
	option.item_selected.emit(id)

func _fixture(stub: String) -> Node:
	var game := Game.instantiate()
	game.campaign_save_path = stub+".run"
	game.reward_save_path = stub+".rewards"
	game.audio_settings_path = stub+".audio"
	game.graphics_settings_path = stub+".graphics"
	root.add_child(game)
	return game

func _run() -> void:
	var stub := "user://test-graphics-%d"%Time.get_ticks_usec()
	var g := _fixture(stub)
	check(g._graphics==Graphics.DEFAULTS,"a new profile preserves existing defaults")
	g.options_button.pressed.emit()
	g.graphics_open.pressed.emit()
	check(g.graphics_card.visible and not g.options_card.visible and not g.playing,
		"real pause menu and options button open the graphics panel")
	check(g.graphics_profile.selected==0 and g.graphics_profile.has_focus(),
		"graphics opens focused on its automatic preset")
	check(g.graphics_controls[&"distance"].is_item_disabled(3),"extended horizon stays Windows-only")
	g._layout_graphics_for(Vector2(1152,2480))
	var resolution: OptionButton = g.graphics_controls[&"resolution"]
	check(g.graphics_card.scale.x>2.0 and resolution.size.y>=60.0 and g.graphics_profile.size.y>=60.0
		and g.options_card.scale.x==g.graphics_card.scale.x,"portrait options enlarge the entry point, choices and touch rows")
	g._layout_graphics_for(Vector2(1280,720))
	check(g.graphics_card.scale.is_equal_approx(Vector2.ONE) and is_equal_approx(resolution.size.y,34.0),
		"rotating back restores ordinary desktop layout")
	choose(g,&"resolution",2)
	choose(g,&"distance",1)
	choose(g,&"shadows",1)
	choose(g,&"mirrors",0)
	choose(g,&"camera_motion",0)
	check(g.graphics_profile.selected==1,"matching manual renderer choices show the performance preset despite reduced motion")
	choose(g,&"resolution",1)
	check(g.graphics_profile.selected==Graphics.CUSTOM_PROFILE,"unmatched individual choices show Custom")
	g.graphics_profile.select(1)
	g.graphics_profile.item_selected.emit(1)
	check(is_equal_approx(root.scaling_3d_scale,.75),"3D render resolution applies immediately")
	check(g.arena.open_world._effective_horizon_radius()==1 and is_equal_approx(g.player.camera.far,1760.0),
		"short distance reduces camera clip and distant tile budget without changing collision")
	check(not g.arena._key_light.shadow_enabled and not g.bike_view._mirrors_enabled and not g.player.camera_motion,
		"lighting, bike mirror pass and camera effects use the chosen values")
	g.bike_view.set_mounted(true,false)
	check(not is_instance_valid(g.bike_view._rear_view),"turning live mirrors off avoids allocating the extra viewport")
	g.bike_view.set_mounted(false,false)
	g._apply_camera_graphics(false)
	check(is_equal_approx(g.player.camera.far,g.camera_clip_distance(false,false)),"interior clip remains unchanged")
	check(Graphics.horizon_radius(0,true)==6 and is_equal_approx(Graphics.outdoor_clip(3,true),8700.0)
		and is_equal_approx(Graphics.outdoor_clip(3,false),2900.0),"native Windows retains extended range and web cannot enable it")
	check(Graphics.profile(3,true)[&"distance"]==3 and Graphics.profile(3,false)[&"distance"]==2,
		"the Detail preset requests extended terrain only on native Windows")
	var saved := Graphics.read(stub+".graphics")
	check(saved[&"resolution"]==2 and saved[&"distance"]==1 and saved[&"mirrors"]==0
		and not FileAccess.file_exists(stub+".run"),"graphics save is separate from the campaign")
	var esc := InputEventKey.new()
	esc.physical_keycode = KEY_ESCAPE
	esc.pressed = true
	g._input(esc)
	check(g.options_card.visible and not g.graphics_card.visible and not g.playing,"Escape returns to options without changing game state")
	g.free()
	g = _fixture(stub)
	check(g._graphics==saved and is_equal_approx(root.scaling_3d_scale,.75)
		and g.graphics_profile.selected==1 and not g.bike_view._mirrors_enabled and not g.arena._key_light.shadow_enabled,
		"fresh scene instance restores the chosen effects")
	g.options_button.pressed.emit()
	g.graphics_open.pressed.emit()
	g.graphics_profile.select(2)
	g.graphics_profile.item_selected.emit(2)
	check(g._graphics[&"distance"]==2 and is_equal_approx(root.scaling_3d_scale,.90)
		and not g.player.camera_motion and Graphics.read(stub+".graphics")[&"camera_motion"]==0,
		"Balanced applies and saves together without resetting reduced camera motion")
	g.graphics_card.get_node("GraphicsDefaults").pressed.emit()
	check(g._graphics==Graphics.DEFAULTS and Graphics.read(stub+".graphics")==Graphics.DEFAULTS
		and is_equal_approx(root.scaling_3d_scale,1.0),"reset restores and saves platform defaults")
	g.free()
	var junk := ConfigFile.new()
	junk.set_value(&"graphics",&"distance",99)
	junk.set_value(&"graphics",&"shadows","on")
	junk.save(stub+".graphics")
	check(Graphics.read(stub+".graphics")==Graphics.DEFAULTS,"malformed preference cannot increase rendering cost unexpectedly")
	DirAccess.remove_absolute(stub+".graphics")
	if failures==0:
		print("CRACKSHOT GRAPHICS OPTIONS PASS: live settings, independent persistence, platform limits and safe reset")
	quit(int(failures>0))
