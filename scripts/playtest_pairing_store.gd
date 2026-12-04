extends Node
## Optional same-account Windows resume. No token goes in settings, process
## arguments, logs, update tickets, or on disk before Windows protects it.
signal restored(endpoint: String, token: String)
signal status_changed(note: String)

const STREAM = preload("res://scripts/playtest_stream.gd")
const PATH := "user://playtest-pairing.dpapi"
const MAX_BYTES := 4096
# Windows can cold-start the helper and its crypto provider slowly.
# Keep the existing in-memory pipe and same-account protection, but
# don't treat a busy process as unavailable after only 4.5 seconds.
const DPAPI_DEADLINE_MS := 9000
const DPAPI := """
$ErrorActionPreference = 'Stop'
try {
  Add-Type -AssemblyName System.Security
  $line = [Console]::ReadLine()
  $value = [Convert]::FromBase64String($line)
  $scope = [Security.Cryptography.DataProtectionScope]::CurrentUser
  $result = [Security.Cryptography.ProtectedData]::%s($value, $null, $scope)
  [Console]::WriteLine([Convert]::ToBase64String($result))
} catch { [Console]::WriteLine('FAILED') }
"""

var path := PATH
var _job: Thread
var _generation := 0
var _pending: Dictionary = {}
var note := ""

func restore() -> void:
	if not OS.has_feature("windows") or FileAccess.file_exists(path+".off") or not FileAccess.file_exists(path):
		return
	var file := FileAccess.open(path,FileAccess.READ)
	if file==null or file.get_length()>MAX_BYTES:
		_set_note("Saved pairing unavailable. Start to pair again.")
		return
	var protected := file.get_buffer(file.get_length())
	file.close()
	if protected.is_empty():
		_set_note("Saved pairing unavailable. Start to pair again.")
		return
	_queue(false,protected)

func remember(endpoint: String, token: String) -> void:
	if not OS.has_feature("windows") or not _valid(endpoint,token):
		return
	if not forget():
		return
	_set_note("Saving restart preference…")
	_queue(true,JSON.stringify({"version":1,"endpoint":endpoint,"token":token}).to_utf8_buffer())

func forget() -> bool:
	_generation += 1
	_pending.clear()
	var removal := OK
	if FileAccess.file_exists(path):
		removal = DirAccess.remove_absolute(ProjectSettings.globalize_path(path))
	if removal!=OK:
		# If a file is locked but its directory is writable, persist a
		# revocation separately so the old encrypted pairing cannot resume.
		var blocked := FileAccess.open(path+".off",FileAccess.WRITE)
		if blocked==null:
			_set_note("Could not clear saved pairing. Recording is off for this session.")
			return false
		blocked.close()
	_set_note("")
	return true

func _queue(save: bool, bytes: PackedByteArray) -> void:
	_generation += 1
	_pending = {"id":_generation,"save":save,"bytes":bytes}
	_start_pending()

func _start_pending() -> void:
	if _pending.is_empty() or _job!=null:
		return
	var request := _pending
	_pending = {}
	_job = Thread.new()
	if _job.start(_work.bind(request))!=OK:
		_job = null
		_set_note("Secure storage unavailable. Recording settings weren’t saved.")

static func _work(request: Dictionary) -> Dictionary:
	return {"id":request.id,"save":request.save,"bytes":_protect(request.bytes,request.save)}

func _process(_delta: float) -> void:
	if _job==null or _job.is_alive():
		return
	var result: Dictionary = _job.wait_to_finish()
	_job = null
	if result.id==_generation:
		if result.save:
			if _write_protected(result.bytes):
				_set_note("Auto Report will resume after restart.")
			else:
				_set_note("Secure storage unavailable. Recording is on for this session only.")
		else:
			var entry := _decode(result.bytes)
			if entry.is_empty() or FileAccess.file_exists(path+".off"):
				_set_note("Saved pairing unavailable. Start to pair again.")
			else:
				_set_note("Auto Report resumed from your saved preference.")
				restored.emit(entry.endpoint,entry.token)
	_start_pending()

func _exit_tree() -> void:
	# The child process has a fixed deadline, and a pending write cannot
	# resurrect a pairing after Stop. Nothing sensitive is written by the worker.
	if _job!=null and _job.is_started():
		var result: Dictionary = _job.wait_to_finish()
		if result.id==_generation and result.save:
			_write_protected(result.bytes)

func _set_note(value: String) -> void:
	note = value
	status_changed.emit(value)

func _write_protected(bytes: PackedByteArray) -> bool:
	if bytes.is_empty() or bytes.size()>MAX_BYTES:
		return false
	var temporary := path+".new"
	var file := FileAccess.open(temporary,FileAccess.WRITE)
	if file==null:
		return false
	var okay := file.store_buffer(bytes)
	file.flush()
	okay = okay and file.get_error()==OK
	file.close()
	var absolute := ProjectSettings.globalize_path(path)
	if not okay or DirAccess.rename_absolute(ProjectSettings.globalize_path(temporary),absolute)!=OK:
		DirAccess.remove_absolute(ProjectSettings.globalize_path(temporary))
		return false
	if FileAccess.file_exists(path+".off"):
		return DirAccess.remove_absolute(absolute+".off")==OK
	return true

static func _valid(endpoint: String, token: String) -> bool:
	return (endpoint.is_empty() and token.is_empty()) or (STREAM._safe_endpoint(endpoint) and STREAM._safe_token(token))

static func _decode(bytes: PackedByteArray) -> Dictionary:
	if bytes.is_empty() or bytes.size()>MAX_BYTES:
		return {}
	var parsed := JSON.new()
	if parsed.parse(bytes.get_string_from_utf8())!=OK:
		return {}
	var value: Variant = parsed.data
	if not value is Dictionary or value.get("version")!=1 or not value.get("endpoint") is String or not value.get("token") is String:
		return {}
	return value if _valid(value.endpoint,value.token) else {}

static func _protect(bytes: PackedByteArray, encrypt: bool) -> PackedByteArray:
	if not OS.has_feature("windows") or bytes.is_empty() or bytes.size()>MAX_BYTES:
		return PackedByteArray()
	var root := OS.get_environment("SystemRoot").replace("\\","/")
	if not root.is_absolute_path():
		return PackedByteArray()
	var executable := root.path_join("System32/WindowsPowerShell/v1.0/powershell.exe")
	var script := DPAPI % ("Protect" if encrypt else "Unprotect")
	var args := PackedStringArray(["-NoLogo","-NoProfile","-NonInteractive","-EncodedCommand",
		Marshalls.raw_to_base64(script.to_utf16_buffer())])
	return _through_pipe(executable,args,Marshalls.raw_to_base64(bytes))

static func _through_pipe(executable: String, args: PackedStringArray, input: String) -> PackedByteArray:
	var pipe := OS.execute_with_pipe(executable,args,false)
	if pipe.is_empty():
		return PackedByteArray()
	var io: FileAccess = pipe.stdio
	var error_stream: FileAccess = pipe.stderr
	var output := PackedByteArray()
	if io.store_string(input+"\n"):
		var deadline := Time.get_ticks_msec()+DPAPI_DEADLINE_MS
		while Time.get_ticks_msec()<deadline and output.size()<MAX_BYTES*2:
			output.append_array(io.get_buffer(512))
			if output.has(10):
				break
			OS.delay_msec(10)
	io.close()
	error_stream.close()
	if not output.has(10):
		if OS.is_process_running(pipe.pid):
			OS.kill(pipe.pid)
		return PackedByteArray()
	var line := output.slice(0,output.find(10)).get_string_from_ascii().strip_edges()
	if line=="FAILED" or line.is_empty() or line.length()>MAX_BYTES*2 or line.length()%4!=0:
		return PackedByteArray()
	for character: String in line:
		if not character in "ABCDEFGHIJKLMNOPQRSTUVWXYZabcdefghijklmnopqrstuvwxyz0123456789+/=":
			return PackedByteArray()
	var result := Marshalls.base64_to_raw(line)
	return result if result.size()<=MAX_BYTES else PackedByteArray()
