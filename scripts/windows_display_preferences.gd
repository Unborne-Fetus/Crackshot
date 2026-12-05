extends Node
## The portable EXE can change paths during an update; Godot's user:// stays
## tied to the project name. Keep display data separate from campaign saves.
const PATH := "user://windows_display.cfg"
const MODES := [&"windowed",&"maximized",&"fullscreen",&"exclusive_fullscreen"]
const NO_POSITION := Vector2i(0x7fffffff,0x7fffffff)

var _window: Window
var _timer: Timer
var _last: Dictionary = {}
var _windowed_size := Vector2i.ZERO
var _windowed_position := NO_POSITION

static func supported() -> bool:
	return OS.has_feature("windows") and not OS.has_feature("web") and not OS.has_feature("editor") and DisplayServer.get_name()!="headless"

func bind(window: Window) -> void:
	_window = window
	process_mode = Node.PROCESS_MODE_ALWAYS
	_last = read(PATH)
	_windowed_size = _last.get("window_size",Vector2i.ZERO)
	_windowed_position = _last.get("window_position",NO_POSITION)
	## A fresh normal launch starts windowed. If the engine already opened the
	## user in a different mode (e.g. --fullscreen), honor that launch.
	if not _last.is_empty() and _window.mode==Window.MODE_WINDOWED:
		_restore(_last)
	_window.close_requested.connect(persist)
	_window.focus_exited.connect(persist)
	_timer = Timer.new()
	_timer.wait_time = .70
	_timer.ignore_time_scale = true
	_timer.timeout.connect(persist)
	add_child(_timer)
	_timer.start()

static func _mode_for(actual: Window.Mode) -> StringName:
	match actual:
		Window.MODE_WINDOWED: return &"windowed"
		Window.MODE_MAXIMIZED: return &"maximized"
		Window.MODE_FULLSCREEN: return &"fullscreen"
		Window.MODE_EXCLUSIVE_FULLSCREEN: return &"exclusive_fullscreen"
	return &""

static func _native_mode(value: StringName) -> Window.Mode:
	match value:
		&"maximized": return Window.MODE_MAXIMIZED
		&"fullscreen": return Window.MODE_FULLSCREEN
		&"exclusive_fullscreen": return Window.MODE_EXCLUSIVE_FULLSCREEN
	return Window.MODE_WINDOWED

func persist() -> void:
	if not is_instance_valid(_window) or not _window.visible:
		return
	var mode := _mode_for(_window.mode)
	# Minimized is a temporary taskbar state. Do not reopen invisible.
	if mode==&"":
		return
	var screen := _window.current_screen
	if screen<0 or screen>=DisplayServer.get_screen_count():
		return
	if mode==&"windowed":
		_windowed_size = _window.size
		_windowed_position = _window.position
	var monitor := DisplayServer.screen_get_usable_rect(screen)
	if not monitor.has_area():
		return
	var next := {"mode":mode,"window_size":_windowed_size,"window_position":_windowed_position,
			"monitor":monitor.get_center()}
	if next!=_last and write(PATH,next):
		_last = next

func _restore(state: Dictionary) -> void:
	var rects: Array[Rect2i] = []
	for screen in DisplayServer.get_screen_count():
		rects.append(DisplayServer.screen_get_usable_rect(screen))
	var choice := placement(state,rects,_window.current_screen)
	if choice.is_empty():
		return
	var mode := _native_mode(state.mode)
	# Set normal geometry first, so going back to windowed after loading a
	# fullscreen preference restores the remembered shape rather than the desktop.
	if _window.mode!=Window.MODE_WINDOWED:
		_window.mode = Window.MODE_WINDOWED
	_window.current_screen = choice.screen
	if choice.has("rect"):
		var rect: Rect2i = choice.rect
		_window.size = rect.size
		_window.position = rect.position
	_window.mode = mode

static func _size(value: Variant) -> Vector2i:
	if value is Vector2i and value.x>=64 and value.y>=64 and value.x<=32768 and value.y<=32768:
		return value
	return Vector2i.ZERO

static func _position(value: Variant) -> Vector2i:
	if value is Vector2i and absi(value.x)<=262144 and absi(value.y)<=262144:
		return value
	return NO_POSITION

static func normalize(raw: Dictionary) -> Dictionary:
	var mode: Variant = raw.get("mode")
	if not (mode is StringName or mode is String) or StringName(mode) not in MODES:
		return {}
	return {"mode":StringName(mode),"window_size":_size(raw.get("window_size")),
		"window_position":_position(raw.get("window_position")),"monitor":_position(raw.get("monitor"))}

static func read(path: String) -> Dictionary:
	var cfg := ConfigFile.new()
	if cfg.load(path)!=OK:
		return {}
	var state: Dictionary = {}
	for key in ["mode","window_size","window_position","monitor"]:
		if cfg.has_section_key("display",key):
			state[key] = cfg.get_value("display",key)
	return normalize(state)

static func write(path: String,state: Dictionary) -> bool:
	var values := normalize(state)
	if values.is_empty():
		return false
	var cfg := ConfigFile.new()
	for key: String in values:
		cfg.set_value("display",key,values[key])
	var absolute := ProjectSettings.globalize_path(path)
	var pending := absolute+".pending-"+str(OS.get_process_id())
	if cfg.save(pending)!=OK:
		return false
	if DirAccess.rename_absolute(pending,absolute)!=OK:
		DirAccess.remove_absolute(pending)
		return false
	return true

static func placement(state: Dictionary,screens: Array[Rect2i],initial_screen: int) -> Dictionary:
	var hint: Vector2i = state.monitor
	var pos: Vector2i = state.window_position
	var size: Vector2i = state.window_size
	if hint==NO_POSITION and pos!=NO_POSITION:
		hint = pos+size/2
	var screen := -1
	for i in screens.size():
		if not screens[i].has_area():
			continue
		if hint!=NO_POSITION and screens[i].has_point(hint):
			screen = i
			break
		# A removed display falls back to the OS's choice, never stale coordinates.
		if screen<0 or i==initial_screen:
			screen = i
	if screen<0:
		return {}
	var result := {"screen":screen}
	if size==Vector2i.ZERO:
		return result
	var available := screens[screen]
	var fit := minf(1.0,minf(float(available.size.x)/size.x,float(available.size.y)/size.y))
	var fitted := Vector2i(Vector2(size)*fit).clamp(Vector2i.ONE,available.size)
	if pos==NO_POSITION or not available.has_point(pos):
		pos = available.position+(available.size-fitted)/2
	else:
		pos = pos.clamp(available.position,available.end-fitted)
	result["rect"] = Rect2i(pos,fitted)
	return result
