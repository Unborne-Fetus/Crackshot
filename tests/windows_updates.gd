extends SceneTree

const Updates = preload("res://scripts/windows_updates.gd")

func _initialize() -> void:
	var asset := {
		"name": "Crackshot-Windows-x64.exe",
		"state": "uploaded",
		"digest": "sha256:"+"a".repeat(64),
		"size": 109876543,
		"browser_download_url": "https://github.com/Unborne-Fetus/Crackshot/releases/download/v0.19.1/Crackshot-Windows-x64.exe",
	}
	var response := {"tag_name": "v0.19.1", "draft": false, "prerelease": false, "assets": [asset]}
	var passed := Updates.release_version(response) == "0.19.1"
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
	DirAccess.remove_absolute(ProjectSettings.globalize_path(test_bin))
	asset["browser_download_url"] = "https://github.com.evil.invalid/Unborne-Fetus/Crackshot/releases/download/v0.19.1/Crackshot-Windows-x64.exe"
	passed = passed and Updates.release_version(response).is_empty()
	response["tag_name"] = "v0.19.1/other"
	passed = passed and Updates.release_version(response).is_empty()
	print("CRACKSHOT WINDOWS UPDATES PASS" if passed else "CRACKSHOT WINDOWS UPDATES FAIL")
	quit(0 if passed else 1)
