extends Node
## Windows updates check, download, and verify in the background.
## The running portable executable is swapped only after the player closes it.
signal update_staged(version: String)

const Delta := preload("res://scripts/windows_delta.gd")

enum State { IDLE, CHECKING, DOWNLOADING, VERIFYING, READY, APPLYING }
const API := "https://api.github.com/repos/Unborne-Fetus/Crackshot/releases/latest"
const CHANNEL := "https://github.com/Unborne-Fetus/Crackshot/releases/download/"
const ASSET := "Crackshot-Windows-x64.exe"
const PATCH_FILE := "delta.patch"
const APPLY := "--crackshot-apply-update"
const CLEAN := "--crackshot-clean-update"
const RESULT := "user://windows-update-result.txt"
const DEFERRED_CLEAN := "user://windows-update-cleanup.txt"
const MAX_BYTES := 400*1024*1024
const MIN_BYTES := 1000000
const REFRESH_SECONDS := 15.0*60.0
var _request: HTTPRequest
var _button: Button
var _title_button: Button
var _current := ""
var _state := State.IDLE
var _verifier: Thread
var _quit_after_failure := false
var _auto_canceled := false
var _offer: Dictionary = {}
var _token := ""
var _redirected := false
var _patch: Dictionary = {}
var _using_patch := false
var _previous_stage: Dictionary = {}
var _close_after_verify := false
var before_relaunch: Callable

func bind_button(button: Button,current_version: String,title_button: Button = null) -> void:
	_title_button = title_button
	_button = button
	_button.visible = OS.has_feature("windows") and not OS.has_feature("editor")
	if not _button.visible:
		return
	_current = current_version
	_status("CHECK FOR UPDATES")
	_request = HTTPRequest.new()
	_request.use_threads = true
	_request.accept_gzip = false
	_request.max_redirects = 0
	add_child(_request)
	_request.request_completed.connect(_complete)
	_button.pressed.connect(_press)
	if is_instance_valid(_title_button):
		_title_button.pressed.connect(_press)
	get_tree().root.close_requested.connect(_on_close_requested)
	var args := OS.get_cmdline_user_args()
	var display_name := DisplayServer.get_name()
	# A deferred install keeps its rollback copy until a normal game startup.
	# This is local-only and also runs for headless Windows smoke tests.
	if not args.has(APPLY) and not args.has(CLEAN):
		_collect_deferred_stage.call_deferred()
		if FileAccess.file_exists(DEFERRED_CLEAN):
			get_tree().create_timer(1.0,true,false,true).timeout.connect(_collect_deferred_stage, CONNECT_ONE_SHOT)
	if should_auto_check(display_name, args):
		_check.call_deferred(true)
	elif args.has(CLEAN):
		# The existing bootstrap helper publishes its receipt after this app boots.
		get_tree().create_timer(1.0).timeout.connect(_show_result, CONNECT_ONE_SHOT)
	if display_name!="headless":
		var refresh := Timer.new()
		refresh.wait_time = REFRESH_SECONDS
		refresh.ignore_time_scale = true
		refresh.timeout.connect(_refresh)
		add_child(refresh)
		refresh.start()

static func should_auto_check(display_name: String, args: PackedStringArray) -> bool:
	# CI/headless testing and an updater child/rollback must not start another update.
	return display_name!="headless" and not args.has(APPLY) and not args.has(CLEAN)

func _press() -> void:
	match _state:
		State.IDLE:
			_auto_canceled = false
			_check(false)
		State.DOWNLOADING:
			_auto_canceled = true
			_request.cancel_request()
			_fail("DOWNLOAD CANCELED / RETRY")
		State.READY:
			_reopen_after_verification()

func _reopen_after_verification() -> bool:
	if _state!=State.READY:
		return false
	if before_relaunch.is_valid() and not before_relaunch.call():
		_status("RETURN TO HUB / SAVE FIRST")
		return false
	_apply(true)
	return true

func _on_close_requested() -> void:
	if _state==State.READY:
		_apply(false)
	elif not _previous_stage.is_empty():
		if _state==State.VERIFYING:
			_close_after_verify = true
			_status("FINISHING UPDATE CHECK…",true)
		else:
			_request.cancel_request()
			_fail("UPDATE CHECK INTERRUPTED")
			_apply(false)

func _refresh() -> void:
	if not _auto_canceled:
		_check(false)

func _exit_tree() -> void:
	if _verifier!=null and _verifier.is_started():
		_verifier.wait_to_finish()
	# Do not remove the executing helper's files after handing off the swap.
	if _state!=State.APPLYING and valid_hex(_token,32):
		_cleanup(_token)
	if not _previous_stage.is_empty():
		_cleanup(_previous_stage.token)

func _check(at_launch: bool) -> void:
	if _state!=State.IDLE and _state!=State.READY:
		return
	if _state==State.READY:
		_previous_stage = {"token":_token,"offer":_offer}
		_token = ""
	if at_launch:
		if _consume_result()=="failed":
			_status("UPDATE FAILED / RETRY")
			return
	_state = State.CHECKING
	_status("CHECKING FOR UPDATES…",true)
	_request.timeout = 7.0 if at_launch else 20.0
	_request.body_size_limit = 256*1024
	_request.download_file = ""
	if _request.request(API,["User-Agent: Crackshot-Windows/"+_current,"Accept: application/vnd.github+json","Accept-Encoding: identity"])!=OK:
		_fail("CHECK FAILED / RETRY")

func _consume_result() -> String:
	if not FileAccess.file_exists(RESULT):
		return ""
	var result := FileAccess.get_file_as_string(RESULT)
	DirAccess.remove_absolute(ProjectSettings.globalize_path(RESULT))
	return result

func _collect_deferred_stage() -> void:
	var token := FileAccess.get_file_as_string(DEFERRED_CLEAN) if FileAccess.file_exists(DEFERRED_CLEAN) else ""
	if not valid_hex(token,32):
		return
	var stage := _stage(token)
	var ticket: Variant = JSON.parse_string(FileAccess.get_file_as_string(stage.path_join("ticket.json")))
	var actual := OS.get_executable_path().replace("\\","/")
	var version := str(ProjectSettings.get_setting("application/config/version",""))
	if not FileAccess.file_exists(stage.path_join("ready")) or not _is_updated_install(ticket,actual,version):
		return
	# The helper's executable remains locked until it exits. Check it first:
	# the relaunch receipt must stay alive until the helper has observed it.
	var runner := stage.path_join(ASSET)
	if FileAccess.file_exists(runner) and DirAccess.remove_absolute(runner)!=OK:
		return
	if not _remove_verified_previous(actual,token,str(ticket.get("old_sha",""))):
		return
	_cleanup(token)
	if not DirAccess.dir_exists_absolute(stage) and FileAccess.get_file_as_string(DEFERRED_CLEAN)==token:
		DirAccess.remove_absolute(ProjectSettings.globalize_path(DEFERRED_CLEAN))

static func _is_updated_install(ticket: Variant,actual: String,version: String) -> bool:
	if not ticket is Dictionary or str(ticket.get("installed","")).nocasecmp_to(actual)!=0:
		return false
	if version!=str(ticket.get("version","")) or not is_newer(version,str(ticket.get("old_version",""))):
		return false
	var raw_size: Variant = ticket.get("size",0)
	return (raw_size is int or raw_size is float) and verified_binary(actual,int(raw_size),str(ticket.get("sha","")))

static func _previous_executable(installed: String,token: String) -> String:
	return installed.get_basename()+".previous-"+token+".exe"

static func _remove_verified_previous(installed: String,token: String,old_sha: String) -> bool:
	if not valid_hex(token,32) or not valid_hex(old_sha,64) or not installed.is_absolute_path() or installed.simplify_path()!=installed or installed.get_extension().to_lower()!="exe":
		return false
	var backup := _previous_executable(installed,token)
	if not FileAccess.file_exists(backup):
		return true
	# Don't use a filename pattern: only remove this transaction's exact
	# rollback copy, and leave it if somebody replaced it with another file.
	return FileAccess.get_sha256(backup)==old_sha and DirAccess.remove_absolute(backup)==OK

func _process(_delta: float) -> void:
	if _state==State.DOWNLOADING and is_instance_valid(_request):
		var percentage := clampi(floori(100.0*_request.get_downloaded_bytes()/float(_patch.size if _using_patch else _offer.size)),0,100)
		var label := "UPDATE %d%% / CANCEL"%percentage
		if _button.text!=label:
			_status(label)
	if _state==State.VERIFYING and _verifier!=null and not _verifier.is_alive():
		var verified: bool = _verifier.wait_to_finish()
		_verifier = null
		if verified:
			_mark_staged()
		else:
			_download_fallback("DOWNLOAD NOT VERIFIED / RETRY")

func _show_result() -> void:
	if _state!=State.IDLE:
		return
	var result := _consume_result()
	if not result.is_empty():
		_status("UPDATE FAILED / RETRY" if result=="failed" else "UPDATED / CHECK AGAIN")

func _mark_staged() -> void:
	if not _previous_stage.is_empty():
		_cleanup(_previous_stage.token)
		_previous_stage.clear()
	_show_staged()
	update_staged.emit(_offer.version)
	if _close_after_verify:
		_close_after_verify = false
		_apply(false)

func _show_staged() -> void:
	_state = State.READY
	_status("INSTALL & REOPEN · v"+str(_offer.version))
	get_tree().auto_accept_quit = false

func _complete(result: int,code: int,headers: PackedStringArray,body: PackedByteArray) -> void:
	if _state==State.CHECKING:
		if result!=HTTPRequest.RESULT_SUCCESS or code!=200:
			_fail("CHECK FAILED / RETRY")
			return
		var release: Variant = JSON.parse_string(body.get_string_from_utf8())
		_offer = release_asset(release)
		_patch = delta_asset(release,_current,_offer)
		if _offer.is_empty():
			_fail("NO VERIFIED RELEASE / RETRY")
		elif not is_newer(_offer.version,_newest_available_version()):
			_fail("UP TO DATE / RECHECK")
		else:
			_begin_download()
	elif _state==State.DOWNLOADING:
		if code in [301,302,303,307,308] and not _redirected:
			var location := ""
			for header: String in headers:
				if header.to_lower().begins_with("location:"):
					location = header.substr(9).strip_edges()
			if official_redirect(location):
				_redirected = true
				_download.call_deferred(location)
				return
		if result!=HTTPRequest.RESULT_SUCCESS or code!=200:
			_download_fallback("DOWNLOAD FAILED / RETRY")
			return
		_state = State.VERIFYING
		_status("VERIFYING UPDATE…",true)
		_verifier = Thread.new()
		var stage := _stage(_token)
		var verify := verified_binary.bind(stage.path_join(ASSET),_offer.size,_offer.sha)
		if _using_patch:
			verify = _verify_delta.bind(OS.get_executable_path(),stage,_patch.size,_patch.sha,_offer.size,_offer.sha)
		if _verifier.start(verify)!=OK:
			_verifier = null
			_download_fallback("CANNOT VERIFY UPDATE / RETRY")

func _begin_download() -> void:
	_token = Crypto.new().generate_random_bytes(16).hex_encode()
	if not valid_hex(_token,32) or DirAccess.make_dir_recursive_absolute(_stage(_token))!=OK:
		_fail("CANNOT STAGE UPDATE / RETRY")
		return
	_using_patch = not _patch.is_empty()
	_request.timeout = 480.0
	_start_asset()

func _start_asset() -> void:
	if not valid_hex(_token,32):
		return
	_state = State.DOWNLOADING
	_redirected = false
	_request.body_size_limit = _patch.size if _using_patch else _offer.size
	_download(_patch.url if _using_patch else _offer.url)

func _download_fallback(label: String) -> void:
	if not _using_patch or _close_after_verify:
		_fail(label)
		return
	_using_patch = false
	DirAccess.remove_absolute(_stage(_token).path_join(PATCH_FILE))
	DirAccess.remove_absolute(_stage(_token).path_join(ASSET))
	_state = State.DOWNLOADING
	_start_asset.call_deferred()

static func _verify_delta(base: String,stage: String,patch_size: int,patch_sha: String,target_size: int,target_sha: String) -> bool:
	var patch := stage.path_join(PATCH_FILE)
	var output := stage.path_join(ASSET)
	var input := FileAccess.open(patch,FileAccess.READ)
	if input==null or input.get_length()!=patch_size:
		return false
	input.close()
	if FileAccess.get_sha256(patch)!=patch_sha:
		return false
	if not Delta.reconstruct(base,patch,output,target_size,MAX_BYTES):
		return false
	return verified_binary(output,target_size,target_sha)

func _download(url: String) -> void:
	if _state!=State.DOWNLOADING:
		return
	_request.download_file = _stage(_token).path_join(PATCH_FILE if _using_patch else ASSET)
	_status("DOWNLOADING CHANGES / CANCEL" if _using_patch else "DOWNLOADING / CANCEL")
	if _request.request(url,["User-Agent: Crackshot-Windows/"+_current,"Accept-Encoding: identity"])!=OK:
		_download_fallback("DOWNLOAD FAILED / RETRY")

func _status(label: String,disabled: bool=false) -> void:
	if is_instance_valid(_button):
		_button.text = label
		_button.disabled = disabled
	if is_instance_valid(_title_button):
		_title_button.text = label
		_title_button.disabled = disabled

func _fail(label: String) -> void:
	if valid_hex(_token,32):
		_cleanup(_token)
	_token = ""
	if not _previous_stage.is_empty():
		_token = _previous_stage.token
		_offer = _previous_stage.offer
		_previous_stage.clear()
		_show_staged()
		if _close_after_verify:
			_close_after_verify = false
			_apply(false)
		return
	_state = State.IDLE
	_status(label)
	get_tree().auto_accept_quit = true
	if _quit_after_failure:
		get_tree().quit()

func _newest_available_version() -> String:
	return _current if _previous_stage.is_empty() else str(_previous_stage.offer.version)

static func official_redirect(url: String) -> bool:
	if url.length()>4096 or url.contains("\\"):
		return false
	for c: String in url:
		if c.unicode_at(0)<=32 or c.unicode_at(0)==127:
			return false
	return url.begins_with("https://release-assets.githubusercontent.com/") or url.begins_with("https://objects.githubusercontent.com/")

static func release_asset(release: Variant) -> Dictionary:
	if not release is Dictionary or release.get("draft",true)!=false or release.get("prerelease",true)!=false:
		return {}
	var tag := str(release.get("tag_name",""))
	if not tag.begins_with("v") or _version_parts(tag.substr(1)).is_empty():
		return {}
	var assets: Variant = release.get("assets",[])
	if not assets is Array:
		return {}
	var expected := CHANNEL+tag+"/"+ASSET
	for asset: Variant in assets:
		if not asset is Dictionary or asset.get("name","")!=ASSET or asset.get("state","")!="uploaded" or asset.get("browser_download_url","")!=expected:
			continue
		var digest := str(asset.get("digest",""))
		if not digest.begins_with("sha256:") or not valid_hex(digest.substr(7),64):
			return {}
		var raw_size: Variant = asset.get("size",0)
		if not (raw_size is int or raw_size is float) or float(raw_size)<MIN_BYTES or float(raw_size)>MAX_BYTES:
			return {}
		var size := int(raw_size)
		if float(size)!=float(raw_size):
			return {}
		return {"version":tag.substr(1),"size":size,"sha":digest.substr(7),"url":expected}
	return {}

static func delta_asset(release: Variant,base_version: String,full: Dictionary) -> Dictionary:
	if full.is_empty() or not release is Dictionary or _version_parts(base_version).is_empty():
		return {}
	var name := "Crackshot-Windows-x64-from-v"+base_version+".patch"
	var expected := CHANNEL+"v"+str(full.version)+"/"+name
	var assets: Variant = release.get("assets",[])
	if not assets is Array:
		return {}
	for asset: Variant in assets:
		if not asset is Dictionary or asset.get("name","")!=name or asset.get("state","")!="uploaded" or asset.get("browser_download_url","")!=expected:
			continue
		var digest := str(asset.get("digest",""))
		var raw_size: Variant = asset.get("size",0)
		if not digest.begins_with("sha256:") or not valid_hex(digest.substr(7),64) or not (raw_size is int or raw_size is float):
			return {}
		if float(raw_size)<80.0 or float(raw_size)>float(full.size)*.75 or float(int(raw_size))!=float(raw_size):
			return {}
		return {"size":int(raw_size),"sha":digest.substr(7),"url":expected}
	return {}

static func release_version(release: Variant) -> String:
	return str(release_asset(release).get("version",""))

static func valid_hex(value: String,length: int) -> bool:
	if value.length()!=length:
		return false
	for c: String in value:
		if not c in "0123456789abcdef":
			return false
	return true

static func is_newer(remote: String,installed: String) -> bool:
	var a := _version_parts(remote)
	var b := _version_parts(installed)
	if a.is_empty() or b.is_empty():
		return false
	for i in 3:
		if a[i]!=b[i]:
			return a[i]>b[i]
	return false

static func _version_parts(version: String) -> PackedInt32Array:
	var parts := version.split(".")
	if parts.size()!=3:
		return PackedInt32Array()
	var out := PackedInt32Array()
	for part: String in parts:
		if part.is_empty() or part.length()>5 or (part.length()>1 and part.begins_with("0")):
			return PackedInt32Array()
		for c: String in part:
			if c.unicode_at(0)<48 or c.unicode_at(0)>57:
				return PackedInt32Array()
		out.append(int(part))
	return out

static func _stage(token: String) -> String:
	return ProjectSettings.globalize_path("user://windows-updates/"+token).replace("\\","/")

static func _cleanup(token: String) -> void:
	if not valid_hex(token,32):
		return
	var stage := _stage(token)
	for file_name: String in [ASSET,PATCH_FILE,"ticket.json","ready","booted"]:
		DirAccess.remove_absolute(stage.path_join(file_name))
	DirAccess.remove_absolute(stage)

static func _write(path: String,data: String) -> bool:
	var f := FileAccess.open(path,FileAccess.WRITE)
	if f==null:
		return false
	f.store_string(data)
	f.flush()
	var okay := f.get_error()==OK
	f.close()
	return okay

static func verified_binary(path: String,size: int,digest: String) -> bool:
	if size<MIN_BYTES or size>MAX_BYTES or not valid_hex(digest,64):
		return false
	var f := FileAccess.open(path,FileAccess.READ)
	if f==null or f.get_length()!=size or f.get_16()!=0x5a4d:
		return false
	f.seek(0x3c)
	var pe := f.get_32()
	if pe<64 or pe>size-6:
		return false
	f.seek(pe)
	if f.get_32()!=0x4550 or f.get_16()!=0x8664:
		return false
	f.close()
	return FileAccess.get_sha256(path)==digest

func _apply(relaunch: bool) -> void:
	if _state!=State.READY:
		return
	_quit_after_failure = not relaunch
	var installed := OS.get_executable_path().replace("\\","/")
	var stage := _stage(_token)
	var runner := stage.path_join(ASSET)
	var pending := installed+".pending-"+_token
	if not verified_binary(runner,_offer.size,_offer.sha):
		_fail("DOWNLOAD NOT VERIFIED / RETRY")
		return
	var old_sha := FileAccess.get_sha256(installed)
	if FileAccess.file_exists(pending):
		_fail("AN UPDATE IS ALREADY STAGED / RETRY")
		return
	if not valid_hex(old_sha,64) or DirAccess.copy_absolute(runner,pending)!=OK:
		DirAccess.remove_absolute(pending)
		_fail("GAME FOLDER NOT WRITABLE / RETRY")
		return
	var ticket := {"installed":installed,"version":_offer.version,"old_version":_current,"old_sha":old_sha,"size":_offer.size,"sha":_offer.sha,"pid":OS.get_process_id(),"relaunch":relaunch,"relaunch_headless":DisplayServer.get_name()=="headless"}
	if not _write(stage.path_join("ticket.json"),JSON.stringify(ticket)):
		DirAccess.remove_absolute(pending)
		_fail("CANNOT STAGE UPDATE / RETRY")
		return
	_state = State.APPLYING
	_status("INSTALLING UPDATE…",true)
	var helper_pid := OS.create_process(runner,PackedStringArray(["--headless","--",APPLY,_token]))
	if helper_pid>0:
		for i in 90:
			if FileAccess.file_exists(stage.path_join("ready")):
				get_tree().quit()
				return
			if not OS.is_process_running(helper_pid):
				break
			await get_tree().create_timer(0.2,true,false,true).timeout
		if OS.is_process_running(helper_pid):
			OS.kill(helper_pid)
	DirAccess.remove_absolute(pending)
	_fail("UPDATE COULD NOT START / RETRY")

static func handle_startup(tree: SceneTree) -> bool:
	if not OS.has_feature("windows") or OS.has_feature("editor"):
		return false
	var args := OS.get_cmdline_user_args()
	if args.size()!=2 or not args[0] in [APPLY,CLEAN] or not valid_hex(args[1],32):
		return false
	var worker: Node = load("res://scripts/windows_updates.gd").new()
	tree.root.add_child.call_deferred(worker)
	if args[0]==APPLY:
		worker.call_deferred(&"_install_helper",args[1])
		return true
	worker.call_deferred(&"_clean_after_launch",args[1])
	return false

func _install_helper(token: String) -> void:
	var stage := _stage(token)
	var runner := stage.path_join(ASSET)
	if OS.get_executable_path().replace("\\","/").nocasecmp_to(runner)!=0:
		get_tree().quit(2)
		return
	var ticket: Variant = JSON.parse_string(FileAccess.get_file_as_string(stage.path_join("ticket.json")))
	if not ticket is Dictionary:
		get_tree().quit(2)
		return
	var installed := str(ticket.get("installed","")).replace("\\","/")
	var wanted := str(ticket.get("version",""))
	var version := str(ProjectSettings.get_setting("application/config/version",""))
	var raw_pid: Variant = ticket.get("pid",0)
	var raw_size: Variant = ticket.get("size",0)
	if not (raw_pid is int or raw_pid is float) or not (raw_size is int or raw_size is float):
		get_tree().quit(2)
		return
	var pid := int(raw_pid)
	var size := int(raw_size)
	var digest := str(ticket.get("sha",""))
	var old_sha := str(ticket.get("old_sha",""))
	var pending := installed+".pending-"+token
	if wanted!=version or not is_newer(wanted,str(ticket.get("old_version",""))) or pid<=0 or pid==OS.get_process_id() or not installed.is_absolute_path() or installed.get_extension().to_lower()!="exe" or installed.simplify_path()!=installed or installed.to_lower().begins_with(stage.to_lower()+"/") or not valid_hex(old_sha,64) or FileAccess.get_sha256(installed)!=old_sha or not verified_binary(runner,size,digest) or not verified_binary(pending,size,digest):
		get_tree().quit(2)
		return
	if not _write(stage.path_join("ready"),"ready"):
		get_tree().quit(2)
		return
	for i in 125:
		if not _parent_alive(pid):
			break
		await get_tree().create_timer(0.4).timeout
	if _parent_alive(pid):
		DirAccess.remove_absolute(pending)
		_write(RESULT,"failed")
		get_tree().quit(3)
		return
	var backup := _previous_executable(installed,token)
	var moved := false
	if not FileAccess.file_exists(backup) and FileAccess.get_sha256(installed)==old_sha:
		for attempt in 25:
			if DirAccess.rename_absolute(installed,backup)==OK:
				moved = true
				break
			await get_tree().create_timer(0.2).timeout
	var relaunch: bool = ticket.get("relaunch",true)==true
	var launch: PackedStringArray = ["--",CLEAN,token]
	if ticket.get("relaunch_headless",false)==true:
		launch = PackedStringArray(["--headless","--quit-after","180","--",CLEAN,token])
	if not moved or DirAccess.rename_absolute(pending,installed)!=OK:
		if moved:
			DirAccess.rename_absolute(backup,installed)
		DirAccess.remove_absolute(pending)
		_write(RESULT,"failed")
		if relaunch and FileAccess.file_exists(installed):
			OS.create_process(installed,launch)
		get_tree().quit(4)
		return
	# Both modes leave a cleanup record so a locked backup or a slow launch
	# can be handled on a later successful startup.
	_write(DEFERRED_CLEAN,token)
	if not relaunch:
		# A regular window close must never open a new game process. The next
		# normal launch confirms the new game before deleting the rollback.
		_write(RESULT,"installed")
		get_tree().quit()
		return
	var child := OS.create_process(installed,launch)
	if child>0:
		var booted := stage.path_join("booted")
		for i in 125:
			if FileAccess.file_exists(booted) and FileAccess.get_file_as_string(booted)=="booted":
				_remove_verified_previous(installed,token,old_sha)
				_write(RESULT,"installed")
				get_tree().quit()
				return
			if not OS.is_process_running(child):
				break
			await get_tree().create_timer(0.2).timeout
		# A slow live startup must not be killed or overwritten. Keep backup.
		if OS.is_process_running(child):
			get_tree().quit(6)
			return
	if DirAccess.rename_absolute(installed,pending)==OK and DirAccess.rename_absolute(backup,installed)==OK:
		if FileAccess.file_exists(DEFERRED_CLEAN) and FileAccess.get_file_as_string(DEFERRED_CLEAN)==token:
			DirAccess.remove_absolute(ProjectSettings.globalize_path(DEFERRED_CLEAN))
	DirAccess.remove_absolute(pending)
	_write(RESULT,"failed")
	if FileAccess.file_exists(installed):
		OS.create_process(installed,launch)
	get_tree().quit(5)

static func _parent_alive(pid: int) -> bool:
	# Godot's process table can only query its own children on Windows.
	# Query this specific verified numeric PID through the Windows system tool.
	var system_root := OS.get_environment("SystemRoot").replace("\\","/")
	if not system_root.is_absolute_path():
		return true
	var lines: Array = []
	var code := OS.execute(system_root.path_join("System32/tasklist.exe"),PackedStringArray(["/FI","PID eq %d"%pid,"/FO","CSV","/NH"]),lines,false,false)
	if code!=0 or lines.is_empty():
		return true
	return String(lines[0]).contains(',"%d",'%pid)

func _clean_after_launch(token: String) -> void:
	var stage := _stage(token)
	# Runs after the game's synchronous startup. A rollback or the wrong
	# binary must never acknowledge/commit this transaction.
	var ticket: Variant = JSON.parse_string(FileAccess.get_file_as_string(stage.path_join("ticket.json")))
	var actual := OS.get_executable_path().replace("\\","/")
	var version := str(ProjectSettings.get_setting("application/config/version",""))
	if not FileAccess.file_exists(stage.path_join("ready")) or not _is_updated_install(ticket,actual,version):
		queue_free()
		return
	_write(stage.path_join("booted"),"booted")
	for i in 30:
		await get_tree().create_timer(0.2).timeout
		if not FileAccess.file_exists(DEFERRED_CLEAN):
			break
		if i>=2:
			_collect_deferred_stage()
	queue_free()
