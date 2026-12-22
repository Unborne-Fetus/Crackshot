extends CanvasLayer
## Local touch controller. Each finger owns one stick, drag zone or button
## until released; fingers can aim, move, and fire at the same time.
const DEVICE_PROBE := """(() => {
	const n = navigator;
	const t = Number(n.maxTouchPoints) || 0;
	const appleTablet = t > 1 && /Mac/i.test(n.platform || n.userAgent);
	const handset = /Android|iPhone|iPad|iPod|Mobile|Tablet|Silk/i.test(n.userAgent || '');
	return appleTablet || handset || (t > 0 && matchMedia('(pointer: coarse)').matches);
})()"""

class Overlay extends Control:
	var controller: CanvasLayer
	func _draw() -> void:
		if is_instance_valid(controller):
			controller.paint(self)

const SELECT := [&"weapon_1",&"weapon_2",&"weapon_3",&"weapon_4"]
const DIRECTIONS := [&"move_left",&"move_right",&"move_forward",&"move_back"]
const GLASS := Color("#0b202ad9")
const EDGE := Color("#98bfc7a6")
const PRESS := Color("#24616de8")
const WHITE := Color("#f7ffff")
const MINT := Color("#8eeee3")
const AMBER := Color("#ffd580")

var _surface: Overlay
var _actor: Node
var _arsenal: Node
var _menu: Callable
var _atlas: Callable
var pistol_only := false
var _gameplay := false
var _map := false
var _owns_emulation := false
var _saved_emulation := false
var _regions := {}
var _captured := {}
var _stick_id := -1
var _look_id := -1
var _stick_center := Vector2.ZERO
var _stick_axis := Vector2.ZERO
var _stick_radius := 68.0
var _unit := 78.0
var _next_slot := 0
var _pressed_actions := {}
var _direction_deadzones := {}
var _input_epoch := 0
var _draw_slot := -1
var _riding := false
var _has_kit := false
var _practice_kit := false
var _radio_skip := false
var _materials_banks := false
var _workshop := false
var _elevator := false
var _gear_drag: Callable
var _optics: Callable
var _optics_zoom: Callable

static func detect() -> bool:
	if OS.has_feature("web"):
		return bool(JavaScriptBridge.eval(DEVICE_PROBE))
	return OS.has_feature("android") or OS.has_feature("ios") or OS.has_feature("mobile")

func setup(actor: Node,menu: Callable,atlas: Callable,arsenal: Node=null,gear_drag: Callable=Callable(),optics: Callable=Callable(),optics_zoom: Callable=Callable()) -> void:
	_optics = optics
	_optics_zoom = optics_zoom
	_actor = actor
	_gear_drag = gear_drag
	_arsenal = arsenal
	_menu = menu
	_atlas = atlas
	layer = 16
	_surface = Overlay.new()
	_surface.controller = self
	_surface.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(_surface)
	_surface.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	_surface.resized.connect(_layout)
	_surface.hide()
	_layout()
	_saved_emulation = Input.emulate_mouse_from_touch
	_owns_emulation = true
	Input.emulate_mouse_from_touch = true

func set_mode(gameplay: bool,map: bool,practice_kit: bool=false) -> void:
	gameplay = gameplay and not map
	var riding := is_instance_valid(_actor) and bool(_actor.get(&"motorcycle_active"))
	var perks: Variant = _actor.get(&"commander_perks") if is_instance_valid(_actor) else null
	var kit: bool = perks is Dictionary and (&"minigun" in perks or &"rocket" in perks or &"grapple" in perks or &"motorcycle" in perks or &"glider" in perks)
	if riding!=_riding or kit!=_has_kit or practice_kit!=_practice_kit:
		_practice_kit=practice_kit
		_riding=riding
		_has_kit=kit
		for id: int in _captured.keys():
			var key: StringName = _captured[id]
			if key in [&"stick",&"look",&"close_map"] or _region_allowed(key):
				continue
			_captured.erase(id)
			if _pressed_actions.has(key):
				_press(key,false)
		_surface.queue_redraw()
	var slot := int(_arsenal.get("slot")) if is_instance_valid(_arsenal) else -1
	if slot != _draw_slot:
		_draw_slot = slot
		if is_instance_valid(_surface):
			_surface.queue_redraw()
	if gameplay==_gameplay and map==_map:
		return
	release_all()
	_gameplay = gameplay
	_map = map
	if gameplay:
		for key: StringName in DIRECTIONS:
			if InputMap.has_action(key):
				_direction_deadzones[key] = InputMap.action_get_deadzone(key)
				# The stick owns its own radial deadzone; don't apply the
				# default keyboard action's 50% deadzone a second time.
				InputMap.action_set_deadzone(key,0.0)
	else:
		_restore_deadzones()
	if _owns_emulation:
		Input.emulate_mouse_from_touch = not gameplay
	if is_instance_valid(_surface):
		_surface.visible = gameplay or map
		_surface.queue_redraw()

func set_workshop_mode(enabled: bool, banks: bool) -> void:
	if _workshop==enabled and _materials_banks==banks:
		return
	_workshop = enabled
	_materials_banks = banks
	if is_instance_valid(_surface):
		_layout()

# Keep the stick and free-look region, but no modal, combat, or
# traversal buttons during the opaque Workshop transfer.
func set_elevator_mode(enabled: bool) -> void:
	if _elevator==enabled:
		return
	_elevator = enabled
	release_all()


func refresh_optics() -> void:
	if is_instance_valid(_surface):
		_surface.queue_redraw()

func set_radio_skip(allowed: bool) -> void:
	if _radio_skip != allowed:
		_radio_skip = allowed
		_surface.queue_redraw()

func _exit_tree() -> void:
	release_all()
	_restore_deadzones()
	if _owns_emulation:
		Input.emulate_mouse_from_touch = _saved_emulation

func _notification(what: int) -> void:
	if what==NOTIFICATION_APPLICATION_FOCUS_OUT or what==NOTIFICATION_WM_WINDOW_FOCUS_OUT:
		release_all()

func _layout() -> void:
	if not is_instance_valid(_surface):
		return
	var bounds := _surface.size
	var w := bounds.x
	var h := bounds.y
	# Use logical canvas size. In portrait a larger virtual target compensates
	# for the narrower physical pixel scale of the expanded viewport.
	_unit = clampf(minf(w*.117,h*.161),52.0,130.0)
	var u := _unit
	var inset := u*.23
	var base := h-inset
	var far := w-inset
	var r := u*.43
	_stick_center = Vector2(inset+u*1.19,base-u*1.35)
	_stick_radius = u*.81
	_regions.clear()
	_region(&"pause","Ⅱ",Vector2(far-u*.45,inset+u*.38),u*.36)
	_region(&"atlas","BANKS" if _materials_banks else "MAP",Vector2(far-u*1.34,inset+u*.38),u*.36)
	if _optics.is_valid():
		_region(&"binoculars","OPTICS",Vector2(far-u*2.27,inset+u*.38),u*.37)
	_region(&"field_radio_next","SKIP",Vector2(far-u*3.20,inset+u*.38),u*.37)
	_region(&"close_map","CLOSE",Vector2(far-u*.61,inset+u*.47),u*.45)
	_region(&"sprint","RUN",Vector2(inset+u*.51,base-u*2.75),r)
	_region(&"dash","DASH",Vector2(inset+u*1.51,base-u*2.75),r)
	_region(&"reward_use","GEAR",Vector2(inset+u*.51,base-u*.43),u*.37)
	_region(&"reward_cycle","KIT",Vector2(inset+u*.51,base-u*3.73),u*.37)
	_region(&"cycle_weapon","SWAP",Vector2(w*.50-u*.52,base-u*.43),r)
	_region(&"reload","LOAD",Vector2(w*.50+u*.49,base-u*.43),r)
	_region(&"fire","FIRE",Vector2(far-u*.63,base-u*1.74),u*.59)
	_region(&"aim","AIM",Vector2(far-u*.51,base-u*2.95),r)
	_region(&"melee","MELEE",Vector2(far-u*1.58,base-u*2.80),r)
	_region(&"grenade","NADE",Vector2(far-u*2.54,base-u*2.41),r)
	_region(&"special","SUPER",Vector2(far-u*2.44,base-u*1.40),r)
	_region(&"jump","JUMP",Vector2(far-u*.51,base-u*.51),r)
	_region(&"crouch","SLIDE",Vector2(far-u*1.52,base-u*.51),r)
	_region(&"field_utility","RADIO" if _workshop else "TOOLS",Vector2(far-u*3.48,base-u*1.40),r)
	_region(&"dispatch_relay","USE",Vector2(inset+u*2.46,base-u*.44),u*.36)
	_region(&"cycle_zoom","ZOOM",Vector2(far-u*.49,base-u*3.95),u*.38)
	_surface.queue_redraw()

func _region(key: StringName,label: String,center: Vector2,radius: float) -> void:
	_regions[key] = [center,radius,label]

func _hit(at: Vector2) -> StringName:
	if _map:
		var close: Array = _regions.get(&"close_map",[])
		return &"close_map" if not close.is_empty() and at.distance_to(close[0])<=float(close[1]) else &""
	for key: StringName in _regions:
		if not _region_allowed(key):
			continue
		var item: Array = _regions[key]
		if at.distance_to(item[0])<=float(item[1]):
			return key
	return &""

func _region_allowed(key: StringName) -> bool:
	if pistol_only:
		return key in [&"pause",&"sprint",&"dash",&"reload",&"fire",&"aim",&"jump",&"crouch"]
	if _elevator or key==&"close_map":
		return false
	if key==&"atlas" and _workshop:
		return _materials_banks
	if key==&"field_radio_next":
		return _radio_skip and not _riding
	if key==&"reward_cycle":
		return (_has_kit or _practice_kit) and not _riding
	if key==&"cycle_zoom":
		return _has_scope() and not _riding
	if _riding:
		return key in [&"pause",&"atlas",&"reward_use",&"dispatch_relay",&"sprint"]
	return true

func _has_scope() -> bool:
	return is_instance_valid(_arsenal) and (bool(_arsenal.get("observing")) or (not _workshop and int(_arsenal.get("slot"))==3))

func _input(event: InputEvent) -> void:
	if not (_gameplay or _map):
		return
	if event is InputEventScreenTouch:
		if button_touch(event.index,event.position,event.pressed,event.canceled):
			get_viewport().set_input_as_handled()
	elif event is InputEventScreenDrag:
		if drag_touch(event.index,event.position,event.screen_relative):
			get_viewport().set_input_as_handled()
	elif _map and event is InputEventMouseButton and event.button_index==MOUSE_BUTTON_LEFT and event.pressed:
		# Map mode re-enables touch-generated pointer events for waypoint UI.
		# Intercept the tap at CLOSE before giving other absolute taps to the map.
		if _hit(event.position)==&"close_map":
			get_viewport().set_input_as_handled()
			set_mode(false,false)
			if _atlas.is_valid():
				_atlas.call()

func button_touch(id: int,p: Vector2,down: bool,canceled: bool=false) -> bool:
	if not (_gameplay or _map):
		return false
	if not down or canceled:
		var key: StringName = _captured.get(id,&"")
		if key==&"":
			return false
		_captured.erase(id)
		if key==&"stick":
			_stick_id = -1
			_move_stick(Vector2.ZERO)
		elif key==&"look":
			_look_id = -1
		elif key not in [&"pause",&"atlas",&"close_map",&"cycle_weapon",&"binoculars"] and not _captured.values().has(key):
			_press(key,false)
		_surface.queue_redraw()
		return true
	var key := _hit(p)
	if key==&"close_map":
		# Let the emulated (or external) pointer handle this tap exactly once.
		return false
	if key==&"":
		if not _gameplay:
			return false
		if _stick_id==-1 and p.x<_surface.size.x*.43 and p.y>_surface.size.y*.43:
			_stick_id = id
			_captured[id] = &"stick"
			_move_stick((p-_stick_center)/_stick_radius)
			return true
		if _look_id==-1 and p.x>_surface.size.x*.32:
			_look_id = id
			_captured[id] = &"look"
			return true
		return true
	_captured[id] = key
	match key:
		&"pause":
			if _menu.is_valid():
				_menu.call()
		&"atlas":
			if _atlas.is_valid():
				_atlas.call()
		&"binoculars":
			_optics.call()
		&"cycle_zoom":
			if _optics_zoom.is_valid():
				_optics_zoom.call()
			else:
				_press(key,true)
		&"cycle_weapon":
			var current := int(_arsenal.get("slot")) if is_instance_valid(_arsenal) else _next_slot
			_next_slot = posmod(current+1,SELECT.size())
			_press(SELECT[_next_slot],true)
			_release_on_next_physics(SELECT[_next_slot])
			_surface.queue_redraw()
		_:
			_press(key,true)
			_surface.queue_redraw()
	return true

func drag_touch(id: int,p: Vector2,relative: Vector2) -> bool:
	if not _gameplay:
		return false
	if _captured.get(id,&"")in [&"reward_cycle",&"field_utility"] and _gear_drag.is_valid():
		_gear_drag.call(relative)
		return true
	if id==_stick_id:
		_move_stick((p-_stick_center)/_stick_radius)
		return true
	if id==_look_id and relative.is_finite() and is_instance_valid(_actor) and _actor.get("active"):
		var look := InputEventMouseMotion.new()
		# Do not feed emulated pointer deltas or require pointer capture.
		look.screen_relative = relative.limit_length(110.0)*1.24
		_actor.call("_apply_mouse_motion",look)
	return _captured.has(id)

func _move_stick(stick: Vector2) -> void:
	var magnitude := clampf(stick.length(),0.0,1.0)
	_stick_axis = stick.normalized()*remap(clampf(magnitude,.15,1.0),.15,1.0,0.0,1.0)
	var axes := [-_stick_axis.x,_stick_axis.x,-_stick_axis.y,_stick_axis.y]
	for i in axes.size():
		var strength: float = axes[i]
		var key: StringName = DIRECTIONS[i]
		if strength>0.001 and InputMap.has_action(key):
			_pressed_actions[key] = true
			Input.action_press(key,strength)
		elif _pressed_actions.erase(key):
			Input.action_release(key)
	_surface.queue_redraw()

func _press(key: StringName,down: bool) -> void:
	if not InputMap.has_action(key) or _pressed_actions.has(key)==down:
		return
	if down:
		_pressed_actions[key] = true
	else:
		_pressed_actions.erase(key)
	var action := InputEventAction.new()
	action.action = key
	action.pressed = down
	action.strength = 1.0 if down else 0.0
	Input.parse_input_event(action)
	Input.flush_buffered_events()

func _release_on_next_physics(key: StringName) -> void:
	# physics_frame fires before _physics_process, so hold through one full tick.
	var epoch := _input_epoch
	await get_tree().physics_frame
	await get_tree().physics_frame
	if _input_epoch==epoch:
		_press(key,false)

func _restore_deadzones() -> void:
	for key: StringName in _direction_deadzones:
		if InputMap.has_action(key):
			InputMap.action_set_deadzone(key,_direction_deadzones[key])
	_direction_deadzones.clear()

func release_all() -> void:
	_input_epoch += 1
	for key: StringName in _pressed_actions.keys():
		if key in DIRECTIONS:
			_pressed_actions.erase(key)
			Input.action_release(key)
		else:
			_press(key,false)
	_captured.clear()
	_stick_id = -1
	_look_id = -1
	_stick_axis = Vector2.ZERO
	if is_instance_valid(_surface):
		_surface.queue_redraw()

func paint(surface: Control) -> void:
	if _map:
		_draw_key(surface,&"close_map")
		return
	if not _gameplay:
		return
	surface.draw_circle(_stick_center,_stick_radius,GLASS,true,-1.0,true)
	surface.draw_arc(_stick_center,_stick_radius,0,TAU,36,EDGE,2.0,true)
	surface.draw_circle(_stick_center+_stick_axis*_stick_radius*.63,_unit*.33,
		PRESS if _stick_id!=-1 else Color("#274754d7"),true,-1.0,true)
	for key: StringName in _regions:
		if _region_allowed(key):
			_draw_key(surface,key)

func _draw_key(surface: Control,key: StringName) -> void:
	if not _regions.has(key):
		return
	var item: Array = _regions[key]
	var center: Vector2 = item[0]
	var radius: float = item[1]
	var label: String = "OFF" if key==&"reward_use" and _riding else ("BOOST" if key==&"sprint" and _riding else item[2])
	var marked := _captured.values().has(key)
	var accent := AMBER if key==&"fire" or key==&"grenade" else MINT
	surface.draw_circle(center,radius,PRESS if marked else GLASS,true,-1.0,true)
	surface.draw_arc(center,radius,0,TAU,30,accent if marked or key==&"fire" else EDGE,2.2,true)
	var font := ThemeDB.fallback_font
	var size := maxi(12,roundi(radius*.41))
	var width := font.get_string_size(label,HORIZONTAL_ALIGNMENT_LEFT,-1,size).x
	surface.draw_string(font,center+Vector2(-width*.5,size*.34),label,HORIZONTAL_ALIGNMENT_LEFT,-1,size,WHITE)
