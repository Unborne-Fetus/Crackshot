extends Node
## The game checks official release metadata only when a player clicks. It
## never executes, downloads or replaces an executable in the background.
const API_URL := "https://api.github.com/repos/Unborne-Fetus/Crackshot/releases/latest"
const RELEASE_PAGE := "https://github.com/Unborne-Fetus/Crackshot/releases/tag/"
const ASSET := "Crackshot-Windows-x64.exe"
var _button: Button
var _request: HTTPRequest
var _current := ""
var _offered := ""

func bind_button(button: Button, current_version: String) -> void:
	_button = button
	_current = current_version
	_button.visible = OS.has_feature("windows")
	if not _button.visible:
		return
	_button.text = "CHECK FOR UPDATES"
	_request = HTTPRequest.new()
	_request.timeout = 9.0
	_request.max_redirects = 0
	_request.body_size_limit = 256 * 1024
	add_child(_request)
	_request.request_completed.connect(_checked)
	_button.pressed.connect(_pressed)

func _pressed() -> void:
	if not _offered.is_empty():
		# Only an explicit second click opens the fixed official release page.
		var opened := OS.shell_open(RELEASE_PAGE + "v" + _offered)
		if opened != OK:
			_button.text = "COULD NOT OPEN RELEASE"
		return
	_button.disabled = true
	_button.text = "CHECKING…"
	var err := _request.request(API_URL, [
		"Accept: application/vnd.github+json",
		"User-Agent: Crackshot-Windows/" + _current,
		"X-GitHub-Api-Version: 2022-11-28",
	])
	if err != OK:
		_retry_label("CHECK FAILED / RETRY")

func _checked(result: int, code: int, _headers: PackedStringArray, body: PackedByteArray) -> void:
	if result != HTTPRequest.RESULT_SUCCESS or code != 200:
		_retry_label("NO RELEASE / RETRY" if code == 404 else "CHECK FAILED / RETRY")
		return
	var release: Variant = JSON.parse_string(body.get_string_from_utf8())
	var remote := release_version(release)
	if remote.is_empty():
		_retry_label("NO WINDOWS RELEASE / RETRY")
	elif is_newer(remote,_current):
		_offered = remote
		_retry_label("OPEN v%s DOWNLOAD" % remote)
	else:
		_retry_label("UP TO DATE / RECHECK")

func _retry_label(label: String) -> void:
	if is_instance_valid(_button):
		_button.text = label
		_button.disabled = false

static func release_version(release: Variant) -> String:
	if not release is Dictionary or release.get("draft",true) or release.get("prerelease",true):
		return ""
	var tag := str(release.get("tag_name",""))
	if not tag.begins_with("v") or _version_parts(tag.substr(1)).is_empty():
		return ""
	var assets: Variant = release.get("assets",[])
	if not assets is Array:
		return ""
	var expected := "https://github.com/Unborne-Fetus/Crackshot/releases/download/%s/%s" % [tag,ASSET]
	for asset: Variant in assets:
		if asset is Dictionary and asset.get("name","") == ASSET and asset.get("state","") == "uploaded" 				and asset.get("browser_download_url","") == expected:
			return tag.substr(1)
	return ""

static func is_newer(remote: String, installed: String) -> bool:
	var a := _version_parts(remote)
	var b := _version_parts(installed)
	if a.is_empty() or b.is_empty():
		return false
	for i in 3:
		if a[i] != b[i]:
			return a[i] > b[i]
	return false

static func _version_parts(version: String) -> PackedInt32Array:
	# Numeric stable releases only; reject query strings, paths and suffixes.
	var parts := version.split(".")
	if parts.size() != 3:
		return PackedInt32Array()
	var out := PackedInt32Array()
	for part in parts:
		if part.is_empty() or part.length() > 5 or (part.length() > 1 and part.begins_with("0")):
			return PackedInt32Array()
		for c in part:
			if c.unicode_at(0) < 48 or c.unicode_at(0) > 57:
				return PackedInt32Array()
		out.append(int(part))
	return out
