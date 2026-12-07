extends SceneTree

var failures: int = 0

func _initialize() -> void:
	call_deferred("_run")

func _expect(condition: bool, description: String) -> void:
	if not condition:
		failures += 1
		printerr("CRACKSHOT FAIL: ", description)

func _run() -> void:
	var packed: PackedScene = load("res://main.tscn")
	if packed == null:
		quit(1)
		return
	var game = packed.instantiate()
	root.add_child(game)
	await process_frame
	_expect(is_instance_valid(game.player.camera), "first-person camera exists")
	var meter := game.hud.get_node_or_null("FrameMeter") as Label
	_expect(is_instance_valid(meter) and not meter.is_visible_in_tree(),
		"performance meter stays off the title screen")
	if is_instance_valid(meter):
		_expect(meter.position == Vector2(16,12) and meter.mouse_filter == Control.MOUSE_FILTER_IGNORE,
			"performance meter is top-left and never intercepts input")
		var probe = meter.get_script().new()
		for frame in range(26):
			probe._sample_frame(frame*16_000)
		_expect(probe.text == "63 FPS   16.0 ms/frame",
			"FPS and frame time reflect the same sampled elapsed time")
		probe.free()
	var configured := str(ProjectSettings.get_setting("application/config/version", ""))
	var semver := RegEx.create_from_string("^[0-9]+[.][0-9]+[.][0-9]+$")
	var menu_version_found := false
	for child: Node in game.menu_card.get_children():
		if child is Label and "v"+configured in child.text:
			menu_version_found = true
	_expect(semver.search(configured)!=null and game.version==configured and menu_version_found,
		"visible build version matches the project version")
	_expect(_bound_to(&"melee", KEY_F) and not _bound_to(&"melee", KEY_E), "F is melee and E is not")
	_expect(_bound_to(&"dash", KEY_Q) and _bound_to(&"field_utility", KEY_E) and not _bound_to(&"energy_shield", KEY_E), "Q dashes and E runs utility gear")
	_expect(not InputMap.has_action(&"lean_left") and not InputMap.has_action(&"lean_right"), "leaning controls are removed")
	_expect(_bound_to(&"special", KEY_TAB) and not _bound_to(&"special", KEY_Q), "Tab is the only keyboard super binding")
	_expect(game.arena.get_child_count() > 5, "built arena has visible geometry")
	_expect(is_equal_approx(game.player.health, 100.0), "starting health")
	game._start(false)
	game._apply_capture_state(0.30, false)
	_expect(game.playing and not game.player.active and not game.arsenal.active, "no control or weapon input during pending pointer lock")
	game._apply_capture_state(0.60, false)
	_expect(not game.playing and game.menu.visible and "mouse control" in game.subhead.text, "failed pointer lock recovers to a clear resume prompt")
	Input.action_press(&"fire")
	game._start(false)
	await create_timer(0.24).timeout
	_expect(game.player.active and not game.arsenal.active, "click held during mouse capture cannot fire a weapon")
	Input.action_release(&"fire")
	await process_frame
	await process_frame
	_expect(game.arsenal.active, "fresh click after release is allowed")
	_expect(is_instance_valid(meter) and meter.is_visible_in_tree() and meter.is_processing(),
		"the frame counter becomes active in gameplay")
	# Crouch remains a movement action; no awareness state brings an alert icon back.
	Input.action_press(&"crouch")
	await physics_frame
	await physics_frame
	_expect(game.player.is_crouched and game.find_child("StealthIndicator",true,false)==null,
		"crouch still works without a stealth HUD")
	Input.action_release(&"crouch")
	var scout = game.arena.tutorial_enemies[0]
	scout.active = true
	scout.player = game.player
	scout._pursuing = true
	scout._pursuit_memory = 2.0
	game.current_range = game.arena.RangeId.TUTORIAL
	game._tick_combat_activity(1.0)
	_expect(game._in_combat and game.find_child("StealthIndicator",true,false)==null,
		"confirmed pursuit still drives the combat score, not an alert icon")
	game.atlas.show()
	game._tick_combat_activity(1.0)
	_expect(not game._in_combat,"the field atlas clears the combat score state")
	scout.clear_pursuit()
	scout.active = false
	game.atlas.hide()
	game._sync_zone()
	var tool_key := InputEventKey.new()
	tool_key.physical_keycode = KEY_E
	tool_key.pressed = true
	game.player.shield_kills = game.player.SHIELD_KILL_COST
	game._input(tool_key)
	var tool_up := tool_key.duplicate() as InputEventKey
	tool_up.pressed = false
	game._input(tool_up)
	_expect(game.player.shield_remaining==0.0 and game.player.shield_kills==game.player.SHIELD_KILL_COST
		and game._utility_light.visible,"tap E selects the flashlight over the old shield charge")
	game._input(tool_key)
	game._input(tool_up)
	_expect(not game._utility_light.visible,"second tap toggles the flashlight off")
	game.arena.set_ai_active(false)
	var a = game.arsenal
	var names: Dictionary = {}
	for i in range(4):
		a.select_weapon(i)
		var s: Dictionary = a.get_status()
		names[s.get("weapon", "")] = true
	_expect(names.size() == 4, "four guns are selectable; melee is not a slot")

	game._input(_mouse(MOUSE_BUTTON_WHEEL_UP))
	_expect(a.slot == 2, "wheel up goes backward from the rifle")
	game._input(_mouse(MOUSE_BUTTON_WHEEL_DOWN))
	_expect(a.slot == 3, "wheel down goes forward to the rifle")
	game._input(_mouse(MOUSE_BUTTON_WHEEL_DOWN))
	_expect(a.slot == 0, "weapon scroll wraps across the four guns")
	game._input(_mouse(MOUSE_BUTTON_MIDDLE))
	_expect(not game.wheel_open, "middle mouse tap stays out of the weapon wheel")
	game._update_wheel_hold(game._wheel_pressed_at+game.WHEEL_HOLD_MS)
	_expect(game.wheel_open and a.input_suspended and Engine.time_scale<1.0, "holding middle mouse opens the slow-motion radial selector")
	var camera_yaw: float = game.player.rotation.y
	var pointer := InputEventMouseMotion.new()
	pointer.relative = Vector2(67, 0)
	game._input(pointer)
	_expect(game.wheel_slot == 1 and is_equal_approx(game.player.rotation.y, camera_yaw), "rightward wheel motion selects automatic without steering")
	game._input(_mouse(MOUSE_BUTTON_MIDDLE, false))
	_expect(not game.wheel_open and not a.input_suspended and a.slot == 1, "release equips highlighted gun")
	Input.action_press(&"aim")
	game._process(0.2)
	_expect(game.aimed and game.player.aim_fov > 0.0, "right mouse enters aim mode")
	game.player.is_sprinting = true
	game._process(0.1)
	_expect(not game.aimed and game.player.aim_fov == 0.0, "sprinting lowers the weapon and cancels ADS")
	game.player.is_sprinting = false
	Input.action_release(&"aim")
	game._process(0.2)
	_expect(not game.aimed and game.player.aim_fov == 0.0, "right mouse release leaves aim mode")

	a.select_weapon(2)
	a.tick_timers(0.02)
	var pistol_mag := int(a.get_status().get("magazine", -1))
	_expect(not a.request_fire(), "shot pressed before equip waits")
	a.tick_timers(0.12)
	_expect(int(a.get_status().get("magazine", -1)) == pistol_mag - 1, "a click near equip finish survives")
	a.tick_timers(0.30)
	_expect(int(a.get_status().get("magazine", -1)) == pistol_mag - 1, "the buffered click fires only once")
	_expect(a.reload_weapon(), "pistol can begin reload")
	_expect(not a.request_fire(), "early reload input is not an immediate shot")
	# This checks the last part of the current animation, not the old
	# reload duration from before the sidearm animation was replaced.
	var remaining: float = a.FIRE_BUFFER_WINDOW*.5
	var reload_duration: float = a.WEAPONS[2]["reload"]
	a.tick_timers(reload_duration-remaining)
	var progress:float=float(a.get_status().get("reload_progress",0.0))
	_expect(progress > 0.75 and progress < 1.0, "reload reports visible progress before completion")
	_expect(not a.request_fire(), "end-of-reload press waits until the magazine is ready")
	a.tick_timers(remaining+.02)
	_expect(int(a.get_status().get("magazine", -1)) == pistol_mag - 1, "click near reload finish fires once after refill")
	a.select_weapon(3)
	a.request_fire()
	a.select_weapon(0)
	a.tick_timers(0.20)
	_expect(int(a.get_status().get("magazine", -1)) == int(a.get_status().get("capacity", 0)), "a pending shot never leaks to a new weapon")
	var initial: Dictionary = a.get_status()
	var capacity := int(initial.get("capacity", 0))
	_expect(capacity > 0, "shotgun magazine exists")
	await physics_frame
	a.fire_weapon()
	_expect(int(a.get_status().get("magazine", -1)) == capacity - 1, "ordinary fire consumes a magazine round")
	a.tick_timers(2.0)
	a.reload_weapon()
	a.tick_timers(3.0)
	_expect(int(a.get_status().get("magazine", -1)) == capacity, "reload restores full magazine without reserve limit")

	_expect(a.super_charge==0 and not a.activate_super(), "Super starts empty and cannot be activated for free")
	a.super_charge = 100
	_expect(a.activate_super() and a.super_charge==0, "Full charge is consumed exactly once to start the shared Super")
	var full := float(a.get_status().get("super_remaining", 0.0))
	_expect(full > 0.0, "special has a running clock")
	a.tick_timers(1.25)
	var partial := float(a.get_status().get("super_remaining", 0.0))
	_expect(partial < full and partial > 0.0, "special spends time independent of firing")
	var previous_name := str(a.get_status().get("super_name", ""))
	a.select_weapon(3)
	_expect(is_equal_approx(float(a.get_status().get("super_remaining", 0.0)), partial), "weapon swap preserves time remaining")
	_expect(previous_name != str(a.get_status().get("super_name", "")), "each weapon has its own special")
	_expect(not a.activate_super(), "pressing Tab during the special does not refill the clock")
	a.tick_timers(0.55)
	var old_magazine: int = a.magazines[3]
	_expect(a.get_status().capacity==12 and a.get_status().magazine==12 and a.fire_weapon(), "super starts with twelve rounds after a mid-window swap")
	_expect(a.get_status().magazine==11 and a.magazines[3]==old_magazine, "rifle super consumes only its temporary magazine")
	a.select_weapon(1)
	_expect(a.get_status().coolant,"coolant is available within the original shared timer")
	a.select_weapon(3)
	_expect(a.get_status().magazine==11,"swapping back does not create free super rifle rounds")
	a.tick_timers(8.0)
	_expect(float(a.get_status().get("super_remaining", 1.0)) <= 0.0, "special expires")
	_expect(not a.activate_super(), "Special requires newly earned charge after expiry")
	a.super_charge = 100
	_expect(a.activate_super(), "A newly charged Super can start a second window")
	game._apply_capture_state(0.01, false)
	_expect(not game.playing and not a.active, "losing pointer lock pauses a running range")
	var frozen := float(a.get_status().get("super_remaining", 0.0))
	await create_timer(0.20).timeout
	_expect(is_equal_approx(float(a.get_status().get("super_remaining", 0.0)), frozen), "paused game does not drain the super")
	game._start(false)
	await create_timer(0.20).timeout
	game.arena.set_ai_active(false)
	a.reset_arsenal()

	_expect(a.throw_grenade(), "grenade can be thrown")
	_expect(float(a.get_status().get("grenade_remaining", 0.0)) > 0.0, "grenade timer starts")
	game.player.take_damage(20.0)
	_expect(is_equal_approx(game.player.health, 80.0), "player can take enemy damage")
	game._reset()
	_expect(is_equal_approx(game.player.health, 100.0), "range reset restores player")
	var center_game = packed.instantiate()
	center_game.campaign_save_path = "user://qa_smoke_campaign_26.cfg"
	DirAccess.remove_absolute(center_game.campaign_save_path)
	root.add_child(center_game)
	center_game.play_button.pressed.emit()
	var dispatch: Vector3 = center_game.arena.open_world.spawn_at_base()
	_expect(center_game.player.global_position.distance_to(dispatch)<0.15, "default Start deploys directly on the floating station")
	center_game._apply_capture_state(1.0,true)
	center_game.player.global_position = dispatch+Vector3(38.0,-8.9,70.0)
	center_game._sync_zone()
	center_game.player.health = 61.0
	center_game.arsenal.magazines[center_game.arsenal.slot] = 2
	var atlas_key := InputEventKey.new()
	atlas_key.physical_keycode = KEY_M
	atlas_key.pressed = true
	center_game._input(atlas_key)
	center_game.atlas.travel_requested.emit(&"meridian")
	_expect(center_game.player.global_position.distance_to(dispatch)<0.15 and center_game.player.health==61.0 and center_game.arsenal.magazines[center_game.arsenal.slot]==2, "atlas travel returns to deck without refilling health or ammunition")
	DirAccess.remove_absolute(center_game.campaign_save_path)
	var base:Node3D=center_game.arena.open_world.base
	var hub:Node3D=base._new_hub
	var expected:= [center_game.arena.RangeId.TUTORIAL,center_game.arena.RangeId.PLATES,center_game.arena.RangeId.ROBOTS]
	var rooms: Array[StringName]=[&"TrainingTutorial",&"TrainingPlates",&"TrainingFoundry"]
	for k in rooms.size():
		var at:Vector3=hub.service_anchor(rooms[k])
		_expect(hub.to_local(at).x<0 and center_game.arena.zone_at(at)==expected[k],
			"actual game maps the three independent port training rooms: "+str(rooms[k]))
	center_game.queue_free()
	game.queue_free()
	await process_frame
	if failures == 0:
		print("CRACKSHOT SMOKE PASS: roles, buffered fire/reload, pointer capture, shared super timer, grenade, reset")
	quit(0 if failures == 0 else 1)

func _mouse(button: MouseButton, down := true) -> InputEventMouseButton:
	var event := InputEventMouseButton.new()
	event.button_index = button
	event.pressed = down
	return event

func _bound_to(action: StringName, key: Key) -> bool:
	for event: InputEvent in InputMap.action_get_events(action):
		if event is InputEventKey and event.physical_keycode == key:
			return true
	return false
