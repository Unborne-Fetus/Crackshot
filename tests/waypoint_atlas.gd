extends SceneTree

const Atlas := preload("res://scripts/basin_atlas.gd")
const World := preload("res://scripts/open_world.gd")
var failures := 0
var travels: Array[StringName] = []

func _initialize() -> void:
	call_deferred("_run")

func expect(ok: bool, label: String) -> void:
	if not ok:
		failures += 1
		printerr("WAYPOINT ATLAS FAIL: ",label)

func key(code: Key) -> InputEventKey:
	var event := InputEventKey.new()
	event.physical_keycode = code
	event.pressed = true
	return event

func move_at(atlas: Control,point: Vector2) -> bool:
	var event := InputEventMouseMotion.new()
	event.relative = point-atlas._cursor
	return atlas.handle_atlas_input(event)

func click_at(atlas: Control, button := MOUSE_BUTTON_LEFT) -> bool:
	var event := InputEventMouseButton.new()
	event.button_index = button
	event.pressed = true
	return atlas.handle_atlas_input(event)

func _run() -> void:
	var atlas := Atlas.new()
	atlas.size = Vector2(1152,648)
	root.add_child(atlas)
	atlas.travel_requested.connect(func(id: StringName): travels.append(id))
	var online := {"id":&"online","title":"West Ridge","map":Vector2(-400,World.SIDE_METERS*0.5),"unlocked":true}
	var locked := {"id":&"locked","title":"East Ridge","map":Vector2(400,World.SIDE_METERS*0.5),"unlocked":false}
	atlas.set_waypoints([online,locked])
	atlas.hide()
	atlas.show()
	var online_px := atlas._waypoint_screen(online,atlas._map_rect())
	var locked_px := atlas._waypoint_screen(locked,atlas._map_rect())
	expect(move_at(atlas,locked_px) and click_at(atlas) and travels.is_empty(),"captured pointer or click is consumed without activating a locked tower")
	expect(atlas.navigation_pin.is_equal_approx(locked.map),"a locked waypoint click leaves a personal pin")
	var at := Vector3(0,0,World.NORTH-World.SIDE_METERS*.5)
	expect(atlas.navigation_hint(at,Vector3.FORWARD)=="PIN  /  RIGHT  /  0.25 MI","HUD shows relative direction and imperial distance")
	expect(atlas.navigation_hint(at+Vector3.RIGHT*400.0,Vector3.FORWARD)=="PIN  /  ARRIVED","HUD confirms arrival within 10 m")
	expect(move_at(atlas,online_px) and click_at(atlas) and travels==[&"online"],"captured cursor clicking the online tower emits its ID once")
	expect(atlas.handle_atlas_input(key(KEY_LEFT)) and atlas.handle_atlas_input(key(KEY_ENTER)) and travels==[&"online"],"keyboard navigates to locked tower without travel")
	expect(atlas.handle_atlas_input(key(KEY_RIGHT)) and atlas.handle_atlas_input(key(KEY_ENTER)) and travels==[&"online",&"online"],"keyboard can select a live tower")
	expect(atlas.handle_atlas_input(key(KEY_P)) and atlas.navigation_pin.is_equal_approx(online.map) and travels.size()==2,
		"keyboard can pin an online marker without fast travelling")
	expect(atlas.handle_atlas_input(key(KEY_BACKSPACE)) and not atlas.navigation_pin.is_finite(),"keyboard can clear a pin")
	var free_map := atlas._map_rect().get_center()+Vector2(58,91)
	expect(move_at(atlas,free_map) and click_at(atlas) and atlas.navigation_pin.is_finite(),"empty map ground can be pinned")
	expect(atlas._screen(atlas.navigation_pin,atlas._map_rect()).distance_to(free_map)<.01,"free pin round trips through atlas coordinates")
	expect(click_at(atlas) and not atlas.navigation_pin.is_finite(),"pressing the same point again clears it")
	expect(move_at(atlas,online_px) and click_at(atlas,MOUSE_BUTTON_RIGHT) and travels.size()==2 and atlas.navigation_pin.is_equal_approx(online.map),
		"right click sets an online marker as a pin without fast travelling")
	expect(not atlas.handle_atlas_input(key(KEY_M)) and not atlas.handle_atlas_input(key(KEY_ESCAPE)),"root owns toggle and Escape")
	atlas.size = Vector2(1550,720)
	expect(atlas._waypoint_at(atlas._waypoint_screen(locked,atlas._map_rect()))==1,"marker hit regions track resized map")
	atlas.hide()
	expect(not click_at(atlas) and travels.size()==2,"hidden atlas does not consume click")
	if failures==0:
		print("CRACKSHOT WAYPOINT ATLAS PASS: locked and active markers, captured pointer, keyboard and resize")
	quit(0 if failures==0 else 1)
