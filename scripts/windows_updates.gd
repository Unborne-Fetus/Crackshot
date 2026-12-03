extends Node
## User-initiated portable updates. Official HTTPS distribution, with no browser
## or shell and no elevation. Never replace the running executable in place.
const API := "https://api.github.com/repos/Unborne-Fetus/Crackshot/releases/latest"
const CHANNEL := "https://github.com/Unborne-Fetus/Crackshot/releases/download/"
const ASSET := "Crackshot-Windows-x64.exe"
const APPLY := "--crackshot-apply-update"
const CLEAN := "--crackshot-clean-update"
const RESULT := "user://windows-update-result.txt"
const MAX_BYTES := 400*1024*1024
const MIN_BYTES := 1000000
var _request: HTTPRequest
var _button: Button
var _current := ""
var _state := 0 # Idle, checking, offered, downloading, verified, restarting.
var _offer: Dictionary = {}
var _token := ""
var _redirected := false

func bind_button(button: Button,current_version: String) -> void:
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

func _press() -> void:
	match _state:
		0:
			_state = 1
			_status("CHECKING…",true)
			_request.timeout = 20.0
			_request.body_size_limit = 256*1024
			_request.download_file = ""
			if _request.request(API,["User-Agent: Crackshot-Windows/"+_current,"Accept: application/vnd.github+json","Accept-Encoding: identity"])!=OK:
				_fail("CHECK FAILED / RETRY")
		2:
			_token = Crypto.new().generate_random_bytes(16).hex_encode()
			if not valid_hex(_token,32) or DirAccess.make_dir_recursive_absolute(_stage(_token))!=OK:
				_fail("CANNOT STAGE UPDATE / RETRY")
				return
			_state = 3
			_redirected = false
			_request.timeout = 480.0
			_request.body_size_limit = _offer.size
			_download(_offer.url)
		3:
			_request.cancel_request()
			_fail("DOWNLOAD CANCELED / RETRY")
		4:
			_apply()

func _process(_delta: float) -> void:
	if _state==3 and is_instance_valid(_request):
		var percentage := clampi(floori(100.0*_request.get_downloaded_bytes()/float(_offer.size)),0,100)
		var label := "DOWNLOADING %d%% / CLICK TO CANCEL"%percentage
		if _button.text!=label:
			_status(label)
	if _state==0 and is_instance_valid(_button) and _button.visible and FileAccess.file_exists(RESULT):
		var result := FileAccess.get_file_as_string(RESULT)
		_status("UPDATE FAILED / RETRY" if result=="failed" else "UPDATED / CHECK AGAIN")
		DirAccess.remove_absolute(ProjectSettings.globalize_path(RESULT))

func _complete(result: int,code: int,headers: PackedStringArray,body: PackedByteArray) -> void:
	if _state==1:
		if result!=HTTPRequest.RESULT_SUCCESS or code!=200:
			_fail("CHECK FAILED / RETRY")
			return
		_offer = release_asset(JSON.parse_string(body.get_string_from_utf8()))
		if _offer.is_empty():
			_fail("NO VERIFIED WINDOWS RELEASE / RETRY")
		elif not is_newer(_offer.version,_current):
			_fail("UP TO DATE / RECHECK")
		else:
			_state = 2
			_status("DOWNLOAD v%s IN GAME"%_offer.version)
	elif _state==3:
		if code in [301,302,303,307,308] and not _redirected:
			var location := ""
			for header: String in headers:
				if header.to_lower().begins_with("location:"):
					location = header.substr(9).strip_edges()
			if official_redirect(location):
				_redirected = true
				_download.call_deferred(location)
				return
		if result!=HTTPRequest.RESULT_SUCCESS or code!=200 or not verified_binary(_stage(_token).path_join(ASSET),_offer.size,_offer.sha):
			_fail("DOWNLOAD NOT VERIFIED / RETRY")
			return
		_state = 4
		_status("APPLY v%s & RESTART"%_offer.version)

func _download(url: String) -> void:
	if _state!=3:
		return
	_request.download_file = _stage(_token).path_join(ASSET)
	_status("DOWNLOADING / CLICK TO CANCEL")
	if _request.request(url,["User-Agent: Crackshot-Windows/"+_current,"Accept-Encoding: identity"])!=OK:
		_fail("DOWNLOAD FAILED / RETRY")

func _status(label: String,disabled: bool=false) -> void:
	if is_instance_valid(_button):
		_button.text = label
		_button.disabled = disabled

func _fail(label: String) -> void:
	if valid_hex(_token,32):
		_cleanup(_token)
	_token = ""
	_state = 0
	_status(label)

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
	for file_name: String in [ASSET,"ticket.json","ready","booted"]:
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

func _apply() -> void:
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
	var ticket := {"installed":installed,"version":_offer.version,"old_version":_current,"old_sha":old_sha,"size":_offer.size,"sha":_offer.sha,"pid":OS.get_process_id(),"relaunch_headless":DisplayServer.get_name()=="headless"}
	if not _write(stage.path_join("ticket.json"),JSON.stringify(ticket)):
		DirAccess.remove_absolute(pending)
		_fail("CANNOT STAGE UPDATE / RETRY")
		return
	_state = 5
	_status("PREPARING RESTART…",true)
	var helper_pid := OS.create_process(runner,PackedStringArray(["--headless","--",APPLY,_token]))
	if helper_pid>0:
		for i in 90:
			if FileAccess.file_exists(stage.path_join("ready")):
				get_tree().quit()
				return
			if not OS.is_process_running(helper_pid):
				break
			await get_tree().create_timer(0.2).timeout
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
	var backup := installed.get_basename()+".previous-"+token+".exe"
	var moved := false
	if not FileAccess.file_exists(backup) and FileAccess.get_sha256(installed)==old_sha:
		for attempt in 25:
			if DirAccess.rename_absolute(installed,backup)==OK:
				moved = true
				break
			await get_tree().create_timer(0.2).timeout
	var launch: PackedStringArray = ["--",CLEAN,token]
	if ticket.get("relaunch_headless",false)==true:
		launch = PackedStringArray(["--headless","--quit-after","180","--",CLEAN,token])
	if not moved or DirAccess.rename_absolute(pending,installed)!=OK:
		if moved:
			DirAccess.rename_absolute(backup,installed)
		DirAccess.remove_absolute(pending)
		_write(RESULT,"failed")
		if FileAccess.file_exists(installed):
			OS.create_process(installed,launch)
		get_tree().quit(4)
		return
	var child := OS.create_process(installed,launch)
	if child>0:
		for i in 125:
			if FileAccess.file_exists(stage.path_join("booted")):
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
	if DirAccess.rename_absolute(installed,pending)==OK:
		DirAccess.rename_absolute(backup,installed)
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
	# This callback can only run after main's synchronous startup has finished.
	var ticket: Variant = JSON.parse_string(FileAccess.get_file_as_string(stage.path_join("ticket.json")))
	var actual := OS.get_executable_path().replace("\\","/")
	if ticket is Dictionary and str(ticket.get("installed","")).nocasecmp_to(actual)==0 and FileAccess.file_exists(stage.path_join("ready")):
		_write(stage.path_join("booted"),"booted")
	else:
		queue_free()
		return
	for i in 30:
		await get_tree().create_timer(0.2).timeout
		if not FileAccess.file_exists(stage.path_join(ASSET)):
			break
		# Don't delete the receipt before the helper can observe it.
		if i>=2 and DirAccess.remove_absolute(stage.path_join(ASSET))==OK:
			_cleanup(token)
			break
	queue_free()
