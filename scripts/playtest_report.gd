extends RefCounted
## A private, opt-in in-memory ring. Only Export writes a report.
const WINDOW_MS := 35000
const SAMPLE_MS := 200
const MAX_SAMPLES := 176
const MAX_IMPORTANT := 12
const IMPORTANT_DEBOUNCE_MS := 450
const MAX_JPEG_BYTES := 350000
const FOLDER := "user://playtest_reports"
var enabled := false
var _next_sample := 0
var _last_frame := -1
var _peak_frame_ms := 0
var _samples: Array[Dictionary] = []
var _important: Array[int] = []
var _view := PackedByteArray()
var _view_time := -1

func set_enabled(value: bool) -> void:
	enabled = value
	if not enabled:
		_samples.clear()
		_important.clear()
		_view.clear()
		_view_time = -1
	inactive()
	_next_sample = 0

func inactive() -> void:
	# Do not count time in pause / window-focus loss as a frame stall.
	_last_frame = -1
	_peak_frame_ms = 0

func _v(vec: Vector3) -> Array:
	return [snappedf(vec.x,.01),snappedf(vec.y,.01),snappedf(vec.z,.01)] if vec.is_finite() else []

func tick(actor: CharacterBody3D, zone: String, ms: int, fps: int) -> void:
	if not enabled:
		return
	if _last_frame>=0:
		_peak_frame_ms = maxi(_peak_frame_ms,ms-_last_frame)
	_last_frame = ms
	if ms < _next_sample:
		return
	_next_sample = ms + SAMPLE_MS
	while not _samples.is_empty() and (_samples.size()>=MAX_SAMPLES or _samples[0].ms<ms-WINDOW_MS):
		_samples.pop_front()
	var contact: Array[Dictionary] = []
	for i in mini(actor.get_slide_collision_count(),4):
		var hit := actor.get_slide_collision(i)
		var body := hit.get_collider() as Node
		if not is_instance_valid(body):
			continue
		contact.append({"body":str(body.name).left(80),"at_m":_v(hit.get_position()),"normal":_v(hit.get_normal())})
	var bike: bool = actor.get(&"motorcycle_active")
	var speed := Vector2(actor.velocity.x,actor.velocity.z).length()
	_samples.append({
		"ms":ms,"zone":zone,"position_m":_v(actor.global_position),"velocity_mps":_v(actor.velocity),
		"speed_mph":snappedf(speed*2.236936,.1),"heading_deg":snappedf(rad_to_deg(actor.global_basis.get_euler().y),.1),
		"movement":str(actor.get(&"movement_state")),"bike":bike,"grounded":actor.is_on_floor(),
		"input_side":Input.get_axis(&"move_left",&"move_right"),
		"input_forward":Input.get_axis(&"move_back",&"move_forward"),
		"fps":fps,"largest_frame_ms":_peak_frame_ms,"contacts":contact})
	_peak_frame_ms = 0

func mark_important(actor: CharacterBody3D,zone: String,ms: int,fps: int) -> bool:
	if not enabled or (not _important.is_empty() and ms-_important.back()<IMPORTANT_DEBOUNCE_MS):
		return false
	if not _samples.is_empty() and ms<_samples.back().ms:
		return false
	if _samples.is_empty() or ms>_samples.back().ms:
		_next_sample = ms
		tick(actor,zone,ms,fps)
	while not _important.is_empty() and (_important.size()>=MAX_IMPORTANT or _important[0]<ms-WINDOW_MS):
		_important.pop_front()
	_important.append(ms)
	return true

func capture(viewport: Viewport, ms: int) -> void:
	if not enabled or _samples.is_empty() or DisplayServer.get_name()=="headless":
		return
	var texture := viewport.get_texture()
	if not is_instance_valid(texture):
		return
	store_image(texture.get_image(),ms)

func store_image(frame: Image, ms: int) -> void:
	if not enabled or frame==null or frame.is_empty():
		return
	var factor := minf(1.0,720.0/float(maxi(frame.get_width(),frame.get_height())))
	if factor<1.0:
		frame.resize(maxi(1,roundi(frame.get_width()*factor)),maxi(1,roundi(frame.get_height()*factor)),Image.INTERPOLATE_BILINEAR)
	var jpeg := frame.save_jpg_to_buffer(.68)
	if not jpeg.is_empty() and jpeg.size()<=MAX_JPEG_BYTES:
		_view = jpeg
		_view_time = ms

func has_recording() -> bool:
	return enabled and not _samples.is_empty()

func contents(version: String, note: String = "") -> PackedByteArray:
	if not has_recording():
		return PackedByteArray()
	var reference: int = int(_samples.back().ms)
	var timeline: Array[Dictionary] = []
	for item in _samples:
		var entry := item.duplicate()
		entry["seconds_before_end"] = (reference-int(entry.ms))/1000.0
		entry.erase("ms")
		timeline.append(entry)
	var report := {"format":"crackshot-playtest-v1","version":version,
		"platform":"Web" if OS.has_feature("web") else OS.get_name(),"note":note.left(300),
		"units":"Game coordinates in meters; facing in degrees; sampled active play only.",
		"timeline":timeline}
	var points: Array[float] = []
	for ms in _important:
		if ms>=int(_samples.front().ms) and ms<=reference:
			points.append((reference-ms)/1000.0)
	if not points.is_empty():
		report["important"] = points
	if not _view.is_empty() and _view_time>=reference-WINDOW_MS:
		report["frame"] = {"mime":"image/jpeg","encoding":"base64",
			"seconds_relative_to_end":(_view_time-reference)/1000.0,"data":Marshalls.raw_to_base64(_view)}
	return JSON.stringify(report,"  ").to_utf8_buffer()

func export_file(version: String, note: String = "", directory: String = FOLDER) -> Dictionary:
	var data := contents(version,note)
	if data.is_empty():
		return {}
	var stamp := Time.get_datetime_string_from_system(true).replace(":","-")
	var filename := "Crackshot-playtest-"+stamp+"-"+str(Time.get_ticks_msec())+".json"
	if OS.has_feature("web"):
		JavaScriptBridge.download_buffer(data,filename,"application/json")
		return {"name":filename,"folder":""}
	var folder := ProjectSettings.globalize_path(directory)
	if DirAccess.make_dir_recursive_absolute(folder)!=OK:
		return {}
	var file := FileAccess.open(folder.path_join(filename),FileAccess.WRITE)
	if file==null:
		return {}
	var saved := file.store_buffer(data)
	file.flush()
	saved = saved and file.get_error()==OK
	file.close()
	return {"name":filename,"folder":folder} if saved else {}
