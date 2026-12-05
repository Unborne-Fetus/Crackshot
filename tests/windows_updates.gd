extends SceneTree

const Updates = preload("res://scripts/windows_updates.gd")
const Marshal := preload("res://scripts/bronze_marshal.gd")
const Contacts := preload("res://scripts/marshal_contact_parts.gd")

class UpdateProbe extends Updates:
	var relaunched := 0
	func _apply(relaunch: bool) -> void:
		if relaunch:
			relaunched += 1
			_state = State.APPLYING

func _test_title_apply() -> bool:
	var probe := UpdateProbe.new()
	var passed := not probe.apply_after_return_to_title(true)
	probe._state = probe.State.READY
	passed = passed and not probe.apply_after_return_to_title(false) and probe.relaunched==0
	probe.before_relaunch = func() -> bool: return false
	passed = passed and not probe.apply_after_return_to_title(true) and probe.relaunched==0
	probe.before_relaunch = func() -> bool: return true
	passed = passed and probe.apply_after_return_to_title(true) and probe.relaunched==1
	passed = passed and not probe.apply_after_return_to_title(true) and probe.relaunched==1
	probe.free()
	return passed

func _initialize() -> void:
	var asset := {
		"name": "Crackshot-Windows-x64.exe",
		"state": "uploaded",
		"digest": "sha256:"+"a".repeat(64),
		"size": 109876543,
		"browser_download_url": "https://github.com/Unborne-Fetus/Crackshot/releases/download/v0.19.1/Crackshot-Windows-x64.exe",
	}
	var response := {"tag_name": "v0.19.1", "draft": false, "prerelease": false, "assets": [asset]}
	var passed := Updates.release_version(response) == "0.19.1" and _test_title_apply()
	var preview := Marshal.static_preview()
	passed = passed and preview != null
	if preview != null:
		for i in preview.get_surface_count():
			var paint := preview.surface_get_material(i) as StandardMaterial3D
			var arrays := preview.surface_get_arrays(i)
			var colors: PackedColorArray = arrays[Mesh.ARRAY_COLOR]
			passed = passed and paint != null and paint.vertex_color_use_as_albedo and not colors.is_empty()
	var fixture_parts := Node3D.new()
	for side in ["Left", "Right"]:
		for role in ["UpperArm", "Forearm", "Thigh", "Shin", "Foot"]:
			var part := Contacts.create_part(side+role, fixture_parts)
			passed = passed and is_instance_valid(part)
			if is_instance_valid(part):
				Contacts.fit_part(part, Vector3.ZERO, Vector3(.1,.2,-.3))
				passed = passed and part.visible and (part.transform*Vector3.UP).is_equal_approx(Vector3(.1,.2,-.3))
	fixture_parts.free()
	if not passed:
		printerr("MARSHAL CONTACT OR PALETTE REGRESSION")
	var change := {
		"name":"Crackshot-Windows-x64-from-v0.19.0.patch",
		"state":"uploaded","digest":"sha256:"+"b".repeat(64),"size":65536,
		"browser_download_url":"https://github.com/Unborne-Fetus/Crackshot/releases/download/v0.19.1/Crackshot-Windows-x64-from-v0.19.0.patch"
	}
	response.assets.append(change)
	var full := Updates.release_asset(response)
	passed = passed and Updates.delta_asset(response,"0.19.0",full).get("size")==65536
	passed = passed and Updates.delta_asset(response,"0.18.0",full).is_empty()
	change.size = full.size
	passed = passed and Updates.delta_asset(response,"0.19.0",full).is_empty()
	change.size = 65536
	change.browser_download_url = "https://example.org/not-the-verified-release"
	passed = passed and Updates.delta_asset(response,"0.19.0",full).is_empty()
	response.assets.pop_back()

	passed = passed and Updates.is_newer("0.19.0", "0.9.0")
	passed = passed and Updates.is_newer("1.0.0", "0.500.70")
	passed = passed and not Updates.is_newer("0.19.1", "0.19.1")
	passed = passed and not Updates.is_newer("0.9.0", "0.19.0")
	passed = passed and not Updates.is_newer("v0.19.1", "0.19.0")
	passed = passed and not Updates.is_newer("0.19.00", "0.1.0")
	passed = passed and Updates.release_version([]).is_empty()
	passed = passed and Updates.release_version({}).is_empty()
	response["draft"] = true
	passed = passed and Updates.release_version(response).is_empty()
	response["draft"] = false
	response["prerelease"] = true
	passed = passed and Updates.release_version(response).is_empty()
	response["prerelease"] = false
	passed = passed and Updates.official_redirect("https://release-assets.githubusercontent.com/artifact?sig=valid")
	passed = passed and not Updates.official_redirect("http://release-assets.githubusercontent.com/artifact")
	passed = passed and not Updates.official_redirect("https://release-assets.githubusercontent.com.evil.test/artifact")
	passed = passed and not Updates.official_redirect("https://release-assets.githubusercontent.com@evil.test/artifact")
	asset["size"] = 109876543.4
	passed = passed and Updates.release_asset(response).is_empty()
	asset["size"] = 9999999999999999999.0
	passed = passed and Updates.release_asset(response).is_empty()
	asset["size"] = 109876543
	asset["digest"] = "sha1:"+"a".repeat(64)
	passed = passed and Updates.release_asset(response).is_empty()
	asset["digest"] = "sha256:"+"a".repeat(64)
	var bytes := PackedByteArray()
	bytes.resize(Updates.MIN_BYTES)
	bytes.encode_u16(0,0x5a4d)
	bytes.encode_u32(0x3c,128)
	bytes.encode_u32(128,0x4550)
	bytes.encode_u16(132,0x8664)
	var test_bin := "user://crackshot-updater-test-"+str(OS.get_process_id())+".bin"
	var fixture := FileAccess.open(test_bin,FileAccess.WRITE)
	fixture.store_buffer(bytes)
	fixture.close()
	var digest := FileAccess.get_sha256(test_bin)
	passed = passed and Updates.verified_binary(test_bin,bytes.size(),digest)
	passed = passed and not Updates.verified_binary(test_bin,bytes.size()+1,digest)
	passed = passed and not Updates.verified_binary(test_bin,bytes.size(),"f".repeat(64))
	passed = _test_previous_cleanup(bytes,digest) and passed
	DirAccess.remove_absolute(ProjectSettings.globalize_path(test_bin))
	asset["browser_download_url"] = "https://github.com.evil.invalid/Unborne-Fetus/Crackshot/releases/download/v0.19.1/Crackshot-Windows-x64.exe"
	passed = passed and Updates.release_version(response).is_empty()
	response["tag_name"] = "v0.19.1/other"
	passed = passed and Updates.release_version(response).is_empty()
	passed = passed and Updates.should_auto_check("Windows", PackedStringArray())
	passed = passed and not Updates.should_auto_check("headless", PackedStringArray())
	passed = passed and not Updates.should_auto_check("Windows", PackedStringArray([Updates.CLEAN,"0".repeat(32)]))
	passed = passed and not Updates.should_auto_check("Windows", PackedStringArray([Updates.APPLY,"0".repeat(32)]))
	_test_staging.call_deferred(passed,bytes,digest)

func _test_previous_cleanup(bytes: PackedByteArray,digest: String) -> bool:
	var id := Crypto.new().generate_random_bytes(16).hex_encode()
	var directory := ProjectSettings.globalize_path("user://updater-cleanup-"+id)
	if DirAccess.make_dir_recursive_absolute(directory)!=OK:
		return false
	var install := directory.path_join("My Crackshot.exe")
	var previous := Updates._previous_executable(install,id)
	var unrelated := directory.path_join("Separate Crackshot copy.exe")
	var download := FileAccess.open(install,FileAccess.WRITE)
	if download==null:
		return false
	download.store_buffer(bytes)
	download.close()
	var ok := DirAccess.copy_absolute(install,previous)==OK and DirAccess.copy_absolute(install,unrelated)==OK
	var ticket := {"installed":install,"size":bytes.size(),"sha":digest,"version":"0.40.0","old_version":"0.39.0"}
	ok = Updates._is_updated_install(ticket,install,"0.40.0") and ok
	ok = not Updates._is_updated_install(ticket,install,"0.39.0") and ok
	ok = not Updates._is_updated_install(ticket,unrelated,"0.40.0") and ok
	ok = not Updates._remove_verified_previous(install,id,"b".repeat(64)) and FileAccess.file_exists(previous) and ok
	ok = Updates._remove_verified_previous(install,id,digest) and not FileAccess.file_exists(previous) and ok
	ok = FileAccess.get_sha256(install)==digest and FileAccess.get_sha256(unrelated)==digest and ok
	for path: String in [install,previous,unrelated]:
		DirAccess.remove_absolute(path)
	DirAccess.remove_absolute(directory)
	return ok

func _test_staging(passed: bool, bytes: PackedByteArray, digest: String) -> void:
	var update: Node = Updates.new()
	root.add_child(update)
	var observed: Array[String] = []
	update.update_staged.connect(func(version: String): observed.append(version))
	# Simulate the downloader's successful response using a known local PE fixture.
	# Only a completed worker verification can stage it, and it must not quit.
	update._token = Crypto.new().generate_random_bytes(16).hex_encode()
	var stage := Updates._stage(update._token)
	if DirAccess.make_dir_recursive_absolute(stage)!=OK:
		print("CRACKSHOT WINDOWS UPDATES FAIL: cannot stage fixture")
		quit(1)
		return
	var download := FileAccess.open(stage.path_join(Updates.ASSET),FileAccess.WRITE)
	if download==null:
		print("CRACKSHOT WINDOWS UPDATES FAIL: cannot write fixture")
		quit(1)
		return
	download.store_buffer(bytes)
	download.close()
	update._offer = {"version": "0.32.0", "size": bytes.size(), "sha": digest}
	update._state = Updates.State.DOWNLOADING
	update._complete(HTTPRequest.RESULT_SUCCESS,200,PackedStringArray(),PackedByteArray())
	passed = passed and update._state==Updates.State.VERIFYING and observed.is_empty()
	for attempt in 60:
		if update._state!=Updates.State.VERIFYING:
			break
		await create_timer(0.02).timeout
	passed = passed and update._state==Updates.State.READY and observed==["0.32.0"]
	passed = passed and not auto_accept_quit
	var old_token: String = update._token
	var old_offer: Dictionary = update._offer
	update._current = "0.29.0"
	# Refresh while waiting for a manual restart. An older release, a failed
	# check, or a failed candidate must not cost us the verified package.
	var request := HTTPRequest.new()
	update.add_child(request)
	update._request = request
	update._check(false)
	request.cancel_request()
	passed = passed and update._state==Updates.State.CHECKING and update._newest_available_version()=="0.32.0"
	update._complete(HTTPRequest.RESULT_CANT_CONNECT,0,PackedStringArray(),PackedByteArray())
	passed = passed and update._state==Updates.State.READY and update._token==old_token and FileAccess.file_exists(stage.path_join(Updates.ASSET))
	update._check(false)
	request.cancel_request()
	update._complete(HTTPRequest.RESULT_SUCCESS,200,PackedStringArray(),_release_bytes("0.31.0",bytes.size(),digest))
	passed = passed and update._state==Updates.State.READY and update._token==old_token and update._offer==old_offer
	# Route a version that skips several missed releases through verification.
	# Substitute a fixture for the network transfer, not for the verification.
	update._check(false)
	request.cancel_request()
	update._complete(HTTPRequest.RESULT_SUCCESS,200,PackedStringArray(),_release_bytes("0.40.0",bytes.size(),digest))
	request.cancel_request()
	var failed_stage := Updates._stage(update._token)
	update._complete(HTTPRequest.RESULT_CANT_CONNECT,0,PackedStringArray(),PackedByteArray())
	passed = passed and update._state==Updates.State.READY and update._token==old_token and not DirAccess.dir_exists_absolute(failed_stage)
	update._check(false)
	request.cancel_request()
	update._complete(HTTPRequest.RESULT_SUCCESS,200,PackedStringArray(),_release_bytes("0.40.0",bytes.size(),digest))
	request.cancel_request()
	var new_stage := Updates._stage(update._token)
	passed = passed and update._state==Updates.State.DOWNLOADING and not update._using_patch and new_stage!=stage and FileAccess.file_exists(stage.path_join(Updates.ASSET))
	passed = DirAccess.copy_absolute(stage.path_join(Updates.ASSET),new_stage.path_join(Updates.ASSET))==OK and passed
	update._complete(HTTPRequest.RESULT_SUCCESS,200,PackedStringArray(),PackedByteArray())
	for attempt in 60:
		if update._state!=Updates.State.VERIFYING:
			break
		await create_timer(0.02).timeout
	passed = passed and update._state==Updates.State.READY and observed==["0.32.0","0.40.0"]
	passed = passed and not DirAccess.dir_exists_absolute(stage) and not auto_accept_quit
	update._fail("TEST FAILURE")
	passed = passed and update._state==Updates.State.IDLE and auto_accept_quit and not DirAccess.dir_exists_absolute(new_stage)
	# A canceled automatic download must not try again on the idle refresh.
	update._auto_canceled = true
	update._refresh()
	passed = passed and update._state==Updates.State.IDLE
	update.free()
	print("CRACKSHOT WINDOWS UPDATES PASS" if passed else "CRACKSHOT WINDOWS UPDATES FAIL")
	quit(0 if passed else 1)

func _release_bytes(version: String,size: int,digest: String) -> PackedByteArray:
	return JSON.stringify({"tag_name":"v"+version,"draft":false,"prerelease":false,"assets":[{
		"name":Updates.ASSET,"state":"uploaded","digest":"sha256:"+digest,"size":size,
		"browser_download_url":Updates.CHANNEL+"v"+version+"/"+Updates.ASSET,
	}]}).to_utf8_buffer()
