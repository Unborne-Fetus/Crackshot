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
const DEFAULT_DESCRIPTION_WORDS := 1000
const DESCRIPTION_BYTES := 16 * 1024
const MAX_SPOOL_BYTES := 150 * 1024 * 1024
const MAX_SPOOL_FILES := 300
const RESPONSE_LIMIT := 4096
const LOCAL_RECHECK_MS := 30000
const REJECT_RECHECK_MS := 120000
const REJECT_STREAK_LIMIT := 4
const SEND_INTERVAL_MS := 1000
const FILE_RECEIPT_RECHECK_MS := 120000
const SPOOL := "user://playtest_stream"

enum QueueBlock { NONE, FILE_LIMIT, BYTE_LIMIT, LOCAL_WRITE, CHUNK_LIMIT }
enum DeliveryWait { NONE, CONNECTION, RECEIPT, PAIRING, LOCAL_READ, LOCAL_KEEP, SERVER_REJECT, SERVER_BUSY }

var spool_directory := SPOOL
var version := ""
var enabled := false
var _endpoint := ""
var _token := ""
var _scope := ""
var _frames: Array[Dictionary] = []
var _report := Reporter.new()
var _request: HTTPRequest
var _limits_request: HTTPRequest
var description_word_limit := DEFAULT_DESCRIPTION_WORDS
var description_byte_limit := DESCRIPTION_BYTES
var _next_limits_refresh := 0
var _start := -1
var _last_ms := -1
var _next_frame := 0
var _held := PackedByteArray()
var _held_name := ""
var _inflight_path := ""
var _inflight_id := ""
var _inflight_digest := ""
var _inflight_file_digest := ""
var _retry_after := 0
var _retry_delay := 2000
var _blocked := false
var _queue_block := QueueBlock.NONE
var _delivery_wait := DeliveryWait.NONE
var _local_retry_at: Dictionary = {}
var _server_retry_at: Dictionary = {}
var _server_reject_streak := 0
var _server_status := 0
var _last_rejected_status := 0
var _queued_total := 0
var _queued_for_pair := 0
var _next_capacity_probe := 0
var _next_scan := 0
var _marker_draft := false
var _pending_marker_ms := -1
var _pending_frame: Dictionary = {}
var _queue_clear_plan: Dictionary = {}
var _drain_only := false
var _last_transport_result := -1
var _last_http_code := 0
var _accepted_this_session := 0
var _next_send := 0
var _receipt_retry_at: Dictionary = {}
var _clip_status: Dictionary = {}
var _confirmed_local: Dictionary = {}

func _ready() -> void:
	# Delivery must continue while the player is in menus or a paused scene.
	process_mode = Node.PROCESS_MODE_ALWAYS
	_request = HTTPRequest.new()
	_request.use_threads = not OS.has_feature("web")
	_request.accept_gzip = false
	_request.body_size_limit = RESPONSE_LIMIT
	_request.max_redirects = 0
	_request.timeout = 30.0
	add_child(_request)
	_request.request_completed.connect(_finish_request)
	_limits_request = HTTPRequest.new()
	_limits_request.use_threads = not OS.has_feature("web")
	_limits_request.max_redirects = 0
	_limits_request.body_size_limit = RESPONSE_LIMIT
	_limits_request.timeout = 10.0
	add_child(_limits_request)
	_limits_request.request_completed.connect(_finish_limits)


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
	cancel_queue_clear()
	cancel_important(_pending_marker_ms)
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
	_local_retry_at.clear()
	_server_retry_at.clear()
	_receipt_retry_at.clear()
	_clip_status.clear()
	_confirmed_local.clear()
	_drain_only = false
	_last_transport_result = -1
	_last_http_code = 0
	_accepted_this_session = 0
	_next_send = 0
	_last_rejected_status = 0
	_server_reject_streak = 0
	_server_status = 0
	_retry_after = 0
	_retry_delay = 2000
	_delivery_wait = DeliveryWait.NONE
	_next_scan = 0
	_next_capacity_probe = 0
	if is_instance_valid(_limits_request):
		_limits_request.cancel_request()
	description_word_limit = DEFAULT_DESCRIPTION_WORDS
	description_byte_limit = DESCRIPTION_BYTES
	_next_limits_refresh = 0
	_report.set_enabled(value)
	if enabled:
		_count_queue(_queued(true,false))
		_set_queue_block(_queue_block if not _held.is_empty() else QueueBlock.NONE)
	else:
		_queued_total = 0
		_queued_for_pair = 0
	return true

func _begin_recording(ms: int) -> bool:
	if not enabled or _drain_only or not _held.is_empty():
		return false
	if _start<0:
		if ms<_next_capacity_probe:
			return false
		_set_queue_block(_capacity_block(MAX_CHUNK_BYTES,_queued(true,false)))
		if _blocked:
			_next_capacity_probe = ms+1000
			return false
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

func begin_important(actor: CharacterBody3D,zone: String,ms: int,fps: int,viewport: Viewport=null) -> bool:
	if not _begin_recording(ms) or not _report.begin_important(actor,zone,ms,fps):
		return false
	_pending_marker_ms = ms
	_marker_draft = true
	if DisplayServer.get_name()!="headless" and is_instance_valid(viewport):
		var texture := viewport.get_texture()
		if is_instance_valid(texture):
			store_image(texture.get_image(),ms,true,true)
	return true

func commit_important(ms: int) -> bool:
	if ms<0 or ms!=_pending_marker_ms:
		return false
	var kept := _report.commit_important(ms)
	if kept:
		_last_ms = maxi(_last_ms,ms)
		if not _pending_frame.is_empty():
			_append_frame(_pending_frame)
	_pending_frame = {}
	_pending_marker_ms = -1
	_marker_draft = false
	return kept

func cancel_important(ms: int) -> bool:
	if ms<0 or ms!=_pending_marker_ms:
		return false
	_report.cancel_important(ms)
	_pending_frame = {}
	_pending_marker_ms = -1
	_marker_draft = false
	if not _report.has_recording() and _frames.is_empty():
		# A Workshop mark may have started a chunk that was otherwise empty.
		_start = -1
		_last_ms = -1
		_next_frame = 0
	return true

func skip_editor_time(elapsed: int) -> void:
	if elapsed<=0 or _start<0 or _pending_marker_ms>=0:
		return
	_start += elapsed
	if _last_ms>=0:
		_last_ms += elapsed
	_next_frame += elapsed
	for frame: Dictionary in _frames:
		frame.ms = int(frame.ms)+elapsed
	_report.skip_editor_time(elapsed)

func hold_marker_draft(value: bool) -> void:
	_marker_draft = value

func refresh_limits() -> void:
	if not enabled or not _endpoint.ends_with("/v1/chunks") or not is_instance_valid(_limits_request):
		return
	var now := Time.get_ticks_msec()
	if now<_next_limits_refresh:
		return
	_next_limits_refresh = now+60000
	var url := _endpoint.trim_suffix("/v1/chunks")+"/v1/limits"
	_request_limits(url,["Authorization: Bearer "+_token])

func _request_limits(url: String, headers: PackedStringArray) -> Error:
	return _limits_request.request(url,headers)

func _finish_limits(result: int, code: int, _headers: PackedStringArray, body: PackedByteArray) -> void:
	if not enabled or result!=HTTPRequest.RESULT_SUCCESS or code!=200:
		return
	var limits: Variant = JSON.parse_string(body.get_string_from_utf8())
	if limits is Dictionary:
		description_word_limit = clampi(int(limits.get("description_words",DEFAULT_DESCRIPTION_WORDS)),1,2000)
		description_byte_limit = clampi(int(limits.get("description_bytes",DESCRIPTION_BYTES)),1,DESCRIPTION_BYTES)

func description_error(text: String) -> String:
	return _report.description_error(text,description_word_limit,description_byte_limit)

func describe_important(ms: int, description: String) -> bool:
	if _endpoint.is_empty():
		return _report.describe_important(ms,description)
	if not description_error(description).is_empty():
		return false
	return _report.describe_important(ms,description,description_byte_limit,description_word_limit)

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

func store_image(frame: Image, ms: int, marked := false, pending := false) -> void:
	if not enabled or _start<0 or frame==null or frame.is_empty() or (pending and (not marked or ms!=_pending_marker_ms)) \
		or (not marked and _frames.size()>=MAX_FRAMES):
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
	var entry := {"mime":"image/jpeg","encoding":"base64","ms":ms,"marked":marked,"data":Marshalls.raw_to_base64(jpg)}
	if pending:
		_pending_frame = entry
	else:
		_append_frame(entry)

func _append_frame(entry: Dictionary) -> void:
	if entry.marked:
		var ms: int = entry.ms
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
	_frames.append(entry)
	_frames.sort_custom(func(a: Dictionary,b: Dictionary): return int(a.ms)<int(b.ms))

func inactive() -> void:
	if enabled and _start>=0 and not _marker_draft:
		_seal()
	_report.inactive()

func _exit_tree() -> void:
	cancel_important(_pending_marker_ms)
	_marker_draft = false
	inactive()

func _seal() -> void:
	if _pending_marker_ms>=0 or not _held.is_empty() or not _report.has_recording():
		return
	var id := Crypto.new().generate_random_bytes(16).hex_encode()
	if not _hex(id,32):
		_set_queue_block(QueueBlock.LOCAL_WRITE)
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
	_set_queue_block(_stage_held(_queued(true,false)))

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

func _queued(all_scopes := false, chronological := true) -> Array[String]:
	var list: Array[String] = []
	var dir := DirAccess.open(spool_directory)
	if dir==null:
		return list
	for name: String in dir.get_files():
		if _owned(name) and not dir.is_link(name) and (all_scopes or name.begins_with("chunk-"+_scope+"-")):
			list.append(name)
	if chronological:
		var ages: Dictionary = {}
		for name in list:
			ages[name] = FileAccess.get_modified_time(spool_directory.path_join(name))
		list.sort_custom(func(a: String, b: String) -> bool:
			return a<b if ages[a]==ages[b] else ages[a]<ages[b])
	return list

# Read only owned, bounded snapshots from the current destination without
# publishing anything or exposing the endpoint/pairing credential to the UI.
func preview_queue() -> Array[String]:
	if _spool_is_link():
		return []
	if enabled:
		return _queued()
	var local: Array[String] = []
	for name in _queued(true):
		if name.begins_with("chunk-local-"):
			local.append(name)
	return local

func clip_delivery_status(name: String) -> String:
	if not _preview_owned(name):
		return "No longer in the active queue."
	if spool_directory.path_join(name)==_inflight_path:
		return "Sending; awaiting receipt."
	if _confirmed_local.has(name):
		return "Verified by inbox; local removal pending."
	return String(_clip_status.get(name,"Waiting to send."))

# Explicit local-only export of exact queued bytes. Never reassign a clip
# to a different inbox or delete a source. Include other scoped queues only
# through the plainly labelled export-all action.
func export_queued_recovery() -> Dictionary:
	if _spool_is_link():
		return {"count":0,"skipped":0,"path":""}
	var names := _queued(true)
	if names.is_empty():
		return {"count":0,"skipped":0,"path":""}
	var folder := "user://playtest_recovery"
	var parent := DirAccess.open("user://")
	if parent==null or parent.is_link("playtest_recovery") or DirAccess.make_dir_recursive_absolute(folder)!=OK:
		return {"count":0,"skipped":names.size(),"path":""}
	var filename := "Crackshot-queued-"+str(Time.get_unix_time_from_system()).replace(".","-")+"-"+Crypto.new().generate_random_bytes(6).hex_encode()+".zip"
	var path := folder.path_join(filename)
	if FileAccess.file_exists(path):
		return {"count":0,"skipped":names.size(),"path":""}
	var archive := ZIPPacker.new()
	if archive.open(path)!=OK:
		return {"count":0,"skipped":names.size(),"path":""}
	var count := 0
	var skipped := 0
	var total := 0
	var manifest: Array[Dictionary] = []
	for name in names:
		var dir := DirAccess.open(spool_directory)
		if dir==null or not _owned(name) or dir.is_link(name):
			skipped+=1
			continue
		var file := FileAccess.open(spool_directory.path_join(name),FileAccess.READ)
		if file==null:
			skipped+=1
			continue
		var length := file.get_length()
		if length<=0 or length>MAX_CHUNK_BYTES*4 or total+length>MAX_SPOOL_BYTES:
			file.close()
			skipped+=1
			continue
		var raw := file.get_buffer(length)
		file.close()
		if raw.size()!=length:
			skipped+=1
			continue
		var id := name.trim_suffix(".json").get_slice("-",2)
		# The scope hash is deliberately absent from archive filenames.
		var entry := "%03d-%s.json" % [count+1,id]
		if archive.start_file(entry)!=OK:
			skipped+=1
			continue
		var written := archive.write_file(raw)
		var closed := archive.close_file()
		if written!=OK or closed!=OK:
			skipped+=1
			continue
		total+=length
		count+=1
		var hash := HashingContext.new()
		hash.start(HashingContext.HASH_SHA256)
		hash.update(raw)
		manifest.append({"file":entry,"bytes":length,"sha256":hash.finish().hex_encode(),"status":clip_delivery_status(name) if _preview_owned(name) else "Other or local-only pairing; not redirected."})
	if archive.start_file("manifest.json")==OK:
		archive.write_file(JSON.stringify({"count":count,"skipped":skipped,"clips":manifest},"  ").to_utf8_buffer())
		archive.close_file()
	if archive.close()!=OK or count==0:
		# Only remove the newly created incomplete export, never source files.
		DirAccess.remove_absolute(path)
		return {"count":0,"skipped":names.size(),"path":""}
	return {"count":count,"skipped":skipped,"path":ProjectSettings.globalize_path(path)}

func preview_clip_label(name: String, ordinal: int) -> String:
	if not _preview_owned(name):
		return "Queued clip %d" % ordinal
	var stamp := FileAccess.get_modified_time(spool_directory.path_join(name))
	var when := Time.get_datetime_string_from_unix_time(stamp,true) if stamp>0 else ""
	return "Clip %d · %s UTC" % [ordinal,when] if not when.is_empty() else "Queued clip %d" % ordinal

func _preview_owned(name: String) -> bool:
	var scope := _scope if enabled else "local"
	if not _owned(name) or not name.begins_with("chunk-"+scope+"-") or _spool_is_link():
		return false
	var dir := DirAccess.open(spool_directory)
	return dir!=null and dir.file_exists(name) and not dir.is_link(name)

func preview_report(name: String) -> Dictionary:
	if not _preview_owned(name):
		return {}
	var file := FileAccess.open(spool_directory.path_join(name),FileAccess.READ)
	if file==null or file.get_length()<=0 or file.get_length()>MAX_CHUNK_BYTES:
		return {}
	var parser := JSON.new()
	if parser.parse(file.get_buffer(MAX_CHUNK_BYTES).get_string_from_utf8())!=OK:
		return {}
	var doc: Variant = parser.data
	if not doc is Dictionary or doc.get("format","")!="crackshot-playtest-stream-v1" \
			or doc.get("id","")!=name.trim_suffix(".json").get_slice("-",2):
		return {}
	var frames: Array[Dictionary] = []
	var entries: Variant = doc.get("frames",[])
	if entries is Array:
		for frame: Variant in entries.slice(0,MAX_FRAMES):
			if not frame is Dictionary or frame.get("mime")!="image/jpeg" or frame.get("encoding")!="base64" \
				or not frame.get("data") is String or frame.data.length()>ceili(MAX_FRAME_BYTES*4.0/3.0):
				continue
			var pixels := Marshalls.base64_to_raw(frame.data)
			if _preview_jpeg_size_ok(pixels):
				frames.append({"pixels":pixels,"offset":str(frame.get("seconds_relative_to_end","?")).left(12)})
	var notes: Array[String] = []
	var descriptions: Variant = doc.get("important_notes",[])
	if descriptions is Array:
		for note: Variant in descriptions.slice(0,12):
			if note is Dictionary and note.get("description") is String:
				notes.append(note.description)
	return {"frames":frames,"notes":notes,"duration":str(doc.get("duration_ms","?")).left(12)}

static func _preview_jpeg_size_ok(bytes: PackedByteArray) -> bool:
	if bytes.size()<11 or bytes.size()>MAX_FRAME_BYTES or bytes[0]!=0xff or bytes[1]!=0xd8:
		return false
	var pos := 2
	while pos+8<bytes.size():
		if bytes[pos]!=0xff:
			return false
		pos += 1
		if bytes[pos]==0xff:
			continue
		var marker := bytes[pos]
		pos += 1
		var n := bytes[pos]*256+bytes[pos+1]
		if n<2 or pos+n>bytes.size():
			return false
		if marker in [0xc0,0xc1,0xc2]:
			if n<8:
				return false
			var h := bytes[pos+3]*256+bytes[pos+4]
			var w := bytes[pos+5]*256+bytes[pos+6]
			return w>0 and h>0 and w<=480 and h<=480
		if marker in [0xda,0xd9]:
			return false
		pos += n
	return false

# Stop making NEW clips while retaining the existing opt-in and exact
# destination. No file is transferred to a different scope or erased.
func is_draining() -> bool:
	return _drain_only

func set_drain_only(value: bool) -> String:
	if not enabled or _endpoint.is_empty() or _token.is_empty():
		return "Pair the original inbox before draining its clips."
	if not _queue_clear_plan.is_empty() or _marker_draft or _pending_marker_ms>=0:
		return "Finish the current note or queue operation first."
	if value:
		inactive()
	_drain_only=value
	_next_scan=0
	if value:
		return "Sending existing clips only. Recording paused; all unconfirmed files kept."
	return "Recording resumed. Existing clips will continue sending."

func delivery_details() -> String:
	var summary := status_text()
	if _accepted_this_session>0:
		summary += "\n%d verified and removed this session." % _accepted_this_session
	if _last_http_code>0:
		summary += " Last HTTP %d." % _last_http_code
	elif _last_transport_result>=0 and _last_transport_result!=HTTPRequest.RESULT_SUCCESS:
		summary += " Transport result %d." % _last_transport_result
	if _queued_total>_queued_for_pair:
		summary += "\nOther pairings are never sent to this inbox."
	return summary

func can_retry_report(name: String) -> bool:
	return enabled and not _endpoint.is_empty() and not _token.is_empty() and _preview_owned(name)

func retry_report(name: String) -> String:
	if not can_retry_report(name) or not is_instance_valid(_request):
		return "This clip has no active, matching inbox pairing."
	if not _queue_clear_plan.is_empty() or not _inflight_path.is_empty():
		return "A queue operation is in progress. Try again when it finishes."
	# Never override an inbox rate limit or temporary service response.
	if _delivery_wait==DeliveryWait.SERVER_BUSY and _retry_after>Time.get_ticks_msec():
		return "The inbox is in a retry cooldown. Try again after automatic retry resumes."
	_upload(name)
	return "Retry started. The local copy stays until the inbox confirms it." if not _inflight_path.is_empty() \
		else "Retry could not start. The local copy was kept."

# Take a fixed snapshot. Freeze only new upload scheduling while the menu
# waits for confirmation; the existing request can finish normally, and its
# local file is never an eligible deletion even if the request later fails.
func begin_queue_clear() -> Dictionary:
	if not enabled or not _queue_clear_plan.is_empty() or _spool_is_link():
		return {}
	var scoped: Array[String] = []
	var other := 0
	var excluded := 0
	var prefix := "chunk-"+_scope+"-"
	for name in _queued(true,false):
		if not name.begins_with(prefix):
			other += 1
		elif spool_directory.path_join(name)==_inflight_path:
			excluded += 1
		else:
			scoped.append(name)
	var held := ""
	if not _held.is_empty() and _owned(_held_name):
		if _held_name.begins_with(prefix):
			held = _held_name
		else:
			other += 1
	_queue_clear_plan = {
		"scope":_scope,"directory":spool_directory,"names":scoped,"held":held,
	}
	return {"count":scoped.size()+int(not held.is_empty()),"other":other,"sending":excluded,
		"paired":not _endpoint.is_empty()}

func cancel_queue_clear() -> void:
	_queue_clear_plan.clear()
	_next_scan = 0

func _spool_is_link() -> bool:
	var parent := DirAccess.open(spool_directory.get_base_dir())
	return parent!=null and parent.is_link(spool_directory.get_file())

func confirm_queue_clear() -> Dictionary:
	if _queue_clear_plan.is_empty():
		return {"removed":0,"kept":0,"valid":false}
	var plan := _queue_clear_plan.duplicate()
	cancel_queue_clear()
	if not enabled or plan.scope!=_scope or plan.directory!=spool_directory or _spool_is_link():
		return {"removed":0,"kept":0,"valid":false}
	var dir := DirAccess.open(spool_directory)
	var removed := 0
	var kept := 0
	var prefix := "chunk-"+_scope+"-"
	for name: String in plan.names:
		var path := spool_directory.path_join(name)
		if dir==null or not _owned(name) or not name.begins_with(prefix) or dir.is_link(name) \
			or path==_inflight_path or not dir.file_exists(name) or dir.remove(name)!=OK:
			kept += 1
			continue
		_local_retry_at.erase(name)
		_server_retry_at.erase(name)
		_receipt_retry_at.erase(name)
		_confirmed_local.erase(name)
		_clip_status.erase(name)
		removed += 1
	if not String(plan.held).is_empty():
		if plan.held==_held_name and not _held.is_empty():
			_held.clear()
			_held_name = ""
			removed += 1
		else:
			kept += 1
	_count_queue(_queued(true,false))
	if _held.is_empty():
		_set_queue_block(QueueBlock.NONE)
	_next_capacity_probe = 0
	return {"removed":removed,"kept":kept,"valid":true}

func _oldest(names: Array[String], ready_at := -1) -> String:
	var oldest := ""
	var oldest_at := 0
	for name in names:
		if ready_at>=0 and maxi(maxi(int(_local_retry_at.get(name,0)),int(_server_retry_at.get(name,0))),int(_receipt_retry_at.get(name,0)))>ready_at:
			continue
		var modified := FileAccess.get_modified_time(spool_directory.path_join(name))
		if oldest.is_empty() or modified<oldest_at or (modified==oldest_at and name<oldest):
			oldest = name
			oldest_at = modified
	return oldest

func _set_queue_block(reason: int) -> void:
	_queue_block = reason
	_blocked = reason!=QueueBlock.NONE

func _count_queue(names: Array[String]) -> Array[String]:
	var paired: Array[String] = []
	var prefix := "chunk-"+_scope+"-"
	if not _endpoint.is_empty():
		for name in names:
			if name.begins_with(prefix):
				paired.append(name)
	_queued_total = names.size()
	_queued_for_pair = paired.size()
	return paired

func _capacity_block(needed: int, names: Array[String]) -> int:
	_count_queue(names)
	if needed<=0 or needed>MAX_CHUNK_BYTES:
		return QueueBlock.CHUNK_LIMIT
	if names.size()>=MAX_SPOOL_FILES:
		return QueueBlock.FILE_LIMIT
	var total := 0
	for name in names:
		var file := FileAccess.open(spool_directory.path_join(name),FileAccess.READ)
		if file==null:
			return QueueBlock.LOCAL_WRITE
		total += file.get_length()
		if total+needed>MAX_SPOOL_BYTES:
			return QueueBlock.BYTE_LIMIT
	return QueueBlock.NONE

func can_send_title_report() -> bool:
	return enabled and not _endpoint.is_empty() and not _token.is_empty()

func queue_title_report(description: String, screenshot: PackedByteArray = PackedByteArray(), context: String = "Title Screen") -> String:
	description = description.strip_edges()
	if not can_send_title_report():
		return "Pair a report inbox first, or export the report."
	if description.is_empty():
		return "Write a description first."
	var reason := description_error(description)
	if not reason.is_empty():
		return reason
	if not _queue_clear_plan.is_empty():
		return "Finish closing the queue dialog before sending."
	var id := Crypto.new().generate_random_bytes(16).hex_encode()
	if not _hex(id,32):
		return "Couldn't create the report. Please retry."
	var local := Reporter.title_report(version,description)
	var data := _title_chunk(id,local.version,local.platform,description,Reporter.title_report_frame(screenshot),context)
	var result := _write_chunk("chunk-"+_scope+"-"+id+".json",JSON.stringify(data).to_utf8_buffer(),_queued(true,false))
	if result in [QueueBlock.FILE_LIMIT,QueueBlock.BYTE_LIMIT]:
		return "Your queue is full. Export the report or retry after it drains."
	if result!=QueueBlock.NONE:
		return "Couldn't save the report. Try exporting it instead."
	_next_scan = 0
	return ""

# Match the streaming inbox schema, not the local export schema. The title
# row is context only; it must never copy a parked campaign player's data.
static func _title_chunk(id: String, build: String, platform: String, description: String, photo: Dictionary = {}, context: String = "Title Screen") -> Dictionary:
	return {"format":"crackshot-playtest-stream-v1","id":id,"version":build,"platform":platform,
		"duration_ms":1,"note":description.left(300),"units":Reporter.snapshot_report_units(context),
		"timeline":[{"zone":context.left(80),"seconds_before_end":0.0,"movement":"TITLE SCREEN" if context=="Title Screen" else "GAME SCREEN",
			"position_m":[0,0,0],"velocity_mps":[0,0,0],"speed_mph":0.0,"heading_deg":0.0,
			"bike":false,"grounded":false,"input_side":0.0,"input_forward":0.0,
			"fps":0,"largest_frame_ms":0.0,"contacts":[]}],
		"important":[0.0],"important_notes":[{"seconds_before_end":0.0,"description":description}],
		"frames":[] if photo.is_empty() else [photo]}

# Only repair the known title writer's old queue format. Ordinary reports
# are never reserialized and the original remains on disk until receipted.
static func _legacy_title_chunk(doc: Dictionary) -> Dictionary:
	var rows: Variant = doc.get("timeline")
	var notes: Variant = doc.get("important_notes")
	if doc.get("source")!="title_screen" or not rows is Array or rows.size()!=1 \
		or not rows[0] is Dictionary or rows[0].get("zone")!="Title Screen" \
		or not notes is Array or notes.size()!=1 or not notes[0] is Dictionary \
		or not notes[0].get("description") is String or notes[0].description.strip_edges().is_empty() \
		or doc.get("duration_ms")!=0 or doc.get("frames")!=[] \
		or not doc.get("version") is String or not doc.get("platform") is String:
		return {}
	return _title_chunk(doc.id,doc.version,doc.platform,notes[0].description)

func _stage_held(names: Array[String]) -> int:
	if _held.is_empty():
		return QueueBlock.NONE
	var result := _write_chunk(_held_name,_held,names)
	if result==QueueBlock.NONE:
		_held.clear()
		_held_name = ""
	return result

func _write_chunk(name: String, bytes: PackedByteArray, names: Array[String]) -> int:
	if not _owned(name) or _spool_is_link():
		return QueueBlock.LOCAL_WRITE
	var capacity := _capacity_block(bytes.size(),names)
	if capacity!=QueueBlock.NONE:
		return capacity
	if DirAccess.make_dir_recursive_absolute(spool_directory)!=OK:
		return QueueBlock.LOCAL_WRITE
	var final := spool_directory.path_join(name)
	var staging := final+".pending"
	if FileAccess.file_exists(final) or FileAccess.file_exists(staging):
		return QueueBlock.LOCAL_WRITE
	var file := FileAccess.open(staging,FileAccess.WRITE)
	if file==null:
		return QueueBlock.LOCAL_WRITE
	var written := file.store_buffer(bytes)
	file.flush()
	written = written and file.get_error()==OK
	file.close()
	if not written or DirAccess.rename_absolute(staging, final)!=OK:
		DirAccess.remove_absolute(staging)
		return QueueBlock.LOCAL_WRITE
	_queued_total += 1
	if not _endpoint.is_empty() and name.begins_with("chunk-"+_scope+"-"):
		_queued_for_pair += 1
	return QueueBlock.NONE

func _process(_delta: float) -> void:
	refresh_limits()
	var now := Time.get_ticks_msec()
	if not enabled or not _queue_clear_plan.is_empty() or now<_next_scan:
		return
	_next_scan = now+1000
	# At most one unsorted inventory per uploader tick. The HUD only reads
	# the cached counts; filesystem work never scales with render frames.
	var names := _queued(true,false)
	if not _held.is_empty():
		var staging_name := _held_name
		_set_queue_block(_stage_held(names))
		if not _blocked:
			names.append(staging_name)
	# A verified receipt can survive a transient file lock. Retry local
	# cleanup without resending, but only if the original digest matches.
	if not _confirmed_local.is_empty() and not _spool_is_link():
		var dir := DirAccess.open(spool_directory)
		if dir!=null:
			for name in _confirmed_local.keys():
				if not names.has(name):
					_confirmed_local.erase(name)
					continue
				var path := spool_directory.path_join(name)
				if not _preview_owned(name) or dir.is_link(name) or FileAccess.get_sha256(path)!=_confirmed_local[name]:
					_confirmed_local.erase(name)
					continue
				if DirAccess.remove_absolute(path)==OK:
					names.erase(name)
					_confirmed_local.erase(name)
					_receipt_retry_at.erase(name)
					_clip_status.erase(name)
					_accepted_this_session+=1
	var queue := _count_queue(names)
	for name in _clip_status.keys():
		if not names.has(name):
			_clip_status.erase(name)
	if not _local_retry_at.is_empty() or not _server_retry_at.is_empty() or not _receipt_retry_at.is_empty():
		var present: Dictionary = {}
		for name in queue:
			present[name] = true
		for retry_map: Dictionary in [_local_retry_at,_server_retry_at,_receipt_retry_at]:
			for key in retry_map.keys():
				if not present.has(key) or int(retry_map[key])<=now:
					retry_map.erase(key)
	if _endpoint.is_empty() or not is_instance_valid(_request) or not _inflight_path.is_empty() or now<_retry_after or now<_next_send:
		return
	if not queue.is_empty():
		var ready := _oldest(queue,now)
		if not ready.is_empty():
			_upload(ready)
			_next_send = now+SEND_INTERVAL_MS

func _upload(name: String) -> void:
	if not enabled or _endpoint.is_empty() or not _preview_owned(name):
		return
	var path := spool_directory.path_join(name)
	var file := FileAccess.open(path,FileAccess.READ)
	if file==null or file.get_length()<=0 or file.get_length()>MAX_CHUNK_BYTES:
		_defer_local(name,"Local file missing, empty, unreadable or larger than the upload limit.")
		return
	var payload := file.get_buffer(file.get_length())
	file.close()
	var id := name.trim_suffix(".json").get_slice("-",2)
	var hash := HashingContext.new()
	if hash.start(HashingContext.HASH_SHA256)!=OK or hash.update(payload)!=OK:
		_backoff(DeliveryWait.LOCAL_READ)
		return
	var file_digest := hash.finish().hex_encode()
	var doc: Variant = JSON.parse_string(payload.get_string_from_utf8())
	if not _hex(file_digest,64) or not doc is Dictionary or doc.get("id","")!=id or doc.get("format","")!="crackshot-playtest-stream-v1":
		_defer_local(name,"Invalid JSON, report format or clip ID; original kept for recovery.")
		return
	var digest := file_digest
	var repaired := _legacy_title_chunk(doc)
	if not repaired.is_empty():
		payload = JSON.stringify(repaired).to_utf8_buffer()
		if hash.start(HashingContext.HASH_SHA256)!=OK or hash.update(payload)!=OK:
			_backoff(DeliveryWait.LOCAL_READ)
			return
		digest = hash.finish().hex_encode()
	_local_retry_at.erase(name)
	_server_retry_at.erase(name)
	_receipt_retry_at.erase(name)
	_clip_status[name] = "Sending; awaiting receipt."
	_inflight_path = path
	_inflight_id = id
	_inflight_digest = digest
	_inflight_file_digest = file_digest
	var headers := PackedStringArray(["Content-Type: application/json","Authorization: Bearer "+_token,"X-Playtest-SHA256: "+digest])
	if _request_payload(headers,payload)!=OK:
		_clip_status[name]="Could not start HTTPS request."
		_forget_request()
		_backoff(DeliveryWait.CONNECTION)

func _request_payload(headers: PackedStringArray, payload: PackedByteArray) -> Error:
	return _request.request_raw(_endpoint,headers,HTTPClient.METHOD_POST,payload)

func _defer_local(name: String, detail := "Local read failed; file kept.") -> void:
	_clip_status[name]=detail
	# A damaged or busy local file stays on disk and counts against the
	# queue budget, but must not stop another eligible clip from sending.
	_local_retry_at[name] = Time.get_ticks_msec()+LOCAL_RECHECK_MS

static func valid_receipt(code: int, body: PackedByteArray, id: String, digest: String) -> bool:
	if code not in [200,201] or body.size()>RESPONSE_LIMIT or not _hex(id,32) or not _hex(digest,64):
		return false
	var receipt: Variant = JSON.parse_string(body.get_string_from_utf8())
	return receipt is Dictionary and receipt.get("id","")==id and receipt.get("sha256","")==digest

func _finish_request(result: int, code: int, headers: PackedStringArray, body: PackedByteArray) -> void:
	if _inflight_path.is_empty():
		return
	_last_transport_result = result
	_last_http_code = code
	var path := _inflight_path
	var name := path.get_file()
	var dir := DirAccess.open(spool_directory)
	var received := enabled and result==HTTPRequest.RESULT_SUCCESS and valid_receipt(code,body,_inflight_id,_inflight_digest)
	var confirmed_digest := _inflight_file_digest
	var unmodified := received and dir!=null and not dir.is_link(name) and path==spool_directory.path_join(name) and _owned(name) and name.begins_with("chunk-"+_scope+"-") and FileAccess.get_sha256(path)==confirmed_digest
	_forget_request()
	if unmodified and DirAccess.remove_absolute(path)==OK:
		_accepted_this_session += 1
		_clip_status.erase(name)
		_confirmed_local.erase(name)
		_receipt_retry_at.erase(name)
		_retry_delay = 2000
		_retry_after = 0
		_delivery_wait = DeliveryWait.NONE
		_server_reject_streak = 0
		_server_status = 0
		_count_queue(_queued(true,false))
		return
	var reason := DeliveryWait.CONNECTION
	if received:
		reason = DeliveryWait.LOCAL_KEEP
		if unmodified:
			_confirmed_local[name]=confirmed_digest
		_clip_status[name]="Verified receipt; local removal pending."
	elif result==HTTPRequest.RESULT_SUCCESS:
		_clip_status[name]="HTTP %d; no verified receipt. Original kept." % code
		var parser := JSON.new()
		var failure: Variant = parser.data if parser.parse(body.get_string_from_utf8())==OK else null
		if failure is Dictionary:
			var detail: Variant = failure.get("validation",{})
			if detail is Dictionary and detail.has("code"):
				_clip_status[name]="HTTP %d; %s (%s). Original kept." % [code,str(detail.code),str(detail.get("field","report"))]
			elif failure.get("error") is String:
				_clip_status[name]="HTTP %d; %s. Original kept." % [code,str(failure.error)]
		if code in [401,403]:
			reason = DeliveryWait.PAIRING
		elif code>=200 and code<300:
			reason = DeliveryWait.RECEIPT
		elif enabled and code in [400,409,413,415,422] and _owned(name) \
			and path==spool_directory.path_join(name) and name.begins_with("chunk-"+_scope+"-"):
			# The inbox responded but rejected this clip. Keep it local and let
			# other clips advance. Bound a burst of consecutive rejections.
			_last_rejected_status = code
			_server_retry_at[name] = Time.get_ticks_msec()+REJECT_RECHECK_MS
			_server_reject_streak += 1
			_delivery_wait = DeliveryWait.SERVER_REJECT
			if _server_reject_streak>=REJECT_STREAK_LIMIT:
				_retry_delay = maxi(_retry_delay,LOCAL_RECHECK_MS)
				_backoff(DeliveryWait.SERVER_REJECT)
			return
		elif code>=300:
			_server_status = code
			reason = DeliveryWait.SERVER_BUSY
	if result!=HTTPRequest.RESULT_SUCCESS:
		_clip_status[name]="Transport result %d; original kept." % result
	# One unconfirmed or locally locked file must not block the entire
	# destination. Keep its bytes; only a matching digest can clear it.
	if reason in [DeliveryWait.RECEIPT,DeliveryWait.LOCAL_KEEP] and enabled and _owned(name) and name.begins_with("chunk-"+_scope+"-"):
		_receipt_retry_at[name] = Time.get_ticks_msec()+FILE_RECEIPT_RECHECK_MS
		_delivery_wait=reason
		# Small shared pause also preserves existing status semantics.
		_retry_after=Time.get_ticks_msec()+2000
		return
	_backoff(reason)
	if reason==DeliveryWait.SERVER_BUSY:
		# The inbox can request a longer cooldown. Never shorten it.
		_retry_after=maxi(_retry_after,Time.get_ticks_msec()+_retry_after_header_ms(headers))

static func _retry_after_header_ms(headers: PackedStringArray) -> int:
	for header in headers:
		var colon := header.find(":")
		if colon<0 or header.left(colon).strip_edges().to_lower()!="retry-after":
			continue
		var value := header.substr(colon+1).strip_edges()
		if value.is_valid_int():
			return maxi(0,int(value))*1000
	return 0

func _forget_request() -> void:
	_inflight_path = ""
	_inflight_id = ""
	_inflight_digest = ""
	_inflight_file_digest = ""

func _backoff(reason: int) -> void:
	_delivery_wait = reason
	_retry_after = Time.get_ticks_msec()+_retry_delay
	_retry_delay = mini(120000,_retry_delay*2)

func _queue_summary() -> String:
	if _queued_total==_queued_for_pair:
		return "%d clip%s queued for this inbox" % [_queued_for_pair,"" if _queued_for_pair==1 else "s"]
	return "%d queued for this inbox; %d for other pairings" % [_queued_for_pair,_queued_total-_queued_for_pair]

func _delivery_status() -> String:
	if not _inflight_path.is_empty():
		return "Waiting for inbox confirmation."
	if _retry_after>Time.get_ticks_msec():
		match _delivery_wait:
			DeliveryWait.PAIRING: return "Inbox rejected pairing. Check the saved pairing."
			DeliveryWait.RECEIPT: return "Not confirmed yet. Will retry."
			DeliveryWait.LOCAL_READ: return "Can't read a queued report. Check local storage."
			DeliveryWait.LOCAL_KEEP: return "Confirmed, but couldn't clear it locally."
			DeliveryWait.SERVER_REJECT: return "Inbox rejected clips (last HTTP %d). Files kept; will retry." % _last_rejected_status
			DeliveryWait.SERVER_BUSY: return "Inbox returned HTTP %d. Will retry." % _server_status
		return "Inbox not reached. Will retry."
	if not _server_retry_at.is_empty():
		return "Inbox rejected clips (last HTTP %d). Files kept; will retry." % _last_rejected_status
	if not _local_retry_at.is_empty():
		return "Retrying unreadable clips later; files kept."
	if not _receipt_retry_at.is_empty():
		return "Some clips lack a verified receipt or could not be removed; retrying later."
	if _queued_for_pair>0:
		return "Queued reports will send to this inbox."
	if _drain_only:
		return "Paired queue drained. Recording paused; resume when ready."
	return ""

func status_text() -> String:
	if not enabled:
		return "Automatic reports off"
	match _queue_block:
		QueueBlock.LOCAL_WRITE:
			return "Recording paused: local write unavailable.
Check free space and folder access."
		QueueBlock.CHUNK_LIMIT:
			return "Recording paused: unsaved clip exceeds 512 KiB."
		QueueBlock.FILE_LIMIT, QueueBlock.BYTE_LIMIT:
			var limit := "%d-file limit" % MAX_SPOOL_FILES if _queue_block==QueueBlock.FILE_LIMIT else "%d MiB budget" % (MAX_SPOOL_BYTES/(1024*1024))
			var why := "Recording paused: %s (%s queued)." % [limit,_queued_total]
			if _endpoint.is_empty():
				return why+"
Local-only queue. Existing files kept."
			if _queued_for_pair==0:
				return why+"
No queued files match this pairing. Files kept."
			return why+"
%d paired. " % _queued_for_pair+_delivery_status()
	if _endpoint.is_empty():
		return "Recording locally; no inbox paired (%d queued)." % _queued_total
	var delivery := _delivery_status()
	if _drain_only:
		delivery = "Drain mode: no new recordings.\n"+delivery
	if not delivery.is_empty():
		return _queue_summary()+".
"+delivery
	if _queued_total>0:
		return "Automatic reports on. "+_queue_summary()+"."
	return "Automatic reports on"
