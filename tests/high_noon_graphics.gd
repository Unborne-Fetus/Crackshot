extends SceneTree
const Game := preload("res://main.tscn")
const Graphics := preload("res://scripts/graphics_preferences.gd")
const STYLE := &"visual_style"
var failures := 0
var stub := "user://test-high-noon-%d"%Time.get_ticks_usec()
func _initialize() -> void:
	call_deferred("_run")
func check(condition: bool,label: String) -> void:
	if not condition:
		failures+=1
		printerr("HIGH NOON FAIL: ",label)
func fixture() -> Node:
	var g := Game.instantiate()
	g.campaign_save_path=stub+".run"
	g.reward_save_path=stub+".rewards"
	g.audio_settings_path=stub+".audio"
	g.graphics_settings_path=stub+".graphics"
	root.add_child(g)
	return g
func open_options(g: Node) -> void:
	g.options_button.pressed.emit()
	g.graphics_open.pressed.emit()
func choose(g: Node, id: int) -> void:
	var selector: OptionButton=g.graphics_controls[STYLE]
	selector.select(id)
	selector.item_selected.emit(id)
func _run() -> void:
	var g := fixture()
	var g_style: OptionButton=g.graphics_controls[STYLE]
	check(g_style.get_item_text(0)=="Original" and g_style.get_item_text(1)=="High Noon Tricolor",
		"actual menu exposes only the two supported visual choices")
	check(g_style.selected==0 and g._high_noon_overlay==null and not g._high_noon_active,
		"new and existing default configurations don't allocate a grade")
	open_options(g)
	choose(g,1)
	check(g.graphics_card.visible and g._high_noon_overlay==null and Graphics.read(stub+".graphics")[STYLE]==1,
		"title choice persists but leaves title untreated")
	g._start(false)
	check(g.playing and g._high_noon_active and g._high_noon_overlay.visible
		and g._high_noon_overlay.mouse_filter==Control.MOUSE_FILTER_IGNORE
		and g._high_noon_overlay.get_parent().layer<g.hud.get_parent().layer,
		"start applies grade behind the gameplay HUD")
	g._pause(false)
	open_options(g)
	check(g.started and not g.playing and g.graphics_card.visible and g._high_noon_overlay.visible,
		"in-game Settings leaves the paused scene preview visible")
	var camera: Camera3D=g.player.camera
	var angle := camera.transform
	var fov := camera.fov
	var far_clip := camera.far
	var weapon := int(g.arsenal.slot)
	var current_graphics: Dictionary=g._graphics.duplicate()
	choose(g,0)
	check(not g._high_noon_overlay.visible and not g._high_noon_active and Graphics.read(stub+".graphics")[STYLE]==0,
		"Original removes the grade and saves immediately")
	choose(g,1)
	check(g._high_noon_active and g._high_noon_overlay.visible and g._graphics==current_graphics and
		camera.transform==angle and camera.fov==fov and camera.far==far_clip and int(g.arsenal.slot)==weapon,
		"live toggle has no impact on camera, arsenal, and other preferences")
	g.graphics_profile.select(2)
	g.graphics_profile.item_selected.emit(2)
	check(g._graphics[STYLE]==1 and Graphics.read(stub+".graphics")[STYLE]==1,"quality preset doesn't reset visual style")
	check(not FileAccess.file_exists(stub+".run"),"style settings don't create a campaign save")
	g.free()
	g=fixture()
	check(g._graphics[STYLE]==1 and g.graphics_controls[STYLE].selected==1 and not g._high_noon_active,
		"preference is selected on a fresh launch while title stays original")
	g._start(false)
	check(g._high_noon_overlay.visible,"persisted style applies to the next run")
	g._pause(false)
	open_options(g)
	g.graphics_card.get_node("GraphicsDefaults").pressed.emit()
	check(g._graphics==Graphics.DEFAULTS and not g._high_noon_overlay.visible and Graphics.read(stub+".graphics")[STYLE]==0,
		"Reset Defaults immediately disables and saves the grade")
	g.free()
	DirAccess.remove_absolute(stub+".graphics")
	print("High Noon settings regression: failures=",failures)
	quit(1 if failures else 0)
