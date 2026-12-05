extends SceneTree

const Preferences := preload("res://scripts/windows_display_preferences.gd")
var failures := 0

func _initialize() -> void:
	call_deferred("_run")

func _expect(ok: bool,note: String) -> void:
	if not ok:
		failures += 1
		printerr("WINDOWS DISPLAY PREFERENCES FAIL: ",note)

func _run() -> void:
	var path := "user://display-qa-%d.cfg"%OS.get_process_id()
	var size := Vector2i(1113,615)
	var state := {"mode":&"fullscreen","window_size":size,
		"window_position":Vector2i(-1170,90),"monitor":Vector2i(-720,500)}
	_expect(not Preferences.supported(),"a headless update helper won't touch real display settings")
	_expect(Preferences.read(path).is_empty(),"a new install keeps the default window")
	_expect(Preferences.write(path,state) and Preferences.read(path)==state,
		"first cold start can recover fullscreen, previous client size, and the negative-coordinate screen")
	for mode: StringName in [&"maximized",&"exclusive_fullscreen",&"windowed",&"fullscreen"]:
		state.mode = mode
		_expect(Preferences.write(path,state) and Preferences.read(path)==state,
			"atomic replacement round-trips "+String(mode)+" without changing last windowed dimensions")
	var left := Rect2i(-1920,0,1920,1040)
	var main := Rect2i(0,0,1920,1040)
	var current: Array[Rect2i] = [main,left]
	var plan := Preferences.placement(state,current,0)
	_expect(plan.screen==1 and plan.rect==Rect2i(state.window_position,size),
		"same connected monitor preserves exact size, aspect and position")
	var reduced: Array[Rect2i] = [Rect2i(0,0,800,640)]
	var fallback := Preferences.placement(state,reduced,0)
	var rect: Rect2i = fallback.rect
	_expect(fallback.screen==0 and reduced[0].encloses(rect) and rect.size.x==800
		and absf(float(rect.size.x)/rect.size.y-float(size.x)/size.y)<.005,
		"missing old monitor recovers in visible space without stretching the saved aspect")
	var missing: Array[Rect2i] = []
	_expect(Preferences.placement(state,missing,0).is_empty(),"unavailable display leaves OS window unchanged")
	var windowed := Preferences.normalize({"mode":"windowed","window_position":Vector2(-3.0,6.0),"window_size":Vector2i(-10,0)})
	_expect(windowed.window_position==Preferences.NO_POSITION and windowed.window_size==Vector2i.ZERO,
		"invalid partial geometry retains the default size and location")
	_expect(not Preferences.write(path,{"mode":&"minimized"}) and Preferences.read(path)==state,
		"quitting while minimized retains the previous visible mode")
	var cfg := ConfigFile.new()
	cfg.set_value("display","mode","invalid")
	_expect(cfg.save(path)==OK and Preferences.read(path).is_empty(),"bad config does not force broken placement")
	DirAccess.remove_absolute(ProjectSettings.globalize_path(path))
	if failures==0:
		print("CRACKSHOT WINDOWS DISPLAY PREFERENCES PASS")
	quit(int(failures>0))
