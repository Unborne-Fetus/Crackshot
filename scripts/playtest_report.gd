extends RefCounted
## A private, opt-in in-memory ring. Only Export writes a report.
const WINDOW_MS := 35000
const SAMPLE_MS := 200
const MAX_SAMPLES := 176
const MAX_IMPORTANT := 12
const IMPORTANT_DEBOUNCE_MS := 450
const IMPORTANT_DESCRIPTION_LIMIT := 16 * 1024
const IMPORTANT_DESCRIPTION_WORDS := 1000
const DESCRIPTION_WORD_PATTERN := "[\\p{L}\\p{N}][\\p{L}\\p{N}\\p{M}]*(?:['’][\\p{L}\\p{N}][\\p{L}\\p{N}\\p{M}]*)*"
var _description_words := RegEx.create_from_string(DESCRIPTION_WORD_PATTERN)
const MAX_JPEG_BYTES := 350000
const TITLE_MAX_JPEG_BYTES := 36000
const TITLE_MAX_EDGE := 480
const FOLDER := "user://playtest_reports"
var enabled := false
var _next_sample := 0
var _last_frame := -1
var _peak_frame_ms := 0
var _samples: Array[Dictionary] = []
var _important: Array[int] = []
var _important_notes: Dictionary[int,String] = {}
var _view := PackedByteArray()
var _view_time := -1
var _pending_sample: Dictionary = {}
var _pending_view := PackedByteArray()

func set_enabled(value: bool) -> void:
	enabled = value
	if not enabled:
		_samples.clear()
		_important.clear()
		_important_notes.clear()
		_view.clear()
		_view_time = -1
		_pending_sample.clear()
		_pending_view.clear()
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
	_samples.append(_snapshot(actor,zone,ms,fps))
	_peak_frame_ms = 0

func _snapshot(actor: CharacterBody3D,zone: String,ms: int,fps: int) -> Dictionary:
	# The model gallery has no gameplay actor; do not report the parked
	# campaign player's position or input from behind this isolated view.
	if actor==null:
		return {"ms":ms,"zone":zone,"position_m":_v(Vector3.ZERO),"velocity_mps":_v(Vector3.ZERO),
			"speed_mph":0.0,"heading_deg":0.0,"movement":"INSPECT","bike":false,"grounded":false,
			"input_side":0.0,"input_forward":0.0,"fps":fps,"largest_frame_ms":_peak_frame_ms,"contacts":[]}
	var contact: Array[Dictionary] = []
	for i in mini(actor.get_slide_collision_count(),4):
		var hit := actor.get_slide_collision(i)
		var body := hit.get_collider() as Node
		if not is_instance_valid(body):
			continue
		contact.append({"body":str(body.name).left(80),"at_m":_v(hit.get_position()),"normal":_v(hit.get_normal())})
	var bike: bool = actor.get(&"motorcycle_active")
	var speed := Vector2(actor.velocity.x,actor.velocity.z).length()
	return {"ms":ms,"zone":zone,"position_m":_v(actor.global_position),"velocity_mps":_v(actor.velocity),
		"speed_mph":snappedf(speed*2.236936,.1),"heading_deg":snappedf(rad_to_deg(actor.global_basis.get_euler().y),.1),
		"movement":str(actor.get(&"movement_state")),"bike":bike,"grounded":actor.is_on_floor(),
		"input_side":Input.get_axis(&"move_left",&"move_right"),
		"input_forward":Input.get_axis(&"move_back",&"move_forward"),
		"fps":fps,"largest_frame_ms":_peak_frame_ms,"contacts":contact}

func _can_mark(ms: int) -> bool:
	return enabled and _pending_sample.is_empty() and (_important.is_empty() or ms-_important.back()>=IMPORTANT_DEBOUNCE_MS) \
		and (_samples.is_empty() or ms>=_samples.back().ms)

func _add_important(ms: int) -> void:
	while not _important.is_empty() and (_important.size()>=MAX_IMPORTANT or _important[0]<ms-WINDOW_MS):
		_important_notes.erase(_important.pop_front())
	_important.append(ms)

func mark_important(actor: CharacterBody3D,zone: String,ms: int,fps: int) -> bool:
	if not _can_mark(ms):
		return false
	if _samples.is_empty() or ms>_samples.back().ms:
		_next_sample = ms
		tick(actor,zone,ms,fps)
	_add_important(ms)
	return true

func begin_important(actor: CharacterBody3D,zone: String,ms: int,fps: int) -> bool:
	if not _can_mark(ms):
		return false
	# A draft owns its sample/still outside the rings. Cancel can't evict
	# another accepted bookmark, sample or still, even at full capacity.
	_pending_sample = _snapshot(actor,zone,ms,fps)
	return true

func pending_important(ms: int) -> bool:
	return not _pending_sample.is_empty() and _pending_sample.ms==ms

func cancel_important(ms: int) -> bool:
	if not pending_important(ms):
		return false
	_pending_sample = {}
	_pending_view.clear()
	return true

func commit_important(ms: int) -> bool:
	if not pending_important(ms):
		return false
	var reference := ms if _samples.is_empty() else maxi(ms,int(_samples.back().ms))
	if ms<reference-WINDOW_MS:
		cancel_important(ms)
		return false
	var index := _samples.size()
	while index>0 and _samples[index-1].ms>ms:
		index-=1
	if index==0 or _samples[index-1].ms!=ms:
		_samples.insert(index,_pending_sample)
	while _samples.size()>MAX_SAMPLES or _samples[0].ms<reference-WINDOW_MS:
		_samples.pop_front()
	if int(_samples[0].ms)>ms:
		cancel_important(ms)
		return false
	if not _pending_view.is_empty() and _view_time<=ms:
		_view = _pending_view
		_view_time = ms
	_add_important(ms)
	cancel_important(ms)
	return true

func description_word_count(value: String) -> int:
	return _description_words.search_all(value).size()

func description_error(value: String, word_limit: int = IMPORTANT_DESCRIPTION_WORDS, byte_limit: int = IMPORTANT_DESCRIPTION_LIMIT) -> String:
	if value.to_utf8_buffer().size()>byte_limit:
		return "Description exceeds %d UTF-8 bytes." % byte_limit
	if description_word_count(value)>word_limit:
		return "Description exceeds %d words." % word_limit
	return ""

func describe_important(ms: int, description: String, byte_limit: int = IMPORTANT_DESCRIPTION_LIMIT, word_limit: int = IMPORTANT_DESCRIPTION_WORDS) -> bool:
	if not enabled or not _important.has(ms) or not description_error(description,word_limit,byte_limit).is_empty():
		return false
	var clean := ""
	for i in description.length():
		var ch := description.unicode_at(i)
		if ch>=32 and not (ch>=127 and ch<=159):
			clean += description[i]
	clean = clean.strip_edges()
	if clean.is_empty():
		return false
	_important_notes[ms] = clean
	return true

# Time paused in the description editor is not active play. Keep the manual
# rolling window and this marker intact even if composing takes over 35 s.
func skip_editor_time(elapsed: int) -> void:
	if elapsed<=0:
		return
	for sample in _samples:
		sample.ms = int(sample.ms)+elapsed
	var shifted: Dictionary[int,String] = {}
	for i in _important.size():
		var original := _important[i]
		_important[i] += elapsed
		if _important_notes.has(original):
			shifted[_important[i]] = _important_notes[original]
	_important_notes = shifted
	if _view_time>=0:
		_view_time += elapsed
	_next_sample += elapsed
	inactive()

func capture(viewport: Viewport, ms: int, pending := false) -> void:
	if not enabled or (_samples.is_empty() and not pending_important(ms)) or DisplayServer.get_name()=="headless":
		return
	var texture := viewport.get_texture()
	if not is_instance_valid(texture):
		return
	store_image(texture.get_image(),ms,pending)

func store_image(frame: Image, ms: int, pending := false) -> void:
	if not enabled or frame==null or frame.is_empty() or (pending and not pending_important(ms)):
		return
	var jpeg := _encode_bounded_jpeg(frame,720,MAX_JPEG_BYTES,.68)
	if not jpeg.is_empty():
		if pending:
			_pending_view = jpeg
		else:
			_view = jpeg
			_view_time = ms

static func _encode_bounded_jpeg(frame: Image, edge: int, maximum_bytes: int, quality: float) -> PackedByteArray:
	if frame==null or frame.is_empty():
		return PackedByteArray()
	var factor := minf(1.0,float(edge)/float(maxi(frame.get_width(),frame.get_height())))
	if factor<1.0:
		frame.resize(maxi(1,roundi(frame.get_width()*factor)),maxi(1,roundi(frame.get_height()*factor)),Image.INTERPOLATE_BILINEAR)
	var jpeg := frame.save_jpg_to_buffer(quality)
	return jpeg if jpeg.size()<=maximum_bytes else PackedByteArray()

## Call once while the title is visible, never from the passive recorder.
## A ViewportTexture is the game's own framebuffer, not a display capture.
static func capture_title_screenshot(viewport: Viewport) -> PackedByteArray:
	if DisplayServer.get_name()=="headless" or not is_instance_valid(viewport):
		return PackedByteArray()
	var texture := viewport.get_texture()
	if not is_instance_valid(texture):
		return PackedByteArray()
	return encode_title_screenshot(texture.get_image())

static func encode_title_screenshot(frame: Image) -> PackedByteArray:
	var jpeg := _encode_bounded_jpeg(frame,TITLE_MAX_EDGE,TITLE_MAX_JPEG_BYTES,.69)
	if jpeg.is_empty():
		jpeg = _encode_bounded_jpeg(frame,TITLE_MAX_EDGE,TITLE_MAX_JPEG_BYTES,.53)
	if jpeg.is_empty():
		jpeg = _encode_bounded_jpeg(frame,360,TITLE_MAX_JPEG_BYTES,.44)
	return jpeg

static func title_report_frame(screenshot: PackedByteArray) -> Dictionary:
	if screenshot.size()<4 or screenshot.size()>TITLE_MAX_JPEG_BYTES \
		or screenshot[0]!=0xff or screenshot[1]!=0xd8:
		return {}
	return {"mime":"image/jpeg","encoding":"base64","seconds_relative_to_end":0.0,
		"data":Marshalls.raw_to_base64(screenshot)}

func has_recording() -> bool:
	return enabled and not _samples.is_empty()

func contents(version: String, note: String = "", end_ms: int = -1) -> PackedByteArray:
	if not has_recording():
		return PackedByteArray()
	var reference := maxi(end_ms,int(_samples.back().ms))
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
	var descriptions: Array[Dictionary] = []
	for ms in _important:
		if ms>=int(_samples.front().ms) and ms<=reference:
			var offset := (reference-ms)/1000.0
			points.append(offset)
			if _important_notes.has(ms):
				descriptions.append({"seconds_before_end":offset,"description":_important_notes[ms]})
	if not points.is_empty():
		report["important"] = points
	if not descriptions.is_empty():
		report["important_notes"] = descriptions
	if not _view.is_empty() and _view_time>=reference-WINDOW_MS:
		report["frame"] = {"mime":"image/jpeg","encoding":"base64",
			"seconds_relative_to_end":(_view_time-reference)/1000.0,"data":Marshalls.raw_to_base64(_view)}
	return JSON.stringify(report,"  ").to_utf8_buffer()

static func title_report(version: String, description: String, screenshot: PackedByteArray = PackedByteArray(),
		context: String = "Title Screen") -> Dictionary:
	var report := {"format":"crackshot-playtest-v1","version":version,
		"platform":"Web" if OS.has_feature("web") else OS.get_name(),
		"note":description.left(300),"source":"title_screen" if context=="Title Screen" else "game_screen",
		"units":snapshot_report_units(context),
		"timeline":[{"zone":context.left(80),"seconds_before_end":0.0}],
		"important":[0.0],"important_notes":[{"seconds_before_end":0.0,"description":description}]}
	var frame := title_report_frame(screenshot)
	if not frame.is_empty():
		report["frame"] = frame
	return report

static func snapshot_report_units(context: String) -> String:
	return "Title-screen report; no gameplay was recorded." if context=="Title Screen" else "Game-screen report; no gameplay timeline was recorded."

func export_file(version: String, note: String = "", directory: String = FOLDER) -> Dictionary:
	return _export_data(contents(version,note),directory)

static func export_title_report(version: String, description: String, directory: String = FOLDER,
		screenshot: PackedByteArray = PackedByteArray(), context: String = "Title Screen") -> Dictionary:
	return _export_data(JSON.stringify(title_report(version,description,screenshot,context),"  ").to_utf8_buffer(),directory)

static func _export_data(data: PackedByteArray, directory: String) -> Dictionary:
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
