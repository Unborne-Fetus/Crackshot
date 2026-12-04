extends Node
## Opt-in gameplay diagnostics. Uses an isolated local spool and a single
## HTTPS upload request; the running game never waits for the network.
const Reporter = preload("res://scripts/playtest_report.gd")
const CHUNK_MS := 30000
const FRAME_INTERVAL_MS := 5000
const MAX_FRAME_BYTES := 36000
const MAX_FRAMES := 6
const MAX_MARKER_FRAMES := 3
const MAX_CHUNK_BYTES := 512 * 1024
const MAX_SPOOL_BYTES := 8 * 1024 * 1024
const MAX_SPOOL_FILES := 16
const RESPONSE_LIMIT := 4096
const SPOOL := "user://playtest_stream"

var spool_directory := SPOOL
var version := ""
var enabled := false
var _endpoint := ""
var _token := ""
var _scope := ""
var _frames: Array[Dictionary] = []
var _report := Reporter.new()
var _request: HTTPRequest
var _start := -1
var _last_ms := -1
var _next_frame := 0
var _held := PackedByteArray()
var _held_name := ""
var _inflight_path := ""
var _inflight_id := ""
var _inflight_digest := ""
var _retry_after := 0
var _retry_delay := 2000
var _blocked := false
var _next_capacity_probe := 0
var _next_scan := 0
var _marker_draft := false

func _ready() -> void:
	_request = HTTPRequest.new()
	_request.use_threads = not OS.has_feature("web")
	_request.accept_gzip = false
	_request.body_size_limit = RESPONSE_LIMIT
	_request.max_redirects = 0
	_request.timeout = 15.0
	add_child(_request)
	_request.request_completed.connect(_finish_request)

static func _safe_token(value: String) -> bool:
	if value.length()<24 or value.length()>192:
		return false
	for c: String in value:
		if not c in "ABCDEFGHIJKLMNOPQRSTUVWXYZabcdefghijklmnopqrstuvwxyz0123456789-._~":
			return false
	return true

static func _safe_endpoint(value: String) -> bool:
	if not value.begins_with("https://") or value.length()>512 or value.contains("@") or value.contains("#") or value.contains("?") or value.contains("\\"):
		return false
	var slash := value.find("/",8)
	if slash<0 or slash==value.length()-1:
		return false
	var host := value.substr(8,slash-8)
	if not host.contains(".") or host.begins_with(".") or host.ends_with(".") or host.contains(".."):
		return false
	for c: String in host:
		if not c in "ABCDEFGHIJKLMNOPQRSTUVWXYZabcdefghijklmnopqrstuvwxyz0123456789-.":
			return false
	for i in range(slash,value.length()):
		if not value[i] in "ABCDEFGHIJKLMNOPQRSTUVWXYZabcdefghijklmnopqrstuvwxyz0123456789-._~/":
			return false
	return not value.substr(slash).contains("/../") and not value.ends_with("/..")

func current_pairing_token(endpoint: String) -> String:
	return _token if enabled and endpoint==_endpoint else ""

## No writer is contacted until the user turns reporting on and pairs a URL.
## Either both pairing fields are set or both are empty (local-only queue).
func configure(value: bool, endpoint: String, token: String) -> bool:
	endpoint = endpoint.strip_edges()
	token = token.strip_edges()
	if value and (not endpoint.is_empty() or not token.is_empty()) and (not _safe_endpoint(endpoint) or not _safe_token(token)):
		return false
	if value and OS.has_feature("web"):
		# The EXE is the continuous capture target. The independent browser
		# Playtest Report still supports manual download.
		return false
	if value==enabled and (not enabled or (endpoint==_endpoint and token==_token)):
		return true
	_marker_draft = false
	if enabled:
		inactive()
	if is_instance_valid(_request) and not _inflight_path.is_empty():
		_request.cancel_request()
		_forget_request()
	enabled = value
	_endpoint = endpoint if value else ""
	_token = token if value else ""
	_scope = (endpoint+"|"+token).sha256_text().left(16) if value and not endpoint.is_empty() else "local"
	_retry_after = 0
	_retry_delay = 2000
	_next_scan = 0
	_next_capacity_probe = 0
	_report.set_enabled(value)
	_blocked = not _held.is_empty()
	return true

func _begin_recording(ms: int) -> bool:
	if not enabled or not _held.is_empty():
		return false
	if _start<0:
		if ms<_next_capacity_probe:
			return false
		if not _has_capacity(MAX_CHUNK_BYTES):
			_blocked = true
			_next_capacity_probe = ms+1000
			return false
		_blocked = false
		_start = ms
		_next_frame = ms + FRAME_INTERVAL_MS
	return true

func mark_important(actor: CharacterBody3D,zone: String,ms: int,fps: int,viewport: Viewport=null) -> bool:
	if not _begin_recording(ms) or not _report.mark_important(actor,zone,ms,fps):
		return false
	_last_ms = ms
	# Save the last drawn gameplay frame, before the bookmark toast or
	# hold-to-describe editor changes the viewport. No extra display capture.
	if DisplayServer.get_name()!="headless" and is_instance_valid(viewport):
		var texture := viewport.get_texture()
		if is_instance_valid(texture):
			store_image(texture.get_image(),ms,true)
	return true

func hold_marker_draft(value: bool) -> void:
	_marker_draft = value

func describe_important(ms: int, description: String) -> bool:
	return _report.describe_important(ms,description)

func tick(actor: CharacterBody3D, zone: String, ms: int, fps: int, viewport: Viewport) -> void:
	# A frame gap that spans the boundary still belongs to this chunk.
	if not _begin_recording(ms):
		return
	_last_ms = ms
	_report.tick(actor,zone,ms,fps)
	if ms>=_next_frame and _frames.size()<MAX_FRAMES and DisplayServer.get_name()!="headless" and is_instance_valid(viewport):
		_next_frame = ms + FRAME_INTERVAL_MS
		var texture := viewport.get_texture()
		if is_instance_valid(texture):
			store_image(texture.get_image(),ms)
	if ms-_start>=CHUNK_MS and not _marker_draft:
		_seal()

func store_image(frame: Image, ms: int, marked := false) -> void:
	if not enabled or _start<0 or frame==null or frame.is_empty() or (not marked and _frames.size()>=MAX_FRAMES):
		return
	var factor := minf(1.0,480.0/float(maxi(frame.get_width(),frame.get_height())))
	if factor<1.0:
		frame.resize(maxi(1,roundi(frame.get_width()*factor)),maxi(1,roundi(frame.get_height()*factor)),Image.INTERPOLATE_BILINEAR)
	var jpg := frame.save_jpg_to_buffer(.54)
	if marked and jpg.size()>MAX_FRAME_BYTES:
		# Prioritize legibility of an exact frame over dropping it entirely.
		jpg = frame.save_jpg_to_buffer(.39)
		if jpg.size()>MAX_FRAME_BYTES:
			frame.resize(maxi(1,roundi(frame.get_width()*.75)),maxi(1,roundi(frame.get_height()*.75)),Image.INTERPOLATE_BILINEAR)
			jpg = frame.save_jpg_to_buffer(.38)
		if jpg.size()>MAX_FRAME_BYTES:
			frame.resize(maxi(1,roundi(frame.get_width()*.64)),maxi(1,roundi(frame.get_height()*.64)),Image.INTERPOLATE_BILINEAR)
			jpg = frame.save_jpg_to_buffer(.35)
	if jpg.is_empty() or jpg.size()>MAX_FRAME_BYTES:
		return
	if marked:
		var oldest_marker := -1
		var marker_count := 0
		var nearest_regular := -1
		var nearest_gap := 2147483647
		for i in _frames.size():
			if _frames[i].marked:
				marker_count += 1
				if oldest_marker<0:
					oldest_marker = i
			else:
				var gap := absi(ms-int(_frames[i].ms))
				if gap<nearest_gap:
					nearest_regular = i
					nearest_gap = gap
		if marker_count>=MAX_MARKER_FRAMES:
			_frames.remove_at(oldest_marker)
		elif _frames.size()>=MAX_FRAMES:
			_frames.remove_at(nearest_regular)
	_frames.append({"mime":"image/jpeg","encoding":"base64","ms":ms,"marked":marked,"data":Marshalls.raw_to_base64(jpg)})

func inactive() -> void:
	if enabled and _start>=0 and not _marker_draft:
		_seal()
	_report.inactive()

func _exit_tree() -> void:
	_marker_draft = false
	inactive()

func _seal() -> void:
	if not _held.is_empty() or not _report.has_recording():
		return
	var id := Crypto.new().generate_random_bytes(16).hex_encode()
	if not _hex(id,32):
		_blocked = true
		return
	# All offsets use the same end of the active chunk. The last
	# 200 ms movement sample can predate the last rendered frame.
	var data: Dictionary = JSON.parse_string(_report.contents(version,"",_last_ms).get_string_from_utf8())
	data["format"] = "crackshot-playtest-stream-v1"
	data["id"] = id
	data["duration_ms"] = clampi(_last_ms-_start,0,CHUNK_MS*2)
	for frame in _frames:
		frame["seconds_relative_to_end"] = (int(frame.ms)-_last_ms)/1000.0
		frame.erase("ms")
		frame.erase("marked")
	data["frames"] = _frames
	_held = JSON.stringify(data).to_utf8_buffer()
	_held_name = "chunk-"+_scope+"-"+id+".json"
	_frames.clear()
	_start = -1
	_report.set_enabled(false)
	_report.set_enabled(enabled)
	_blocked = not _stage_held()

static func _hex(value: String, length: int) -> bool:
	if value.length()!=length:
		return false
	for c: String in value:
		if not c in "0123456789abcdef":
			return false
	return true

static func _owned(name: String) -> bool:
	if not name.begins_with("chunk-") or not name.ends_with(".json"):
		return false
	var parts := name.trim_prefix("chunk-").trim_suffix(".json").split("-")
	return parts.size()==2 and (parts[0]=="local" or _hex(parts[0],16)) and _hex(parts[1],32)

func _queued(all_scopes := false) -> Array[String]:
	var list: Array[String] = []
	var dir := DirAccess.open(spool_directory)
	if dir==null:
		return list
	for name: String in dir.get_files():
		if _owned(name) and not dir.is_link(name) and (all_scopes or name.begins_with("chunk-"+_scope+"-")):
			list.append(name)
	list.sort_custom(func(a: String, b: String) -> bool:
		var left := FileAccess.get_modified_time(spool_directory.path_join(a))
		var right := FileAccess.get_modified_time(spool_directory.path_join(b))
		return a<b if left==right else left<right)
	return list

func _has_capacity(needed: int) -> bool:
	var names := _queued(true)
	if needed<=0 or needed>MAX_CHUNK_BYTES or names.size()>=MAX_SPOOL_FILES:
		return false
	var total := 0
	for name in names:
		var file := FileAccess.open(spool_directory.path_join(name),FileAccess.READ)
		if file==null:
			return false
		total += file.get_length()
		if total+needed>MAX_SPOOL_BYTES:
			return false
	return true

func _stage_held() -> bool:
	if _held.is_empty():
		return true
	if not _owned(_held_name) or not _has_capacity(_held.size()) or DirAccess.make_dir_recursive_absolute(spool_directory)!=OK:
		return false
	var final := spool_directory.path_join(_held_name)
	var staging := final+".pending"
	if FileAccess.file_exists(final) or FileAccess.file_exists(staging):
		return false
	var file := FileAccess.open(staging,FileAccess.WRITE)
	if file==null:
		return false
	var written := file.store_buffer(_held)
	file.flush()
	written = written and file.get_error()==OK
	file.close()
	if not written or DirAccess.rename_absolute(staging, final)!=OK:
		DirAccess.remove_absolute(staging)
		return false
	_held.clear()
	_held_name = ""
	return true

func _process(_delta: float) -> void:
	var now := Time.get_ticks_msec()
	if not enabled or now<_next_scan:
		return
	_next_scan = now+1000
	if not _held.is_empty():
		_blocked = not _stage_held()
	if _endpoint.is_empty() or not is_instance_valid(_request) or not _inflight_path.is_empty() or now<_retry_after:
		return
	var queue := _queued()
	if not queue.is_empty():
		_upload(queue[0])

func _upload(name: String) -> void:
	if not _owned(name) or not name.begins_with("chunk-"+_scope+"-"):
		return
	var path := spool_directory.path_join(name)
	var file := FileAccess.open(path,FileAccess.READ)
	if file==null or file.get_length()<=0 or file.get_length()>MAX_CHUNK_BYTES:
		_backoff()
		return
	var payload := file.get_buffer(file.get_length())
	file.close()
	var id := name.trim_suffix(".json").get_slice("-",2)
	var hash := HashingContext.new()
	if hash.start(HashingContext.HASH_SHA256)!=OK or hash.update(payload)!=OK:
		_backoff()
		return
	var digest := hash.finish().hex_encode()
	var doc: Variant = JSON.parse_string(payload.get_string_from_utf8())
	if not _hex(digest,64) or not doc is Dictionary or doc.get("id","")!=id or doc.get("format","")!="crackshot-playtest-stream-v1":
		_backoff()
		return
	_inflight_path = path
	_inflight_id = id
	_inflight_digest = digest
	var headers := PackedStringArray(["Content-Type: application/json","Authorization: Bearer "+_token,"X-Playtest-SHA256: "+digest])
	if _request.request_raw(_endpoint,headers,HTTPClient.METHOD_POST,payload)!=OK:
		_forget_request()
		_backoff()

static func valid_receipt(code: int, body: PackedByteArray, id: String, digest: String) -> bool:
	if code not in [200,201] or body.size()>RESPONSE_LIMIT or not _hex(id,32) or not _hex(digest,64):
		return false
	var receipt: Variant = JSON.parse_string(body.get_string_from_utf8())
	return receipt is Dictionary and receipt.get("id","")==id and receipt.get("sha256","")==digest

func _finish_request(result: int, code: int, _headers: PackedStringArray, body: PackedByteArray) -> void:
	if _inflight_path.is_empty():
		return
	var path := _inflight_path
	var name := path.get_file()
	var dir := DirAccess.open(spool_directory)
	var received := enabled and result==HTTPRequest.RESULT_SUCCESS and valid_receipt(code,body,_inflight_id,_inflight_digest)
	var unmodified := received and dir!=null and not dir.is_link(name) and path==spool_directory.path_join(name) and _owned(name) and name.begins_with("chunk-"+_scope+"-") and FileAccess.get_sha256(path)==_inflight_digest
	_forget_request()
	if unmodified and DirAccess.remove_absolute(path)==OK:
		_retry_delay = 2000
		_retry_after = 0
		return
	_backoff()

func _forget_request() -> void:
	_inflight_path = ""
	_inflight_id = ""
	_inflight_digest = ""

func _backoff() -> void:
	_retry_after = Time.get_ticks_msec()+_retry_delay
	_retry_delay = mini(120000,_retry_delay*2)

func status_text() -> String:
	if not enabled:
		return "Automatic reports off"
	if _blocked:
		return "Queue full or unavailable; recording paused"
	if _endpoint.is_empty():
		return "Recording locally; no upload inbox paired"
	if not _inflight_path.is_empty():
		return "Sending a gameplay report…"
	if _retry_after>Time.get_ticks_msec():
		return "Upload pending; will retry"
	return "Automatic reports on"
