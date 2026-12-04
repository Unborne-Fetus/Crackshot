extends SceneTree
const Game := preload("res://main.tscn")
const Graphics := preload("res://scripts/graphics_preferences.gd")
const World := preload("res://scripts/open_world.gd")
const Flora := preload("res://scripts/basin_flora.gd")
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

func _ground_batches(tile: Node3D) -> Array[MultiMeshInstance3D]:
	var all: Array[MultiMeshInstance3D] = []
	for title: String in Flora.GROUND_NAMES:
		var node := tile.get_node_or_null(title.replace(" ","")) as MultiMeshInstance3D
		if is_instance_valid(node):
			all.append(node)
	return all

func _run() -> void:
	var old_limit := Engine.max_fps
	Engine.max_fps = 144
	var stub := "user://test-graphics-%d"%Time.get_ticks_usec()
	var g := _fixture(stub)
	check(g._graphics==Graphics.DEFAULTS and Engine.max_fps==144,"a new profile preserves existing defaults")
	var world: World = g.arena.open_world
	var sample := world._cell(Vector2(-3350,1430))
	world._ensure_chunk(sample)
	var tile: Node3D = world.chunks[sample]
	var existing := _ground_batches(tile)
	check(not existing.is_empty(),"the ground foliage setting is tested on a populated Basin tile")
	var initial := 0
	var collision: Array = tile.get_meta(&"growth_collision",[]).duplicate(true)
	for batch in existing:
		initial += batch.multimesh.instance_count
		check(batch.multimesh.visible_instance_count==-1 and batch.visibility_range_end==184.0,
			"old/default settings keep the full appearance")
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
	g._layout_graphics_for(Vector2(1152,1180))
	check(g.graphics_card.size.y*g.graphics_card.scale.y<=1180.0,"short portrait keeps the added setting and Back button on-screen")
	g._layout_graphics_for(Vector2(1280,720))
	check(g.graphics_card.scale.is_equal_approx(Vector2.ONE) and is_equal_approx(resolution.size.y,34.0),
		"rotating back restores ordinary desktop layout")
	choose(g,&"resolution",2)
	choose(g,&"distance",1)
	choose(g,&"shadows",1)
	choose(g,&"mirrors",0)
	choose(g,&"ground_foliage",2)
	choose(g,&"camera_motion",0)
	choose(g,&"edge_smoothing",1)
	choose(g,&"frame_limit",1)
	check(Engine.max_fps==30,"30 FPS applies immediately")
	choose(g,&"frame_limit",3)
	check(Engine.max_fps==120,"120 FPS applies immediately")
	choose(g,&"frame_limit",2)
	check(Engine.max_fps==60 and Graphics.frame_limit(2,true)==0 and Graphics.frame_limit(99,false)==0,
		"desktop frame cap takes effect and never overrides browser pacing")
	check(root.msaa_3d==Viewport.MSAA_4X and root.msaa_2d==Viewport.MSAA_DISABLED,
		"desktop smoothing affects only the 3D viewport")
	check(g.graphics_profile.selected==1,"matching manual renderer choices show the performance preset despite reduced motion")
	var visible := 0
	for batch in existing:
		visible += batch.multimesh.visible_instance_count
		check(batch.visibility_range_end==105.0,"Sparse shrinks the draw radius for loaded plants")
	check(initial>12 and visible<initial*.55 and world.chunks[sample]==tile
		and tile.get_meta(&"growth_collision")==collision,
		"Sparse reduces instances in place and leaves terrain and solid growth unchanged")
	var another := world._cell(Vector2(3020,2930))
	world._ensure_chunk(another)
	var newly_loaded := _ground_batches(world.chunks[another])
	check(not newly_loaded.is_empty(),"another populated terrain tile streams with the existing setting")
	for batch in newly_loaded:
		check(batch.visibility_range_end==105.0 and batch.multimesh.visible_instance_count>0,
			"new chunks inherit the saved foliage density")
	choose(g,&"ground_foliage",0)
	for batch in existing:
		check(batch.multimesh.visible_instance_count==-1 and batch.visibility_range_end==184.0,
			"switching back reveals the same original placements without a reload")
	choose(g,&"ground_foliage",2)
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
	check(saved[&"resolution"]==2 and saved[&"distance"]==1 and saved[&"mirrors"]==0 and saved[&"ground_foliage"]==2
		and not FileAccess.file_exists(stub+".run"),"graphics save is separate from the campaign")
	var esc := InputEventKey.new()
	esc.physical_keycode = KEY_ESCAPE
	esc.pressed = true
	g._input(esc)
	check(g.options_card.visible and not g.graphics_card.visible and not g.playing,"Escape returns to options without changing game state")
	g.free()
	Engine.max_fps = 144
	g = _fixture(stub)
	check(g._graphics==saved and is_equal_approx(root.scaling_3d_scale,.75)
		and g.graphics_profile.selected==1 and not g.bike_view._mirrors_enabled and not g.arena._key_light.shadow_enabled,
		"fresh scene instance restores the chosen effects")
	check(saved[&"edge_smoothing"]==1 and root.msaa_3d==Viewport.MSAA_4X and saved[&"frame_limit"]==2 and Engine.max_fps==60,
		"smoothing persists independently on a fresh launch")
	g.options_button.pressed.emit()
	g.graphics_open.pressed.emit()
	g.graphics_profile.select(2)
	g.graphics_profile.item_selected.emit(2)
	check(g._graphics[&"distance"]==2 and is_equal_approx(root.scaling_3d_scale,.90)
		and g._graphics[&"ground_foliage"]==1 and root.msaa_3d==Viewport.MSAA_4X and not g.player.camera_motion and Graphics.read(stub+".graphics")[&"camera_motion"]==0 and Engine.max_fps==60,
		"Balanced applies and saves together without resetting reduced camera motion")
	g.graphics_card.get_node("GraphicsDefaults").pressed.emit()
	check(g._graphics==Graphics.DEFAULTS and Graphics.read(stub+".graphics")==Graphics.DEFAULTS
		and is_equal_approx(root.scaling_3d_scale,1.0) and root.msaa_3d==Viewport.MSAA_DISABLED and Engine.max_fps==144,"reset restores and saves platform defaults")
	g.free()
	var junk := ConfigFile.new()
	junk.set_value(&"graphics",&"distance",99)
	junk.set_value(&"graphics",&"shadows","on")
	junk.set_value(&"graphics",&"edge_smoothing",99)
	junk.save(stub+".graphics")
	check(Graphics.read(stub+".graphics")==Graphics.DEFAULTS,"malformed preference cannot increase rendering cost unexpectedly")
	Engine.max_fps = old_limit
	DirAccess.remove_absolute(stub+".graphics")
	if failures==0:
		print("CRACKSHOT GRAPHICS OPTIONS PASS: live settings, independent persistence, platform limits and safe reset")
	quit(int(failures>0))
