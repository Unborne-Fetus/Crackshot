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

func click_at(atlas: Control) -> bool:
	var event := InputEventMouseButton.new()
	event.button_index = MOUSE_BUTTON_LEFT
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
	expect(move_at(atlas,online_px) and click_at(atlas) and travels==[&"online"],"captured cursor clicking the online tower emits its ID once")
	expect(atlas.handle_atlas_input(key(KEY_LEFT)) and atlas.handle_atlas_input(key(KEY_ENTER)) and travels==[&"online"],"keyboard navigates to locked tower without travel")
	expect(atlas.handle_atlas_input(key(KEY_RIGHT)) and atlas.handle_atlas_input(key(KEY_ENTER)) and travels==[&"online",&"online"],"keyboard can select a live tower")
	expect(not atlas.handle_atlas_input(key(KEY_M)) and not atlas.handle_atlas_input(key(KEY_ESCAPE)),"root owns toggle and Escape")
	atlas.size = Vector2(1550,720)
	expect(atlas._waypoint_at(atlas._waypoint_screen(locked,atlas._map_rect()))==1,"marker hit regions track resized map")
	atlas.hide()
	expect(not click_at(atlas) and travels.size()==2,"hidden atlas does not consume click")
	if failures==0:
		print("CRACKSHOT WAYPOINT ATLAS PASS: locked and active markers, captured pointer, keyboard and resize")
	quit(0 if failures==0 else 1)
